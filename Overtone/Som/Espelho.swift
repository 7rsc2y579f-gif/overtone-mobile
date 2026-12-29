import Foundation
import UIKit

/// Os audiobooks iguais em todos os aparelhos da pessoa: o lugar onde parou e o que já foi gravado, pelo servidor dela.
@MainActor final class Espelho {
    static let eu = Espelho()
    /// O que o servidor tem de um livro.
    private struct La { var pos = 0.0, mm = 0.0, quando = 0.0, capa = false, gr: [Int: Gravado] = [:], ce: Set<Int> = [] }
    private var la: [String: La] = [:]
    private var casa = "", marca = ""
    private var visto = Date.distantPast
    private var falhas: [String: Int] = [:]
    private var olhando: Task<Bool, Never>?
    private var laco: Task<Void, Never>?
    private var cochilo: Task<Void, Never>?
    private var chama = false
    private var pendentes: [String] { get { UserDefaults.standard.stringArray(forKey: "livrosFora") ?? [] } set { UserDefaults.standard.set(newValue, forKey: "livrosFora") } }

    /// O servidor já tem alguma parte desse livro gravada.
    func gravado(_ q: String) -> Bool { !(la[q]?.gr.isEmpty ?? true) }
    /// Ninguém começou esse livro em aparelho nenhum: nada gravado, nada ouvido, nada marcado.
    func vazio(_ m: LivroMeu) -> Bool { m.gr.isEmpty && !gravado(m.id) && m.ouvidas == 0 && m.marcas.isEmpty && Livros.eu.adianta?.id != m.id && !(Livros.eu.ligado && Livros.eu.id == m.id) }
    /// O mesmo livro posto duas vezes: fica o que tem alguma coisa, e o vazio sai.
    private func juntaIguais() {
        let l = Livros.eu.l.filter { !$0.pronto }.sorted { $0.id < $1.id }; var fora = Set<String>()
        for (i, x) in l.enumerated() where !fora.contains(x.id) { for y in l.dropFirst(i + 1) where !fora.contains(y.id) && Servidor.mesmo(x.t, x.a, y.t, y.a) { if vazio(y) { fora.insert(y.id) } else if vazio(x) { fora.insert(x.id); break } } }
        for q in fora { Livros.eu.apaga(q) }
    }
    /// Faz tempo que não pergunta: vale perguntar antes de continuar um livro.
    var velho: Bool { !Casa.demo && !Casa.endereco.isEmpty && Rede.eu.temRede && Date.now.timeIntervalSince(visto) > 12 }
    func comeca() {
        if Casa.demo || laco != nil { return }
        laco = Task { while !Task.isCancelled { chama = false; await volta(); if chama { continue }; let c = Task<Void, Never> { _ = try? await Task.sleep(for: .seconds(20)) }; cochilo = c; await c.value } }
    }
    /// Alguma coisa mudou aqui: conta logo, sem esperar a próxima volta.
    func conta() { chama = true; cochilo?.cancel() }
    /// Pergunta o que mudou, mas não segura a pessoa por mais que `s`.
    func corre(_ s: Double) async { let ini = Date.now; Task { _ = await olha() }; repeat { try? await Task.sleep(for: .milliseconds(40)) } while olhando != nil && Date.now.timeIntervalSince(ini) < s }
    /// A pessoa tirou da estante aqui: sai dos outros aparelhos também.
    func saiu(_ q: String) { if Casa.demo { return }; pendentes.append(q); la[q] = nil; conta() }

    #if DEBUG
    /// Pra prova: como se este iPhone fosse outro aparelho.
    func esquece() { marca = ""; la = [:]; conta() }
    #endif

    // MARK: ouvir o servidor
    private func olha() async -> Bool { if let o = olhando { return await o.value }; let t = Task { await olhaJa() }; olhando = t; let r = await t.value; olhando = nil; return r }
    private func olhaJa() async -> Bool {
        let c = Casa.endereco; if Casa.demo || c.isEmpty { return false }; if c != casa { casa = c; marca = ""; la = [:]; falhas = [:] }
        guard let v = try? await Casa.json("/livros/estante?marca=\(marca)", espera: 12), let m = v["marca"] as? String else { return false }; visto = .now; if v["igual"] as? Bool == true { return true }
        for (q, t) in v["fora"] as? [String: Any] ?? [:] { if let x = Livros.eu.meta(q), max(x.lu, x.mm, x.quando) <= Self.num(t) { Livros.eu.tira(q) } }
        let fora = Set(pendentes); var novo: [String: La] = [:], inteiro = true
        for d in v["l"] as? [[String: Any]] ?? [] {
            guard let q = d["id"] as? String, !q.isEmpty, q.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }), !fora.contains(q) else { continue }; novo[q] = Self.la(d)
            if Livros.eu.meta(q) != nil { Livros.eu.acerta(q, d) } else if !(await trazLivro(q, d)) { inteiro = false }
        }
        la = novo; marca = inteiro ? m : ""; if inteiro { juntaIguais() }; return true
    }
    static func num(_ x: Any?) -> Double { (x as? NSNumber)?.doubleValue ?? 0 }
    private static func la(_ d: [String: Any]) -> La {
        var o = La(pos: num(d["pos"]), mm: num(d["mm"]), quando: num(d["quando"]), capa: d["capa"] as? Bool ?? false); o.ce = Set((d["ce"] as? [Any] ?? []).map { Int(num($0)) })
        for (k, g) in d["gr"] as? [String: [String: Any]] ?? [:] { if let n = Int(k) { o.gr[n] = Gravado(dur: num(g["dur"]), m: Int(num(g["m"])), ini: (g["ini"] as? [Any] ?? []).map { num($0) }) } }; return o
    }
    private func arquivo(_ q: String, _ n: String) async -> Data? { try? await Casa.pede("/livros/estante/arquivo?id=\(q)&n=\(n)", espera: 90) }
    /// Um livro que só existia nos outros aparelhos.
    private func trazLivro(_ q: String, _ d: [String: Any]) async -> Bool {
        guard let b = await arquivo(q, "texto") else { return false }; guard let x = try? JSONDecoder().decode(TextoLivro.self, from: b), !x.fr.isEmpty, !x.tr.isEmpty else { return true }
        let p = Livros.pasta(q); try? FileManager.default.createDirectory(at: p, withIntermediateDirectories: true); guard (try? b.write(to: p.appendingPathComponent("texto.json"), options: .atomic)) != nil else { return false }
        var m = LivroMeu(id: q); func s(_ k: String) -> String { d[k] as? String ?? "" }; m.t = s("t"); m.a = s("a"); m.lang = s("lang"); m.som = s("som"); m.trecho = s("trecho"); m.quando = Self.num(d["quando"]); m.vel = [80, 100, 110, 125, 150, 175].contains(Int(Self.num(d["vel"]))) ? Int(Self.num(d["vel"])) : 100
        m.caps = (d["caps"] as? [[Any]] ?? []).compactMap { $0.count > 1 ? CapLivro(t: $0[0] as? String ?? "", fr: Int(Self.num($0[1]))) : nil }; m.pecas = (d["pecas"] as? [[Any]] ?? []).compactMap { $0.count > 2 ? Peca(i: Int(Self.num($0[0])), de: Self.num($0[1]), ate: Self.num($0[2])) : nil }
        m.ntr = x.tr.count; m.letras = x.fr.reduce(0) { $0 + $1.peso }; if m.caps.isEmpty { m.caps = [CapLivro(t: "", fr: 0)] }
        if d["capa"] as? Bool == true, let c = await arquivo(q, "capa"), UIImage(data: c) != nil { m.capa = (try? c.write(to: p.appendingPathComponent("capa.jpg"), options: .atomic)) != nil }
        if Livros.eu.meta(q) == nil { Livros.eu.poe(m) }; Livros.eu.acerta(q, d); return true
    }

    // MARK: contar pro servidor
    private func conto(_ m: LivroMeu) -> [String: Any] {
        ["id": m.id, "t": m.t, "a": m.a, "lang": m.lang, "capa": m.capa, "som": m.som, "ntr": m.ntr, "letras": m.letras, "caps": m.caps.map { [$0.t, $0.fr] as [Any] }, "pecas": m.pecas.map { [$0.i, $0.de, $0.ate] as [Any] }, "narra": m.narra, "fala": m.fala, "modelo": m.modelo, "tom": m.tom ?? 0, "mulher": m.mulher ?? false,
         "marcas": m.marcas.map { ["fr": $0.fr, "t": $0.t, "seg": $0.seg] as [String: Any] }, "fr": m.fr, "seg": m.seg, "ouvidas": m.ouvidas, "trecho": m.trecho, "vel": m.vel, "pos": Int(m.lu), "mm": Int(m.mm), "quando": Int(m.quando)]
    }
    private func poe(_ q: String, _ n: String, _ b: Data, _ g: String = "") async -> Bool {
        let e = g.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""; return (try? await Casa.sobe("/livros/estante/arquivo?id=\(q)&n=\(n)&g=\(e)", b)) != nil
    }
    private func volta() async {
        for q in pendentes { if (try? await Casa.json("/livros/estante/apaga", ["id": q])) != nil { pendentes.removeAll { $0 == q } } }
        guard await olha() else { return }
        for m in Livros.eu.l {
            if let a = la[m.id], a.pos >= floor(m.lu), a.mm >= floor(m.mm), a.quando >= floor(m.quando), a.capa || !m.capa { continue }
            guard let r = try? await Casa.json("/livros/estante", conto(m)) else { return }; if r["fora"] != nil { Livros.eu.tira(m.id); continue }
            for n in r["falta"] as? [String] ?? [] { if n == "capa", !m.capa { continue }; if let b = try? Data(contentsOf: Livros.pasta(m.id).appendingPathComponent(n == "texto" ? "texto.json" : "capa.jpg")), !(await poe(m.id, n, b)) { return } }
            var a = la[m.id] ?? La(); a.pos = max(a.pos, m.lu); a.mm = max(a.mm, m.mm); a.quando = max(a.quando, m.quando); a.capa = a.capa || m.capa; la[m.id] = a
        }
        // o som vai e vem um de cada vez, e só no Wi-Fi. Um pedido novo passa na frente
        while !chama, !Rede.eu.celular, let (q, n, sobe) = proximo() { if !(sobe ? await leva(q, n) : await traz(q, n)) { falhas["\(q)/\(n)", default: 0] += 1; return } }
    }
    /// Primeiro sobe o que custou pedido. Depois desce, do ponto onde a pessoa está em diante.
    private func proximo() -> (String, Int, Bool)? {
        let e = Livros.eu, l = e.l.filter { !$0.pronto }; func bom(_ q: String, _ n: Int) -> Bool { falhas["\(q)/\(n)", default: 0] < 4 }
        for m in l { if let a = la[m.id], let n = m.gr.keys.sorted().first(where: { a.gr[$0] == nil && bom(m.id, $0) }) { return (m.id, n, true) } }
        for m in l where !m.solto { guard let a = la[m.id], a.gr.keys.contains(where: { m.gr[$0] == nil }), let de = e.trechoDe(m.id) else { continue }; if let n = a.gr.keys.sorted().first(where: { $0 >= de && $0 < m.ntr && m.gr[$0] == nil && !(e.gravando?.id == m.id && e.gravando?.vez == $0) && bom(m.id, $0) }) { return (m.id, n, false) } }
        return nil
    }
    private func leva(_ q: String, _ n: Int) async -> Bool {
        guard let m = Livros.eu.meta(q), let g = m.gr[n] else { return true }; guard let b = try? Data(contentsOf: Livros.som(m, n)) else { return false }
        let ini = g.ini.map { String(format: "%.3f", $0) }.joined(separator: ","); if !(await poe(q, "\(n)", b, String(format: "{\"dur\":%.4f,\"m\":%d,\"ini\":[", g.dur, g.m) + ini + "]}")) { return false }; la[q]?.gr[n] = g
        if let a = la[q], !a.ce.contains(n), let c = try? Data(contentsOf: Livros.pasta(q).appendingPathComponent("\(n).cena.json")), await poe(q, "\(n).cena", c) { la[q]?.ce.insert(n) }; return true
    }
    private func traz(_ q: String, _ n: Int) async -> Bool {
        guard let g = la[q]?.gr[n] else { return false }; await cena(q, n); guard let b = await arquivo(q, "\(n)"), b.starts(with: Array("fLaC".utf8)) else { return false }
        guard let m = Livros.eu.meta(q), m.gr[n] == nil else { return true }; guard (try? b.write(to: Livros.pasta(q).appendingPathComponent("\(n).flac"), options: .atomic)) != nil else { return false }; Livros.eu.chegou(q, n, g); return true
    }
    /// Antes de gastar um pedido: se outro aparelho já gravou, traz de lá. `nil` quando ninguém gravou, `false` quando gravou e não veio agora.
    func busca(_ q: String, _ n: Int) async -> Bool? {
        if Casa.demo || Casa.endereco.isEmpty { return nil }; if Date.now.timeIntervalSince(visto) > 8 { await corre(6) }; guard la[q]?.gr[n] != nil else { return nil }; let k = "\(q)/\(n)"
        if await traz(q, n) { falhas[k] = nil; return true }; falhas[k, default: 0] += 1; return falhas[k, default: 0] > 2 ? nil : false
    }
    /// O que acontece no trecho, se outro aparelho já perguntou.
    func cena(_ q: String, _ n: Int) async {
        let u = Livros.pasta(q).appendingPathComponent("\(n).cena.json"); guard la[q]?.ce.contains(n) ?? false, !FileManager.default.fileExists(atPath: u.path), let b = await arquivo(q, "\(n).cena"), (try? JSONDecoder().decode(FolhaCena.self, from: b)) != nil else { return }; try? b.write(to: u, options: .atomic)
    }
}
