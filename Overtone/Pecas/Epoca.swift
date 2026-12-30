import SwiftUI

/// O visual antigo: o app como o de música do iPhone era por volta de 2013, com o Cover Flow e as prateleiras de antes. O de sempre continua igual.
enum Epoca {
    nonisolated(unsafe) private(set) static var on = UserDefaults.standard.bool(forKey: "classico")
    /// No antigo, a tela preta em vez da branca.
    nonisolated(unsafe) private(set) static var preto = UserDefaults.standard.bool(forKey: "classicoPreto")
    static var claro: Bool { on && !preto }
    @MainActor static func poePreto(_ v: Bool) { if preto == v { return }; preto = v; UserDefaults.standard.set(v, forKey: "classicoPreto"); Caminho.eu.visual += 1 }
    @MainActor static func poe(_ v: Bool) { if on == v { return }; on = v; UserDefaults.standard.set(v, forKey: "classico"); barra(); Caminho.eu.visual += 1; Gira.deixa(v) }
    private static let rosaUI = UIColor(red: 1, green: 0.176, blue: 0.333, alpha: 1)
    @MainActor static func barra() {
        let n = UINavigationBarAppearance(); n.configureWithTransparentBackground()
        n.largeTitleTextAttributes = [.font: UIFont.geist(33, 700)]; n.titleTextAttributes = [.font: UIFont.geist(17, 550)]
        if on {
            n.configureWithOpaqueBackground(); n.backgroundColor = UIColor { _ in UIColor(Color.barraAlta) }; n.shadowColor = UIColor { _ in UIColor(Color.tinto.opacity(0.2)) }; n.titleTextAttributes = [.font: UIFont.geist(17, 550)]
            let t = [NSAttributedString.Key.font: UIFont.geist(17, 400), .foregroundColor: rosaUI]; n.backButtonAppearance.normal.titleTextAttributes = t; n.backButtonAppearance.highlighted.titleTextAttributes = [.font: UIFont.geist(17, 400), .foregroundColor: rosaUI.withAlphaComponent(0.3)]; n.buttonAppearance.normal.titleTextAttributes = t
            // a seta de antes, mais grossa e encostada na borda
            let v = UIGraphicsImageRenderer(size: CGSize(width: 19, height: 22)).image { _ in let p = UIBezierPath(); p.move(to: CGPoint(x: 12, y: 1.8)); p.addLine(to: CGPoint(x: 2.8, y: 11)); p.addLine(to: CGPoint(x: 12, y: 20.2)); p.lineWidth = 2.7; rosaUI.setStroke(); p.stroke() }.withRenderingMode(.alwaysOriginal)
            n.setBackIndicatorImage(v, transitionMaskImage: v)
        } else {
            // a seta de voltar começa na mesma linha do resto da página
            let v = UIImage(named: "caret-left").map { g in UIGraphicsImageRenderer(size: CGSize(width: 34, height: 24)).image { _ in g.withTintColor(.white).draw(in: CGRect(x: 8, y: 0, width: 24, height: 24)) } }
            n.setBackIndicatorImage(v, transitionMaskImage: v)
        }
        UINavigationBar.appearance().standardAppearance = n; UINavigationBar.appearance().scrollEdgeAppearance = n
    }
    static func fonte(_ tam: CGFloat, _ peso: Int) -> UIFont? { UIFont(name: peso <= 200 ? "HelveticaNeue-Thin" : peso < 400 || tam >= 19 && tam < 40 && peso > 550 ? "HelveticaNeue-Light" : peso == 550 || peso >= 700 ? "HelveticaNeue-Medium" : "HelveticaNeue", size: tam) }
    /// Os ícones cheios, do próprio iOS.
    static let cheios: [String: String] = ["house": "house.fill", "squares-four": "square.grid.2x2.fill", "radio": "dot.radiowaves.left.and.right", "vinyl-record": "opticaldisc.fill", "disc": "opticaldisc.fill", "magnifying-glass": "magnifyingglass", "play": "play.fill", "pause": "pause.fill", "skip-back": "backward.fill", "skip-forward": "forward.fill", "dots-three": "ellipsis", "queue": "list.bullet", "list": "list.bullet", "quotes": "quote.bubble.fill", "gear-six": "gearshape.fill", "users": "person.2.fill", "user": "person.fill", "user-circle": "person.crop.circle.fill", "book-open": "book.fill", "headphones": "headphones", "speaker-high": "speaker.wave.3.fill", "speaker-none": "speaker.fill", "shuffle": "shuffle", "repeat": "repeat", "repeat-once": "repeat.1", "infinity": "infinity", "caret-right": "chevron.right", "caret-left": "chevron.left", "caret-down": "chevron.down", "arrow-down": "arrow.down", "arrow-line-down": "arrow.down.to.line", "plus": "plus", "x": "xmark", "check": "checkmark", "airplay": "airplayaudio", "device-mobile": "iphone", "monitor": "desktopcomputer", "microphone-stage": "music.mic", "playlist": "music.note.list", "moon-stars": "moon.stars.fill", "moon": "moon.fill", "cloud-arrow-down": "icloud.and.arrow.down.fill", "plugs-connected": "server.rack", "sliders-horizontal": "slider.horizontal.3", "music-notes-simple": "music.note", "broadcast": "antenna.radiowaves.left.and.right", "camera": "camera.fill", "trash": "trash.fill"]
    static func icone(_ n: String) -> String? { if n == "heart" { return "heart" }; if n == "heart-fill" { return "heart.fill" }; return cheios[n.hasSuffix("-fill") ? String(n.dropLast(5)) : n] }
}
extension Color {
    /// O que se toca: branco no de sempre, rosa no antigo, como era.
    static var tinta: Color { Epoca.on ? .rosa : Color(white: 1) }
    /// As listas do visual antigo: brancas, com um fio entre uma e outra.
    static func listra(_ i: Int) -> Color { .clear }
}

/// Os botões emendados num só, como eram.
struct Segmentos<T: Hashable>: View {
    let l: [(T, String)]; @Binding var v: T
    var body: some View {
        let c = Color.tinta
        HStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.0) { i, o in
            Button { v = o.0 } label: { Text(o.1).font(.geist(13, o.0 == v ? 550 : 400)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(o.0 == v ? Color.sobre : c).frame(maxWidth: .infinity, maxHeight: .infinity).background(o.0 == v ? c : .clear).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(o.0 == v ? .isSelected : [])
            if i < l.count - 1 { Rectangle().fill(c).frame(width: 1) }
        } }.frame(height: 30).clipShape(RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(c, lineWidth: 1))
    }
}

/// A barra de correr com o botão de metal.
struct Corredor: View {
    let v: Double; var direto = false; var agulha = false; let nome: String; let muda: (Double) -> Void
    @State private var dedo: Double?
    @State private var inicio = 0.0
    var body: some View {
        GeometryReader { g in
            let k = min(1, max(0, dedo ?? v)), w = g.size.width, b: CGFloat = agulha ? 2 : 20
            ZStack(alignment: .leading) {
                Rectangle().fill(.tinto.opacity(0.22)).frame(height: agulha ? 4 : 2); Rectangle().fill(.tinto.opacity(agulha ? 0.3 : 0.6)).frame(width: w * k, height: agulha ? 4 : 2)
                if agulha { Rectangle().fill(Color.rosa).frame(width: dedo == nil ? 2 : 3, height: dedo == nil ? 17 : 28).offset(x: (w - b) * k, y: dedo == nil ? 6.5 : 12) }
                else { Circle().fill(Color(white: 1)).overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 0.5)).shadow(color: .black.opacity(0.3), radius: 2.5, y: 2).frame(width: b, height: b).offset(x: (w - b) * k) }
            }.frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(Arrasto(pode: { _, d in abs(d.x) >= abs(d.y) }, anda: { d in if dedo == nil { inicio = v }; let n = min(1, max(0, inicio + d.x / w)); dedo = n; if direto { muda(n) } }, solta: { f in if f != nil, let d = dedo { muda(d) }; dedo = nil }))
        }.frame(height: 28).accessibilityElement().accessibilityLabel(nome).accessibilityValue("\(Int(v * 100))%").accessibilityAdjustableAction { d in muda(min(1, max(0, v + (d == .increment ? 0.05 : -0.05)))) }
    }
}
