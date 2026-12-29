import AppIntents
import CoreSpotlight
import SwiftUI

/// O que a Siri, o botão de Ação, os Atalhos, a busca do iPhone e o toque longo no ícone sabem pedir.
@MainActor enum Pedido {
    enum Erro: Error, CustomLocalizedStringResourceConvertible { case semCasa, semResposta, vazio
        var localizedStringResource: LocalizedStringResource { switch self { case .semCasa: "Open Overtone and add your server first."; case .semResposta: "Your music server didn't answer."; case .vazio: "There's nothing to play yet." } }
    }
    /// O app pode ter acordado só pra isto, sem tela nenhuma: abre a biblioteca guardada e espera por ela.
    static func acorda() async throws {
        if !Casa.pronta { throw Erro.semCasa }; let a = Acervo.eu
        if a.musicas.isEmpty { Task { await a.abre() }; for _ in 0..<120 { if !a.musicas.isEmpty { break }; try? await Task.sleep(for: .milliseconds(100)) } }
        if a.musicas.isEmpty { throw Erro.semResposta }; Tocador.eu.lembra()
    }
    static func continua() async throws {
        let t = Tocador.eu; if t.atual != nil { if !t.anda { t.alterna() }; return }
        let a = Acervo.eu, l = await a.parecidas(Array(a.recentes.prefix(12)), 40); if l.isEmpty { try surpresa() } else { t.toca(l, de: tr("Your mix", "Seu mix")) }
    }
    static func favoritas() throws { let l = Acervo.eu.m(Acervo.eu.ordemFav); if l.isEmpty { throw Erro.vazio }; Tocador.eu.mistura(l, de: tr("Favorite songs", "Favoritas")) }
    static func surpresa() throws { let a = Acervo.eu; if let (_, o) = a.daHora() { Tocador.eu.mistura(a.m(o.l), de: o.t) } else if !a.musicas.isEmpty { Tocador.eu.mistura(a.musicas, de: tr("Songs", "Músicas")) } else { throw Erro.vazio } }
    static func livro() throws { let e = Livros.eu; if e.l.isEmpty { throw Erro.vazio }; if !e.quer { e.continua() } }

    /// Pedidos que abrem o app. Se a biblioteca ainda não chegou, esperam por ela.
    static func faz(_ q: String) {
        let a = Acervo.eu, c = Caminho.eu; if a.musicas.isEmpty { c.pedido = q; return }; c.pedido = ""; let k = String(q.drop { $0 != ":" }.dropFirst())
        switch q.split(separator: ":").first ?? "" {
        case "continua": Task { Tocador.eu.lembra(); try? await continua() }
        case "livro": if (try? livro()) == nil { c.aba = .biblioteca; c.vai(.livros) } else { c.aberto = true }
        case "favoritas": try? favoritas()
        case "busca": c.aberto = false; c.aba = .busca
        case "m": if let x = a.porId[k] { let l = a.album(x).map { a.m($0.l) } ?? [x]; Tocador.eu.toca(l, l.firstIndex(of: x) ?? 0, de: x.al); c.aberto = true }
        case "al": if a.porAlbum[k] != nil { c.vai(.album(k)) }
        case "ar": if a.porArtista[k] != nil { c.vai(.artista(k)) }
        default: break
        }
    }
    /// O que aparece ao segurar o ícone do app.
    static func noIcone() {
        func i(_ k: String, _ t: String, _ s: String) -> UIApplicationShortcutItem { UIApplicationShortcutItem(type: k, localizedTitle: t, localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: s)) }
        var l = [i("continua", tr("Continue music", "Continuar a música"), "play.fill")]; if !Livros.eu.l.isEmpty { l.append(i("livro", tr("Continue audiobook", "Continuar o audiobook"), "book.fill")) }
        UIApplication.shared.shortcutItems = l + [i("favoritas", tr("Shuffle favorites", "Misturar as favoritas"), "heart.fill"), i("busca", tr("Search", "Buscar"), "magnifyingglass")]
    }

    // MARK: a busca do iPhone
    private static var andando = false
    /// Músicas, álbuns e artistas na busca do iPhone. Tudo fica no aparelho.
    static func naBusca() {
        let a = Acervo.eu; if Casa.demo || a.musicas.isEmpty || andando || !CSSearchableIndex.isIndexingAvailable() { return }
        var h = Hasher.fixo(); for x in a.musicas { h.junta(x.id); h.junta(x.t) }; let v = "\(Lingua.en) \(h.n)"; if UserDefaults.standard.string(forKey: "busca") == v { return }; andando = true
        let mu = a.musicas.map { ("m:" + $0.id, $0.t, [$0.a, $0.al].filter { !$0.isEmpty }.joined(separator: ", "), [$0.t, $0.ti, $0.a, $0.al]) }, al = a.albuns.map { ("al:" + $0.k, $0.t, tr("Album by \($0.a)", "Álbum de \($0.a)"), [$0.t, $0.a]) }, ar = a.artistas.map { ("ar:" + $0.n, $0.n, tr("Artist", "Artista"), [$0.n]) }
        Task {
            let foi = await Task.detached(priority: .background) { () -> Bool in
                let i = CSSearchableIndex.default(); do { try await i.deleteAllSearchableItems()
                    let tudo = ar + al + mu; for p in stride(from: 0, to: tudo.count, by: 400) {
                        try await i.indexSearchableItems(tudo[p..<min(tudo.count, p + 400)].map { (id, t, s, k) in let c = CSSearchableItemAttributeSet(contentType: .audio); c.title = t; c.contentDescription = s; c.keywords = k.filter { !$0.isEmpty }; let o = CSSearchableItem(uniqueIdentifier: id, domainIdentifier: "overtone", attributeSet: c); o.expirationDate = .distantFuture; return o })
                    }; return true } catch { return false }
            }.value
            andando = false; if foi { UserDefaults.standard.set(v, forKey: "busca") }
        }
    }
    static func esquece() { UserDefaults.standard.removeObject(forKey: "busca"); CSSearchableIndex.default().deleteAllSearchableItems(completionHandler: nil) }
}
/// Uma conta que dá sempre o mesmo número, ao contrário da do sistema.
private struct Hasher { var n: UInt64 = 14_695_981_039_346_656_037; static func fixo() -> Hasher { Hasher() }; mutating func junta(_ s: String) { for b in s.utf8 { n = (n ^ UInt64(b)) &* 1_099_511_628_211 } } }

struct ContinuaMusica: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Continue music"
    static let description = IntentDescription("Picks up your music where it stopped.")
    @MainActor func perform() async throws -> some IntentResult { try await Pedido.acorda(); try await Pedido.continua(); return .result() }
}
struct ContinuaLivro: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Continue audiobook"
    static let description = IntentDescription("Goes back to your book, on the sentence where you stopped.")
    @MainActor func perform() async throws -> some IntentResult { try Pedido.livro(); return .result() }
}
struct TocaFavoritas: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Shuffle favorites"
    static let description = IntentDescription("Plays the songs you gave a heart, shuffled.")
    @MainActor func perform() async throws -> some IntentResult { try await Pedido.acorda(); try Pedido.favoritas(); return .result() }
}
struct TocaDaHora: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play something for now"
    static let description = IntentDescription("Plays a mix that fits the time of day.")
    @MainActor func perform() async throws -> some IntentResult { try await Pedido.acorda(); try Pedido.surpresa(); return .result() }
}
struct ParaSozinho: AppIntent {
    static let title: LocalizedStringResource = "Sleep timer"
    static let description = IntentDescription("Stops what is playing after some time.")
    @Parameter(title: "Minutes", default: 30, inclusiveRange: (1, 180)) var minutos: Int
    @MainActor func perform() async throws -> some IntentResult { Sono.eu.poe(minutos); return .result() }
}
struct TocaPlaylist: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play playlist"
    static let description = IntentDescription("Plays one of your playlists.")
    @Parameter(title: "Playlist") var lista: PlaylistAtalho
    @Parameter(title: "Shuffle", default: true) var mistura: Bool
    @MainActor func perform() async throws -> some IntentResult {
        try await Pedido.acorda(); let a = Acervo.eu; guard let p = a.playlists.first(where: { $0.id == lista.id }), !p.l.isEmpty else { throw Pedido.Erro.vazio }
        let l = a.m(p.l); if mistura { Tocador.eu.mistura(l, de: p.n) } else { Tocador.eu.toca(l, de: p.n) }; return .result()
    }
}
struct PlaylistAtalho: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Playlist"
    static let defaultQuery = PlaylistsAtalho()
    let id: String
    let nome: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(nome)") }
}
struct PlaylistsAtalho: EntityStringQuery {
    @MainActor private func todas() async -> [PlaylistAtalho] { try? await Pedido.acorda(); return Acervo.eu.playlists.filter { !$0.l.isEmpty }.map { PlaylistAtalho(id: $0.id, nome: $0.n) } }
    @MainActor func entities(for ids: [String]) async throws -> [PlaylistAtalho] { await todas().filter { ids.contains($0.id) } }
    @MainActor func entities(matching s: String) async throws -> [PlaylistAtalho] { await todas().filter { $0.nome.localizedCaseInsensitiveContains(s) } }
    @MainActor func suggestedEntities() async throws -> [PlaylistAtalho] { await todas() }
}
struct Atalhos: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ContinuaMusica(), phrases: ["Continue music in \(.applicationName)", "Play \(.applicationName)"], shortTitle: "Continue music", systemImageName: "play.fill")
        AppShortcut(intent: ContinuaLivro(), phrases: ["Continue my book in \(.applicationName)", "Continue audiobook in \(.applicationName)"], shortTitle: "Continue audiobook", systemImageName: "book.fill")
        AppShortcut(intent: TocaFavoritas(), phrases: ["Play my favorites in \(.applicationName)", "Shuffle favorites in \(.applicationName)"], shortTitle: "Shuffle favorites", systemImageName: "heart.fill")
        AppShortcut(intent: TocaDaHora(), phrases: ["Play something for now in \(.applicationName)"], shortTitle: "Play something for now", systemImageName: "sun.horizon.fill")
        AppShortcut(intent: TocaPlaylist(), phrases: ["Play \(\.$lista) in \(.applicationName)"], shortTitle: "Play playlist", systemImageName: "music.note.list")
        AppShortcut(intent: ParaSozinho(), phrases: ["Set a sleep timer in \(.applicationName)"], shortTitle: "Sleep timer", systemImageName: "moon.fill")
    }
}
