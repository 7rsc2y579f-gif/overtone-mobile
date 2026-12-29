import Foundation
import Observation

/// Um livro da estante do servidor, que ainda não virou audiobook.
struct LivroCasa: Codable, Identifiable, Equatable, Sendable { let id, t, a, ext, capa: String, tam: Int; var arte: String { "sv:" + capa } }

/// Os livros de texto que a pessoa tem no servidor dela.
@MainActor @Observable final class Servidor {
    static let eu = Servidor()
    private(set) var l: [LivroCasa] = []
    private(set) var erro = ""
    /// O que está sendo trazido, e quanto já veio.
    private(set) var indo: String?
    private(set) var feito = 0.0
    @ObservationIgnored private var tarefa: URLSessionDownloadTask?
    @ObservationIgnored private var buscando = false
    private static var arq: URL { Pasta.dados.appendingPathComponent("servidor.json") }
    init() { if !Casa.demo, let b = try? Data(contentsOf: Self.arq), let v = try? JSONDecoder().decode([LivroCasa].self, from: b) { l = v } }

    /// Título e autor sem acento, espaço nem pontuação: é assim que dois livros são o mesmo.
    nonisolated static func liso(_ s: String) -> String { String(s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }) }
    nonisolated static func mesmo(_ t: String, _ a: String, _ u: String, _ b: String) -> Bool { let x = liso(a), y = liso(b); return liso(t) == liso(u) && !liso(t).isEmpty && (x == y || x.isEmpty || y.isEmpty) }
    /// Os que não estão na estante deste iPhone.
    var fora: [LivroCasa] { let e = Livros.eu.l; return l.filter { x in !e.contains { Self.mesmo($0.t, $0.a, x.t, x.a) } } }

    func busca() async {
        if Casa.demo || Casa.endereco.isEmpty || buscando { return }; buscando = true; defer { buscando = false }
        do {
            let b = try await Casa.fora("/api/estado", espera: 30); guard let o = try JSONSerialization.jsonObject(with: b) as? [String: Any] else { return }; erro = ""
            func s(_ v: Any?) -> String { v as? String ?? (v as? NSNumber)?.stringValue ?? "" }; var r: [LivroCasa] = [], ja = Set<String>()
            for v in (o["estante"] as? [[String: Any]] ?? []) + (o["itens"] as? [[String: Any]] ?? []) {
                let e = s(v["ext"]).lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")), i = s(v["id"]), t = s(v["titulo"]); if i.isEmpty || t.isEmpty || !["epub", "pdf", "txt"].contains(e) { continue }
                if !ja.insert(Self.liso(t) + "/" + Self.liso(s(v["autor"]))).inserted { continue }
                r.append(LivroCasa(id: i, t: t, a: s(v["autor"]), ext: e, capa: s(v["capa"]), tam: (v["tamanho"] as? NSNumber)?.intValue ?? 0))
            }
            l = r.sorted { $0.t.localizedStandardCompare($1.t) == .orderedAscending }; if let b = try? JSONEncoder().encode(l) { try? b.write(to: Self.arq, options: .atomic) }
        } catch { erro = Casa.motivo(error) }
    }
    /// Traz o arquivo e abre pra conferir.
    func abre(_ x: LivroCasa) {
        if indo == x.id { deixa(); return }; deixa(); if Casa.demo { return }
        guard let q = x.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_."))), let u = Casa.inteiro("/api/livro/\(q)/arquivo") else { return }
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("doServidor", isDirectory: true); try? FileManager.default.removeItem(at: d); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let pra = d.appendingPathComponent("livro.\(x.ext)")
        let t = Casa.sessao.downloadTask(with: URLRequest(url: u, timeoutInterval: 120)) { f, r, e in
            let c = (r as? HTTPURLResponse)?.statusCode ?? 0, veio = c == 200 && f.map { (try? FileManager.default.moveItem(at: $0, to: pra)) != nil } == true
            DispatchQueue.main.async { MainActor.assumeIsolated { Servidor.eu.chegou(x, veio ? pra : nil, c, e) } }
        }
        indo = x.id; feito = 0; tarefa = t; t.resume()
        Task { while tarefa === t { try? await Task.sleep(for: .milliseconds(200)); if tarefa === t { feito = t.countOfBytesExpectedToReceive > 0 ? t.progress.fractionCompleted : x.tam > 0 ? min(0.98, Double(t.countOfBytesReceived) / Double(x.tam)) : 0 } } }
    }
    func deixa() { tarefa?.cancel(); tarefa = nil; indo = nil; feito = 0 }
    private func chegou(_ x: LivroCasa, _ u: URL?, _ c: Int, _ e: Error?) {
        if indo != x.id { return }; tarefa = nil
        if let u { feito = 1; Livros.eu.le(u, nome: (x.t, x.a)); Task { while Livros.eu.lendo != nil { try? await Task.sleep(for: .milliseconds(120)) }; if indo == x.id { indo = nil; feito = 0 } }; return }
        indo = nil; feito = 0; if (e as? URLError)?.code == .cancelled { return }
        Recado.eu.diz(e.map(Casa.motivo) ?? (c == 404 ? tr("The server lists this book, but its file is gone.", "O servidor lista esse livro, mas o arquivo não está mais lá.") : tr("The server answered \(c).", "O servidor respondeu \(c).")))
    }
    func esquece() { deixa(); l = []; try? FileManager.default.removeItem(at: Self.arq) }
    func finge() {
        let n = [("Winter Harbor", "I. Sokolova"), ("The Glass Orchard", "P. Lermov"), ("Letters from the North", "A. Zaitsev"), ("A Quiet Estate", "V. Morozov"), ("The Iron Samovar", "D. Belov"), ("Seven Roads", "E. Volkov"), ("The Miller's Daughter", "N. Orlova"), ("Snow on the Steppe", "G. Antonov"), ("The Last Troika", "M. Rudin"), ("House by the Birches", "I. Sokolova"), ("Smoke and Tea", "P. Lermov")]
        l = n.enumerated().map { LivroCasa(id: "s\($0)", t: $1.0, a: $1.1, ext: "epub", capa: $0 == 4 ? "" : "s\($0).jpg", tam: 900_000 + $0 * 340_000) }; indo = "s2"; feito = 0.6
    }
}
