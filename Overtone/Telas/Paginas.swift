import SwiftUI

/// Uma página que tem a cor da capa.
struct Fundo<V: View>: View {
    let c: String
    @ViewBuilder let v: (Tom) -> V
    @State private var tom: Tom?
    var body: some View { ScrollView { v(tom ?? Capas.eu.tomJa(c)) }.naCor(c).task(id: c) { tom = await Capas.eu.tom(c) } }
}

/// Os três botões: misturar, tocar, baixar.
struct Trio: View {
    let l: [Musica], de: String, tinta: Color
    var body: some View {
        let b = Baixados.eu, ids = l.map(\.id), tem = b.todas(ids), vai = b.andando(ids)
        if Epoca.on { HStack(spacing: 10) { Contorno(ic: "shuffle", t: tr("Shuffle", "Misturar")) { Tocador.eu.mistura(l, de: de) }; Contorno(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, de: de) }; Contorno(ic: tem ? "check" : vai ? "x" : "arrow-down", t: tem ? tr("Downloaded", "Baixado") : vai ? tr("Stop", "Parar") : tr("Download", "Baixar")) { if vai { b.para(ids) } else if !tem { b.baixa(l) } } }.disabled(l.isEmpty) } else {
        HStack(spacing: 14) {
            BotaoIc(ic: "shuffle", nome: tr("Shuffle", "Misturar"), tam: 21, area: 48) { Tocador.eu.mistura(l, de: de) }.placa(0.14, .redondo)
            Button { Tocador.eu.toca(l, de: de) } label: { HStack(spacing: 8) { Ic("play-fill", 16); Text(tr("Play", "Tocar")).font(.geist(17, 600)) }.foregroundStyle(tinta).frame(width: 162, height: 48).placa(1, .botao) }.buttonStyle(Toque(escala: 0.96))
            BotaoIc(ic: tem ? "check" : vai ? "x" : "arrow-down", nome: tem ? tr("Downloaded", "Baixado") : vai ? tr("Stop download", "Parar de baixar") : tr("Download", "Baixar"), tam: 21, area: 48) { if vai { b.para(ids) } else if !tem { b.baixa(l) } }.placa(0.14, .redondo)
        }.disabled(l.isEmpty) }
    }
}

/// O alto da página: a capa inteira até as bordas, ou num quadrado quando ela pede.
struct Alto<V: View>: View {
    let c: String, tom: Tom; var foto: UIImage? = nil; var quadrada: Bool? = nil; @ViewBuilder let baixo: () -> V
    var body: some View {
        if quadrada ?? (tom.quadrada || Epoca.on) {
            VStack(spacing: 20) { Capa(c: c, lado: 240, raio: 10, grande: true).sombra(0.35, 22, 12).padding(.top, abaixoDoAlto); baixo() }.frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 0) {
                Color.clear.containerRelativeFrame(.horizontal).aspectRatio(1.18, contentMode: .fit)
                    .overlay { GeometryReader { g in let y = max(0, g.frame(in: .global).minY); Group { if let foto { Image(uiImage: foto).resizable().scaledToFill() } else { CapaCheia(c: c, lado: Alta.lado, viva: .quadrada) } }.frame(width: g.size.width, height: g.size.height + y + 60, alignment: .top).clipped().mask { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.6), .init(color: .clear, location: 0.98)], startPoint: .top, endPoint: .bottom) }.offset(y: -y) } }
                baixo().padding(.top, -8)
            }
        }
    }
}

struct PaginaAlbum: View {
    let o: Album
    var body: some View {
        let a = Acervo.eu, l = a.m(o.l), g = l.first.flatMap { a.nomeGenero[$0.g] } ?? ""
        Fundo(c: o.c) { tom in
            if Epoca.on { CabecaAlbum(o: o, l: l, g: g) } else { Alto(c: o.c, tom: tom) {
                VStack(spacing: 5) {
                    Text(o.t).font(.geist(22, 700)).multilineTextAlignment(.center)
                    Button { Caminho.eu.vai(.artista(o.a)) } label: { Text(o.a).font(.geist(17)) }.buttonStyle(Toque()).disabled(a.porArtista[o.a] == nil)
                    HStack(spacing: 5) { Text([g, o.y > 0 ? String(o.y) : ""].filter { !$0.isEmpty }.joined(separator: " · ")); if let x = l.first, x.at || x.bi > 0 { if !g.isEmpty || o.y > 0 { Text("·") }; Selo(x: x, alto: 9.5, fundo: false) } }.font(.geist(12.5, 500)).foregroundStyle(.tinto.opacity(0.7))
                    Trio(l: l, de: o.t, tinta: tom.fundo).padding(.top, 14)
                }.padding(.horizontal, 24)
            } }
            LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, x in if i > 0 { Traco(recuo: 38) }; Linha(x: x, n: x.n > 0 ? x.n : i + 1, sub: x.a == o.a ? "" : x.a) { Tocador.eu.toca(l, i, de: o.t) } } }.padding(.horizontal, margem).padding(.top, 22)
            Text(quanto(l)).font(.geist(13)).foregroundStyle(Color.t2).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).padding(.top, 14)
            let mais = a.albuns.filter { $0.a == o.a && $0.k != o.k }.sorted { $0.y > $1.y }.prefix(14); if !mais.isEmpty { Cabeca(t: tr("More by \(o.a)", "Mais de \(o.a)"), r: .artista(o.a)).padding(.top, 30); Fita { ForEach(Array(mais)) { CartaoAlbum(o: $0) } }.padding(.top, 6) }
            Color.clear.frame(height: 24)
        }.ignoresSafeArea(edges: .top).modifier(Topo(l: l, nome: o.t, fixo: "al:" + o.k, texto: "\(o.t) – \(o.a)"))
    }
}
/// O alto do iOS: enviar e o menu.
struct Topo: ViewModifier {
    let l: [Musica], nome, fixo, texto: String
    func body(content: Content) -> some View { content.navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItemGroup(placement: .topBarTrailing) { ShareLink(item: texto) { Ic("export", 20) }.tint(Color.tinta); Menu { MenuLista(l: l, nome: nome, fixo: fixo) } label: { Ic("dots-three", 22) }.tint(Color.tinta).accessibilityLabel(tr("More", "Mais")) } } }
}

struct PaginaGrupo: View {
    let o: Grupo
    var body: some View {
        let l = Acervo.eu.m(o.l)
        Fundo(c: o.c) { tom in if Epoca.on { AltoAntigo { Capa(c: o.c, lado: 118, grande: true) } nomes: { NomeAntigo(t: o.t); SubAntigo(t: quanto(l)) } botoes: { Trio(l: l, de: o.t, tinta: tom.fundo) } } else { VStack(spacing: 20) { Capa(c: o.c, lado: 240, raio: 10, grande: true).sombra(0.35, 22, 12); VStack(spacing: 5) { Text(o.t).font(.geist(22, 700)); Text(quanto(l)).font(.geist(15)).foregroundStyle(.tinto.opacity(0.75)); Trio(l: l, de: o.t, tinta: tom.fundo).padding(.top, 14) } }.frame(maxWidth: .infinity).padding(.top, 12) }
            Faixas(l: l, de: o.t) }.modifier(Topo(l: l, nome: o.t, fixo: "mx:" + o.k, texto: o.t))
    }
}
struct Faixas: View {
    let l: [Musica], de: String; var gosto = true
    var body: some View { LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, x in if i > 0 { Traco() }; Linha(x: x, gosto: gosto) { Tocador.eu.toca(l, i, de: de) } } }.padding(.horizontal, margem).padding(.top, Epoca.on ? 0 : 22).padding(.bottom, 24) }
}
struct PaginaLista: View {
    let titulo, sub: String, l: [Musica]; var coracao = false; var ic = ""
    var body: some View {
        ScrollView {
            if l.isEmpty { Vazio(ic: coracao ? "heart" : "music-notes-simple", t: coracao ? tr("Songs you give a heart show up here", "As que você der um coração aparecem aqui") : tr("Nothing here yet", "Nada aqui ainda")).padding(.top, 80) } else {
                if Epoca.on { AltoAntigo { if coracao || !ic.isEmpty { ArteIcone(ic: coracao ? "heart-fill" : ic) } else { Mosaico(l: l, lado: 118) } } nomes: { NomeAntigo(t: titulo); SubAntigo(t: quanto(l)); if !coracao { SubAntigo(t: sub) } } botoes: { Trio(l: l, de: titulo, tinta: .black) } } else { VStack(spacing: 16) {
                    if coracao || !ic.isEmpty { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(coracao ? AnyShapeStyle(LinearGradient.coracao) : AnyShapeStyle(Color.chapa)).frame(width: 200, height: 200).overlay { Ic(coracao ? "heart-fill" : ic, 76).foregroundStyle(.tinto) }.shadow(color: .black.opacity(coracao ? 0.35 : 0), radius: 22, y: 12) }
                    VStack(spacing: 4) { Text(titulo).font(.geist(22, 700)); Text([quanto(l), coracao ? "" : sub].filter { !$0.isEmpty }.joined(separator: " · ")).font(.geist(15)).foregroundStyle(.tinto.opacity(0.75)) }
                    Trio(l: l, de: titulo, tinta: .black)
                }.frame(maxWidth: .infinity).padding(.top, 20) }
                Faixas(l: l, de: titulo, gosto: !coracao)
            }
        }.naCor(l.first?.c ?? "", coracao ? Tom(h: 0.94, s: 0.5, b: 0.27) : nil).navigationBarTitleDisplayMode(.inline)
    }
}
struct PaginaPlaylist: View {
    let p: Playlist
    @State private var arruma = false
    @State private var renomeia = false
    @State private var apaga = false
    @State private var nome = ""
    var body: some View {
        let a = Acervo.eu, l = a.m(p.l)
        List {
            VStack(spacing: 16) { Mosaico(l: l, lado: 200).sombra(0.4, 22, 12); VStack(spacing: 4) { Text(p.n).font(.geist(22, 700)).multilineTextAlignment(.center); if !l.isEmpty { Text(quanto(l)).font(.geist(15)).foregroundStyle(.tinto.opacity(0.75)) } }; if l.isEmpty { Text(tr("Press and hold a song to add it here.", "Segure uma música pra pôr ela aqui.")).font(.geist(15)).foregroundStyle(Color.t2) } else { Trio(l: l, de: p.n, tinta: .black) } }
                .frame(maxWidth: .infinity).listRowBackground(Color.clear).listRowSeparator(.hidden)
            ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Linha(x: x) { Tocador.eu.toca(l, i, de: p.n) }.listRowInsets(EdgeInsets(top: 0, leading: margem, bottom: 0, trailing: margem)).listRowBackground(Color.clear).listRowSeparatorTint(Color.risco).alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] } }
                .onDelete { s in var n = l.map(\.id); n.remove(atOffsets: s); a.arruma(p, n + somem(l)) }.onMove { de, pra in var n = l.map(\.id); n.move(fromOffsets: de, toOffset: pra); a.arruma(p, n + somem(l)) }
        }.listStyle(.plain).scrollContentBackground(.hidden).environment(\.editMode, .constant(arruma ? .active : .inactive)).navigationBarTitleDisplayMode(.inline).naCor(l.first?.c ?? "")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { if arruma { Button { arruma = false } label: { Ic("check", 20) }.accessibilityLabel(tr("Done", "Pronto")) } else { Menu {
            Button { arruma = true } label: { Label { Text(tr("Edit", "Arrumar")) } icon: { Image("list") } }; Button { nome = p.n; renomeia = true } label: { Label { Text(tr("Rename", "Mudar o nome")) } icon: { Image("pencil-simple") } }
            MenuLista(l: l, nome: p.n, fixo: "pl:" + p.id)
            if a.playlists.count > 1, !l.isEmpty { Menu { ForEach(a.playlists.filter { $0.id != p.id && !$0.l.isEmpty }.prefix(20)) { o in Button(o.n) { Tocador.eu.junta(l, a.m(o.l), de: "\(p.n) + \(o.n)") } } } label: { Label { Text(tr("Mix with another", "Misturar com outra")) } icon: { Image("intersect") } } }
            Section { Button(role: .destructive) { apaga = true } label: { Label { Text(tr("Delete playlist", "Apagar playlist")) } icon: { Image("trash") } } }
        } label: { Ic("dots-three", 22) }.tint(Color.tinta).accessibilityLabel(tr("More", "Mais")) } } }
        .alert(tr("Rename", "Mudar o nome"), isPresented: $renomeia) { TextField(tr("Name", "Nome"), text: $nome); Button(tr("Save", "Salvar")) { if !nome.isEmpty { a.muda(p, nome: nome) } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
        .confirmationDialog(tr("Delete \(p.n)? The songs stay in your library.", "Apagar \(p.n)? As músicas continuam na biblioteca."), isPresented: $apaga, titleVisibility: .visible) { Button(tr("Delete playlist", "Apagar playlist"), role: .destructive) { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast(); a.apaga(p) } }
    }
    /// As que estão na playlist mas não na biblioteca de agora: arrumar a lista não pode apagar elas.
    private func somem(_ l: [Musica]) -> [String] { let ja = Set(l.map(\.id)); return p.l.filter { !ja.contains($0) } }
}
struct PaginaGenero: View {
    let o: Grupo
    var body: some View {
        let a = Acervo.eu, l = a.m(o.l), top = l.sorted { (a.vezes[$0.id] ?? 0) > (a.vezes[$1.id] ?? 0) }
        ScrollView { LazyVStack(spacing: 14) {
            Dupla { Tocador.eu.toca(top, de: o.t) } mistura: { Tocador.eu.mistura(l, de: o.t) }.padding(.horizontal, margem)
            Cabeca(t: tr("Top songs", "Mais tocadas")).padding(.top, 10); Colunas(l: top, de: o.t)
            let ar = Dictionary(grouping: l, by: \.p).sorted { $0.value.count > $1.value.count }.prefix(16).compactMap { a.porArtista[$0.key] }
            Cabeca(t: tr("Artists", "Artistas")).padding(.top, 16); Fita(vao: 16) { ForEach(ar) { x in NavigationLink(value: Rota.artista(x.n)) { Cartao(c: x.c, t: x.n, s: "", lado: 112, redondo: true) }.buttonStyle(Toque(escala: 0.97)) } }
            Cabeca(t: tr("Albums", "Álbuns")).padding(.top, 16); Grade(l: a.albuns(em: o, 60))
        }.padding(.vertical, 8) }.navigationTitle(o.t).navigationBarTitleDisplayMode(.inline).naCor(o.c)
    }
}

struct PaginaArtista: View {
    let o: Artista
    @State private var foto: UIImage?
    @State private var tudo = false
    var body: some View { if Epoca.on { antiga } else { nova } }
    /// No antigo: o nome, os botões, as mais tocadas e cada álbum aberto com as suas faixas.
    private var antiga: some View {
        let a = Acervo.eu, l = a.musicas(de: o), al = a.albuns.filter { $0.a == o.n }.sorted { $0.y > $1.y }, feat = o.so ? [] : a.m(o.pa)
        return ScrollView {
            LazyVStack(spacing: 0) {
                AltoAntigo { Capa(c: o.c, lado: 84, raio: 42) } nomes: { Text(o.n).font(.geist(20, 550)).lineLimit(2); SubAntigo(t: [al.isEmpty ? "" : al.count == 1 ? tr("1 album", "1 álbum") : tr("\(al.count) albums", "\(al.count) álbuns"), quanto(l)].filter { !$0.isEmpty }.joined(separator: ", ")) } botoes: {
                    HStack(spacing: 10) { Contorno(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, de: o.n) }; Contorno(ic: "shuffle", t: tr("Shuffle", "Misturar")) { Tocador.eu.mistura(l, de: o.n) }; Contorno(ic: "broadcast", t: tr("Radio", "Rádio")) { Tocador.eu.estacao(l, o.n) } }
                }
                Cabeca(t: tr("Top songs", "Mais tocadas")).padding(.top, 18).padding(.bottom, 4)
                ForEach(Array(l.prefix(tudo ? 500 : 5).enumerated()), id: \.element.id) { i, x in if i > 0 { Traco().padding(.leading, margem) }; Linha(x: x, sub: x.al) { Tocador.eu.toca(l, i, de: o.n) }.padding(.horizontal, margem) }
                if l.count > 5, !tudo { Button { withAnimation { tudo = true } } label: { Text(tr("See all \(l.count)", "Ver todas as \(l.count)")).font(.geist(15)).foregroundStyle(Color.rosa).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()) }
                if !al.isEmpty { Cabeca(t: tr("Albums", "Álbuns")).padding(.top, 20).padding(.bottom, 6); Traco(recuo: 0); ForEach(al) { AlbumAberto(o: $0) } }
                if !feat.isEmpty { Cabeca(t: tr("Appears on", "Participa em")).padding(.top, 24); Colunas(l: feat, de: o.n).padding(.top, 2) }
            }.padding(.bottom, 24)
        }.naCor(o.c).modifier(Topo(l: l, nome: o.n, fixo: "ar:" + o.n, texto: o.n))
    }
    private var nova: some View {
        let a = Acervo.eu, l = a.musicas(de: o), al = a.albuns.filter { $0.a == o.n }.sorted { $0.y > $1.y }, feat = o.so ? [] : a.m(o.pa)
        return Fundo(c: o.c) { tom in
            Alto(c: o.c, tom: tom, foto: foto, quadrada: false) {
                VStack(spacing: 14) {
                    Text(o.n).font(.geist(28, 720)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    HStack(spacing: 22) {
                        BotaoIc(ic: "broadcast", nome: tr("Artist station", "Rádio do artista"), tam: 21, area: 48) { Tocador.eu.estacao(l, o.n) }.placa(0.14, .redondo)
                        Button { Tocador.eu.toca(l, de: o.n) } label: { Ic("play-fill", 23).foregroundStyle(tom.fundo).offset(x: 1.5).frame(width: 58, height: 58).placa(1, .redondo) }.buttonStyle(Toque()).accessibilityLabel(tr("Play", "Tocar"))
                        BotaoIc(ic: "shuffle", nome: tr("Shuffle", "Misturar"), tam: 21, area: 48) { Tocador.eu.mistura(l, de: o.n) }.placa(0.14, .redondo)
                    }
                }.padding(.horizontal, 24)
            }
            Cabeca(t: tr("Top songs", "Mais tocadas")).padding(.top, 30)
            LazyVStack(spacing: 0) { ForEach(Array(l.prefix(tudo ? 500 : 5).enumerated()), id: \.element.id) { i, x in if i > 0 { Traco() }; Linha(x: x, sub: [x.al, x.y > 0 ? String(x.y) : ""].filter { !$0.isEmpty }.joined(separator: " · ")) { Tocador.eu.toca(l, i, de: o.n) } } }.padding(.horizontal, margem)
            if l.count > 5, !tudo { Button { withAnimation { tudo = true } } label: { Text(tr("See all \(l.count)", "Ver todas as \(l.count)")).font(.geist(15, 550)).foregroundStyle(.tinto.opacity(0.75)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).padding(.vertical, 12) }.buttonStyle(.plain) }
            if !al.isEmpty { Cabeca(t: tr("Albums", "Álbuns")).padding(.top, 20); Fita { ForEach(al) { CartaoAlbum(o: $0) } }.padding(.top, 6) }
            if !feat.isEmpty { Cabeca(t: tr("Appears on", "Participa em")).padding(.top, 24); Colunas(l: feat, de: o.n).padding(.top, 2) }
            Color.clear.frame(height: 24)
        }.ignoresSafeArea(edges: .top).modifier(Topo(l: l, nome: o.n, fixo: "ar:" + o.n, texto: o.n)).task { foto = await Capas.eu.foto(o.n) }
    }
}

struct PoeEmPlaylist: View {
    let l: [Musica]
    @Environment(\.dismiss) private var fecha
    @State private var nome = ""
    @State private var nova = false
    var body: some View {
        let a = Acervo.eu
        NavigationStack {
            List {
                Button { nova = true } label: { HStack(spacing: 14) { RoundedRectangle(cornerRadius: 8).fill(Color.chapa).frame(width: 52, height: 52).overlay { Ic("plus", 22) }; Text(tr("New playlist", "Nova playlist")).font(.geist(17)) }.foregroundStyle(Color.marca) }.listRowBackground(Color.clear)
                ForEach(a.playlists) { p in Button { a.poe(l.map(\.id), em: p); fecha() } label: { HStack(spacing: 14) { Mosaico(l: a.m(p.l), lado: 52); Text(p.n).font(.geist(17)).foregroundStyle(.tinto); Spacer() }.contentShape(Rectangle()) }.listRowBackground(Color.clear) }
            }.listStyle(.plain).scrollContentBackground(.hidden).navigationTitle(tr("Add to playlist", "Pôr numa playlist")).navigationBarTitleDisplayMode(.inline)
            .alert(tr("New playlist", "Nova playlist"), isPresented: $nova) { TextField(tr("Name", "Nome"), text: $nome); Button(tr("Create", "Criar")) { let n = nome.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Task { if await a.fazPlaylist(n, l.map(\.id)) != nil { Recado.eu.diz(tr("Added to \(n)", "Entrou em \(n)")) }; fecha() } } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
        }.modifier(FolhaNaCor()).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }
}

/// Quem fez a música, pelo MusicBrainz. Só pergunta quando a pessoa abre.
struct Creditos: View {
    let x: Musica
    @State private var l: [(String, [String])]?
    @State private var erro = ""
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) { Capa(c: x.c, lado: 68, raio: 8); VStack(alignment: .leading, spacing: 3) { Text(x.t).font(.geist(18, 650)).lineLimit(2); Text(x.a).foregroundStyle(Color.t2).lineLimit(1) } }
            bloco(tr("Performed by", "Quem canta e toca"), x.ps.isEmpty ? [x.a] : x.ps)
            if let l { ForEach(l, id: \.0) { bloco($0.0, $0.1) }; if l.isEmpty { Text(tr("I didn't find who wrote or produced this one.", "Não achei quem escreveu ou produziu essa.")).font(.geist(15)).foregroundStyle(Color.t2) } } else { ProgressView().frame(maxWidth: .infinity) }
            VStack(alignment: .leading, spacing: 4) { Text(tr("Audio", "Som")).font(.geist(13, 600)).foregroundStyle(Color.t2); if x.at || x.bi > 0 { Selo(x: x, alto: 13) } else { Text(x.f) }; if !x.at && x.bi > 0 { Text(x.f).font(.geist(14)).foregroundStyle(Color.t2) } }
            Text(tr("Credits: MusicBrainz", "Créditos: MusicBrainz")).font(.geist(12)).foregroundStyle(Color.t3)
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading) }.modifier(FolhaNaCor()).presentationDetents([.medium, .large]).presentationDragIndicator(.visible).task { l = await Self.busca(x) }
    }
    private func bloco(_ t: String, _ n: [String]) -> some View { VStack(alignment: .leading, spacing: 4) { Text(t).font(.geist(13, 600)).foregroundStyle(Color.t2); ForEach(n, id: \.self) { Text($0).font(.geist(17)) } } }
    static func busca(_ x: Musica) async -> [(String, [String])] {
        if Casa.demo { return [] }
        func pega(_ c: String, _ q: [URLQueryItem]) async -> [String: Any]? { var u = URLComponents(string: "https://musicbrainz.org/ws/2/" + c)!; u.queryItems = q + [URLQueryItem(name: "fmt", value: "json")]; var r = URLRequest(url: u.url!); r.setValue("Overtone/1.0", forHTTPHeaderField: "User-Agent"); guard let (d, _) = try? await Casa.sessao.data(for: r) else { return nil }; return try? JSONSerialization.jsonObject(with: d) as? [String: Any] }
        let s = { (t: String) in t.replacingOccurrences(of: "\\", with: " ").replacingOccurrences(of: "\"", with: " ") }
        guard let r = await pega("recording", [URLQueryItem(name: "query", value: "recording:\"\(s(x.t))\" AND artist:\"\(s(x.p))\""), URLQueryItem(name: "limit", value: "5")]), let g = (r["recordings"] as? [[String: Any]])?.filter({ ($0["score"] as? Int ?? 0) >= 85 }).first, let id = g["id"] as? String else { return [] }
        try? await Task.sleep(for: .seconds(1.1)); guard let o = await pega("recording/" + id, [URLQueryItem(name: "inc", value: "artist-rels+work-rels+work-level-rels")]) else { return [] }
        let nomes = ["composer": tr("Composed by", "Composição"), "lyricist": tr("Lyrics by", "Letra"), "writer": tr("Written by", "Escrita por"), "producer": tr("Produced by", "Produção"), "mix": tr("Mixed by", "Mixagem"), "mastering": tr("Mastered by", "Masterização"), "engineer": tr("Engineered by", "Engenharia de som"), "arranger": tr("Arranged by", "Arranjo")], ordem = ["writer", "composer", "lyricist", "arranger", "producer", "engineer", "mix", "mastering"]
        var m: [String: [String]] = [:]; func le(_ l: [[String: Any]]) { for e in l { if let w = e["work"] as? [String: Any] { le(w["relations"] as? [[String: Any]] ?? []) }; if let t = e["type"] as? String, let n = (e["artist"] as? [String: Any])?["name"] as? String, nomes[t] != nil, m[t]?.contains(n) != true { m[t, default: []].append(n) } } }
        le(o["relations"] as? [[String: Any]] ?? []); return ordem.compactMap { k in m[k].map { (nomes[k]!, $0) } }
    }
}

struct Licencas: View {
    var body: some View { ScrollView { Text((try? String(contentsOf: Bundle.main.url(forResource: "Licencas", withExtension: "txt")!, encoding: .utf8)) ?? "").font(.geist(13)).foregroundStyle(Color.t2).padding(20).frame(maxWidth: .infinity, alignment: .leading) }.navigationTitle(tr("Licenses", "Licenças")) }
}
