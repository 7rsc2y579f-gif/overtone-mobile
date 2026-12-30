import SwiftUI

// O metal do visual antigo: as barras prateadas, os botões em relevo, as abas pretas, o visor e a chave de ligar, como eram em 2011 e 2012. Tudo desenhado aqui.

private func cinza(_ v: Double) -> Color { Color(red: v, green: v, blue: v) }
enum Prata {
    static var claro: Bool { !Epoca.preto }
    static var barra: LinearGradient { LinearGradient(colors: claro ? [cinza(0.965), cinza(0.905), cinza(0.785)] : [cinza(0.33), cinza(0.23), cinza(0.13)], startPoint: .top, endPoint: .bottom) }
    static var fio: Color { claro ? cinza(0.52) : cinza(0.02) }
    static var escrito: Color { claro ? Color(red: 0.24, green: 0.26, blue: 0.29) : cinza(0.93) }
    /// A luz embaixo das letras gravadas.
    static var luz: Color { claro ? Color(white: 1).opacity(0.85) : .black.opacity(0.7) }
    static let azul = LinearGradient(colors: [Color(red: 0.45, green: 0.69, blue: 0.96), Color(red: 0.18, green: 0.48, blue: 0.89), Color(red: 0.08, green: 0.36, blue: 0.8)], startPoint: .top, endPoint: .bottom)
    /// A barra de cima pro iOS, esticada de um lado ao outro.
    static func imagem() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 1, height: 100)).image { c in
            let v: [CGFloat] = claro ? [0.965, 0.905, 0.785] : [0.33, 0.23, 0.13]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: v.map { UIColor(white: $0, alpha: 1).cgColor } as CFArray, locations: [0, 0.5, 1]) { c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 100), options: []) }
        }.resizableImage(withCapInsets: .zero, resizingMode: .stretch)
    }
    /// O botão de voltar em forma de seta.
    static func seta(_ fundo: Bool) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 34, height: 30)).image { c in
            let p = UIBezierPath(); p.move(to: CGPoint(x: 1, y: 15)); p.addQuadCurve(to: CGPoint(x: 13, y: 0.75), controlPoint: CGPoint(x: 9.5, y: 1.4)); p.addLine(to: CGPoint(x: 28.5, y: 0.75))
            p.addArc(withCenter: CGPoint(x: 28.5, y: 5.5), radius: 4.75, startAngle: -.pi / 2, endAngle: 0, clockwise: true); p.addArc(withCenter: CGPoint(x: 28.5, y: 24.5), radius: 4.75, startAngle: 0, endAngle: .pi / 2, clockwise: true)
            p.addLine(to: CGPoint(x: 13, y: 29.25)); p.addQuadCurve(to: CGPoint(x: 1, y: 15), controlPoint: CGPoint(x: 9.5, y: 28.6)); p.close()
            c.cgContext.saveGState(); p.addClip(); let v: [CGFloat] = fundo ? [0.62, 0.72] : claro ? [0.995, 0.83] : [0.42, 0.24]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: v.map { UIColor(white: $0, alpha: 1).cgColor } as CFArray, locations: [0, 1]) { c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 30), options: []) }
            c.cgContext.restoreGState(); UIColor(white: claro ? 0.5 : 0.05, alpha: 1).setStroke(); p.lineWidth = 1; p.stroke()
        }.resizableImage(withCapInsets: UIEdgeInsets(top: 0, left: 15, bottom: 0, right: 7), resizingMode: .stretch).withRenderingMode(.alwaysOriginal)
    }
}
extension View {
    /// Letra gravada no metal.
    func gravada() -> some View { foregroundStyle(Prata.escrito).shadow(color: Prata.luz, radius: 0, y: Prata.claro ? 1 : -1) }
    /// Um botão em relevo: prateado, ou azul quando é o principal.
    func relevo(_ cheio: Bool, _ raio: CGFloat = 5) -> some View { modifier(Relevo(cheio: cheio, raio: raio)) }
}
private struct Relevo: ViewModifier {
    let cheio: Bool, raio: CGFloat
    func body(content: Content) -> some View {
        let f = RoundedRectangle(cornerRadius: raio), c = Prata.claro
        content.foregroundStyle(cheio ? Color(white: 1) : Prata.escrito).shadow(color: cheio ? .black.opacity(0.35) : Prata.luz, radius: 0, y: cheio || !c ? -1 : 1)
            .background { if cheio { f.fill(Prata.azul) } else { f.fill(LinearGradient(colors: c ? [cinza(0.995), cinza(0.93), cinza(0.83)] : [cinza(0.4), cinza(0.31), cinza(0.23)], startPoint: .top, endPoint: .bottom)) } }
            .overlay(f.strokeBorder(cheio ? Color(red: 0.07, green: 0.25, blue: 0.56) : c ? cinza(0.6) : cinza(0.05), lineWidth: 0.8))
            .shadow(color: c ? Color(white: 1).opacity(0.7) : Color(white: 1).opacity(0.08), radius: 0, y: 1)
    }
}
/// O fundo preto e brilhante das abas.
struct AbasPretas: View {
    var body: some View {
        GeometryReader { g in VStack(spacing: 0) {
            LinearGradient(colors: [cinza(0.3), cinza(0.17)], startPoint: .top, endPoint: .bottom).frame(height: 25)
            LinearGradient(colors: [cinza(0.09), cinza(0.02)], startPoint: .top, endPoint: .bottom).frame(height: max(0, g.size.height - 25))
        } }.overlay(alignment: .top) { VStack(spacing: 0) { cinza(0).frame(height: 0.5); cinza(0.42).frame(height: 0.5) } }
    }
}
/// O ícone de uma aba: cinza, ou aceso em azul.
struct AcesoAntigo: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        content.foregroundStyle(LinearGradient(colors: on ? [Color(red: 0.74, green: 0.9, blue: 1), Color(red: 0.24, green: 0.6, blue: 0.98), Color(red: 0.06, green: 0.38, blue: 0.9)] : [cinza(0.72), cinza(0.46)], startPoint: .top, endPoint: .bottom)).shadow(color: on ? Color(red: 0.2, green: 0.55, blue: 1).opacity(0.55) : .clear, radius: 5)
    }
}
/// O visor do iTunes: vidro claro afundado no metal.
struct Visor: ViewModifier {
    func body(content: Content) -> some View {
        let f = RoundedRectangle(cornerRadius: 5), c = Prata.claro
        content.background { f.fill(LinearGradient(colors: c ? [Color(red: 0.79, green: 0.825, blue: 0.87), Color(red: 0.9, green: 0.92, blue: 0.945), Color(red: 0.94, green: 0.95, blue: 0.965)] : [Color(red: 0.05, green: 0.06, blue: 0.08), Color(red: 0.13, green: 0.15, blue: 0.18)], startPoint: .top, endPoint: .bottom).shadow(.inner(color: .black.opacity(c ? 0.35 : 0.8), radius: 2.5, y: 1.5))) }
            .overlay(f.strokeBorder(c ? cinza(0.47) : cinza(0.0), lineWidth: 0.8)).shadow(color: Color(white: 1).opacity(c ? 0.8 : 0.1), radius: 0, y: 1)
    }
}
/// A chave de ligar com ON e OFF escritos.
struct ChaveAntiga: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        HStack { c.label; Spacer(minLength: 8)
            ZStack(alignment: c.isOn ? .trailing : .leading) {
                Capsule().fill((c.isOn ? LinearGradient(colors: [Color(red: 0.05, green: 0.35, blue: 0.8), Color(red: 0.3, green: 0.62, blue: 0.97)], startPoint: .top, endPoint: .bottom) : LinearGradient(colors: Prata.claro ? [cinza(0.8), cinza(0.97)] : [cinza(0.16), cinza(0.3)], startPoint: .top, endPoint: .bottom)).shadow(.inner(color: .black.opacity(0.35), radius: 2, y: 1)))
                HStack(spacing: 0) { Text("ON").foregroundStyle(Color(white: 1)).opacity(c.isOn ? 1 : 0).frame(maxWidth: .infinity); Text("OFF").foregroundStyle(cinza(Prata.claro ? 0.5 : 0.7)).opacity(c.isOn ? 0 : 1).frame(maxWidth: .infinity) }.font(.custom("HelveticaNeue-Bold", fixedSize: 14)).padding(.leading, c.isOn ? 4 : 22).padding(.trailing, c.isOn ? 22 : 4)
                Circle().fill(LinearGradient(colors: [cinza(0.86), cinza(0.99)], startPoint: .top, endPoint: .bottom)).overlay(Circle().strokeBorder(cinza(0.55), lineWidth: 0.7)).shadow(color: .black.opacity(0.3), radius: 1.5)
            }.frame(width: 78, height: 27).overlay(Capsule().strokeBorder(.black.opacity(0.28), lineWidth: 0.7)).contentShape(Capsule()).onTapGesture { withAnimation(.easeInOut(duration: 0.18)) { c.isOn.toggle() }; UISelectionFeedbackGenerator().selectionChanged() }
        }.accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}
/// O fundo de listras finas dos Ajustes.
struct Listrado: View {
    var body: some View {
        let c = Prata.claro
        Canvas { q, s in
            q.fill(Path(CGRect(origin: .zero, size: s)), with: .color(c ? Color(red: 0.796, green: 0.82, blue: 0.85) : cinza(0.1)))
            var p = Path(); var x: CGFloat = 0; while x < s.width { p.addRect(CGRect(x: x, y: 0, width: 2, height: s.height)); x += 7 }
            q.fill(p, with: .color(c ? Color(red: 0.765, green: 0.79, blue: 0.825) : cinza(0.125)))
        }.ignoresSafeArea()
    }
}
/// A faixa de uma letra no meio da lista.
struct FaixaLetra: View {
    let t: String
    var body: some View {
        Text(t).font(.custom("HelveticaNeue-Bold", fixedSize: 16)).foregroundStyle(Color(white: 1)).shadow(color: .black.opacity(0.4), radius: 0, y: 1).textCase(nil).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).frame(height: 23)
            .background(LinearGradient(colors: Prata.claro ? [Color(red: 0.56, green: 0.61, blue: 0.665), Color(red: 0.72, green: 0.755, blue: 0.79)] : [cinza(0.3), cinza(0.2)], startPoint: .top, endPoint: .bottom)).overlay(alignment: .top) { Color(white: 1).opacity(0.25).frame(height: 0.5) }.overlay(alignment: .bottom) { Color.black.opacity(0.25).frame(height: 0.5) }
    }
}
extension AnyTransition { static var abreDisco: AnyTransition { .opacity.combined(with: .scale(scale: 1, anchor: .top)) } }

/// As cores de uma capa, como o iTunes 11 tirava: o fundo vem da borda, os nomes do que mais contrasta com ele.
struct Paleta: Sendable, Equatable {
    var fundo = [0.93, 0.93, 0.94], nome = [0.1, 0.1, 0.12], tinta = [0.35, 0.35, 0.4]
    static func cor(_ c: [Double]) -> Color { Color(red: c[0], green: c[1], blue: c[2]) }
    static func luz(_ c: [Double]) -> Double { func l(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }; return 0.2126 * l(c[0]) + 0.7152 * l(c[1]) + 0.0722 * l(c[2]) }
    static func contraste(_ a: [Double], _ b: [Double]) -> Double { let x = luz(a), y = luz(b); return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
    nonisolated static func tira(_ i: UIImage) -> Paleta {
        let n = 36; guard let cg = i.cgImage else { return Paleta() }; var p = [UInt8](repeating: 0, count: n * n * 4)
        let ok = p.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .medium; c.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n)); return true
        }
        if !ok { return Paleta() }
        func junta(_ so: (Int, Int) -> Bool) -> [(n: Int, c: [Double])] {
            var g: [Int: (Int, [Double])] = [:]
            for y in 0..<n { for x in 0..<n where so(x, y) { let o = (y * n + x) * 4, c = [Double(p[o]) / 255, Double(p[o + 1]) / 255, Double(p[o + 2]) / 255], k = Int(c[0] * 5.99) * 36 + Int(c[1] * 5.99) * 6 + Int(c[2] * 5.99); var v = g[k] ?? (0, [0, 0, 0]); v.0 += 1; for j in 0..<3 { v.1[j] += c[j] }; g[k] = v } }
            return g.values.map { v in (n: v.0, c: v.1.map { $0 / Double(v.0) }) }.sorted { $0.n > $1.n }
        }
        guard let f = junta({ x, y in x < 3 || x >= n - 3 || y < 3 || y >= n - 3 }).first?.c else { return Paleta() }
        func viva(_ c: [Double]) -> Double { let a = c.max() ?? 0, b = c.min() ?? 0; return a <= 0 ? 0 : (a - b) / a }
        let l = junta { _, _ in true }.filter { $0.n >= 4 && contraste($0.c, f) >= 3.2 }.sorted { Double($0.n) * (0.25 + viva($0.c)) > Double($1.n) * (0.25 + viva($1.c)) }.map(\.c)
        let base = luz(f) > 0.3 ? [0.07, 0.07, 0.08] : [1.0, 1, 1], a = l.first ?? base, b = l.dropFirst().first { q in zip(q, a).reduce(0) { $0 + abs($1.0 - $1.1) } > 0.35 }
        return Paleta(fundo: f, nome: contraste(a, f) >= 4.5 ? a : base, tinta: b ?? (l.isEmpty ? zip(base, f).map { $0 * 0.7 + $1 * 0.3 } : a))
    }
    @MainActor static var prontas: [String: Paleta] = [:]
    @MainActor static func de(_ c: String) async -> Paleta {
        if let p = prontas[c] { return p }; guard let i = await Capas.eu.pega(c, 240) else { return Paleta() }
        let p = await Task.detached { tira(i) }.value; prontas[c] = p; return p
    }
}

/// A grade do iTunes 11: tocar num disco abre ele ali mesmo, embaixo da fileira, nas cores da capa.
struct GradeItunes: View {
    let l: [Album]
    @State private var aberto = ""
    @State private var cores = Paleta()
    var body: some View {
        GeometryReader { g in
            let lado = (g.size.width - margem * 2 - 28) / 3, filas = stride(from: 0, to: l.count, by: 3).map { Array(l[$0..<min(l.count, $0 + 3)]) }
            ScrollViewReader { r in ScrollView { LazyVStack(spacing: 0) { ForEach(Array(filas.enumerated()), id: \.offset) { n, q in
                VStack(spacing: 0) {
                    HStack(alignment: .top, spacing: 14) { ForEach(q) { o in capa(o, lado, n, r) }; Spacer(minLength: 0) }.padding(.horizontal, margem).padding(.top, 16).padding(.bottom, 12)
                    if let j = q.firstIndex(where: { $0.k == aberto }) { DiscoAberto(o: q[j], cores: cores, bico: margem + lado / 2 + CGFloat(j) * (lado + 14)) { fecha() }.transition(.opacity) }
                }.id(n)
            } }.padding(.bottom, 24) } }
        }.task { if Casa.demo, Demo.modo == "antigobib", l.count > 4 { cores = await Paleta.de(l[4].c); aberto = l[4].k } }
    }
    private func fecha() { withAnimation(.easeInOut(duration: 0.28)) { aberto = "" } }
    private func capa(_ o: Album, _ lado: CGFloat, _ n: Int, _ r: ScrollViewProxy) -> some View {
        Button {
            if aberto == o.k { fecha(); return }
            Task { let p = await Paleta.de(o.c); withAnimation(.easeInOut(duration: 0.28)) { cores = p; aberto = o.k; r.scrollTo(n, anchor: .top) } }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Capa(c: o.c, lado: lado, raio: 0).shadow(color: .black.opacity(0.4), radius: 2.5, y: 1.5).padding(.bottom, 6)
                Text(o.t).font(.geist(12.5, 600)); Text(o.a).font(.geist(12)).foregroundStyle(Color.t2)
            }.lineLimit(1).frame(width: lado, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.97)).accessibilityLabel("\(o.t), \(o.a)").contextMenu { Button { Caminho.eu.vai(.album(o.k)) } label: { Label(tr("Open album", "Abrir o álbum"), systemImage: "opticaldisc") }; MenuLista(l: Acervo.eu.m(o.l), nome: o.t, fixo: "al:" + o.k) }
    }
}
private struct Bico: Shape { func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.closeSubpath(); return p } }
private struct DiscoAberto: View {
    let o: Album, cores: Paleta, bico: CGFloat, fecha: () -> Void
    var body: some View {
        let l = Acervo.eu.m(o.l), f = Paleta.cor(cores.fundo), a = Paleta.cor(cores.nome), b = Paleta.cor(cores.tinta), t = Tocador.eu
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(o.t).font(.geist(18, 700)).lineLimit(2)
                Button { Caminho.eu.vai(.artista(o.a)) } label: { Text(o.a + (o.y > 0 ? " (\(String(o.y)))" : "")).font(.geist(13.5)).foregroundStyle(b).lineLimit(1) }.buttonStyle(Toque()).disabled(Acervo.eu.porArtista[o.a] == nil)
                HStack(spacing: 4) { botao("play-fill", tr("Play", "Tocar")) { t.toca(l, de: o.t) }; botao("shuffle", tr("Shuffle", "Misturar")) { t.mistura(l, de: o.t) }; botao("x", tr("Close", "Fechar"), fecha) }.padding(.leading, -10)
            }.padding(.trailing, 138).frame(minHeight: 118, alignment: .center).padding(.leading, margem)
            ForEach(Array(l.enumerated()), id: \.element.id) { i, x in
                let on = t.atual == x
                Button { t.toca(l, i, de: o.t) } label: {
                    HStack(spacing: 10) {
                        ZStack { if on { Pulso(anda: t.anda).foregroundStyle(a) } else { Text("\(x.n > 0 ? x.n : i + 1)").foregroundStyle(b) } }.frame(width: 24, alignment: .trailing)
                        Text(x.t).font(.geist(14, on ? 700 : 600)).lineLimit(1); Spacer(minLength: 8); Text(relogio(x.d)).foregroundStyle(b)
                    }.font(.geist(13)).monospacedDigit().frame(height: 34).padding(.leading, 6).padding(.trailing, margem).contentShape(Rectangle())
                }.buttonStyle(Toque(escala: 0.985)).contextMenu { MenuMusica(x: x) }
            }
        }.foregroundStyle(a).padding(.top, 14).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) { Capa(c: o.c, lado: 152, raio: 0, grande: true).mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.4)], startPoint: .leading, endPoint: .trailing).mask(LinearGradient(stops: [.init(color: .black, location: 0.72), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom)) } }
        .background(f).overlay { VStack { LinearGradient(colors: [.black.opacity(0.28), .clear], startPoint: .top, endPoint: .bottom).frame(height: 5); Spacer(); LinearGradient(colors: [.clear, .black.opacity(0.18)], startPoint: .top, endPoint: .bottom).frame(height: 4) }.allowsHitTesting(false) }
        .overlay(alignment: .topLeading) { Bico().fill(f).frame(width: 20, height: 10).offset(x: bico - 10, y: -9.5) }
    }
    private func botao(_ i: String, _ n: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Ic(i, 16).frame(width: 38, height: 34).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(n) }
}

/// O que está tocando, no visor, com os botões do lado.
struct TocadaVisor: View {
    let x: Musica
    var body: some View {
        let t = Tocador.eu, r = Relogio.eu, d = max(1, r.dur), k = min(1, max(0, r.seg / d))
        HStack(spacing: 2) {
            Button { Caminho.eu.aberto = true } label: {
                HStack(spacing: 8) {
                    Capa(c: x.c, lado: 42, raio: 0).overlay(Rectangle().strokeBorder(.black.opacity(0.3), lineWidth: 0.5))
                    VStack(spacing: 1) {
                        Text(x.t.isEmpty ? " " : x.t).font(.geist(13, 600)).foregroundStyle(Prata.escrito)
                        Text(t.longe.map(\.titulo) ?? Amigos.eu.junto.map { tr("With \(Amigos.eu.chama($0))", "Com \(Amigos.eu.chama($0))") } ?? Sintonia.eu.nome(t.de) ?? (x.al.isEmpty ? x.a : x.a + " \u{2014} " + x.al)).font(.geist(11.5)).foregroundStyle(Prata.escrito.opacity(0.8))
                        HStack(spacing: 5) {
                            Text(relogio(r.seg)); GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Prata.escrito.opacity(0.22)); Capsule().fill(Prata.escrito.opacity(0.75)).frame(width: max(3, g.size.width * k)) } }.frame(height: 3); Text("-" + relogio(d - r.seg))
                        }.font(.geist(9.5)).monospacedDigit().foregroundStyle(Prata.escrito.opacity(0.75)).padding(.top, 1)
                    }.lineLimit(1).frame(maxWidth: .infinity).padding(.trailing, 8)
                }.padding(3).modifier(Visor()).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint(tr("Opens the player", "Abre a tela de tocar"))
            BotaoIc(ic: t.anda ? "pause-fill" : "play-fill", nome: t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"), tam: 23, area: 44) { t.alterna() }.gravada()
            BotaoIc(ic: "skip-forward-fill", nome: tr("Next", "Próxima"), tam: 23, area: 44) { t.proxima() }.gravada()
        }.padding(.leading, 9).padding(.trailing, 5).padding(.vertical, 6)
        .contextMenu { if Amigos.eu.junto != nil { Button(role: .destructive) { Amigos.eu.sai() } label: { Text(tr("Stop listening together", "Parar de ouvir junto")) } }; MenuMusica(x: x) }
        .simultaneousGesture(DragGesture(minimumDistance: 14).onEnded { e in if e.translation.height < -24, abs(e.translation.height) > abs(e.translation.width) { Caminho.eu.aberto = true } })
    }
}
