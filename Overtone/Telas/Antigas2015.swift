import SwiftUI

// As cinco abas do visual antigo, medidas nas telas do app de música do iOS 8.4.1.

/// Pra você: blocos de ponta a ponta, cada um na cor das capas dele.
struct InicioAntigo: View {
    private enum Bloco: Identifiable {
        case lista(Grupo), duas(Album, Album)
        var id: String { switch self { case .lista(let o): "l" + o.k; case .duas(let x, let y): "a" + x.k + y.k } }
    }
    @State private var blocos: [Bloco] = []
    var body: some View {
        let a = Acervo.eu
        ScrollView {
            if a.musicas.isEmpty { Espera() } else {
                LazyVStack(spacing: 0) { ForEach(blocos) { b in switch b { case .lista(let o): BlocoLista(o: o, preto: a.mixes.firstIndex { $0.k == o.k }.map { $0 % 2 == 1 } ?? false); case .duas(let x, let y): HStack(alignment: .top, spacing: 0) { BlocoAlbum(o: x); BlocoAlbum(o: y) } } } }
            }
        }.refreshable { await a.abre(); monta() }.comBarra { BarraAntiga { NomeBarra(t: tr("For You", "Pra você")) } }.foregroundStyle(.tinto).naCorDeAgora().task(id: "\(a.musicas.count) \(a.mixes.map(\.k).joined())") { monta() }
    }
    /// Duas listas, dois álbuns, duas listas: na ordem em que apareciam.
    private func monta() {
        let a = Acervo.eu; var ja = Set<String>(), alb = (a.albunsDeAgora(12) + a.novidades(12)).filter { ja.insert($0.k).inserted }, l: [Bloco] = []
        for (i, o) in a.mixes.filter({ $0.l.count > 3 }).enumerated() { l.append(.lista(o)); if i % 2 == 1, alb.count > 1 { l.append(.duas(alb.removeFirst(), alb.removeFirst())) } }
        while alb.count > 1, l.count < 24 { l.append(.duas(alb.removeFirst(), alb.removeFirst())) }
        blocos = l
    }
}
private struct BlocoLista: View {
    let o: Grupo; let preto: Bool
    @State private var p: Paleta?
    var body: some View {
        let l = Acervo.eu.m(o.l), q = p ?? Paleta.prontas[capas(l)[0]], escuro = q?.escura ?? (preto || !Epoca.claro), tinta = Color(white: escuro ? 1 : 0)
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.aspectRatio(288 / 88, contentMode: .fit).overlay { GeometryReader { g in let h = g.size.height; HStack(spacing: 0) { ForEach(Array(capas(l).enumerated()), id: \.offset) { i, c in CapaCheia(c: c, lado: 240).frame(width: i == 0 ? h : (g.size.width - h) / 3, height: h).clipped().overlay(alignment: .leading) { if i > 0 { Rectangle().fill(.black.opacity(0.35)).frame(width: 0.5) } } } } } }.shadow(color: .black.opacity(0.25), radius: 5, y: 2)
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(o.t.uppercased()).font(.geist(14, 550)).tracking(2.7).lineSpacing(2).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if !o.s.isEmpty { Text(o.s).font(.geist(12)).lineLimit(2) }
                    Text(tr("PLAYLIST BY OVERTONE", "PLAYLIST DO OVERTONE")).font(.geist(10.5)).opacity(0.55)
                }
                Spacer(minLength: 0); TocaCapa(lado: 29, nome: tr("Play \(o.t)", "Tocar \(o.t)"), borda: 0, claro: !escuro) { Tocador.eu.toca(l, de: o.t) }
            }.padding(.top, 13)
        }.padding(16).foregroundStyle(tinta).background(q.map { Paleta.cor($0.fundo) } ?? Color(white: escuro ? 0.07 : 0.985)).task(id: o.k) { p = await Paleta.de(capas(l)[0]) }.contentShape(Rectangle()).onTapGesture { Caminho.eu.vai(.mix(o.k)) }.accessibilityAddTraits(.isButton)
            .segura(c: o.c, t: o.t, s: quanto(l)) { MenuLista(l: l, nome: o.t, fixo: "mx:" + o.k) }
    }
    private func capas(_ l: [Musica]) -> [String] { var ja = Set<String>(), c = l.prefix(60).map(\.c).filter { !$0.isEmpty && ja.insert($0).inserted }; if c.isEmpty { c = [o.c] }; let n = c.count; return (0..<4).map { c[$0 % n] } }
}
private struct BlocoAlbum: View {
    let o: Album
    @State private var p: Paleta?
    var body: some View {
        let l = Acervo.eu.m(o.l), q = p ?? Paleta.prontas[o.c], tinta = q.map { Color(white: $0.escura ? 1 : 0) } ?? Color.tinto
        VStack(alignment: .leading, spacing: 2) {
            Color.clear.aspectRatio(1, contentMode: .fit).overlay { CapaCheia(c: o.c, lado: 400) }.clipped().overlay(alignment: .bottomTrailing) { TocaCapa(nome: tr("Play \(o.t)", "Tocar \(o.t)")) { Tocador.eu.toca(l, de: o.t) } }
            Group { Text(o.t).font(.geist(12.5)).padding(.top, 11); Text(o.a).font(.geist(11.5)).opacity(0.75); Text([l.first?.g ?? "", o.y > 0 ? String(o.y) : ""].filter { !$0.isEmpty }.joined(separator: " \u{2022} ")).font(.geist(10.5)).opacity(0.5) }.padding(.horizontal, 12)
        }.padding(.bottom, 15).lineLimit(1).foregroundStyle(tinta).frame(maxWidth: .infinity).background(q.map { Paleta.cor($0.fundo) } ?? Color.papel).task(id: o.c) { p = await Paleta.de(o.c) }.contentShape(Rectangle()).onTapGesture { Caminho.eu.vai(.album(o.k)) }.accessibilityAddTraits(.isButton)
            .segura(c: o.c, t: o.t, s: o.a) { MenuLista(l: l, nome: o.t, fixo: "al:" + o.k) }
    }
}

/// Minha música: o que chegou em três capas de ponta a ponta, e embaixo a biblioteca do jeito que se escolher.
struct BibliotecaAntiga: View {
    enum Ve: String, CaseIterable { case recentes, artistas, albuns, musicas, generos
        var nome: String { switch self { case .recentes: tr("Recently Played", "Tocadas há pouco"); case .artistas: tr("Artists", "Artistas"); case .albuns: tr("Albums", "Álbuns"); case .musicas: tr("Songs", "Músicas"); case .generos: tr("Genres", "Gêneros") } }
        var desenho: String { switch self { case .recentes: "clock"; case .artistas: "music.mic"; case .albuns: "square.stack"; case .musicas: "music.note"; case .generos: "guitars" } }
    }
    @AppStorage("minhaVe84b") private var ve = Ve.artistas
    @AppStorage("so84") private var soAqui = false
    @AppStorage("lado84") private var listas = false
    @State private var art: [(o: Artista, s: String)] = []
    @State private var alb: [Album] = []
    @State private var mus: [Musica] = []
    @State private var ini: [(k: String, id: String)] = []
    @State private var rolou = false
    var body: some View {
        let a = Acervo.eu
        Group { if listas { ListasAntigas() } else if soAqui, !a.musicas.isEmpty, Baixados.eu.tem.isEmpty { SemRede84(soAqui: $soAqui) } else { biblioteca(a) } }
            .comBarra { BarraAntiga { Segmentos(l: [(false, tr("Library", "Biblioteca")), (true, "Playlists")], v: $listas).frame(width: 196) } }.foregroundStyle(.tinto).naCorDeAgora()
            .task(id: ve.rawValue + "\(a.musicas.count)\(soAqui)") { arruma() }
    }
    private func biblioteca(_ a: Acervo) -> some View {
        ScrollViewReader { r in
            ScrollView {
                if a.musicas.isEmpty { Espera() } else {
                    LazyVStack(spacing: 0) {
                        Cabeca(t: tr("Recently Added", "Chegaram há pouco"), r: .adicionadas).padding(.top, 14).padding(.bottom, 11)
                        HStack(alignment: .top, spacing: 4) { ForEach(a.novidades(3)) { o in CaixaAntiga(c: o.c, t: o.t, s: o.a, r: .album(o.k)) { Tocador.eu.toca(a.m(o.l), de: o.t) } } }
                        Escolhe(l: [Ve.artistas, .albuns, .musicas, .generos].map { ($0, $0.nome, $0.desenho) }, v: $ve, soAqui: $soAqui).padding(.top, 5)
                        LazyVStack(spacing: 0) { lista }
                    }.padding(.bottom, 24)
                }
            }.refreshable { await a.abre() }.onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 200 } action: { _, v in withAnimation(.easeOut(duration: 0.2)) { rolou = v } }
                .overlay(alignment: .trailing) { if rolou, ini.count > 4 { IndiceAntigo(l: ini.map(\.k)) { k in if let i = ini.first(where: { $0.k == k }) { r.scrollTo(i.id, anchor: .top) } }.padding(.vertical, 8).transition(.opacity) } }
        }
    }
    @ViewBuilder private var lista: some View {
        let a = Acervo.eu, vazio = soAqui && (ve == .artistas && art.isEmpty || ve == .albuns && alb.isEmpty || ve == .musicas && mus.isEmpty)
        if vazio { Vazio(ic: "device-mobile", t: tr("No music on this iPhone yet", "Nenhuma música neste iPhone ainda"), s: tr("Download an album to hear it anywhere.", "Baixe um álbum pra ouvir em qualquer lugar.")) }
        switch ve {
        case .recentes: let l = a.m(a.recentes).prefix(60).filter { !soAqui || Baixados.eu.tem[$0.id] != nil }; faixas(l, tr("Recently played", "Tocadas há pouco"))
        case .musicas: if mus.count > 1 { LinhaMistura(l: mus, de: tr("Songs", "Músicas")).padding(.horizontal, margem); Traco(recuo: margem) }; faixas(mus, tr("Songs", "Músicas"))
        case .artistas: ForEach(art, id: \.o.n) { q in Fileira(r: .artista(q.o.n), c: q.o.c, t: q.o.n, s: q.s) { MenuLista(l: a.m(q.o.l), nome: q.o.n, fixo: "ar:" + q.o.n) }.id(q.o.n) }
        case .albuns: ForEach(alb) { o in Fileira(r: .album(o.k), c: o.c, t: o.t, s: o.a) { MenuLista(l: a.m(o.l), nome: o.t, fixo: "al:" + o.k) }.id(o.k) }
        case .generos: ForEach(a.generos) { g in Fileira(r: .genero(g.k), c: g.c, t: g.t, s: quantas(g.l.count)) { MenuLista(l: a.m(g.l), nome: g.t, fixo: "ge:" + g.k) } }
        }
    }
    private func faixas(_ l: [Musica], _ de: String) -> some View { ForEach(Array(l.enumerated()), id: \.element.id) { i, x in VStack(spacing: 0) { Linha(x: x, lado: 40) { Tocador.eu.toca(l, i, de: de) }.padding(.horizontal, margem); Traco(recuo: margem) }.id(x.id) } }
    private func arruma() {
        let a = Acervo.eu, b = Baixados.eu.tem
        // as que não começam com letra vão pro fim, junto do # do A a Z
        func solta(_ t: String) -> Bool { let c = t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).uppercased().first; return !(c?.isLetter == true && c?.isASCII == true) }
        func antes(_ x: String, _ y: String) -> Bool { let p = solta(x), q = solta(y); return p != q ? q : x.localizedStandardCompare(y) == .orderedAscending }
        func tem(_ l: [String]) -> Bool { !soAqui || l.contains { b[$0] != nil } }
        func letras(_ l: [(String, String)]) -> [(k: String, id: String)] {
            var ja = Set<String>(), r: [(k: String, id: String)] = []
            for (t, i) in l { let c = t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).uppercased().first.map(String.init) ?? "#", k = c.first?.isLetter == true && c.first?.isASCII == true ? c : "#"; if ja.insert(k).inserted { r.append((k, i)) } }
            return r
        }
        switch ve {
        case .artistas:
            let n = Dictionary(grouping: a.albuns, by: \.a).mapValues(\.count)
            art = a.artistas.filter { tem($0.l) }.sorted { antes($0.n, $1.n) }.map { o in let q = n[o.n] ?? 0; return (o, (q == 0 ? "" : (q == 1 ? tr("1 Album", "1 álbum") : tr("\(q) Albums", "\(q) álbuns")) + " \u{2022} ") + quantas(o.l.count)) }; ini = letras(art.map { ($0.o.n, $0.o.n) })
        case .albuns: alb = a.albuns.filter { tem($0.l) }.sorted { antes($0.t, $1.t) }; ini = letras(alb.map { ($0.t, $0.k) })
        case .musicas: mus = TodasMusicas.arruma("", "t").filter { tem([$0.id]) }; mus = mus.filter { !solta($0.t) } + mus.filter { solta($0.t) }; ini = letras(mus.map { ($0.t, $0.id) })
        default: ini = []
        }
    }
}
func quantas(_ n: Int) -> String { n == 1 ? tr("1 Song", "1 música") : tr("\(n) Songs", "\(n) músicas") }

/// O lado das playlists: as suas, as que o app faz, e o resto da biblioteca que não tinha lugar em 2015.
private struct ListasAntigas: View {
    @State private var nova = false
    @State private var nome = ""
    @State private var edita = false
    @State private var some: Playlist?
    enum Quais: String, CaseIterable { case todas, minhas, casa
        var nome: String { switch self { case .todas: tr("All Playlists", "Todas as playlists"); case .minhas: tr("My Playlists", "Minhas playlists"); case .casa: tr("Overtone Playlists", "Playlists do Overtone") } }
        var desenho: String { switch self { case .todas: "music.note.list"; case .minhas: "person"; case .casa: "sparkles" } }
    }
    @AppStorage("quais84") private var quais = Quais.todas
    @AppStorage("so84") private var soAqui = false
    private func tem(_ l: [String]) -> Bool { !soAqui || l.contains { Baixados.eu.tem[$0] != nil } }
    private func lado(_ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.geist(12.5)).foregroundStyle(Color.rosa).frame(height: 34).contentShape(Rectangle().inset(by: -8)) }.buttonStyle(.plain) }
    var body: some View {
        let a = Acervo.eu, fav = a.m(a.ordemFav), novas = Array(a.playlists.filter { !$0.l.isEmpty }.suffix(3).reversed())
        ScrollView {
            if a.musicas.isEmpty { Espera() } else {
                LazyVStack(spacing: 0) {
                    if !novas.isEmpty {
                        Cabeca(t: tr("Recently Added", "Chegaram há pouco")).padding(.top, 14).padding(.bottom, 11)
                        HStack(alignment: .top, spacing: 4) { ForEach(0..<3, id: \.self) { i in if i < novas.count { caixa(novas[i]) } else { Color.clear.frame(maxWidth: .infinity, maxHeight: 1) } } }
                    }
                    Escolhe(l: Quais.allCases.map { ($0, $0.nome, $0.desenho) }, v: $quais, soAqui: $soAqui).padding(.top, 8)
                    HStack { lado(edita ? tr("Done", "Pronto") : tr("Edit", "Editar")) { withAnimation(.easeOut(duration: 0.2)) { edita.toggle() } }.opacity(quais == .casa || a.playlists.isEmpty ? 0 : 1).disabled(quais == .casa || a.playlists.isEmpty); Spacer(); lado(tr("New", "Nova")) { nome = ""; nova = true } }.padding(.horizontal, margem)
                    if quais != .casa {
                        if !fav.isEmpty, tem(fav.map(\.id)) { Fileira(r: .favoritas, c: fav.last?.c ?? "", t: tr("Favorite Songs", "Favoritas"), s: quantas(fav.count), arte: AnyView(Mosaico(l: fav.reversed(), lado: 56))) { MenuLista(l: fav.reversed(), nome: tr("Favorite Songs", "Favoritas"), fixo: "fav") } }
                        ForEach(a.playlists.filter { tem($0.l) }) { p in
                            let l = a.m(p.l)
                            HStack(spacing: 0) {
                                if edita { Button { some = p } label: { Image(systemName: "minus.circle.fill").font(.system(size: 22)).symbolRenderingMode(.palette).foregroundStyle(Color(white: 1), Color(red: 1, green: 0.23, blue: 0.19)).frame(width: 40, height: 56, alignment: .trailing).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(tr("Delete \(p.n)", "Apagar \(p.n)")) }
                                Fileira(r: .lista(p.id), c: FotosLista.eu.capa(p.id) ?? l.first?.c ?? "", t: p.n, s: quantas(l.count), arte: AnyView(Mosaico(l: l, lado: 56, pl: p.id))) { MenuLista(l: l, nome: p.n, fixo: "pl:" + p.id) }
                            }
                        }
                    }
                    if quais == .casa { ForEach(a.mixes.filter { tem($0.l) }) { o in let l = a.m(o.l); Fileira(r: .mix(o.k), c: o.c, t: o.t, s: quantas(l.count), arte: AnyView(Mosaico(l: l, lado: 56))) { MenuLista(l: l, nome: o.t, fixo: "mx:" + o.k) } } }
                    Cabeca(t: tr("More", "Mais")).padding(.top, 24).padding(.bottom, 8)
                    porta("arrow.down.to.line", tr("Downloaded", "Baixadas"), .baixadas); porta("book", "Audiobooks", .livros); porta("headphones", tr("Your Month", "Seu mês"), .mes); porta("bag", tr("Buy Later", "Comprar depois"), .comprar); porta("sparkles", tr("Clean Up", "Faxina"), .faxina)
                }.padding(.bottom, 24)
            }
        }.refreshable { await a.abre() }
            .aviso(tr("New Playlist", "Nova playlist"), isPresented: $nova) { TextField(tr("Name", "Nome"), text: $nome); Button(tr("Save", "Salvar")) { let n = nome.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Task { if let i = await a.fazPlaylist(n, []) { Caminho.eu.vai(.lista(i)) } } } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
            .aviso(tr("Delete this playlist?", "Apagar esta playlist?"), isPresented: Binding(get: { some != nil }, set: { if !$0 { some = nil } })) { let p = some; Button(tr("Delete", "Apagar"), role: .destructive) { if let p { a.apaga(p) } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
    }
    private func caixa(_ p: Playlist) -> some View {
        let l = Acervo.eu.m(p.l)
        return NavigationLink(value: Rota.lista(p.id)) { VStack(spacing: 7) { Color.clear.aspectRatio(1, contentMode: .fit).overlay { GeometryReader { g in Mosaico(l: l, lado: g.size.width, pl: p.id) } }.clipped(); Text(p.n).font(.geist(11.5)).lineLimit(2).multilineTextAlignment(.center).padding(.horizontal, 5) }.frame(maxWidth: .infinity).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.98))
            .overlay(alignment: .top) { Color.clear.aspectRatio(1, contentMode: .fit).allowsHitTesting(false).overlay(alignment: .bottomTrailing) { TocaCapa(nome: tr("Play \(p.n)", "Tocar \(p.n)")) { Tocador.eu.toca(l, de: p.n) } } }
    }
    private func porta(_ i: String, _ t: String, _ r: Rota) -> some View {
        NavigationLink(value: r) { VStack(spacing: 0) { HStack(spacing: 12) { Image(systemName: i).font(.system(size: 20, weight: .light)).foregroundStyle(Color.rosa).frame(width: 32); Text(t).font(.geist(15)); Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .regular)).foregroundStyle(Color.t3) }.frame(height: 48).padding(.trailing, margem); Rectangle().fill(Color.risco).frame(height: 0.5).padding(.trailing, margem) }.padding(.leading, margem).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.99))
    }
}
/// Uma capa com o botão de tocar no canto e o nome embaixo.
struct CaixaAntiga: View {
    let c, t, s: String, r: Rota; let toca: () -> Void
    var body: some View {
        NavigationLink(value: r) {
            VStack(spacing: 2) {
                Color.clear.aspectRatio(1, contentMode: .fit).overlay { CapaCheia(c: c, lado: 240) }.clipped().padding(.bottom, 5)
                Text(t).font(.geist(11.5)).lineLimit(2).multilineTextAlignment(.center).padding(.horizontal, 5); Text(s).font(.geist(11.5)).foregroundStyle(Color.t2).lineLimit(1).padding(.horizontal, 5)
            }.frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.98)).overlay(alignment: .top) { Color.clear.aspectRatio(1, contentMode: .fit).allowsHitTesting(false).overlay(alignment: .bottomTrailing) { TocaCapa(nome: tr("Play \(t)", "Tocar \(t)"), toca: toca) } }
    }
}

/// O Novo: um destaque que some no branco, a faixa das capas, as mais tocadas e as faixas coloridas.
struct NovoAntigo: View {
    @State private var quentes: [Musica] = []
    @State private var generos = false
    private let cores = [Color(red: 0.93, green: 0.2, blue: 0.36), Color(red: 0.36, green: 0.25, blue: 0.62), Color(red: 0.07, green: 0.52, blue: 0.6), Color(red: 0.85, green: 0.45, blue: 0.13)]
    var body: some View {
        let a = Acervo.eu, l = a.novidades(10)
        ScrollView {
            if a.musicas.isEmpty { Espera() } else {
                LazyVStack(spacing: 0) {
                    if let o = l.first { heroi(o) }
                    if l.count > 3 {
                        VStack(spacing: 0) { Cabeca(t: tr("New Music", "Música nova"), r: .adicionadas).frame(height: 46).background(Epoca.claro ? Color(red: 0.953, green: 0.871, blue: 0.878) : Color.rosa.opacity(0.16)); LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: 3), spacing: 14) { ForEach(Array(l.dropFirst().prefix(l.count >= 7 ? 6 : 3))) { o in CaixaAntiga(c: o.c, t: o.t, s: o.a, r: .album(o.k)) { Tocador.eu.toca(a.m(o.l), de: o.t) } } } }.padding(.bottom, 14)
                    }
                    if !quentes.isEmpty { Cabeca(t: tr("Hot Tracks", "Mais tocadas")).padding(.top, 18).padding(.bottom, 6); ForEach(Array(quentes.enumerated()), id: \.element.id) { i, x in Linha(x: x, lado: 40) { Tocador.eu.toca(quentes, i, de: tr("Hot Tracks", "Mais tocadas")) }.padding(.horizontal, margem); Traco(recuo: margem) } }
                    VStack(spacing: 4) { ForEach(Array(a.epocas.prefix(4).enumerated()), id: \.element.k) { i, o in faixa(o.t, cores[i % cores.count], .epoca(o.k)) } }.padding(.top, 22)
                    if let n = a.mixes.first(where: { $0.k == "nunca" }) { let q = a.m(n.l); if q.count > 2 { Cabeca(t: tr("Never Played", "Nunca tocaram"), r: .mix("nunca")).padding(.top, 20).padding(.bottom, 11); HStack(alignment: .top, spacing: 4) { ForEach(q.prefix(3)) { x in CaixaAntiga(c: x.c, t: x.t, s: x.a, r: a.album(x).map { .album($0.k) } ?? .mix("nunca")) { Tocador.eu.toca([x] + q.filter { $0 != x }, de: n.t) } } } } }
                }.padding(.bottom, 26)
            }
        }.refreshable { await a.abre() }
            .comBarra { BarraAntiga { Button { generos = true } label: { HStack(spacing: 5) { Text(tr("All Genres", "Todos os gêneros")).font(.geist(17, 550)); Bico() }.foregroundStyle(Color.rosa).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(.plain) } }
            .fullScreenCover(isPresented: $generos) { Generos84() }.foregroundStyle(.tinto).naCor("").task(id: a.musicas.count) { quentes = Array(a.musicas.filter { (a.vezes[$0.id] ?? 0) > 0 }.sorted { (a.vezes[$0.id] ?? 0) > (a.vezes[$1.id] ?? 0) }.prefix(6)) }
    }
    private func heroi(_ o: Album) -> some View {
        NavigationLink(value: Rota.album(o.k)) {
            Color.clear.aspectRatio(320 / 243, contentMode: .fit).overlay(alignment: .top) { Color.clear.aspectRatio(320 / 165, contentMode: .fit).overlay { CapaCheia(c: o.c, lado: 900) }.clipped().mask { LinearGradient(stops: [.init(color: .black, location: 0.42), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) } }
                .overlay(alignment: .bottomLeading) { HStack(spacing: 10) { Capa(c: o.c, lado: 88, raio: 0); VStack(alignment: .leading, spacing: 3) { Text(o.t).font(.geist(17, 300)).lineLimit(2); Text(o.a).font(.geist(12.5)).lineLimit(1); Text([tr("New album", "Álbum novo"), quantas(o.l.count)].joined(separator: " \u{2022} ")).font(.geist(12)).foregroundStyle(Color.t2) }; Spacer(minLength: 0) }.padding(.horizontal, margem).padding(.bottom, 16) }.contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.995)).overlay(alignment: .bottomLeading) { TocaCapa(nome: tr("Play \(o.t)", "Tocar \(o.t)")) { Tocador.eu.toca(Acervo.eu.m(o.l), de: o.t) }.padding(.leading, margem + 44).padding(.bottom, 16) }
    }
    private func faixa(_ t: String, _ c: Color, _ r: Rota) -> some View {
        NavigationLink(value: r) { HStack(spacing: 7) { Text(t.first?.isNumber == true ? t : t.uppercased()).font(.geist(14, 550)).tracking(3); Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)) }.foregroundStyle(Color(white: 1)).frame(maxWidth: .infinity).frame(height: 64).background(LinearGradient(colors: [c, c.opacity(0.78)], startPoint: .leading, endPoint: .trailing)).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.995))
    }
}

/// O Rádio: a estação da casa num quadro preto inteiro, o que tocou há pouco, e as outras em duas colunas.
struct RadioAntiga: View {
    var body: some View {
        let s = Sintonia.eu, a = Acervo.eu, p = s.pontos, rec = a.albunsDeAgora(3)
        ScrollView {
            if a.musicas.isEmpty { Espera() } else {
                VStack(spacing: 0) {
                    if let q = p.first { painel(q) }
                    if rec.count == 3 { Cabeca(t: tr("Recently Played", "Tocadas há pouco"), r: .recentes).padding(.top, 32).padding(.bottom, 17); HStack(alignment: .top, spacing: 4) { ForEach(rec) { o in CaixaAntiga(c: o.c, t: o.t, s: o.a, r: .album(o.k)) { Tocador.eu.toca(a.m(o.l), de: o.t) } } } }
                    if p.count > 1 { Cabeca(t: tr("Featured Stations", "Estações em destaque")).padding(.top, 22).padding(.bottom, 11); LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 14) { ForEach(p.dropFirst().prefix((p.count - 1) / 2 * 2)) { q in quadro(q) } } }
                    Button { s.fora = true } label: { HStack { Text(tr("Discover New Stations", "Descobrir outras estações")).font(.geist(15)); Spacer(); Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(Color.t3) }.padding(.horizontal, margem).frame(height: 48).overlay(alignment: .top) { Color.risco.frame(height: 0.5) }.overlay(alignment: .bottom) { Color.risco.frame(height: 0.5) }.contentShape(Rectangle()) }.buttonStyle(.plain).padding(.top, 24)
                }.padding(.bottom, 26)
            }
        }
    }
    private func painel(_ q: Sintonia.Ponto) -> some View {
        let on = Tocador.eu.de == Sintonia.titulo(q.t), branco = Color(white: 1)
        return ZStack {
            Color.black
            Canvas { c, t in
                // uma linha de pontinhos, com alguns riscos altos e bem apagados
                let n = 52, v = t.width / CGFloat(n), meio = t.height / 2
                for i in 0..<n {
                    let k = Double(i), a = abs(sin(k * 1.37) * cos(k * 0.53 + 0.6)), h = 1.8 + (a > 0.62 ? (a - 0.62) * 120 : 0), x = CGFloat(i) * v + v / 2
                    if i % 7 == 2 || i % 11 == 5 { let alto = t.height * (0.35 + 0.5 * abs(sin(k * 2.1))); c.fill(Path(CGRect(x: x - 0.8, y: meio - alto / 2, width: 1.6, height: alto)), with: .linearGradient(Gradient(colors: [.clear, Color(red: 0.8, green: 0.1, blue: 0.25).opacity(0.5), .clear]), startPoint: CGPoint(x: x, y: meio - alto / 2), endPoint: CGPoint(x: x, y: meio + alto / 2))) }
                    c.fill(Path(CGRect(x: x - 0.8, y: meio - h / 2, width: 1.6, height: h)), with: .color(Color(red: 1, green: 0.55, blue: 0.66)))
                }
            }.accessibilityHidden(true)
            RadialGradient(colors: [.black.opacity(0.9), .black.opacity(0)], center: .center, startRadius: 60, endRadius: 170)
            VStack(spacing: 0) {
                Text(tr("Always on", "Sempre no ar")).font(.geist(13)); Spacer()
                Text(tr("Your Station", "Sua estação")).font(.geist(46, 550)).lineLimit(1).minimumScaleFactor(0.6)
                Text(on ? Tocador.eu.atual?.a ?? "" : q.x.a).font(.geist(13)).opacity(0.8).lineLimit(1).padding(.top, 8); Spacer()
                Button { if on { Tocador.eu.alterna() } else { Sintonia.eu.toca(q) } } label: { Text(on && Tocador.eu.anda ? tr("PAUSE", "PAUSAR") : tr("LISTEN NOW", "OUVIR AGORA")).font(.geist(12)).padding(.horizontal, 12).frame(height: 30).overlay(Capsule().strokeBorder(branco.opacity(0.7), lineWidth: 0.8)).contentShape(Rectangle()) }.buttonStyle(Toque())
            }.padding(.top, 56).padding(.bottom, 44).padding(.horizontal, 24).foregroundStyle(branco)
        }.aspectRatio(1, contentMode: .fit)
    }
    private func quadro(_ q: Sintonia.Ponto) -> some View {
        let on = Tocador.eu.de == Sintonia.titulo(q.t)
        return Button { Sintonia.eu.toca(q) } label: { VStack(spacing: 7) { Color.clear.aspectRatio(1, contentMode: .fit).overlay { CapaCheia(c: q.x.c, lado: 480) }.clipped(); Text(q.t).font(.geist(12.5, on ? 550 : 400)).foregroundStyle(on ? Color.rosa : .tinto).lineLimit(1) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.98)).accessibilityLabel(Sintonia.titulo(q.t))
    }
}
@MainActor private func toca(_ de: String) -> Bool { Tocador.eu.de == de && Tocador.eu.anda }
/// O alto do álbum: a capa pequena de um lado, o nome do outro.
struct CabecaAlbum: View {
    let o: Album, l: [Musica], g: String
    @Environment(\.realce) private var realce
    var body: some View {
        let b = Baixados.eu, ids = l.map(\.id), vai = b.andando(ids), cor = realce ?? .rosa
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 13) {
                Capa(c: o.c, lado: 134, raio: 0, grande: true).overlay(alignment: .bottomTrailing) { TocaCapa( nome: tr("Play", "Tocar"), on: toca(o.t)) { if Tocador.eu.de == o.t { Tocador.eu.alterna() } else { Tocador.eu.toca(l, de: o.t) } } }
                VStack(alignment: .leading, spacing: 4) {
                    Text(o.t).font(.geist(20, 300)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    Button { Caminho.eu.vai(.artista(o.a)) } label: { HStack(spacing: 4) { Text(o.a).font(.geist(12.5)).lineLimit(1); if Acervo.eu.porArtista[o.a] != nil { Image(systemName: "chevron.right").font(.system(size: 9, weight: .medium)) } }.contentShape(Rectangle()) }.buttonStyle(Toque()).disabled(Acervo.eu.porArtista[o.a] == nil)
                    Text([g, o.y > 0 ? String(o.y) : ""].filter { !$0.isEmpty }.joined(separator: " \u{2022} ")).font(.geist(11.5)).opacity(0.6).lineLimit(1)
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        if vai { Button { b.para(ids) } label: { Text(tr("Stop download", "Parar de baixar")).font(.geist(12)).foregroundStyle(cor).frame(height: 30).contentShape(Rectangle()) }.buttonStyle(Toque()) }; Spacer(minLength: 0); Fixa84(k: "al:" + o.k, cor: cor)
                        Cardapio(c: o.c, t: o.t, s: o.a) { MenuLista(l: l, nome: o.t, fixo: "al:" + o.k); Section { Button { envia("\(o.t) – \(o.a)") } label: { Text(tr("Share Album\u{2026}", "Enviar o álbum\u{2026}")) } } } label: { Pontos(cor: cor).frame(height: 30) }.accessibilityLabel(tr("More", "Mais"))
                    }
                }.frame(maxWidth: .infinity, minHeight: 134, alignment: .leading)
            }.padding(.bottom, 16)
            Traco(recuo: 0).padding(.trailing, -margem); if l.count > 1 { LinhaMistura(l: l, de: o.t); Traco(recuo: 0).padding(.trailing, -margem) }
        }.padding(.horizontal, margem)
    }
}
/// Os gêneros em linhas, com a capa de um disco de cada.
struct GenerosAntigos: View { var body: some View { let a = Acervo.eu; LazyVStack(spacing: 0) { ForEach(a.generos) { g in Fileira(r: .genero(g.k), c: g.c, t: g.t, s: quantas(g.l.count)) { MenuLista(l: a.m(g.l), nome: g.t, fixo: "ge:" + g.k) } } } } }
/// O alto de uma playlist: a arte, o nome fino, quem fez, e os botões na linha de baixo.
struct CabecaLista<A: View, M: View>: View {
    let t, quem: String, l: [Musica]; var fixo = "", sobre = "", foto = ""
    @ViewBuilder let arte: () -> A
    @ViewBuilder let menu: () -> M
    @Environment(\.realce) private var realce
    var body: some View {
        let b = Baixados.eu, ids = l.map(\.id), vai = b.andando(ids), cor = realce ?? .rosa
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 13) {
                arte().overlay(alignment: .bottomTrailing) { if !l.isEmpty { TocaCapa( nome: tr("Play", "Tocar"), on: toca(t)) { if Tocador.eu.de == t { Tocador.eu.alterna() } else { Tocador.eu.toca(l, de: t) } } } }
                VStack(alignment: .leading, spacing: 4) {
                    Text(t).font(.geist(20, 300)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    if !quem.isEmpty { Text(quem).font(.geist(12.5)).lineLimit(1) }
                    Text(l.isEmpty ? tr("Press and hold a song to add it here.", "Segure uma música pra pôr ela aqui.") : quantas(l.count)).font(.geist(11.5)).opacity(0.5)
                    Spacer(minLength: 0)
                    HStack(spacing: 0) {
                        if !l.isEmpty { Button { Caminho.eu.poeEm = l } label: { Image(systemName: "plus").font(.system(size: 21, weight: .light)).frame(width: 40, height: 30, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(Toque()).foregroundStyle(cor).accessibilityLabel(tr("Add to Playlist", "Pôr numa playlist")); Spacer(minLength: 0); if !fixo.isEmpty { Fixa84(k: fixo, cor: cor); Spacer(minLength: 0) }; if vai { Button { b.para(ids) } label: { Text(tr("Stop download", "Parar de baixar")).font(.geist(12)).foregroundStyle(cor).frame(height: 30).contentShape(Rectangle()) }.buttonStyle(Toque()) }; Spacer(minLength: 0); Button { envia(t) } label: { Image(systemName: "square.and.arrow.up").font(.system(size: 19, weight: .light)).foregroundStyle(cor).frame(width: 44, height: 30).offset(y: -2).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Share", "Enviar")) }
                        Cardapio(c: foto.isEmpty ? l.first?.c ?? "" : foto, t: t, s: quantas(l.count), menu: menu) { Pontos(cor: cor).frame(height: 30) }.accessibilityLabel(tr("More", "Mais"))
                    }
                }.frame(maxWidth: .infinity, minHeight: 134, alignment: .leading)
            }.padding(.bottom, 16)
            if !sobre.isEmpty { Traco(recuo: 0).padding(.trailing, -margem); Text(sobre).font(.geist(13)).lineSpacing(3).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 17) }
            Traco(recuo: 0).padding(.trailing, -margem); if l.count > 1 { LinhaMistura(l: l, de: t); Traco(recuo: 0).padding(.trailing, -margem) }
        }.padding(.horizontal, margem)
    }
}

/// O coração do alto de um álbum ou playlist: deixa ele fixado.
struct Fixa84: View {
    let k: String, cor: Color
    var body: some View { let a = Acervo.eu, on = a.fixados.contains(k); Button { a.fixa(k) } label: { Image(systemName: on ? "heart.fill" : "heart").font(.system(size: 20, weight: .light)).foregroundStyle(cor).frame(width: 44, height: 30).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(on ? tr("Unpin", "Desafixar") : tr("Pin", "Fixar")) }
}
/// A setinha aberta e fina do lado de um nome que abre uma lista.
struct Bico: View { var body: some View { Path { p in p.move(to: CGPoint(x: 0.5, y: 0.5)); p.addQuadCurve(to: CGPoint(x: 5, y: 3.2), control: CGPoint(x: 2.6, y: 2.9)); p.addQuadCurve(to: CGPoint(x: 9.5, y: 0.5), control: CGPoint(x: 7.4, y: 2.9)) }.stroke(style: StrokeStyle(lineWidth: 1, lineCap: .round)).frame(width: 10, height: 4).padding(.top, 4).accessibilityHidden(true) } }
/// A página de escolher o gênero, que subia por cima de tudo.
private struct Generos84: View {
    @Environment(\.dismiss) private var fecha
    var body: some View {
        ScrollView { LazyVStack(alignment: .leading, spacing: 0) { ForEach(Acervo.eu.generos) { g in Button { fecha(); Caminho.eu.vai(.genero(g.k)) } label: { Text(g.t).font(.geist(16)).lineLimit(1).frame(maxWidth: .infinity, minHeight: 47.5, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain); Traco(recuo: 0) } }.padding(.leading, margem) }
            .safeAreaInset(edge: .top, spacing: 0) { ZStack { NomeBarra(t: tr("Genres", "Gêneros")); HStack { Spacer(); Button { fecha() } label: { Text(tr("Cancel", "Cancelar")).font(.geist(17)).foregroundStyle(Color.rosa).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(.plain) } }.padding(.horizontal, margem).frame(height: 44).background { VidroAntigo().ignoresSafeArea(edges: .top) }.overlay(alignment: .bottom) { Rectangle().fill(.tinto.opacity(0.3)).frame(height: 0.5) } }
            .foregroundStyle(.tinto).background(Color.papel.ignoresSafeArea())
    }
}
/// Pediu só o que está no iPhone, e não tem nada: a página colorida que convida a baixar.
private struct SemRede84: View {
    @Binding var soAqui: Bool
    var body: some View {
        let tinta = Color(red: 0.04, green: 0.2, blue: 0.36)
        VStack(spacing: 18) {
            Text(tr("Going offline?", "Vai ficar sem internet?")).font(.geist(25, 300))
            Text(tr("Take some music with you. Tap the three dots on a song or an album, then Make Available Offline.", "Leve música com você. Toque nos três pontos de uma música ou de um álbum e em Deixar neste iPhone.")).font(.geist(16)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Button { withAnimation { soAqui = false } } label: { Text(tr("Show All Music", "Mostrar tudo")).font(.geist(16)).frame(maxWidth: .infinity).frame(height: 42).overlay(Capsule().strokeBorder(tinta, lineWidth: 1)).contentShape(Capsule()) }.buttonStyle(Toque())
        }.multilineTextAlignment(.center).padding(.horizontal, 24).foregroundStyle(tinta).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { ZStack { LinearGradient(colors: [Color(red: 0.24, green: 0.62, blue: 0.86), Color(red: 0.2, green: 0.7, blue: 0.82), Color(red: 0.16, green: 0.48, blue: 0.85)], startPoint: .top, endPoint: .bottom); RadialGradient(colors: [Color(red: 0.22, green: 0.68, blue: 0.3), .clear], center: .topTrailing, startRadius: 0, endRadius: 330) }.ignoresSafeArea() }
    }
}
