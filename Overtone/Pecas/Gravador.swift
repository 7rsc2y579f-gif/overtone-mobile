import SwiftUI

/// O gravador de rolo do visual clássico: a fita passa de um carretel pro outro conforme o livro anda.
/// A placa e os carretéis são figuras prontas, e quem gira é o próprio aparelho: enquanto toca, o app não desenha nada.
struct Gravador: View {
    let m: LivroMeu
    static let base = CGSize(width: 360, height: 290)
    var body: some View {
        let e = Livros.eu, daqui = e.ligado && e.id == m.id, anda = daqui && e.quer, p = min(1, max(0, m.feito))
        GeometryReader { g in
            let k = g.size.width / Self.base.width
            ZStack(alignment: .topLeading) {
                Image(uiImage: Figuras.placa(g.size.width))
                carretel(98, 1 - p, anda, k); carretel(262, p, anda, k)
                Tira(e: Self.raio(1 - p), d: Self.raio(p)).stroke(Color(red: 0.33, green: 0.21, blue: 0.13), lineWidth: 1.8 * k)
                Image(uiImage: Figuras.frente(g.size.width))
                Text(m.nomeCap).font(.custom("Georgia-Bold", size: 13.5 * k)).foregroundStyle(Color(red: 0.18, green: 0.14, blue: 0.09)).lineLimit(1).minimumScaleFactor(0.75).frame(width: 116 * k, height: 21 * k).position(x: 180 * k, y: 202 * k)
                contador(k).offset(x: 24 * k, y: 239 * k)
                calha(k, 106, 142) {
                    tecla(k, false, daqui ? tr("Back 15 seconds", "Voltar 15 segundos") : tr("Listen", "Ouvir")) { daqui ? e.pula(-15) : e.continua(m.id) } _: { Ic("rewind-fill", 17 * k) }
                    tecla(k, anda, anda ? tr("Pause", "Pausar") : tr("Listen", "Ouvir")) { anda ? e.pausa(true) : e.continua(m.id) } _: { Ic(anda ? "pause-fill" : "play-fill", 18 * k).overlay(alignment: .topTrailing) { Circle().fill(anda ? Color(red: 1, green: 0.48, blue: 0.18) : Color(red: 0.36, green: 0.14, blue: 0.08)).shadow(color: anda ? .orange : .clear, radius: 4).frame(width: 5 * k, height: 5 * k).offset(x: 12 * k, y: -8 * k) } }
                    tecla(k, false, daqui ? tr("Forward 30 seconds", "Avançar 30 segundos") : tr("Listen", "Ouvir")) { daqui ? e.pula(30) : e.continua(m.id) } _: { Ic("fast-forward-fill", 17 * k) }
                }
                calha(k, 254, 84) {
                    Menu { ForEach(Narra.vels, id: \.self) { v in Button { UISelectionFeedbackGenerator().selectionChanged(); e.velocidade(v) } label: { if m.vel == v { Label(vel(v), image: "check") } else { Text(vel(v)) } } } } label: { Text(vel(m.vel)).font(.system(size: 13 * k, weight: .bold)).minimumScaleFactor(0.7).foregroundStyle(Tecla.tinta).frame(maxWidth: .infinity, maxHeight: .infinity).background { Tecla.corpo(k, false) } }.disabled(!daqui).frame(height: 32 * k).accessibilityLabel(tr("Speed", "Velocidade"))
                    Menu { MenuSono() } label: { Ic("moon", 16 * k).foregroundStyle(Tecla.tinta).frame(maxWidth: .infinity, maxHeight: .infinity).background { Tecla.corpo(k, Sono.eu.ligado) } }.frame(height: 32 * k).accessibilityLabel(tr("Sleep timer", "Parar sozinho"))
                }
            }
        }.aspectRatio(Self.base.width / Self.base.height, contentMode: .fit).shadow(color: .black.opacity(0.5), radius: 14, y: 9)
    }
    /// A área da fita é que anda por igual, então o raio cresce mais devagar no fim.
    static func raio(_ q: Double) -> CGFloat { let a = 33.0, b = 71.0; return (a * a + (b * b - a * a) * q).squareRoot() }
    private func vel(_ v: Int) -> String { (Double(v) / 100).formatted(.number.precision(.fractionLength(0...2))) + "×" }
    private func carretel(_ x: CGFloat, _ q: Double, _ anda: Bool, _ k: CGFloat) -> some View {
        let r = Self.raio(q)
        return ZStack {
            Circle().fill(RadialGradient(colors: [Color(red: 0.33, green: 0.21, blue: 0.14), Color(red: 0.26, green: 0.16, blue: 0.10), Color(red: 0.34, green: 0.21, blue: 0.13), Color(red: 0.23, green: 0.14, blue: 0.09)], center: .center, startRadius: 0, endRadius: r * k)).overlay { Circle().strokeBorder(Color(red: 0.52, green: 0.35, blue: 0.24), lineWidth: 1) }.frame(width: r * 2 * k, height: r * 2 * k).shadow(color: .black.opacity(0.6), radius: 1, y: 2)
            Giro(f: Figuras.carretel(k), anda: anda, volta: Double(r) / 5.6).frame(width: 156 * k, height: 156 * k)
            // o brilho fica parado enquanto o metal gira por baixo
            Circle().fill(AngularGradient(colors: [.white.opacity(0.30), .clear, .black.opacity(0.18), .clear, .white.opacity(0.30), .clear, .black.opacity(0.18), .clear, .white.opacity(0.30)], center: .center, angle: .degrees(35))).frame(width: 154 * k, height: 154 * k).allowsHitTesting(false)
        }.position(x: x * k, y: 98 * k)
    }
    private func contador(_ k: CGFloat) -> some View {
        let ja = Int(m.feito >= 1 ? Double(m.letras) / Narra.ritmo / 60 : m.falta / (1 - m.feito) * m.feito / 60), d = Array(String(format: "%04d", ja % 10000))
        return HStack(spacing: 1) { ForEach(0..<4, id: \.self) { i in Text(String(d[i])).font(.system(size: 15 * k)).foregroundStyle(i == 3 ? Color(red: 0.85, green: 0.16, blue: 0.13) : .white).frame(width: 16 * k, height: 25 * k).background(LinearGradient(colors: i == 3 ? [Color(white: 0.7), .white, Color(white: 0.92), Color(white: 0.66)] : [Color(white: 0.06), Color(white: 0.21), Color(white: 0.14), Color(white: 0.05)], startPoint: .top, endPoint: .bottom)) } }
            .padding(2.5 * k).background(.black, in: RoundedRectangle(cornerRadius: 4 * k)).overlay { RoundedRectangle(cornerRadius: 4 * k).stroke(Color(red: 0.16, green: 0.15, blue: 0.12), lineWidth: 1.5) }.accessibilityElement(children: .ignore).accessibilityLabel(tr("\(ja) minutes heard", "\(ja) minutos ouvidos"))
    }
    private func calha<V: View>(_ k: CGFloat, _ x: CGFloat, _ w: CGFloat, @ViewBuilder _ c: () -> V) -> some View {
        HStack(alignment: .top, spacing: 1.5 * k) { c() }.padding(.horizontal, 3 * k).padding(.top, 3 * k).frame(width: w * k, height: 42 * k, alignment: .top)
            .background { RoundedRectangle(cornerRadius: 5 * k).fill(LinearGradient(colors: [.black, Color(white: 0.08)], startPoint: .top, endPoint: .bottom)).overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.4)).frame(height: 0.7).padding(.horizontal, 4) } }.offset(x: x * k, y: 235 * k)
    }
    private func tecla<V: View>(_ k: CGFloat, _ presa: Bool, _ nome: String, _ f: @escaping () -> Void, @ViewBuilder _ c: () -> V) -> some View {
        Button { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); f() } label: { c() }.buttonStyle(Tecla(k: k, presa: presa)).frame(height: 32 * k).accessibilityLabel(nome)
    }
}

/// Uma tecla grossa de marfim: desce quando se aperta, e a de tocar fica presa embaixo.
struct Tecla: ButtonStyle {
    let k: CGFloat, presa: Bool
    static let tinta = Color(red: 0.23, green: 0.19, blue: 0.14)
    func makeBody(configuration c: Configuration) -> some View {
        let baixo = presa || c.isPressed
        return c.label.foregroundStyle(Self.tinta).frame(maxWidth: .infinity, maxHeight: .infinity).background { Self.corpo(k, baixo) }.offset(y: baixo ? 4 * k : 0).contentShape(Rectangle()).animation(.easeOut(duration: 0.09), value: baixo)
    }
    static func corpo(_ k: CGFloat, _ baixo: Bool) -> some View {
        let f = RoundedRectangle(cornerRadius: 3 * k, style: .continuous)
        return ZStack {
            f.fill(Color(red: 0.52, green: 0.46, blue: 0.35)).offset(y: baixo ? 0.8 * k : 5 * k)
            f.fill(LinearGradient(stops: [.init(color: Color(red: 1, green: 0.98, blue: 0.92), location: 0), .init(color: Color(red: 0.92, green: 0.88, blue: 0.78), location: 0.14), .init(color: Color(red: 0.86, green: 0.81, blue: 0.70), location: 0.7), .init(color: Color(red: 0.79, green: 0.73, blue: 0.60), location: 1)], startPoint: .top, endPoint: .bottom)).brightness(baixo ? -0.09 : 0)
            f.strokeBorder(LinearGradient(colors: baixo ? [.black.opacity(0.35), .clear] : [.white, .black.opacity(0.12)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8)
        }
    }
}

private struct Tira: Shape {
    let e: CGFloat, d: CGFloat
    func path(in r: CGRect) -> Path {
        let k = r.width / Gravador.base.width; var p = Path()
        p.move(to: CGPoint(x: (98 - e) * k, y: 98 * k)); p.addLine(to: CGPoint(x: 28 * k, y: 200 * k)); p.addQuadCurve(to: CGPoint(x: 35 * k, y: 207 * k), control: CGPoint(x: 28 * k, y: 207 * k))
        p.addLine(to: CGPoint(x: 325 * k, y: 207 * k)); p.addQuadCurve(to: CGPoint(x: 332 * k, y: 200 * k), control: CGPoint(x: 332 * k, y: 207 * k)); p.addLine(to: CGPoint(x: (262 + d) * k, y: 98 * k)); return p
    }
}

/// Uma figura que gira sozinha, sem o app desenhar quadro nenhum. Parada, fica no ângulo em que estava.
private struct Giro: UIViewRepresentable {
    let f: UIImage, anda: Bool, volta: Double
    final class Roda: UIImageView {
        var quer = false, volta = 10.0
        override func didMoveToWindow() { super.didMoveToWindow(); poe() }
        func poe() {
            let ja = layer.animation(forKey: "g") != nil, vai = quer && window != nil; if ja == vai { return }
            if vai {
                let de = (layer.value(forKeyPath: "transform.rotation.z") as? Double) ?? 0, a = CABasicAnimation(keyPath: "transform.rotation.z")
                a.fromValue = de; a.toValue = de - 2 * Double.pi; a.duration = volta; a.repeatCount = .infinity; a.isRemovedOnCompletion = false; a.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 60, preferred: 30); layer.add(a, forKey: "g")
            } else {
                let z = (layer.presentation()?.value(forKeyPath: "transform.rotation.z") as? Double) ?? 0; layer.removeAnimation(forKey: "g"); CATransaction.begin(); CATransaction.setDisableActions(true); layer.setValue(z, forKeyPath: "transform.rotation.z"); CATransaction.commit()
            }
        }
    }
    func makeUIView(context: Context) -> Roda { let v = Roda(); v.contentMode = .scaleToFill; v.setContentHuggingPriority(.defaultLow, for: .horizontal); v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal); v.setContentCompressionResistancePriority(.defaultLow, for: .vertical); return v }
    func updateUIView(_ v: Roda, context: Context) { if v.image !== f { v.image = f }; v.quer = anda; v.volta = volta; v.poe() }
    func sizeThatFits(_ p: ProposedViewSize, uiView: Roda, context: Context) -> CGSize? { p.replacingUnspecifiedDimensions() }
    static func dismantleUIView(_ v: Roda, coordinator: ()) { v.quer = false; v.poe() }
}

/// As partes que não mudam, desenhadas uma vez por largura.
@MainActor enum Figuras {
    private static var ja: [String: UIImage] = [:]
    static func solta() { ja = [:] }
    private static func guarda(_ n: String, _ t: CGSize, _ f: (CGContext) -> Void) -> UIImage { if let x = ja[n] { return x }; let i = UIGraphicsImageRenderer(size: t).image { f($0.cgContext) }; ja[n] = i; return i }
    nonisolated private static func cor(_ v: CGFloat, _ a: CGFloat = 1) -> UIColor { UIColor(red: v, green: v * 0.945, blue: v * 0.83, alpha: a) }
    nonisolated private static func rampa(_ c: CGContext, _ p: UIBezierPath, _ l: [(UIColor, CGFloat)], _ a: CGPoint, _ b: CGPoint) { c.saveGState(); c.addPath(p.cgPath); c.clip(using: p.usesEvenOddFillRule ? .evenOdd : .winding); c.drawLinearGradient(CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: l.map { $0.0.cgColor } as CFArray, locations: l.map { $0.1 })!, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); c.restoreGState() }
    nonisolated private static func bola(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> UIBezierPath { UIBezierPath(arcCenter: CGPoint(x: x, y: y), radius: r, startAngle: 0, endAngle: 2 * .pi, clockwise: true) }
    static func placa(_ w: CGFloat) -> UIImage {
        let k = w / Gravador.base.width; return guarda("p\(w)", CGSize(width: w, height: Gravador.base.height * k)) { c in
            c.scaleBy(x: k, y: k); let W: CGFloat = 360, H: CGFloat = 290; var s = SystemRandomNumberGenerator()
            // a nogueira, com o veio seguindo cada lado
            let fora = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: W, height: H), cornerRadius: 13); c.saveGState(); fora.addClip(); UIColor(red: 0.30, green: 0.165, blue: 0.09, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
            func veio(_ de: CGPoint, _ ate: CGPoint, _ em: Bool) { let p = UIBezierPath(), n = 9; p.move(to: de); for i in 1...n { let q = CGFloat(i) / CGFloat(n), t = CGFloat.random(in: -0.7...0.7, using: &s); p.addLine(to: CGPoint(x: de.x + (ate.x - de.x) * q + (em ? t : 0), y: de.y + (ate.y - de.y) * q + (em ? 0 : t))) }; (Bool.random(using: &s) ? UIColor(red: 0.50, green: 0.29, blue: 0.16, alpha: 0.5) : UIColor(red: 0.13, green: 0.06, blue: 0.03, alpha: 0.55)).setStroke(); p.lineWidth = .random(in: 0.3...0.9, using: &s); p.stroke() }
            for i in 0..<16 { let d = CGFloat(i) * 0.6; veio(CGPoint(x: d, y: 0), CGPoint(x: d, y: H), true); veio(CGPoint(x: W - d, y: 0), CGPoint(x: W - d, y: H), true) }
            for i in 0..<16 { let d = CGFloat(i) * 0.6; veio(CGPoint(x: d, y: d), CGPoint(x: W - d, y: d), false); veio(CGPoint(x: d, y: H - d), CGPoint(x: W - d, y: H - d), false) }
            c.restoreGState(); UIColor(red: 0.75, green: 0.52, blue: 0.35, alpha: 0.6).setStroke(); let b = UIBezierPath(roundedRect: CGRect(x: 0.5, y: 0.5, width: W - 1, height: H - 1), cornerRadius: 12.5); b.lineWidth = 0.8; b.stroke()
            // o metal champanhe escovado
            UIColor.black.withAlphaComponent(0.6).setFill(); UIBezierPath(roundedRect: CGRect(x: 7.5, y: 7.5, width: W - 15, height: H - 15), cornerRadius: 6).fill(); let d = UIBezierPath(roundedRect: CGRect(x: 9, y: 9, width: W - 18, height: H - 18), cornerRadius: 5); rampa(c, d, [(cor(0.62), 0), (cor(0.47), 0.32), (cor(0.58), 0.5), (cor(0.32), 1)], .zero, CGPoint(x: 240, y: H))
            c.saveGState(); d.addClip(); for _ in 0..<1500 { let y = CGFloat.random(in: 9...H, using: &s), x = CGFloat.random(in: -60...W, using: &s); (Bool.random(using: &s) ? UIColor.white : .black).withAlphaComponent(.random(in: 0.02...0.09, using: &s)).setFill(); c.fill(CGRect(x: x, y: y, width: .random(in: 30...190, using: &s), height: 0.35)) }; c.restoreGState(); UIColor.white.withAlphaComponent(0.4).setStroke(); d.lineWidth = 0.6; d.stroke()
            for (i, p) in [(18.0, 18.0), (342.0, 18.0), (18.0, 222.0), (342.0, 222.0)].enumerated() { UIColor.black.withAlphaComponent(0.5).setFill(); bola(p.0, p.1 + 0.6, 3.6).fill(); rampa(c, bola(p.0, p.1, 3.1), [(cor(0.95), 0), (cor(0.42), 1)], CGPoint(x: p.0 - 2.5, y: p.1 - 2.5), CGPoint(x: p.0 + 2.5, y: p.1 + 2.5)); c.saveGState(); c.translateBy(x: p.0, y: p.1); c.rotate(by: 0.5 + CGFloat(i) * 0.9); UIColor(white: 0.08, alpha: 0.9).setFill(); c.fill(CGRect(x: -2.5, y: -0.45, width: 5, height: 0.9)); c.restoreGState() }
            // o rebaixo de cada carretel, com a luz pegando na beirada de baixo
            for x in [98.0, 262.0] { rampa(c, bola(x, 98, 81), [(UIColor(white: 0.02, alpha: 1), 0), (UIColor(white: 0.17, alpha: 1), 1)], CGPoint(x: x, y: 17), CGPoint(x: x, y: 179)); c.saveGState(); c.clip(to: CGRect(x: 0, y: 118, width: W, height: 70)); UIColor.white.withAlphaComponent(0.55).setStroke(); let o = bola(x, 98, 81); o.lineWidth = 0.9; o.stroke(); c.restoreGState() }
        }
    }
    /// O carretel de alumínio, com três janelas de cantos redondos e a espessura do metal.
    static func carretel(_ k: CGFloat) -> UIImage {
        guarda("c\(k)", CGSize(width: 156 * k, height: 156 * k)) { c in
            c.scaleBy(x: k, y: k); c.translateBy(x: 78, y: 78); let f = bola(0, 0, 76.5); f.usesEvenOddFillRule = true
            for i in 0..<3 { let a = CGFloat(i) * 2 * .pi / 3 + 0.35, r0: CGFloat = 29.5, r1: CGFloat = 69, ab: CGFloat = 0.82, q: CGFloat = 5; func at(_ r: CGFloat, _ t: CGFloat) -> CGPoint { CGPoint(x: cos(t) * r, y: sin(t) * r) }
                let j = UIBezierPath(); j.move(to: at(r1, a - ab + q / r1)); j.addArc(withCenter: .zero, radius: r1, startAngle: a - ab + q / r1, endAngle: a + ab - q / r1, clockwise: true); j.addQuadCurve(to: at(r1 - q, a + ab), controlPoint: at(r1, a + ab)); j.addLine(to: at(r0 + q, a + ab)); j.addQuadCurve(to: at(r0, a + ab - q / r0), controlPoint: at(r0, a + ab)); j.addArc(withCenter: .zero, radius: r0, startAngle: a + ab - q / r0, endAngle: a - ab + q / r0, clockwise: false); j.addQuadCurve(to: at(r0 + q, a - ab), controlPoint: at(r0, a - ab)); j.addLine(to: at(r1 - q, a - ab)); j.addQuadCurve(to: at(r1, a - ab + q / r1), controlPoint: at(r1, a - ab)); j.close(); f.append(j) }
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 1), blur: 3, color: UIColor.black.withAlphaComponent(0.7).cgColor); cor(0.66).setFill(); f.fill(); c.restoreGState(); cor(0.30).setStroke(); f.lineWidth = 1.8; f.stroke(); cor(0.67).setFill(); f.fill(); UIColor.white.withAlphaComponent(0.55).setStroke(); f.lineWidth = 0.5; f.stroke()
            for r in [73.0, 26.5] { UIColor.black.withAlphaComponent(0.25).setStroke(); let o = bola(0, 0, r); o.lineWidth = 0.4; o.stroke() }
            for i in 0..<3 { let a = CGFloat(i) * 2 * .pi / 3 + 1.4; cor(0.09).setFill(); bola(cos(a) * 21, sin(a) * 21, 1.3).fill() }
            cor(0.13).setFill(); bola(0, 0, 14.5).fill(); cor(0.88).setFill(); bola(0, 0, 13).fill(); for i in 0..<3 { c.saveGState(); c.rotate(by: CGFloat(i) * 2 * .pi / 3); cor(0.09).setFill(); UIBezierPath(roundedRect: CGRect(x: -1.4, y: -11, width: 2.8, height: 6), cornerRadius: 1.4).fill(); c.restoreGState() }
        }
    }
    /// O que passa por cima da fita: os roletes, a tampa das cabeças e a etiqueta de papel.
    static func frente(_ w: CGFloat) -> UIImage {
        let k = w / Gravador.base.width; return guarda("f\(w)", CGSize(width: w, height: Gravador.base.height * k)) { c in
            c.scaleBy(x: k, y: k); func metal(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) { c.saveGState(); c.setShadow(offset: CGSize(width: 1, height: 2), blur: 4, color: UIColor.black.withAlphaComponent(0.6).cgColor); cor(0.8).setFill(); bola(x, y, r).fill(); c.restoreGState(); rampa(c, bola(x, y, r), [(.white, 0), (cor(0.8), 0.5), (cor(0.48), 1)], CGPoint(x: x - r * 0.7, y: y - r * 0.7), CGPoint(x: x + r * 0.7, y: y + r * 0.7)) }
            for x in [35.0, 325.0] { metal(x, 200, 6.5); UIColor(white: 0.1, alpha: 1).setFill(); bola(x, 200, 2).fill() }; UIColor(white: 0.11, alpha: 1).setFill(); bola(268, 215, 8).fill(); metal(268, 215, 3); metal(268, 203.5, 3)
            let r = CGRect(x: 114, y: 184, width: 132, height: 37), t = UIBezierPath(roundedRect: r, cornerRadius: 4.5); c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 4), blur: 7, color: UIColor.black.withAlphaComponent(0.7).cgColor); cor(0.18).setFill(); UIBezierPath(roundedRect: r.offsetBy(dx: 0, dy: 2), cornerRadius: 4.5).fill(); c.restoreGState(); rampa(c, t, [(cor(0.88), 0), (cor(0.68), 0.12), (cor(0.42), 1)], CGPoint(x: 0, y: r.minY), CGPoint(x: 0, y: r.maxY)); UIColor.white.withAlphaComponent(0.5).setStroke(); t.lineWidth = 0.6; t.stroke()
            let e = CGRect(x: 121, y: 190, width: 118, height: 25), p = UIBezierPath(roundedRect: e, cornerRadius: 1.2); rampa(c, p, [(UIColor(red: 0.957, green: 0.918, blue: 0.824, alpha: 1), 0), (UIColor(red: 0.89, green: 0.835, blue: 0.714, alpha: 1), 1)], CGPoint(x: 0, y: 190), CGPoint(x: 0, y: 215)); UIColor(red: 0.69, green: 0.27, blue: 0.2, alpha: 1).setFill(); c.fill(CGRect(x: 121, y: 211.5, width: 118, height: 0.9)); UIColor.black.withAlphaComponent(0.4).setStroke(); p.lineWidth = 0.6; p.stroke()
        }
    }
}

/// Os outros livros, em pé num nicho com a luz vindo de cima.
struct Nicho<V: View>: View {
    @ViewBuilder let c: () -> V
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) { LazyHStack(alignment: .bottom, spacing: 16) { c() }.padding(.horizontal, 20).padding(.bottom, 17) }.frame(height: 186)
            .background { ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(white: 0.06), Color(white: 0.13)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(red: 1, green: 0.88, blue: 0.69).opacity(0.42), .clear], center: UnitPoint(x: 0.5, y: -0.1), startRadius: 0, endRadius: 210)
                VStack(spacing: 0) { LinearGradient(colors: [Color(red: 0.37, green: 0.34, blue: 0.29), Color(red: 0.2, green: 0.19, blue: 0.17)], startPoint: .top, endPoint: .bottom).frame(height: 9); Color(white: 0.07).frame(height: 13) }
            } }
            .overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(.black, lineWidth: 9).blur(radius: 7).allowsHitTesting(false) }.clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(LinearGradient(colors: [.black, .white.opacity(0.3)], startPoint: .top, endPoint: .bottom), lineWidth: 0.8).allowsHitTesting(false) }.padding(.horizontal, margem)
    }
}
