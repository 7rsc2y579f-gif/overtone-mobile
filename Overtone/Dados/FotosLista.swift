import CryptoKit
import SwiftUI

/// A foto escolhida pra cada playlist. É a mesma do PC: mora no servidor da pessoa.
@MainActor @Observable final class FotosLista {
    static let eu = FotosLista()
    private(set) var tem: [String: [String]] = [:]
    @ObservationIgnored private let arq = Pasta.dados.appendingPathComponent("fotos-listas.json")
    nonisolated static var pasta: URL { Pasta.dados.appendingPathComponent("fotos-listas", isDirectory: true) }
    nonisolated static func arquivo(_ c: String) -> URL { pasta.appendingPathComponent(c.dropFirst(3) + ".jpg") }
    init() { try? FileManager.default.createDirectory(at: Self.pasta, withIntermediateDirectories: true); if !Casa.demo, let b = try? Data(contentsOf: arq), let v = try? JSONDecoder().decode([String: [String]].self, from: b) { tem = v } }
    /// As que mudaram aqui e ainda não subiram.
    private(set) var faltam: Set<String> { get { Set(UserDefaults.standard.stringArray(forKey: "fotosFalta") ?? []) } set { UserDefaults.standard.set(Array(newValue), forKey: "fotosFalta") } }
    func capa(_ id: String) -> String? { tem[id]?.first }
    private func guarda() { try? JSONEncoder().encode(tem).write(to: arq, options: .atomic) }
    private static func vale(_ s: String) -> Bool { !s.isEmpty && s.count < 64 && s.utf8.allSatisfy { ($0 >= 48 && $0 <= 58) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) || $0 == 45 } }
    private func arquiva(_ id: String, _ b: Data) -> String? {
        guard UIImage(data: b) != nil else { return nil }; let c = "pf:\(id)-" + SHA256.hash(data: b).prefix(5).map { String(format: "%02x", $0) }.joined()
        let u = Self.arquivo(c); if !FileManager.default.fileExists(atPath: u.path) { try? b.write(to: u, options: .atomic) }; return c
    }
    func poe(_ id: String, _ i: UIImage?) {
        guard Self.vale(id) else { return }
        if let i { guard let b = Perfil.quadrada(i, 480).jpegData(compressionQuality: 0.8), let c = arquiva(id, b) else { return }; tem[id] = [c] } else { tem[id] = nil }
        guarda(); faltam.insert(id); Task { await Perfil.eu.acerta() }
    }
    /// O que veio do servidor, menos as que esperam pra subir.
    func recebe(_ v: Any?) {
        let o = v as? [String: Any] ?? [:]; var novo = tem.filter { faltam.contains($0.key) }
        for (id, l) in o where Self.vale(id) && !faltam.contains(id) {
            let c = (l as? [String] ?? []).prefix(4).compactMap { s -> String? in if s.hasPrefix("data:image/"), let p = s.split(separator: ",").last, let b = Data(base64Encoded: String(p)) { return arquiva(id, b) }; return Self.vale(s) ? s : nil }
            if !c.isEmpty { novo[id] = c }
        }
        if novo != tem { tem = novo; guarda(); let usadas = Set(novo.values.joined().filter { $0.hasPrefix("pf:") }.map { Self.arquivo($0).lastPathComponent }); for f in (try? FileManager.default.contentsOfDirectory(at: Self.pasta, includingPropertiesForKeys: nil)) ?? [] where !usadas.contains(f.lastPathComponent) { try? FileManager.default.removeItem(at: f) } }
    }
    /// O mapa de lá com as daqui por cima. As das outras playlists passam intactas.
    func junta(_ v: Any?, _ ids: Set<String>) -> [String: Any] {
        var o = v as? [String: Any] ?? [:]
        for id in ids { o[id] = tem[id].map { $0.compactMap { c in c.hasPrefix("pf:") ? (try? Data(contentsOf: Self.arquivo(c))).map { "data:image/jpeg;base64," + $0.base64EncodedString() } : c } } }
        return o
    }
    func subiu(_ ids: Set<String>, _ eram: [String: [String]]) { faltam.subtract(ids.filter { tem[$0] == eram[$0] }) }
    func esquece() { tem = [:]; faltam = []; try? FileManager.default.removeItem(at: arq) }
}
