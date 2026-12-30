import AudioToolbox
import SwiftUI

/// O modo iPod: o Overtone vira um tocador só de música, com a roda. O corpo é adaptado do ipod-player, de Kerem Ersu, e os menus seguem os do iPod da Apple e do DankPod (MIT os dois, em Licenças).
@MainActor @Observable final class Ipod {
    static let eu = Ipod()
    enum Tipo: Equatable { case lista(meio: Bool), flow, tocando, peca }
    /// O que a roda muda enquanto toca: cada clique no meio passa pro próximo.
    enum Modo { case volume, corre, estrela, mistura, letra }
    struct Item { var t: String; var s = ""; var v = ""; var seta = true; var c: String? = nil; var ic: String? = nil; var segura: (() -> Void)? = nil; let faz: () -> Void }
    struct Pag { let tipo: Tipo, t: String; var itens: [Item] = []; var sel = 0; var topo = 0; var monta: (() -> [Item])? = nil; var peca: (any PecaIpod)? = nil }

    private(set) var ligado = UserDefaults.standard.bool(forKey: "ipod")
    /// 0 prata, 1 preto, 2 vermelho.
    var corpo = UserDefaults.standard.integer(forKey: "ipodCorpo") { didSet { UserDefaults.standard.set(corpo, forKey: "ipodCorpo") } }
    /// Do tamanho de um iPod de verdade, ou a tela toda.
    var cheio = UserDefaults.standard.bool(forKey: "ipodCheio") { didSet { UserDefaults.standard.set(cheio, forKey: "ipodCheio"); ajeita() } }
    var fundoPreto = UserDefaults.standard.bool(forKey: "ipodFundo") { didSet { UserDefaults.standard.set(fundoPreto, forKey: "ipodFundo") } }
    /// 0 só a vibração, 1 vibração e som, 2 nada.
    var clique = UserDefaults.standard.integer(forKey: "ipodClique") { didSet { UserDefaults.standard.set(clique, forKey: "ipodClique") } }
    /// Segundos até a tela apagar; 0 é nunca.
    var espera = UserDefaults.standard.object(forKey: "ipodApaga") as? Int ?? 30 { didSet { UserDefaults.standard.set(espera, forKey: "ipodApaga"); mexeu() } }
    var soDaqui = UserDefaults.standard.bool(forKey: "ipodSoDaqui") { didSet { UserDefaults.standard.set(soDaqui, forKey: "ipodSoDaqui") } }

    // o que o iPod guarda dele
    var limite = UserDefaults.standard.object(forKey: "ipodLimite") as? Double ?? 1 { didSet { UserDefaults.standard.set(limite, forKey: "ipodLimite"); if Volume.eu.v > limite { Volume.eu.poe(limite) } } }
    var horaNoAlto = UserDefaults.standard.bool(forKey: "ipodHoraAlto") { didSet { UserDefaults.standard.set(horaNoAlto, forKey: "ipodHoraAlto") } }
    var hora24 = UserDefaults.standard.object(forKey: "ipodHora24") as? Bool ?? true { didSet { UserDefaults.standard.set(hora24, forKey: "ipodHora24") } }
    private(set) var estrelas = UserDefaults.standard.dictionary(forKey: "ipodEstrelas") as? [String: Int] ?? [:] { didSet { UserDefaults.standard.set(estrelas, forKey: "ipodEstrelas") } }
    private(set) var naHora = UserDefaults.standard.stringArray(forKey: "ipodOTG") ?? [] { didSet { UserDefaults.standard.set(naHora, forKey: "ipodOTG") } }
    private(set) var some = Set(UserDefaults.standard.stringArray(forKey: "ipodSome") ?? []) { didSet { UserDefaults.standard.set(Array(some), forKey: "ipodSome") } }
    private(set) var eq = UserDefaults.standard.integer(forKey: "ipodEq") { didSet { UserDefaults.standard.set(eq, forKey: "ipodEq") } }
    private(set) var genio: [Musica] = []
    private(set) var contatos: [ContatoIpod]?
    private(set) var semContatos = false

    private(set) var modo = Modo.volume
    private(set) var versos: [Verso] = []
    /// Quantas linhas a roda andou na letra, longe de onde a música está.
    private(set) var desvio = 0
    /// Se a letra tem o tempo de cada linha.
    private(set) var noTempo = false
    var verso: Int { noTempo ? versos.lastIndex { $0.em <= Relogio.eu.seg } ?? 0 : 0 }
    @ObservationIgnored private var deQuem = ""
    @ObservationIgnored private var acumula = 0
    @ObservationIgnored private var voltaModo: Task<Void, Never>?
    @ObservationIgnored private var vaiPra: Task<Void, Never>?

    private(set) var pilha: [Pag] = []
    private(set) var indo = true
    private(set) var apagado = false
    private(set) var volumeAte = Date.distantPast
    private(set) var letra = ""
    var procura: Double?
    private(set) var albuns: [Album] = []
    var foco = 0
    @ObservationIgnored private var brilho: CGFloat?
    @ObservationIgnored private var descanso: Task<Void, Never>?
    @ObservationIgnored private var someLetra: Task<Void, Never>?
    @ObservationIgnored private var someVolume: Task<Void, Never>?
    @ObservationIgnored private let toque = UISelectionFeedbackGenerator()

    var pag: Pag { pilha.last ?? Pag(tipo: .lista(meio: true), t: "Overtone") }
    /// Quantas linhas cabem na tela do iPod.
    var cabem: Int { (cheio ? 286 : 246) / (alta ? 44 : 35) }
    /// Linhas com capa são mais altas.
    var alta: Bool { pag.itens.first.map { $0.c != nil || !$0.s.isEmpty } ?? false }

    func entra() {
        ligado = true; UserDefaults.standard.set(true, forKey: "ipod"); Caminho.eu.aberto = false; pilha = []; abre(); Gira.deixa(true); Ligados.eu.descansa(); Amigos.eu.segura(true)
    }
    func sai() { for p in pilha { p.peca?.some() }; poeModo(.volume); acende(); descanso?.cancel(); ligado = false; UIApplication.shared.isIdleTimerDisabled = false; UserDefaults.standard.set(false, forKey: "ipod"); Gira.deixa(Epoca.on); Amigos.eu.segura(false); Amigos.eu.comeca(); Ligados.eu.religa() }
    func abre() { if pilha.isEmpty { pilha = [raiz()] } else { atualiza() }; mexeu() }
    /// A biblioteca chegou, ou algo mudou de valor.
    func atualiza() { for i in pilha.indices { if let m = pilha[i].monta { pilha[i].itens = m(); pilha[i].sel = min(pilha[i].sel, max(0, pilha[i].itens.count - 1)) } }; ajeita() }

    // MARK: a tela apaga sozinha
    func mexeu() {
        descanso?.cancel(); if !ligado || espera == 0 || Casa.demo { return }; let e = espera
        descanso = Task { try? await Task.sleep(for: .seconds(e)); if !Task.isCancelled { apaga() } }
    }
    /// A trava de cima: com ela, a roda e a tela não obedecem.
    var trava = false { didSet { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); mexeu() } }
    /// Se o que está em volta da tela é claro: decide a cor da hora e da bateria do iPhone.
    var claroFora: Bool { cheio ? corpo == 0 : corpo != 0 && !fundoPreto }
    private func apaga() { if pag.peca?.acesa == true { mexeu(); return }; if apagado || UIApplication.shared.applicationState != .active { return }; brilho = tela?.brightness; apagado = true; tela?.brightness = 0 }
    func acende() { if let b = brilho { tela?.brightness = b; brilho = nil }; apagado = false; mexeu() }
    private var tela: UIScreen? { cenasDaqui.compactMap { ($0 as? UIWindowScene)?.screen }.first }

    // MARK: a roda e os botões
    private func estala() { if clique < 2 { toque.selectionChanged() }; if clique == 1 { AudioServicesPlaySystemSound(1104) } }
    /// A roda andou `n` passos. `v` é a velocidade, em passos por segundo.
    func gira(_ n: Int, _ v: Double) {
        mexeu()
        switch pag.tipo {
        case .lista:
            let q = pag.itens.count; if q == 0 { return }; let k = q > 100 ? (v > 34 ? 24 : v > 22 ? 9 : v > 13 ? 3 : 1) : 1, era = pag.sel
            pilha[pilha.count - 1].sel = min(q - 1, max(0, era + n * k)); ajeita(); if pag.sel != era { estala(); if k > 2 { mostraLetra(pag.itens[pag.sel].t) } }
        case .flow: let era = foco; foco = min(max(0, albuns.count - 1), max(0, foco + n * (v > 18 ? 2 : 1))); if era != foco { estala() }
        case .tocando:
            descansaModo()
            switch modo {
            case .volume: volume(n)
            case .corre: let p = min(max(0, Relogio.eu.dur - 1), max(0, (procura ?? Relogio.eu.seg) + Double(n) * (v > 14 ? 8 : 2))); procura = p; vaiPra?.cancel(); vaiPra = Task { try? await Task.sleep(for: .milliseconds(350)); if !Task.isCancelled { firma() } }
            case .estrela: guard let x = Tocador.eu.atual else { return }; acumula += n; if abs(acumula) < 3 { return }; let s = min(5, max(0, (estrelas[x.id] ?? 0) + (acumula > 0 ? 1 : -1))); acumula = 0; if s == estrelas[x.id] ?? 0 { return }; avalia(x, s)
            case .mistura: if n > 0 && !Tocador.eu.misturado || n < 0 && Tocador.eu.misturado { Tocador.eu.alternaMistura() } else { return }
            case .letra: let a = verso; desvio = min(max(0, versos.count - 1), max(0, a + desvio + n)) - a
            }
            estala()
        case .peca: pag.peca?.gira(n, v); estala()
        }
    }
    func volume(_ n: Int) { Volume.eu.poe(min(limite, Volume.eu.v + Double(n) * 0.02)); volumeAte = .now + 1.6; someVolume?.cancel(); someVolume = Task { try? await Task.sleep(for: .seconds(1.7)); if !Task.isCancelled { volumeAte = .distantPast } } }
    /// O botão do lado do iPhone também respeita o limite.
    func segura(_ v: Double) { if v > limite + 0.01 { Volume.eu.poe(limite) } }
    func avalia(_ x: Musica, _ s: Int) { if s == 0 { estrelas[x.id] = nil } else { estrelas[x.id] = s } }
    /// Leva a música pro ponto escolhido.
    private func firma() { vaiPra?.cancel(); vaiPra = nil; if let p = procura { procura = nil; Tocador.eu.busca(p) } }
    private func poeModo(_ m: Modo) { firma(); modo = m; acumula = 0; desvio = 0; descansaModo() }
    /// Parado uns segundos, a roda volta a ser o volume. A letra fica.
    private func descansaModo() { voltaModo?.cancel(); if modo == .volume || modo == .letra && !noTempo { return }; voltaModo = Task { try? await Task.sleep(for: .seconds(6)); if Task.isCancelled { return }; if modo == .letra { desvio = 0 } else { firma(); modo = .volume } } }
    /// Busca a letra da música que está tocando.
    func pegaLetra() async { guard let x = Tocador.eu.atual else { versos = []; deQuem = ""; return }; if deQuem == x.id { return }; deQuem = x.id; versos = []; desvio = 0; if modo == .letra { modo = .volume }; let l = await Acervo.eu.letra(x); if deQuem == x.id { noTempo = l?.temTempo ?? false; versos = l?.versos ?? [] } }
    private func mostraLetra(_ t: String) { letra = String(t.prefix(1)).uppercased(); someLetra?.cancel(); someLetra = Task { try? await Task.sleep(for: .milliseconds(700)); if !Task.isCancelled { letra = "" } } }
    private func ajeita() { guard !pilha.isEmpty else { return }; let i = pilha.count - 1, c = cabem; if pilha[i].sel < pilha[i].topo { pilha[i].topo = pilha[i].sel } else if pilha[i].sel >= pilha[i].topo + c { pilha[i].topo = pilha[i].sel - c + 1 }; pilha[i].topo = min(pilha[i].topo, max(0, pilha[i].itens.count - c)) }
    func centro() {
        mexeu(); estala()
        switch pag.tipo {
        case .lista: if pag.itens.indices.contains(pag.sel) { pag.itens[pag.sel].faz() }
        case .flow: if albuns.indices.contains(foco) { let o = albuns[foco]; vai(musicas(o.t, { Acervo.eu.m(o.l) })) }
        case .tocando:
            if Livros.eu.ligado || Tocador.eu.atual == nil { return }
            switch modo { case .volume: poeModo(.corre); case .corre: poeModo(.estrela); case .estrela: poeModo(.mistura); case .mistura: poeModo(versos.isEmpty ? .volume : .letra); case .letra: poeModo(.volume) }
        case .peca: pag.peca?.centro()
        }
    }
    func seguraCentro() { mexeu(); if let p = pag.peca { estala(); p.seguraCentro(); return }; if pag.tipo == .tocando { if !Livros.eu.ligado, let x = Tocador.eu.atual { estala(); vai(opcoes(x)) }; return }; if case .lista = pag.tipo, pag.itens.indices.contains(pag.sel), let f = pag.itens[pag.sel].segura { estala(); f() } }
    func menu() { mexeu(); estala(); if let p = pag.peca { if p.prende || p.menu() { return }; if pilha.count > 1 { p.some() } }; if pag.tipo == .tocando { poeModo(.volume) }; if pilha.count > 1 { indo = false; withAnimation(.easeOut(duration: 0.24)) { _ = pilha.removeLast() }; if let m = pag.monta, pag.itens.count < 300 { let i = pilha.count - 1; pilha[i].itens = m(); pilha[i].sel = min(pilha[i].sel, max(0, pilha[i].itens.count - 1)); ajeita() } } }
    func seguraMenu() { mexeu(); estala(); if pag.peca?.prende == true { return }; poeModo(.volume); for p in pilha { p.peca?.some() }; if pilha.count > 1 { indo = false; withAnimation(.easeOut(duration: 0.24)) { pilha.removeSubrange(1...) } } }
    func tocaPausa() { mexeu(); estala(); if pag.peca?.toca() == true { return }; if Livros.eu.ligado { Livros.eu.alterna() } else { Tocador.eu.alterna() } }
    func proxima() { mexeu(); estala(); if pag.peca?.lado(1) == true { return }; procura = nil; if Livros.eu.ligado { Livros.eu.pula(30) } else { Tocador.eu.proxima() } }
    func volta() { mexeu(); estala(); if pag.peca?.lado(-1) == true { return }; procura = nil; if Livros.eu.ligado { Livros.eu.pula(-15) } else { Tocador.eu.volta() } }
    /// Segurar pra frente ou pra trás corre a música.
    func corre(_ s: Double) { mexeu(); if let p = pag.peca { _ = p.lado(s > 0 ? 1 : -1); return }; if Livros.eu.ligado { Livros.eu.pula(s) } else { Tocador.eu.busca(min(max(0, Relogio.eu.dur - 1), max(0, Relogio.eu.seg + s))) } }

    // MARK: as páginas
    private func vai(_ p: Pag) { indo = true; withAnimation(.easeOut(duration: 0.24)) { pilha.append(p) }; ajeita() }
    private func lista(_ t: String, meio: Bool = false, _ m: @escaping () -> [Item]) -> Pag { Pag(tipo: .lista(meio: meio), t: t, itens: m(), monta: m) }
    /// Sem rede, ou por escolha, só o que está neste iPhone.
    private func aqui(_ l: [Musica]) -> [Musica] { soDaqui || (!Casa.demo && !Rede.eu.temRede) ? l.filter { Baixados.eu.arquivo($0.id) != nil } : l }
    private func antes(_ x: String, _ y: String) -> Bool { x.localizedStandardCompare(y) == .orderedAscending }
    func agora() { if pag.tipo != .tocando { vai(Pag(tipo: .tocando, t: tr("Now Playing", "Tocando agora"))) } }
    private func flow() { albuns = Acervo.eu.albuns.filter { !aqui(Acervo.eu.m($0.l)).isEmpty }.sorted { $0.a != $1.a ? antes($0.a, $1.a) : $0.y < $1.y }; if let x = Tocador.eu.atual, let i = albuns.firstIndex(where: { $0.k == x.k }) { foco = i } else { foco = min(foco, max(0, albuns.count - 1)) } }
    func preparaFlow() { flow() }
    private func abreFlow() { flow(); vai(Pag(tipo: .flow, t: "Cover Flow")) }

    private func raiz() -> Pag { lista("iPod", meio: true) { [self] in self.menuRaiz().filter { !self.some.contains($0.0) }.map(\.1) } }
    /// O menu principal, na ordem do iPod. A primeira coluna é o nome guardado, pra esconder nos Ajustes.
    private func menuRaiz() -> [(String, Item)] {
        var l: [(String, Item)] = [("musica", Item(t: tr("Music", "Música")) { self.vai(self.musica()) }), ("videos", Item(t: tr("Videos", "Vídeos"), ic: "film") { self.abre(FotosIpod(video: true), tr("Videos", "Vídeos")) }), ("fotos", Item(t: tr("Photos", "Fotos"), ic: "photo.on.rectangle.angled") { self.abre(FotosIpod(video: false), tr("Photos", "Fotos")) })]
        if !Livros.eu.l.isEmpty { l.append(("livros", Item(t: "Audiobooks", ic: "book") { self.vai(self.livros()) })) }
        l += [("extras", Item(t: "Extras", ic: "clock") { self.vai(self.extras()) }), ("!ajustes", Item(t: tr("Settings", "Ajustes"), ic: "gearshape") { self.vai(self.ajustes()) }), ("sorteia", Item(t: tr("Shuffle Songs", "Aleatório"), seta: false, ic: "shuffle") { self.embaralha(tr("Songs", "Músicas"), Acervo.eu.musicas) })]
        if Tocador.eu.atual != nil || Livros.eu.ligado { l.append(("!agora", Item(t: tr("Now Playing", "Tocando agora"), ic: "agora") { self.agora() })) }
        return l + [("!sai", Item(t: tr("Back to Overtone", "Voltar pro Overtone"), seta: false, ic: "iphone") { self.sai() })]
    }
    private func musica() -> Pag { lista(tr("Music", "Música"), meio: true) { [self] in self.menuMusica().filter { !self.some.contains($0.0) }.map(\.1) } }
    private func menuMusica() -> [(String, Item)] { [
        ("m.flow", Item(t: "Cover Flow") { self.abreFlow() }), ("m.genio", Item(t: "Genius") { self.vai(self.genius()) }), ("m.mixes", Item(t: "Genius Mixes") { self.vai(self.mixes()) }),
        ("m.playlists", Item(t: "Playlists") { self.vai(self.playlists()) }), ("m.artistas", Item(t: tr("Artists", "Artistas")) { self.vai(self.artistas()) }),
        ("m.albuns", Item(t: tr("Albums", "Álbuns")) { self.vai(self.discos(tr("Albums", "Álbuns")) { Acervo.eu.albuns.sorted { self.antes($0.t, $1.t) } }) }),
        ("m.coletaneas", Item(t: tr("Compilations", "Coletâneas")) { self.vai(self.discos(tr("Compilations", "Coletâneas")) { Acervo.eu.albuns.filter { Set(Acervo.eu.m($0.l).map(\.p)).count > 2 }.sorted { self.antes($0.t, $1.t) } }) }),
        ("m.musicas", Item(t: tr("Songs", "Músicas")) { self.vai(self.musicas(tr("Songs", "Músicas")) { Acervo.eu.musicas.sorted { self.antes($0.t, $1.t) } }) }),
        ("m.generos", Item(t: tr("Genres", "Gêneros")) { self.vai(self.lista(tr("Genres", "Gêneros")) { Acervo.eu.generos.map { g in Item(t: g.t) { self.vai(self.musicas(g.t) { Acervo.eu.m(g.l) }) } } }) }),
        ("m.busca", Item(t: tr("Search", "Buscar"), ic: "magnifyingglass") { self.abre(BuscaIpod { self.vai(self.achados($0)) }, tr("Search", "Buscar")) }),
    ] }
    private func abre(_ p: any PecaIpod, _ t: String) { vai(Pag(tipo: .peca, t: t, peca: p)) }
    private func achados(_ t: String) -> Pag {
        lista("“" + t + "”") { [self] in
            let a = Acervo.eu, ar = a.artistas.filter { $0.n.localizedStandardContains(t) }.prefix(20), al = a.albuns.filter { $0.t.localizedStandardContains(t) }.prefix(30), mu = self.aqui(a.musicas.filter { $0.t.localizedStandardContains(t) || $0.a.localizedStandardContains(t) })
            return ar.map { o in Item(t: o.n, s: tr("Artist", "Artista"), c: o.c) { self.vai(self.umArtista(o)) } } + al.map { o in Item(t: o.t, s: tr("Album", "Álbum") + " \u{2022} " + o.a, c: o.c) { self.vai(self.musicas(o.t) { Acervo.eu.m(o.l) }) } } + mu.prefix(100).enumerated().map { i, x in Item(t: x.t, s: x.a, seta: false, c: x.c, segura: { self.vai(self.opcoes(x)) }) { Tocador.eu.toca(Array(mu.prefix(100)), i, de: t); self.agora() } }
        }
    }

    // MARK: Genius, estrelas e On-The-Go
    /// O que o iPod abria ao segurar o meio numa música.
    private func opcoes(_ x: Musica) -> Pag {
        lista(x.t) { [self] in
            let a = Acervo.eu, na = self.naHora.contains(x.id), fav = a.favoritas.contains(x.id); var l = [
                Item(t: tr("Start Genius", "Começar o Genius")) { Task { let q = await a.parecidas([x.id], 24); if q.isEmpty { Recado.eu.diz(tr("Not enough songs like this one", "Faltam músicas parecidas")); return }; self.genio = [x] + q; if self.pag.t == x.t { self.vai(self.genius()) } } },
                Item(t: na ? tr("Remove from On-The-Go", "Tirar do On-The-Go") : tr("Add to On-The-Go", "Pôr no On-The-Go"), seta: false) { if na { self.naHora.removeAll { $0 == x.id } } else { self.naHora.append(x.id) }; self.menu() },
                Item(t: tr("Play Next", "Tocar em seguida"), seta: false) { Tocador.eu.seguida([x]); self.menu() },
                Item(t: fav ? tr("Remove from Favorites", "Tirar das favoritas") : tr("Add to Favorites", "Pôr nas favoritas"), seta: false) { a.favorita(x); self.menu() }]
            if let o = a.album(x) { l.append(Item(t: tr("Browse Album", "Ver o álbum")) { self.vai(self.musicas(o.t) { Acervo.eu.m(o.l) }) }) }
            if let o = a.porArtista[x.p] { l.append(Item(t: tr("Browse Artist", "Ver o artista")) { self.vai(self.umArtista(o)) }) }
            return l + [Item(t: tr("Song Info", "Sobre a música")) { self.vai(self.sobre(x)) }, Item(t: tr("Cancel", "Cancelar"), seta: false) { self.menu() }]
        }
    }
    private func sobre(_ x: Musica) -> Pag {
        lista(tr("Song Info", "Sobre a música")) { [self] in
            var l = [(tr("Quality", "Qualidade"), x.at ? "Dolby Atmos" : x.f), (tr("Length", "Duração"), relogio(x.s)), (tr("Plays", "Tocou"), "\(Acervo.eu.vezes[x.id] ?? 0)"), (tr("Rating", "Nota"), String(repeating: "★", count: self.estrelas[x.id] ?? 0)), (tr("On this iPhone", "Neste iPhone"), Baixados.eu.arquivo(x.id) != nil ? tr("Yes", "Sim") : tr("No", "Não"))]
            if x.y > 0 { l.insert((tr("Year", "Ano"), String(x.y)), at: 1) }; if x.n > 0 { l.insert((tr("Track", "Faixa"), String(x.n)), at: 1) }
            return l.map { Item(t: $0.0, v: $0.1.isEmpty ? "–" : $0.1, seta: false) {} }
        }
    }
    private func genius() -> Pag {
        lista("Genius") { [self] in
            let q = self.genio; if q.isEmpty { return [Item(t: tr("Hold the center on a song", "Segure o meio numa música"), seta: false) {}] }
            return q.enumerated().map { i, x in Item(t: x.t, s: x.a, seta: false, segura: { self.vai(self.opcoes(x)) }) { Tocador.eu.toca(q, i, de: "Genius"); self.agora() } } + [Item(t: tr("Save Playlist", "Salvar playlist"), s: tr("\(q.count) songs", "\(q.count) músicas"), seta: false) { self.salva("Genius: " + (q.first?.t ?? ""), q.map(\.id)) }]
        }
    }
    private func salva(_ n: String, _ l: [String], _ depois: @escaping () -> Void = {}) { Task { if await Acervo.eu.fazPlaylist(n, l) != nil { depois(); Recado.eu.diz(tr("Playlist saved", "Playlist salva")); atualiza() } } }
    private func onTheGo() -> Pag {
        lista("On-The-Go") { [self] in
            let q = Acervo.eu.m(self.naHora); if q.isEmpty { return [Item(t: tr("Hold the center on a song", "Segure o meio numa música"), seta: false) {}] }
            return q.enumerated().map { i, x in Item(t: x.t, s: x.a, seta: false, segura: { self.vai(self.opcoes(x)) }) { Tocador.eu.toca(q, i, de: "On-The-Go"); self.agora() } } + [
                Item(t: tr("Save Playlist", "Salvar playlist"), s: tr("\(q.count) songs", "\(q.count) músicas"), seta: false) { self.salva("On-The-Go", q.map(\.id)) { self.naHora = [] } }, Item(t: tr("Clear Playlist", "Esvaziar"), s: " ", seta: false) { self.naHora = []; self.menu(); self.atualiza() }]
        }
    }
    private func mixes() -> Pag { lista("Genius Mixes") { [self] in Acervo.eu.mixes.map { m in Item(t: m.t, segura: { self.embaralha(m.t, Acervo.eu.m(m.l)) }) { self.vai(self.musicas(m.t) { Acervo.eu.m(m.l) }) } } } }

    /// Segurar o botão do meio numa playlist já toca ela misturada.
    private func embaralha(_ t: String, _ l: [Musica]) { let q = aqui(l); if q.isEmpty { return }; Tocador.eu.mistura(q, de: t); agora() }
    private func musicas(_ t: String, _ l: @escaping () -> [Musica]) -> Pag {
        lista(t) { [self] in
            let q = self.aqui(l()), m = q.count < 2 ? [] : [Item(t: tr("Shuffle", "Aleatório"), s: tr("\(q.count) songs", "\(q.count) músicas"), seta: false) { Tocador.eu.mistura(q, de: t); self.agora() }]
            return m + q.enumerated().map { i, x in Item(t: x.t, s: x.a, seta: false, segura: { self.vai(self.opcoes(x)) }) { Tocador.eu.toca(q, i, de: t); self.agora() } } }
    }
    private func discos(_ t: String, _ l: @escaping () -> [Album]) -> Pag {
        lista(t) { [self] in l().filter { !self.aqui(Acervo.eu.m($0.l)).isEmpty }.map { o in Item(t: o.t, s: o.a, c: o.c) { self.vai(self.musicas(o.t) { Acervo.eu.m(o.l) }) } } }
    }
    private func playlists() -> Pag {
        lista("Playlists") { [self] in
            let a = Acervo.eu; var l: [Item] = []
            if !a.ordemFav.isEmpty { l.append(Item(t: tr("Favorite songs", "Favoritas")) { self.vai(self.musicas(tr("Favorite songs", "Favoritas")) { Acervo.eu.m(Acervo.eu.ordemFav.reversed()) }) }) }
            let prontas: [(String, () -> [Musica])] = [
                (tr("My Top Rated", "Mais bem avaliadas"), { let e = Ipod.eu.estrelas; return Acervo.eu.musicas.filter { (e[$0.id] ?? 0) > 3 }.sorted { (e[$0.id] ?? 0) > (e[$1.id] ?? 0) } }),
                (tr("Recently Added", "Adicionadas há pouco"), { Array(Acervo.eu.musicas.sorted { $0.d > $1.d }.prefix(100)) }),
                (tr("Recently Played", "Tocadas há pouco"), { Array(Acervo.eu.m(Acervo.eu.recentes).prefix(100)) }),
                (tr("Top 25 Most Played", "As 25 mais tocadas"), { let v = Acervo.eu.vezes; return Array(Acervo.eu.musicas.filter { (v[$0.id] ?? 0) > 0 }.sorted { (v[$0.id] ?? 0) > (v[$1.id] ?? 0) }.prefix(25)) })]
            l += prontas.map { n, f in Item(t: n, segura: { self.embaralha(n, f()) }) { self.vai(self.musicas(n, f)) } }
            return l + a.playlists.map { p in Item(t: p.n, segura: { self.embaralha(p.n, Acervo.eu.m(p.l)) }) { self.vai(self.musicas(p.n) { Acervo.eu.m(p.l) }) } } + [Item(t: "On-The-Go") { self.vai(self.onTheGo()) }]
        }
    }
    private func artistas() -> Pag { lista(tr("Artists", "Artistas")) { [self] in Acervo.eu.artistas.filter { !self.aqui(Acervo.eu.m($0.l)).isEmpty }.sorted { self.antes($0.n, $1.n) }.map { o in Item(t: o.n) { self.vai(self.umArtista(o)) } } } }
    private func umArtista(_ o: Artista) -> Pag {
        let d = Acervo.eu.albuns.filter { $0.a == o.n }.sorted { $0.y < $1.y }; if d.count < 2 { return musicas(o.n) { Acervo.eu.m(o.l) } }
        return lista(o.n) { [self] in [Item(t: tr("All Songs", "Todas as músicas"), s: o.n, c: o.c) { self.vai(self.musicas(o.n) { Acervo.eu.m(o.l) }) }] + d.map { q in Item(t: q.t, s: q.y > 0 ? String(q.y) : q.a, c: q.c) { self.vai(self.musicas(q.t) { Acervo.eu.m(q.l) }) } } }
    }
    private func livros() -> Pag { lista("Audiobooks") { [self] in Livros.eu.l.map { m in Item(t: m.t, s: m.a.isEmpty ? " " : m.a, v: m.feito > 0 ? "\(Int(m.feito * 100))%" : "", c: m.capa ? "lv:" + m.id : "") { Livros.eu.continua(m.id); self.agora() } } } }

    /// Uma linha que troca de valor a cada clique.
    private func troca(_ t: String, _ v: String, _ f: @escaping () -> Void) -> Item { Item(t: t, v: v, seta: false) { f(); self.atualiza() } }
    /// Uma lista em que uma linha tem o ✓.
    private func escolhe(_ t: String, _ n: @escaping () -> [String], _ qual: @escaping () -> Int, _ poe: @escaping (Int) -> Void) -> Pag { var p = lista(t) { [self] in n().enumerated().map { i, x in self.troca(x, qual() == i ? "✓" : "") { poe(i) } } }; p.sel = max(0, min(p.itens.count - 1, qual())); return p }
    private static let luzes = [2, 5, 10, 15, 20, 30, 0]
    /// Os nomes do iPod, com as cinco faixas do nosso equalizador (60, 230, 910, 3,6 k e 12 k).
    private static let eqs: [(String, [Double])] = [("Acoustic", [4.9, 1.5, 2, 4, 2.5]), ("Bass Booster", [4.5, 2.7, 0, 0, 0]), ("Bass Reducer", [-4.5, -2.7, 0, 0, 0]), ("Classical", [4.3, 2.6, -1.5, 1.5, 3.5]), ("Dance", [6, 1, 3.2, 4.7, 1.5]), ("Deep", [3.4, 1.4, 2.6, -1.6, -4.2]), ("Electronic", [3.7, 0, 1.2, 1.2, 4.5]), ("Flat", [0, 0, 0, 0, 0]), ("Hip-Hop", [4.1, 2.4, -1, 0, 2.6]), ("Jazz", [2.9, 2, -1.5, 1.2, 3.4]), ("Latin", [2.8, 0, -1.5, -0.3, 4]), ("Loudness", [3.8, 0, -0.5, -4, 3.5]), ("Lounge", [-1.4, 1.6, 2.7, -1.2, 1.6]), ("Piano", [1.9, 2.4, 1.7, 4.3, 3.2]), ("Pop", [-1, 2, 4, 0.3, -1.3]), ("R & B", [6.8, 1.6, -1.6, 2.6, 3.4]), ("Rock", [4, 1.7, -1, 2.3, 4]), ("Small Speakers", [4.3, 2.6, 0.1, -2.4, -4]), ("Spoken Word", [-0.5, 0.7, 4.5, 4.3, 1.2]), ("Treble Booster", [0, 0, 1, 3.4, 4.9]), ("Treble Reducer", [0, 0, -1, -3.4, -4.9]), ("Vocal Booster", [-3, 1.2, 3.8, 1.8, -0.8])]
    /// Qual está ligado. Se os ajustes foram mexidos no app, é "Overtone".
    private var qualEq: Int { if !Equaliza.eu.liga { return 0 }; return Self.eqs.indices.contains(eq - 1) && Self.eqs[eq - 1].1 == Equaliza.eu.g ? eq : -1 }
    private func ajustes() -> Pag {
        lista(tr("Settings", "Ajustes")) { [self] in
            let nao = tr("Off", "Não"), q = self.qualEq, vel = [80, 100, 125], nomeVel = [tr("Slower", "Devagar"), "Normal", tr("Faster", "Rápido")], livro = Livros.eu.atual ?? Livros.eu.l.first
            var l = [
                Item(t: tr("About", "Sobre")) { self.vai(self.info()) },
                self.troca(tr("Shuffle", "Aleatório"), Tocador.eu.misturado ? tr("Songs", "Músicas") : nao) { if Tocador.eu.atual != nil { Tocador.eu.alternaMistura() } },
                self.troca(tr("Repeat", "Repetir"), [nao, tr("All", "Todas"), tr("One", "Uma")][Tocador.eu.repete]) { Tocador.eu.poeRepete((Tocador.eu.repete + 1) % 3) },
                Item(t: tr("Main Menu", "Menu principal")) { self.vai(self.quais(tr("Main Menu", "Menu principal"), self.menuRaiz)) },
                Item(t: tr("Music Menu", "Menu de música")) { self.vai(self.quais(tr("Music Menu", "Menu de música"), self.menuMusica)) },
                Item(t: tr("Volume Limit", "Limite de volume"), v: self.limite >= 1 ? nao : "\(Int((self.limite * 100).rounded()))%") { self.abre(BarraValor(self.limite, de: "speaker.fill", ate: "speaker.wave.3.fill", diz: tr("The iPhone buttons stop here too", "Os botões do iPhone também param aqui")) { self.limite = $0 }, tr("Volume Limit", "Limite de volume")) },
                Item(t: tr("Backlight", "Luz da tela"), v: self.espera == 0 ? tr("Always On", "Sempre") : "\(self.espera) s") { self.vai(self.escolhe(tr("Backlight", "Luz da tela"), { Self.luzes.map { $0 == 0 ? tr("Always On", "Sempre acesa") : tr("\($0) Seconds", "\($0) segundos") } }, { Self.luzes.firstIndex(of: self.espera) ?? 5 }) { self.espera = Self.luzes[$0] }) },
                Item(t: tr("Brightness", "Brilho")) { self.abre(BarraValor(Double(self.tela?.brightness ?? 0.5), de: "sun.min.fill", ate: "sun.max.fill") { self.tela?.brightness = $0 }, tr("Brightness", "Brilho")) }]
            if let m = livro { l.append(self.troca("Audiobooks", m.vel < 100 ? nomeVel[0] : m.vel > 100 ? nomeVel[2] : nomeVel[1]) { let i = m.vel < 100 ? 0 : m.vel > 100 ? 2 : 1; Livros.eu.velocidade(vel[(i + 1) % 3]) }) }
            return l + [
                Item(t: "EQ", v: q == 0 ? nao : q < 0 ? "Overtone" : Self.eqs[q - 1].0) { self.vai(self.escolhe("EQ", { [tr("Off", "Não")] + Self.eqs.map(\.0) }, { self.qualEq }) { i in self.eq = i; if i > 0 { Equaliza.eu.g = Self.eqs[i - 1].1 }; if Equaliza.eu.liga != (i > 0) { Equaliza.eu.liga = i > 0 } }) },
                self.troca(tr("Clicker", "Clique"), [tr("Vibration", "Vibração"), tr("Sound", "Som"), nao][min(2, self.clique)]) { self.clique = (self.clique + 1) % 3 },
                Item(t: tr("Date & Time", "Data e hora")) { self.vai(self.lista(tr("Date & Time", "Data e hora")) { [
                    self.troca(tr("Time", "Hora"), self.hora24 ? "24 h" : "12 h") { self.hora24.toggle() }, self.troca(tr("Time in Title", "Hora no alto"), self.horaNoAlto ? tr("On", "Sim") : tr("Off", "Não")) { self.horaNoAlto.toggle() }] }) },
                Item(t: tr("Themes", "Temas")) { self.vai(self.temas()) },
                self.troca(tr("Size", "Tamanho"), self.cheio ? tr("Full screen", "Tela inteira") : tr("Actual", "Real")) { self.cheio.toggle() },
                self.troca(tr("Background", "Fundo"), self.fundoPreto ? tr("Black", "Preto") : "Auto") { self.fundoPreto.toggle() },
                self.troca(tr("Show", "Mostrar"), self.soDaqui ? tr("On this iPhone", "Neste iPhone") : tr("Everything", "Tudo")) { self.soDaqui.toggle() },
                Item(t: tr("Copy to iPhone", "Copiar pro iPhone")) { self.vai(self.espaco()) },
                self.troca(tr("Language", "Idioma"), Lingua.en ? "English" : "Português") { let n = Lingua.en ? "pt" : "en"; Lingua.escolha = n; Task { await Acervo.eu.trocaLingua(); Caminho.eu.lingua = n; self.seguraMenu(); self.atualiza() } },
                Item(t: tr("Legal", "Licenças")) { self.abre(TextoIpod((try? String(contentsOf: Bundle.main.url(forResource: "Licencas", withExtension: "txt")!, encoding: .utf8)) ?? ""), tr("Legal", "Licenças")) },
                Item(t: tr("Reset Settings", "Restaurar ajustes")) { self.vai(self.lista(tr("Reset Settings", "Restaurar ajustes")) { [Item(t: tr("Cancel", "Cancelar"), seta: false) { self.menu() }, Item(t: tr("Reset", "Restaurar"), seta: false) { self.zera(); self.menu(); self.atualiza() }] }) },
            ]
        }
    }
    /// Só os ajustes: notas, On-The-Go, relógios e alarmes ficam.
    private func zera() { corpo = 0; cheio = false; fundoPreto = false; clique = 0; espera = 30; soDaqui = false; limite = 1; horaNoAlto = false; hora24 = true; some = []; eq = 0; if Equaliza.eu.liga { Equaliza.eu.liga = false } }
    /// O que aparece no menu. O que começa com "!" fica sempre.
    private func quais(_ t: String, _ l: @escaping () -> [(String, Item)]) -> Pag { lista(t) { [self] in l().filter { !$0.0.hasPrefix("!") }.map { k, x in self.troca(x.t, self.some.contains(k) ? "" : "✓") { if self.some.remove(k) == nil { self.some.insert(k) } } } } }
    private func info() -> Pag {
        lista(tr("About", "Sobre")) { let u = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]), a = Acervo.eu
            return [(tr("Songs", "Músicas"), "\(a.musicas.count)"), (tr("Albums", "Álbuns"), "\(a.albuns.count)"), (tr("Artists", "Artistas"), "\(a.artistas.count)"), ("Playlists", "\(a.playlists.count)"), (tr("On this iPhone", "Neste iPhone"), "\(Baixados.eu.tem.count)"), (tr("Capacity", "Capacidade"), "\((u?.volumeTotalCapacity ?? 0) / 1_000_000_000) GB"), (tr("Available", "Livre"), "\((u?.volumeAvailableCapacityForImportantUsage ?? 0) / 1_000_000_000) GB"), (tr("Version", "Versão"), Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")].map { Item(t: $0.0, v: $0.1, seta: false) {} } }
    }

    // MARK: Extras
    /// 12 ou 24 horas, no idioma do app.
    var local: Locale { Locale(identifier: (Lingua.en ? "en_US" : "pt_BR") + (hora24 ? "@hours=h23" : "@hours=h12")) }
    static func horaCurta(_ h: Int, _ m: Int) -> String { eu.hora24 ? String(format: "%02d:%02d", h, m) : String(format: "%d:%02d %@", h % 12 == 0 ? 12 : h % 12, m, h < 12 ? "AM" : "PM") }
    private func extras() -> Pag {
        lista("Extras", meio: true) { [self] in [
            Item(t: tr("Clocks", "Relógios"), ic: "clock") { self.abre(RelogiosIpod.eu, tr("Clocks", "Relógios")) },
            Item(t: tr("Calendars", "Calendário"), ic: "calendar") { self.abre(CalendarioIpod(), tr("Calendars", "Calendário")) },
            Item(t: tr("Contacts", "Contatos"), ic: "person.crop.square") { self.vai(self.agenda()); Task { if let l = await leContatos() { self.contatos = l } else { self.semContatos = true }; self.atualiza() } },
            Item(t: tr("Alarms", "Alarmes"), ic: "alarm") { AlarmesIpod.eu.arruma(); self.vai(self.alarmes()) },
            Item(t: tr("Games", "Jogos"), ic: "gamecontroller") { self.vai(self.jogos()) },
            Item(t: tr("Notes", "Notas"), ic: "note.text") { self.vai(self.notas()) },
            Item(t: tr("Screen Lock", "Trava de tela"), ic: "lock") { self.vai(self.travas()) },
            Item(t: tr("Stopwatch", "Cronômetro"), ic: "stopwatch") { self.abre(CronoIpod.eu, tr("Stopwatch", "Cronômetro")) },
        ] }
    }
    private func jogos() -> Pag { lista(tr("Games", "Jogos"), meio: true) { [self] in [Item(t: "Brick", ic: "square.grid.3x2.fill") { self.abre(BrickIpod(), "Brick") }, Item(t: "Music Quiz", ic: "music.note.list") { self.abre(QuizIpod(), "Music Quiz") }, Item(t: tr("Solitaire", "Paciência"), ic: "suit.spade.fill") { self.abre(PacienciaIpod(), tr("Solitaire", "Paciência")) }] } }
    private func agenda() -> Pag {
        lista(tr("Contacts", "Contatos")) { [self] in
            if self.semContatos { return [Item(t: tr("Allow Contacts in iPhone Settings", "Permita os Contatos nos Ajustes"), seta: false) {}] }
            return (self.contatos ?? []).map { c in Item(t: c.n) { self.vai(self.lista(c.n) { ((c.org.isEmpty || c.org == c.n ? [] : [(tr("company", "empresa"), c.org)]) + c.l).map { Item(t: $0.1, s: $0.0.isEmpty ? " " : $0.0, seta: false) {} } }) } }
        }
    }
    func abreDia(_ t: String, _ l: [(String, String)]?) { vai(lista(t) { l.map { q in q.isEmpty ? [Item(t: tr("No Events", "Nada marcado"), seta: false) {}] : q.map { Item(t: $0.0, s: $0.1, seta: false) {} } } ?? [Item(t: tr("Allow Calendars in iPhone Settings", "Permita o Calendário nos Ajustes"), seta: false) {}] }) }
    func opcoesRelogio(_ z: String, podeTirar: Bool) {
        vai(lista(RelogiosIpod.nome(z)) { [self] in
            [Item(t: tr("Add", "Adicionar")) { self.vai(self.regioes()) }] + (podeTirar ? [Item(t: tr("Delete", "Apagar"), seta: false) { RelogiosIpod.eu.tira(z); self.menu() }] : []) + [Item(t: tr("Cancel", "Cancelar"), seta: false) { self.menu() }]
        })
    }
    private func regioes() -> Pag {
        let g = Dictionary(grouping: TimeZone.knownTimeZoneIdentifiers.filter { $0.contains("/") }) { String($0.split(separator: "/")[0]) }
        return lista(tr("Region", "Região")) { [self] in g.keys.sorted().map { r in Item(t: r) { self.vai(self.lista(r) { (g[r] ?? []).sorted { self.antes(RelogiosIpod.nome($0), RelogiosIpod.nome($1)) }.map { z in Item(t: RelogiosIpod.nome(z), seta: false) { RelogiosIpod.eu.poe(z); self.volta(3) } } }) } } }
    }
    /// Fecha várias páginas de uma vez.
    private func volta(_ n: Int) { indo = false; withAnimation(.easeOut(duration: 0.24)) { pilha.removeLast(min(n, pilha.count - 1)) }; atualiza() }
    private func alarmes() -> Pag {
        lista(tr("Alarms", "Alarmes")) { [self] in
            let s = Sono.eu.ate.map { max(1, Int(($0.timeIntervalSinceNow / 60).rounded())) } ?? 0
            return [Item(t: tr("Create Alarm", "Criar alarme")) { let a = AlarmeIpod(); AlarmesIpod.eu.poe(a); self.atualiza(); self.vai(self.alarme(a.id)) }, self.troca(tr("Sleep Timer", "Parar sozinho"), s == 0 ? tr("Off", "Não") : "\(s) min") { let l = [15, 30, 60, 90, 120]; if let n = l.first(where: { $0 > s + 1 }) { Sono.eu.poe(n) } else { Sono.eu.tira() } }]
                + AlarmesIpod.eu.l.map { a in Item(t: a.hora + "  " + AlarmesIpod.reps[a.rep], v: a.liga ? tr("On", "Sim") : tr("Off", "Não")) { self.vai(self.alarme(a.id)) } }
        }
    }
    private func alarme(_ id: UUID) -> Pag {
        lista(tr("Alarm", "Alarme")) { [self] in
            guard let a = AlarmesIpod.eu.l.first(where: { $0.id == id }) else { return [] }; let poe: ((inout AlarmeIpod) -> Void) -> Void = { f in var b = a; f(&b); AlarmesIpod.eu.poe(b) }
            return [
                self.troca(tr("Alarm", "Alarme"), a.liga ? tr("On", "Sim") : tr("Off", "Não")) { poe { $0.liga.toggle() } },
                Item(t: tr("Time", "Hora"), v: a.hora) { self.abre(HoraIpod(a.h, a.m) { h, m in poe { $0.h = h; $0.m = m; $0.liga = true }; self.atualiza() }, tr("Time", "Hora")) },
                self.troca(tr("Repeat", "Repetir"), AlarmesIpod.reps[a.rep]) { poe { $0.rep = ($0.rep + 1) % 4 } },
                Item(t: tr("Delete", "Apagar"), seta: false) { AlarmesIpod.eu.tira(a); self.menu(); self.atualiza() },
            ]
        }
    }
    private var textos: [String] { get { UserDefaults.standard.stringArray(forKey: "ipodNotas") ?? [] } set { UserDefaults.standard.set(newValue, forKey: "ipodNotas") } }
    private func notas() -> Pag {
        lista(tr("Notes", "Notas")) { [self] in
            self.textos.enumerated().map { i, t in Item(t: t.split(whereSeparator: \.isNewline).first.map(String.init) ?? t, segura: { self.vai(self.lista(tr("Delete note?", "Apagar a nota?")) { [Item(t: tr("Cancel", "Cancelar"), seta: false) { self.menu() }, Item(t: tr("Delete", "Apagar"), seta: false) { if self.textos.indices.contains(i) { self.textos.remove(at: i) }; self.menu(); self.atualiza() }] }) }) { self.abre(TextoIpod(t), tr("Note", "Nota")) } }
                + [Item(t: tr("Paste from iPhone", "Colar do iPhone"), seta: false) { if let t = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { self.textos.insert(String(t.prefix(20_000)), at: 0); self.atualiza() } else { Recado.eu.diz(tr("Copy some text first", "Copie um texto antes")) } }]
        }
    }
    private func travas() -> Pag {
        lista(tr("Screen Lock", "Trava de tela")) { [self] in
            let tem = !SegredoIpod.guardado.isEmpty, nova = { self.abre(SegredoIpod(.nova) { self.volta(1) }, tr("Screen Lock", "Trava de tela")) }
            return tem ? [Item(t: tr("Lock", "Trancar")) { self.abre(SegredoIpod(.trancado), tr("Screen Lock", "Trava de tela")) }, Item(t: tr("Change Combination", "Trocar a combinação")) { nova() }] : [Item(t: tr("Set Combination", "Criar combinação")) { nova() }]
        }
    }
    private func temas() -> Pag { lista(tr("Themes", "Temas")) { [self] in [tr("Silver", "Prata"), tr("Black", "Preto"), "Red Edition"].enumerated().map { i, n in self.troca(n, self.corpo == i ? "✓" : "") { self.corpo = i } } } }
    private func espaco() -> Pag {
        lista(tr("Storage", "Espaço")) { [self] in
            let b = Baixados.eu, a = Acervo.eu, vindo = b.indo.count + b.fila.count, livre = (try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? 0
            var l = [Item(t: tr("Songs here", "Músicas aqui"), v: "\(b.tem.count)", seta: false) {}, Item(t: tr("Free", "Livre"), v: "\(livre / 1_000_000_000) GB", seta: false) {}]
            if vindo > 0 { l.append(self.troca(tr("Copying", "Copiando"), "\(vindo)") {}) }
            return l + [Item(t: tr("Copy favorites", "Copiar favoritas")) { self.vai(self.copia(a.m(a.ordemFav))) }, Item(t: tr("Copy all songs", "Copiar todas")) { self.vai(self.copia(a.musicas)) }]
        }
    }
    private func copia(_ l: [Musica]) -> Pag { lista(l.count == 1 ? tr("Copy 1 song?", "Copiar 1 música?") : tr("Copy \(l.count) songs?", "Copiar \(l.count) músicas?")) { [self] in [Item(t: tr("Cancel", "Cancelar"), seta: false) { self.menu() }, Item(t: tr("Copy", "Copiar"), seta: false) { Baixados.eu.baixa(l); self.menu(); self.atualiza() }] } }

    /// Abre numa página, pra fotografar.
    func finge(_ q: String) {
        corpo = q == "ipodpreto" ? 1 : q == "ipodverm" ? 2 : 0; cheio = q == "ipodcheio" || q == "ipodverm"; ligado = true; trava = q == "ipodtoca"; pilha = [raiz()]
        switch q { case "ipodtoca", "ipodpreto", "ipodcheio": agora(); case "ipodflow", "ipodverm": abreFlow(); case "ipodmusicas": vai(musica()); vai(musicas(tr("Songs", "Músicas")) { Acervo.eu.musicas.sorted { self.antes($0.t, $1.t) } }); pilha[pilha.count - 1].sel = 9; ajeita(); case "ipodajustes": vai(ajustes()); case "ipodlista": vai(playlists()); if let p = Acervo.eu.playlists.first { vai(musicas(p.n) { Acervo.eu.m(p.l) }) }; case "ipodalbuns": vai(discos(tr("Albums", "Álbuns")) { Acervo.eu.albuns }); default: break }
    }
}
