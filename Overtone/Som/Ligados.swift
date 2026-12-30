import SwiftUI

struct Aparelho: Identifiable, Equatable {
    let ap, nome, tipo, saida: String, vivo: Bool; let id_: String; var i: Int, s, d: Double, toca: Bool, vol: Double, rep, fv: Int; var em = Date.now
    var id: String { id_ }   // (a música que está nele)
    var titulo: String { tipo == "iphone" ? "iPhone" : nome.isEmpty ? "PC" : nome }
    init?(_ o: [String: Any]) {
        guard let ap = o["ap"] as? String else { return nil }; let n = { (k: String) in (o[k] as? NSNumber)?.doubleValue ?? 0 }
        self.ap = ap; nome = o["nome"] as? String ?? ""; tipo = o["tipo"] as? String ?? "pc"; saida = o["saida"] as? String ?? ""; vivo = o["vivo"] as? Bool ?? false; id_ = o["id"] as? String ?? ""
        i = Int(n("i")); s = n("s"); d = n("d"); toca = o["toca"] as? Bool ?? false; vol = n("vol"); rep = Int(n("rep")); fv = Int(n("fv"))
    }
}

/// O iPhone e o PC: um vê o que o outro toca e manda nele. A conversa passa só pelo servidor da pessoa.
@MainActor @Observable final class Ligados {
    static let eu = Ligados()
    private(set) var outros: [Aparelho] = []
    @ObservationIgnored let ap: String = { if let s = UserDefaults.standard.string(forKey: "ap") { return s }; let s = "ios-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(16).lowercased(); UserDefaults.standard.set(s, forKey: "ap"); return s }()
    @ObservationIgnored private var espera: Task<Void, Never>?
    @ObservationIgnored private var conversa: Task<Void, Never>?
    @ObservationIgnored private var vi = ""
    @ObservationIgnored private var contada = -1
    @ObservationIgnored private var evita = Date.distantPast
    private var cartao: [String: Any] { ["ap": ap, "nome": "iPhone", "tipo": "iphone"] }

    func conta() {
        Amigos.eu.conta(); if !Casa.pronta || Casa.demo { return }; espera?.cancel()
        espera = Task {
            try? await Task.sleep(for: .milliseconds(220)); if Task.isCancelled { return }
            let t = Tocador.eu; if t.fila.isEmpty { return }; var c = cartao; c["saida"] = t.saida; let x = t.fila.indices.contains(t.i) && !t.fila[t.i].deAmigo ? t.fila[t.i] : nil
            // música de amigo não existe pros meus outros aparelhos: eles veem só as minhas
            let minhas = t.fila.prefix(max(0, t.i)).filter { !$0.deAmigo }.count
            c["e"] = ["id": x?.id ?? "", "i": minhas, "s": t.longe == nil ? Relogio.eu.seg : 0, "d": t.longe == nil ? Relogio.eu.dur : x?.s ?? 0, "toca": t.tocando && x != nil, "vol": Volume.eu.v, "rep": t.repete, "alt": t.misturado] as [String: Any]
            let v = t.filaV; if v != contada { c["fila"] = t.fila.filter { !$0.deAmigo }.map(\.id) }
            if (try? await Casa.pede("/junto", c)) != nil { contada = v }
        }
    }
    /// Fica com um pedido aberto: o servidor só responde quando algo muda.
    func liga() {
        if conversa != nil || !Casa.pronta || Casa.demo { return }
        conversa = Task {
            var falhas = 0
            while !Task.isCancelled {
                var c = cartao; c["vi"] = vi; c["espera"] = true
                guard let o = try? await Casa.json("/junto", c, espera: 45) else {
                    if Task.isCancelled { break }; falhas += 1; vi = ""; contada = -1; if falhas == 2 { outros = []; if Tocador.eu.longe != nil { Tocador.eu.voltaPraCa() } }
                    try? await Task.sleep(for: .seconds(min(60, 5 * falhas))); continue
                }
                if falhas > 0 { falhas = 0; conta() }
                let v = o["v"] as? String ?? ""; if v != vi { vi = v; outros = (o["l"] as? [[String: Any]] ?? []).compactMap(Aparelho.init); await olha() }
                for m in o["manda"] as? [[String: Any]] ?? [] { Tocador.eu.obedece(m["o"] as? String ?? "", m["v"]) }
            }
        }
    }
    /// No modo iPod ninguém fica de conversa com o servidor.
    func descansa() { conversa?.cancel(); conversa = nil; outros = []; if Tocador.eu.longe != nil { Tocador.eu.voltaPraCa() } }
    func religa() { conversa?.cancel(); conversa = nil; vi = ""; liga(); conta() }

    /// Outro aparelho tocando, e este parado: mostra ele.
    private func olha() async {
        let t = Tocador.eu, d = t.longe != nil ? outros.first { $0.ap == t.longe!.ap && $0.vivo } : t.tocando || Date.now < evita ? nil : outros.first { $0.vivo && $0.toca && !$0.id.isEmpty }
        guard let d else { if t.longe != nil { t.voltaPraCa() }; return }
        if t.longe?.ap == d.ap, t.longe?.fv == d.fv { t.mostraLonge(d, nil); return }
        t.mostraLonge(d, nil); if let f = await fila(d), t.longe?.ap == d.ap { t.mostraLonge(t.longe!, f.0) }
    }
    private func fila(_ d: Aparelho) async -> ([Musica], Double)? {
        guard let o = try? await Casa.json("/junto?ap=" + d.ap), let l = o["l"] as? [String] else { return nil }
        return (l.map { Acervo.eu.porId[$0] ?? .sumida($0) }, (o["s"] as? NSNumber)?.doubleValue ?? d.s)
    }
    func manda(_ o: String, _ v: Any?, _ d: Aparelho) { Task { do { try await pede(o, v, d) } catch { Recado.eu.diz(Casa.motivo(error)) } } }
    private func pede(_ o: String, _ v: Any?, _ d: Aparelho) async throws { var c: [String: Any] = ["para": d.ap, "o": o]; if let v { c["v"] = v }; _ = try await Casa.pede("/manda", c) }

    /// O PC que está ligado agora, se tiver um.
    var pc: Aparelho? { outros.first { $0.vivo && $0.tipo != "iphone" } }
    /// A capa puxada pra cima: a música continua no PC, no mesmo segundo.
    func joga(_ d: Aparelho) async { let s = Relogio.eu.seg; UIImpactFeedbackGenerator(style: .medium).impactOccurred(); if await leva(pra: d) { Recado.eu.diz(tr("Playing on \(d.titulo) from \(relogio(s))", "Tocando no \(d.titulo), em \(relogio(s))")) } }
    /// Passa a música, a fila e o segundo pra este iPhone.
    func trazPraCa(_ d: Aparelho) async {
        evita = Date.now.addingTimeInterval(8); let t = Tocador.eu
        guard let (l, s) = await fila(d) else { Recado.eu.diz(tr("That device didn't answer.", "Esse aparelho não respondeu.")); return }
        if d.vivo { try? await pede("pausa", nil, d) }; if t.longe != nil { t.voltaPraCa() }
        let f = l.filter { !$0.t.isEmpty }, n = f.firstIndex { $0.id == d.id } ?? 0; t.toca(f, n, s: s)
    }
    /// Passa a que toca aqui (ou em outro aparelho) pra este.
    @discardableResult func leva(pra d: Aparelho) async -> Bool {
        let t = Tocador.eu, f = t.mostra, n = t.lugar, s = Relogio.eu.seg, de = t.longe; if f.isEmpty { Recado.eu.diz(tr("Pick a song first", "Escolha uma música primeiro")); return false }; if de?.ap == d.ap { return false }
        do { try await pede("fila", ["l": f.map(\.id), "i": n, "s": s, "toca": true] as [String: Any], d); evita = .distantPast; if let de { try? await pede("pausa", nil, de) } else { t.pausaAqui() }; return true } catch { Recado.eu.diz(Casa.motivo(error)); return false }
    }
}
