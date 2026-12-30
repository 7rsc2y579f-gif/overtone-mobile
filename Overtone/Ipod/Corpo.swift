import SwiftUI

// O corpo, o grão do metal e o brilho das bordas são adaptados do ipod-player (https://github.com/keremersu35/ipod-player).
// Copyright (c) 2026 Kerem Ersu. Licença MIT, inteira em Licenças.

/// As cores de cada corpo.
struct Metal {
    let claro: Bool, corpo: [Gradient.Stop], roda, tinta: Color, grao: Double
    static func de(_ n: Int) -> Metal {
        let c = n == 0 ? ["#dcdcdd", "#d5d5d6", "#cdcdce", "#bdbdbe", "#a9a9aa"] : ["#616063", "#5d5b5e", "#575558", "#444345", "#2c2c2e"]
        return Metal(claro: n == 0, corpo: zip(c, [0, 0.45, 0.6, 0.8, 1]).map { .init(color: Color(hex: $0.0), location: $0.1) }, roda: Color(hex: ["#f2f2f2", "#2d2d2f", "#c9242f"][min(2, n)]), tinta: Color(hex: ["#9d9fa2", "#d0d0d2", "#ffffff"][min(2, n)]), grao: n == 0 ? 0.7 : 0.3)
    }
}
struct Grao: View { let v: Double; var body: some View { Image("anodizedGrain").resizable(resizingMode: .tile).blendMode(.overlay).opacity(v).allowsHitTesting(false) } }
struct Aluminio: View { let m: Metal; var body: some View { LinearGradient(stops: m.corpo, startPoint: .top, endPoint: .bottom).overlay { Grao(v: m.grao) } } }

/// O iPod solto, do tamanho de verdade, com luz e curva nas bordas.
struct CorpoSolto: View {
    let m: Metal, raio: CGFloat, larga: CGFloat, alta: CGFloat
    var body: some View {
        let f = RoundedRectangle(cornerRadius: raio, style: .continuous), b = larga * 0.032
        Aluminio(m: m)
            .overlay { RadialGradient(colors: [.white.opacity(m.claro ? 0.16 : 0.1), .clear], center: UnitPoint(x: 0.28, y: 0.12), startRadius: 0, endRadius: alta * 0.7).blendMode(.softLight) }
            .overlay { ZStack {
                f.strokeBorder(.black.opacity(m.claro ? 0.3 : 0.45), lineWidth: b * 0.35).blur(radius: b * 0.22).blendMode(.multiply)
                f.inset(by: b * 0.28).strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.75), location: 0), .init(color: .white.opacity(0.35), location: 0.35), .init(color: .white.opacity(0.18), location: 0.7), .init(color: .white.opacity(0.06), location: 1)], startPoint: .top, endPoint: .bottom), lineWidth: b * 0.75).blur(radius: b * 0.4).blendMode(.softLight)
                // o corpo faz a curva: escurece devagar até a beirada, com um risco de luz onde o metal vira
                f.strokeBorder(.black.opacity(m.claro ? 0.34 : 0.6), lineWidth: b * 2.6).blur(radius: b * 1.15).blendMode(.multiply)
                f.inset(by: b * 1.05).strokeBorder(LinearGradient(colors: [.white.opacity(m.claro ? 0.85 : 0.34), .white.opacity(m.claro ? 0.3 : 0.12)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: b * 0.55).blur(radius: b * 0.42)
                f.strokeBorder(.black.opacity(m.claro ? 0.4 : 0.65), lineWidth: b * 0.7).blur(radius: b * 0.3)
                f.strokeBorder(LinearGradient(colors: [.clear, .clear, .black.opacity(0.22)], startPoint: .top, endPoint: .bottom), lineWidth: b * 1.4).blur(radius: b * 0.6).blendMode(.multiply)
            } }
            .clipShape(f)
            .overlay { ZStack { f.strokeBorder(LinearGradient(colors: [m.corpo[0].color, m.corpo[2].color, m.corpo[4].color], startPoint: .top, endPoint: .bottom), lineWidth: 0.9); f.inset(by: 0.9).stroke(.white.opacity(m.claro ? 0.4 : 0.1), lineWidth: 0.5) } }
            .shadow(color: .black.opacity(0.28), radius: 2, y: 1.5).shadow(color: .black.opacity(0.32), radius: 26, y: 18).frame(width: larga, height: alta).allowsHitTesting(false)
    }
}

/// Os desenhos da roda, numa caixa de 0 a 1 de altura.
private struct Sinal: Shape {
    enum Q { case frente, tras, toca }
    let q: Q
    func path(in r: CGRect) -> Path {
        var p = Path(); let h = r.height, w = r.width
        func seta(_ x: CGFloat, _ l: CGFloat, _ d: CGFloat) { p.move(to: CGPoint(x: d > 0 ? x : x + l, y: 0)); p.addLine(to: CGPoint(x: d > 0 ? x + l : x, y: h / 2)); p.addLine(to: CGPoint(x: d > 0 ? x : x + l, y: h)); p.closeSubpath() }
        switch q {
        case .frente: seta(0, w * 0.42, 1); seta(w * 0.42, w * 0.42, 1); p.addRect(CGRect(x: w * 0.87, y: 0, width: w * 0.13, height: h))
        case .tras: seta(w * 0.16, w * 0.42, -1); seta(w * 0.58, w * 0.42, -1); p.addRect(CGRect(x: 0, y: 0, width: w * 0.13, height: h))
        case .toca: seta(0, w * 0.45, 1); p.addRect(CGRect(x: w * 0.6, y: 0, width: w * 0.14, height: h)); p.addRect(CGRect(x: w * 0.86, y: 0, width: w * 0.14, height: h))
        }
        return p
    }
}

/// A roda. Um dedo só faz tudo: girar, apertar os quatro lados, o centro, e segurar.
struct Roda: View {
    let d: CGFloat, m: Metal
    @State private var dedo: Dedo?
    private struct Dedo { var ang: Double, soma = 0.0, girou = false, segurou = false, onde: Lado, ultimo = Date.now, vel = 0.0 }
    enum Lado { case centro, cima, baixo, esq, dir }
    @State private var segura: Task<Void, Never>?
    var body: some View {
        let t = d * 0.052, c = d * 0.363
        ZStack {
            Circle().fill(m.roda).overlay(Circle().strokeBorder(.black.opacity(0.16), lineWidth: 0.8))
            Text("MENU").font(.custom("HelveticaNeue-Bold", fixedSize: t * 1.12)).tracking(0.4).offset(y: -d * 0.4)
            Sinal(q: .frente).frame(width: t * 1.75, height: t).offset(x: d * 0.4); Sinal(q: .tras).frame(width: t * 1.75, height: t).offset(x: -d * 0.4); Sinal(q: .toca).frame(width: t * 1.85, height: t).offset(y: d * 0.4)
            Circle().fill(LinearGradient(stops: m.corpo, startPoint: .top, endPoint: .bottom)).overlay { Grao(v: m.grao * 0.6).clipShape(Circle()) }.overlay(Circle().strokeBorder(.black.opacity(0.2), lineWidth: 0.8)).frame(width: c, height: c).brightness(dedo?.onde == .centro && dedo?.girou == false ? -0.1 : 0)
        }.foregroundStyle(m.tinta).frame(width: d, height: d).contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).onChanged(anda).onEnded { _ in solta() })
        .accessibilityElement(children: .ignore).accessibilityLabel(tr("Click wheel", "Roda")).accessibilityAdjustableAction { v in Ipod.eu.gira(v == .increment ? 1 : -1, 1) }.accessibilityAction { Ipod.eu.centro() }.accessibilityAction(named: "Menu") { Ipod.eu.menu() }.accessibilityAction(named: Text(tr("Play or pause", "Tocar ou pausar"))) { Ipod.eu.tocaPausa() }
    }
    private func anda(_ e: DragGesture.Value) {
        let x = Double(e.location.x - d / 2), y = Double(e.location.y - d / 2), a = atan2(y, x)
        guard var q = dedo else {
            let r = hypot(x, y), l: Lado = r < d * 0.19 ? .centro : abs(x) > abs(y) ? (x > 0 ? .dir : .esq) : (y > 0 ? .baixo : .cima); dedo = Dedo(ang: a, onde: l)
            segura = Task { try? await Task.sleep(for: .milliseconds(550)); if Task.isCancelled || dedo == nil || dedo?.girou == true { return }
                switch l { case .centro: dedo?.segurou = true; Ipod.eu.seguraCentro(); case .cima: dedo?.segurou = true; Ipod.eu.seguraMenu(); case .baixo: break
                case .dir, .esq: dedo?.segurou = true; while !Task.isCancelled, dedo?.girou == false { Ipod.eu.corre(l == .dir ? 5 : -5); try? await Task.sleep(for: .milliseconds(260)) } } }
            return
        }
        if q.segurou || q.onde == .centro && !q.girou { return }
        var v = a - q.ang; if v > .pi { v -= 2 * .pi } else if v < -.pi { v += 2 * .pi }; q.ang = a; q.soma += v
        let passo = Ipod.eu.pilha.last?.tipo == .flow ? 0.44 : 0.26; if abs(q.soma) >= passo {
            let n = Int(q.soma / passo), dt = max(0.004, Date.now.timeIntervalSince(q.ultimo)); q.soma -= Double(n) * passo; q.vel = q.girou ? q.vel * 0.6 + 0.4 * Double(abs(n)) / dt : 0; q.ultimo = .now; q.girou = true; segura?.cancel(); dedo = q; Ipod.eu.gira(n, q.vel)
        } else { dedo = q }
    }
    private func solta() {
        segura?.cancel(); guard let q = dedo else { return }; dedo = nil; if q.girou || q.segurou { return }; let e = Ipod.eu
        switch q.onde { case .centro: e.centro(); case .cima: e.menu(); case .baixo: e.tocaPausa(); case .dir: e.proxima(); case .esq: e.volta() }
    }
}
