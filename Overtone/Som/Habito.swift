import Foundation
import Observation

/// O que sai do jeito de ouvir: a música que enjoou descansa um tempo, e a que tem o começo sempre pulado passa a começar dali.
@MainActor @Observable final class Habito {
    static let eu = Habito()
    struct Pausa: Codable, Sendable { var n = 1, ate = 0.0 }
    private struct Tudo: Codable { var ult: [String: String] = [:], pausa: [String: Pausa] = [:], intro: [String: [Double]] = [:], ini: [String: Double] = [:] }
    private var g = Tudo()
    @ObservationIgnored private let arq = Pasta.dados.appendingPathComponent("habito.json")
    init() { if !Casa.demo, let b = try? Data(contentsOf: arq), let v = try? JSONDecoder().decode(Tudo.self, from: b) { g = v } }
    private func guarda() { if !Casa.demo, let b = try? JSONEncoder().encode(g) { try? b.write(to: arq, options: .atomic) } }

    // MARK: descanso
    static var ligado: Bool { UserDefaults.standard.object(forKey: "descanso") as? Bool ?? true }
    func descansa(_ id: String) -> Bool { Self.ligado && (g.pausa[id]?.ate ?? 0) > Date.now.timeIntervalSince1970 }
    func ate(_ id: String) -> Date { Date(timeIntervalSince1970: g.pausa[id]?.ate ?? 0) }
    /// Quem está descansando, começando por quem volta primeiro.
    var dormindo: [String] { let ja = Date.now.timeIntervalSince1970; return g.pausa.filter { $0.value.ate > ja }.sorted { $0.value.ate < $1.value.ate }.map(\.key) }
    /// Tira as que descansam, sem nunca deixar a lista vazia.
    func semCansadas(_ l: [Musica]) -> [Musica] { let r = l.filter { !descansa($0.id) }; return r.isEmpty ? l : r }
    func descansar(_ x: Musica) {
        let antes = g.pausa[x.id], n = (antes?.n ?? 0) + 1, sem = 3 * min(4, n); g.pausa[x.id] = Pausa(n: n, ate: Date.now.timeIntervalSince1970 + Double(sem) * 604_800); g.ult[x.id] = nil; guarda()
        Recado.eu.diz(tr("\(x.t) rests from shuffle for \(sem) weeks", "\(x.t) descansa do aleatório por \(sem) semanas"), tr("Undo", "Desfazer")) { self.g.pausa[x.id] = antes; self.guarda() }
    }
    func acorda(_ id: String) { g.pausa[id]?.ate = 0; guarda() }

    /// Uma música terminou, ou a pessoa passou pra frente. Três das últimas quatro vezes puladas: ela enjoou.
    func saiu(_ x: Musica, ouviu s: Double, pulou: Bool) {
        let a = Acervo.eu; if Casa.demo || !Self.ligado || x.deAmigo || x.s < 60 || !(a.favoritas.contains(x.id) || (a.vezes[x.id] ?? 0) >= 6) { return }
        let foi = pulou && s < x.s * 0.33; if !foi && s < x.s * 0.5 { return }
        var u = (g.ult[x.id] ?? "") + (foi ? "1" : "0"); if u.count > 4 { u.removeFirst() }
        if foi, u.filter({ $0 == "1" }).count >= 3, !descansa(x.id) { descansar(x); return }
        g.ult[x.id] = u.contains("1") ? u : nil; guarda()
    }

    // MARK: o começo
    func comeco(_ id: String) -> Double { g.ini[id] ?? 0 }
    func comeca(_ x: Musica, em s: Double) { g.ini[x.id] = s > 0 ? s.rounded() : nil; g.intro[x.id] = nil; guarda(); Recado.eu.diz(s > 0 ? tr("It starts at \(relogio(s)) from now on", "Ela começa em \(relogio(s)) daqui pra frente") : tr("It starts from the beginning again", "Ela volta a começar do início")) }
    /// Pulou o começo três vezes pro mesmo ponto: oferece começar dali.
    func pulou(_ x: Musica, de a: Double, pra s: Double) {
        if Casa.demo || x.deAmigo || comeco(x.id) > 0 || a > 20 || s < 5 || s > 120 || s - a < 4 || s > x.s * 0.5 { return }
        var v = g.intro[x.id] ?? []; if v.first == -1 { return }; v = Array((v + [s.rounded()]).suffix(5)); g.intro[x.id] = v
        if g.intro.count > 400, let k = g.intro.keys.first(where: { $0 != x.id }) { g.intro[k] = nil }; guarda()
        let u = v.suffix(3); guard u.count == 3, let m = u.min(), let n = u.max(), n - m <= 9 else { return }
        g.intro[x.id] = [-1]; guarda()   // (pergunta uma vez só)
        Recado.eu.diz(tr("You always skip the start of \(x.t)", "Você sempre pula o começo de \(x.t)"), tr("Start at \(relogio(m))", "Começar em \(relogio(m))")) { self.comeca(x, em: m) }
    }
    func esquece() { g = Tudo(); try? FileManager.default.removeItem(at: arq) }
    func finge(_ l: [Musica]) { for (i, x) in l.enumerated() { g.pausa[x.id] = Pausa(n: 1, ate: Date.now.timeIntervalSince1970 + Double(4 + i * 5) * 86400) } }
}
