import Foundation

/// O servidor da pessoa. O endereço é digitado no app e fica só neste iPhone.
enum Casa {
    static let demo = ProcessInfo.processInfo.arguments.contains("-demo")
    static var endereco: String { get { UserDefaults.standard.string(forKey: "casa") ?? "" } set { UserDefaults.standard.set(newValue, forKey: "casa") } }
    static var pronta: Bool { demo || !endereco.isEmpty }

    /// "minha-casa.exemplo:8443/" vira "https://minha-casa.exemplo:8443".
    static func arruma(_ t: String) -> String? {
        var s = t.trimmingCharacters(in: .whitespacesAndNewlines); if s.isEmpty { return nil }
        if !s.contains("://") { s = "https://" + s }
        guard var c = URLComponents(string: s), let h = c.host, !h.isEmpty, ["http", "https"].contains(c.scheme ?? "") else { return nil }
        c.path = ""; c.query = nil; c.fragment = nil; c.user = nil; c.password = nil; return c.string
    }
    static func url(_ caminho: String) -> URL? { endereco.isEmpty ? nil : URL(string: endereco + "/api/musica" + caminho) }

    static let sessao: URLSession = { let c = URLSessionConfiguration.default; c.requestCachePolicy = .reloadIgnoringLocalCacheData; c.urlCache = nil; c.httpMaximumConnectionsPerHost = 8; c.waitsForConnectivity = false; return URLSession(configuration: c) }()

    static func pede(_ caminho: String, _ corpo: [String: Any]? = nil, espera: TimeInterval = 20) async throws -> Data {
        if demo { throw Falha("demo") }
        guard let u = url(caminho) else { throw Falha(tr("Type your server's address first.", "Digite antes o endereço do servidor.")) }
        var r = URLRequest(url: u, timeoutInterval: espera)
        if let corpo { r.httpMethod = "POST"; r.httpBody = try JSONSerialization.data(withJSONObject: corpo); r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.setValue("1", forHTTPHeaderField: "X-Correio") }
        let (d, q) = try await sessao.data(for: r)
        let c = (q as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(c) else {
            let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
            throw Falha(o?["erro"] as? String ?? tr("The server answered \(c).", "O servidor respondeu \(c)."))
        }
        return d
    }
    static func json(_ caminho: String, _ corpo: [String: Any]? = nil, espera: TimeInterval = 20) async throws -> [String: Any] {
        guard let o = try JSONSerialization.jsonObject(with: try await pede(caminho, corpo, espera: espera)) as? [String: Any] else { throw Falha(tr("I didn't understand the server's answer.", "Não entendi a resposta do servidor.")) }
        return o
    }
    /// O que é do servidor, mas não é música: os livros e as capas deles.
    static func inteiro(_ caminho: String) -> URL? { endereco.isEmpty ? nil : URL(string: endereco + caminho) }
    static func fora(_ caminho: String, espera: TimeInterval = 20) async throws -> Data {
        guard !demo, let u = inteiro(caminho) else { throw Falha("demo") }; let (d, q) = try await sessao.data(for: URLRequest(url: u, timeoutInterval: espera)), c = (q as? HTTPURLResponse)?.statusCode ?? 0
        if c != 200 { throw Falha(tr("The server answered \(c).", "O servidor respondeu \(c).")) }; return d
    }
    /// Manda um arquivo inteiro.
    static func sobe(_ caminho: String, _ b: Data) async throws {
        guard !demo, let u = url(caminho) else { throw Falha("demo") }; var r = URLRequest(url: u, timeoutInterval: 120); r.httpMethod = "POST"; r.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type"); r.setValue("1", forHTTPHeaderField: "X-Correio")
        let (_, q) = try await sessao.upload(for: r, from: b); guard (q as? HTTPURLResponse)?.statusCode == 200 else { throw Falha(tr("The server refused the file.", "O servidor recusou o arquivo.")) }
    }
    /// O motivo, dito de um jeito que dá pra resolver.
    static func motivo(_ e: Error) -> String {
        if let f = e as? Falha { return f.texto }
        switch (e as? URLError)?.code {
        case .notConnectedToInternet: return tr("No internet.", "Sem internet.")
        case .cannotFindHost, .dnsLookupFailed: return tr("I couldn't find that address. Is Tailscale on?", "Não achei esse endereço. O Tailscale está ligado?")
        case .timedOut, .cannotConnectToHost, .networkConnectionLost: return tr("The server didn't answer. Is Tailscale on?", "O servidor não respondeu. O Tailscale está ligado?")
        case .appTransportSecurityRequiresSecureConnection: return tr("The address needs to start with https.", "O endereço precisa começar com https.")
        default: return e.localizedDescription
        }
    }
}

/// A pasta onde o app guarda o que é dele.
enum Pasta {
    static let dados: URL = cria(.applicationSupportDirectory, "dados"), capas: URL = cria(.cachesDirectory, "capas"), musicas: URL = cria(.applicationSupportDirectory, "musicas"), vivas: URL = cria(.applicationSupportDirectory, "vivas"), livros: URL = cria(.applicationSupportDirectory, "livros")
    static func tamanho(_ u: URL) -> Int { ((try? FileManager.default.contentsOfDirectory(at: u, includingPropertiesForKeys: [.fileSizeKey])) ?? []).reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) } }
    private static func cria(_ d: FileManager.SearchPathDirectory, _ n: String) -> URL {
        var u = FileManager.default.urls(for: d, in: .userDomainMask)[0].appendingPathComponent(n, isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        var v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v); return u
    }
}
