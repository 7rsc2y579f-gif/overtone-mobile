import Foundation

/// Quanto as capas podem ocupar neste iPhone. Passou do limite, saem as que faz mais tempo que não aparecem.
enum Espaco {
    static let opcoes = [100, 250, 500, 1000, 2000, 0]
    static var limite: Int { UserDefaults.standard.object(forKey: "mbCapas") as? Int ?? 500 }
    static func nome(_ n: Int) -> String { n == 0 ? tr("No limit", "Sem limite") : n < 1000 ? "\(n) MB" : "\(n / 1000) GB" }
    static func peso(_ n: Int) -> String { ByteCountFormatter.string(fromByteCount: Int64(n), countStyle: .file) }

    struct Medidas: Sendable { var musicas = 0, livros = 0, capas = 0, vivas = 0, livre = 0; var total: Int { musicas + livros + capas + vivas } }
    static func medidas() async -> Medidas {
        if Casa.demo { return Medidas(musicas: 1_840_000_000, livros: 412_000_000, capas: 131_000_000, vivas: 206_000_000, livre: 21_400_000_000) }
        return await Task.detached(priority: .utility) {
            var n = 0; if let e = FileManager.default.enumerator(at: Pasta.livros, includingPropertiesForKeys: [.fileSizeKey]) { while let u = e.nextObject() as? URL { n += (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0 } }
            let livre = (try? Pasta.dados.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage ?? 0
            return Medidas(musicas: Pasta.tamanho(Pasta.musicas), livros: n, capas: Pasta.tamanho(Pasta.capas), vivas: Pasta.tamanho(Pasta.vivas), livre: Int(livre))
        }.value
    }
    /// Marca que a capa apareceu. Uma vez por dia basta.
    static func usou(_ u: URL) {
        guard let d = (try? FileManager.default.attributesOfItem(atPath: u.path))?[.modificationDate] as? Date, d.timeIntervalSinceNow < -86400 else { return }
        try? FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: u.path)
    }
    @MainActor private static var espera: Task<Void, Never>?
    @MainActor private static var visto = Date.distantPast
    @MainActor static func confere(ja: Bool = false) {
        let teto = limite * 1_000_000; if Casa.demo || teto == 0 || espera != nil && !ja || !ja && Date.now.timeIntervalSince(visto) < 60 { return }; espera?.cancel()
        espera = Task {
            if !ja { try? await Task.sleep(for: .seconds(4)) }; if Task.isCancelled { return }
            // as capas do que está baixado ficam por último: sem sinal, são elas que aparecem
            let minhas = Set(Baixados.eu.tem.keys.compactMap { Acervo.eu.porId[$0]?.c.replacingOccurrences(of: ":", with: "-") })
            let fora = await Task.detached(priority: .utility) { arruma(teto, minhas) }.value
            if !fora.isEmpty { Vivas.eu.sumiram(fora) }; visto = .now; espera = nil
        }
    }
    /// Devolve os vídeos que saíram.
    private static func arruma(_ teto: Int, _ minhas: Set<String>) -> Set<String> {
        struct Um { let u: URL, n: Int, d: Date, guarda: Bool }; let k: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]; var l: [Um] = []
        for p in [Pasta.capas, Pasta.vivas] { for u in (try? FileManager.default.contentsOfDirectory(at: p, includingPropertiesForKeys: Array(k))) ?? [] {
            guard let r = try? u.resourceValues(forKeys: k), let n = r.fileSize, n > 0 else { continue }; let s = u.deletingPathExtension().lastPathComponent, c = s.split(separator: "-").dropLast().joined(separator: "-")
            l.append(Um(u: u, n: n, d: r.contentModificationDate ?? .distantPast, guarda: u.pathExtension == "jpg" && !s.hasSuffix("-\(Alta.lado)") && minhas.contains(c)))
        } }
        var soma = l.reduce(0) { $0 + $1.n }, fora = Set<String>(); if soma <= teto { return fora }
        for x in l.sorted(by: { $0.guarda != $1.guarda ? !$0.guarda : $0.d < $1.d }) { if soma <= teto * 9 / 10 { break }; if (try? FileManager.default.removeItem(at: x.u)) != nil { soma -= x.n; if x.u.pathExtension == "mp4" { fora.insert(x.u.deletingPathExtension().lastPathComponent) } } }
        return fora
    }
}
