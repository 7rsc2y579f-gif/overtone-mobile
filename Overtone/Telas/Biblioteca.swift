import SwiftUI

struct Biblioteca: View {
    enum Parte: String, CaseIterable { case albuns, artistas, playlists, musicas }
    @AppStorage("parteBib") private var parte = Parte.albuns
    @AppStorage("ordemAl") private var ordemAl = "d"
    @AppStorage("ordemMu") private var ordemMu = "t"
    @State private var nova = false
    @State private var nome = ""
    @State private var mus: [Musica] = []
    @State private var alb: [Album] = []
    @State private var art: [Artista] = []
    var body: some View {
        let a = Acervo.eu
        VStack(spacing: 0) {
            Titulo(t: tr("Library", "Biblioteca")) {
                if let l = ordens { Cardapio { Opcoes(t: tr("Sort by", "Ordenar por"), l: l.map { ($0.0, $0.1) }, v: parte == .albuns ? $ordemAl : $ordemMu) } label: { Ic("sliders-horizontal", 25).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel(tr("Sort by", "Ordenar por")) }
                Cardapio {
                    Button { nome = ""; nova = true } label: { Label { Text(tr("New playlist", "Nova playlist")) } icon: { Image("plus") } }
                    Section { Button { Caminho.eu.vai(.mes) } label: { Label { Text(tr("Your Month", "Seu mês")) } icon: { Image("headphones") } }; Button { Caminho.eu.vai(.comprar) } label: { Label { Text(tr("Buy Later", "Comprar depois")) } icon: { Image("shopping-bag") } }; Button { Caminho.eu.vai(.faxina) } label: { Label { Text(tr("Clean Up", "Faxina")) } icon: { Image("broom") } } }
                } label: { Ic("dots-three", 25).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais"))
            }
            HStack(spacing: 10) { porta("users", tr("Friends", "Amigos"), Amigos.eu.novas, .amigos); porta("book-open", "Audiobooks", 0, .livros); porta("arrow-line-down", tr("Downloaded", "Baixadas"), 0, .baixadas) }.padding(.horizontal, margem).padding(.top, 8)
            ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { ForEach(Parte.allCases, id: \.self) { p in Ficha(t: titulo(p), on: p == parte) { parte = p } } }.padding(.horizontal, margem) }.scrollBounceBehavior(.basedOnSize, axes: .horizontal).padding(.top, 12).padding(.bottom, 10)
            ScrollView {
                if a.musicas.isEmpty { Espera() } else { LazyVStack(spacing: 0) { dentro }.padding(.top, 6).padding(.bottom, 24) }
            }.id(parte).refreshable { await a.abre() }
        }.foregroundStyle(.tinto).naCorDeAgora().toolbar(.hidden, for: .navigationBar)
        .task(id: parte.rawValue + ordemMu + ordemAl + "\(a.musicas.count)") { switch parte { case .musicas: mus = TodasMusicas.arruma("", ordemMu); case .albuns: alb = TodosAlbuns.arruma("", ordemAl); case .artistas: art = a.artistas.sorted { $0.n.localizedStandardCompare($1.n) == .orderedAscending }; default: break } }
        .aviso(tr("New playlist", "Nova playlist"), isPresented: $nova) { TextField(tr("Name", "Nome"), text: $nome); Button(tr("Create", "Criar")) { let n = nome.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Task { if let i = await a.fazPlaylist(n, []) { Caminho.eu.vai(.lista(i)) } } } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
    }
    @ViewBuilder private var dentro: some View {
        let a = Acervo.eu
        switch parte {
        case .albuns:
            let f = a.fixados.compactMap(Fixo.init); if !f.isEmpty { Cabeca(t: tr("Pinned", "Fixadas")).padding(.bottom, 10); Fita { ForEach(f) { CartaoFixo(f: $0).frame(width: 92) } }.padding(.bottom, 20) }
            Grade(l: alb)
        case .artistas:
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 3), spacing: 18) { ForEach(art) { o in NavigationLink(value: Rota.artista(o.n)) { VStack(spacing: 7) { Capa(c: o.c, raio: 80, grande: true); Text(o.n).font(.geist(14, 550)).lineLimit(1) } }.buttonStyle(Toque(escala: 0.96)) } }.padding(.horizontal, margem)
        case .playlists: ListaPlaylists { nome = ""; nova = true }
        case .musicas:
            Dupla { Tocador.eu.toca(mus, de: tr("Songs", "Músicas")) } mistura: { Tocador.eu.mistura(mus, de: tr("Songs", "Músicas")) }.padding(.horizontal, margem).padding(.bottom, 8)
            ForEach(Array(mus.enumerated()), id: \.element.id) { i, x in VStack(spacing: 0) { if i > 0 { Traco() }; Linha(x: x) { Tocador.eu.toca(mus, i, de: tr("Songs", "Músicas")) } }.padding(.horizontal, margem) }
        }
    }
    private func porta(_ i: String, _ t: String, _ n: Int, _ r: Rota) -> some View {
        NavigationLink(value: r) { VStack(alignment: .leading, spacing: 8) { HStack { Ic(i, 21); Spacer(); if n > 0 { Text("\(n)").font(.geist(12, 700)).monospacedDigit().foregroundStyle(.sobre.opacity(0.85)).padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20).placa(1, .botao) } }.frame(height: 21); Text(t).font(.geist(14, 600)).lineLimit(1).minimumScaleFactor(0.8) }.padding(.horizontal, 12).padding(.vertical, 11).frame(maxWidth: .infinity, alignment: .leading).placa(0.1, .cartao(12)).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.97))
    }
    private func titulo(_ p: Parte) -> String { switch p { case .albuns: tr("Albums", "Álbuns"); case .artistas: tr("Artists", "Artistas"); case .playlists: "Playlists"; case .musicas: tr("Songs", "Músicas") } }
    private var ordens: [(String, String)]? { parte == .albuns ? TodosAlbuns.ordens : parte == .musicas ? TodasMusicas.ordens : nil }
}
/// Um botãozinho de escolher.
struct Ficha: View {
    let t: String, on: Bool; var x = false; let f: () -> Void
    var body: some View { if Epoca.on { antiga } else { nova } }
    private var antiga: some View { let c = Color.tinta; return Button(action: f) { Text(t).font(.geist(13, 550)).lineLimit(1).fixedSize().foregroundStyle(on ? Color.sobre.opacity(0.85) : c).padding(.horizontal, 12).frame(height: 30).background(on ? c : .clear, in: RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(c, lineWidth: 1)).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.95)).accessibilityAddTraits(on ? .isSelected : []) }
    private var nova: some View { Button(action: f) { HStack(spacing: 6) { Text(t).font(.geist(14.5, 600)).lineLimit(1).fixedSize(); if x { Ic("x", 11).opacity(0.6) } }.foregroundStyle(on ? Color.sobre.opacity(0.85) : Color.tinta).padding(.horizontal, 14).frame(height: 36).placa(on ? 0.94 : 0.14, .botao).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.95)).accessibilityAddTraits(on ? .isSelected : []) }
}

/// Uma coisa fixada: "al:", "ar:", "mx:", "pl:", "m:" e a chave.
@MainActor struct Fixo: Identifiable {
    let id, c, t: String; let r: Rota?, x: Musica?
    init?(_ q: String) {
        let a = Acervo.eu, k = String(q.drop { $0 != ":" }.dropFirst()), tipo = q.split(separator: ":").first ?? ""; id = q
        switch tipo {
        case "al": guard let o = a.porAlbum[k] else { return nil }; c = o.c; t = o.t; r = .album(k); x = nil
        case "ar": guard let o = a.porArtista[k] else { return nil }; c = o.c; t = o.n; r = .artista(k); x = nil
        case "mx": guard let o = a.mixes.first(where: { $0.k == k }) else { return nil }; c = o.c; t = o.t; r = .mix(k); x = nil
        case "pl": guard let o = a.playlists.first(where: { $0.id == k }) else { return nil }; c = FotosLista.eu.capa(o.id) ?? a.m(o.l).first?.c ?? ""; t = o.n; r = .lista(k); x = nil
        case "m": guard let o = a.porId[k] else { return nil }; c = o.c; t = o.t; r = nil; x = o
        default: return nil
        }
    }
}
struct CartaoFixo: View {
    let f: Fixo
    var body: some View {
        Button { if let r = f.r { Caminho.eu.vai(r) } else if let x = f.x { Tocador.eu.toca([x], de: x.t) } } label: { VStack(spacing: 6) { Capa(c: f.c, raio: 9); Text(f.t).font(.geist(12.5, 500)).lineLimit(1) } }.buttonStyle(Toque(escala: 0.96))
            .segura { Button { Acervo.eu.fixa(f.id) } label: { Label { Text(tr("Unpin", "Desafixar")) } icon: { Image("push-pin-slash") } } }
    }
}

struct Grade: View {
    let l: [Album]
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 13, alignment: .top), count: 3), spacing: 18) {
            ForEach(l) { o in NavigationLink(value: Rota.album(o.k)) { VStack(alignment: .leading, spacing: 2) { Capa(c: o.c, raio: 9, grande: true).padding(.bottom, 5); Text(o.t).font(.geist(14, 550)).lineLimit(1); Text(o.a).font(.geist(12.5)).foregroundStyle(Color.t2).lineLimit(1) } }.buttonStyle(Toque(escala: 0.97)).segura(c: o.c, t: o.t, s: o.a) { MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "al:" + o.k) } }
        }.padding(.horizontal, margem).padding(.bottom, 20)
    }
}
struct GradeAlbuns: View { let titulo: String, l: [Album]; var body: some View { ScrollView { Grade(l: l).padding(.top, 8) }.navigationTitle(titulo).navigationBarTitleDisplayMode(.inline).naCor(l.first?.c ?? "") } }

struct TodosAlbuns: View {
    @State private var q = ""
    @State private var ordem = UserDefaults.standard.string(forKey: "ordemAl") ?? "t"
    var body: some View {
        let l = Self.arruma(q, ordem)
        ScrollView { Grade(l: l).padding(.top, 8) }.navigationTitle(tr("Albums", "Álbuns")).navigationBarTitleDisplayMode(.inline).searchable(text: $q, prompt: tr("Find in albums", "Achar nos álbuns")).naCorDeAgora()
            .toolbar { Ordem(v: $ordem, k: "ordemAl", l: Self.ordens) }
    }
}
extension TodosAlbuns {
    static var ordens: [(String, String)] { [("t", tr("Title", "Nome")), ("a", tr("Artist", "Artista")), ("d", tr("Recently added", "Chegaram há pouco")), ("y", tr("Year", "Ano"))] }
    static func arruma(_ q: String, _ ordem: String) -> [Album] {
        func antes(_ x: String, _ y: String) -> Bool { x.localizedStandardCompare(y) == .orderedAscending }
        let l = Acervo.eu.albuns.filter { q.isEmpty || ($0.t + " " + $0.a).localizedStandardContains(q) }
        switch ordem {
        case "a": return l.sorted { (x: Album, y: Album) -> Bool in x.a != y.a ? antes(x.a, y.a) : x.y < y.y }
        case "d": return l.sorted { (x: Album, y: Album) -> Bool in x.d > y.d }
        case "y": return l.sorted { (x: Album, y: Album) -> Bool in x.y > y.y }
        default: return l.sorted { (x: Album, y: Album) -> Bool in antes(x.t, y.t) }
        }
    }
}
struct Ordem: ToolbarContent {
    @Binding var v: String
    let k: String, l: [(String, String)]
    var body: some ToolbarContent { ToolbarItem(placement: .topBarTrailing) { Cardapio { Opcoes(t: tr("Sort by", "Ordenar por"), l: l.map { ($0.0, $0.1) }, v: $v) } label: { Ic("sort-ascending", 21) }.tint(Color.tinta).accessibilityLabel(tr("Sort by", "Ordenar por")).onChange(of: v) { _, n in UserDefaults.standard.set(n, forKey: k) } } }
}

struct TodasMusicas: View {
    @State private var q = ""
    @State private var ordem = UserDefaults.standard.string(forKey: "ordemMu") ?? "t"
    @State private var l: [Musica] = []
    var body: some View {
        List {
            Section { Dupla { Tocador.eu.toca(l, de: tr("Songs", "Músicas")) } mistura: { Tocador.eu.mistura(l, de: tr("Songs", "Músicas")) } }.listRowInsets(EdgeInsets(top: 8, leading: margem, bottom: 10, trailing: margem)).listRowSeparator(.hidden).listRowBackground(Color.clear)
            ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Linha(x: x) { Tocador.eu.toca(l, i, de: tr("Songs", "Músicas")) }.listRowInsets(EdgeInsets(top: 0, leading: margem, bottom: 0, trailing: margem)).listRowBackground(Color.clear).listRowSeparatorTint(Color.risco).alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] } }
        }.listStyle(.plain).scrollContentBackground(.hidden).navigationTitle(tr("Songs", "Músicas")).navigationBarTitleDisplayMode(.inline).searchable(text: $q, prompt: tr("Find in songs", "Achar nas músicas")).naCorDeAgora()
            .toolbar { Ordem(v: $ordem, k: "ordemMu", l: Self.ordens) }
            .task(id: ordem + q + "\(Acervo.eu.musicas.count)") { l = Self.arruma(q, ordem) }
    }
    static var ordens: [(String, String)] { [("t", tr("Title", "Nome")), ("a", tr("Artist", "Artista")), ("d", tr("Recently added", "Chegaram há pouco")), ("q", tr("Most played", "Mais tocadas"))] }
    static func arruma(_ q: String, _ ordem: String) -> [Musica] {
        let a = Acervo.eu, v = a.vezes; var l = a.musicas.filter { q.isEmpty || ($0.t + " " + $0.a + " " + $0.al).localizedStandardContains(q) }
        func antes(_ x: String, _ y: String) -> Bool { x.localizedStandardCompare(y) == .orderedAscending }
        switch ordem {
        case "a": l.sort { (x: Musica, y: Musica) -> Bool in x.p != y.p ? antes(x.p, y.p) : antes(x.t, y.t) }
        case "d": l.sort { (x: Musica, y: Musica) -> Bool in x.d > y.d }
        case "q": l.sort { (x: Musica, y: Musica) -> Bool in (v[x.id] ?? 0) > (v[y.id] ?? 0) }
        default: l.sort { (x: Musica, y: Musica) -> Bool in antes(x.t, y.t) }
        }
        return l
    }
}
/// Tocar e misturar, lado a lado.
struct Dupla: View {
    let toca, mistura: () -> Void
    init(toca: @escaping () -> Void, mistura: @escaping () -> Void) { self.toca = toca; self.mistura = mistura }
    var body: some View { if Epoca.on { VStack(spacing: 0) { Button(action: mistura) { HStack { Text(tr("Shuffle", "Misturar")).font(.geist(17)); Spacer(); Traco84(q: .mistura, alto: 17) }.foregroundStyle(Color.rosa).frame(height: 47.5).contentShape(Rectangle()) }.buttonStyle(.plain); Traco(recuo: 0) } } else { novo } }
    private var novo: some View { HStack(spacing: 12) { b("play-fill", tr("Play", "Tocar"), toca); b("shuffle", tr("Shuffle", "Misturar"), mistura) } }
    private func b(_ i: String, _ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { HStack(spacing: 8) { Ic(i, 17); Text(t).font(.geist(16, 600)) }.foregroundStyle(Color.tinta).frame(maxWidth: .infinity).frame(height: Epoca.on ? 36 : 46).placa(Epoca.on ? 0 : 0.1, .cartao(12)).overlay { if Epoca.on { RoundedRectangle(cornerRadius: 5).strokeBorder(Color.tinta, lineWidth: 1) } }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.97)) }
}

struct TodosArtistas: View {
    @State private var q = ""
    var body: some View {
        let l = Acervo.eu.artistas.filter { q.isEmpty || $0.n.localizedStandardContains(q) }.sorted { $0.n.localizedStandardCompare($1.n) == .orderedAscending }
        List(l) { o in Button { Caminho.eu.vai(.artista(o.n)) } label: { HStack(spacing: 14) { Capa(c: o.c, lado: Epoca.on ? 56 : 46, raio: Epoca.on ? 0 : 23); Text(o.n).font(.geist(17)).lineLimit(1); Spacer(); Ic("caret-right", 13).foregroundStyle(Color.t3) }.contentShape(Rectangle()) }.buttonStyle(.plain).listRowInsets(EdgeInsets(top: 5, leading: 20, bottom: 5, trailing: 20)).listRowBackground(Color.clear).listRowSeparatorTint(Color.risco).alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] } }
            .listStyle(.plain).scrollContentBackground(.hidden).navigationTitle(tr("Artists", "Artistas")).navigationBarTitleDisplayMode(.inline).searchable(text: $q, prompt: tr("Find in artists", "Achar nos artistas")).naCorDeAgora()
    }
}
struct TodosGeneros: View { var body: some View { ScrollView { GradeGeneros() }.navigationTitle(tr("Genres", "Gêneros")).navigationBarTitleDisplayMode(.inline).naCorDeAgora() } }
struct GradeGeneros: View { var body: some View { if Epoca.on { GenerosAntigos() } else { grade } }
    private var grade: some View { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) { ForEach(Acervo.eu.generos) { g in NavigationLink(value: Rota.genero(g.k)) { Duotom(c: g.c, t: g.t, cor: g.cor) }.buttonStyle(Toque(escala: 0.97)) } }.padding(.horizontal, margem).padding(.vertical, 10) } }

struct TodasPlaylists: View {
    @State private var nova = false
    @State private var nome = ""
    var body: some View {
        ScrollView { ListaPlaylists { nome = ""; nova = true } }.navigationTitle("Playlists").navigationBarTitleDisplayMode(.inline).naCorDeAgora()
            .aviso(tr("New playlist", "Nova playlist"), isPresented: $nova) { TextField(tr("Name", "Nome"), text: $nome); Button(tr("Create", "Criar")) { let n = nome.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Task { if let i = await Acervo.eu.fazPlaylist(n, []) { Caminho.eu.vai(.lista(i)) } } } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
    }
}
struct ListaPlaylists: View {
    let nova: () -> Void
    var body: some View {
        let a = Acervo.eu
        LazyVStack(spacing: 0) {
            Button(action: nova) { linha { RoundedRectangle(cornerRadius: Epoca.on ? 0 : 9).fill(.tinto.opacity(Epoca.on ? 0 : 0.14)).frame(width: 56, height: 56).overlay { if Epoca.on { Rectangle().strokeBorder(Color.rosa.opacity(0.5), lineWidth: 0.7) } }.overlay { Ic("plus", 22).foregroundStyle(Color.tinta) } } _: { Text(tr("New playlist", "Nova playlist")) } }.buttonStyle(Toque(escala: 0.985))
            NavigationLink(value: Rota.favoritas) { linha { Group { if Epoca.on { ArteIcone(ic: "heart-fill", lado: 56) } else { RoundedRectangle(cornerRadius: 9).fill(Color.coracao).frame(width: 56, height: 56).overlay { Ic("heart-fill", 24).foregroundStyle(.tinto) } } } } _: { Text(tr("Favorite songs", "Favoritas")) } }.buttonStyle(Toque(escala: 0.985))
            ForEach(a.playlists) { p in NavigationLink(value: Rota.lista(p.id)) { linha { Mosaico(l: a.m(p.l), lado: 56, pl: p.id) } _: { VStack(alignment: .leading, spacing: 2) { Text(p.n).lineLimit(1); Text(quanto(a.m(p.l))).font(.geist(13)).foregroundStyle(Color.t2) } } }.buttonStyle(Toque(escala: 0.985)).segura { MenuLista(l: a.m(p.l), nome: p.n, fixo: "pl:" + p.id) } }
        }.padding(.horizontal, margem)
    }
    private func linha(_ i: () -> some View, _ t: () -> some View) -> some View { HStack(spacing: 14) { i(); t().font(.geist(17, 500)); Spacer(); Ic("caret-right", 13).foregroundStyle(Color.t3) }.padding(.vertical, 7).contentShape(Rectangle()) }
}
/// Quatro capas juntas, ou uma só.
struct Mosaico: View {
    let l: [Musica], lado: CGFloat; var pl = ""
    var body: some View {
        // a foto que a pessoa escolheu; sem ela, uma capa de cada disco
        let foto = pl.isEmpty ? [] : FotosLista.eu.tem[pl] ?? [], c = foto.count == 1 || foto.count == 4 ? foto : l.reduce(into: (c: [String](), k: Set<String>())) { r, x in if r.c.count < 4, !x.c.isEmpty, !r.c.contains(x.c), r.k.insert(x.k.isEmpty ? x.id : x.k).inserted { r.c.append(x.c) } }.c
        if c.count < 4 { Capa(c: c.first ?? "", lado: lado, raio: Epoca.on ? 2 : lado > 100 ? 12 : 8) } else { VStack(spacing: 0) { HStack(spacing: 0) { Capa(c: c[0], lado: lado / 2, raio: 0); Capa(c: c[1], lado: lado / 2, raio: 0) }; HStack(spacing: 0) { Capa(c: c[2], lado: lado / 2, raio: 0); Capa(c: c[3], lado: lado / 2, raio: 0) } }.clipShape(RoundedRectangle(cornerRadius: Epoca.on ? 0 : lado > 100 ? 12 : 8, style: .continuous)) }
    }
}
struct Baixadas: View {
    var body: some View {
        let a = Acervo.eu, b = Baixados.eu, l = a.m(Array(b.tem.keys)).sorted { $0.p != $1.p ? $0.p < $1.p : ($0.al, $0.n) < ($1.al, $1.n) }
        if l.isEmpty && b.indo.isEmpty { Vazio(ic: "download-simple", t: tr("Nothing downloaded yet", "Nada baixado ainda"), s: tr("Press and hold a song or album to keep it on this iPhone.", "Segure uma música ou um álbum pra guardar neste iPhone.")).navigationTitle(tr("Downloaded", "Baixadas")).navigationBarTitleDisplayMode(.inline) }
        else { PaginaLista(titulo: tr("Downloaded", "Baixadas"), sub: ByteCountFormatter.string(fromByteCount: Int64(b.ocupa()), countStyle: .file), l: l, coracao: false, ic: "download-simple") }
    }
}

/// Procura um nome, ou entende um pedido inteiro: "3 do Queen, 5 indies e algumas das que mais ouço".
struct Busca: View {
    @State private var q = Demo.modo == "frase" ? "3 songs by Copper Engine, 5 indie and my most played" : ""
    @State private var r: Achado?
    @State private var p: Pedidos?
    @State private var doElo: (q: String, l: [String])?
    @State private var sal = 0
    @State private var tira: [String] = []
    @FocusState private var foco: Bool
    @AppStorage("buscas84") private var velhas = ""
    /// As últimas buscas que acharam alguma coisa, uma por linha.
    private func lembra(_ t: String) { let n = t.trimmingCharacters(in: .whitespacesAndNewlines); if n.count > 1 { velhas = ([n] + velhas.split(separator: "\n").map(String.init).filter { $0.lowercased() != n.lowercased() }).prefix(8).joined(separator: "\n") } }
    @ViewBuilder private var recentes: some View {
        let l = velhas.split(separator: "\n").map(String.init)
        if !l.isEmpty {
            Cabeca(t: tr("Recent", "Recentes")).overlay(alignment: .trailing) { Button { velhas = "" } label: { Text(tr("Clear", "Limpar")).font(.geist(12.5)).foregroundStyle(Color.rosa).padding(.horizontal, margem).frame(height: 34).contentShape(Rectangle()) }.buttonStyle(.plain) }.padding(.top, 14).padding(.bottom, 4)
            ForEach(l, id: \.self) { t in Button { foco = false; q = t } label: { VStack(spacing: 0) { Text(t).font(.geist(16)).foregroundStyle(Color.rosa).lineLimit(1).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading); Color.risco.frame(height: 0.5) }.padding(.leading, margem).contentShape(Rectangle()) }.buttonStyle(.plain) }
        }
    }
    var body: some View {
        let a = Acervo.eu, vazia = q.trimmingCharacters(in: .whitespaces).isEmpty
        VStack(spacing: 0) {
            if !Epoca.on { Titulo(t: tr("Search", "Buscar")) { if p != nil { Cardapio { Button { Caminho.eu.poeEm = a.m(p?.l ?? []) } label: { Label { Text(tr("Add to Playlist", "Pôr numa playlist")) } icon: { Image("playlist") } }; Button { Tocador.eu.noFim(a.m(p?.l ?? [])) } label: { Label { Text(tr("Play last", "Tocar por último")) } icon: { Image("list") } } } label: { Ic("dots-three", 26).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais")) } } } else { campo.background { VidroAntigo().ignoresSafeArea(edges: .top) }; Rectangle().fill(.tinto.opacity(0.3)).frame(height: 0.5) }
            ScrollView {
                if a.musicas.isEmpty { Espera() } else if vazia { if Epoca.on { recentes; Cabeca(t: tr("Browse Genres", "Procurar por gênero")).padding(.top, 14).padding(.bottom, 4) }; GradeGeneros() } else if let p { lista(p) } else if let r { achado(r) }
            }.scrollDismissesKeyboard(.immediately).mask { LinearGradient(stops: [.init(color: .black, location: 0.93), .init(color: Epoca.on ? .black : .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            if !Epoca.on { campo }
        }.naCorDeAgora().toolbar(.hidden, for: .navigationBar)
        .onChange(of: Caminho.eu.elo, initial: true) { _, e in if !e.isEmpty { q = e; Caminho.eu.elo = "" } }
        .task(id: q + "\u{1}\(sal)\u{1}" + tira.joined(separator: "\u{1}")) {
            if let u = Elo.link(q) { while a.musicas.isEmpty { try? await Task.sleep(for: .milliseconds(200)); if Task.isCancelled { return } }; await segue(u); return }
            try? await Task.sleep(for: .milliseconds(110)); if Task.isCancelled { return }; if let e = doElo, e.q == q { p = nil; r = Achado(l: e.l, ar: [], al: []); return }; let n = await a.frase(q, sal: sal, tira: tira); if Task.isCancelled { return }
            if let n, !n.p.isEmpty { p = n } else { let v = await a.busca(q); if !Task.isCancelled { p = nil; r = v } }
            // só guarda a busca que parou e achou alguma coisa
            try? await Task.sleep(for: .milliseconds(1500)); if !Task.isCancelled, !q.isEmpty, !(p?.l.isEmpty ?? true) || !((r?.l ?? []) + (r?.ar ?? []) + (r?.al ?? [])).isEmpty { lembra(q) }
        }
    }
    @ViewBuilder private var campo: some View {
        let a = Acervo.eu, vazia = q.trimmingCharacters(in: .whitespaces).isEmpty
            VStack(spacing: 12) {
                if let p, !vazia { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 8) { ForEach(Array(p.p.enumerated()), id: \.offset) { _, o in Ficha(t: o.nao.isEmpty ? o.n : tr("Didn't find \(o.nao)", "Não achei \(o.nao)"), on: false, x: p.p.count > 1) { tira.append(o.txt) }.opacity(o.tem == 0 ? 0.5 : 1) } }.padding(.horizontal, margem) } }
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        if Epoca.on { Ic("magnifying-glass", 15).foregroundStyle(Color.t2) }
                        TextField("", text: $q, prompt: Text(tr("A name, or a whole request", "Um nome, ou um pedido inteiro")).foregroundStyle(.tinto.opacity(0.5)), axis: .vertical).lineLimit(1...3).focused($foco).autocorrectionDisabled().submitLabel(.search).onChange(of: q) { v, n in if n.contains("\n") { q = n.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces); foco = false } else if v != n { tira = []; sal = 0 } }
                        if !q.isEmpty { Button { q = ""; foco = true } label: { Ic("x", 14).opacity(0.6).frame(width: 30, height: 30).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Clear", "Limpar")) }
                    }.font(.geist(16)).padding(.leading, Epoca.on ? 9 : 16).padding(.trailing, 8).frame(minHeight: Epoca.on ? 32 : 46).padding(.vertical, 1).placa(0.15, .cartao(23)).background { if Epoca.on { RoundedRectangle(cornerRadius: 5).fill(.tinto.opacity(0.07)) } }
                    if let p { Button { foco = false; Tocador.eu.toca(a.m(p.l), de: tr("Your request", "O seu pedido")) } label: { Ic("play-fill", 21).foregroundStyle(.sobre.opacity(0.88)).offset(x: 1).frame(width: Epoca.on ? 34 : 46, height: Epoca.on ? 34 : 46).placa(1, .redondo) }.buttonStyle(Toque()).disabled(p.l.isEmpty).accessibilityLabel(tr("Play", "Tocar")) }
                    if Epoca.on { Button { foco = false; q = ""; Caminho.eu.aba = Caminho.eu.antes } label: { Text(tr("Cancel", "Cancelar")).font(.geist(17)).foregroundStyle(Color.rosa).fixedSize().frame(height: 34).contentShape(Rectangle()) }.buttonStyle(.plain) }
                }.padding(.horizontal, margem)
            }.padding(.vertical, Epoca.on ? 8 : 12)
    }
    /// Troca o link pelo nome da música, com ela já achada se estiver aqui.
    private func segue(_ u: URL) async {
        do { let o = try await Elo.qual(u); if Task.isCancelled { return }; if o.t.isEmpty { throw URLError(.cannotParseResponse) }
            let l = Elo.daqui(o.t, o.a), n = (o.t + " " + o.a).trimmingCharacters(in: .whitespaces); if l.isEmpty { Recado.eu.diz(tr("\(o.t) isn't in your library yet.", "\(o.t) ainda não está na sua biblioteca.")) } else { doElo = (n, l) }; foco = false; q = n
        } catch { if !Task.isCancelled { Recado.eu.diz(tr("I couldn't find out which song that link is.", "Não consegui descobrir que música é essa do link.")) } }
    }
    private func lista(_ p: Pedidos) -> some View {
        let l = Acervo.eu.m(p.l), n = p.p.count
        return LazyVStack(spacing: 0) {
            HStack { Text("\(n == 1 ? tr("1 request", "1 pedido") : tr("\(n) requests", "\(n) pedidos")), \(quanto(l))").font(.geist(14.5, 600)).foregroundStyle(.tinto.opacity(0.72)); Spacer(); Button { sal += 1 } label: { HStack(spacing: 6) { Ic("arrow-clockwise", 15); Text(tr("Others", "Outras")) }.font(.geist(14, 600)).foregroundStyle(.tinto.opacity(0.85)).frame(height: 36).contentShape(Rectangle()) }.buttonStyle(Toque()) }
            ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Linha(x: x) { Tocador.eu.toca(l, i, de: tr("Your request", "O seu pedido")) } }
        }.padding(.horizontal, margem)
    }
    @ViewBuilder private func achado(_ r: Achado) -> some View {
        let a = Acervo.eu, ar = r.ar.compactMap { a.porArtista[$0] }, al = r.al.compactMap { a.porAlbum[$0] }, l = a.m(r.l)
        if r.l.isEmpty && r.al.isEmpty && r.ar.isEmpty { if Epoca.on { VStack(spacing: 18) { Image(systemName: "magnifyingglass").font(.system(size: 104, weight: .ultraLight)).foregroundStyle(Color.t3); Text(tr("No results found for \u{201C}\(q)\u{201D}", "Nada encontrado pra \u{201C}\(q)\u{201D}")).font(.geist(16)).foregroundStyle(Color.t2).multilineTextAlignment(.center) }.padding(.horizontal, 32).padding(.top, 90).frame(maxWidth: .infinity) } else { Vazio(ic: "magnifying-glass", t: tr("Nothing for \u{201C}\(q)\u{201D}", "Nada com \u{201C}\(q)\u{201D}")).padding(.top, 60) } }
        LazyVStack(spacing: Epoca.on ? 0 : 12) {
            if Epoca.on { achadoAntigo(ar, al, l) } else {
            if !ar.isEmpty { Fita(vao: 16) { ForEach(ar) { o in NavigationLink(value: Rota.artista(o.n)) { Cartao(c: o.c, t: o.n, s: "", lado: 88, redondo: true) }.buttonStyle(Toque(escala: 0.96)) } } }
            if !l.isEmpty { Cabeca(t: tr("Songs", "Músicas")).padding(.top, 8); VStack(spacing: 0) { ForEach(Array(l.prefix(al.isEmpty ? 80 : 6).enumerated()), id: \.element.id) { i, x in Linha(x: x) { Tocador.eu.toca(l, i, de: tr("Search", "Busca")) } } }.padding(.horizontal, margem) }
            if !al.isEmpty { Cabeca(t: tr("Albums", "Álbuns")).padding(.top, 8); Fita { ForEach(al) { CartaoAlbum(o: $0) } } }
            if !al.isEmpty, l.count > 6 { VStack(spacing: 0) { ForEach(Array(l.enumerated()).dropFirst(6), id: \.element.id) { i, x in Linha(x: x) { Tocador.eu.toca(l, i, de: tr("Search", "Busca")) } } }.padding(.horizontal, margem) }
            }
        }.padding(.vertical, 8)
    }
    /// No antigo: uma parte embaixo da outra, tudo em linhas.
    @ViewBuilder private func achadoAntigo(_ ar: [Artista], _ al: [Album], _ l: [Musica]) -> some View {
        let a = Acervo.eu
        if !ar.isEmpty { Cabeca(t: tr("Artists", "Artistas")).padding(.top, 10).padding(.bottom, 4); ForEach(ar.prefix(6)) { o in Fileira(r: .artista(o.n), c: o.c, t: o.n, s: "", lado: 41) { EmptyView() } } }
        if !al.isEmpty { Cabeca(t: tr("Albums", "Álbuns")).padding(.top, 20).padding(.bottom, 4); ForEach(al.prefix(8)) { x in Fileira(r: .album(x.k), c: x.c, t: x.t, s: x.a, lado: 41) { MenuLista(l: a.m(x.l), nome: x.t, fixo: "al:" + x.k) } } }
        if !l.isEmpty { Cabeca(t: tr("Songs", "Músicas")).padding(.top, 20).padding(.bottom, 4); ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Linha(x: x, lado: 41) { Tocador.eu.toca(l, i, de: tr("Search", "Busca")) }.padding(.horizontal, margem); Traco(recuo: margem) } }
    }
}
