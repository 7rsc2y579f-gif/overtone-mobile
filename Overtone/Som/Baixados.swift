import Foundation
import Network
import Observation

/// Com que qualidade o som vem: o arquivo como ele é, ou uma cópia mais leve feita pelo servidor.
enum Qualidade: String, CaseIterable, Identifiable {
    case original = "", alta = "a", leve = "p"
    var id: String { rawValue }
    var nome: String { switch self { case .original: tr("Original", "Original"); case .alta: "AAC 256 kbps"; case .leve: "AAC 128 kbps" } }
}

/// Sabe se a internet é do celular.
@Observable final class Rede: @unchecked Sendable {
    static let eu = Rede()
    private(set) var celular = false
    private(set) var temRede = true
    @ObservationIgnored private let m = NWPathMonitor()
    init() { m.pathUpdateHandler = { p in let c = p.usesInterfaceType(.cellular) || p.isExpensive || p.isConstrained, t = p.status == .satisfied; DispatchQueue.main.async { let era = self.temRede; self.celular = c; self.temRede = t; if era != t { MainActor.assumeIsolated { Tocador.eu.rede(t); if t, !c { Prontas.eu.roda() } } } } }; m.start(queue: DispatchQueue(label: "rede")) }
    static func escolha(_ k: String, _ padrao: Qualidade) -> Qualidade { UserDefaults.standard.string(forKey: k).flatMap(Qualidade.init) ?? padrao }
    var qualidade: Qualidade { celular ? Self.escolha("qCelular", .alta) : Self.escolha("qWifi", .original) }
}

/// As músicas guardadas neste iPhone, pra ouvir sem rede.
@MainActor @Observable final class Baixados: NSObject, URLSessionDownloadDelegate {
    static let eu = Baixados()
    private(set) var tem: [String: String] = [:]
    private(set) var fila: [String] = []
    private(set) var indo: [String: Double] = [:]
    @ObservationIgnored private var tarefas: [String: URLSessionDownloadTask] = [:]
    @ObservationIgnored private lazy var sessao: URLSession = { let c = URLSessionConfiguration.background(withIdentifier: "baixados"); c.sessionSendsLaunchEvents = false; c.isDiscretionary = false; c.httpMaximumConnectionsPerHost = 2; return URLSession(configuration: c, delegate: self, delegateQueue: .main) }()
    /// Se o iOS não deixar baixar em segundo plano, baixa com o app aberto.
    @ObservationIgnored private lazy var comum = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
    @ObservationIgnored private var fundo = true
    @ObservationIgnored private var viu: Set<String> = []
    private var indice: URL { Pasta.dados.appendingPathComponent("baixados.json") }

    override init() {
        super.init()
        if let b = try? Data(contentsOf: indice), let t = try? JSONDecoder().decode([String: String].self, from: b) { tem = t.filter { FileManager.default.fileExists(atPath: Pasta.musicas.appendingPathComponent($0.value).path) } }
        if Casa.demo { return }
        // o que ficou baixando quando o app fechou continua
        sessao.getAllTasks { l in let v = l.compactMap { t in t.taskDescription.map { ($0, t) } }; DispatchQueue.main.async { for (id, t) in v { if let t = t as? URLSessionDownloadTask { self.tarefas[id] = t; self.indo[id] = 0 } } } }
    }
    private func guarda() { if let b = try? JSONEncoder().encode(tem) { try? b.write(to: indice, options: .atomic) } }
    func arquivo(_ id: String) -> URL? { tem[id].map { Pasta.musicas.appendingPathComponent($0) } }
    func todas(_ l: [String]) -> Bool { !l.isEmpty && l.allSatisfy { tem[$0] != nil } }
    func andando(_ l: [String]) -> Bool { l.contains { indo[$0] != nil || fila.contains($0) } }
    func baixa(_ l: [Musica], quieto: Bool = false) {
        if Casa.demo { return }; if !quieto { Prontas.eu.pediu(l.map(\.id)) }; let n = l.filter { !$0.deAmigo && tem[$0.id] == nil && indo[$0.id] == nil && !fila.contains($0.id) }
        if n.isEmpty { return }; fila += n.map(\.id); if quieto { segue(); return }; Recado.eu.diz(n.count == 1 ? tr("Downloading", "Baixando") : tr("Downloading \(n.count) songs", "Baixando \(n.count) músicas")); segue()
    }
    private func segue() {
        while indo.count < 2, !fila.isEmpty {
            let id = fila.removeFirst(), q = Rede.escolha("qBaixar", .original); guard let u = Casa.url("/som/\(id)" + (q == .original ? "" : "?q=\(q.rawValue)")) else { continue }
            var r = URLRequest(url: u); if Prontas.eu.minhas.contains(id) { r.allowsCellularAccess = false }; let t = (fundo ? sessao : comum).downloadTask(with: r); t.taskDescription = id; tarefas[id] = t; indo[id] = 0; viu.remove(id); t.resume()
            if fundo { Task { try? await Task.sleep(for: .seconds(10)); if self.tarefas[id] === t, !self.viu.contains(id) { self.peloComum(id) } } }
        }
    }
    private func peloComum(_ id: String) { fundo = false; let t = tarefas[id]; tarefas[id] = nil; indo[id] = nil; t?.cancel(); fila.insert(id, at: 0); segue() }
    func para(_ l: [String]) { fila.removeAll { l.contains($0) }; for id in l { tarefas[id]?.cancel(); tarefas[id] = nil; indo[id] = nil }; segue() }
    func tira(_ l: [String]) { Prontas.eu.tirou(l); para(l); for id in l { if let u = arquivo(id) { try? FileManager.default.removeItem(at: u) }; tem[id] = nil }; guarda() }
    func finge(_ ids: [String]) { for i in ids { tem[i] = "" } }
    func ocupa() -> Int { tem.values.reduce(0) { $0 + (((try? FileManager.default.attributesOfItem(atPath: Pasta.musicas.appendingPathComponent($1).path))?[.size] as? Int) ?? 0) } }

    nonisolated func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didFinishDownloadingTo u: URL) {
        guard let id = t.taskDescription, let r = t.response as? HTTPURLResponse, r.statusCode == 200 else { return }
        let ext = switch r.mimeType ?? "" { case "audio/flac", "audio/x-flac": "flac"; case "audio/mpeg": "mp3"; default: "m4a" }
        let nome = "\(id).\(ext)", pra = Pasta.musicas.appendingPathComponent(nome); try? FileManager.default.removeItem(at: pra)
        if (try? FileManager.default.moveItem(at: u, to: pra)) != nil { MainActor.assumeIsolated { self.tem[id] = nome; self.guarda() } }
    }
    nonisolated func urlSession(_ s: URLSession, downloadTask t: URLSessionDownloadTask, didWriteData: Int64, totalBytesWritten a: Int64, totalBytesExpectedToWrite b: Int64) {
        guard let id = t.taskDescription, b > 0 else { return }; let v = Double(a) / Double(b)
        MainActor.assumeIsolated { self.viu.insert(id); if self.indo[id] != nil, v - (self.indo[id] ?? 0) > 0.04 { self.indo[id] = v } }
    }
    nonisolated func urlSession(_ s: URLSession, task t: URLSessionTask, didCompleteWithError e: Error?) {
        guard let id = t.taskDescription else { return }; let caiu = e != nil && (e as? URLError)?.code != .cancelled
        MainActor.assumeIsolated { if caiu, self.fundo, self.tarefas[id] === t { self.peloComum(id); return }; if self.tarefas[id] === t { self.tarefas[id] = nil; self.indo[id] = nil }; if caiu, !Prontas.eu.minhas.contains(id) { Recado.eu.diz(tr("A download stopped halfway.", "Um download parou no meio.")) }; self.segue() }
    }
}
