import SwiftUI

/// A biblioteca inteira, do jeito que o app mostra.
@MainActor @Observable final class Acervo {
    static let eu = Acervo()
    enum Estado: Equatable { case vazio, lendo, pronto, falhou(String) }
    private(set) var estado = Estado.vazio
    private(set) var musicas: [Musica] = []
    private(set) var albuns: [Album] = []
    private(set) var artistas: [Artista] = []
    private(set) var playlists: [Playlist] = []
    private(set) var recentes: [String] = []
    private(set) var favoritas: Set<String> = []
    private(set) var ordemFav: [String] = []
    private(set) var vezes: [String: Int] = [:]
    private(set) var nomeGenero: [String: String] = [:]
    private(set) var mixes: [Grupo] = []
    private(set) var generos: [Grupo] = []
    private(set) var epocas: [Grupo] = []
    private(set) var maisOuvidos: [String] = []
    private(set) var unicas: [String] = []
    @ObservationIgnored private(set) var porId: [String: Musica] = [:]
    @ObservationIgnored private(set) var porAlbum: [String: Album] = [:]
    @ObservationIgnored private(set) var porArtista: [String: Artista] = [:]
    @ObservationIgnored private var d: [String: Any] = [:]
    @ObservationIgnored private var fi: Any = NSNull()
    @ObservationIgnored private var lendo = false
    @ObservationIgnored private var viDia = ""

    /// Uma música que tem esta capa.
    func comCapa(_ c: String) -> Musica? { musicas.first { $0.c == c } }
    func m(_ l: [String]) -> [Musica] { l.compactMap { porId[$0] ?? Amigos.eu.fora[$0] } }
    func album(_ x: Musica) -> Album? { porAlbum[x.k] }
    /// A mesma música em outros discos: ao vivo, remix, acústica.
    func versoes(_ x: Musica) -> [Musica] { let b = x.ti.lowercased(); if b.isEmpty { return [] }; return m(porArtista[x.p]?.l ?? []).filter { $0.p == x.p && $0.ti.lowercased() == b } }

    func abre() async {
        if lendo { return }; lendo = true; defer { lendo = false }
        let arq = Pasta.dados.appendingPathComponent("lista.json")
        if d.isEmpty {
            let u = Casa.demo ? Bundle.main.url(forResource: "demo", withExtension: "json") : arq
            if let u, let b = try? Data(contentsOf: u), let o = try? JSONSerialization.jsonObject(with: b) as? [String: Any], let v = o["d"] as? [String: Any] { d = v; fi = o["fi"] ?? NSNull(); await monta() }
        }
        if Casa.demo { return }
        if musicas.isEmpty { estado = .lendo }
        do {
            while true {
                let v = (d["v"] as? String).flatMap { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) }
                let n = try await Casa.json(v.map { "?v=" + $0 } ?? "", espera: 40)
                if n["lendo"] as? Bool == true { try await Task.sleep(for: .seconds(2)); continue }
                if n["igual"] as? Bool == true { if let g = n["g"] { d["g"] = g }; if let m = n["m"] { d["m"] = m } }
                else if n["l"] is [Any] { d = n } else { throw Falha(tr("That address answered, but it isn't the music server.", "Esse endereço respondeu, mas não é o servidor de músicas.")) }
                break
            }
            if let f = try? await Casa.json("/fichas") { fi = f }
            await monta(); Task { await Perfil.eu.acerta() }
            if let b = try? JSONSerialization.data(withJSONObject: ["d": d, "fi": fi]) { try? b.write(to: arq, options: .atomic) }
        } catch { if musicas.isEmpty { estado = .falhou(Casa.motivo(error)) } }
    }

    private func monta() async {
        guard let b = try? JSONSerialization.data(withJSONObject: ["d": d, "fi": fi]) else { return }
        do {
            let t = try JSONDecoder().decode(Tudo.self, from: try await Cerebro.eu.cru("carrega", String(decoding: b, as: UTF8.self)))
            porId = Dictionary(t.l.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }); porAlbum = Dictionary(t.al.map { ($0.k, $0) }, uniquingKeysWith: { a, _ in a }); porArtista = Dictionary(t.ar.map { ($0.n, $0) }, uniquingKeysWith: { a, _ in a })
            musicas = t.l; albuns = t.al; artistas = t.ar.filter { !$0.so }; playlists = t.p; recentes = t.r; ordemFav = t.g; favoritas = Set(t.g); vezes = t.q; nomeGenero = t.gs
            if let b = try? Data(contentsOf: Self.medidas) { _ = try? await Cerebro.eu.cru("aprende", String(decoding: b, as: UTF8.self)) }
            await sorteia(); estado = .pronto; Amigos.eu.bibliotecaMudou()
        } catch { if musicas.isEmpty { estado = .falhou("\(error)") } }
    }
    /// O que o PC mediu do som de cada música (batida, energia, timbre): com isso os mixes juntam as que soam parecido.
    private static let medidas = Pasta.dados.appendingPathComponent("medidas.json")
    func recebeMedidas(_ v: Any) async {
        guard v is [String: Any], let b = try? JSONSerialization.data(withJSONObject: v) else { return }; try? b.write(to: Self.medidas, options: .atomic)
        if !musicas.isEmpty { _ = try? await Cerebro.eu.cru("aprende", String(decoding: b, as: UTF8.self)); await sorteia() }
    }
    /// Os mixes mudam uma vez por dia.
    func sorteia() async {
        viDia = Date.now.formatted(.iso8601.year().month().day())
        let _: Bool? = try? await Cerebro.eu.chama("gosto", Gosto.atual)
        mixes = ((try? await Cerebro.eu.chama("mixes", 0, como: [Grupo].self)) ?? []).map { m in var m = m; let v = m.l.filter { !Habito.eu.descansa($0) }; if !v.isEmpty { m.l = v }; return m }; generos = (try? await Cerebro.eu.chama("generos", 0)) ?? []; epocas = (try? await Cerebro.eu.chama("epocas", 0)) ?? []
        maisOuvidos = (try? await Cerebro.eu.chama("artistas", 16)) ?? []; unicas = (try? await Cerebro.eu.chama("versoes", musicas.map(\.id))) ?? musicas.map(\.id)
    }
    func voltou() async { if viDia != Date.now.formatted(.iso8601.year().month().day()), !musicas.isEmpty { await sorteia() }; await abre() }
    func trocaLingua() async { if !d.isEmpty { await monta() } }
    func esquece() { d = [:]; fi = NSNull(); musicas = []; albuns = []; artistas = []; mixes = []; generos = []; epocas = []; playlists = []; recentes = []; porId = [:]; estado = .vazio; try? FileManager.default.removeItem(at: Pasta.dados.appendingPathComponent("lista.json")); try? FileManager.default.removeItem(at: Self.medidas) }

    // MARK: o que a pessoa muda
    private struct Gostos: Encodable { let q: [String: Int], g: [String] }
    private func contaPraFrente() { let g = Gostos(q: vezes, g: Array(favoritas)); Task { let _: Bool? = try? await Cerebro.eu.chama("gostos", g) } }

    func favorita(_ x: Musica) { let sim = !favoritas.contains(x.id); marca(x.id, sim); UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if Casa.demo { return }
        Task { do { _ = try await Casa.pede("/gosto", ["id": x.id, "sim": sim]) } catch { marca(x.id, !sim); Recado.eu.diz(Casa.motivo(error)) } }
    }
    private func marca(_ id: String, _ sim: Bool) { if sim { favoritas.insert(id); ordemFav.removeAll { $0 == id }; ordemFav.append(id) } else { favoritas.remove(id); ordemFav.removeAll { $0 == id } }; contaPraFrente() }

    func ouviu(_ id: String) {
        recentes.removeAll { $0 == id }; recentes.insert(id, at: 0); vezes[id, default: 0] += 1; contaPraFrente()
        if !Casa.demo { Task { _ = try? await Casa.pede("/ouvi", ["id": id]) } }
    }
    private func recebe(_ o: [String: Any]) { if let m = o["m"] as? [String: Any], let p = m["p"], let b = try? JSONSerialization.data(withJSONObject: p), let l = try? JSONDecoder().decode([Playlist].self, from: b) { playlists = l } }
    @discardableResult func fazPlaylist(_ nome: String, _ l: [String]) async -> String? {
        do { let o = try await Casa.json("/playlist", ["n": nome, "l": l]); recebe(o); return o["id"] as? String } catch { Recado.eu.diz(Casa.motivo(error)); return nil }
    }
    func poe(_ l: [String], em p: Playlist) { mexe(["id": p.id, "poe": l]) { n in n == 0 ? tr("Already in \(p.n)", "Já está em \(p.n)") : tr("Added to \(p.n)", "Entrou em \(p.n)") } }
    func muda(_ p: Playlist, nome: String) { mexe(["id": p.id, "n": nome]) }
    func arruma(_ p: Playlist, _ l: [String]) { if let i = playlists.firstIndex(where: { $0.id == p.id }) { playlists[i].l = l }; mexe(["id": p.id, "l": l]) }
    func apaga(_ p: Playlist) { mexe(["id": p.id, "apaga": true]) }
    private func mexe(_ c: [String: Any], _ diz: ((Int) -> String)? = nil) { Task { do { let o = try await Casa.json("/playlist", c); recebe(o); if let diz { Recado.eu.diz(diz(o["pos"] as? Int ?? 1)) } } catch { Recado.eu.diz(Casa.motivo(error)) } } }

    // MARK: o que os outros pedem
    /// "3 do Queen, 5 indies": se for um pedido, a lista pronta. Se for só um nome, nada.
    func frase(_ t: String, sal: Int, tira: [String]) async -> Pedidos? { struct P: Encodable { let t: String, sal: Int, tira: [String] }; return try? await Cerebro.eu.chama("frase", P(t: t, sal: sal, tira: tira), como: Pedidos?.self) }
    func busca(_ q: String) async -> Achado? { try? await Cerebro.eu.chama("busca", q, como: Achado?.self) }
    private struct Pedido: Encodable { let de: [String], n: Int, evita: [String] }
    func parecidas(_ de: [String], _ n: Int = 24, evita: [String] = []) async -> [Musica] { m((try? await Cerebro.eu.chama("parecidas", Pedido(de: de.filter { porId[$0] != nil }, n: n, evita: evita), como: [String].self)) ?? []).filter { !Habito.eu.descansa($0.id) } }
    func espalha(_ l: [Musica]) async -> [Musica] { let r = m((try? await Cerebro.eu.chama("espalha", l.map(\.id), como: [String].self)) ?? []); return r.count == l.count ? r : l.shuffled() }

    /// O que está fixado no alto da biblioteca. Fica só neste iPhone.
    private(set) var fixados: [String] = UserDefaults.standard.stringArray(forKey: "fixados") ?? []
    func fixa(_ q: String) { if let i = fixados.firstIndex(of: q) { fixados.remove(at: i) } else { fixados.insert(q, at: 0); if fixados.count > 6 { fixados.removeLast() } }; UserDefaults.standard.set(fixados, forKey: "fixados") }

    // MARK: letra
    @ObservationIgnored private var letras: [String: Letra] = [:]
    func letra(_ x: Musica) async -> Letra? {
        if let l = letras[x.id] { return l }
        if Casa.demo { return Letra(versos: (0..<14).map { Verso(id: $0, em: Double($0) * 7 + 2, t: ["This line already went by", "and this one is playing now", "the next one waits right here", "a little further down the page"][$0 % 4], palavras: []) }, temTempo: true, pronuncia: false) }
        guard var o = try? await Casa.json("/letra/" + x.id) else { return nil }
        if (o["l"] as? [Any])?.isEmpty != false || o["mais"] as? Bool == true, let m = try? await Casa.json("/letra/\(x.id)?longe=1", espera: 30), (m["l"] as? [Any])?.isEmpty == false { o = m }
        let l = Letra.le(o["l"] as? [[Any]] ?? []); if letras.count > 40 { letras.removeAll() }; letras[x.id] = l; return l
    }
}

extension Letra {
    static func le(_ l: [[Any]]) -> Letra {
        var v: [Verso] = []
        for (i, x) in l.enumerated() {
            let em = (x.first as? NSNumber)?.doubleValue ?? -1, t = x.count > 1 ? x[1] as? String ?? "" : ""
            let p = (x.count > 2 ? x[2] as? [[Any]] : nil)?.compactMap { q -> (Double, String)? in guard q.count > 1, let s = (q[0] as? NSNumber)?.doubleValue, let w = q[1] as? String else { return nil }; return (s, w) } ?? []
            v.append(Verso(id: i, em: em, t: t, palavras: p, pronuncia: Pronuncia.le(t)))
        }
        return Letra(versos: v, temTempo: v.contains { $0.em > 0 }, pronuncia: v.contains { !$0.pronuncia.isEmpty })
    }
}

/// Como se lê uma linha em japonês ou coreano, tirado do próprio iOS, sem internet.
enum Pronuncia {
    static func le(_ t: String) -> String {
        let u = t.unicodeScalars.map(\.value), ja = u.contains { (0x3040...0x30FF).contains($0) || (0x4E00...0x9FFF).contains($0) }, ko = u.contains { (0xAC00...0xD7AF).contains($0) }
        if ko { return t.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? "" }
        if !ja { return "" }
        let s = t as NSString, z = CFStringTokenizerCreate(nil, t as CFString, CFRange(location: 0, length: s.length), kCFStringTokenizerUnitWordBoundary, Locale(identifier: "ja") as CFLocale)
        var r = "", tipo = CFStringTokenizerAdvanceToNextToken(z)
        while !tipo.isEmpty {
            let f = CFStringTokenizerGetCurrentTokenRange(z), w = s.substring(with: NSRange(location: f.location, length: f.length)).trimmingCharacters(in: .whitespaces)
            let l = CFStringTokenizerCopyCurrentTokenAttribute(z, kCFStringTokenizerAttributeLatinTranscription) as? String ?? w
            if !l.isEmpty { r += (r.isEmpty ? "" : " ") + l }
            tipo = CFStringTokenizerAdvanceToNextToken(z)
        }
        return r
    }
}
