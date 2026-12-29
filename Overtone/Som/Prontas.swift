import Foundation
import Observation

/// Deixa no iPhone, sozinho, o que você mais ouve. Só pelo Wi-Fi e até o tamanho que você escolher.
@MainActor @Observable final class Prontas {
    static let eu = Prontas()
    static let opcoes = [500, 1000, 2000, 4000, 8000]
    var ligada = UserDefaults.standard.bool(forKey: "prontas") { didSet { UserDefaults.standard.set(ligada, forKey: "prontas"); if ligada { Task { roda() } } } }
    var limite = UserDefaults.standard.object(forKey: "mbProntas") as? Int ?? 1000 { didSet { UserDefaults.standard.set(limite, forKey: "mbProntas"); Task { roda() } } }
    /// As que vieram por aqui, e não por um pedido da pessoa: só estas saem sozinhas.
    private(set) var minhas = Set(UserDefaults.standard.stringArray(forKey: "prontasIds") ?? []) { didSet { UserDefaults.standard.set(Array(minhas), forKey: "prontasIds") } }
    @ObservationIgnored private var recusa = Set(UserDefaults.standard.stringArray(forKey: "prontasNao") ?? []) { didSet { UserDefaults.standard.set(Array(recusa), forKey: "prontasNao") } }
    @ObservationIgnored private var mexendo = false

    /// A pessoa tirou uma que veio sozinha: não volta.
    func tirou(_ l: [String]) { if mexendo { return }; let m = minhas.intersection(l); if !m.isEmpty { minhas.subtract(m); recusa.formUnion(m) } }
    func pediu(_ l: [String]) { if mexendo { return }; let s = Set(l); if !minhas.isDisjoint(with: s) { minhas.subtract(s) }; if !recusa.isDisjoint(with: s) { recusa.subtract(s) } }
    private static func peso(_ x: Musica) -> Int { let q = Rede.escolha("qBaixar", .original); return Int(x.s * (q == .alta ? 33_000 : q == .leve ? 17_000 : x.f.hasPrefix("FLAC") ? 115_000 : 42_000)) }

    func roda() {
        let a = Acervo.eu, b = Baixados.eu, h = Habito.eu; if Casa.demo || !ligada || a.musicas.isEmpty { return }
        let fav = a.ordemFav.sorted { (a.vezes[$0] ?? 0) > (a.vezes[$1] ?? 0) }, muito = a.vezes.filter { $0.value >= 2 }.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
        var ja = Set<String>(), quer: [Musica] = [], soma = 0; let teto = limite * 1_000_000
        // uma da lista das mais tocadas pra cada favorita, até encher
        for i in 0..<max(fav.count, muito.count) { for l in [fav, muito] where i < l.count {
            guard ja.insert(l[i]).inserted, let x = a.porId[l[i]], !recusa.contains(x.id), !h.descansa(x.id), minhas.contains(x.id) || b.tem[x.id] == nil else { continue }
            let n = b.arquivo(x.id).flatMap { (try? FileManager.default.attributesOfItem(atPath: $0.path))?[.size] as? Int } ?? Self.peso(x); if soma + n > teto { continue }; soma += n; quer.append(x)
        } }
        let ids = Set(quer.map(\.id)), saem = minhas.subtracting(ids); mexendo = true; defer { mexendo = false }
        let novas = quer.filter { b.tem[$0.id] == nil }; if !saem.isEmpty { b.tira(Array(saem)); minhas.subtract(saem) }
        if Rede.eu.celular || !Rede.eu.temRede || novas.isEmpty { return }
        minhas.formUnion(novas.map(\.id)); b.baixa(novas, quieto: true)
    }
    func ocupa() -> Int { minhas.reduce(0) { s, i in s + (Baixados.eu.arquivo(i).flatMap { (try? FileManager.default.attributesOfItem(atPath: $0.path))?[.size] as? Int } ?? 0) } }
}
