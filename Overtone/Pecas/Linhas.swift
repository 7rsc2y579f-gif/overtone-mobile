import SwiftUI

/// Os três risquinhos de quem está tocando.
struct Pulso: View {
    var anda: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !anda)) { t in
            let s = t.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2.5) { ForEach(0..<3) { i in Capsule().frame(width: 3, height: anda ? 5 + 9 * abs(sin(s * (2.6 + Double(i) * 0.7) + Double(i))) : 4) } }.frame(width: 18, height: 16)
        }.accessibilityHidden(true)
    }
}

/// Uma música numa lista. Com `n`, mostra o número em vez da capa.
struct Linha: View {
    let x: Musica; var n: Int? = nil; var sub: String? = nil; var lado: CGFloat = 48; var gosto = true; var arruma = false; let toca: () -> Void
    @Environment(\.realce) private var realce
    var body: some View {
        let agora = Tocador.eu.atual == x, a = Acervo.eu, fraco = Epoca.on ? (realce ?? .tinto).opacity(0.58) : Color.t2
        HStack(spacing: Epoca.on ? -14 : 12) {
            Button(action: toca) {
                HStack(spacing: Epoca.on ? (n == nil ? 8 : 5) : 12) {
                    if let n { ZStack { if agora { Pulso(anda: Tocador.eu.anda).foregroundStyle(Epoca.on ? realce ?? .rosa : Color.marca) } else { Text("\(n)").font(.geist(Epoca.on ? 13 : 16)).monospacedDigit().foregroundStyle(fraco) } }.frame(width: Epoca.on ? 18 : 26, alignment: Epoca.on ? .leading : .center) }
                    else { Capa(c: x.c, lado: lado, raio: 6).overlay { if agora { ZStack { RoundedRectangle(cornerRadius: Epoca.on ? 0 : 6).fill(.black.opacity(0.5)); Pulso(anda: Tocador.eu.anda).foregroundStyle(.white) } } } }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(x.t).font(.geist(Epoca.on ? 15 : 16, Epoca.on ? 400 : 500)).lineLimit(1)
                        if sub != "" { Text(sub ?? x.a).font(.geist(Epoca.on ? 11.5 : 13.5)).foregroundStyle(fraco).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                    if gosto, !Epoca.on, n == nil, a.favoritas.contains(x.id) { Ic("heart-fill", 11).foregroundStyle(Color.t3) }
                    if !Epoca.on || n == nil || Baixados.eu.indo[x.id] != nil { Chegou(id: x.id) }
                    if Epoca.on, !arruma, n != nil || lado == 40 { Text(relogio(x.s)).font(.geist(11.5)).monospacedDigit().foregroundStyle(fraco.opacity(0.72)) }
                }.contentShape(Rectangle())
            }.buttonStyle(Toque(escala: 0.985))
            if !(arruma && Epoca.on) { Cardapio { MenuMusica(x: x) } label: { if Epoca.on { Pontos(cor: realce ?? .rosa) } else { Ic("dots-three", 22).foregroundStyle(Color.t2).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) } }.accessibilityLabel(tr("More", "Mais")) }
        }
        .padding(.trailing, Epoca.on && n != nil ? 14 : 0).frame(minHeight: n != nil ? (Epoca.on ? 47.5 : 50) : lado + (Epoca.on ? 7.5 : 10))
        .overlay(alignment: .topTrailing) { if Epoca.on, n != nil { CantoBaixada(id: x.id) } }
        .overlay(alignment: .leading) { if n != nil, !Epoca.on, a.favoritas.contains(x.id) { Ic("heart-fill", 9).foregroundStyle(Color.t2).offset(x: -11).accessibilityHidden(true) } }
        .segura(c: x.c, t: x.t, s: x.a) { MenuMusica(x: x) }
    }
}
/// O cantinho dobrado de uma faixa que já está neste iPhone.
private struct CantoBaixada: View {
    let id: String
    var body: some View { if Baixados.eu.tem[id] != nil { Path { p in p.addLines([CGPoint(x: 0, y: 0), CGPoint(x: 26, y: 0), CGPoint(x: 26, y: 26)]); p.closeSubpath() }.fill(.tinto.opacity(0.09)).frame(width: 26, height: 26).overlay(alignment: .topTrailing) { RoundedRectangle(cornerRadius: 1.2).strokeBorder(.tinto.opacity(0.45), lineWidth: 0.8).frame(width: 6, height: 10).padding(.top, 3).padding(.trailing, 4) }.allowsHitTesting(false).accessibilityHidden(true) } }
}
/// Se a música está neste iPhone, ou quanto já veio. Separado pra só isto redesenhar enquanto baixa.
private struct Chegou: View {
    let id: String
    var body: some View {
        if Baixados.eu.tem[id] != nil { Ic("arrow-down", 12).foregroundStyle(Color.t3) }
        else if let p = Baixados.eu.indo[id] { Circle().trim(from: 0, to: max(0.06, p)).stroke(Color.marca, lineWidth: 2).rotationEffect(.degrees(-90)).frame(width: 13, height: 13) }
    }
}
struct Previa: View { let c, t, s: String; var body: some View { HStack(spacing: 14) { Capa(c: c, lado: 84, raio: 9); VStack(alignment: .leading, spacing: 4) { Text(t).font(.geist(17, 600)).lineLimit(2); Text(s).font(.geist(15)).foregroundStyle(Color.t2).lineLimit(1) }; Spacer(minLength: 0) }.padding(14).frame(width: 330).background(Color(white: 0.11)) } }
struct Traco: View { var recuo: CGFloat = 60; var body: some View { Rectangle().fill(Color.risco).frame(height: 0.5).padding(.leading, recuo) } }

private func rot(_ t: String, _ i: String) -> some View { Label { Text(t) } icon: { Image(i) } }

/// O que dá pra fazer com uma música que é do amigo: ela não está na biblioteca, então nada de coração, fixar ou playlist.
struct MenuDoAmigo: View {
    let x: Musica; var noPlayer = false
    var body: some View {
        let t = Tocador.eu
        Button { Amigos.eu.pega([x], de: x.donoAmigo) } label: { rot(tr("Keep a copy", "Guardar uma cópia"), "download-simple") }
        if !noPlayer { Button { t.seguida([x]) } label: { rot(tr("Play Next", "Tocar a seguir"), "queue") }; Button { t.noFim([x]) } label: { rot(Epoca.on ? tr("Add to Up Next", "Pôr no fim da fila") : tr("Play last", "Tocar por último"), "list") } } else { Cardapio { MenuSono() } label: { rot(tr("Sleep Timer", "Parar sozinho"), "moon") } }
    }
}
/// Mandar pra um amigo, pôr na playlist de vocês, ou esconder da estante.
struct MenuPraAmigo: View {
    let x: Musica
    var body: some View {
        let e = Amigos.eu
        if !e.l.isEmpty {
            Cardapio {
                Section(tr("Send to", "Mandar pra")) { ForEach(e.l) { o in Button(o.nome) { e.da([x], x.t, "", pra: o.id, pode: true) } } }
                if !e.listas.isEmpty { Section(tr("Put in a shared playlist", "Pôr numa playlist de vocês")) { ForEach(e.listas) { o in Button(o.n) { e.poe([x], em: o) } } } }
                Section {
                    let k = "a:" + x.a, so = e.esconde.contains(x.id), todas = e.esconde.contains(k)
                    if !todas { Button { e.poeEsconde(x.id, !so) } label: { rot(so ? tr("Show this song to friends", "Mostrar essa música") : tr("Hide this song", "Esconder essa música"), so ? "eye" : "eye-slash") } }
                    Button { e.poeEsconde(k, !todas) } label: { rot(todas ? tr("Show \(x.a) to friends", "Mostrar \(x.a)") : tr("Hide \(x.a)", "Esconder \(x.a)"), todas ? "eye" : "eye-slash") }
                }
            } label: { rot(tr("Friends", "Amigos"), "users") }
        }
    }
}
struct MenuMusica: View {
    let x: Musica; var tira: (() -> Void)? = nil; var noPlayer = false
    var body: some View { if x.deAmigo { MenuDoAmigo(x: x, noPlayer: noPlayer) } else { minhas } }
    @ViewBuilder private var minhas: some View {
        let a = Acervo.eu, b = Baixados.eu, t = Tocador.eu, fav = a.favoritas.contains(x.id)
        ControlGroup {
            if b.tem[x.id] != nil { Button { b.tira([x.id]) } label: { rot(tr("Remove", "Tirar"), "trash") } } else { Button { b.baixa([x]) } label: { rot(Epoca.on ? tr("Make Available Offline", "Deixar neste iPhone") : tr("Download", "Baixar"), "download-simple") } }
            Button { a.favorita(x) } label: { rot(fav ? (Epoca.on ? tr("Remove from Favorites", "Tirar das favoritas") : tr("Undo", "Desfazer")) : tr("Favorite", "Favoritar"), fav ? "heart-fill" : "heart") }
            Button { Caminho.eu.cartao = x } label: { rot(tr("Share", "Enviar"), "export") }
        }
        Section {
            Button { a.fixa("m:" + x.id) } label: { a.fixados.contains("m:" + x.id) ? rot(tr("Unpin", "Desafixar"), "push-pin-slash") : rot(tr("Pin Song", "Fixar música"), "push-pin") }
            Button { Caminho.eu.poeEm = [x] } label: { rot(tr("Add to Playlist", "Pôr numa playlist"), "playlist") }
            MenuPraAmigo(x: x)
            if let tira { Button(role: .destructive, action: tira) { rot(tr("Remove from playlist", "Tirar da playlist"), "minus-circle") } }
        }
        Section {
            if !noPlayer { Button { t.seguida([x]) } label: { rot(tr("Play Next", "Tocar a seguir"), "queue") }; Button { t.noFim([x]) } label: { rot(Epoca.on ? tr("Add to Up Next", "Pôr no fim da fila") : tr("Play last", "Tocar por último"), "list") } }
            Button { t.estacao([x], x.t) } label: { rot(Epoca.on ? tr("Start Station", "Fazer uma rádio") : tr("Create station", "Fazer uma rádio"), "broadcast") }
        }
        Section {
            if let o = a.album(x) { Button { Caminho.eu.vai(.album(o.k)) } label: { rot(tr("Go to Album", "Ir pro álbum"), "disc") } }
            ForEach(x.ps.prefix(4), id: \.self) { n in if a.porArtista[n] != nil { Button { Caminho.eu.vai(.artista(n)) } label: { rot(x.ps.count == 1 ? tr("Go to Artist", "Ir pro artista") : n, "microphone-stage") } } }
            if a.versoes(x).count > 1 { Button { Caminho.eu.vai(.versoes(x.id)) } label: { rot(tr("Other versions", "Outras versões"), "swap") } }
            if noPlayer, Tocador.eu.longe == nil { let s = Relogio.eu.seg, h = Habito.eu
                if h.comeco(x.id) > 0 { Button { h.comeca(x, em: 0) } label: { rot(tr("Start from the beginning", "Começar do início"), "arrow-counter-clockwise") } }
                else if s >= 5, s <= 120 { Button { h.comeca(x, em: s) } label: { rot(tr("Always Start at \(relogio(s))", "Começar sempre em \(relogio(s))"), "skip-forward") } } }
            if Habito.eu.descansa(x.id) { Button { Habito.eu.acorda(x.id) } label: { rot(tr("Back to shuffle", "Voltar pro aleatório"), "shuffle") } } else { Button { Habito.eu.descansar(x) } label: { rot(tr("Rest from Shuffle", "Descansar do aleatório"), "moon-stars") } }
            if noPlayer { Cardapio { MenuSono() } label: { rot(tr("Sleep Timer", "Parar sozinho"), "moon") } }
            Button { Caminho.eu.creditos = x } label: { rot(tr("View Credits", "Ver créditos"), "info") }
        }
    }
}
struct MenuLista: View {
    let l: [Musica], nome: String, fixo: String
    var body: some View {
        let a = Acervo.eu, b = Baixados.eu, ids = l.map(\.id)
        Section {
            if b.todas(ids) { Button(role: .destructive) { b.tira(ids) } label: { rot(tr("Remove Download", "Tirar do iPhone"), "trash") } } else { Button { b.baixa(l) } label: { rot(Epoca.on ? tr("Make Available Offline", "Deixar neste iPhone") : tr("Download", "Baixar"), "download-simple") } }
            Button { a.fixa(fixo) } label: { a.fixados.contains(fixo) ? rot(tr("Unpin", "Desafixar"), "push-pin-slash") : rot(tr("Pin", "Fixar"), "push-pin") }
            Button { Caminho.eu.poeEm = l } label: { rot(tr("Add to Playlist", "Pôr numa playlist"), "playlist") }
        }
        Section {
            Button { Tocador.eu.seguida(l) } label: { rot(tr("Play Next", "Tocar a seguir"), "queue") }; Button { Tocador.eu.noFim(l) } label: { rot(Epoca.on ? tr("Add to Up Next", "Pôr no fim da fila") : tr("Play last", "Tocar por último"), "list") }
            Button { Tocador.eu.estacao(l, nome) } label: { rot(Epoca.on ? tr("Start Station", "Fazer uma rádio") : tr("Create station", "Fazer uma rádio"), "broadcast") }
        }
    }
}

/// Um cartão com capa, nome e uma linha embaixo.
struct Cartao: View {
    let c, t, s: String; var lado: CGFloat = 114; var redondo = false
    var body: some View {
        VStack(alignment: redondo ? .center : .leading, spacing: 3) {
            Capa(c: c, lado: lado, raio: redondo ? lado / 2 : 9).padding(.bottom, 4)
            Text(t).font(.geist(14.5, 500)).lineLimit(1); if !s.isEmpty { Text(s).font(.geist(13)).foregroundStyle(Color.t2).lineLimit(1) }
        }.frame(width: lado, alignment: redondo ? .center : .leading)
    }
}
struct CartaoAlbum: View {
    let o: Album; var lado: CGFloat = 114
    var body: some View {
        NavigationLink(value: Rota.album(o.k)) { Cartao(c: o.c, t: o.t, s: o.a, lado: lado) }.buttonStyle(Toque(escala: 0.97))
            .segura(c: o.c, t: o.t, s: o.a) { MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "al:" + o.k) }
    }
}

/// O título de uma parte da página, com ou sem seta pra ver tudo.
struct Cabeca: View {
    let t: String; var r: Rota? = nil
    @Environment(\.realce) private var realce
    var body: some View { if Epoca.on { antiga } else { nova } }
    /// Em maiúsculas pequenas e abertas, com a seta colada no nome.
    private var antiga: some View {
        let n = HStack(spacing: 5) { Text(t.uppercased()).font(.geist(11.5, 500)).tracking(2.5).lineLimit(1); if r != nil { Image(systemName: "chevron.right").font(.system(size: 11.5, weight: .regular)) } }.foregroundStyle(realce ?? .tinto)
        return Group { if let r { NavigationLink(value: r) { n.contentShape(Rectangle()) }.buttonStyle(Toque()) } else { n } }.padding(.horizontal, margem).frame(maxWidth: .infinity, alignment: .leading).accessibilityLabel(t).accessibilityAddTraits(.isHeader)
    }
    private var nova: some View {
        Group { if Epoca.on, let r { HStack { Text(t); Spacer(); NavigationLink(value: r) { HStack(spacing: 4) { Text(tr("See All", "Ver tudo")).font(.geist(14)); Ic("caret-right", 11) }.foregroundStyle(Color.tinta) }.buttonStyle(Toque()) } } else if let r { NavigationLink(value: r) { HStack(spacing: 6) { Text(t); Ic("caret-right", 15).foregroundStyle(Color.t2) } }.buttonStyle(Toque(escala: 0.98)) } else { Text(t) } }
            .font(.geist(Epoca.on ? 17 : 20, 650)).padding(.horizontal, margem).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}
struct Fita<V: View>: View {
    var vao: CGFloat = 13; @ViewBuilder let c: () -> V
    var body: some View { ScrollView(.horizontal, showsIndicators: false) { LazyHStack(alignment: .top, spacing: vao) { c() }.scrollTargetLayout() }.contentMargins(.horizontal, margem, for: .scrollContent).scrollTargetBehavior(.viewAligned) }
}

/// A capa de borda a borda no alto da tela. Ela aparece inteira, ponto por ponto; embaixo dela continua um reflexo borrado, que some na cor da página.
struct CapaAlta: View {
    let c: String, larga: CGFloat, alto: CGFloat; var some = 0.62; var viva = false
    @Environment(\.accessibilityReduceMotion) private var quieto
    var body: some View {
        ZStack(alignment: .top) {
            CapaCheia(c: c, lado: 240).frame(width: larga, height: larga).scaleEffect(y: -1).blur(radius: 18, opaque: true).offset(y: larga - 1)
            // o fim da capa derrete na continuação borrada, sem linha no meio
            CapaCheia(c: c, lado: 240).frame(width: larga, height: larga).blur(radius: 18, opaque: true)
            CapaCheia(c: c, lado: Alta.lado, viva: viva ? .quadrada : nil).frame(width: larga, height: larga).mask { LinearGradient(stops: [.init(color: .black, location: 0.86), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            if viva, !quieto, let u = Vivas.eu.url(c, .alta) { Laco(u: u).id(u).frame(width: larga, height: larga / 3 * 4).transition(.opacity) }
        }.frame(width: larga, height: alto, alignment: .top).clipped().mask { LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: some), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }.accessibilityHidden(true)
    }
}
/// Uma capa em duas cores, como nos gêneros.
struct Duotom: View {
    let c, t: String, cor: [String]; var alto: CGFloat = 104; var letra: CGFloat = 16
    var body: some View {
        let a = Color(hex: cor.first ?? "#8a8f98"), b = Color(hex: cor.last ?? "#30343b")
        Color.black.frame(height: alto).overlay { CapaCheia(c: c).grayscale(1).contrast(1.25) }.overlay { Rectangle().fill(b).blendMode(.screen) }.overlay { Rectangle().fill(a).blendMode(.multiply) }.compositingGroup()
            .overlay(alignment: .bottomLeading) { Text(t).font(.geist(letra, 650)).foregroundStyle(.white).lineLimit(2).shadow(color: .black.opacity(0.45), radius: 5, y: 1).padding(12) }
            .clipShape(RoundedRectangle(cornerRadius: Epoca.on ? 0 : 11, style: .continuous)).contentShape(Rectangle())
    }
}
/// A capa preenchendo o espaço que tiver, cortando o que sobra. Com `viva`, a que se mexe entra por cima quando existir.
struct CapaCheia: View {
    let c: String; var lado = 720; var viva: Vivas.Jeito? = nil
    @State private var i: UIImage?
    @State private var de = ""
    @Environment(\.accessibilityReduceMotion) private var quieto
    var body: some View {
        let q = passos(CGFloat(lado) / 3)
        ZStack {
            Color(white: 0.12); if let v = (de == c ? i : nil) ?? melhorJa(c, q) { Image(uiImage: v).resizable().interpolation(.high).scaledToFill() }
            if let viva, !quieto, let u = Vivas.eu.url(c, viva) ?? Vivas.eu.url(c, viva == .alta ? .quadrada : .alta) { Laco(u: u).id(u).transition(.opacity) }
        }.task(id: c) { for n in q { if let v = await Capas.eu.pega(c, n), !Task.isCancelled { i = v; de = c } } }.accessibilityHidden(true)
    }
}
