import AVFoundation
import MediaPlayer
import SwiftUI

/// Os segundos mudam o tempo todo. Ficam separados pra só a barra se redesenhar.
@MainActor @Observable final class Relogio {
    static let eu = Relogio()
    var seg: Double = 0
    var dur: Double = 0
}

/// Quem toca. Quando o som está em outro aparelho, os mesmos botões mandam nele.
@MainActor @Observable final class Tocador {
    static let eu = Tocador()

    // o que toca neste iPhone
    private(set) var fila: [Musica] = []
    private(set) var i = 0
    private(set) var tocando = false
    private(set) var esperando = false { didSet { if esperando { vigia() } } }
    private(set) var de = ""
    private(set) var saida = ""
    private(set) var misturado = false
    private(set) var repete = UserDefaults.standard.integer(forKey: "repete")
    var infinito = UserDefaults.standard.object(forKey: "infinito") as? Bool ?? true { didSet { UserDefaults.standard.set(infinito, forKey: "infinito"); if infinito { Task { await estica() } } } }
    var transicao = UserDefaults.standard.bool(forKey: "transicao") { didSet { UserDefaults.standard.set(transicao, forKey: "transicao"); solta() ; prepara() } }
    // o outro aparelho, quando é ele que está na tela
    private(set) var longe: Aparelho?
    private(set) var filaLonge: [Musica] = []

    @ObservationIgnored private var a = AVQueuePlayer()
    @ObservationIgnored private var b = AVQueuePlayer()
    @ObservationIgnored private var dono: [ObjectIdentifier: Int] = [:]          // de que lugar da fila é cada item
    @ObservationIgnored private var olhos: [NSKeyValueObservation] = []
    @ObservationIgnored private var tique: Any?
    @ObservationIgnored private var avisos: [NSObjectProtocol] = []
    @ObservationIgnored private var antes: [Musica] = []
    @ObservationIgnored private var ouvidos = 0.0
    @ObservationIgnored private var contou = false
    @ObservationIgnored private var contouFora = false
    @ObservationIgnored private var desde = Date.now
    @ObservationIgnored private var ultimo = 0.0
    @ObservationIgnored private var cruza: Timer?
    @ObservationIgnored private var esticando = false
    @ObservationIgnored private var buscando = false
    @ObservationIgnored private var falhas = 0
    @ObservationIgnored private var ligouSessao = false
    @ObservationIgnored private var voltaSozinho = false
    @ObservationIgnored private var relogioLonge: Timer?
    @ObservationIgnored private(set) var filaV = 0

    // MARK: o que a tela mostra
    var mostra: [Musica] { longe == nil ? fila : filaLonge }
    var lugar: Int { longe?.i ?? i }
    var atual: Musica? { let f = mostra, n = lugar; if let l = longe, !(f.indices.contains(n) && f[n].id == l.id) { return Acervo.eu.porId[l.id] }; return f.indices.contains(n) ? f[n] : nil }
    var anda: Bool { longe?.toca ?? tocando }
    /// As que já passaram nesta fila, da mais nova pra mais velha.
    var passadas: [(Int, Musica)] { let f = mostra, n = min(lugar, f.count); return n > 0 ? (max(0, n - 50)..<n).reversed().map { ($0, f[$0]) } : [] }
    var seguem: [(Int, Musica)] { let f = mostra, n = lugar + 1; return n < f.count ? Array(zip(n..<min(f.count, n + 200), f[n..<min(f.count, n + 200)])) : [] }
    var repetindo: Int { longe?.rep ?? repete }

    init() {
        for p in [a, b] { p.automaticallyWaitsToMinimizeStalling = true; p.allowsExternalPlayback = false; p.actionAtItemEnd = .advance }
        observa(); comandos()
        let c = NotificationCenter.default
        avisos.append(c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { n in
            let t = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init), o = AVAudioSession.InterruptionOptions(rawValue: n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
            MainActor.assumeIsolated { Tocador.eu.interrompeu(t, o.contains(.shouldResume)) }
        })
        avisos.append(c.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { n in
            let r = (n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            MainActor.assumeIsolated { Tocador.eu.leSaida(); if r == .oldDeviceUnavailable { Livros.eu.pausa(true); Tocador.eu.pausaAqui() } }
        })
        avisos.append(c.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main) { n in let o = (n.object as? AVPlayerItem).map(ObjectIdentifier.init); MainActor.assumeIsolated { Tocador.eu.acabou(o) } })
        avisos.append(c.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Tocador.eu.falhou() } })
    }

    // MARK: sessão e saídas
    func ligaSessao() {
        let s = AVAudioSession.sharedInstance()
        if !ligouSessao { try? s.setCategory(.playback, mode: .default, policy: .longFormAudio); try? s.setSupportsMultichannelContent(true); ligouSessao = true }
        try? s.setActive(true); leSaida()
    }
    private func leSaida() { let p = AVAudioSession.sharedInstance().currentRoute.outputs.first; saida = p.map { $0.portType == .builtInSpeaker ? tr("iPhone speaker", "Alto-falante") : $0.portName } ?? ""; Ligados.eu.conta() }
    private func interrompeu(_ t: AVAudioSession.InterruptionType?, _ volta: Bool) {
        if Livros.eu.ligado { if t == .began { voltaSozinho = Livros.eu.quer; Livros.eu.pausa(true) } else if t == .ended, voltaSozinho { voltaSozinho = false; if volta { Livros.eu.pausa(false) } }; return }
        if t == .began { voltaSozinho = tocando; if tocando { tocando = false; conta(); if Amigos.eu.junto != nil { Amigos.eu.parou(true) } } } else if t == .ended, voltaSozinho { voltaSozinho = false; if volta { tocaAqui() } }
    }

    // MARK: fila deste iPhone
    /// O som de uma música: do iPhone, do amigo ou do servidor.
    static func pedaco(_ x: Musica) -> AVURLAsset? {
        if let u = Baixados.eu.arquivo(x.id) { return AVURLAsset(url: u) }
        if x.deAmigo { return Amigos.eu.som(x).map { AVURLAsset(url: $0) } }
        let q = Rede.eu.qualidade; guard let u = Casa.url("/som/\(x.id)" + (q == .original ? "" : "?q=\(q.rawValue)")) else { return nil }
        // o endereço não tem extensão: diz pro iOS que tipo de som é
        let tipo = q != .original ? "audio/mp4" : x.f.hasPrefix("FLAC") ? "audio/flac" : x.f.hasPrefix("MP3") ? "audio/mpeg" : "audio/mp4"
        return AVURLAsset(url: u, options: [AVURLAssetOverrideMIMETypeKey: tipo])
    }
    private func item(_ n: Int) -> AVPlayerItem? {
        guard fila.indices.contains(n) else { return nil }; let x = fila[n]; guard let v = Self.pedaco(x) else { return nil }
        let p = AVPlayerItem(asset: v); p.allowedAudioSpatializationFormats = .monoStereoAndMultichannel; p.preferredForwardBufferDuration = 0; if Equaliza.eu.liga, !x.at { Equaliza.poe(p) }
        let ini = Amigos.eu.junto == nil ? Habito.eu.comeco(x.id) : 0; if ini > 0, ini < x.s - 20 { p.seek(to: CMTime(seconds: ini, preferredTimescale: 600), completionHandler: nil) }
        dono[ObjectIdentifier(p)] = n; return p
    }
    /// Ligou o equalizador: vale já pra que está tocando.
    func trocaEq() { if Equaliza.eu.liga { for p in a.items() + b.items() { if let n = dono[ObjectIdentifier(p)], fila.indices.contains(n), !fila[n].at { Equaliza.poe(p) } } } }
    /// Volume parelho: as gravadas muito alto descem um pouco.
    private func ganho(_ n: Int) -> Float { guard fila.indices.contains(n), UserDefaults.standard.object(forKey: "parelho") as? Bool ?? true else { return 1 }; return Float(min(1, pow(10, fila[n].gan / 20))) }

    func toca(_ l: [Musica], _ n: Int = 0, de: String = "", s: Double = 0, ja: Bool = true, misturado m: Bool = false, antes o: [Musica]? = nil) {
        if l.isEmpty { return }; let n = min(max(0, n), l.count - 1)
        if Amigos.eu.junto != nil { if ja { Amigos.eu.poe([l[n]], ja: true) }; return }
        if let d = longe { self.de = de; Ligados.eu.manda("fila", ["l": l.filter { !$0.deAmigo }.map(\.id), "i": l[..<n].filter { !$0.deAmigo }.count, "s": s, "toca": true], d); return }
        fila = l; i = n; self.de = de; misturado = m; antes = o ?? []; filaV += 1; comeca(s, ja)
        Task { await estica() }
    }
    func mistura(_ l: [Musica], de: String = "") { if l.isEmpty { return }; Task { let r = await Acervo.eu.espalha(Habito.eu.semCansadas(l)); toca(r, 0, de: de, misturado: true, antes: l) } }

    /// Duas playlists numa só: cada uma no ritmo do tamanho dela, e as que se emendam bem ficam perto.
    func junta(_ a: [Musica], _ b: [Musica], de: String) {
        Task {
            let ja = Set(a.map(\.id)), h = Habito.eu, x = await Acervo.eu.espalha(h.semCansadas(a)), y = await Acervo.eu.espalha(h.semCansadas(b.filter { !ja.contains($0.id) })); var r: [Musica] = [], i = 0, j = 0
            while i < x.count || j < y.count { if j >= y.count || i < x.count && Double(i) / Double(x.count) <= Double(j) / Double(y.count) { r.append(x[i]); i += 1 } else { r.append(y[j]); j += 1 } }
            toca(r, 0, de: de, misturado: true, antes: a + b.filter { !ja.contains($0.id) })
        }
    }

    private func comeca(_ s: Double, _ ja: Bool) {
        cruza?.invalidate(); cruza = nil; b.pause(); b.removeAllItems(); a.pause(); a.removeAllItems(); dono = [:]
        dita = false; ouvidos = 0; contou = false; contouFora = false; desde = Date.now.addingTimeInterval(-s); ultimo = s; Relogio.eu.seg = s; Relogio.eu.dur = atualAqui?.s ?? 0
        guard let p = item(i) else { tocando = false; conta(); return }
        a.insert(p, after: nil); a.volume = ganho(i)
        if s > 0.5 { buscando = true; a.seek(to: CMTime(seconds: s, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { _ in Task { @MainActor in Tocador.eu.buscando = false } } }
        if ja { Livros.eu.desliga(); ligaSessao(); a.play() }; tocando = ja; esperando = ja; prepara(); conta(); capaNaTela()
    }
    /// A que soa neste iPhone agora, se estiver tocando.
    var soaAqui: Musica? { tocando && longe == nil ? atualAqui : nil }
    private var atualAqui: Musica? { fila.indices.contains(i) ? fila[i] : nil }
    /// Qual vem depois, contando a repetição.
    private var proximo: Int? {
        if fila.isEmpty { return nil }; let repete = Amigos.eu.junto == nil ? self.repete : 0; if repete == 2 { return i }
        let l = Array(fila.indices.dropFirst(i + 1)) + (repete == 1 ? Array(fila.indices.prefix(i + 1)) : [])
        return tunel ? l.first { Baixados.eu.arquivo(fila[$0].id) != nil } : l.first
    }
    /// Sem sinal, a fila segue só com as que estão neste iPhone. As outras ficam no lugar, esperando.
    private(set) var tunel = false
    @ObservationIgnored private var pulou: [Musica] = []
    @ObservationIgnored private var vez = 0
    /// Parada esperando a rede por tempo demais: segue com uma que já está no iPhone, se tiver.
    private func vigia() {
        vez += 1; let k = vez, x = atualAqui
        Task { try? await Task.sleep(for: .seconds(tunel || !Rede.eu.temRede ? 4 : 9)); if k == vez, esperando, tocando, longe == nil, atualAqui == x, let x, Baixados.eu.arquivo(x.id) == nil, fila.dropFirst(i + 1).contains(where: { Baixados.eu.arquivo($0.id) != nil }) { falhas = max(1, falhas); falhou() } }
    }
    /// A rede sumiu ou voltou.
    func rede(_ tem: Bool) {
        if Casa.demo { return }
        if tem { if tunel { sai() }; Escutas.eu.manda(); return }
        if !fila.isEmpty, longe == nil { entraNoTunel() }
    }
    private func entraNoTunel() {
        if tunel || Amigos.eu.junto != nil { return }; tunel = true; pulou = []; solta(); prepara()
        // (a que toca agora pode já ter chegado inteira: só passa adiante se ela parar)
        if proximo == nil, infinito { Task { await estica() } }
    }
    private func sai() {
        tunel = false; let ficou = pulou.filter { p in !fila.dropFirst(i + 1).contains(p) }; pulou = []
        if !ficou.isEmpty { fila.insert(contentsOf: ficou, at: min(fila.count, i + 1)); filaV += 1 }; solta(); prepara(); conta(); if tocando, a.items().isEmpty { comeca(ultimo, true) }
    }
    /// As que ficaram pra trás no túnel voltam pra fila quando o sinal volta.
    private func deixaPraDepois(_ de: Int, _ ate: Int) { if tunel, ate > de + 1 { pulou += fila[(de + 1)..<ate].filter { Baixados.eu.arquivo($0.id) == nil } } }
    /// Tira o que já estava esperando a vez, quando a ordem muda.
    private func solta() { for p in a.items().dropFirst() { a.remove(p) }; if cruza == nil { b.removeAllItems() } }
    private func prepara() {
        guard !a.items().isEmpty, let n = proximo else { return }
        if transicao, Amigos.eu.junto == nil { if cruza == nil, b.items().isEmpty, let p = item(n) { b.volume = 0; b.insert(p, after: nil) } }
        else if a.items().count == 1, let p = item(n) { a.insert(p, after: nil) }
        // o servidor já vai fazendo a cópia leve da próxima
        let q = Rede.eu.qualidade; if q != .original, !Casa.demo, !fila[n].deAmigo, Baixados.eu.arquivo(fila[n].id) == nil { let id = fila[n].id; Task { _ = try? await Casa.pede("/adianta/\(id)?q=\(q.rawValue)") } }
    }

    private func observa() {
        olhos = [a.observe(\.currentItem, options: [.new]) { p, _ in let o = p.currentItem.map(ObjectIdentifier.init); Task { @MainActor in Tocador.eu.trocou(p, o) } },
                 a.observe(\.timeControlStatus, options: [.new]) { p, _ in let e = p.timeControlStatus == .waitingToPlayAtSpecifiedRate; Task { @MainActor in if p === Tocador.eu.a { Tocador.eu.esperando = e && Tocador.eu.tocando } } }]
        let p = a; tique = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { t in let s = t.seconds; MainActor.assumeIsolated { Tocador.eu.passou(s) } }
    }
    private func trocou(_ p: AVQueuePlayer, _ o: ObjectIdentifier?) {
        guard p === a, let o, let n = dono[o], cruza == nil else { return }; if n == i && ouvidos < 1 { return }
        terminou(); deixaPraDepois(i, n); i = n; novaMusica()
    }
    private func novaMusica() {
        if Sono.eu.noFim { Sono.eu.tira(); a.pause(); b.pause(); tocando = false; esperando = false }
        dita = false; ouvidos = 0; contou = false; contouFora = false; desde = .now; ultimo = 0; falhas = 0; Relogio.eu.seg = 0; Relogio.eu.dur = atualAqui?.s ?? 0
        if cruza == nil { a.volume = ganho(i) }; prepara(); conta(); capaNaTela(); Task { await estica() }
    }
    /// Tocou até o fim, ou quase.
    private func terminou() { if dita { return }; dita = true; if let x = atualAqui, Amigos.eu.junto == nil { Habito.eu.saiu(x, ouviu: ouvidos, pulou: false) } }
    /// O fim desta já foi contado.
    @ObservationIgnored private var dita = false
    private func acabou(_ o: ObjectIdentifier?) {
        guard let o, let n = dono[o], n == i, cruza == nil else { return }; terminou()
        if let n = proximo { if !a.items().contains(where: { ObjectIdentifier($0) != o }) { deixaPraDepois(i, n); i = n; comeca(0, true) } }   // (a próxima não estava esperando a vez)
        else { tocando = false; esperando = false; a.removeAllItems(); Relogio.eu.seg = 0; ultimo = 0; conta() }
    }
    private func falhou() {
        // sem sinal: segue com a próxima que está no iPhone
        if Amigos.eu.junto == nil, atualAqui.map({ Baixados.eu.arquivo($0.id) == nil }) ?? false, tunel || !Rede.eu.temRede || falhas >= 1 {
            let era = tunel; tunel = true; if let n = proximo, n != i { if let x = atualAqui { pulou.append(x) }; deixaPraDepois(i, n); i = n; falhas = 0; comeca(0, true); if !era { espreita() }; return }; tunel = era
        }
        falhas += 1; if falhas > 3 { let dele = atualAqui?.deAmigo == true; pausaAqui(); Recado.eu.diz(dele ? tr("Your friend's device didn't answer.", "O aparelho do seu amigo não respondeu.") : tr("The server didn't answer. Is Tailscale on?", "O servidor não respondeu. O Tailscale está ligado?")); return }; let s = Relogio.eu.seg; Task { try? await Task.sleep(for: .seconds(1.5)); if self.tocando { self.comeca(s, true) } }
    }
    /// O iPhone diz que tem rede, mas o servidor sumiu (Tailscale caído, sinal fraco): pergunta de vez em quando se ele voltou.
    private func espreita() { Task { while tunel { try? await Task.sleep(for: .seconds(12)); if tunel, Rede.eu.temRede, (try? await Casa.pede("/junto", ["ap": Ligados.eu.ap, "nome": "iPhone", "tipo": "iphone"], espera: 6)) != nil { sai(); return } } } }

    private func passou(_ s: Double) {
        guard s.isFinite, longe == nil, !buscando else { return }
        if tocando, s > ultimo, s - ultimo < 1.5 { ouvidos += s - ultimo }; ultimo = s; Relogio.eu.seg = s
        if let d = a.currentItem?.duration.seconds, d.isFinite, d > 1, abs(d - Relogio.eu.dur) > 0.5 { Relogio.eu.dur = d; naTelaBloqueada() }
        if a.currentItem?.status == .failed, tocando { falhou() }
        if ouvidos >= 30, !contou, let x = atualAqui { contou = true; Amigos.eu.ouviu(x.id); if !x.deAmigo { Acervo.eu.ouviu(x.id) } }
        if !contouFora, Relogio.eu.dur > 30, ouvidos >= Escutas.quando(Relogio.eu.dur), let x = atualAqui { contouFora = true; Escutas.eu.conta(x, desde: desde) }
        let falta = Relogio.eu.dur - s; if transicao, Amigos.eu.junto == nil, tocando, cruza == nil, repete != 2, falta > 0.5, falta <= 6, Relogio.eu.dur > 40, !b.items().isEmpty, let n = proximo { cruzaPra(n, falta) }
    }
    /// Uma música entra enquanto a outra sai.
    private func cruzaPra(_ n: Int, _ dura: Double) {
        let sai = a, entra = b, v0 = sai.volume, v1 = ganho(n), t0 = Date.now
        if let tique { a.removeTimeObserver(tique) }; olhos = []; terminou(); a = entra; b = sai; observa(); entra.play(); i = n
        cruza = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { t in
            let k = min(1, Date.now.timeIntervalSince(t0) / dura); entra.volume = v1 * Float(sin(k * .pi / 2)); sai.volume = v0 * Float(cos(k * .pi / 2))
            if k >= 1 { t.invalidate(); MainActor.assumeIsolated { let e = Tocador.eu; if e.cruza === t { e.cruza = nil; sai.pause(); sai.removeAllItems(); e.prepara() } } }
        }
        novaMusica()
    }

    /// A lista acabou? Segue com parecidas, da própria biblioteca.
    private func estica() async {
        guard infinito, Amigos.eu.junto == nil, !esticando, longe == nil, repete == 0, !fila.isEmpty, fila.count - i <= 4 || (tunel && proximo == nil) else { return }; esticando = true; defer { esticando = false }
        let v = filaV; var l = await Acervo.eu.parecidas(Array(fila[max(0, i - 3)...].suffix(6).map(\.id)), tunel ? 80 : 12, evita: fila.map(\.id)); if tunel { l = Array(l.filter { Baixados.eu.arquivo($0.id) != nil }.prefix(12)) }; if v != filaV || l.isEmpty { return }
        fila += l; filaV += 1; prepara(); Ligados.eu.conta(); guarda()
    }
    func estacao(_ x: [Musica], _ nome: String) { Task { let l = await Acervo.eu.parecidas(x.prefix(10).map(\.id), 30); toca((x.first.map { [$0] } ?? []) + l, 0, de: nome) } }

    // MARK: os botões
    func alterna() { if let d = longe { longe!.toca.toggle(); marcaLonge(); Ligados.eu.manda(d.toca ? "pausa" : "toca", nil, d) } else if tocando { pausaAqui() } else { tocaAqui() } }
    func tocaAqui() { guard !fila.isEmpty else { return }; Amigos.eu.parou(false); if a.items().isEmpty { comeca(Relogio.eu.seg, true); return }; Livros.eu.desliga(); ligaSessao(); a.volume = ganho(i); tocando = true; a.play(); conta() }
    /// Um livro vai tocar.
    func cede() { if tocando { pausaAqui() } }
    /// O som vai sumindo e para, pra não acordar ninguém.
    func adormece() async { if longe != nil { alterna(); return }; let v = a.volume; for k in 0..<80 { if !tocando { break }; a.volume = v * Float(1 - Double(k) / 80); try? await Task.sleep(for: .milliseconds(100)) }; if tocando { pausaAqui() }; a.volume = v }
    func pausaAqui(seguindo: Bool = false) { if !seguindo { Amigos.eu.parou(true) }; cruza?.fire(); a.pause(); b.pause(); tocando = false; esperando = false; conta(); guarda() }
    func proxima() { if Amigos.eu.junto != nil { Amigos.eu.botao("proxima"); return }; if let d = longe { Ligados.eu.manda("proxima", nil, d); return }; guard !fila.isEmpty else { return }; if let x = atualAqui, ouvidos > 0.5 { Habito.eu.saiu(x, ouviu: ouvidos, pulou: true) }; if tunel { guard let n = repete == 2 ? (fila.indices.dropFirst(i + 1).first { Baixados.eu.arquivo(fila[$0].id) != nil }) : proximo else { return }; deixaPraDepois(i, n); i = n } else if i + 1 < fila.count { i += 1 } else if repete > 0 { i = 0 } else { return }; filaMudou(true) }
    func volta() { if Amigos.eu.junto != nil { Amigos.eu.botao("volta"); return }; if let d = longe { Ligados.eu.manda("volta", nil, d); return }; if Relogio.eu.seg > 3 || i == 0 { busca(0) } else { i -= 1; filaMudou(true) } }
    private func filaMudou(_ recomeca: Bool) { if recomeca { comeca(0, true); Task { await estica() } } else { filaV += 1; redono(); solta(); prepara(); conta(); guarda() } }
    private func redono() { if let p = a.currentItem { dono = [ObjectIdentifier(p): i] } }
    func vai(_ n: Int) { if Amigos.eu.junto != nil { Amigos.eu.botao("vai", n); return }; if let d = longe { Ligados.eu.manda("vai", n, d); return }; guard fila.indices.contains(n) else { return }; i = n; filaMudou(true) }
    func busca(_ s: Double) {
        if Amigos.eu.junto != nil { Relogio.eu.seg = s; Amigos.eu.botao("busca", s); return }
        if longe == nil, let x = atualAqui { Habito.eu.pulou(x, de: Relogio.eu.seg, pra: s) }; Relogio.eu.seg = s; if let d = longe { longe!.s = s; longe!.em = .now; Ligados.eu.manda("busca", s, d); return }; acerta(s)
    }
    /// Pula pra um ponto da que toca neste iPhone.
    func acerta(_ s: Double) {
        if a.items().isEmpty { return }; ultimo = s; buscando = true
        a.seek(to: CMTime(seconds: s, preferredTimescale: 600), toleranceBefore: CMTime(seconds: 0.1, preferredTimescale: 600), toleranceAfter: CMTime(seconds: 0.1, preferredTimescale: 600)) { _ in Task { @MainActor in Tocador.eu.buscando = false; Tocador.eu.conta() } }
    }
    func poeRepete(_ n: Int) { if Amigos.eu.junto != nil { return }; if let d = longe { longe!.rep = n; Ligados.eu.manda("repete", n, d); return }; repete = n; UserDefaults.standard.set(n, forKey: "repete"); solta(); prepara(); conta() }
    func alternaMistura() {
        if longe != nil || Amigos.eu.junto != nil { return }; guard let x = atualAqui else { return }
        if misturado { misturado = false; if !antes.isEmpty { fila = antes; i = fila.firstIndex(of: x) ?? 0; if !fila.contains(x) { fila.insert(x, at: 0) } }; antes = []; filaMudou(false) }
        else { let o = fila; misturado = true; Task { let r = await Acervo.eu.espalha(o.filter { $0 != x }); if longe != nil || !misturado { return }; let y = atualAqui ?? x; antes = o; fila = [y] + (r + [x]).filter { $0 != y }; i = 0; filaMudou(false) } }
    }
    func seguida(_ l: [Musica]) { if l.isEmpty { return }; if Amigos.eu.junto != nil { Amigos.eu.poe(l, ja: true); return }; if longe != nil { mudaLonge { f, n in f.insert(contentsOf: l, at: min(f.count, n + 1)) }; return }; if fila.isEmpty { toca(l); return }; fila.insert(contentsOf: l, at: i + 1); filaMudou(false); Recado.eu.diz(tr("Playing next", "Toca a seguir")) }
    func noFim(_ l: [Musica]) { if l.isEmpty { return }; if Amigos.eu.junto != nil { Amigos.eu.poe(l, ja: false); return }; if longe != nil { mudaLonge { f, _ in f += l }; return }; if fila.isEmpty { toca(l); return }; fila += l; filaMudou(false); Recado.eu.diz(tr("Added to the queue", "Entrou na fila")) }
    /// `de` e `pra` contam a partir da próxima música.
    func move(_ de: IndexSet, _ pra: Int) { if Amigos.eu.junto != nil { return }; if longe != nil { mudaLonge { f, n in f.move(fromOffsets: IndexSet(de.map { $0 + n + 1 }), toOffset: pra + n + 1) }; return }; fila.move(fromOffsets: IndexSet(de.map { $0 + i + 1 }), toOffset: pra + i + 1); filaMudou(false) }
    func tira(_ n: Int) { if Amigos.eu.junto != nil { return }; if longe != nil { mudaLonge { f, _ in if f.indices.contains(n) { f.remove(at: n) } }; return }; guard fila.indices.contains(n), n != i else { return }; fila.remove(at: n); if n < i { i -= 1 }; filaMudou(false) }
    /// Tira tudo o que vem depois da que toca.
    func limpa() { if Amigos.eu.junto != nil { return }; if longe != nil { mudaLonge { f, n in if n + 1 < f.count { f.removeSubrange((n + 1)...) } }; return }; guard i + 1 < fila.count else { return }; fila.removeSubrange((i + 1)...); filaMudou(false) }
    private func mudaLonge(_ faz: (inout [Musica], Int) -> Void) { guard let d = longe else { return }; faz(&filaLonge, d.i); Ligados.eu.manda("fila", ["l": filaLonge.map(\.id), "i": d.i, "s": Relogio.eu.seg, "toca": d.toca], d) }

    // MARK: o outro aparelho
    func mostraLonge(_ d: Aparelho, _ f: [Musica]?) { longe = d; if let f { filaLonge = f }; marcaLonge(); if relogioLonge == nil { relogioLonge = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in MainActor.assumeIsolated { Tocador.eu.marcaLonge() } } } }
    private func marcaLonge() { guard let d = longe else { return }; Relogio.eu.seg = min(d.d > 0 ? d.d : .infinity, d.s + (d.toca ? Date.now.timeIntervalSince(d.em) : 0)); Relogio.eu.dur = d.d > 0 ? d.d : atual?.s ?? 0 }
    func volumeLonge(_ v: Double, _ d: Aparelho) { longe!.vol = v; Ligados.eu.manda("volume", v, d) }
    func voltaPraCa() { longe = nil; filaLonge = []; relogioLonge?.invalidate(); relogioLonge = nil; let s = a.currentTime().seconds; Relogio.eu.seg = s.isFinite && !a.items().isEmpty ? s : ultimo; Relogio.eu.dur = atualAqui?.s ?? 0 }
    /// Um pedido que veio de outro aparelho.
    func obedece(_ o: String, _ v: Any?) {
        let n = (v as? NSNumber)?.doubleValue ?? 0; let eraLonge = longe; if eraLonge != nil, o != "volume" { voltaPraCa() }
        switch o {
        case "toca": tocaAqui(); case "pausa": pausaAqui(); case "alterna": alterna(); case "proxima": proxima(); case "volta": volta(); case "busca": busca(n); case "vai": vai(Int(n)); case "repete": poeRepete(min(2, Int(n))); case "volume": Volume.eu.poe(n)
        case "fila":
            guard let o = v as? [String: Any], let ids = o["l"] as? [String] else { return }; let l = Acervo.eu.m(ids); if l.isEmpty { return }
            let k = (o["i"] as? NSNumber)?.intValue ?? 0, quer = ids.indices.contains(k) ? ids[k] : "", n = l.firstIndex { $0.id == quer } ?? 0, s = (o["s"] as? NSNumber)?.doubleValue ?? 0, ja = o["toca"] as? Bool ?? true
            // a mesma música no mesmo ponto: só a fila mudou, o som não pode engasgar
            if atualAqui?.id == l[n].id, abs(Relogio.eu.seg - s) < 8, !a.items().isEmpty { fila = l; i = n; misturado = false; antes = []; filaMudou(false); if ja != tocando { ja ? tocaAqui() : pausaAqui() } }
            else { toca(l, n, s: s, ja: ja) }
        default: break
        }
    }

    // MARK: ouvir junto com um amigo
    struct Ponto { let fila: [Musica], i: Int, de: String, misturado: Bool, antes: [Musica], s: Double }
    /// O segundo de verdade, sem esperar a barra andar.
    var segundo: Double { let s = a.currentTime().seconds; return s.isFinite && !a.items().isEmpty ? s : ultimo }
    func lugarDaqui() -> Ponto? { fila.isEmpty ? nil : Ponto(fila: fila, i: i, de: de, misturado: misturado, antes: antes, s: segundo) }
    func preparaJunto() { cruza?.fire(); cruza?.invalidate(); cruza = nil; tunel = false; pulou = []; solta() }
    func segueFila(_ l: [Musica], _ n: Int, _ s: Double, _ ja: Bool, de d: String) {
        let mesma = atualAqui?.id == l[n].id && !a.items().isEmpty; fila = l; i = n; de = d; misturado = false; antes = []
        if mesma { filaMudou(false) } else { filaV += 1; comeca(s, ja) }
    }
    func segueVai(_ n: Int, _ s: Double, _ ja: Bool) { guard fila.indices.contains(n) else { return }; i = n; comeca(max(0, s), ja) }
    /// A fila de antes volta parada, no mesmo ponto.
    func devolve(_ l: Ponto?) { if let l { fila = l.fila; i = l.i; de = l.de; misturado = l.misturado; antes = l.antes; filaV += 1; comeca(l.s, false) } else { a.pause(); a.removeAllItems(); fila = []; i = 0; de = ""; filaV += 1; tocando = false; esperando = false; conta() } }

    // MARK: contar pros outros, e lembrar
    func conta() {
        naTelaBloqueada(); Ligados.eu.conta(); guarda(); if tocando, let x = atualAqui { Escutas.eu.agora(x) }
        guard let x = atualAqui, !Casa.demo, !x.deAmigo else { return }; let c: [String: Any] = ["id": x.id, "s": Relogio.eu.seg, "toca": tocando, "ap": "app-iphone"]; Task { _ = try? await Casa.pede("/agora", c) }
    }
    private func guarda() { if Casa.demo || Amigos.eu.junto != nil { return }; UserDefaults.standard.set(["l": fila.map(\.id), "i": i, "s": longe == nil ? Relogio.eu.seg : ultimo, "de": de] as [String: Any], forKey: "fila") }
    func lembra() {
        guard fila.isEmpty, let o = UserDefaults.standard.dictionary(forKey: "fila"), let ids = o["l"] as? [String] else { return }; let l = Acervo.eu.m(ids); if l.isEmpty { return }
        let k = o["i"] as? Int ?? 0, quer = ids.indices.contains(k) ? ids[k] : ""; fila = l; i = l.firstIndex { $0.id == quer } ?? 0; de = o["de"] as? String ?? ""; let s = o["s"] as? Double ?? 0; ultimo = s; Relogio.eu.seg = s; Relogio.eu.dur = atualAqui?.s ?? 0
    }

    // MARK: tela bloqueada e fones
    @ObservationIgnored private var arte: (String, MPMediaItemArtwork)?
    @ObservationIgnored private var viva: (String, [String: Any])?
    private func capaNaTela() {
        guard let x = atualAqui, !x.c.isEmpty else { return }
        Task {
            for q in [240, 720, Alta.lado] { if let g = await Capas.eu.pega(x.c, q), atualAqui?.id == x.id { arte = (x.c, Self.arte(g)); naTelaBloqueada() } }
            if atualAqui?.id == x.id { poeViva(x) }; await Vivas.eu.deixa(x); if atualAqui?.id == x.id { poeViva(x) }
        }
    }
    nonisolated static func arte(_ g: UIImage) -> MPMediaItemArtwork { MPMediaItemArtwork(boundsSize: g.size) { _ in g } }
    /// O vídeo da capa, pra tela bloqueada. Quem desenha é o iOS.
    private func poeViva(_ x: Musica) {
        if viva?.0 == x.c { return }; let l: [(String, URL?)] = [(MPNowPlayingInfoProperty3x4AnimatedArtwork, Vivas.eu.url(x.c, .alta)), (MPNowPlayingInfoProperty1x1AnimatedArtwork, Vivas.eu.url(x.c, .quadrada))]
        Task {
            var o: [String: Any] = [:]
            for (k, u) in l where MPNowPlayingInfoCenter.supportedAnimatedArtworkKeys.contains(k) { if let u, let g = await Vivas.quadro(u) { o[k] = Self.anima(u, g) } }
            if o.isEmpty || atualAqui?.c != x.c { return }; viva = (x.c, o); naTelaBloqueada()
        }
    }
    nonisolated private static func anima(_ u: URL, _ g: UIImage) -> MPMediaItemAnimatedArtwork { MPMediaItemAnimatedArtwork(artworkID: u.lastPathComponent, previewImageRequestHandler: { _ in g }, videoAssetFileURLRequestHandler: { _ in u }) }
    private func naTelaBloqueada() {
        if Livros.eu.ligado { return }; let c = MPNowPlayingInfoCenter.default(); guard let x = atualAqui else { c.nowPlayingInfo = nil; return }
        var o: [String: Any] = [MPMediaItemPropertyTitle: x.t, MPMediaItemPropertyArtist: x.a, MPMediaItemPropertyAlbumTitle: x.al, MPMediaItemPropertyPlaybackDuration: longe == nil ? Relogio.eu.dur : x.s, MPNowPlayingInfoPropertyElapsedPlaybackTime: longe == nil ? Relogio.eu.seg : ultimo, MPNowPlayingInfoPropertyPlaybackRate: tocando ? 1.0 : 0.0]
        if let arte, arte.0 == x.c { o[MPMediaItemPropertyArtwork] = arte.1 }; if let viva, viva.0 == x.c { o.merge(viva.1) { a, _ in a } }; c.nowPlayingInfo = o; c.playbackState = tocando ? .playing : .paused
    }
    private func comandos() {
        let c = MPRemoteCommandCenter.shared()
        func liga(_ k: MPRemoteCommand, _ f: @escaping @MainActor () -> Void) { k.addTarget { _ in Task { @MainActor in f() }; return .success } }
        liga(c.playCommand) { Livros.eu.ligado ? Livros.eu.pausa(false) : Tocador.eu.tocaAqui() }; liga(c.pauseCommand) { Livros.eu.ligado ? Livros.eu.pausa(true) : Tocador.eu.pausaAqui() }; liga(c.togglePlayPauseCommand) { Livros.eu.ligado ? Livros.eu.alterna() : Tocador.eu.tocando ? Tocador.eu.pausaAqui() : Tocador.eu.tocaAqui() }
        liga(c.nextTrackCommand) { Tocador.eu.proxima() }; liga(c.previousTrackCommand) { Tocador.eu.volta() }
        c.skipForwardCommand.preferredIntervals = [30]; c.skipBackwardCommand.preferredIntervals = [15]; liga(c.skipForwardCommand) { Livros.eu.pula(30) }; liga(c.skipBackwardCommand) { Livros.eu.pula(-15) }; c.skipForwardCommand.isEnabled = false; c.skipBackwardCommand.isEnabled = false
        c.changePlaybackPositionCommand.addTarget { e in guard let e = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }; let s = e.positionTime; Task { @MainActor in Livros.eu.ligado ? Livros.eu.buscaNoCapitulo(s) : Tocador.eu.busca(s) }; return .success }
    }
    /// Com um livro, a tela bloqueada mostra voltar 15 e avançar 30.
    func botoesDoLivro(_ v: Bool) { let c = MPRemoteCommandCenter.shared(); c.nextTrackCommand.isEnabled = !v; c.previousTrackCommand.isEnabled = !v; c.skipForwardCommand.isEnabled = v; c.skipBackwardCommand.isEnabled = v; if !v { naTelaBloqueada() } }

    /// Só pra ver as telas sem som, com a biblioteca inventada.
    func finge(_ l: [Musica], _ n: Int, tunel u: Bool = false) { fila = l; i = n; tunel = u; tocando = true; de = "Your mix"; Relogio.eu.seg = 74; Relogio.eu.dur = atualAqui?.s ?? 200 }
}
