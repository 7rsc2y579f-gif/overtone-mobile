import SwiftUI

/// O app fala inglês ou português. Sem escolha, segue o iPhone.
enum Lingua {
    static var escolha: String { get { UserDefaults.standard.string(forKey: "lingua") ?? "" } set { UserDefaults.standard.set(newValue, forKey: "lingua") } }
    static var en: Bool {
        switch escolha { case "en": true; case "pt": false; default: !(Locale.preferredLanguages.first ?? "en").hasPrefix("pt") }
    }
}
func tr(_ en: String, _ pt: String) -> String { Lingua.en ? en : pt }

extension UIFont {
    /// A Geist é uma fonte só, com o peso variando de 100 a 900.
    static func geist(_ tam: CGFloat, _ peso: Int = 400) -> UIFont {
        if Epoca.on, let f = Epoca.fonte(tam, peso) { return UIFontMetrics.default.scaledFont(for: f, maximumPointSize: tam * 1.3) }
        let d = UIFontDescriptor(fontAttributes: [.name: "Geist-Regular", UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [2003265652: peso]])
        return UIFontMetrics.default.scaledFont(for: UIFont(descriptor: d, size: tam), maximumPointSize: tam * 1.3)
    }
}
extension Font { static func geist(_ tam: CGFloat, _ peso: Int = 400) -> Font { Font(UIFont.geist(tam, peso)) } }

extension Color {
    static var marca: Color { .tinto }
    static var t2: Color { .tinto.opacity(Epoca.on ? 0.5 : 0.58) }
    static var t3: Color { .tinto.opacity(0.36) }
    static var risco: Color { .tinto.opacity(Epoca.on ? 0.22 : 0.12) }
    static var chapa: Color { .tinto.opacity(Epoca.on ? 0.06 : 0.1) }
    /// O rosa do app de música do iOS 7 e 8.
    static let rosa = Color(red: 1, green: 0.176, blue: 0.333)
    init(hex: String) {
        let v = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0x888888
        self.init(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension ShapeStyle where Self == Color {
    /// A cor do texto: branco no escuro, preto no visual antigo, que é claro.
    static var tinto: Color { Epoca.on ? Color.dia(Color(red: 0.05, green: 0.05, blue: 0.06), Color(red: 1, green: 1, blue: 1)) : Color(red: 1, green: 1, blue: 1) }
    /// O que vai em cima de um botão cheio.
    static var sobre: Color { Epoca.on ? Color(red: 1, green: 1, blue: 1) : Color(red: 0, green: 0, blue: 0) }
}

/// A margem dos dois lados, a mesma em toda tela.
var margem: CGFloat { Epoca.on ? 16 : 20 }
/// Onde o conteúdo começa numa página que passa por trás do alto: logo abaixo da barra de voltar, em qualquer iPhone.
@MainActor var abaixoDoAlto: CGFloat { bordas.top + 52 }
/// As bordas da tela agora, direto da janela: não mudam no meio de uma animação.
/// Só as telas do próprio iPhone. Espelhando, o iOS conta a TV ou o PC como outra tela do app, e uma folha aberta lá não aparece aqui.
@MainActor var cenasDaqui: [UIScene] { UIApplication.shared.connectedScenes.filter { $0.session.role == .windowApplication } }
@MainActor var bordasJa: UIEdgeInsets { cenasDaqui.compactMap { ($0 as? UIWindowScene)?.keyWindow?.safeAreaInsets }.first ?? .zero }
@MainActor private var emPe = UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0)
/// As bordas com o iPhone em pé, mesmo se ele acabou de estar deitado.
@MainActor var bordas: UIEdgeInsets { let b = bordasJa; if b.top >= 20, b.left == 0 { emPe = b }; return emPe }
extension Color { static let coracao = Color(hex: "#8a3b56") }
extension LinearGradient { static let coracao = LinearGradient(colors: [Color(hex: "#c2466f"), Color(hex: "#6b2342")], startPoint: .topLeading, endPoint: .bottomTrailing) }

/// Um ícone Phosphor.
struct Ic: View {
    let nome: String, tam: CGFloat
    init(_ nome: String, _ tam: CGFloat = 22) { self.nome = nome; self.tam = tam }
    var body: some View {
        if Epoca.on, let s = Epoca.icone(nome) { Image(systemName: s).resizable().scaledToFit().frame(width: tam * 0.86, height: tam * 0.86).frame(width: tam, height: tam).accessibilityHidden(true) }
        else { Image(nome).renderingMode(.template).resizable().scaledToFit().frame(width: tam, height: tam).accessibilityHidden(true) }
    }
}

/// Um botão só de ícone, com área de toque confortável e nome pra quem usa o VoiceOver.
struct BotaoIc: View {
    let ic: String, nome: String; var tam: CGFloat = 22; var area: CGFloat = 44; let faz: () -> Void
    var body: some View { Button(action: faz) { Ic(ic, tam).frame(width: area, height: area).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(nome) }
}
/// Encolhe um pouco enquanto o dedo está em cima.
struct Toque: ButtonStyle {
    var escala: CGFloat = 0.92
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? escala : 1).opacity(c.isPressed ? 0.7 : 1).animation(.spring(duration: 0.25), value: c.isPressed) }
}

/// "Dolby Atmos" e "Lossless", do jeito que cada um aparece.
struct Selo: View {
    let x: Musica; var alto: CGFloat = 11; var fundo = true
    var body: some View {
        if Epoca.on { if x.at || x.bi > 0 { Text(x.at ? "Dolby Atmos" : "Lossless") } }
        else if x.at { Image("selo-atmos").renderingMode(.template).resizable().scaledToFit().frame(height: alto).accessibilityLabel("Dolby Atmos") }
        else if x.bi > 0 {
            HStack(spacing: alto * 0.45) { Image("selo-ondas").renderingMode(.template).resizable().scaledToFit().frame(height: alto * 0.95); Image("selo-lossless").renderingMode(.template).resizable().scaledToFit().frame(height: alto * 0.86) }
                .padding(.horizontal, fundo ? 8 : 0).padding(.vertical, fundo ? 4 : 0).background(fundo ? Color.tinto.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 5)).accessibilityElement().accessibilityLabel("Lossless")
        }
    }
}

func relogio(_ s: Double) -> String {
    let t = max(0, Int(s.isFinite ? s : 0)); let h = t / 3600, m = t / 60 % 60, g = String(format: "%02d", t % 60)
    return h > 0 ? "\(h):\(String(format: "%02d", m)):\(g)" : "\(m):\(g)"
}
func quanto(_ l: [Musica]) -> String {
    let m = max(1, Int(l.reduce(0) { $0 + $1.s } / 60)), n = l.count
    let t = m < 60 ? "\(m) min" : tr("\(m / 60) hr \(m % 60) min", "\(m / 60) h \(m % 60) min")
    return (n == 1 ? tr("1 song", "1 música") : tr("\(n) songs", "\(n) músicas")) + ", " + t
}

/// Um recado curto que some sozinho.
@MainActor @Observable final class Recado {
    static let eu = Recado()
    private(set) var texto = ""
    private(set) var botao = ""
    @ObservationIgnored private var faz: (() -> Void)?
    @ObservationIgnored private var some: Task<Void, Never>?
    func diz(_ t: String, _ b: String = "", faz f: (() -> Void)? = nil) { botao = b; faz = f; texto = t; some?.cancel(); some = Task { try? await Task.sleep(for: .seconds(f == nil ? 2.6 : 8)); if !Task.isCancelled { texto = ""; faz = nil } } }
    func toca() { let f = faz; faz = nil; some?.cancel(); texto = ""; f?() }
}
struct MostraRecado: View {
    var body: some View {
        let e = Recado.eu, t = e.texto
        ZStack { if !t.isEmpty { if Epoca.on, e.botao.isEmpty { Text(t).font(.geist(16, 550)).foregroundStyle(.tinto.opacity(0.7)).multilineTextAlignment(.center).padding(18).frame(width: 178).frame(minHeight: 118).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9)).transition(.opacity) } else { HStack(spacing: 14) { Text(t).font(.geist(14, 500)).multilineTextAlignment(e.botao.isEmpty ? .center : .leading); if !e.botao.isEmpty { Button { e.toca() } label: { Text(e.botao).font(.geist(14, 700)).lineLimit(1).fixedSize().frame(minHeight: 30).contentShape(Rectangle()) }.buttonStyle(Toque()) } }.padding(.horizontal, 18).padding(.vertical, e.botao.isEmpty ? 11 : 7).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).padding(.horizontal, 30).transition(.move(edge: .top).combined(with: .opacity)) } } }
            .animation(.spring(duration: 0.4), value: t).allowsHitTesting(!t.isEmpty && !e.botao.isEmpty)
    }
}
