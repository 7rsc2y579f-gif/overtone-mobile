import Foundation
import JavaScriptCore

/// As regras que juntam os artistas, montam os álbuns e sorteiam os mixes são as mesmas do app do PC: rodam aqui dentro, sem rede.
final class Cerebro: @unchecked Sendable {
    static let eu = Cerebro()
    private let fila = DispatchQueue(label: "cerebro", qos: .userInitiated)
    private var js: JSContext?, lingua = ""

    private func contexto() throws -> JSContext {
        let l = Lingua.en ? "en" : "pt"
        if let js, lingua == l { return js }
        guard let c = JSContext(), let u = Bundle.main.url(forResource: "cerebro-\(l)", withExtension: "js"), let t = try? String(contentsOf: u, encoding: .utf8) else { throw Falha("cerebro") }
        c.exceptionHandler = { ctx, e in ctx?.exception = e }
        c.evaluateScript(t); if let e = c.exception { throw Falha(e.toString()) }
        js = c; lingua = l; return c
    }
    func cru(_ f: String, _ x: String) async throws -> Data {
        try await withCheckedThrowingContinuation { r in
            fila.async {
                do {
                    let c = try self.contexto(); c.exception = nil
                    let v = c.objectForKeyedSubscript("cerebro")?.invokeMethod(f, withArguments: [x])
                    if let e = c.exception { throw Falha("\(f): \(e.toString() ?? "")") }
                    guard let v, v.isString, let d = v.toString()?.data(using: .utf8) else { throw Falha(f) }
                    r.resume(returning: d)
                } catch { r.resume(throwing: error) }
            }
        }
    }
    func chama<T: Decodable & Sendable>(_ f: String, _ x: some Encodable, como: T.Type = T.self) async throws -> T {
        let e = String(decoding: try JSONEncoder().encode(x), as: UTF8.self)
        return try JSONDecoder().decode(T.self, from: try await cru(f, e))
    }
}
