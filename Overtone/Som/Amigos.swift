import SwiftUI

/// O que um amigo está ouvindo agora.
struct Ouvindo: Equatable { let t, a, c: String, s, d: Double, toca: Bool; var em = Date.now
    var seg: Double { min(d > 0 ? d : .infinity, s + (toca ? Date.now.timeIntervalSince(em) : 0)) }
}
struct Amigo: Identifiable, Equatable { let id, nome: String, visto: Double, vivo: Bool, agora: Ouvindo?
    /// O que ele deixa: ouvir junto e abrir a biblioteca.
    var junto = true, estante = true
    /// A amizade acabou do lado dele: só um convite novo refaz.
    var nega = false
    /// Veio do PC, e o amigo ainda não aceitou este iPhone.
    var falta = false
    var cara = ""
    /// A última que ele ouviu, e quando.
    var ult: Musica? = nil, ultEm = 0.0
    /// O que ele mais ouve.
    var gostaAl: [Musica] = [], gostaMu: [Musica] = [], gostaAr: [String] = []
}
struct ItemJunto: Identifiable, Equatable { let id, quem: String, m: Musica; var nome = "", em = 0.0, tema = "", votos = 0, precisa = 0, votei = false, ouviu: [String] = [] }
struct Pessoa: Identifiable, Equatable { let id, nome: String }
struct Comentario: Identifiable, Equatable { let id, item, quem, t: String, em: Double }
struct Tema: Identifiable, Equatable { let id, n, quem: String, em, ate: Double }
/// Uma playlist feita em grupo: cada um põe as suas.
struct ListaJunto: Identifiable, Equatable { let id, n: String, com: [String], l: [ItemJunto]
    var foto = "", gente: [Pessoa] = [], vi = 0.0, deixa = false, temas: [Tema] = [], tema = "", dito: [Comentario] = []
    /// O que os outros puseram desde a última visita.
    func novas(_ eu: String) -> [ItemJunto] { l.filter { $0.em > vi && $0.quem != eu && $0.tema.isEmpty } }
}
/// Uma mensagem entre dois amigos: um texto, uma música, ou os dois.
struct Msg: Identifiable, Equatable { let id, com: String, meu: Bool, t, re: String, em: Double, lida, foi: Bool, m: Musica? }
/// Algo que um amigo fez.
struct Nota: Identifiable, Equatable { let quem, k, t, lista: String, n: Int, em: Double; var id: String { "\(quem)\(k)\(lista)\(em)" } }
/// Uma playlist que um mandou pro outro.
struct Dada: Identifiable, Equatable { let id, n, msg, quem: String, pode, nova, pede, chegou: Bool, em: Double, l: [Musica], tem: Int }

extension Musica {
    /// A música é da biblioteca de um amigo: toca daqui, mas o arquivo é dele.
    var deAmigo: Bool { k.hasPrefix("amigo:") }
    var donoAmigo: String { deAmigo ? String(k.dropFirst(6)) : "" }
}

/// Os amigos: quem são, o que ouvem, ouvir junto e as playlists que vão e vêm. A conversa é direta e cifrada, de aparelho pra aparelho.
@MainActor @Observable final class Amigos {
    static let eu = Amigos()
    private(set) var ligado = false
    private(set) var ligando = false
    private(set) var erro = ""
    private(set) var meuId = ""
    private(set) var nome = ""
    private(set) var mostra = true
    private(set) var empresta = true
    private(set) var estante = false
    private(set) var esconde: Set<String> = []
    private(set) var l: [Amigo] = []
    /// Convites que eu aceitei e que ainda esperam o amigo abrir o app.
    private(set) var espera: [String] = []
    private(set) var listas: [ListaJunto] = []
    private(set) var conversa: [Msg] = []
    private(set) var feed: [Nota] = []
    private(set) var feedVi = 0.0
    /// Alguém do grupo chamou pra ouvir agora: quem, e o nome da playlist.
    var chamado: (quem: String, n: String)?
    /// A conversa que está na tela: o que chega nela não vira aviso.
    @ObservationIgnored var aberta = ""
    /// As bibliotecas dos amigos já buscadas.
    @ObservationIgnored private(set) var estantes: [String: [Musica]] = [:]
    @ObservationIgnored private var cara = ""
    private(set) var dei: [Dada] = []
    private(set) var ganhei: [Dada] = []
    /// Quem está ouvindo junto comigo.
    private(set) var com: [String] = []
    /// Com quem eu estou ouvindo junto.
    private(set) var junto: String?
    /// O que está sendo guardado neste iPhone: quantas de quantas.
    private(set) var guardando: [String: (Int, Int)] = [:]
    @ObservationIgnored private(set) var fora: [String: Musica] = [:]
    /// De onde vêm o som e as capas dos amigos: uma porta que só existe dentro deste iPhone.
    nonisolated(unsafe) static var porta = ""

    @ObservationIgnored private let arq = Pasta.dados.appendingPathComponent("amigos.json")
    @ObservationIgnored private var segredos = ""
    @ObservationIgnored private var renovando = false
    @ObservationIgnored private var deNovo = false
    @ObservationIgnored private var contaJa: Task<Void, Never>?
    @ObservationIgnored private var contada = -1
    @ObservationIgnored private let ordem = DispatchQueue(label: "amigos")

    // MARK: a conversa com a ponte
    /// Fala com a ponte fora da linha da tela. As respostas ruins viram erro.
    nonisolated static func fala(_ o: [String: Any], em q: DispatchQueue = .global(qos: .userInitiated)) async throws -> [String: Any] {
        let s = String(decoding: try JSONSerialization.data(withJSONObject: o), as: UTF8.self)
        let r: String = await withCheckedContinuation { c in q.async { let p = s.withCString { ov_faz($0) }; let v = p.map { String(cString: $0) } ?? "{}"; if let p { ov_solta(p) }; c.resume(returning: v) } }
        let v = (try? JSONSerialization.jsonObject(with: Data(r.utf8))) as? [String: Any] ?? [:]
        if let e = v["erro"] as? String { throw Falha(diz(e)) }; return v
    }
    /// Um pedido sem resposta. Eles saem na ordem em que foram feitos.
    private func manda(_ o: [String: Any], _ depois: (() -> Void)? = nil) { let q = ordem; Task { do { _ = try await Self.fala(o, em: q); depois?() } catch { Recado.eu.diz(Casa.motivo(error)) } } }

    private func lido() -> String {
        guard let b = try? Data(contentsOf: arq), var o = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any] else { return "{}" }
        if let s = Chaves.le("amigos"), let k = (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any] { segredos = s; o.merge(k) { _, n in n } }
        return (try? JSONSerialization.data(withJSONObject: o)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
    /// As duas chaves vão pras Chaves do iPhone; o resto, pra um arquivo do app.
    private func guarda(_ v: [String: Any]) {
        var o = v; let k = ["chave": o["chave"] ?? "", "cofre": o["cofre"] ?? ""]
        if let b = try? JSONSerialization.data(withJSONObject: k, options: .sortedKeys) { let s = String(decoding: b, as: UTF8.self); if s == segredos || Chaves.poe("amigos", s) { segredos = s; o["chave"] = nil; o["cofre"] = nil } }
        if let b = try? JSONSerialization.data(withJSONObject: o) { try? b.write(to: arq, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }

    /// Só liga sozinho pra quem já tem amigos ou um convite andando.
    func comeca() { if temAlgo { Task { await liga() } } }
    private var temAlgo: Bool {
        guard !Casa.demo, let b = try? Data(contentsOf: arq), let o = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any] else { return false }
        let vale = (o["convites"] as? [[Any]] ?? []).contains { (($0.last as? NSNumber)?.doubleValue ?? 0) > Date.now.timeIntervalSince1970 }
        return vale || (o["amigos"] as? [Any])?.isEmpty == false || (o["espera"] as? [Any])?.isEmpty == false || (o["listas"] as? [Any])?.isEmpty == false
    }
    @ObservationIgnored private var convidei = Date.distantPast
    @ObservationIgnored private var saiu: Date?
    @ObservationIgnored private var falhas = 0
    @ObservationIgnored private var refazendo = false
    @ObservationIgnored private var fundo = UIBackgroundTaskIdentifier.invalid
    /// Quem acabou de convidar sai pro WhatsApp: o iOS dá uns segundos pro amigo aceitar enquanto isso.
    func segura(_ v: Bool) {
        if v { saiu = .now }
        if v, fundo == .invalid, ligado, Date.now.timeIntervalSince(convidei) < 600 || !espera.isEmpty { fundo = UIApplication.shared.beginBackgroundTask { MainActor.assumeIsolated { Amigos.eu.segura(false) } } }
        else if !v, fundo != .invalid { UIApplication.shared.endBackgroundTask(fundo); fundo = .invalid }
    }
    /// Os amigos que já são do PC da pessoa.
    func traz(_ l: [[String: String]]) async { await liga(); do { _ = try await Self.fala(["o": "traz", "l": l], em: ordem); await renova() } catch { Recado.eu.diz(Casa.motivo(error)) } }
    func larga(espera id: String) { manda(["o": "larga_espera", "id": id]) { Task { await Amigos.eu.renova() } } }
    func liga() async {
        if ligado || ligando || Casa.demo { return }; ligando = true; erro = ""; defer { ligando = false }
        await leva(); let meu = lido(), pasta = Pasta.dados.appendingPathComponent("amigos", isDirectory: true).path
        let ok: Int32 = await withCheckedContinuation { c in DispatchQueue.global(qos: .userInitiated).async { c.resume(returning: ov_liga(meu, pasta, { p in
            guard let p else { return }; let s = String(cString: p); DispatchQueue.main.async { MainActor.assumeIsolated { Amigos.eu.chegou(s) } }
        }, { n, tipo, id, lado in
            guard let id else { ov_fim(n, 0); return }; let i = String(cString: id), l = lado.map { String(cString: $0) } ?? "240"; DispatchQueue.main.async { MainActor.assumeIsolated { Amigos.eu.pediram(n, tipo, i, l) } }
        })) } }
        ligado = ok == 1
        if !ligado {
            if erro.isEmpty { erro = tr("I couldn't open the connection with your friends.", "Não consegui abrir a conexão com os amigos.") }
            // sem rede ao abrir o app, por exemplo: tenta de novo sozinho, cada vez com menos pressa
            falhas += 1; let espera = min(60, 5 * falhas); Task { try? await Task.sleep(for: .seconds(espera)); if UIApplication.shared.applicationState == .active { await liga() } }; return
        }
        falhas = 0; await contaGosto(); await renova(); if nome.isEmpty { poeNome(Perfil.eu.nome.isEmpty ? "iPhone" : Perfil.eu.nome) }; if cara.isEmpty != (Perfil.eu.foto == nil) { poeCara() }; contada = -1; conta()
    }
    /// O app voltou pra frente: as conexões que o iOS cortou são refeitas.
    func acorda() {
        let fora = saiu.map { Date.now.timeIntervalSince($0) } ?? 0; saiu = nil; if Casa.demo { return }
        if !ligado { if temAlgo { Task { await liga() } }; return }
        // parado por mais que uns segundos, o iOS fecha a porta por onde os amigos entram e ela não volta sozinha: abre outra, com a mesma identidade
        let usando = junto != nil || !com.isEmpty || Tocador.eu.tocando
        if fora > 20, !usando { Task { await refaz() } } else { manda(["o": "acorda"]) { Task { await Amigos.eu.renova() } } }
    }
    private func refaz() async {
        if refazendo { return }; refazendo = true; defer { refazendo = false }
        do { _ = try await Self.fala(["o": "renasce"], em: ordem); erro = ""; await leva(); await contaGosto(); await renova(); contada = -1; conta() } catch { ligado = false; await liga() }
    }
    /// O que mais toca aqui, pro amigo ver na página dele. Só vai com "ver o que estou ouvindo" ligado.
    private func contaGosto() async {
        let a = Acervo.eu, v = a.vezes, livre = a.musicas.filter { (v[$0.id] ?? 0) > 0 && !esconde.contains($0.id) && !esconde.contains("a:" + $0.p) }.sorted { (v[$0.id] ?? 0, $1.id) > (v[$1.id] ?? 0, $0.id) }; if livre.isEmpty { return }
        var al: [String: (Int, Musica)] = [:], ar: [String: Int] = [:]
        for x in livre { let q = v[x.id] ?? 0; if !x.al.isEmpty { al[x.k] = ((al[x.k]?.0 ?? 0) + q, al[x.k]?.1 ?? x) }; if !x.p.isEmpty { ar[x.p, default: 0] += q } }
        let e = { (x: Musica) in ["id": x.id, "t": x.t, "a": x.a, "al": x.al, "c": x.c, "s": x.s] as [String: Any] }
        _ = try? await Self.fala(["o": "gosto", "al": al.values.sorted { $0.0 > $1.0 }.prefix(12).map { e($0.1) }, "mu": livre.prefix(60).map(e), "ar": Array(ar.sorted { $0.value > $1.value }.prefix(40).map(\.key)), "mais": e(livre[0])], em: ordem)
    }
    /// A foto do perfil, pequena, pros amigos.
    func poeCara() { if ligado { mandaFoto(Perfil.eu.foto, ["o": "cara"]) } }
    private func mandaFoto(_ i: UIImage?, _ o: [String: Any]) {
        guard let i else { muda(o.merging(["de": ""]) { $1 }); return }
        let u = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg"); guard let b = Perfil.quadrada(i, 480).jpegData(compressionQuality: 0.82), (try? b.write(to: u)) != nil else { Recado.eu.diz(tr("I couldn't open that photo.", "Não consegui abrir essa foto.")); return }
        Task { do { _ = try await Self.fala(o.merging(["de": u.path]) { $1 }, em: ordem); await renova() } catch { Recado.eu.diz(Casa.motivo(error)) }; try? FileManager.default.removeItem(at: u) }
    }

    /// A biblioteca daqui, pra ponte saber o que é meu e o que pode sair.
    func leva() async {
        let l = Acervo.eu.musicas; if l.isEmpty { return }
        _ = try? await Self.fala(["o": "minha", "l": l.map { ["id": $0.id, "t": $0.t, "a": $0.a, "al": $0.al, "c": $0.c, "s": $0.s, "f": $0.f, "g": $0.gan] as [String: Any] }], em: ordem)
    }
    func bibliotecaMudou() { if ligado { Task { await leva(); await renova() } } }

    func renova() async {
        if renovando { deNovo = true; return }; renovando = true
        repeat { deNovo = false; if let o = try? await Self.fala(["o": "estado"]) { le(o) } } while deNovo
        renovando = false
    }
    private func le(_ o: [String: Any]) {
        let t = { (o: [String: Any], k: String) in o[k] as? String ?? "" }, n = { (o: [String: Any], k: String) in (o[k] as? NSNumber)?.doubleValue ?? 0 }, b = { (o: [String: Any], k: String) in o[k] as? Bool ?? false }, v = { (k: String) in o[k] as? [[String: Any]] ?? [] }
        Self.porta = "http://127.0.0.1:\(Int(n(o, "porta")))/\(t(o, "segredo"))"
        meuId = t(o, "eu"); nome = t(o, "nome"); mostra = b(o, "mostra"); empresta = b(o, "empresta"); estante = b(o, "estante"); esconde = Set(o["esconde"] as? [String] ?? []); com = o["com"] as? [String] ?? []
        espera = o["espera"] as? [String] ?? []
        l = v("amigos").map { a in
            let g = a["agora"] as? [String: Any]; let q = g.flatMap { t($0, "t").isEmpty ? nil : Ouvindo(t: t($0, "t"), a: t($0, "a"), c: t($0, "c").isEmpty ? "" : "am:" + t($0, "c"), s: n($0, "s"), d: n($0, "d"), toca: b($0, "toca")) }
            return Amigo(id: t(a, "id"), nome: t(a, "nome").isEmpty ? tr("Friend", "Amigo") : t(a, "nome"), visto: n(a, "visto"), vivo: b(a, "vivo"), agora: q, junto: a["junto"] as? Bool ?? true, estante: a["estante"] as? Bool ?? true, nega: b(a, "nega"), falta: b(a, "falta"), cara: t(a, "cara"), ult: (a["ult"] as? [String: Any]).map(musica), ultEm: n(a, "ult_em"),
                gostaAl: musicas((a["gosta"] as? [String: Any])?["al"]), gostaMu: musicas((a["gosta"] as? [String: Any])?["mu"]), gostaAr: (a["gosta"] as? [String: Any])?["ar"] as? [String] ?? [])
        }.sorted { ($0.vivo ? 1 : 0, $0.visto) > ($1.vivo ? 1 : 0, $1.visto) }
        listas = v("listas").map { x in
            let de = { (k: String) in x[k] as? [[String: Any]] ?? [] }
            let itens = de("l").compactMap { i -> ItemJunto? in
                guard let m = i["m"] as? [String: Any] else { return nil }; let q = (i["votos"] as? [NSNumber] ?? []).map(\.intValue)
                return ItemJunto(id: t(i, "u"), quem: t(i, "quem"), m: musica(m), nome: t(i, "nome"), em: n(i, "em"), tema: t(i, "tm"), votos: q.first ?? 0, precisa: q.last ?? 0, votei: b(i, "votei"), ouviu: i["ouviu"] as? [String] ?? [])
            }
            return ListaJunto(id: t(x, "id"), n: t(x, "n"), com: x["com"] as? [String] ?? [], l: itens, foto: t(x, "foto"), gente: de("gente").map { Pessoa(id: t($0, "id"), nome: t($0, "nome")) }, vi: n(x, "vi"), deixa: b(x, "deixa"),
                temas: de("temas").map { Tema(id: t($0, "u"), n: t($0, "n"), quem: t($0, "quem"), em: n($0, "em"), ate: n($0, "ate")) }, tema: t(x, "tema"), dito: de("dito").map { Comentario(id: t($0, "u"), item: t($0, "i"), quem: t($0, "quem"), t: t($0, "t"), em: n($0, "em")) })
        }
        conversa = v("conversa").map { x in Msg(id: t(x, "u"), com: t(x, "com"), meu: b(x, "meu"), t: t(x, "t"), re: t(x, "re"), em: n(x, "em"), lida: b(x, "lida"), foi: b(x, "foi"), m: (x["m"] as? [String: Any]).map(musica)) }
        feed = v("feed").map { Nota(quem: t($0, "quem"), k: t($0, "k"), t: t($0, "t"), lista: t($0, "id"), n: Int(n($0, "n")), em: n($0, "em")) }; feedVi = n(o, "fvi"); cara = t(o, "cara")
        let d = { (x: [String: Any]) in Dada(id: t(x, "id"), n: t(x, "n"), msg: t(x, "msg"), quem: t(x, "quem"), pode: b(x, "pode"), nova: b(x, "nova"), pede: b(x, "pede"), chegou: b(x, "chegou"), em: n(x, "em"), l: self.musicas(x["l"]), tem: Int(n(x, "tem"))) }
        dei = v("dei").map(d); ganhei = v("ganhei").map(d)
        if let j = junto { if l.first(where: { $0.id == j })?.vivo == true { caiu = nil } else if caiu == nil { caiu = .now } }
    }
    /// Uma música que veio da ponte: a minha, se eu também tenho; senão, a do amigo.
    private func musica(_ o: [String: Any]) -> Musica {
        let t = { (k: String) in o[k] as? String ?? "" }, n = { (k: String) in (o[k] as? NSNumber)?.doubleValue ?? 0 }, id = t("id")
        if o["meu"] as? Bool == true, let x = Acervo.eu.porId[id] { return x }
        let x = Musica(id: id, t: t("t"), ti: "", a: t("a"), p: t("a"), ps: [t("a")], al: t("al"), n: 0, s: n("s"), c: t("c").isEmpty ? "" : "am:" + t("c"), g: t("gn"), y: Int(n("y")), d: n("d"), f: t("f"), at: false, bi: 0, gan: n("g"), k: "amigo:" + t("dono"))
        fora[id] = x; return x
    }
    func musicas(_ v: Any?) -> [Musica] { (v as? [[String: Any]] ?? []).map(musica) }
    func amigo(_ id: String) -> Amigo? { l.first { $0.id == id } }
    func chama(_ id: String) -> String { if id == meuId { return tr("you", "você") }; if let a = amigo(id) { return a.nome }; for x in listas { if let g = x.gente.first(where: { $0.id == id }), !g.nome.isEmpty { return g.nome } }; return tr("a friend", "um amigo") }
    /// O nome no começo de uma frase.
    func Chama(_ id: String) -> String { id == meuId ? tr("You", "Você") : chama(id) }
    func naoLidas(_ id: String) -> Int { conversa.filter { $0.com == id && !$0.meu && !$0.lida }.count }
    var novas: Int { ganhei.filter { $0.nova || $0.pede }.count + conversa.filter { !$0.meu && !$0.lida }.count }

    // MARK: o que chega
    private func chegou(_ s: String) {
        guard let o = (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any], let k = o["k"] as? String else { return }
        let v = o["v"] as? [String: Any] ?? [:], t = o["v"] as? String ?? "", q = v["id"] as? String ?? "", n = v["n"] as? String ?? ""
        switch k {
        case "guarda": guarda(v)
        case "erro": erro = Self.diz(t)
        case "amigo_novo": Recado.eu.diz(tr("\(t) is now your friend", "\(t) agora é seu amigo")); UINotificationFeedbackGenerator().notificationOccurred(.success); pede()
        case "convite_morto": Recado.eu.diz(Self.diz(t)); pede()
        case "amigo_caiu": if t == junto, caiu == nil { caiu = .now }; pede()
        case "lista_nova": Recado.eu.diz(tr("New playlist with a friend: \(n)", "Playlist nova com um amigo: \(n)")); pede()
        case "msg": if q != aberta { let x = v["t"] as? String ?? "", m = v["m"] as? String ?? ""; Recado.eu.diz(chama(q) + ": " + (x.isEmpty ? m : x), tr("Open", "Abrir")) { Caminho.eu.vai(.conversa(q)) } }; pede()
        case "am_chama": chamado = (q, n); Recado.eu.diz(tr("\(chama(q)) is playing \(n) and called you", "\(chama(q)) está ouvindo \(n) e te chamou"), tr("Join", "Entrar")) { Amigos.eu.atende() }
        case "ganhei": Recado.eu.diz(tr("You got a playlist: \(n)", "Chegou uma playlist: \(n)")); pede()
        case "respondeu": Recado.eu.diz(v["sim"] as? Bool == true ? tr("\(chama(q)) kept \u{201C}\(n)\u{201D}", "\(chama(q)) guardou \u{201C}\(n)\u{201D}") : tr("\(chama(q)) didn't want \u{201C}\(n)\u{201D}", "\(chama(q)) não quis \u{201C}\(n)\u{201D}")); pede()
        case "guardando": let a = (v["q"] as? NSNumber)?.intValue ?? 0, b = (v["n"] as? NSNumber)?.intValue ?? 0; if b > 0, a < b { guardando[q] = (a, b) } else { guardando[q] = nil; pede() }
        case "pegou": pede()
        case "jam": if junto != nil { recebe(v) }
        case "jam_fim": larga(tr("Your friend ended it. Your queue is back", "Seu amigo encerrou. Sua fila voltou"))
        case "jam_gente": Recado.eu.diz(v["entrou"] as? Bool == true ? tr("\(chama(q)) is listening with you", "\(chama(q)) está ouvindo com você") : tr("\(chama(q)) left", "\(chama(q)) saiu")); contada = -1; conta(); pede()
        case "jam_poe":
            let m = musicas(v["l"]); if m.isEmpty { break }; if v["ja"] as? Bool == true { Tocador.eu.seguida(m) } else { Tocador.eu.noFim(m) }
            Recado.eu.diz(m.count == 1 ? tr("\(chama(q)) added \(m[0].t)", "\(chama(q)) pôs \(m[0].t) na fila") : tr("\(chama(q)) added \(m.count) songs", "\(chama(q)) pôs \(m.count) músicas na fila"))
        case "faz": Tocador.eu.obedece(v["c"] as? String ?? "", v["v"])
        default: pede()
        }
    }
    @ObservationIgnored private var pedindo = false
    /// Vários avisos seguidos viram uma leitura só.
    private func pede() { if pedindo { return }; pedindo = true; Task { try? await Task.sleep(for: .milliseconds(150)); pedindo = false; await renova() } }
    /// Um amigo quer o som ou a capa de uma música minha.
    private func pediram(_ n: UInt64, _ tipo: Int32, _ id: String, _ lado: String) {
        if tipo == 0 { Entrega.eu.som(n, id, at: Acervo.eu.porId[id]?.at ?? false, arq: Baixados.eu.arquivo(id)); return }
        Task { let b = try? await Casa.pede("/capa/\(id)/\(lado)"); if let b { b.withUnsafeBytes { _ = ov_dados(n, $0.bindMemory(to: UInt8.self).baseAddress, b.count, UInt64(b.count)) } }; ov_fim(n, b == nil ? 0 : 1) }
    }

    // MARK: contar o que toca aqui
    func conta() {
        if !ligado { return }; comentario(); contaJa?.cancel()
        contaJa = Task {
            try? await Task.sleep(for: .milliseconds(180)); if Task.isCancelled { return }; let t = Tocador.eu; if t.longe != nil || !t.fila.indices.contains(t.i) { return }
            let x = t.fila[t.i]; var o: [String: Any] = ["o": "toca", "e": ["id": x.id, "t": x.t, "a": x.a, "al": x.al, "c": x.c.hasPrefix("am:") ? String(x.c.dropFirst(3)) : x.c, "s": t.segundo, "d": Relogio.eu.dur, "i": t.i, "toca": t.tocando] as [String: Any]]
            if junto == nil, t.filaV != contada { contada = t.filaV; o["fila"] = t.fila.map(\.id) }; manda(o)
        }
    }

    // MARK: ouvir junto
    private struct Dele { var l: [Musica] = [], i = 0, s = 0.0, toca = false, em = Date.now; var pos: Double { s + (toca ? Date.now.timeIntervalSince(em) : 0) } }
    @ObservationIgnored private var dele = Dele()
    @ObservationIgnored private var antes: Tocador.Ponto?
    @ObservationIgnored private var parei = false
    @ObservationIgnored private var ajuste = Date.distantPast
    @ObservationIgnored private var tentou = 0
    @ObservationIgnored private var caiu: Date?
    @ObservationIgnored private var passo: Timer?
    private(set) var entrando: String?

    func entra(_ a: Amigo) async {
        if entrando != nil || junto == a.id { return }; entrando = a.id; defer { entrando = nil }; let t = Tocador.eu; if junto != nil { sai(quieto: true) }; if t.longe != nil { t.voltaPraCa() }
        do {
            let o = try await Self.fala(["o": "entra", "id": a.id]); antes = t.lugarDaqui(); junto = a.id; parei = false; caiu = nil; dele = Dele(); ajuste = .distantPast; tentou = 0; t.preparaJunto(); recebe(o)
            passo?.invalidate(); passo = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in MainActor.assumeIsolated { Amigos.eu.acompanha() } }
            Recado.eu.diz(tr("Listening with \(a.nome)", "Ouvindo com \(a.nome)"))
        } catch { Recado.eu.diz(Casa.motivo(error)) }
    }
    func sai(quieto: Bool = false) { if junto == nil { return }; manda(["o": "sai"]); larga(quieto ? "" : tr("You left. Your queue is back", "Você saiu. Sua fila voltou")) }
    /// Quem me ouve deixa de ouvir.
    func encerra() { manda(["o": "acaba"]) { Task { await Amigos.eu.renova() } } }
    private func larga(_ recado: String) {
        if junto == nil { return }; junto = nil; passo?.invalidate(); passo = nil; caiu = nil; Tocador.eu.devolve(antes); antes = nil; contada = -1; conta(); if !recado.isEmpty { Recado.eu.diz(recado) }; pede()
    }
    private func recebe(_ o: [String: Any]) {
        let nova = o["l"] != nil; if nova { dele.l = musicas(o["l"]) }
        if let i = (o["i"] as? NSNumber)?.intValue { dele.i = i; dele.s = (o["s"] as? NSNumber)?.doubleValue ?? 0; dele.toca = o["toca"] as? Bool ?? false; dele.em = .now }
        if nova, dele.l.indices.contains(dele.i) { Tocador.eu.segueFila(dele.l, dele.i, dele.pos, dele.toca && !parei, de: junto.map(chama) ?? "") }; acompanha()
    }
    /// De meio em meio segundo: a mesma música, no mesmo ponto, sem ficar mexendo à toa.
    private func acompanha() {
        if junto == nil { return }; if let c = caiu, Date.now.timeIntervalSince(c) > 20 { manda(["o": "sai"]); larga(tr("The connection with your friend dropped. Your queue is back", "A conexão com seu amigo caiu. Sua fila voltou")); return }
        let t = Tocador.eu; if parei || !dele.l.indices.contains(dele.i) { return }; let faz = Date.now.timeIntervalSince(ajuste), pos = dele.pos, dur = dele.l[dele.i].s
        if t.i != dele.i {
            // perto do fim, cada um passa sozinho pra próxima: espera antes de puxar
            let vizinha = abs(t.i - dele.i) == 1; if vizinha, Date.now.timeIntervalSince(dele.em) < 1.5, Relogio.eu.dur - t.segundo < 3 { return }; if t.i == dele.i + 1, dur > 0, pos > dur - 3, pos < dur + 6 { return }; if faz < 2 { return }
            ajuste = .now; tentou = 0; t.segueVai(dele.i, pos, dele.toca); return
        }
        if !dele.toca { if t.tocando { t.pausaAqui(seguindo: true) }; if abs(t.segundo - dele.s) > 0.4, faz > 1.5 { ajuste = .now; t.acerta(dele.s) }; return }
        if dur > 0, pos > dur - 1.5 { return }; if !t.tocando { ajuste = .now; t.segueVai(dele.i, pos, true); return }; if t.esperando { return }
        let d = abs(pos - t.segundo); if (d > 2 && faz > 1.5) || (d > 0.35 * Double(1 + min(4, tentou)) && faz > 3) { ajuste = .now; tentou += 1; t.acerta(pos + 0.06) } else if d < 0.2 { tentou = 0 }
    }
    /// A pessoa parou ou voltou aqui; o amigo segue ouvindo.
    func parou(_ v: Bool) { if junto == nil { return }; parei = v; if !v { ajuste = .distantPast; acompanha() } }
    func botao(_ c: String, _ v: Any = 0) { manda(["o": "manda", "c": c, "v": v]) }
    /// Escolher uma música ouvindo junto põe ela na fila do amigo.
    func poe(_ l: [Musica], ja: Bool) {
        guard let j = junto else { return }; let bons = l.filter { !$0.deAmigo || $0.donoAmigo == j }; if bons.isEmpty { Recado.eu.diz(tr("That one belongs to someone else, so it can't go here", "Essa é de outra pessoa: não dá pra pôr aqui")); return }
        let quem = chama(j); manda(["o": "poe_jam", "l": bons.map(\.id), "ja": ja]) { Recado.eu.diz(ja ? tr("Plays after this one, for both of you", "Toca depois desta, nos dois") : tr("In \(quem)'s queue", "Na fila de \(quem)")) }
    }

    // MARK: os botões da página
    func poeNome(_ v: String) { let s = String(v.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)); if s.isEmpty || !ligado { return }; nome = s; manda(["o": "nome", "v": s]) }
    func poeMostra(_ v: Bool) { mostra = v; manda(["o": "mostra", "v": v]) { Amigos.eu.conta() } }
    func poeEmpresta(_ v: Bool) { empresta = v; manda(["o": "empresta", "v": v]) }
    func poeEstante(_ v: Bool) { estante = v; manda(["o": "estante_liga", "v": v]) }
    func poeEsconde(_ id: String, _ v: Bool) { if v { esconde.insert(id) } else { esconde.remove(id) }; manda(["o": "esconde", "id": id, "v": v]) { Amigos.eu.conta() } }
    func convite() async -> String? { do { let v = try await Self.fala(["o": "convite"])["v"] as? String; convidei = .now; return v } catch { Recado.eu.diz(Casa.motivo(error)); return nil } }
    func aceita(_ v: String) async throws { let n = try await Self.fala(["o": "aceita", "v": v])["v"] as? String ?? ""; await renova(); Recado.eu.diz(n.isEmpty ? tr("Invite saved. You'll connect when you both have Overtone open", "Convite guardado. Vocês se ligam quando os dois abrirem o Overtone") : tr("You and \(n) are friends now", "Você e \(n) agora são amigos")) }
    func desfaz(_ id: String) { if junto == id { sai() }; manda(["o": "tira", "id": id]) { Task { await Amigos.eu.renova() } } }
    func novaLista(_ n: String, com: String, _ m: [Musica]) async -> String? { do { let o = try await Self.fala(["o": "nova_lista", "n": n, "com": com, "l": m.map(\.id)]); await renova(); return o["v"] as? String } catch { Recado.eu.diz(Casa.motivo(error)); return nil } }
    private func muda(_ o: [String: Any], _ recado: String = "") { manda(o) { if !recado.isEmpty { Recado.eu.diz(recado) }; Task { await Amigos.eu.renova() } } }
    func poe(_ m: [Musica], em x: ListaJunto) { muda(["o": "poe", "id": x.id, "l": m.map(\.id)], tr("Added to \(x.n)", "Entrou em \(x.n)")) }
    func tira(_ u: String, de id: String) { muda(["o": "tira_de", "id": id, "u": u]) }
    func apaga(_ x: ListaJunto) { muda(["o": "sai_de", "id": x.id]) }

    // MARK: o grupo
    func poe(_ m: [Musica], em x: ListaJunto, tema: String) { Task { do { let n = (try await Self.fala(["o": "poe_no", "id": x.id, "l": m.map(\.id), "tm": tema], em: ordem)["n"] as? NSNumber)?.intValue ?? 0; await renova(); if n < m.count { Recado.eu.diz(tr("Three songs each in this theme", "São três músicas de cada um neste tema")) } } catch { Recado.eu.diz(Casa.motivo(error)) } } }
    func comenta(_ x: ListaJunto, _ u: String, _ t: String) { muda(["o": "comenta", "id": x.id, "u": u, "t": t]) }
    func descomenta(_ x: ListaJunto, _ c: String) { muda(["o": "descomenta", "id": x.id, "u": c]) }
    func fazTema(_ x: ListaJunto, _ n: String) { muda(["o": "tema", "id": x.id, "n": n]) }
    func renomeia(_ x: ListaJunto, _ n: String) { muda(["o": "renomeia", "id": x.id, "n": n]) }
    func sempreToca(_ x: ListaJunto, _ v: Bool) { muda(["o": "deixa", "id": x.id, "v": v], v ? tr("Keeping locked copies on this iPhone", "Guardando cópias trancadas neste iPhone") : "") }
    func poeFoto(_ x: ListaJunto, _ i: UIImage?) { mandaFoto(i, ["o": "foto", "id": x.id]) }
    func poePessoa(_ id: String, em x: String) { muda(["o": "chama_pra", "id": x, "quem": id]) }
    func convite(de x: ListaJunto) async -> String? { do { let v = try await Self.fala(["o": "convite_de", "id": x.id])["v"] as? String; convidei = .now; return v } catch { Recado.eu.diz(Casa.motivo(error)); return nil } }
    /// Avisa quem está com o app aberto que a playlist vai tocar agora.
    func chamaTodos(_ x: ListaJunto) { Task { do { let n = (try await Self.fala(["o": "chama", "id": x.id])["n"] as? NSNumber)?.intValue ?? 0; Recado.eu.diz(n == 0 ? tr("Nobody has Overtone open right now", "Ninguém está com o Overtone aberto agora") : n == 1 ? tr("Called 1 friend", "Chamei 1 amigo") : tr("Called \(n) friends", "Chamei \(n) amigos")) } catch { Recado.eu.diz(Casa.motivo(error)) } } }
    func atende() { guard let c = chamado else { return }; chamado = nil; if let a = amigo(c.quem) { Task { await entra(a) } } }
    func viu(lista x: String) { muda(["o": "lista_viu", "id": x]) }
    func viuFeed(_ v: Double) { if v > feedVi { muda(["o": "feed_viu", "v": Int(v)]) } }
    /// Uma de cada pessoa por vez: quem pôs cinquenta não abafa quem pôs cinco.
    func justa(_ l: [ItemJunto]) -> [Musica] {
        var p = Dictionary(grouping: l, by: \.quem).mapValues { $0.shuffled().map(\.m) }, r: [Musica] = []
        while !p.isEmpty { for k in p.keys.shuffled() { if let m = p[k]?.popLast() { r.append(m) }; if p[k]?.isEmpty != false { p[k] = nil } } }; return r
    }
    /// Passou de meio minuto numa música de grupo: os outros veem que você ouviu.
    func ouviu(_ id: String) { if !ligado || !mostra { return }; for x in listas { for i in x.l where i.m.id == id && !i.ouviu.contains(meuId) { muda(["o": "ouvi", "id": x.id, "u": i.id]) } } }
    @ObservationIgnored private var jaDisse: Set<String> = []
    @ObservationIgnored private var naVez = ""
    /// Quando toca uma música que alguém comentou no grupo, o comentário aparece uma vez.
    private func comentario() {
        guard Tocador.eu.tocando, let x = Tocador.eu.atual, x.id != naVez else { return }; naVez = x.id
        for g in listas { for i in g.l where i.m.id == x.id { if let c = g.dito.last(where: { $0.item == i.id && $0.quem != meuId && !jaDisse.contains($0.id) }) { jaDisse.insert(c.id); Recado.eu.diz(chama(c.quem) + ": " + c.t); return } } }
    }

    // MARK: a conversa entre dois
    func fala(_ id: String, _ t: String, _ m: Musica? = nil, re: String = "") { var o: [String: Any] = ["o": "fala", "id": id, "t": t, "re": re]; if let m { o["m"] = m.id }; muda(o) }
    func leu(_ id: String) { if naoLidas(id) > 0 { muda(["o": "leu", "id": id]) } }
    /// Manda uma playlist minha. Com `pode`, o amigo escolhe se guarda no aparelho dele.
    func da(_ m: [Musica], _ n: String, _ msg: String, pra id: String, pode: Bool) { muda(["o": "da", "id": id, "n": n, "msg": msg, "l": m.filter { !$0.deAmigo }.map(\.id), "pode": pode], tr("Sent to \(chama(id))", "Mandei pra \(chama(id))")) }
    func recolhe(_ d: Dada) { muda(["o": "recolhe", "id": d.id]) }
    func dispensa(_ d: Dada) { muda(["o": "dispensa", "id": d.id]) }
    func responde(_ d: Dada, _ sim: Bool) { muda(["o": "responde", "id": d.id, "v": sim]) }
    func guardaAqui(_ d: Dada) { manda(["o": "guarda_dada", "id": d.id]) { Task { await Amigos.eu.renova() } } }
    func viu(_ d: Dada) { if d.nova { muda(["o": "viu", "id": d.id]) } }
    func estante(de id: String) async throws -> [Musica] { let l = musicas(try await Self.fala(["o": "estante_de", "id": id])["l"]); estantes[id] = l; return l }
    func pega(_ m: [Musica], de id: String) { muda(["o": "pega", "id": id, "l": m.map(\.id)], tr("Keeping it on this iPhone", "Guardando neste iPhone")) }
    /// O som de uma música de amigo.
    func som(_ x: Musica) -> URL? { Self.porta.isEmpty ? nil : URL(string: Self.porta + "/s/" + x.id) }

    /// A ponte fala português; quem usa o app em inglês lê em inglês.
    nonisolated static func diz(_ e: String) -> String {
        let p = e.replacingOccurrences(of: "O PC do seu amigo", with: "O aparelho do seu amigo").replacingOccurrences(of: "O outro PC", with: "O outro aparelho").replacingOccurrences(of: "deste PC", with: "deste iPhone")
        guard Lingua.en else { return p }
        return ["A conexão caiu no meio.": "The connection dropped halfway.", "A conexão caiu.": "The connection dropped.", "A conexão parou.": "The connection stalled.", "Aqui só entram músicas suas.": "Only your own songs can go here.", "Esse convite já foi usado ou passou de um dia.": "That invite was already used, or is more than a day old.", "Esse convite é seu: mande pro seu amigo.": "That invite is yours. Send it to your friend.", "Seu amigo ainda não abriu a estante dele.": "Your friend hasn't opened their shelf yet.", "Seu amigo deixou só ouvir.": "Your friend only lets you listen.", "Seu amigo desligou o ouvir junto.": "Your friend turned off listening together.", "Seu amigo recolheu a playlist.": "Your friend took the playlist back.", "Vocês já são amigos aqui.": "You're already friends here.", "Vocês não são mais amigos aqui.": "You're not friends here anymore.", "Acabou o espaço no disco?": "Is this iPhone out of space?", "Esse convite não está inteiro.": "That invite is missing a piece.", "Esse código não vale.": "That code isn't valid.", "Não consegui abrir a conexão com os amigos.": "I couldn't open the connection with your friends.", "O aparelho do seu amigo não está ligado agora.": "Your friend's device isn't on right now.", "O aparelho do seu amigo não respondeu.": "Your friend's device didn't answer.", "O outro aparelho respondeu errado.": "The other device gave a strange answer.", "Essa playlist não está mais aqui.": "That playlist isn't here anymore.", "Os amigos estão desligados.": "Friends are turned off.", "Não consegui abrir essa foto.": "I couldn't open that photo."][p] ?? tr("Something went wrong with that.", p)
    }

    /// Só pra ver as telas, com amigos inventados.
    func finge(vazio: Bool = false) {
        ligado = true; meuId = "eu"; nome = "Lia"; if vazio { return }; let a = Acervo.eu, m = a.mixes.first.map { a.m($0.l) } ?? [], q = { (n: Int) in m[n % max(1, m.count)] }; if m.count < 12 { return }
        let ja = Date.now.timeIntervalSince1970
        l = [Amigo(id: "a1", nome: "Theo", visto: 0, vivo: true, agora: Ouvindo(t: q(3).t, a: q(3).a, c: q(3).c, s: 71, d: q(3).s, toca: true), gostaAl: (0..<5).map { q($0 * 2) }, gostaMu: (0..<9).map(q), gostaAr: m.map(\.p)), Amigo(id: "a2", nome: "Nina", visto: ja - 5400, vivo: false, agora: nil, ult: q(7), ultEm: ja - 5400, gostaMu: (4..<11).map(q), gostaAr: m.map(\.p))]
        let itens = (0..<8).map { n in ItemJunto(id: "u\(n)", quem: ["eu", "a1", "a2"][n % 3], m: q(n + 2), em: ja - Double(n * 4000), tema: n > 5 ? "t1" : "", votos: n == 2 ? 1 : 0, precisa: 2, ouviu: n % 2 == 0 ? ["a1", "a2"] : []) }
        listas = [ListaJunto(id: "l1", n: "Road trip", com: ["a1", "a2"], l: itens, gente: [Pessoa(id: "eu", nome: "Lia"), Pessoa(id: "a1", nome: "Theo"), Pessoa(id: "a2", nome: "Nina")], vi: ja - 6000, temas: [Tema(id: "t1", n: "Songs for a rainy day", quem: "a1", em: ja - 9000, ate: ja + 300000)], tema: "t1", dito: [Comentario(id: "c1", item: "u1", quem: "a2", t: "This one on the coast road", em: ja - 900)])]; empresta = true; estante = true
        conversa = [Msg(id: "m1", com: "a1", meu: true, t: "", re: "", em: ja - 90000, lida: true, foi: true, m: q(5)), Msg(id: "m2", com: "a1", meu: true, t: "Thought of you", re: "", em: ja - 89990, lida: true, foi: true, m: nil), Msg(id: "m3", com: "a1", meu: false, t: "I hadn't heard it in years", re: "m1", em: ja - 80000, lida: true, foi: true, m: nil), Msg(id: "m4", com: "a1", meu: false, t: "Same mood", re: "", em: ja - 600, lida: false, foi: true, m: q(8))]
        feed = [Nota(quem: "a2", k: "pos", t: q(4).t, lista: "l1", n: 2, em: ja - 3000)]; estantes["a1"] = Array(a.musicas.prefix(60))
        ganhei = [Dada(id: "d1", n: "Songs for the rain", msg: "Start with the third one", quem: "a2", pode: true, nova: true, pede: true, chegou: true, em: Date.now.timeIntervalSince1970 - 9000, l: (4..<11).map(q), tem: 0)]
    }
}

/// Manda o som de uma música minha pra ponte, aos pedaços: do iPhone, se ela está aqui, ou do servidor.
final class Entrega: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    static let eu = Entrega()
    private var sessao: URLSession!
    private let trava = NSLock(), fila = DispatchQueue(label: "entrega", qos: .userInitiated)
    private var de: [Int: UInt64] = [:]
    override init() { super.init(); let c = URLSessionConfiguration.default; c.urlCache = nil; c.requestCachePolicy = .reloadIgnoringLocalCacheData; sessao = URLSession(configuration: c, delegate: self, delegateQueue: nil) }

    func som(_ n: UInt64, _ id: String, at: Bool, arq: URL?) {
        if let arq, !at { fila.async { self.doDisco(n, arq) }; return }
        // Atmos vai como estéreo: nem todo aparelho sabe abrir o original
        guard let u = Casa.url("/som/\(id)" + (at ? "?q=a" : "")) else { ov_fim(n, 0); return }
        let t = sessao.dataTask(with: u); trava.withLock { de[t.taskIdentifier] = n }; t.resume()
    }
    private func doDisco(_ n: UInt64, _ u: URL) {
        guard let f = try? FileHandle(forReadingFrom: u), let tam = try? f.seekToEnd() else { ov_fim(n, 0); return }; try? f.seek(toOffset: 0); defer { try? f.close() }
        while let b = try? f.read(upToCount: 256 << 10), !b.isEmpty { if poe(n, b, tam) == 0 { ov_fim(n, 0); return } }; ov_fim(n, 1)
    }
    private func poe(_ n: UInt64, _ b: Data, _ tam: UInt64) -> Int32 { b.withUnsafeBytes { ov_dados(n, $0.bindMemory(to: UInt8.self).baseAddress, b.count, tam) } }
    private func quem(_ t: URLSessionTask) -> UInt64? { trava.withLock { de[t.taskIdentifier] } }
    func urlSession(_ s: URLSession, dataTask t: URLSessionDataTask, didReceive r: URLResponse, completionHandler f: @escaping (URLSession.ResponseDisposition) -> Void) { f((r as? HTTPURLResponse)?.statusCode == 200 ? .allow : .cancel) }
    func urlSession(_ s: URLSession, dataTask t: URLSessionDataTask, didReceive b: Data) { guard let n = quem(t) else { return }; if poe(n, b, UInt64(max(0, t.response?.expectedContentLength ?? 0))) == 0 { t.cancel() } }
    func urlSession(_ s: URLSession, task t: URLSessionTask, didCompleteWithError e: Error?) { guard let n = trava.withLock({ de.removeValue(forKey: t.taskIdentifier) }) else { return }; ov_fim(n, e == nil ? 1 : 0) }
}
