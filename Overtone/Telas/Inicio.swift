import SwiftUI

extension Acervo {
    /// Os álbuns pelo dia em que chegaram na pasta.
    func novidades(_ n: Int) -> [Album] { Array(albuns.sorted { $0.d != $1.d ? $0.d > $1.d : $0.t < $1.t }.prefix(n)) }
    /// Os álbuns do que tocou há pouco, sem repetir.
    func albunsDeAgora(_ n: Int) -> [Album] { var ja = Set<String>(); return Array(m(recentes).compactMap { x in ja.insert(x.k).inserted ? album(x) : nil }.prefix(n)) }
    func musicas(de a: Artista) -> [Musica] { m(a.l).sorted { (vezes[$0.id] ?? 0, $0.y) > (vezes[$1.id] ?? 0, $1.y) } }
}

/// O que aparece enquanto a biblioteca não chegou.
struct Espera: View {
    var body: some View {
        switch Acervo.eu.estado {
        case .falhou(let t): VStack(spacing: 18) { Vazio(ic: "wifi-high", t: tr("I couldn't open your library", "Não consegui abrir sua biblioteca"), s: t).frame(maxHeight: 260); Button(tr("Try again", "Tentar de novo")) { Task { await Acervo.eu.abre() } }.font(.geist(16, 600)).padding(.horizontal, 22).frame(height: 44).background(.tinto.opacity(0.14), in: .capsule).buttonStyle(Toque()); NavigationLink(tr("Settings", "Ajustes"), value: Rota.ajustes).foregroundStyle(Color.t2) }.padding(.top, 60)
        case .pronto: Vazio(ic: "music-notes-simple", t: tr("Your music folder is empty", "Sua pasta de músicas está vazia"))
        default: ProgressView(tr("Opening your library", "Abrindo sua biblioteca")).padding(.top, 200).frame(maxWidth: .infinity)
        }
    }
}

struct Inicio: View {
    var body: some View { if Epoca.on { InicioAntigo() } else { novo } }
    @ViewBuilder private var novo: some View {
        let a = Acervo.eu, t = Tocador.eu, x = t.atual ?? a.recentes.first.flatMap { a.porId[$0] } ?? a.musicas.first
        GeometryReader { g in
            ScrollView {
                if a.musicas.isEmpty { Espera().padding(.top, g.safeAreaInsets.top) } else {
                    LazyVStack(spacing: 14) {
                        if let x { Abre(x: x, larga: g.size.width) }
                        if !Livros.eu.ligado, let m = Livros.eu.l.first, m.ouvidas > 0, m.ouvidas < m.letras { SegueLivro(m: m).padding(.bottom, 4) }
                        let rec = a.m(a.recentes).filter { $0.id != x?.id }; if !rec.isEmpty { Cabeca(t: tr("Recently played", "Tocadas há pouco"), r: .recentes); musicas(Array(rec.prefix(20)), tr("Recently played", "Tocadas há pouco")) }
                        if let (nome, o) = a.daHora() { Cabeca(t: nome, r: .mix(o.k)).padding(.top, 14); musicas(Array(a.m(o.l).prefix(20)), o.t) }
                        Cabeca(t: tr("Top picks for you", "Escolhas pra você")).padding(.top, 14)
                        Fita { if !a.favoritas.isEmpty { NavigationLink(value: Rota.favoritas) { CartaoCoracao() }.buttonStyle(Toque(escala: 0.97)) }
                            ForEach(a.mixes.filter { $0.tipo != "clima" }) { CartaoMix(o: $0) } }
                        let al = a.albunsDeAgora(16); if !al.isEmpty { Cabeca(t: tr("Back to these albums", "Voltar pra esses álbuns")).padding(.top, 14); Fita { ForEach(al) { CartaoAlbum(o: $0) } } }
                        let cl = a.mixes.filter { $0.tipo == "clima" }; if !cl.isEmpty { Cabeca(t: tr("For every moment", "Pra cada hora")).padding(.top, 14); Fita { ForEach(cl) { o in NavigationLink(value: Rota.mix(o.k)) { Duotom(c: o.c, t: o.t, cor: o.cor, alto: 104, letra: 18).frame(width: 168) }.buttonStyle(Toque(escala: 0.97)) } } }
                        ForEach(a.generosFortes(4)) { g in Cabeca(t: tr("More \(g.t)", "Mais \(g.t)"), r: .genero(g.k)).padding(.top, 14); Fita { ForEach(a.albuns(em: g, 14)) { CartaoAlbum(o: $0) } } }
                        if !a.maisOuvidos.isEmpty { Cabeca(t: tr("Your artists", "Seus artistas"), r: .artistas).padding(.top, 14); Fita(vao: 16) { ForEach(a.maisOuvidos.compactMap { a.porArtista[$0] }) { o in NavigationLink(value: Rota.artista(o.n)) { Cartao(c: o.c, t: o.n, s: "", lado: 104, redondo: true) }.buttonStyle(Toque(escala: 0.97)) } } }
                    }.padding(.bottom, 24)
                }
            }.ignoresSafeArea(edges: .top).refreshable { await a.abre() }
            .overlay(alignment: .topTrailing) { NavigationLink(value: Rota.ajustes) { Rosto(lado: 32).shadow(color: .black.opacity(0.4), radius: 6).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).padding(.trailing, margem - 6).accessibilityLabel(tr("Settings", "Ajustes")) }
        }.naCor(x?.c ?? "").toolbar(.hidden, for: .navigationBar)
    }
    private func musicas(_ l: [Musica], _ de: String) -> some View {
        Fita { ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Button { Tocador.eu.toca(l, i, de: de) } label: { Cartao(c: x.c, t: x.t, s: x.a) }.buttonStyle(Toque(escala: 0.97)).contextMenu { MenuMusica(x: x) } preview: { Previa(c: x.c, t: x.t, s: x.a) } } }
    }
}
/// O alto do Início: a capa de borda a borda e o que está tocando, ou o que tocou por último.
private struct Abre: View {
    let x: Musica, larga: CGFloat
    var body: some View {
        let t = Tocador.eu, minha = t.atual == x
        CapaAlta(c: x.c, larga: larga, alto: larga * 0.98, some: 0.55, viva: !Caminho.eu.aberto)
            .overlay(alignment: .top) { LinearGradient(colors: [.black.opacity(0.42), .clear], startPoint: .top, endPoint: .bottom).frame(height: 120) }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom, spacing: 14) {
                    Button { if minha { Caminho.eu.aberto = true } else { Caminho.eu.vai(.artista(x.p)) } } label: { VStack(alignment: .leading, spacing: 4) { Text(x.a).font(.geist(27, 700)).tracking(-0.6).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.leading); Text(x.t).font(.geist(15.5)).foregroundStyle(.white.opacity(0.8)).lineLimit(1) }.shadow(color: .black.opacity(0.35), radius: 10).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985))
                    Button { if minha { t.alterna() } else { let l = Acervo.eu.m(Acervo.eu.recentes); t.toca(l.isEmpty ? [x] : l, de: tr("Recently played", "Tocadas há pouco")) } } label: { Ic(minha && t.anda ? "pause-fill" : "play-fill", 21).foregroundStyle(.black.opacity(0.88)).offset(x: minha && t.anda ? 0 : 1.5).frame(width: 52, height: 52).background(.white, in: .circle) }.buttonStyle(Toque()).accessibilityLabel(minha && t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"))
                }.padding(.horizontal, margem).padding(.bottom, 14)
            }.task(id: x.c) { await Vivas.eu.deixa(x) }
    }
}
extension Acervo {
    /// O mix que combina com a hora, e como chamar.
    func daHora() -> (String, Grupo)? {
        let h = Calendar.current.component(.hour, from: .now)
        let (k, t) = h < 5 ? ("noite", tr("For the small hours", "Pra madrugada")) : h < 12 ? ("estrada", tr("To start the day", "Pra começar o dia")) : h < 18 ? ("foco", tr("For this afternoon", "Pra essa tarde")) : ("calma", tr("For tonight", "Pra essa noite"))
        return mixes.first { $0.k == "c-" + k }.map { (t, $0) }
    }
}
extension Acervo {
    func generosFortes(_ n: Int) -> [Grupo] { Array(generos.filter { $0.k != "outros" }.map { g in (g, g.l.reduce(0) { $0 + (vezes[$1] ?? 0) }) }.sorted { $0.1 > $1.1 }.prefix(n).map(\.0)) }
    func albuns(em g: Grupo, _ n: Int) -> [Album] { var c: [String: Int] = [:]; for x in m(g.l) where !x.k.isEmpty { c[x.k, default: 0] += 1 + (vezes[x.id] ?? 0) }; return Array(c.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(n).compactMap { porAlbum[$0.key] }) }
}

/// Os cartões do que o app montou: todos do mesmo tamanho, com o nome sobre a capa.
private let cartao = CGSize(width: 156, height: 196)
struct CartaoCoracao: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LinearGradient.coracao).frame(width: cartao.width, height: cartao.height).overlay { Ic("heart-fill", 50).foregroundStyle(.white.opacity(0.92)).offset(y: -18) }
            .overlay(alignment: .bottomLeading) { VStack(alignment: .leading, spacing: 2) { Text(tr("Favorite songs", "Favoritas")).font(.geist(15.5, 650)); Text(quanto(Acervo.eu.m(Acervo.eu.ordemFav))).font(.geist(12.5)).opacity(0.75) }.foregroundStyle(.white).lineLimit(1).padding(12) }
    }
}
struct CartaoMix: View {
    let o: Grupo
    var body: some View {
        let fim = Color(hex: o.cor.last ?? "#30343b")
        NavigationLink(value: Rota.mix(o.k)) {
            CapaCheia(c: o.c).frame(width: cartao.width, height: cartao.height).overlay { LinearGradient(stops: [.init(color: fim.opacity(0), location: 0.4), .init(color: fim.opacity(0.9), location: 0.8), .init(color: fim, location: 1)], startPoint: .top, endPoint: .bottom) }
                .overlay(alignment: .bottomLeading) { VStack(alignment: .leading, spacing: 2) { Text(o.t).font(.geist(15.5, 650)); Text(o.s).font(.geist(12.5)).opacity(0.75) }.foregroundStyle(.white).lineLimit(1).padding(12) }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.97)).contextMenu { MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "mx:" + o.k) }
    }
}

struct Novo: View {
    var body: some View {
        let a = Acervo.eu, chegou = a.novidades(24)
        ScrollView {
            if a.musicas.isEmpty { Espera() } else {
                LazyVStack(spacing: 14) {
                    Titulo(t: tr("New", "Novo")) { NavigationLink(value: Rota.comprar) { Ic("shopping-bag", 25).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Buy later", "Comprar depois")) }
                    if Epoca.on { VitrineAntiga(l: chegou) } else { Quadros(l: Array(chegou.prefix(9))) }
                    if chegou.count > 9 { NavigationLink(value: Rota.adicionadas) { Text(tr("See everything that arrived", "Ver tudo que chegou")).font(.geist(15, 600)).frame(maxWidth: .infinity).frame(height: 46).background(.tinto.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }.buttonStyle(Toque(escala: 0.98)).padding(.horizontal, margem) }
                    if let nunca = a.mixes.first(where: { $0.k == "nunca" }) { Cabeca(t: tr("Never played", "Nunca tocaram"), r: .mix("nunca")).padding(.top, 14); Colunas(l: a.m(nunca.l), de: nunca.t) }
                    if !a.epocas.isEmpty { Cabeca(t: tr("By decade", "Por época")).padding(.top, 14); Fita { ForEach(a.epocas) { o in NavigationLink(value: Rota.epoca(o.k)) { Duotom(c: o.c, t: o.t, cor: o.cor, alto: 104, letra: 20).frame(width: 150) }.buttonStyle(Toque(escala: 0.97)) } } }
                }.padding(.bottom, 24)
            }
        }.refreshable { await a.abre() }.naCor(chegou.first?.c ?? "").toolbar(.hidden, for: .navigationBar)
    }
}
/// O que chegou, num mosaico de capas: a mais nova grande, as outras em volta.
private struct Quadros: View {
    let l: [Album]
    var body: some View {
        GeometryReader { g in
            let v: CGFloat = 8, p = (g.size.width - v * 2) / 3, G = p * 2 + v
            ZStack(alignment: .topLeading) { ForEach(Array(l.enumerated()), id: \.element.id) { i, o in
                let grande = i == 0, pos = i == 0 ? CGPoint.zero : i < 3 ? CGPoint(x: G + v, y: CGFloat(i - 1) * (p + v)) : CGPoint(x: CGFloat(i % 3) * (p + v), y: G + v + CGFloat(i / 3 - 1) * (p + v))
                NavigationLink(value: Rota.album(o.k)) { Capa(c: o.c, lado: grande ? G : p, raio: grande ? 14 : 10, grande: grande).overlay(alignment: .bottomLeading) { if grande { ZStack(alignment: .bottomLeading) { LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom); VStack(alignment: .leading, spacing: 1) { Text(o.t).font(.geist(18, 650)); Text(o.a).font(.geist(13.5)).opacity(0.8) }.foregroundStyle(.white).lineLimit(1).padding(13) }.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)) } } }
                    .buttonStyle(Toque(escala: 0.97)).accessibilityLabel("\(o.t), \(o.a)").contextMenu { MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "al:" + o.k) } preview: { Previa(c: o.c, t: o.t, s: o.a) }.offset(x: pos.x, y: pos.y)
            } }
        }.aspectRatio(l.count > 6 ? 0.752 : l.count > 3 ? 1 : 1.5, contentMode: .fit).padding(.horizontal, margem)
    }
}
/// Músicas em colunas de quatro, deslizando pro lado.
struct Colunas: View {
    let l: [Musica], de: String
    var body: some View {
        let n = min(l.count, 24)
        Fita(vao: 16) { ForEach(Array(stride(from: 0, to: n, by: 4)), id: \.self) { k in VStack(spacing: 0) { ForEach(k..<min(n, k + 4), id: \.self) { i in Linha(x: l[i]) { Tocador.eu.toca(l, i, de: de) }; if i < min(n, k + 4) - 1 { Traco() } } }.containerRelativeFrame(.horizontal) { w, _ in max(200, w - 24) } } }
    }
}
