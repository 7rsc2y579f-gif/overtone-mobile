import SwiftUI

/// A tela de tocar de antes: a capa de ponta a ponta, a agulha embaixo dela, os botões cheios e o volume de metal. O botão do canto vira a capa e mostra o disco.
struct TocandoAntigo: View {
    @State private var modo: Modo = ["letra": .letra, "antigoletra": .letra, "fila": .fila, "tunel": .fila][Demo.modo] ?? .capa
    @State private var virou = Casa.demo && Demo.modo == "antigofaixas"
    @State private var tom = Tom()
    @State private var onde = false
    @State private var baixa: CGFloat = 0
    var body: some View {
        let t = Tocador.eu, x = t.atual ?? .sumida(""), a = Acervo.eu, cor = Color.tinta, fav = a.favoritas.contains(x.id)
        GeometryReader { g in
            let W = g.size.width, H = g.size.height, b = bordas, r = Relogio.eu, d = max(1, r.dur)
            VStack(spacing: 0) {
                ZStack {
                    VStack(spacing: 0) { Text(modo == .letra ? tr("Lyrics", "Letra") : modo == .fila ? tr("Up Next", "A seguir") : tr("\(t.lugar + 1) of \(t.mostra.count)", "\(t.lugar + 1) de \(t.mostra.count)")).font(.geist(16, 550)); if !t.de.isEmpty, modo == .capa { Text(t.de).font(.geist(12)).lineLimit(1) } }.gravada().padding(.horizontal, 60)
                    HStack { BotaoIc(ic: "caret-down", nome: tr("Close", "Fechar"), tam: 21) { Caminho.eu.aberto = false }; Spacer(); if modo == .capa, a.album(x) != nil { BotaoIc(ic: virou ? "vinyl-record" : "list", nome: tr("Songs on this album", "Músicas do álbum"), tam: 21) { withAnimation(.easeInOut(duration: 0.55)) { virou.toggle() } } } }.gravada().padding(.horizontal, 6)
                }.frame(height: 44).padding(.top, b.top).background(Prata.barra).overlay(alignment: .bottom) { Prata.fio.frame(height: 0.7) }
                ZStack {
                    switch modo {
                    case .letra: VistaLetra(x: x).padding(.horizontal, margem)
                    case .fila: VistaFila().padding(.horizontal, margem)
                    case .capa:
                        CapaCheia(c: x.c, lado: Alta.lado, viva: .quadrada).frame(width: W, height: W).clipped().modifier(Vira(g: virou ? 180 : 0, frente: true))
                        faixas(x, W).modifier(Vira(g: virou ? 180 : 0, frente: false)).allowsHitTesting(virou)
                    }
                }.frame(width: W, height: min(W, H - b.top - b.bottom - 44 - 266)).clipped()
                Corredor(v: r.seg / d, agulha: true, nome: tr("Position", "Posição")) { t.busca($0 * d) }.padding(.horizontal, 14).padding(.top, 8).zIndex(2)
                HStack { Text(relogio(r.seg)); Spacer(); Selo(x: x, alto: 9.5, fundo: false).foregroundStyle(.tinto.opacity(0.7)); Spacer(); Text("-" + relogio(d - r.seg)) }.font(.geist(12)).monospacedDigit().foregroundStyle(.tinto.opacity(0.7)).padding(.horizontal, 16).padding(.top, -3)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    BotaoIc(ic: fav ? "heart-fill" : "heart", nome: tr("Favorite", "Favoritar"), tam: 21) { a.favorita(x) }.foregroundStyle(cor).disabled(x.deAmigo)
                    VStack(spacing: 3) { Text(x.t.isEmpty ? " " : x.t).font(.geist(19, 550)); Text(x.al.isEmpty ? x.a : x.a + " \u{2013} " + x.al).font(.geist(14.5)).foregroundStyle(.tinto.opacity(0.68)) }.lineLimit(1).frame(maxWidth: .infinity)
                    Menu { MenuMusica(x: x, noPlayer: true) } label: { Ic("dots-three", 21).frame(width: 44, height: 44).contentShape(Rectangle()) }.foregroundStyle(cor).accessibilityLabel(tr("More", "Mais"))
                }.padding(.horizontal, 6)
                Spacer(minLength: 0)
                HStack { Spacer(); BotaoIc(ic: "skip-back-fill", nome: tr("Back", "Voltar"), tam: 36, area: 64) { t.volta() }; Spacer(); BotaoIc(ic: t.anda ? "pause-fill" : "play-fill", nome: t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"), tam: 38, area: 64) { t.alterna() }; Spacer(); BotaoIc(ic: "skip-forward-fill", nome: tr("Next", "Próxima"), tam: 36, area: 64) { t.proxima() }; Spacer() }
                Spacer(minLength: 0)
                HStack(spacing: 12) { Ic("speaker-none", 13); Corredor(v: t.longe?.vol ?? Volume.eu.v, direto: true, nome: "Volume") { v in if let q = t.longe { t.volumeLonge(v, q) } else { Volume.eu.poe(v) } }; Ic("speaker-high", 19) }.foregroundStyle(.tinto.opacity(0.7)).padding(.horizontal, 28)
                Spacer(minLength: 0)
                HStack(spacing: 0) {
                    pe("quotes", tr("Lyrics", "Letra"), modo == .letra, cor) { modo = modo == .letra ? .capa : .letra }
                    pe(t.repetindo == 2 ? "repeat-once" : "repeat", tr("Repeat", "Repetir"), t.repetindo > 0, cor) { t.poeRepete((t.repetindo + 1) % 3) }
                    pe(t.longe == nil ? "airplay" : "monitor", tr("Where to play", "Onde tocar"), t.longe != nil, cor) { onde = true }
                    pe("shuffle", tr("Shuffle", "Misturar"), t.misturado, cor) { t.alternaMistura() }
                    pe("queue", tr("Up Next", "A seguir"), modo == .fila, cor) { modo = modo == .fila ? .capa : .fila }
                }.padding(.horizontal, 10).padding(.bottom, max(8, b.bottom - 6))
            }.frame(width: W, height: H).background { LinearGradient(colors: Prata.claro ? [Color(white: 0.965), Color(white: 0.8)] : [Color(white: 0.24), Color(white: 0.08)], startPoint: UnitPoint(x: 0.5, y: 0.5), endPoint: .bottom) }.contentShape(Rectangle())
                .clipShape(RoundedRectangle(cornerRadius: baixa > 0 ? 40 : 0, style: .continuous)).offset(y: baixa)
                .gesture(Arrasto(pode: { p, v in v.y > abs(v.x) && (modo == .capa && !virou || p.y < b.top + 44 || p.y > b.top + 44 + W) }, anda: { d in baixa = max(0, d.y) }, solta: { f in if let (d, v) = f, d.y > 110 || (d.y > 20 && v.y > 700) { Caminho.eu.aberto = false; return }; withAnimation(.spring(duration: 0.38)) { baixa = 0 } }))
        }.ignoresSafeArea().foregroundStyle(.tinto).task(id: x.c) { tom = await Capas.eu.tom(x.c); await Vivas.eu.deixa(x) }.sheet(isPresented: $onde) { OndeTocar() }
    }
    private func pe(_ i: String, _ n: String, _ on: Bool, _ cor: Color, _ f: @escaping () -> Void) -> some View { Button(action: f) { Ic(i, 21).foregroundStyle(on ? Color.sobre.opacity(0.85) : cor).frame(width: 38, height: 30).background(on ? cor : .clear, in: RoundedRectangle(cornerRadius: 5)).frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : []) }
    private func faixas(_ x: Musica, _ W: CGFloat) -> some View {
        let o = Acervo.eu.album(x), l = Acervo.eu.m(o?.l ?? [])
        return VStack(spacing: 0) {
            HStack(spacing: 12) { FotoFlow(c: x.c, lado: 52); VStack(alignment: .leading, spacing: 2) { Text(o?.t ?? "").font(.geist(16, 550)); Text(quanto(l)).font(.geist(13)).foregroundStyle(.tinto.opacity(0.6)) }.lineLimit(1); Spacer(minLength: 0) }.padding(12)
            Rectangle().fill(.tinto.opacity(0.18)).frame(height: 0.5)
            ScrollView { LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, y in
                Button { Tocador.eu.toca(l, i, de: o?.t ?? "") } label: { HStack(spacing: 12) { ZStack { if y == x { Ic("play-fill", 11).foregroundStyle(Color.tinta) } else { Text("\(i + 1)").foregroundStyle(.tinto.opacity(0.5)) } }.frame(width: 24); Text(y.t).lineLimit(1); Spacer(minLength: 6); Text(relogio(y.s)).foregroundStyle(.tinto.opacity(0.5)).monospacedDigit() }.font(.geist(15)).padding(.horizontal, 12).frame(height: 42).background(.tinto.opacity(i % 2 == 0 ? 0.05 : 0)).contentShape(Rectangle()) }.buttonStyle(.plain)
            } } }
        }.frame(width: W, height: W).background(Color.papel)
    }
}
/// Um lado da capa virando. Cada lado só aparece na metade dele da volta.
private struct Vira: ViewModifier, Animatable {
    var g: Double; let frente: Bool
    var animatableData: Double { get { g } set { g = newValue } }
    func body(content: Content) -> some View { content.opacity((g < 90) == frente ? 1 : 0).rotation3DEffect(.degrees(frente ? g : g - 180), axis: (x: 0, y: 1, z: 0), perspective: 0.4) }
}

/// A biblioteca de antes: tudo em botões emendados, os álbuns no Cover Flow ou nas prateleiras.
struct BibliotecaAntiga: View {
    @AppStorage("parteBib") private var parte = Biblioteca.Parte.albuns
    @AppStorage("vistaBib") private var vistaBib = 0
    @State private var alb: [Album] = []
    @State private var art: [(String, [Artista])] = []
    @State private var mus: [(String, [(Int, Musica)])] = []
    @State private var todas: [Musica] = []
    @State private var foco = 0
    @State private var nova = false
    @State private var nome = ""
    var body: some View {
        let a = Acervo.eu, vista = Casa.demo ? Demo.modo == "antigoestante" ? 2 : Demo.modo == "antigo" ? 1 : 0 : vistaBib
        VStack(spacing: 0) {
            Titulo(t: tr("Library", "Biblioteca"), fio: false) {
                if parte == .albuns { Menu { Picker("", selection: $vistaBib) { Text(tr("Grid", "Grade")).tag(0); Text("Cover Flow").tag(1); Text(tr("Shelves", "Prateleiras")).tag(2) } } label: { Ic("squares-four", 20).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel(tr("How to show albums", "Como mostrar os álbuns")) }
                Menu {
                    Button { nome = ""; nova = true } label: { Label(tr("New playlist", "Nova playlist"), systemImage: "plus") }
                    Section { Button { Caminho.eu.vai(.mes) } label: { Label(tr("Your month", "Seu mês"), systemImage: "headphones") }; Button { Caminho.eu.vai(.comprar) } label: { Label(tr("Buy later", "Comprar depois"), systemImage: "bag.fill") }; Button { Caminho.eu.vai(.faxina) } label: { Label(tr("Clean up", "Faxina"), systemImage: "sparkles") } }
                } label: { Ic("dots-three", 21).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais"))
            }
            Segmentos(l: [(Biblioteca.Parte.playlists, "Playlists"), (.artistas, tr("Artists", "Artistas")), (.albuns, tr("Albums", "Álbuns")), (.musicas, tr("Songs", "Músicas"))], v: $parte).padding(.horizontal, margem).padding(.top, 2).padding(.bottom, 9).modifier(NaBarra())
            if a.musicas.isEmpty { ScrollView { Espera() } } else {
                switch parte {
                case .albuns: if vista == 2 { Estante(l: alb) } else if vista == 1 { flow } else { GradeItunes(l: alb) }
                case .playlists: ScrollView { VStack(spacing: 0) { porta("arrow-line-down", tr("Downloaded", "Baixadas"), 0, .baixadas); porta("book-open", "Audiobooks", 0, .livros); porta("users", tr("Friends", "Amigos"), Amigos.eu.novas, .amigos); ListaPlaylists { nome = ""; nova = true } }.padding(.bottom, 24) }
                case .artistas: List { ForEach(art, id: \.0) { s in Section { ForEach(s.1) { o in Button { Caminho.eu.vai(.artista(o.n)) } label: { HStack(spacing: 14) { Capa(c: o.c, lado: 54); VStack(alignment: .leading, spacing: 2) { Text(o.n).font(.geist(17)).lineLimit(1); Text(o.l.count == 1 ? tr("1 song", "1 música") : tr("\(o.l.count) songs", "\(o.l.count) músicas")).font(.geist(13)).foregroundStyle(Color.t2) }; Spacer() }.contentShape(Rectangle()) }.buttonStyle(.plain).modifier(LinhaLisa()) } } header: { letra(s.0) }.sectionIndexLabel(Text(s.0)) } }.listStyle(.plain).scrollContentBackground(.hidden).listSectionIndexVisibility(.visible).tint(Color.tinta)
                case .musicas:
                    List { LinhaMistura(l: todas, de: tr("Songs", "Músicas")).modifier(LinhaLisa()); ForEach(mus, id: \.0) { s in Section { ForEach(s.1, id: \.1.id) { i, x in Linha(x: x) { Tocador.eu.toca(todas, i, de: tr("Songs", "Músicas")) }.padding(.trailing, 10).modifier(LinhaLisa(fundo: .listra(i))) } } header: { letra(s.0) }.sectionIndexLabel(Text(s.0)) } }
                        .listStyle(.plain).scrollContentBackground(.hidden).listSectionIndexVisibility(.visible).tint(Color.tinta)
                }
            }
        }.foregroundStyle(.tinto).naCorDeAgora().toolbar(.hidden, for: .navigationBar)
        .task(id: parte.rawValue + "\(a.musicas.count)") {
            if Casa.demo, Demo.modo == "antigomusicas" { parte = .musicas }
            func inicial(_ t: String) -> String { let c = t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).uppercased().first.map(String.init) ?? "#"; return c.first?.isLetter == true && c.first?.isASCII == true ? c : "#" }
            func antes(_ x: String, _ y: String) -> Bool { x.localizedStandardCompare(y) == .orderedAscending }
            switch parte {
            case .albuns: alb = a.albuns.sorted { $0.a != $1.a ? antes($0.a, $1.a) : $0.y < $1.y }; if foco == 0, let x = Tocador.eu.atual, let i = alb.firstIndex(where: { $0.k == x.k }) { foco = i }
            case .artistas: art = Dictionary(grouping: a.artistas.sorted { antes($0.n, $1.n) }) { inicial($0.n) }.sorted { $0.key == "#" ? false : $1.key == "#" ? true : $0.key < $1.key }.map { ($0.key, $0.value) }
            case .musicas:
                todas = TodasMusicas.arruma("", "t"); var g: [(String, [(Int, Musica)])] = [], onde: [String: Int] = [:]
                for (i, x) in todas.enumerated() { let k = inicial(x.t); if let n = onde[k] { g[n].1.append((i, x)) } else { onde[k] = g.count; g.append((k, [(i, x)])) } }
                mus = g.sorted { $0.0 == "#" ? false : $1.0 == "#" ? true : $0.0 < $1.0 }
            default: break
            }
        }
        .alert(tr("New playlist", "Nova playlist"), isPresented: $nova) { TextField(tr("Name", "Nome"), text: $nome); Button(tr("Create", "Criar")) { let n = nome.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Task { if let i = await a.fazPlaylist(n, []) { Caminho.eu.vai(.lista(i)) } } } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
    }
    /// A faixa cinza de cada letra.
    private func letra(_ t: String) -> some View { FaixaLetra(t: t).listRowInsets(EdgeInsets()) }
    /// As capas em cima, e as músicas da que está na frente embaixo.
    private var flow: some View {
        let o = alb.indices.contains(foco) ? alb[foco] : nil, l = Acervo.eu.m(o?.l ?? [])
        return VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                Color.clear
                VStack { Flow(l: alb, foco: $foco, lado: 184, fundo: Color.papel) { i in Caminho.eu.vai(.album(alb[i].k)) }.padding(.top, 18); Spacer(minLength: 0) }
                VStack(spacing: 2) {
                    Text(o?.t ?? " ").font(.geist(16, 550)); Text(o?.a ?? " ").font(.geist(13.5)).foregroundStyle(.tinto.opacity(0.6))
                    Trilho(n: alb.count, foco: $foco).padding(.top, 8)
                }.lineLimit(1).padding(.horizontal, 24).padding(.bottom, 12)
            }.frame(height: 306)
            ScrollView { LazyVStack(spacing: 0) {
                HStack(spacing: 10) { Text(quanto(l)).font(.geist(13.5)).foregroundStyle(Color.t2); Spacer(); Contorno(ic: "shuffle", t: tr("Shuffle", "Misturar")) { Tocador.eu.mistura(l, de: o?.t ?? "") }; Contorno(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, 0, de: o?.t ?? "") } }.padding(.vertical, 10)
                ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Linha(x: x, n: i + 1, sub: x.a == o?.a ? "" : nil) { Tocador.eu.toca(l, i, de: o?.t ?? "") }.background { VStack { Spacer(); Traco(recuo: 38) } } }
            }.padding(.horizontal, margem).padding(.bottom, 20) }.id(foco)
        }
    }
    private func porta(_ i: String, _ t: String, _ n: Int, _ r: Rota) -> some View {
        NavigationLink(value: r) { HStack(spacing: 14) { Ic(i, 24).foregroundStyle(Color.tinta).frame(width: 56, height: 40); Text(t).font(.geist(17)); Spacer(); if n > 0 { Text("\(n)").font(.geist(13, 550)).foregroundStyle(.sobre.opacity(0.85)).frame(minWidth: 22, minHeight: 22).background(Color.tinta, in: .capsule) }; Ic("caret-right", 12).foregroundStyle(Color.t3) }.padding(.vertical, 5).overlay(alignment: .bottom) { Traco(recuo: 70) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985)).padding(.horizontal, margem)
    }
}
private struct LinhaLisa: ViewModifier { var fundo = Color.clear; func body(content: Content) -> some View { content.listRowInsets(EdgeInsets(top: 3, leading: margem, bottom: 3, trailing: margem)).listRowBackground(fundo).listRowSeparatorTint(fundo == .clear ? Color.risco : .clear) } }
/// Um botão só de contorno, na cor da página.
struct Contorno: View {
    let ic, t: String; var cheio = false; var largo = false; let f: () -> Void
    var body: some View { Button(action: f) { HStack(spacing: 6) { if !ic.isEmpty { Ic(ic, 12) }; Text(t).font(.geist(13, 700)).lineLimit(1).minimumScaleFactor(0.8) }.padding(.horizontal, 12).frame(maxWidth: largo ? .infinity : nil).frame(height: largo ? 36 : 30).relevo(cheio).contentShape(Rectangle()) }.buttonStyle(Toque()) }
}
/// O trilho de metal embaixo das capas: corre a coleção inteira de uma vez.
private struct Trilho: View {
    let n: Int; @Binding var foco: Int
    @State private var de: Double?
    var body: some View {
        GeometryReader { g in
            let w = g.size.width - 48, v = n < 2 ? 0 : Double(foco) / Double(n - 1)
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: [Color(white: 0.1), Color(white: 0.24)], startPoint: .top, endPoint: .bottom)).overlay(Capsule().strokeBorder(.tinto.opacity(0.14), lineWidth: 0.6)).frame(height: 11)
                Capsule().fill(LinearGradient(colors: [Color(white: 0.96), Color(white: 0.62)], startPoint: .top, endPoint: .bottom)).overlay(Capsule().strokeBorder(.tinto.opacity(0.8), lineWidth: 0.5)).shadow(color: .black.opacity(0.5), radius: 2, y: 1).frame(width: 48, height: 15).offset(x: w * v)
            }.frame(maxHeight: .infinity).contentShape(Rectangle()).gesture(Arrasto(pode: { _, d in abs(d.x) >= abs(d.y) }, anda: { d in if de == nil { de = v }; let k = Int(((min(1, max(0, (de ?? 0) + d.x / w))) * Double(n - 1)).rounded()); if k != foco { foco = k } }, solta: { _ in de = nil }))
        }.frame(width: 250, height: 28).accessibilityHidden(true)
    }
}
/// Os discos em pé nas prateleiras de vidro.
private struct Estante: View {
    let l: [Album]
    var body: some View {
        GeometryReader { g in
            let lado = (g.size.width - margem * 2 - 28) / 3, filas = stride(from: 0, to: l.count, by: 3).map { Array(l[$0..<min(l.count, $0 + 3)]) }
            ScrollView { LazyVStack(spacing: 22) { ForEach(Array(filas.enumerated()), id: \.offset) { _, q in
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 14) { ForEach(q) { o in NavigationLink(value: Rota.album(o.k)) { FotoFlow(c: o.c, lado: lado).overlay { LinearGradient(colors: [.tinto.opacity(0.16), .clear], startPoint: .topLeading, endPoint: .center) }.shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 2) }.buttonStyle(Toque(escala: 0.97)).accessibilityLabel(o.t).contextMenu { MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "al:" + o.k) } preview: { Previa(c: o.c, t: o.t, s: o.a) } } }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem)
                    // a tábua: o brilho de cima, a frente e a sombra
                    VStack(spacing: 0) { LinearGradient(colors: [.tinto.opacity(0.1), .tinto.opacity(0.3)], startPoint: .top, endPoint: .bottom).frame(height: 6); LinearGradient(colors: [Color(white: 0.8), Color(white: 0.62)], startPoint: .top, endPoint: .bottom).frame(height: 5); LinearGradient(colors: [.black.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom).frame(height: 12) }
                    HStack(alignment: .top, spacing: 14) { ForEach(q) { o in VStack(spacing: 1) { Text(o.t).font(.geist(12.5, 550)); Text(o.a).font(.geist(11.5)).foregroundStyle(Color.t2) }.lineLimit(1).frame(width: lado) } }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).padding(.top, -6)
                }
            } }.padding(.top, 14).padding(.bottom, 24) }
        }
    }
}
/// Virou o iPhone de lado: as capas tomam a tela.
struct LadoAntigo: View {
    @State private var l: [Album] = []
    @State private var foco = 0
    var body: some View {
        FlowDeitado(l: l, foco: $foco).task(id: Acervo.eu.albuns.count) { l = Acervo.eu.albuns.sorted { $0.a != $1.a ? $0.a.localizedStandardCompare($1.a) == .orderedAscending : $0.y < $1.y }; if let x = Tocador.eu.atual, let i = l.firstIndex(where: { $0.k == x.k }) { foco = i } }
    }
}

/// Escolher a cara do app: a de sempre, a antiga, ou virar um iPod.
struct AjusteVisual: View {
    @State private var antigo = Epoca.on
    @State private var preto = Epoca.preto
    @State private var icone = UIApplication.shared.alternateIconName != nil
    var body: some View {
        Folha { Group {
            Section {
                Picker(tr("Look", "Visual"), selection: $antigo) { Text("Overtone").tag(false); Text(tr("Classic", "Antigo")).tag(true) }.pickerStyle(.inline).labelsHidden()
            } header: { TituloGrupo(t: tr("Look", "Visual")) } footer: { Text(tr("Classic is how the iPhone's music app used to be. Turn the iPhone sideways for Cover Flow.", "O antigo é como o app de música do iPhone era. Vire o iPhone de lado pro Cover Flow.")).font(.geist(13)).foregroundStyle(Color.t2) }
            if antigo { Section { Picker(tr("Background", "Fundo"), selection: $preto) { Text(tr("White", "Branco")).tag(false); Text(tr("Black", "Preto")).tag(true) }.pickerStyle(.inline).labelsHidden() } header: { TituloGrupo(t: tr("Background", "Fundo")) } }
            Section { Toggle(isOn: $icone) { HStack(spacing: 14) { Image("IconeAntigo").resizable().frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 10.5, style: .continuous)); Text(tr("Classic icon", "Ícone antigo")).font(.geist(17)) } }.tint(.green) } footer: { Text(tr("Changes Overtone on your Home Screen.", "Muda o Overtone na sua tela de início.")).font(.geist(13)).foregroundStyle(Color.t2) }
            Section { Button { Ipod.eu.entra() } label: { HStack(spacing: 14) { Mini(); VStack(alignment: .leading, spacing: 2) { Text(tr("Turn into an iPod", "Virar um iPod")).font(.geist(17, 550)); Text(tr("Just music and the click wheel", "Só música e a roda")).font(.geist(13.5)).foregroundStyle(Color.t2) }; Spacer(); Ic("caret-right", 13).foregroundStyle(Color.t3) }.padding(.vertical, 6).contentShape(Rectangle()) }.buttonStyle(.plain) } footer: { Text(tr("To come back: Back to Overtone, in the iPod's main menu.", "Pra voltar: Voltar pro Overtone, no menu principal do iPod.")).font(.geist(13)).foregroundStyle(Color.t2) }
        }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }.emGrupos().navigationTitle(tr("Look", "Visual")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
            .onChange(of: antigo) { _, v in Epoca.poe(v) }.onChange(of: preto) { _, v in Epoca.poePreto(v) }
            .onChange(of: icone) { _, v in if v != (UIApplication.shared.alternateIconName != nil) { UIApplication.shared.setAlternateIconName(v ? "AppIconClassic" : nil) { e in if e != nil { Task { @MainActor in icone = UIApplication.shared.alternateIconName != nil } } } } }
    }
}
/// Um iPod pequenininho, desenhado com as mesmas peças do grande.
private struct Mini: View {
    var body: some View {
        let m = Metal.de(Ipod.eu.corpo)
        Aluminio(m: m).clipShape(RoundedRectangle(cornerRadius: 5)).overlay(alignment: .top) { RoundedRectangle(cornerRadius: 1.5).fill(.black).overlay(RoundedRectangle(cornerRadius: 1).fill(.white).padding(1.2)).frame(width: 28, height: 20).padding(.top, 4) }.overlay(alignment: .bottom) { Circle().fill(m.roda).overlay(Circle().fill(m.corpo[1].color).frame(width: 8, height: 8)).frame(width: 22, height: 22).padding(.bottom, 5) }.frame(width: 36, height: 60)
    }
}
