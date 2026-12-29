import Accelerate
import Foundation
import os

/// Os elementos da cena: o eco do lugar, o som de fundo e os sons curtos do livro. Tudo é feito por conta, sem gravação nenhuma, igual no PC.
struct Elemento: Identifiable { let id, en, pt: String; var nome: String { tr(en, pt) } }
enum Lugar {
    static let lugares: [Elemento] = [("rua", "Street", "Rua"), ("campo", "Open field", "Campo aberto"), ("floresta", "Forest", "Floresta"), ("quarto", "Bedroom", "Quarto"), ("sala", "Living room", "Sala"), ("corredor", "Hallway", "Corredor"), ("escada", "Stairwell", "Escada"), ("salao", "Hall", "Salão"), ("igreja", "Church", "Igreja"), ("porao", "Cellar", "Porão"), ("nenhum", "Nowhere", "Sem lugar")].map { Elemento(id: $0.0, en: $0.1, pt: $0.2) }
    static let fundos: [Elemento] = [("chuva", "Rain", "Chuva"), ("vento", "Wind", "Vento"), ("noite", "Crickets", "Grilos"), ("trem", "Train", "Trem")].map { Elemento(id: $0.0, en: $0.1, pt: $0.2) }
    static let sons: [Elemento] = [("batidas", "Knocks on the door", "Batidas na porta"), ("porta", "Door closing", "Porta fechando"), ("passos", "Footsteps", "Passos"), ("trovao", "Thunder", "Trovão"), ("sino", "Bell", "Sino")].map { Elemento(id: $0.0, en: $0.1, pt: $0.2) }
    static func tem(_ l: [Elemento], _ k: String) -> Bool { l.contains { $0.id == k } }
    static func nome(_ l: [Elemento], _ k: String) -> String { l.first { $0.id == k }?.nome ?? "" }
}

/// O que acontece num trecho, contado pelas frases dele.
struct FolhaCena: Codable, Sendable, Equatable {
    struct Onde: Codable, Sendable, Equatable { var i = 0, lugar = "nenhum", fundo = "", dentro = false }
    /// `p`: em que ponto da frase, de 0 a 1.
    struct Curto: Codable, Sendable, Equatable { var i = 0, p = 0.5, som = "", n = 1 }
    var cenas: [Onde] = [], sons: [Curto] = []
    /// Só fica o que existe aqui, e grilo só de noite no mato: nunca dentro de casa nem na rua.
    func limpa() -> FolhaCena {
        var o = FolhaCena()
        for var c in cenas {
            if !Lugar.tem(Lugar.lugares, c.lugar) { c.lugar = "nenhum" }
            if !Lugar.tem(Lugar.fundos, c.fundo) || c.fundo == "noite" && (c.dentro || !["campo", "floresta"].contains(c.lugar)) { c.fundo = "" }
            if let u = o.cenas.last, u.lugar == c.lugar, u.fundo == c.fundo, u.dentro == c.dentro { continue }
            o.cenas.append(c)
        }
        o.sons = sons.filter { Lugar.tem(Lugar.sons, $0.som) }; return o
    }
    func cena(_ i: Int) -> Onde? { cenas.last { $0.i <= i } }
}

/// O que a pessoa liga, desliga, aumenta e diminui. Vale na hora.
@MainActor @Observable final class Elementos {
    static let eu = Elementos()
    struct Um: Codable, Equatable { var on = true, v = 50.0 }
    var liga = true { didSet { aplica() } }
    private(set) var v: [String: Um] = [:]
    init() {
        if let b = UserDefaults.standard.data(forKey: "elementos"), let o = try? JSONDecoder().decode([String: Um].self, from: b) { v = o }
        liga = UserDefaults.standard.object(forKey: "elementosLiga") as? Bool ?? true; aplica()
    }
    func de(_ k: String) -> Um { v[k] ?? Um() }
    func muda(_ k: String, _ f: (inout Um) -> Void) { var u = de(k); f(&u); v[k] = u; aplica() }
    func volta() { v = [:]; liga = true }
    private func ganho(_ k: String) -> Float {
        let u = de(k); if !liga || !u.on { return 0 }; let x = min(100, max(0, u.v)) / 50
        return Float(k == "eco" ? min(1.5, pow(x, 0.9)) : pow(x, 1.6))
    }
    private func aplica() {
        Ganhos.poe([ganho("eco"), ganho("sons")] + Lugar.fundos.map { ganho($0.id) })
        UserDefaults.standard.set(liga, forKey: "elementosLiga"); if let b = try? JSONEncoder().encode(v) { UserDefaults.standard.set(b, forKey: "elementos") }
    }
}
/// Eco, sons curtos e cada fundo, já em ganho, pra quem toca ler sem passar pela tela.
enum Ganhos {
    private static let g = OSAllocatedUnfairLock(initialState: [Float](repeating: 1, count: 6))
    static func poe(_ v: [Float]) { g.withLock { $0 = v } }
    static func le(_ qual: Int) -> (Float, Float, Float) { g.withLock { ($0[0], $0[1], $0[2 + min(3, max(0, qual))]) } }
}

// MARK: os ingredientes
struct Dado {
    var s: UInt64
    init(_ base: UInt64, _ q: String, _ ini: UInt64) { s = base ^ q.utf8.reduce(ini) { $0 &* 131 &+ UInt64($1) } }
    init(_ n: UInt64) { s = n }
    mutating func u() -> Double { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Double(s >> 11) / 9007199254740992.0 }
    mutating func g() -> Double { let a = u(), b = u(); return (-2 * log(max(a, 1e-12))).squareRoot() * cos(2 * .pi * b) }
    mutating func e() -> Double { -log(max(u(), 1e-12)) }
    mutating func entre(_ a: Double, _ b: Double) -> Double { a + (b - a) * u() }
}
/// Um filtro de duas voltas, passa-alta ou passa-baixa.
struct Filtro {
    private var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0, z0 = 0.0, z1 = 0.0
    init(alta: Bool, _ f: Double, _ taxa: Double) {
        let w = 2 * Double.pi * min(taxa * 0.49, max(10, f)) / taxa, s = sin(w), c = cos(w), al = s / (2 * 0.7071), a0 = 1 + al
        if alta { b0 = (1 + c) / 2 / a0; b1 = -(1 + c) / a0; b2 = b0 } else { b0 = (1 - c) / 2 / a0; b1 = (1 - c) / a0; b2 = b0 }
        a1 = -2 * c / a0; a2 = (1 - al) / a0
    }
    @inline(__always) mutating func anda(_ x: Double) -> Double { let y = b0 * x + z0; z0 = b1 * x - a1 * y + z1; z1 = b2 * x - a2 * y; return y }
    mutating func passa(_ v: inout [Float]) { v.withUnsafeMutableBufferPointer { p in for i in 0..<p.count { p[i] = Float(anda(Double(p[i]))) } } }
}
/// Dois ouvidos.
struct Dois {
    var l: [Float], r: [Float]
    init(_ n: Int) { l = [Float](repeating: 0, count: n); r = l }
    static func chiado(_ d: inout Dado, _ n: Int) -> Dois { var o = Dois(n); for i in 0..<n { o.l[i] = Float(d.g()); o.r[i] = Float(d.g()) }; return o }
    var n: Int { l.count }
    mutating func passa(_ t: Double, _ f: [(Bool, Double)]) { for (alta, hz) in f { var a = Filtro(alta: alta, hz, t); a.passa(&l); var b = Filtro(alta: alta, hz, t); b.passa(&r) } }
    var forca: Float { max(1e-9, ((vDSP.sumOfSquares(l) + vDSP.sumOfSquares(r)) / Float(max(1, n * 2))).squareRoot()) }
    mutating func vezes(_ g: Float) { vDSP.multiply(g, l, result: &l); vDSP.multiply(g, r, result: &r) }
    mutating func nivela(_ alvo: Float) { vezes(alvo / forca) }
    mutating func poe(_ i: Int, _ v: Double, _ lado: Double) { let k = i % l.count; l[k] += Float(v * max(0, 1 - lado).squareRoot()); r[k] += Float(v * max(0, 1 + lado).squareRoot()) }
}

enum Sintese {
    /// Sobe e desce devagar, e volta ao começo sem emenda: só ondas que cabem inteiras.
    private static func vaivem(_ d: inout Dado) -> (Double) -> Double {
        var k: [(Double, Double)] = []; for _ in 0..<5 { k.append((d.entre(1, 5).rounded(), d.u() * 2 * .pi)) }; let l = k
        return { x in var s = 0.0; for (n, f) in l { s += sin(2 * .pi * n * x + f) }; return min(1, max(0, s / 5 + 0.5)) }
    }
    /// O som de fundo, uns vinte segundos que se repetem sem dar pra ouvir a emenda.
    static func fundo(_ q: String, _ dentro: Bool, _ taxa: Int) -> Dois {
        let t = Double(taxa), m = taxa, n = m * 21, volta = Double(n - m); var d = Dado(0x9E37_79B9, q, 7), r: Dois, db: Double
        switch q {
        case "chuva":
            r = .chiado(&d, n); r.passa(t, [(true, 500), (false, min(t * 0.45, 9000))]); r.nivela(1)
            var g = Dois(n); let dur = m / 160; var cai = [Double](); for k in 0..<dur { cai.append(exp(-Double(k) / (t * 0.00094))) }
            for _ in 0..<(n / m * 220) {
                let a = Int(d.u() * Double(n)), c = d.u() < 0.5, f = d.e() * 0.5
                for k in 0..<dur where a + k < n { let v = Float(d.g() * f * cai[k]); if c { g.l[a + k] += v } else { g.r[a + k] += v } }
            }
            g.nivela(0.9); vDSP.add(r.l, g.l, result: &r.l); vDSP.add(r.r, g.r, result: &r.r); db = -39
        case "vento":
            r = Dois(n)
            for (a, b, g) in [(120.0, 380.0, 1.0), (380.0, 800.0, 0.7), (800.0, 1700.0, 0.28)] {
                var x = Dois.chiado(&d, n); x.passa(t, [(true, a), (false, b), (false, b)]); x.nivela(1); let e = vaivem(&d), f = vaivem(&d); var ge = 0.0, gf = 0.0
                for i in 0..<n {
                    if i % 64 == 0 { let u = Double(i % (n - m)) / volta, k = e(u); ge = g * (0.12 + k * k); gf = g * (0.12 + k * f(u)) }
                    r.l[i] += x.l[i] * Float(ge); r.r[i] += x.r[i] * Float(gf)
                }
            }
            db = -36
        case "noite":
            r = .chiado(&d, n); r.passa(t, [(true, 200), (false, 1200)]); r.nivela(0.35); let dur = Int(0.022 * t)
            for (f, p, g, passo, pulos) in [(4150.0, -0.6, 1.0, 0.92, 3), (4480.0, 0.7, 0.55, 1.31, 4), (3700.0, 0.1, 0.3, 0.57, 2)] {
                var a = d.u() * passo
                while a < 21 {
                    if d.u() > 0.12 { for k in 0..<pulos { let i0 = Int((a + Double(k) * 0.034) * t); for j in 0..<dur where i0 + j < n { let s = sin(.pi * Double(j) / Double(dur)), w = sin(2 * .pi * f * Double(j) / t); r.poe(i0 + j, w * s * s * g * 2.4, p) } } }
                    a += passo * d.entre(0.94, 1.08)
                }
            }
            db = -45
        default:
            r = .chiado(&d, n); r.passa(t, [(true, 35), (false, 170)]); r.nivela(1); var c = Dois.chiado(&d, n); c.passa(t, [(true, 300), (false, 1500)]); c.nivela(1); var a = 0.0
            while a < 20.8 {
                for (e, g) in [(0.0, 1.0), (0.17, 0.75)] {
                    let i0 = Int((a + e) * t)
                    for k in 0..<Int(0.16 * t) where i0 + k < n { let u = Double(k) / t, v = exp(-u / 0.028) * g * 1.7, s = sin(2 * .pi * 88 * u) * 1.4, x = Double(c.l[i0 + k]); r.l[i0 + k] += Float((x + s) * v); r.r[i0 + k] += Float((x * 0.8 + s) * v) }
                }
                a += 1.25
            }
            db = -35
        }
        if dentro { r.nivela(1); r.passa(t, [(false, 900), (false, 1400)]) }
        // o fim se mistura com o começo
        let c = n - m; for i in 0..<m { let a = Float(i) / Float(m) * .pi / 2, s = sin(a), k = cos(a); r.l[i] = r.l[i] * s + r.l[c + i] * k; r.r[i] = r.r[i] * s + r.r[c + i] * k }
        r.l.removeLast(m); r.r.removeLast(m)
        // nenhum pingo ou estalo salta do resto
        let teto = r.forca * 6.5; for i in 0..<r.n { r.l[i] = teto * tanh(r.l[i] / teto); r.r[i] = teto * tanh(r.r[i] / teto) }
        r.nivela(Float(pow(10, db / 20))); return r
    }

    private static let sino: [(Double, Double, Double)] = [(0.5, 0.5, 4), (1, 1, 2.6), (1.19, 0.75, 2), (1.5, 0.5, 1.5), (2, 0.7, 1.2), (2.52, 0.35, 0.7), (3.01, 0.25, 0.45), (4.2, 0.18, 0.25)]
    /// Um som curto, com as vezes que se repete.
    static func som(_ q: String, _ vezes: Int, _ taxa: Int) -> Dois {
        let t = Double(taxa); var d = Dado(0xD1B5_4A32, q, 3); d.s ^= UInt64(max(0, vezes))
        let (dur, passo): (Double, Double) = q == "batidas" ? (0.5, 0.42) : q == "passos" ? (0.3, 0.56) : q == "trovao" ? (5, 0) : q == "sino" ? (4.5, 2.2) : (0.7, 0), n = passo == 0 ? 1 : min(8, max(1, vezes))
        var o = Dois(Int((dur + passo * Double(n - 1) + 0.1) * t)), r = Dois.chiado(&d, Int(dur * t)), r2 = r; r2.passa(t, [(false, 420)])
        switch q { case "passos": r.passa(t, [(true, 700), (false, 3200)]); case "trovao": r.passa(t, [(false, 300), (false, 420)]); r.nivela(1); default: r.passa(t, [(true, 1500)]) }
        var voltas: [(Double, Double, Double)] = []; if q == "trovao" { for i in 0..<7 { let a = d.entre(0, 2.4); voltas.append((i > 0 ? a : 0, d.entre(0.25, 0.9), d.entre(0.4, 1))) } }
        for k in 0..<n {
            let solto = q == "batidas" || q == "passos" ? d.entre(-0.05, 0.05) : 0, i0 = Int(Double(k) * passo * (1 + solto) * t), f = 1 + (passo > 0 ? d.entre(-0.14, 0.14) : 0), lado = q == "passos" ? (k % 2 == 0 ? -0.18 : 0.18) : 0
            for i in 0..<r.n where i0 + i < o.n {
                let u = Double(i) / t, w = 2 * Double.pi * u, a = Double(r.l[i]), b = Double(r2.l[i]); var v = 0.0
                switch q {
                case "batidas":
                    let g = sin(2 * .pi * (62 * u + 9 * exp(-u * 30))) * exp(-u * 11); v = 0.42 * f * (g + 0.25 * b * exp(-u * 26))
                case "porta":
                    let g = sin(2 * .pi * (66 * u + 5 * (1 - exp(-u * 26)))) * exp(-u * 10), tr = exp(-u * 160) + (u > 0.11 ? 0.8 * exp(-(u - 0.11) * 190) : 0); v = 0.4 * (g + 0.8 * b * exp(-u * 14) + 0.1 * a * tr)
                case "passos":
                    let g = 0.7 * sin(w * 92) * exp(-u * 38), p = exp(-u * 95) + (u > 0.09 ? 0.6 * exp(-(u - 0.09) * 120) : 0); v = 0.17 * f * (g + 0.9 * b * exp(-u * 30) + 0.34 * a * p)
                case "trovao":
                    var e = 0.0; for x in voltas where u >= x.0 { e += x.2 * (1 - exp(-(u - x.0) * 28)) * exp(-(u - x.0) / x.1) }; v = 0.13 * a * e
                default:
                    for (m, g, c) in sino { v += sin(w * 294 * m) * g * exp(-u / (c * 0.55)) }; v *= 0.075 * (1 - exp(-u * 900)) * min(1, (dur - u) * 4)
                }
                o.poe(i0 + i, v, lado)
            }
        }
        return o
    }

    /// O quanto do som de fora chega em cada lugar fechado.
    static func entra(_ l: String) -> Float { switch l { case "corredor", "salao", "igreja": 0.25; case "escada", "porao": 0.1; default: 0.6 } }
    struct Resposta { var som: Dois, abafa: Double?, direta: Float }
    /// Como o lugar responde: os primeiros ecos (segundo, dB, lado) e a cauda (duração, brilho, espera, entrada, dB).
    static func resposta(_ l: String, _ taxa: Int) -> Resposta? {
        typealias E = [(Double, Double, Double)]; let e: E, c: (Double, Double, Double, Double, Double); var lp: Double?, g: Float = 1
        switch l {
        case "rua": e = [(0.031, -21, -0.7), (0.058, -23, 0.8)]; c = (0.45, 0.5, 0.05, 0.004, -23)
        case "floresta": e = [(0.022, -23, -0.6), (0.047, -24, 0.7), (0.081, -27, -0.2)]; c = (0.7, 0.3, 0.03, 0.01, -25)
        case "campo": e = [(0.012, -26, 0.3)]; c = (0.3, 0.3, 0.02, 0.004, -32)
        case "quarto": e = [(0.005, -17, 0.5), (0.009, -19, -0.6)]; c = (0.24, 0.35, 0.008, 0.003, -20)
        case "sala": e = [(0.006, -15, -0.5), (0.011, -17, 0.6), (0.019, -20, -0.3)]; c = (0.42, 0.6, 0.012, 0.004, -16)
        case "corredor": e = [(0.007, -11, -0.9), (0.009, -11, 0.9), (0.016, -14, -0.9), (0.02, -14, 0.9), (0.043, -15, 0)]; c = (1.15, 0.75, 0.018, 0.004, -10.5); g = 0.95
        case "escada": e = [(0.009, -11, 0.8), (0.017, -13, -0.8), (0.029, -14, 0.4), (0.052, -15, -0.4)]; c = (2, 0.5, 0.024, 0.004, -7.5); lp = 6500; g = 0.86
        case "salao": e = [(0.019, -15, 0.7), (0.031, -16, -0.8), (0.047, -18, 0.2)]; c = (1.9, 0.65, 0.03, 0.012, -10); g = 0.92
        case "igreja": e = [(0.024, -16, -0.8), (0.037, -17, 0.8), (0.061, -18, 0)]; c = (4.2, 0.6, 0.045, 0.03, -6.5); g = 0.85
        case "porao": e = [(0.004, -8, -0.6), (0.006, -9, 0.6), (0.01, -10, -0.3), (0.015, -13, 0.3)]; c = (0.55, 0.18, 0.006, 0.004, -10); lp = 2600; g = 0.9
        default: return nil
        }
        let t = Double(taxa), rt = c.0, br = c.1, n = Int(t * rt * 1.3), p = Int(t * c.2); var d = Dado(0xA24B_AED4, l, 5), s = Dois(n)
        for (a, b, k) in [(120.0, 500.0, 1.12), (500.0, 2000.0, 1.0), (2000.0, 6000.0, 0.72), (6000.0, 11000.0, 0.45)] {
            let q = b <= 2000 ? 1 : b <= 6000 ? br : br * br; var r = Dois.chiado(&d, n); r.passa(t, [(true, a), (false, b)])
            let cai = exp(-6.91 / t / (rt * k)); var v = q; for i in 0..<n { s.l[i] += r.l[i] * Float(v); s.r[i] += r.r[i] * Float(v); v *= cai }
        }
        for i in 0..<n { let v = Float(1 - exp(-Double(i) / t / c.3)); s.l[i] *= v; s.r[i] *= v }
        let en = ((vDSP.sumOfSquares(s.l) + vDSP.sumOfSquares(s.r)) / 2).squareRoot(); s.vezes(Float(pow(10, c.4 / 20)) / max(en, 1e-9))
        var o = Dois(max(n + p, Int(0.24 * t))); for i in 0..<n { o.l[p + i] = s.l[i]; o.r[p + i] = s.r[i] }
        for (s, db, lado) in e { o.poe(Int(s * t), pow(10, db / 20), lado) }
        return Resposta(som: o, abafa: lp, direta: g)
    }
}

// MARK: a conta do eco, em pedaços
/// A resposta vai com a esquerda no real e a direita no imaginário: uma conta só dá os dois ouvidos.
final class Dobra {
    static let N = 4096
    private static let log = vDSP_Length(13), fft = vDSP_create_fftsetup(13, FFTRadix(kFFTRadix2))!
    private typealias Par = (re: [Float], im: [Float])
    private let h: [Par]; private var x: [Par?] = [], sl = [Float](repeating: 0, count: N), sr = [Float](repeating: 0, count: N)
    init(_ d: Dois) {
        var o: [Par] = []; let N = Self.N
        for a in stride(from: 0, to: d.n, by: N) { var p: Par = ([Float](repeating: 0, count: N * 2), [Float](repeating: 0, count: N * 2)); for i in 0..<min(N, d.n - a) { p.re[i] = d.l[a + i]; p.im[i] = d.r[a + i] }; Self.gira(&p, FFTDirection(kFFTDirection_Forward)); o.append(p) }
        h = o
    }
    private static func gira(_ p: inout Par, _ s: FFTDirection) { p.re.withUnsafeMutableBufferPointer { a in p.im.withUnsafeMutableBufferPointer { b in var z = DSPSplitComplex(realp: a.baseAddress!, imagp: b.baseAddress!); vDSP_fft_zip(fft, &z, 1, log, s) } } }
    var viva: Bool { x.contains { $0 != nil } }
    /// Um bloco de voz entra, o eco dele se soma na saída.
    func passo(_ v: [Float], _ o: inout Dois) {
        let N = Self.N; var a: Par?; if v.contains(where: { $0 != 0 }) { var p: Par = (v + [Float](repeating: 0, count: N), [Float](repeating: 0, count: N * 2)); Self.gira(&p, FFTDirection(kFFTDirection_Forward)); a = p }
        x.insert(a, at: 0); if x.count > h.count { x.removeLast() }
        if !viva { for i in 0..<N { o.l[i] += sl[i]; o.r[i] += sr[i]; sl[i] = 0; sr[i] = 0 }; return }
        var y: Par = ([Float](repeating: 0, count: N * 2), [Float](repeating: 0, count: N * 2))
        for (k, q) in x.enumerated() { guard let q else { continue }; Self.soma(q, h[k], &y) }
        Self.gira(&y, FFTDirection(kFFTDirection_Inverse)); let g = 1 / Float(N * 2)
        for i in 0..<N { o.l[i] += y.re[i] * g + sl[i]; o.r[i] += y.im[i] * g + sr[i]; sl[i] = y.re[N + i] * g; sr[i] = y.im[N + i] * g }
    }
    private static func soma(_ a: Par, _ b: Par, _ y: inout Par) {
        let n = a.re.count
        a.re.withUnsafeBufferPointer { ar in a.im.withUnsafeBufferPointer { ai in b.re.withUnsafeBufferPointer { br in b.im.withUnsafeBufferPointer { bi in y.re.withUnsafeMutableBufferPointer { yr in y.im.withUnsafeMutableBufferPointer { yi in
            for i in 0..<n { yr[i] += ar[i] * br[i] - ai[i] * bi[i]; yi[i] += ar[i] * bi[i] + ai[i] * br[i] }
        } } } } } }
    }
}

// MARK: a voz entra, as camadas saem
struct Camadas { var voz: [Float], eco: Dois, fundo: Dois, sons: Dois, qual: Int }
/// Segue os trechos um atrás do outro, sem cortar o eco nem o fundo na passagem. Só quem prepara o som mexe nele.
final class Cenario {
    private struct Virada { let em: Int, lugar: String, fundo: Int?, dentro: Bool }
    private struct Eco { let voz: Dobra, sons: Dobra; var abafa: Filtro?; let direta: Float }
    private let taxa: Int; private(set) var pos = 0
    private var viradas: [Virada] = [], toques: [(Int, String, Int)] = [], vivos: [(Int, Dois)] = [], ecos: [String: Eco] = [:]
    private(set) var lugar = "nenhum"; private var novo: (String, Float)?
    private var cama: (q: Int, dentro: Bool, som: Dois)?, cg: Float = 0, fase = 0, camas: [String: Dois] = [:]
    init(_ taxa: Int) { self.taxa = taxa }
    /// Um trecho que começa em `base`: `ini` diz onde cada frase começa, em segundos do que toca; `de`, o quanto dele já foi pulado.
    func poe(_ f: FolhaCena, base: Int, ini: [Double], dur: Double) {
        let t = Double(taxa), em = { (i: Int) -> Double in i < ini.count ? ini[i] : dur }
        for (k, c) in f.cenas.enumerated() { let q = base + (k == 0 ? 0 : Int(max(0, em(c.i) - 0.25) * t)); viradas.append(Virada(em: q, lugar: c.lugar, fundo: Lugar.fundos.firstIndex { $0.id == c.fundo }, dentro: c.dentro)) }
        for s in f.sons { let a = em(s.i), b = em(s.i + 1), q = base + Int((a + (b - a) * min(1, max(0, s.p))) * t); if q + Int(0.05 * t) >= pos { toques.append((q, s.som, s.n)) } }
        viradas.sort { $0.em < $1.em }; toques.sort { $0.0 < $1.0 }
        if let k = viradas.lastIndex(where: { $0.em <= pos }), k > 0 { viradas.removeFirst(k) }
        if pos == 0, let v = agora(0) { lugar = v.lugar }
    }
    private func agora(_ p: Int) -> Virada? { viradas.last { $0.em <= p } }
    private func abre(_ l: String) { if ecos[l] == nil, let r = Sintese.resposta(l, taxa) { ecos[l] = Eco(voz: Dobra(r.som), sons: Dobra(r.som), abafa: r.abafa.map { Filtro(alta: false, $0, Double(taxa)) }, direta: r.direta) } }
    private func somDe(_ q: Int, _ d: Bool) -> Dois { let k = "\(q)\(d)"; if let s = camas[k] { return s }; if camas.count > 2 { camas = [:] }; let s = Sintese.fundo(Lugar.fundos[q].id, d, taxa); camas[k] = s; return s }
    func passo(_ x: [Float]) -> Camadas {
        let N = Dobra.N, t = Float(taxa), v = agora(pos + N / 2), quer = v?.lugar ?? "nenhum", fim = pos + N
        if novo == nil, quer != lugar { novo = (quer, 0) }; let de = lugar, para = novo; abre(de); if let para { abre(para.0) }
        var eco = Dois(N), sons = Dois(N)
        while let s = toques.first, s.0 < fim { toques.removeFirst(); if vivos.count < 6 { vivos.append((s.0, Sintese.som(s.1, s.2, taxa))) } }
        for (a, s) in vivos { for i in min(N, max(0, a - pos))..<N { let k = pos + i - a; if k >= s.n { break }; if k >= 0 { sons.l[i] += s.l[k]; sons.r[i] += s.r[k] } } }
        vivos.removeAll { $0.0 + $0.1.n <= fim }; var mono = [Float](repeating: 0, count: N); for i in 0..<N { mono[i] = (sons.l[i] + sons.r[i]) * 0.45 }
        // a troca de lugar é uma passagem de um pro outro; o eco do antigo termina de morrer sozinho
        let passo = 1 / (0.12 * t), k0 = para?.1 ?? 0, troca = para != nil
        for nome in Array(ecos.keys) {
            guard var e = ecos[nome] else { continue }; let sai = nome == de, vem = para?.0 == nome; var y = [Float](repeating: 0, count: N), ys = y
            if sai || vem { for i in 0..<N { let p: Float = troca ? min(1, k0 + Float(i) * passo) : 0, w = sai ? 1 - p : p; y[i] = x[i] * w; ys[i] = mono[i] * w } }
            e.voz.passo(y, &eco); e.sons.passo(ys, &sons)
            // o que o lugar tira da voz vai junto do eco: sem ele, a voz é a original
            if e.abafa != nil || e.direta != 1 { for i in 0..<N { let v = y[i]; var d = v; if e.abafa != nil { d = 0.35 * v + 0.65 * Float(e.abafa!.anda(Double(v))) }; d *= e.direta; eco.l[i] += d - v; eco.r[i] += d - v } }
            ecos[nome] = e
        }
        if let para { let k = k0 + Float(N) * passo; if k >= 1 { lugar = para.0; novo = nil } else { novo = (para.0, k) } }
        if ecos.count > 4 { let b = novo?.0; ecos = ecos.filter { $0.key == lugar || $0.key == b || $0.value.voz.viva } }
        // o fundo: sai um, entra o outro
        let certo0 = cama?.q == v?.fundo && (cama == nil || cama!.dentro == v!.dentro); if !certo0, cg <= 0 { if let q = v?.fundo { cama = (q, v!.dentro, somDe(q, v!.dentro)) } else { cama = nil } }
        let certo = cama?.q == v?.fundo && (cama == nil || cama!.dentro == v!.dentro), alvo: Float = !certo || v?.fundo == nil ? 0 : v!.dentro ? Sintese.entra(quer) : 1; var f = Dois(N)
        if let c = cama { let n = c.som.n, sobe = 1 / (1.4 * t), desce = 1 / (0.9 * t); for i in 0..<N { cg = cg < alvo ? min(alvo, cg + sobe) : max(alvo, cg - desce); let k = (fase + i) % n; f.l[i] = c.som.l[k] * cg; f.r[i] = c.som.r[k] * cg }; fase = (fase + N) % n }
        pos = fim; return Camadas(voz: x, eco: eco, fundo: f, sons: sons, qual: cama?.q ?? 0)
    }
}
