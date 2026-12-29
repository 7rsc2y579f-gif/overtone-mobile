import AVFoundation
import CryptoKit
import MediaPlayer
import os
import SwiftUI

/// O que já está gravado e o que acontece em cada trecho, pra quem toca ler de outra linha.
private enum Banco {
    struct Tem { var id = "", tr: [Int: Trecho] = [:], fo: [Int: FolhaCena] = [:] }
    private static let v = OSAllocatedUnfairLock<Tem>(uncheckedState: Tem())
    static func mexe(_ f: (inout Tem) -> Void) { v.withLockUnchecked { f(&$0) } }
    static func trecho(_ id: String, _ n: Int) -> Trecho? { v.withLockUnchecked { $0.id == id ? $0.tr[n] : nil } }
    static func folha(_ id: String, _ n: Int) -> FolhaCena? { v.withLockUnchecked { $0.id == id ? $0.fo[n] : nil } }
}
private final class Chega: Sendable { private let v = OSAllocatedUnfairLock(initialState: false); func para() { v.withLock { $0 = true } }; var parou: Bool { v.withLock { $0 } } }

/// Um audiobook que já está gravado no servidor da pessoa.
struct LivroPronto: Identifiable { let id, t, a: String, capa: Bool, pecas: [Peca], caps: [CapLivro], dur: Double; var arte: String { "lvs:" + id } }

/// A estante, quem grava e quem toca os livros.
@MainActor @Observable final class Livros {
    static let eu = Livros()
    private(set) var l: [LivroMeu] = []
    /// Um livro é o dono do som agora.
    private(set) var ligado = false
    private(set) var quer = false
    private(set) var id = ""
    private(set) var vez = 0
    /// Falta gravar o trecho de agora.
    private(set) var espera = false
    private(set) var aviso = ""
    private(set) var adianta: (id: String, ate: Int)?
    private(set) var gravando: (id: String, vez: Int)?
    private(set) var temChave = !Gemini.chave.isEmpty
    private(set) var prontos: [LivroPronto] = []
    private(set) var cenas: [Int: FolhaCena] = [:]
    private(set) var sonoCap: Int?
    /// O segundo de agora, dentro do trecho. Só a barra olha pra ele.
    private(set) var seg = 0.0
    // abrir um arquivo
    private(set) var lendo: (p: Int, t: Int)?
    var novo: LivroAberto?
    private(set) var provando = ""

    @ObservationIgnored private var x: (String, TextoLivro)?
    @ObservationIgnored private var tenta: Date?
    @ObservationIgnored private var trabalha = false
    @ObservationIgnored private var cochilo: Task<Void, Never>?
    @ObservationIgnored private var relogio: Timer?
    @ObservationIgnored private var salvo = Date.now
    @ObservationIgnored private var perguntei: [String: Date] = [:]
    @ObservationIgnored private var amostra: AVAudioPlayer?
    @ObservationIgnored private var para: Chega?
    @ObservationIgnored private var fundo = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var arteJa: (String, MPMediaItemArtwork)?
    @ObservationIgnored private var aviseme: NSObjectProtocol?

    init() {
        if Casa.demo { return }
        l = ((try? FileManager.default.contentsOfDirectory(at: Pasta.livros, includingPropertiesForKeys: nil)) ?? []).compactMap { u in (try? Data(contentsOf: u.appendingPathComponent("livro.json"))).flatMap { try? JSONDecoder().decode(LivroMeu.self, from: $0) } }.sorted { $0.quando > $1.quando }
        aviseme = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: Leitor.eu.motorDele, queue: .main) { _ in MainActor.assumeIsolated { if Livros.eu.ligado, Livros.eu.quer { Leitor.eu.religa() } } }
    }

    // MARK: guardado
    nonisolated static func pasta(_ id: String) -> URL { Pasta.livros.appendingPathComponent(id, isDirectory: true) }
    nonisolated static func som(_ m: LivroMeu, _ t: Int) -> URL { let c = pasta(m.id).appendingPathComponent("\(t).caf"); return !m.pronto && FileManager.default.fileExists(atPath: c.path) ? c : pasta(m.id).appendingPathComponent("\(t).flac") }
    func meta(_ id: String) -> LivroMeu? { l.first { $0.id == id } }
    var atual: LivroMeu? { ligado ? meta(id) : nil }
    func texto(_ id: String) -> TextoLivro? {
        if x?.0 != id { guard let b = try? Data(contentsOf: Self.pasta(id).appendingPathComponent("texto.json")), let t = try? JSONDecoder().decode(TextoLivro.self, from: b), !t.tr.isEmpty else { return nil }; x = (id, t) }
        return x?.1
    }
    private func guarda(_ m: LivroMeu) { if !Casa.demo, let b = try? JSONEncoder().encode(m) { try? b.write(to: Self.pasta(m.id).appendingPathComponent("livro.json"), options: .atomic) } }
    private func mexe(_ id: String, salva: Bool = true, _ f: (inout LivroMeu) -> Void) { guard let i = l.firstIndex(where: { $0.id == id }) else { return }; var m = l[i]; f(&m); l[i] = m; if salva { guarda(m) } }
    func salva() { salvo = .now; if ligado, !espera, seg > 0 { let s = seg; mexe(id) { if abs($0.seg - s) > 0.05 { $0.pos = Date.now.timeIntervalSince1970 }; $0.seg = s } } else if let m = meta(id) { guarda(m) } }
    func ocupa(_ id: String) -> Int { Pasta.tamanho(Self.pasta(id)) }

    // MARK: pôr na estante
    /// `nome`: o título e o autor que o servidor já sabe, que valem mais que os de dentro do arquivo.
    func le(_ u: URL, nome: (t: String, a: String)? = nil) {
        let c = Chega(); para?.para(); para = c; lendo = (0, 0); aviso = ""
        Task {
            let r = await Task.detached(priority: .userInitiated) { () -> Result<LivroAberto, Error> in
                let pode = u.startAccessingSecurityScopedResource(); defer { if pode { u.stopAccessingSecurityScopedResource() } }
                return Result { try Leitura.abre(u) { p, t in Task { @MainActor in if Livros.eu.para === c, Livros.eu.lendo != nil { Livros.eu.lendo = (p, t) } }; return !c.parou } }
            }.value
            if para !== c { return }; lendo = nil; para = nil
            switch r { case .success(var o): if let nome { o.t = nome.t; if !nome.a.isEmpty { o.a = nome.a } }; novo = o; case .failure(let e): if !(e is CancellationError) { Recado.eu.diz((e as? Falha)?.texto ?? tr("I couldn't open this file.", "Não consegui abrir esse arquivo.")) } }
        }
    }
    func deixaDeLer() { para?.para(); para = nil; lendo = nil }
    /// O mesmo livro com os mesmos capítulos volta pro lugar que já tinha.
    func cria(_ v: LivroAberto, narra: String, fala: String, modelo: Int, tom: Int, mulher: Bool) async -> String? {
        // o mesmo livro pode já estar na estante, posto aqui ou em outro aparelho, com os capítulos escolhidos de outro jeito
        if Espelho.eu.velho { await Espelho.eu.corre(6) }
        let iguais = l.filter { !$0.pronto && Servidor.mesmo($0.t, $0.a, v.t, v.a) }, usado = iguais.first { !Espelho.eu.vazio($0) }
        if let m = usado { Recado.eu.diz(tr("It was already on your shelf, so you keep your place", "Ele já estava na sua estante, com o lugar onde você parou")); return m.id }
        let r = await Task.detached(priority: .userInitiated) { () -> (LivroMeu, Bool)? in
            let (x, caps) = Narra.monta(v.caps); if x.fr.isEmpty { return nil }; let id = Narra.chave(v.t + x.fr.map(\.t).joined()), d = Self.pasta(id)
            if FileManager.default.fileExists(atPath: d.appendingPathComponent("livro.json").path) { return (LivroMeu(id: id), true) }
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); var capa = false
            if let b = v.capa, let g = UIImage(data: b), g.size.width > 60, g.size.height > 60 {
                let k = min(1, 1080 / (g.size.height * g.scale)), t = CGSize(width: g.size.width * g.scale * k, height: g.size.height * g.scale * k), f = UIGraphicsImageRendererFormat(); f.scale = 1
                if let j = UIGraphicsImageRenderer(size: t, format: f).image(actions: { _ in g.draw(in: CGRect(origin: .zero, size: t)) }).jpegData(compressionQuality: 0.9) { capa = (try? j.write(to: d.appendingPathComponent("capa.jpg"))) != nil }
            }
            guard let b = try? JSONEncoder().encode(x), (try? b.write(to: d.appendingPathComponent("texto.json"), options: .atomic)) != nil else { return nil }
            return (LivroMeu(id: id, t: v.t, a: v.a, lang: v.lang, capa: capa, quando: Date.now.timeIntervalSince1970, modelo: modelo, narra: narra, fala: fala, caps: caps, ntr: x.tr.count, letras: x.fr.reduce(0) { $0 + $1.peso }, trecho: x.fr.first { $0.p > 0 }?.t ?? "", tom: tom, mulher: mulher), false)
        }.value
        guard let r else { Recado.eu.diz(tr("There was nothing left to read.", "Não sobrou nada pra ler.")); return nil }
        for m in iguais where m.id != r.0.id { apaga(m.id) }
        if !r.1 { guarda(r.0); l.insert(r.0, at: 0); Espelho.eu.conta() }; UserDefaults.standard.set([narra, fala], forKey: "vozes"); UserDefaults.standard.set(tom, forKey: "tom"); UserDefaults.standard.set(mulher, forKey: "vozMulher"); return r.0.id
    }
    /// Tira da estante, aqui e nos outros aparelhos.
    func apaga(_ q: String) { tira(q); Espelho.eu.saiu(q) }
    func tira(_ q: String) {
        if id == q { desliga(); id = "" }; if adianta?.id == q { adianta = nil }; if x?.0 == q { x = nil }; l.removeAll { $0.id == q }; if !Casa.demo { try? FileManager.default.removeItem(at: Self.pasta(q)) }
    }
    /// Solta o som gravado e fica com o livro e o lugar.
    func esvazia(_ q: String) { guard let m = meta(q) else { return }; if id == q { desliga() }; for t in m.gr.keys { try? FileManager.default.removeItem(at: Self.som(m, t)) }; mexe(q) { $0.gr = [:]; $0.solto = true }; if id == q { cenas = [:] } }

    // MARK: o que vem dos outros aparelhos
    func poe(_ m: LivroMeu) { guarda(m); l.append(m); l.sort { $0.quando > $1.quando } }
    /// Em que trecho a pessoa está nesse livro.
    func trechoDe(_ q: String) -> Int? { if ligado, q == id { return vez }; guard let m = meta(q), let b = try? Data(contentsOf: Self.pasta(q).appendingPathComponent("texto.json")) else { return nil }; return x?.0 == q ? x?.1.trecho(m.fr) : (try? JSONDecoder().decode(TextoLivro.self, from: b))?.trecho(m.fr) }
    /// O lugar mais novo ganha, e o gosto mais novo também, cada um por si. Quem está ouvindo aqui não sai do lugar.
    func acerta(_ q: String, _ d: [String: Any]) {
        guard let m = meta(q) else { return }; let n = Espelho.num, toca = ligado && quer && q == id, lugar = n(d["pos"]) > m.lu && !toca, gosto = n(d["mm"]) > m.mm; if !lugar, !gosto { return }
        mexe(q) {
            if gosto {
                $0.mm = n(d["mm"]); $0.marcas = (d["marcas"] as? [[String: Any]] ?? []).map { MarcaLivro(fr: Int(n($0["fr"])), t: $0["t"] as? String ?? "", seg: n($0["seg"])) }; $0.modelo = min(2, max(0, Int(n(d["modelo"]))))
                if let v = d["mulher"] as? Bool { $0.mulher = v }
                if d["tom"] is NSNumber { $0.tom = min(Narra.jeitos.count - 1, max(0, Int(n(d["tom"])))) }; if let v = d["narra"] as? String, !v.isEmpty { $0.narra = v }; if let v = d["fala"] as? String, !v.isEmpty { $0.fala = v }
            }
            if lugar { $0.pos = n(d["pos"]); $0.quando = max($0.quando, $0.pos); $0.fr = max(0, Int(n(d["fr"]))); $0.seg = max(0, n(d["seg"])); $0.ouvidas = Int(n(d["ouvidas"])); if let t = d["trecho"] as? String { $0.trecho = t } }
        }
        if lugar { l.sort { $0.quando > $1.quando }; if ligado, q == id, let m = meta(q), let x = texto(q) { Leitor.eu.larga(); vez = x.trecho(m.fr); seg = m.seg; naTelaBloqueada() } }
    }
    func chegou(_ q: String, _ t: Int, _ g: Gravado) { mexe(q) { $0.gr[t] = g }; entrou(q, t) }

    // MARK: os que já vêm gravados do servidor
    func buscaProntos() async {
        if Casa.demo || Casa.endereco.isEmpty { return }; guard let o = try? await Casa.json("/livros") else { return }
        prontos = (o["l"] as? [[String: Any]] ?? []).compactMap { v in
            guard let i = v["id"] as? String, !i.isEmpty, i.allSatisfy({ $0.isLetter || $0.isNumber }) else { return nil }; let (p, c) = Narra.pecas(v)
            return LivroPronto(id: i, t: v["t"] as? String ?? "", a: v["a"] as? String ?? "", capa: v["capa"] as? Bool ?? false, pecas: p, caps: c, dur: p.reduce(0) { $0 + $1.ate - $1.de })
        }
    }
    func pega(_ p: LivroPronto) -> String? {
        let q = Narra.chave("pronto " + p.id); if meta(q) != nil { return q }; if p.pecas.isEmpty { Recado.eu.diz(tr("The server couldn't read this audiobook.", "O servidor não conseguiu ler esse audiobook.")); return nil }
        func cap(_ k: Int) -> Int { max(0, (p.caps.firstIndex { $0.fr > k } ?? p.caps.count) - 1) }
        let x = TextoLivro(fr: p.pecas.enumerated().map { k, y in Frase(c: cap(k), p: 1, t: p.caps[cap(k)].t.isEmpty ? p.t : p.caps[cap(k)].t, n: max(1, Int((y.ate - y.de) * Narra.ritmo))) }, tr: Array(p.pecas.indices))
        try? FileManager.default.createDirectory(at: Self.pasta(q), withIntermediateDirectories: true); guard let b = try? JSONEncoder().encode(x), (try? b.write(to: Self.pasta(q).appendingPathComponent("texto.json"), options: .atomic)) != nil else { return nil }
        let m = LivroMeu(id: q, t: p.t, a: p.a, capa: p.capa, quando: Date.now.timeIntervalSince1970, caps: p.caps, ntr: p.pecas.count, letras: x.fr.reduce(0) { $0 + $1.peso }, trecho: x.fr[0].t, som: p.id, pecas: p.pecas); guarda(m); l.insert(m, at: 0); return q
    }
    /// Traz um pedaço. O que ficou bem pra trás sai do iPhone.
    private func traz(_ m: LivroMeu, _ t: Int) async throws {
        guard m.pecas.indices.contains(t) else { throw Gemini.Nao.outro("") }; let p = m.pecas[t], via = String(format: "/livros/pedaco?id=\(m.som)&i=\(p.i)&de=%.3f&ate=%.3f", p.de, p.ate)
        guard let b = try? await Casa.pede(via, espera: 90), b.starts(with: Array("fLaC".utf8)), (try? b.write(to: Self.som(m, t), options: .atomic)) != nil else { throw Gemini.Nao.outro(tr("The server didn't answer. I'll try again.", "O servidor não respondeu. Já tento de novo.")) }
        let velhos = id == m.id ? m.gr.keys.filter { $0 + 2 < vez } : []; for v in velhos { try? FileManager.default.removeItem(at: Self.som(m, v)) }
        mexe(m.id) { n in for v in velhos { n.gr[v] = nil }; n.gr[t] = Gravado(dur: p.ate - p.de, m: 0, ini: [0]) }; entrou(m.id, t)
    }

    // MARK: quem grava
    /// Um trecho por vez: o de agora, o seguinte, e os outros se a pessoa pediu pra adiantar.
    private func proximo() -> (String, Int)? {
        if ligado, quer, let m = meta(id), let t = (vez...(vez + 1)).first(where: { $0 < m.ntr && m.gr[$0] == nil }) { return (id, t) }
        guard let a = adianta, let m = meta(a.id) else { return nil }; let de = id == a.id ? vez : 0, ate = min(m.ntr, a.ate); return de < ate ? (de..<ate).first { m.gr[$0] == nil }.map { (a.id, $0) } : nil
    }
    private func acorda() { cochilo?.cancel(); if trabalha || Casa.demo { return }; trabalha = true; Task { await oficina() } }
    private func oficina() async {
        while true {
            guard let (q, t) = proximo() else { break }
            if let d = tenta, d > .now { let c = Task<Void, Never> { _ = try? await Task.sleep(for: .seconds(min(1800, max(0.1, d.timeIntervalSinceNow)))) }; cochilo = c; await c.value; continue }
            tenta = nil; gravando = (q, t); segura(true); cenaQuer(q, t)
            do { try await grava(q, t); aviso = "" }
            catch Gemini.Nao.espera(let s) { tenta = .now + s; aviso = tr("Google asked for a short pause. It goes on by itself.", "O Google pediu uma pausa curta, já continua.") }
            catch Gemini.Nao.cheio { adianta = nil; tenta = .now + min(1800, max(60, Cota.falta)); aviso = tr("Today's free requests are over.", "Os pedidos grátis de hoje acabaram.") }
            catch Gemini.Nao.chave(let m) { adianta = nil; tenta = .now + 86400; aviso = m }
            catch Gemini.Nao.outro(let m) { tenta = .now + 45; aviso = m }
            catch { tenta = .now + 45 }
            gravando = nil
        }
        if adianta != nil { adianta = nil }; trabalha = false; segura(false)
    }
    /// Pede ao iOS uns segundos a mais quando a pessoa sai do app no meio de uma gravação.
    private func segura(_ v: Bool) {
        if v, fundo == .invalid { fundo = UIApplication.shared.beginBackgroundTask { MainActor.assumeIsolated { Livros.eu.segura(false) } } } else if !v, fundo != .invalid { UIApplication.shared.endBackgroundTask(fundo); fundo = .invalid }
    }
    private func grava(_ q: String, _ t: Int) async throws {
        guard let m = meta(q) else { throw Gemini.Nao.outro("") }; if m.pronto { try await traz(m, t); return }
        if let veio = await Espelho.eu.busca(q, t) { if veio { return }; throw Gemini.Nao.espera(6) }
        guard let x = texto(q) else { throw Gemini.Nao.outro(tr("This book's text is gone.", "O texto do livro sumiu.")) }; let fr = Array(x.fr[x.faixa(t)]); let elas = m.mulher == true && fr.contains(where: \.f) ? await Gemini.mulheres(fr) : nil; let falas = Narra.falas(fr[...], elas: elas), dela = elas == nil ? m.fala : Gemini.dela; if falas.isEmpty { throw Gemini.Nao.outro(tr("There's nothing to read in this part.", "Esse trecho não tem o que ler.")) }
        let letras = Double(falas.reduce(0) { $0 + $1.1.count }); var ruim = Gemini.Nao.cheio, melhor: (m: Int, v: [Int16])?; func seg(_ v: [Int16]) -> Double { Double(v.count) / 24000 }
        // a voz escolhida primeiro; se ela bater o limite ou falhar, a próxima assume
        for i in [m.modelo] + (0..<3).filter({ $0 != m.modelo }) {
            if Cota.fora(i) || melhor.map({ seg($0.v) > letras / 32 }) ?? false { continue }
            do {
                let v = try await Gemini.pede(i, falas, m.narra, dela, m.lang, m.tom ?? 0); Cota.usou(i); if v.count > melhor?.v.count ?? 0 { melhor = (i, v) }; if seg(v) > letras / 26 { break }; ruim = .outro(tr("The recording came in half.", "A gravação veio pela metade."))
            } catch Gemini.Nao.cheio { Cota.usou(i, acabou: true) } catch Gemini.Nao.chave(let e) { throw Gemini.Nao.chave(e) }
            catch Gemini.Nao.espera(let s) { if case .espera(let a) = ruim { ruim = .espera(min(a, s)) } else { ruim = .espera(s) } } catch let e as Gemini.Nao { if case .espera = ruim {} else { ruim = e } }
        }
        guard let b = melhor, seg(b.v) > letras / 40 else { throw ruim }; let u = Self.pasta(q).appendingPathComponent("\(t).flac"), pesos = fr.map(\.peso)
        let g = await Task.detached(priority: .userInitiated) { () -> Gravado? in let v = b.v + [Int16](repeating: 0, count: 9600); return Self.escreve(v, u) ? Gravado(dur: Double(v.count) / 24000, m: b.m, ini: Narra.alinha(v, pesos)) : nil }.value
        guard let g else { throw Gemini.Nao.outro(tr("I couldn't save the recording. Is the iPhone full?", "Não consegui guardar a gravação. O iPhone está cheio?")) }; mexe(q) { $0.gr[t] = g }; entrou(q, t); Espelho.eu.conta()
    }
    nonisolated private static func escreve(_ v: [Int16], _ u: URL) -> Bool {
        let novo = u.deletingPathExtension().appendingPathExtension("novo.flac"); try? FileManager.default.removeItem(at: novo)
        do {
            // o arquivo só fecha quando sai do escopo
            try { let f = try AVAudioFile(forWriting: novo, settings: [AVFormatIDKey: kAudioFormatFLAC, AVSampleRateKey: 24000.0, AVNumberOfChannelsKey: 1, AVEncoderBitDepthHintKey: 16], commonFormat: .pcmFormatFloat32, interleaved: false)
                for a in stride(from: 0, to: v.count, by: 48000) { let n = min(48000, v.count - a); guard let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(n)), let p = b.floatChannelData?[0] else { throw Falha("") }; for i in 0..<n { p[i] = Float(v[a + i]) / 32768 }; b.frameLength = AVAudioFrameCount(n); try f.write(from: b) } }()
            try? FileManager.default.removeItem(at: u); try FileManager.default.moveItem(at: novo, to: u); return true
        } catch { try? FileManager.default.removeItem(at: novo); return false }
    }
    /// Chegou um trecho: quem estava esperando por ele começa a tocar.
    private func entrou(_ q: String, _ t: Int) {
        guard let m = meta(q), let g = m.gr[t] else { return }; Banco.mexe { if $0.id == q { $0.tr[t] = Trecho(u: Self.som(m, t), dur: g.dur, ini: g.ini) } }
        if ligado, quer, q == id, espera, t == vez, !Leitor.eu.ativo { toca(q, m.fr, m.seg > 0 ? m.seg : nil) }
    }
    /// Grava os próximos sem precisar estar ouvindo, até os pedidos do dia acabarem.
    func grava(naFrente q: String, _ v: Bool) { if v, let m = meta(q), let x = texto(q) { mexe(q) { $0.solto = false }; Espelho.eu.conta(); adianta = (q, min(m.ntr, x.trecho(m.fr) + 40)); tenta = nil; aviso = ""; acorda() } else { adianta = nil } }
    func tentaJa() { tenta = nil; aviso = ""; acorda() }
    func poeChave(_ v: String?) { let t = v?.trimmingCharacters(in: .whitespacesAndNewlines); Chaves.poe("voz", t?.isEmpty ?? true ? nil : t); temChave = !Gemini.chave.isEmpty; tentaJa() }

    // MARK: a cena
    /// Uma vez só por trecho, em segundo plano. A voz nunca espera por ela.
    private func cenaQuer(_ q: String, _ t: Int) {
        guard Elementos.eu.liga, !Casa.demo, let m = meta(q), !m.pronto, t < m.ntr, let x = texto(q) else { return }; if q == id, cenas[t] != nil { return }; let k = "\(q)/\(t)"; if let d = perguntei[k], d > .now { return }; perguntei[k] = .now + 600
        let u = Self.pasta(q).appendingPathComponent("\(t).cena.json"), fr = Array(x.fr[x.faixa(t)])
        Task {
            await Espelho.eu.cena(q, t); var f = (try? Data(contentsOf: u)).flatMap { try? JSONDecoder().decode(FolhaCena.self, from: $0) }?.limpa()
            if f == nil { f = await Gemini.cena(fr); if let f, meta(q) != nil, let b = try? JSONEncoder().encode(f) { try? b.write(to: u, options: .atomic) } }
            guard let f else { return }; perguntei[k] = nil; if q == id { cenas[t] = f; Banco.mexe { if $0.id == q { $0.fo[t] = f } } }
        }
    }
    /// Onde a história está agora.
    var cenaDeAgora: FolhaCena.Onde? { guard let m = atual, let x = texto(m.id), x.tr.indices.contains(vez) else { return nil }; return cenas[vez]?.cena(max(0, m.fr - x.tr[vez])) }

    // MARK: tocar
    func toca(_ q: String, _ f: Int, _ s: Double? = nil) {
        if Casa.demo { id = q; ligado = true; quer = true; return }
        guard let x = texto(q), let m0 = meta(q) else { Recado.eu.diz(tr("This book's text is gone.", "O texto do livro sumiu.")); return }; if !m0.pronto, !temChave, m0.gr.isEmpty, !Espelho.eu.gravado(q) { Caminho.eu.chaveVoz = true; return }
        let f = min(max(0, f), x.fr.count - 1), t = x.trecho(f); if ligado, id != q { salva() }; paraProva(); Tocador.eu.cede(); Tocador.eu.ligaSessao()
        if id != q || cenas.isEmpty { cenas = [:]; perguntei = [:]; Banco.mexe { $0 = .init(id: q, tr: Dictionary(uniqueKeysWithValues: m0.gr.map { ($0.key, Trecho(u: Self.som(m0, $0.key), dur: $0.value.dur, ini: $0.value.ini)) })) } }
        ligado = true; quer = true; id = q; vez = t; tenta = nil; aviso = ""; mexe(q) { $0.quando = Date.now.timeIntervalSince1970; $0.pos = $0.quando; $0.fr = f; $0.seg = s ?? 0 }; if let i = l.firstIndex(where: { $0.id == q }), i > 0 { l.insert(l.remove(at: i), at: 0) }
        let ini = s ?? m0.gr[t].flatMap { $0.ini.indices.contains(f - x.tr[t]) ? $0.ini[f - x.tr[t]] : 0 } ?? 0; seg = ini; cenaQuer(q, t)
        espera = !Leitor.eu.toca(t, ini, vel: Double(m0.vel) / 100, trechos: { Banco.trecho(q, $0) }, folha: { Banco.folha(q, $0) }, ultimo: m0.ntr - 1)
        // o arquivo sumiu do disco: grava de novo
        if espera { Leitor.eu.segura(); if m0.gr[t] != nil { mexe(q) { $0.gr[t] = nil } } }
        if relogio == nil { relogio = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in MainActor.assumeIsolated { Livros.eu.passa() } } }
        Tocador.eu.botoesDoLivro(true); naTelaBloqueada(); acorda()
    }
    /// Se faz tempo que não fala com o servidor, pergunta antes onde a pessoa parou nos outros aparelhos.
    func continua(_ q: String? = nil) { if !quer, Espelho.eu.velho { Task { await Espelho.eu.corre(1.5); if !quer || q != nil && q != id { continuaJa(q) } } } else { continuaJa(q) } }
    private func continuaJa(_ q: String?) { let k = q ?? (id.isEmpty ? l.first?.id ?? "" : id); if let m = meta(k) { toca(k, m.fr, m.seg > 0 ? m.seg : nil) } }
    func alterna() { pausa(quer) }
    func pausa(_ p: Bool) {
        if Casa.demo { quer = !p; return }; guard ligado, p == quer else { return }
        if p { quer = false; salva(); Leitor.eu.pausa(); naTelaBloqueada(); Espelho.eu.conta() } else if Espelho.eu.velho { Task { await Espelho.eu.corre(1.5); if ligado, !quer { volta() } } } else { volta() }
    }
    private func volta() { do { Tocador.eu.cede(); Tocador.eu.ligaSessao(); if !espera, Leitor.eu.continua() { quer = true; naTelaBloqueada(); acorda() } else { continua() } }
    }
    /// Uma música vai tocar: o livro guarda o lugar e sai.
    func desliga() { if !ligado { return }; salva(); ligado = false; quer = false; espera = false; sonoCap = nil; relogio?.invalidate(); relogio = nil; if !Casa.demo { Leitor.eu.larga() }; Tocador.eu.botoesDoLivro(false) }
    private func passa() {
        guard ligado, let p = Leitor.eu.lugar, let m = meta(id), let x = texto(id) else { return }; let faminto = Leitor.eu.faminto && quer; if faminto != espera { espera = faminto; naTelaBloqueada() }
        if p.fim { if quer { fim() }; return }; if !quer { return }
        let virou = p.tr != vez; vez = p.tr; seg = p.seg; let fx = x.faixa(vez), k = max(0, (m.gr[vez]?.ini.lastIndex { $0 <= p.seg + 0.05 }) ?? 0), f = min(fx.lowerBound + k, x.fr.count - 1)
        if f != m.fr || m.ouvidas == 0 || virou { let c = m.cap(f); mexe(id, salva: false) { $0.pos = Date.now.timeIntervalSince1970; $0.fr = f; $0.seg = p.seg; $0.ouvidas = max(1, x.fr[..<f].reduce(0) { $0 + $1.peso }); $0.trecho = x.fr[f].t }; naTelaBloqueada(); if let s = sonoCap, s != c { sonoCap = nil; pausa(true); return } }
        if virou { cenaQuer(id, vez); acorda() }; if m.gr[vez + 1] != nil { cenaQuer(id, vez + 1) }; if m.pronto { let o = x.fr[..<f].reduce(0) { $0 + $1.peso } + Int(p.seg * Narra.ritmo); if abs(o - m.ouvidas) > 100 { mexe(id, salva: false) { $0.ouvidas = o } } }
        if Date.now.timeIntervalSince(salvo) > 8 { salva() }
    }
    private func fim() { quer = false; seg = 0; mexe(id) { $0.ouvidas = $0.letras; $0.fr = 0; $0.seg = 0; $0.pos = Date.now.timeIntervalSince1970 }; Leitor.eu.larga(); naTelaBloqueada(); Recado.eu.diz(tr("The book is over", "O livro acabou")) }
    func pula(_ s: Double) {
        guard ligado, !espera, let m = meta(id), let x = texto(id) else { return }; var t = vez, p = seg + s
        if p < 0 { if t > 0, let g = m.gr[t - 1] { t -= 1; p = max(0, g.dur + p) } else { p = 0 } } else if p >= (m.gr[t]?.dur ?? 0) - 0.5 { t += 1; p = 0; if t >= m.ntr { return } }
        vai(t, p, m, x)
    }
    private func vai(_ t: Int, _ p: Double, _ m: LivroMeu, _ x: TextoLivro) { let k = m.gr[t]?.ini.lastIndex { $0 <= p + 0.05 } ?? 0; let eraPausa = !quer; toca(m.id, x.tr[t] + k, p); if eraPausa { pausa(true) } }
    func capitulo(_ d: Int) {
        guard let m = atual else { return }; let c = m.cap(m.fr), perto = m.pronto ? m.fr == m.caps[c].fr && seg < 6 : m.fr <= m.caps[c].fr + 1, k = d > 0 ? c + 1 : perto ? max(0, c - 1) : c; if m.caps.indices.contains(k) { toca(m.id, m.caps[k].fr) }
    }
    func velocidade(_ v: Int) { guard let m = atual ?? l.first else { return }; salva(); mexe(m.id) { $0.vel = v }; if ligado, quer, !espera { continua() } else if ligado, !espera { Leitor.eu.larga() } }
    func mulher(_ q: String, _ v: Bool) { UserDefaults.standard.set(v, forKey: "vozMulher"); mexe(q) { $0.mulher = v; $0.mm = Date.now.timeIntervalSince1970 }; acorda() }
    func jeito(_ q: String, _ i: Int) { let x = Narra.jeitos[i]; mexe(q) { $0.tom = i; $0.narra = x.2; $0.fala = x.3; $0.mm = Date.now.timeIntervalSince1970 }; acorda() }
    func escolhe(_ q: String, modelo: Int? = nil, narra: String? = nil, fala: String? = nil) { mexe(q) { if let modelo { $0.modelo = modelo }; if let narra { $0.narra = narra }; if let fala { $0.fala = fala }; $0.mm = Date.now.timeIntervalSince1970 }; if modelo != nil { tenta = nil }; acorda() }
    func dormeNoFim(_ v: Bool) { sonoCap = v ? atual.map { $0.cap($0.fr) } : nil }
    /// Marca a frase de agora, ou tira a marca dela.
    func marca() {
        guard let m = atual else { return }; let g = m.pronto ? seg : 0
        if let i = m.marcas.firstIndex(where: { $0.fr == m.fr && abs($0.seg - g) < 15 }) { mexe(m.id) { $0.marcas.remove(at: i); $0.mm = Date.now.timeIntervalSince1970 }; Recado.eu.diz(tr("Bookmark removed", "Marcador tirado")) }
        else { mexe(m.id) { $0.marcas.append(MarcaLivro(fr: m.fr, t: String(m.trecho.prefix(140)), seg: g)); $0.marcas.sort { ($0.fr, $0.seg) < ($1.fr, $1.seg) }; $0.mm = Date.now.timeIntervalSince1970 }; Recado.eu.diz(tr("Bookmarked", "Marcado aqui")) }
    }
    func tiraMarca(_ q: String, _ v: MarcaLivro) { mexe(q) { $0.marcas.removeAll { $0 == v }; $0.mm = Date.now.timeIntervalSince1970 } }

    // MARK: o tempo do capítulo
    /// Onde está e quanto dura o capítulo, na velocidade normal. O que não foi gravado ainda é conta pelas letras.
    func tempo() -> (s: Double, d: Double) {
        guard let m = atual, let x = texto(m.id), !m.caps.isEmpty else { return (0, 1) }; let c = m.cap(m.fr), a = m.caps[c].fr, z = c + 1 < m.caps.count ? m.caps[c + 1].fr : x.fr.count; if a >= z || m.fr < a { return (0, 1) }
        let r = Narra.ritmo, s = Double(x.fr[a..<min(z, m.fr)].reduce(0) { $0 + $1.peso }) / r + (m.pronto ? seg : 0); return (s, max(1, Double(x.fr[a..<z].reduce(0) { $0 + $1.peso }) / r))
    }
    func buscaNoCapitulo(_ s: Double) {
        guard let m = atual, let x = texto(m.id), !m.caps.isEmpty else { return }; let c = m.cap(m.fr), z = c + 1 < m.caps.count ? m.caps[c + 1].fr : x.fr.count; var falta = s * Narra.ritmo, f = m.caps[c].fr
        while f + 1 < z, falta >= Double(x.fr[f].peso) { falta -= Double(x.fr[f].peso); f += 1 }; toca(m.id, f, m.pronto ? max(0, falta / Narra.ritmo) : nil)
    }
    func naTelaBloqueada() {
        guard let m = atual, !Casa.demo else { return }; let t = tempo(), v = Double(m.vel) / 100, c = MPNowPlayingInfoCenter.default()
        var o: [String: Any] = [MPMediaItemPropertyTitle: m.nomeCap, MPMediaItemPropertyArtist: m.a.isEmpty ? m.t : m.a, MPMediaItemPropertyAlbumTitle: m.t, MPMediaItemPropertyPlaybackDuration: t.d, MPNowPlayingInfoPropertyElapsedPlaybackTime: t.s, MPNowPlayingInfoPropertyPlaybackRate: quer && !espera ? v : 0, MPNowPlayingInfoPropertyDefaultPlaybackRate: v]
        if let a = arteJa, a.0 == m.arte { o[MPMediaItemPropertyArtwork] = a.1 } else if m.capa { let k = m.arte; Task { if let g = await Capas.eu.pega(k, 720), arteJa?.0 != k { arteJa = (k, Tocador.arte(g)); naTelaBloqueada() } } }
        c.nowPlayingInfo = o; c.playbackState = quer ? .playing : .paused
    }

    // MARK: provar uma voz
    /// Uma frase curta na voz escolhida. Fica guardada: ouvir de novo não gasta nada.
    func prova(_ v: String, _ m: Int) {
        if provando == v { paraProva(); return }; if !temChave { Caminho.eu.chaveVoz = true; return }; paraProva(); provando = v; let u = Pasta.livros.appendingPathComponent("prova_\(v)_\(m).caf")
        Task {
            if !FileManager.default.fileExists(atPath: u.path) {
                let t = tr("The rain began a little after six. She stopped at the blue door and, for a moment, forgot why she had come back.", "A chuva começou um pouco depois das seis. Ela parou diante da porta azul e, por um instante, esqueceu por que tinha voltado.")
                let k = v.hasPrefix("jeito") ? Int(v.dropFirst(5)) : nil, x = k.map { Narra.jeitos[$0] }
                let l: [(Bool, String, Bool)] = k == nil ? [(false, t, false)] : [(false, tr("He pushed the door and the cold came in with him.", "Ele empurrou a porta e o frio entrou junto."), false), (true, tr("There is still some tea left, if you want it.", "Ainda sobrou um pouco de chá, se você quiser."), false), (false, tr("Nobody answered. On the stairs, someone was coming up slowly.", "Ninguém respondeu. Na escada, alguém subia devagar."), false), (true, tr("Put out the light! Now!", "Apaga essa luz! Agora!"), false)]
                do { let s = try await Gemini.pede(m, l, x?.2 ?? v, x?.3 ?? v, Lingua.en ? "en" : "pt", k ?? 0); Cota.usou(m); _ = await Task.detached { Self.escreve(s, u) }.value }
                catch { var a = tr("I couldn't reach Google.", "Não consegui falar com o Google."); switch error as? Gemini.Nao { case .cheio: Cota.usou(m, acabou: true); a = tr("This voice's free requests are over for today.", "Os pedidos grátis dessa voz acabaram por hoje."); case .espera(let s): a = tr("Google asked to wait \(Int(s)) seconds.", "O Google pediu pra esperar \(Int(s)) segundos."); case .chave(let t), .outro(let t): a = t; case nil: break }; Recado.eu.diz(a); if provando == v { provando = "" }; return }
            }
            guard provando == v else { return }; pausa(true); Tocador.eu.cede(); Tocador.eu.ligaSessao(); guard let p = try? AVAudioPlayer(contentsOf: u) else { provando = ""; return }; amostra = p; p.play(); try? await Task.sleep(for: .seconds(p.duration + 0.2)); if amostra === p { paraProva() }
        }
    }
    func paraProva() { amostra?.stop(); amostra = nil; if !provando.isEmpty { provando = "" } }

    /// Só pra ver as telas, com um livro inventado.
    #if DEBUG
    func provaPoe(_ q: String, _ t: Int, _ v: [Int16]) { guard let m = meta(q), let x = texto(q), Self.escreve(v, Self.som(m, t)) else { return }; mexe(q) { $0.gr[t] = Gravado(dur: Double(v.count) / 24000, m: 0, ini: Narra.alinha(v, x.fr[x.faixa(t)].map(\.peso))) }; entrou(q, t) }
    #endif
    func finge(abre: Bool) {
        let ps = ["A chuva começou um pouco depois das seis, fina, quase sem barulho.", "Anna parou diante da porta azul e, por um instante, esqueceu por que tinha voltado.", "— Quem está aí? — perguntou uma voz do outro lado.", "Ela não respondeu. Ouviu os passos no corredor, lentos, e depois o trinco girando devagar.", "— Eu sabia que você viria — disse o velho, sem levantar os olhos. — Entre, o chá ainda está quente.", "A sala cheirava a madeira e papel antigo. Lá fora, o vento empurrava a chuva contra os vidros."]
        let en = ["The rain began a little after six, thin, almost without a sound.", "Anna stopped at the blue door and, for a moment, forgot why she had come back.", "“Who's there?” asked a voice from the other side.", "She didn't answer. She heard the footsteps in the hallway, slow, and then the latch turning.", "“I knew you would come,” said the old man, without raising his eyes. “Come in, the tea is still hot.”", "The room smelled of wood and old paper. Outside, the wind pushed the rain against the windows."]
        let p = Lingua.en ? en : ps, (t, c) = Narra.monta((1...9).map { k in Capitulo(t: tr("Chapter \(k)", "Capítulo \(k)"), p: Array(repeating: p, count: 14).flatMap { $0 }) }); x = ("demo", t)
        let nomes = [("demo", tr("The Blue Door", "A porta azul"), "V. Morozov"), ("d2", tr("Winter Letters", "Cartas de inverno"), "I. Petrov"), ("d3", tr("The Last Station", "A última estação"), "N. Orlov"), ("d4", tr("Salt and Snow", "Sal e neve"), "E. Volkov")]
        l = nomes.enumerated().map { i, n in LivroMeu(id: n.0, t: n.1, a: n.2, lang: "en", capa: i != 2, quando: 10 - Double(i), fr: c[2].fr + 5, marcas: [MarcaLivro(fr: c[1].fr + 3, t: p[2])], gr: [0: Gravado(dur: 300), 1: Gravado(dur: 300), 2: Gravado(dur: 300)], caps: c, ntr: t.tr.count, letras: t.fr.reduce(0) { $0 + $1.peso }, ouvidas: i == 3 ? 0 : t.fr[..<(c[2].fr + 5)].reduce(0) { $0 + $1.peso }, trecho: t.fr[c[2].fr + 5].t) }
        prontos = [LivroPronto(id: "s1", t: tr("The Gardener", "O jardineiro"), a: "M. Levin", capa: true, pecas: [], caps: [], dur: 21600), LivroPronto(id: "s2", t: tr("Two Rivers", "Dois rios"), a: "A. Belov", capa: true, pecas: [], caps: [], dur: 30200)]
        temChave = true; id = "demo"; vez = t.trecho(c[2].fr + 5); cenas[vez] = FolhaCena(cenas: [.init(i: 0, lugar: "corredor", fundo: "chuva", dentro: true)], sons: [.init(i: 3, p: 0.4, som: "passos", n: 3), .init(i: 8, p: 0.5, som: "porta", n: 1)]); if abre { ligado = true; quer = true }
    }
}

/// Parar sozinho: daqui a uns minutos, ou no fim da música ou do capítulo. O som vai sumindo antes de parar.
@MainActor @Observable final class Sono {
    static let eu = Sono()
    private(set) var ate: Date?
    private(set) var noFim = false
    @ObservationIgnored private var t: Task<Void, Never>?
    static let minutos = [10, 20, 30, 45, 60, 90]
    var ligado: Bool { ate != nil || noFim || Livros.eu.sonoCap != nil }
    func poe(_ m: Int) {
        tira(); ate = .now + Double(m) * 60; Recado.eu.diz(tr("Stops in \(m) minutes", "Para em \(m) minutos"))
        t = Task { try? await Task.sleep(for: .seconds(Double(m) * 60)); if Task.isCancelled { return }; ate = nil; if Livros.eu.ligado { Livros.eu.pausa(true) } else { await Tocador.eu.adormece() } }
    }
    func fim() { tira(); if Livros.eu.ligado { Livros.eu.dormeNoFim(true); Recado.eu.diz(tr("Stops at the end of the chapter", "Para no fim do capítulo")) } else { noFim = true; Recado.eu.diz(tr("Stops at the end of the song", "Para no fim da música")) } }
    func tira() { t?.cancel(); t = nil; ate = nil; noFim = false; Livros.eu.dormeNoFim(false) }
}
struct MenuSono: View {
    var body: some View {
        let s = Sono.eu
        if s.ligado { Section(s.ate.map { tr("Stops at \($0.formatted(date: .omitted, time: .shortened))", "Para às \($0.formatted(date: .omitted, time: .shortened))") } ?? tr("Stops at the end", "Para no fim")) { Button(role: .destructive) { s.tira() } label: { Label { Text(tr("Turn off", "Desligar")) } icon: { Image("x") } } } }
        Section(tr("Stop playing in", "Parar de tocar em")) { ForEach(Sono.minutos, id: \.self) { m in Button(tr("\(m) minutes", "\(m) minutos")) { s.poe(m) } }; Button(Livros.eu.ligado ? tr("End of the chapter", "Fim do capítulo") : tr("End of the song", "Fim da música")) { s.fim() } }
    }
}
