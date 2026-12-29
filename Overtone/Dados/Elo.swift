import AppIntents
import Foundation

/// Um link de música de outro app (Spotify, YouTube, Apple Music, Deezer): descobre qual é a música e acha a mesma na biblioteca. Só o próprio link vai pra fora.
enum Elo {
    private static let casas = ["spotify.com", "spotify.link", "youtube.com", "youtu.be", "music.apple.com", "itunes.apple.com", "deezer.com", "deezer.page.link", "tidal.com", "soundcloud.com"]
    /// O link que há no texto, se for de um desses.
    static func link(_ t: String) -> URL? {
        guard let i = t.range(of: "https://") else { return nil }; let s = t[i.lowerBound...].prefix { !$0.isWhitespace }
        guard let u = URL(string: String(s)), let h = u.host()?.lowercased(), casas.contains(where: { h == $0 || h.hasSuffix("." + $0) }) else { return nil }; return u
    }
    static func qual(_ u: URL) async throws -> (t: String, a: String) {
        let h = u.host()?.lowercased() ?? "", q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems
        if h.contains("youtu") {
            var c = URLComponents(string: "https://www.youtube.com/oembed")!; c.queryItems = [.init(name: "format", value: "json"), .init(name: "url", value: u.absoluteString)]
            let o = try await objeto(c.url!), a = (o["author_name"] as? String ?? "").replacingOccurrences(of: " - Topic", with: ""), t = o["title"] as? String ?? ""
            if let r = t.range(of: " - ") { return (limpa(String(t[r.upperBound...])), String(t[..<r.lowerBound])) }; return (limpa(t), a)
        }
        if h.contains("apple.com"), let id = q?.first(where: { $0.name == "i" })?.value ?? u.pathComponents.last?.replacingOccurrences(of: "id", with: ""), !id.isEmpty, id.allSatisfy(\.isNumber) {
            let pais = u.pathComponents.dropFirst().first ?? "us", o = try await objeto(URL(string: "https://itunes.apple.com/lookup?id=\(id)&country=\(pais.count == 2 ? pais : "us")")!)
            if let x = (o["results"] as? [[String: Any]])?.first { return (limpa(x["trackName"] as? String ?? x["collectionName"] as? String ?? ""), x["artistName"] as? String ?? "") }
        }
        let (b, r) = try await pega(u), s = String(decoding: b, as: UTF8.self)
        if let f = r.url, h.contains("deezer"), let i = f.pathComponents.firstIndex(of: "track"), f.pathComponents.indices.contains(i + 1), f.pathComponents[i + 1].allSatisfy(\.isNumber) { let o = try await objeto(URL(string: "https://api.deezer.com/track/" + f.pathComponents[i + 1])!); return (limpa(o["title"] as? String ?? ""), (o["artist"] as? [String: Any])?["name"] as? String ?? "") }
        let t = marca(s, "og:title"), d = marca(s, "og:description")
        if (r.url?.host() ?? h).contains("spotify") { return (limpa(t), d.components(separatedBy: " · ").first ?? "") }
        if let k = t.range(of: " - ") { return (limpa(String(t[k.upperBound...])), String(t[..<k.lowerBound])) }; return (limpa(t), "")
    }
    /// As da biblioteca que são essa música: o mesmo nome, do mesmo artista.
    @MainActor static func daqui(_ t: String, _ a: String) -> [String] {
        let t = chao(t), a = chao(a.components(separatedBy: ",")[0]); if t.isEmpty { return [] }
        let l = Acervo.eu.musicas.filter { chao(limpa($0.t)) == t }; return (a.isEmpty ? l : l.filter { let n = chao($0.a); return n.contains(a) || a.contains(n) && !n.isEmpty }).map(\.id)
    }
    private static func chao(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber } }
    /// Sem "(Official Video)", "[4K]" nem "feat. alguém".
    private static func limpa(_ s: String) -> String {
        var r = s.replacingOccurrences(of: "\\s*[(\\[][^)\\]]*(official|video|audio|lyric|visuali|remaster|4k|hd|feat|ft\\.|clipe|oficial)[^)\\]]*[)\\]]", with: "", options: [.regularExpression, .caseInsensitive]); r = r.replacingOccurrences(of: "\\s+(feat|ft)\\.? .*$", with: "", options: [.regularExpression, .caseInsensitive]); r = r.trimmingCharacters(in: .whitespaces); return r.isEmpty ? s : r
    }
    private static func marca(_ s: String, _ n: String) -> String {
        guard let i = s.range(of: "property=\"\(n)\" content=\""), let f = s[i.upperBound...].firstIndex(of: "\"") else { return "" }
        return [("&quot;", "\""), ("&#x27;", "'"), ("&#39;", "'"), ("&amp;", "&")].reduce(String(s[i.upperBound..<f])) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }
    private static func pega(_ u: URL) async throws -> (Data, URLResponse) { var r = URLRequest(url: u, timeoutInterval: 12); r.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent"); return try await URLSession.shared.data(for: r) }
    private static func objeto(_ u: URL) async throws -> [String: Any] { try JSONSerialization.jsonObject(with: try await pega(u).0) as? [String: Any] ?? [:] }
}

/// Pros Atalhos: com "Mostrar na Folha de Compartilhamento" ligado, recebe o link direto do outro app.
struct AchaLink: AppIntent {
    static let title: LocalizedStringResource = "Find a link in Overtone"
    static let description = IntentDescription("Takes a song link from another app and finds the song in your library.")
    static let openAppWhenRun = true
    @Parameter(title: "Link") var link: URL
    @MainActor func perform() async throws -> some IntentResult { let c = Caminho.eu; c.aberto = false; c.aba = .busca; c.elo = link.absoluteString; return .result() }
}
