import AudioToolbox
import SwiftUI

/// O modo iPod: o Overtone vira um tocador só de música, com a roda. O corpo é adaptado do ipod-player, de Kerem Ersu (MIT, em Licenças).
@MainActor @Observable final class Ipod {
    static let eu = Ipod()
    enum Tipo: Equatable { case lista(meio: Bool), flow, tocando }
    struct Item { var t: String; var s = ""; var v = ""; var seta = true; var c: String? = nil; var segura: (() -> Void)? = nil; let faz: () -> Void }
    struct Pag { let tipo: Tipo, t: String; var itens: [Item] = []; var sel = 0; var topo = 0; var monta: (() -> [Item])? = nil }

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

    private(set) var pilha: [Pag] = []
    private(set) var indo = true
    private(set) var apagado = false
    private(set) var volumeAte = Date.distantPast
    private(set) var letra = ""
    var procura: Double?
    private(set) var albuns: [Album] = []
    var foco = 0
    @ObservationIgnored private var brilho: CGFloat?
    @ObservationIgnored private var relogio: Task<Void, Never>?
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
    func sai() { acende(); relogio?.cancel(); ligado = false; UserDefaults.standard.set(false, forKey: "ipod"); Gira.deixa(Epoca.on); Amigos.eu.segura(false); Amigos.eu.comeca(); Ligados.eu.religa() }
    func abre() { if pilha.isEmpty { pilha = [raiz()] } else { atualiza() }; mexeu() }
    /// A biblioteca chegou, ou algo mudou de valor.
    func atualiza() { for i in pilha.indices { if let m = pilha[i].monta { pilha[i].itens = m(); pilha[i].sel = min(pilha[i].sel, max(0, pilha[i].itens.count - 1)) } }; ajeita() }

    // MARK: a tela apaga sozinha
    func mexeu() {
        relogio?.cancel(); if !ligado || espera == 0 || Casa.demo { return }; let e = espera
        relogio = Task { try? await Task.sleep(for: .seconds(e)); if !Task.isCancelled { apaga() } }
    }
    /// A trava de cima: com ela, a roda e a tela não obedecem.
    var trava = false { didSet { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); mexeu() } }
    /// Se o que está em volta da tela é claro: decide a cor da hora e da bateria do iPhone.
    var claroFora: Bool { cheio ? corpo == 0 : corpo != 0 && !fundoPreto }
    private func apaga() { if apagado || UIApplication.shared.applicationState != .active { return }; brilho = tela?.brightness; apagado = true; tela?.brightness = 0 }
    func acende() { if let b = brilho { tela?.brightness = b; brilho = nil }; apagado = false; mexeu() }
    private var tela: UIScreen? { UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen }.first }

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
            if let p = procura { let d = Livros.eu.ligado ? 0 : Relogio.eu.dur; procura = min(max(0, d - 1), max(0, p + Double(n) * (v > 14 ? 8 : 2))) }
            else { Volume.eu.poe(Volume.eu.v + Double(n) * 0.02); volumeAte = .now + 1.6; someVolume?.cancel(); someVolume = Task { try? await Task.sleep(for: .seconds(1.7)); if !Task.isCancelled { volumeAte = .distantPast } } }
            estala()
        }
    }
    private func mostraLetra(_ t: String) { letra = String(t.prefix(1)).uppercased(); someLetra?.cancel(); someLetra = Task { try? await Task.sleep(for: .milliseconds(700)); if !Task.isCancelled { letra = "" } } }
    private func ajeita() { guard !pilha.isEmpty else { return }; let i = pilha.count - 1, c = cabem; if pilha[i].sel < pilha[i].topo { pilha[i].topo = pilha[i].sel } else if pilha[i].sel >= pilha[i].topo + c { pilha[i].topo = pilha[i].sel - c + 1 }; pilha[i].topo = min(pilha[i].topo, max(0, pilha[i].itens.count - c)) }
    func centro() {
        mexeu(); estala()
        switch pag.tipo {
        case .lista: if pag.itens.indices.contains(pag.sel) { pag.itens[pag.sel].faz() }
        case .flow: if albuns.indices.contains(foco) { let o = albuns[foco]; vai(musicas(o.t, { Acervo.eu.m(o.l) })) }
        case .tocando: if Livros.eu.ligado { return }; if let p = procura { procura = nil; Tocador.eu.busca(p) } else { procura = Relogio.eu.seg }
        }
    }
    func seguraCentro() { mexeu(); if case .lista = pag.tipo, pag.itens.indices.contains(pag.sel), let f = pag.itens[pag.sel].segura { estala(); f() } }
    func menu() { mexeu(); estala(); if procura != nil { procura = nil; return }; if pilha.count > 1 { indo = false; withAnimation(.easeOut(duration: 0.24)) { _ = pilha.removeLast() } } }
    func seguraMenu() { mexeu(); estala(); procura = nil; if pilha.count > 1 { indo = false; withAnimation(.easeOut(duration: 0.24)) { pilha.removeSubrange(1...) } } }
    func tocaPausa() { mexeu(); estala(); if Livros.eu.ligado { Livros.eu.alterna() } else { Tocador.eu.alterna() } }
    func proxima() { mexeu(); estala(); procura = nil; if Livros.eu.ligado { Livros.eu.pula(30) } else { Tocador.eu.proxima() } }
    func volta() { mexeu(); estala(); procura = nil; if Livros.eu.ligado { Livros.eu.pula(-15) } else { Tocador.eu.volta() } }
    /// Segurar pra frente ou pra trás corre a música.
    func corre(_ s: Double) { mexeu(); if Livros.eu.ligado { Livros.eu.pula(s) } else { Tocador.eu.busca(min(max(0, Relogio.eu.dur - 1), max(0, Relogio.eu.seg + s))) } }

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

    private func raiz() -> Pag {
        lista("Overtone", meio: true) { [self] in
            var l = [Item(t: tr("Music", "Música")) { self.vai(self.musica()) }, Item(t: "Cover Flow") { self.abreFlow() }]
            if !Livros.eu.l.isEmpty { l.append(Item(t: "Audiobooks") { self.vai(self.livros()) }) }
            l += [Item(t: tr("Shuffle Songs", "Aleatório"), seta: false) { let q = self.aqui(Acervo.eu.musicas); if q.isEmpty { return }; Tocador.eu.mistura(q, de: tr("Songs", "Músicas")); self.agora() }, Item(t: tr("Settings", "Ajustes")) { self.vai(self.ajustes()) }]
            if Tocador.eu.atual != nil || Livros.eu.ligado { l.append(Item(t: tr("Now Playing", "Tocando agora")) { self.agora() }) }
            l.append(Item(t: tr("Back to Overtone", "Voltar pro Overtone")) { self.sai() })
            return l
        }
    }
    private func musica() -> Pag {
        lista(tr("Music", "Música"), meio: true) { [self] in [
            Item(t: "Playlists") { self.vai(self.playlists()) }, Item(t: tr("Artists", "Artistas")) { self.vai(self.artistas()) },
            Item(t: tr("Albums", "Álbuns")) { self.vai(self.discos(tr("Albums", "Álbuns")) { Acervo.eu.albuns.sorted { self.antes($0.t, $1.t) } }) },
            Item(t: tr("Songs", "Músicas")) { self.vai(self.musicas(tr("Songs", "Músicas")) { Acervo.eu.musicas.sorted { self.antes($0.t, $1.t) } }) },
            Item(t: tr("Genres", "Gêneros")) { self.vai(self.lista(tr("Genres", "Gêneros")) { Acervo.eu.generos.map { g in Item(t: g.t) { self.vai(self.musicas(g.t) { Acervo.eu.m(g.l) }) } } }) },
            Item(t: tr("Most Played", "Mais tocadas")) { self.vai(self.musicas(tr("Most Played", "Mais tocadas")) { let v = Acervo.eu.vezes; return Array(Acervo.eu.musicas.filter { (v[$0.id] ?? 0) > 0 }.sorted { (v[$0.id] ?? 0) > (v[$1.id] ?? 0) }.prefix(100)) }) },
        ] }
    }
    /// Segurar o botão do meio numa playlist já toca ela misturada.
    private func embaralha(_ t: String, _ l: [Musica]) { let q = aqui(l); if q.isEmpty { return }; Tocador.eu.mistura(q, de: t); agora() }
    private func musicas(_ t: String, _ l: @escaping () -> [Musica]) -> Pag {
        lista(t) { [self] in
            let q = self.aqui(l()), m = q.count < 2 ? [] : [Item(t: tr("Shuffle", "Aleatório"), s: tr("\(q.count) songs", "\(q.count) músicas"), seta: false) { Tocador.eu.mistura(q, de: t); self.agora() }]
            return m + q.enumerated().map { i, x in Item(t: x.t, s: x.a, seta: false, segura: { Tocador.eu.seguida([x]) }) { Tocador.eu.toca(q, i, de: t); self.agora() } } }
    }
    private func discos(_ t: String, _ l: @escaping () -> [Album]) -> Pag {
        lista(t) { [self] in l().filter { !self.aqui(Acervo.eu.m($0.l)).isEmpty }.map { o in Item(t: o.t, s: o.a, c: o.c) { self.vai(self.musicas(o.t) { Acervo.eu.m(o.l) }) } } }
    }
    private func playlists() -> Pag {
        lista("Playlists") { [self] in
            let a = Acervo.eu; var l: [Item] = []
            if !a.ordemFav.isEmpty { l.append(Item(t: tr("Favorite songs", "Favoritas")) { self.vai(self.musicas(tr("Favorite songs", "Favoritas")) { Acervo.eu.m(Acervo.eu.ordemFav.reversed()) }) }) }
            return l + a.playlists.map { p in Item(t: p.n, segura: { self.embaralha(p.n, Acervo.eu.m(p.l)) }) { self.vai(self.musicas(p.n) { Acervo.eu.m(p.l) }) } } + a.mixes.map { m in Item(t: m.t, segura: { self.embaralha(m.t, Acervo.eu.m(m.l)) }) { self.vai(self.musicas(m.t) { Acervo.eu.m(m.l) }) } }
        }
    }
    private func artistas() -> Pag {
        lista(tr("Artists", "Artistas")) { [self] in Acervo.eu.artistas.filter { !self.aqui(Acervo.eu.m($0.l)).isEmpty }.sorted { self.antes($0.n, $1.n) }.map { o in Item(t: o.n) {
            let d = Acervo.eu.albuns.filter { $0.a == o.n }.sorted { $0.y < $1.y }
            if d.count < 2 { self.vai(self.musicas(o.n) { Acervo.eu.m(o.l) }) } else { self.vai(self.lista(o.n) { [Item(t: tr("All Songs", "Todas as músicas"), s: o.n, c: o.c) { self.vai(self.musicas(o.n) { Acervo.eu.m(o.l) }) }] + d.map { q in Item(t: q.t, s: q.y > 0 ? String(q.y) : q.a, c: q.c) { self.vai(self.musicas(q.t) { Acervo.eu.m(q.l) }) } } }) }
        } } }
    }
    private func livros() -> Pag { lista("Audiobooks") { [self] in Livros.eu.l.map { m in Item(t: m.t, s: m.a.isEmpty ? " " : m.a, v: m.feito > 0 ? "\(Int(m.feito * 100))%" : "", c: m.capa ? "lv:" + m.id : "") { Livros.eu.continua(m.id); self.agora() } } } }

    /// Uma linha que troca de valor a cada clique.
    private func troca(_ t: String, _ v: String, _ f: @escaping () -> Void) -> Item { Item(t: t, v: v, seta: false) { f(); self.atualiza() } }
    private func ajustes() -> Pag {
        lista(tr("Settings", "Ajustes")) { [self] in
            let s = Sono.eu.ate.map { max(1, Int(($0.timeIntervalSinceNow / 60).rounded())) } ?? 0, q = [tr("Vibration", "Vibração"), tr("Sound", "Som"), tr("Off", "Nada")]
            return [
                Item(t: tr("Themes", "Temas")) { self.vai(self.temas()) },
                self.troca(tr("Size", "Tamanho"), self.cheio ? tr("Full screen", "Tela inteira") : tr("Actual", "Real")) { self.cheio.toggle() },
                self.troca(tr("Background", "Fundo"), self.fundoPreto ? tr("Black", "Preto") : "Auto") { self.fundoPreto.toggle() },
                self.troca(tr("Screen off", "Apagar a tela"), self.espera == 0 ? tr("Never", "Nunca") : "\(self.espera) s") { let l = [5, 10, 30, 0]; self.espera = l[((l.firstIndex(of: self.espera) ?? 2) + 1) % 4] },
                self.troca(tr("Clicker", "Clique"), q[min(2, self.clique)]) { self.clique = (self.clique + 1) % 3 },
                self.troca(tr("Equalizer", "Equalizador"), Equaliza.eu.liga ? tr("On", "Ligado") : tr("Off", "Desligado")) { Equaliza.eu.liga.toggle() },
                self.troca(tr("Sleep timer", "Parar sozinho"), s == 0 ? tr("Off", "Não") : "\(s) min") { let l = [15, 30, 60, 90]; if let n = l.first(where: { $0 > s + 1 }) { Sono.eu.poe(n) } else { Sono.eu.tira() } },
                self.troca(tr("Repeat", "Repetir"), [tr("Off", "Não"), tr("All", "Todas"), tr("One", "Uma")][Tocador.eu.repete]) { Tocador.eu.poeRepete((Tocador.eu.repete + 1) % 3) },
                self.troca(tr("Show", "Mostrar"), self.soDaqui ? tr("On this iPhone", "Neste iPhone") : tr("Everything", "Tudo")) { self.soDaqui.toggle() },
                Item(t: tr("Storage", "Espaço")) { self.vai(self.espaco()) },
            ]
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
