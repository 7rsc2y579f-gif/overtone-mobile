import SwiftUI

/// O visual antigo: o app como o de música do iPhone era por volta de 2013, com o Cover Flow e as prateleiras de antes. O de sempre continua igual.
enum Epoca {
    nonisolated(unsafe) private(set) static var on = UserDefaults.standard.bool(forKey: "classico")
    /// No antigo, a tela preta em vez da branca.
    nonisolated(unsafe) private(set) static var preto = UserDefaults.standard.bool(forKey: "classicoPreto")
    static var claro: Bool { on && !preto }
    @MainActor static func poePreto(_ v: Bool) { if preto == v { return }; preto = v; UserDefaults.standard.set(v, forKey: "classicoPreto"); Caminho.eu.visual += 1 }
    @MainActor static func poe(_ v: Bool) { if on == v { return }; on = v; UserDefaults.standard.set(v, forKey: "classico"); barra(); Caminho.eu.visual += 1; Gira.deixa(v); if !v { Figuras.solta() } }
    @MainActor static func barra() {
        let n = UINavigationBarAppearance(); n.configureWithTransparentBackground()
        n.largeTitleTextAttributes = [.font: UIFont.geist(33, 700)]; n.titleTextAttributes = [.font: UIFont.geist(17, 600)]
        // a seta de voltar começa na mesma linha do resto da página
        let v = UIImage(named: "caret-left").map { g in UIGraphicsImageRenderer(size: CGSize(width: 34, height: 24)).image { _ in g.withTintColor(on ? UIColor(red: 1, green: 0.176, blue: 0.333, alpha: 1) : .white).draw(in: CGRect(x: 8, y: 0, width: 24, height: 24)) } }
        n.setBackIndicatorImage(v, transitionMaskImage: v); UINavigationBar.appearance().standardAppearance = n; UINavigationBar.appearance().scrollEdgeAppearance = n
    }
    static func fonte(_ tam: CGFloat, _ peso: Int) -> UIFont? { UIFont(name: tam >= 26 && peso >= 600 && peso < 700 ? "HelveticaNeue-Light" : peso >= 550 ? "HelveticaNeue-Medium" : "HelveticaNeue", size: tam) }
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
                Rectangle().fill(.tinto.opacity(0.22)).frame(height: agulha ? 3 : 2); Rectangle().fill(agulha ? Color.tinta : .tinto.opacity(0.75)).frame(width: w * k, height: agulha ? 3 : 2)
                if agulha { Rectangle().fill(Color.tinta).frame(width: dedo == nil ? 2 : 3, height: dedo == nil ? 15 : 24).offset(x: (w - b) * k) }
                else { Circle().fill(LinearGradient(colors: [.white, Color(white: 0.72)], startPoint: .top, endPoint: .bottom)).overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 0.6)).shadow(color: .black.opacity(0.35), radius: 2.5, y: 1.5).frame(width: b, height: b).offset(x: (w - b) * k) }
            }.frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(Arrasto(pode: { _, d in abs(d.x) >= abs(d.y) }, anda: { d in if dedo == nil { inicio = v }; let n = min(1, max(0, inicio + d.x / w)); dedo = n; if direto { muda(n) } }, solta: { f in if f != nil, let d = dedo { muda(d) }; dedo = nil }))
        }.frame(height: 28).accessibilityElement().accessibilityLabel(nome).accessibilityValue("\(Int(v * 100))%").accessibilityAdjustableAction { d in muda(min(1, max(0, v + (d == .increment ? 0.05 : -0.05)))) }
    }
}
