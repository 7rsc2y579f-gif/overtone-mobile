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
    let x: Musica; var n: Int? = nil; var sub: String? = nil; var lado: CGFloat = 48; var gosto = true; let toca: () -> Void
    var body: some View {
        let agora = Tocador.eu.atual == x, a = Acervo.eu
        HStack(spacing: 12) {
            Button(action: toca) {
                HStack(spacing: 12) {
                    if let n { ZStack { if agora { Pulso(anda: Tocador.eu.anda).foregroundStyle(Color.marca) } else { Text("\(n)").font(.geist(16)).monospacedDigit().foregroundStyle(Color.t2) } }.frame(width: 26) }
                    else { Capa(c: x.c, lado: lado, raio: 6).overlay { if agora { ZStack { RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.5)); Pulso(anda: Tocador.eu.anda) } } } }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(x.t).font(.geist(16, Epoca.on ? 600 : 500)).lineLimit(1)
                        if sub != "" { Text(sub ?? x.a).font(.geist(Epoca.on ? 12.5 : 13.5)).foregroundStyle(Color.t2).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                    if gosto, n == nil, a.favoritas.contains(x.id) { Ic("heart-fill", 11).foregroundStyle(Color.t3) }
                    Chegou(id: x.id)
                }.contentShape(Rectangle())
            }.buttonStyle(Toque(escala: 0.985))
            Menu { MenuMusica(x: x) } label: { Ic("dots-three", 22).foregroundStyle(Color.t2).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais"))
        }
        .frame(minHeight: n == nil ? lado + 10 : 50)
        .overlay(alignment: .leading) { if n != nil, a.favoritas.contains(x.id) { Ic("heart-fill", 9).foregroundStyle(Color.t2).offset(x: -11).accessibilityHidden(true) } }
        .contextMenu { MenuMusica(x: x) } preview: { Previa(c: x.c, t: x.t, s: x.a) }
    }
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
        if !noPlayer { Button { t.seguida([x]) } label: { rot(tr("Play next", "Tocar a seguir"), "queue") }; Button { t.noFim([x]) } label: { rot(tr("Play last", "Tocar por último"), "list") } } else { Menu { MenuSono() } label: { rot(tr("Sleep timer", "Parar sozinho"), "moon") } }
    }
}
/// Mandar pra um amigo, pôr na playlist de vocês, ou esconder da estante.
struct MenuPraAmigo: View {
    let x: Musica
    var body: some View {
        let e = Amigos.eu
        if !e.l.isEmpty {
            Menu {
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
            if b.tem[x.id] != nil { Button { b.tira([x.id]) } label: { rot(tr("Remove", "Tirar"), "trash") } } else { Button { b.baixa([x]) } label: { rot(tr("Download", "Baixar"), "download-simple") } }
            Button { a.favorita(x) } label: { rot(fav ? tr("Undo", "Desfazer") : tr("Favorite", "Favoritar"), fav ? "heart-fill" : "heart") }
            Button { Caminho.eu.cartao = x } label: { rot(tr("Share", "Enviar"), "export") }
        }
        Section {
            Button { a.fixa("m:" + x.id) } label: { a.fixados.contains("m:" + x.id) ? rot(tr("Unpin", "Desafixar"), "push-pin-slash") : rot(tr("Pin song", "Fixar música"), "push-pin") }
            Button { Caminho.eu.poeEm = [x] } label: { rot(tr("Add to playlist", "Pôr numa playlist"), "playlist") }
            MenuPraAmigo(x: x)
            if let tira { Button(role: .destructive, action: tira) { rot(tr("Remove from playlist", "Tirar da playlist"), "minus-circle") } }
        }
        Section {
            if !noPlayer { Button { t.seguida([x]) } label: { rot(tr("Play next", "Tocar a seguir"), "queue") }; Button { t.noFim([x]) } label: { rot(tr("Play last", "Tocar por último"), "list") } }
            Button { t.estacao([x], x.t) } label: { rot(tr("Create station", "Fazer uma rádio"), "broadcast") }
        }
        Section {
            if let o = a.album(x) { Button { Caminho.eu.vai(.album(o.k)) } label: { rot(tr("Go to album", "Ir pro álbum"), "disc") } }
            ForEach(x.ps.prefix(4), id: \.self) { n in if a.porArtista[n] != nil { Button { Caminho.eu.vai(.artista(n)) } label: { rot(x.ps.count == 1 ? tr("Go to artist", "Ir pro artista") : n, "microphone-stage") } } }
            if a.versoes(x).count > 1 { Button { Caminho.eu.vai(.versoes(x.id)) } label: { rot(tr("Other versions", "Outras versões"), "swap") } }
            if noPlayer, Tocador.eu.longe == nil { let s = Relogio.eu.seg, h = Habito.eu
                if h.comeco(x.id) > 0 { Button { h.comeca(x, em: 0) } label: { rot(tr("Start from the beginning", "Começar do início"), "arrow-counter-clockwise") } }
                else if s >= 5, s <= 120 { Button { h.comeca(x, em: s) } label: { rot(tr("Always start at \(relogio(s))", "Começar sempre em \(relogio(s))"), "skip-forward") } } }
            if Habito.eu.descansa(x.id) { Button { Habito.eu.acorda(x.id) } label: { rot(tr("Back to shuffle", "Voltar pro aleatório"), "shuffle") } } else { Button { Habito.eu.descansar(x) } label: { rot(tr("Rest from shuffle", "Descansar do aleatório"), "moon-stars") } }
            if noPlayer { Menu { MenuSono() } label: { rot(tr("Sleep timer", "Parar sozinho"), "moon") } }
            Button { Caminho.eu.creditos = x } label: { rot(tr("View credits", "Ver créditos"), "info") }
        }
    }
}
struct MenuLista: View {
    let l: [Musica], nome: String, fixo: String
    var body: some View {
        let a = Acervo.eu, b = Baixados.eu, ids = l.map(\.id)
        Section {
            if b.todas(ids) { Button(role: .destructive) { b.tira(ids) } label: { rot(tr("Remove download", "Tirar do iPhone"), "trash") } } else { Button { b.baixa(l) } label: { rot(tr("Download", "Baixar"), "download-simple") } }
            Button { a.fixa(fixo) } label: { a.fixados.contains(fixo) ? rot(tr("Unpin", "Desafixar"), "push-pin-slash") : rot(tr("Pin", "Fixar"), "push-pin") }
            Button { Caminho.eu.poeEm = l } label: { rot(tr("Add to playlist", "Pôr numa playlist"), "playlist") }
        }
        Section {
            Button { Tocador.eu.seguida(l) } label: { rot(tr("Play next", "Tocar a seguir"), "queue") }; Button { Tocador.eu.noFim(l) } label: { rot(tr("Play last", "Tocar por último"), "list") }
            Button { Tocador.eu.estacao(l, nome) } label: { rot(tr("Create station", "Fazer uma rádio"), "broadcast") }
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
            .contextMenu { MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "al:" + o.k) } preview: { Previa(c: o.c, t: o.t, s: o.a) }
    }
}

/// O título de uma parte da página, com ou sem seta pra ver tudo.
struct Cabeca: View {
    let t: String; var r: Rota? = nil
    var body: some View {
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
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous)).contentShape(Rectangle())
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
