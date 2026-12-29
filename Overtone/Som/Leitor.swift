import AVFoundation
import os

/// Um trecho pronto pra tocar: o arquivo, quanto dura e onde cada frase começa.
struct Trecho: Sendable { let u: URL, dur: Double, ini: [Double] }

/// O som dos audiobooks. A voz sai do arquivo, passa pela velocidade e pelo cenário, e cada camada espera separada até a hora de soar: mexer na chuva vale no mesmo instante.
final class Leitor: @unchecked Sendable {
    static let eu = Leitor()
    private let motor = AVAudioEngine(); private var fonte: AVAudioSourceNode?, taxaDaFonte = 0.0
    private let vez = OSAllocatedUnfairLock<Sessao?>(uncheckedState: nil)

    /// Começa num trecho e segue pelos próximos, que ele mesmo pede conforme ficam prontos.
    @MainActor func toca(_ tr: Int, _ seg: Double, vel: Double, trechos: @escaping @Sendable (Int) -> Trecho?, folha: @escaping @Sendable (Int) -> FolhaCena?, ultimo: Int) -> Bool {
        guard let p = trechos(tr), let f = try? AVAudioFile(forReading: p.u) else { return false }
        let taxa = f.processingFormat.sampleRate, s = Sessao(taxa: taxa, tr: tr, seg: seg, vel: vel, ultimo: ultimo, trechos: trechos, folha: folha)
        vez.withLockUnchecked { $0?.para(); $0 = s }; liga(taxa)
        do { if !motor.isRunning { motor.prepare(); try motor.start() } } catch { return false }
        s.comeca(); return true
    }
    @MainActor private func liga(_ taxa: Double) {
        if fonte != nil, taxaDaFonte == taxa { return }; motor.stop(); if let fonte { motor.detach(fonte) }
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: 2) else { return }; let vez = vez
        let n = AVAudioSourceNode(format: fmt) { calado, _, n, l in
            let b = UnsafeMutableAudioBufferListPointer(l); guard b.count >= 2, let e = b[0].mData?.assumingMemoryBound(to: Float.self), let d = b[1].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            if let s = vez.withLockUnchecked({ $0 }) { s.sai(e, d, Int(n)) } else { for i in 0..<Int(n) { e[i] = 0; d[i] = 0 }; calado.pointee = true }; return noErr
        }
        motor.attach(n); motor.connect(n, to: motor.mainMixerNode, format: fmt); fonte = n; taxaDaFonte = taxa
    }
    @MainActor func pausa() { vez.withLockUnchecked { $0 }?.soa(false); Task { try? await Task.sleep(for: .milliseconds(90)); if !(self.vez.withLockUnchecked { $0 }?.soando ?? false) { self.motor.pause() } } }
    @MainActor func continua() -> Bool { guard let s = vez.withLockUnchecked({ $0 }) else { return false }; do { if !motor.isRunning { try motor.start() } } catch { return false }; s.soa(true); return true }
    @MainActor func larga() { vez.withLockUnchecked { $0?.para(); $0 = nil }; motor.stop() }
    /// Trecho, segundo dele na velocidade normal, e se o livro acabou.
    var lugar: (tr: Int, seg: Double, fim: Bool)? { vez.withLockUnchecked { $0 }?.lugar }
    /// Está de pé, mas o próximo trecho ainda não chegou.
    var faminto: Bool { vez.withLockUnchecked { $0 }?.faminto ?? false }
    /// Sem voz ainda, mas segurando a vez: assim o iPhone não dorme enquanto grava.
    @MainActor func segura() { vez.withLockUnchecked { $0?.para(); $0 = nil }; liga(24000); if !motor.isRunning { motor.prepare(); try? motor.start() } }
    /// O fone entrou ou saiu e o iOS parou o motor.
    @MainActor func religa() { if !motor.isRunning { try? motor.start() } }
    var motorDele: AVAudioEngine { motor }
    var ativo: Bool { vez.withLockUnchecked { $0 != nil } }
}

/// Uma tocada, do ponto escolhido até o fim do que tem. Mudar de lugar ou de velocidade começa outra.
private final class Sessao: @unchecked Sendable {
    private static let N = Dobra.N, blocos = 6, camadas = 8
    private struct Estado { var entra = 0, sai = 0, dentro = 0, vivo = true, soa = true, acabou = false, trilhos: [(base: Int, tr: Int, de: Double)] = [], qual = [Int](repeating: 0, count: Sessao.blocos) }
    private let e = OSAllocatedUnfairLock<Estado>(uncheckedState: Estado())
    private let dados: UnsafeMutablePointer<Float>, sinal = DispatchSemaphore(value: 0)
    private let taxa: Double, vel: Double, ultimo: Int, trechos: @Sendable (Int) -> Trecho?, folha: @Sendable (Int) -> FolhaCena?
    // só quem prepara mexe
    private var tr: Int, seg: Double, arq: AVAudioFile?, conv: AVAudioConverter?, lidos = 0, cenario: Cenario, postos: [(tr: Int, base: Int, de: Double, t: Trecho)] = [], acabou = false
    private var offline: AVAudioEngine?, jogador: AVAudioPlayerNode?, agendado = 0.0, feito = 0
    // só quem toca mexe
    private var g: (Float, Float, Float) = (0, 0, 0), alto: Float = 0

    init(taxa: Double, tr: Int, seg: Double, vel: Double, ultimo: Int, trechos: @escaping @Sendable (Int) -> Trecho?, folha: @escaping @Sendable (Int) -> FolhaCena?) {
        self.taxa = taxa; self.tr = tr; self.seg = seg; self.vel = vel; self.ultimo = ultimo; self.trechos = trechos; self.folha = folha; cenario = Cenario(Int(taxa))
        let n = Self.N * Self.blocos * Self.camadas; dados = .allocate(capacity: n); dados.initialize(repeating: 0, count: n)
    }
    deinit { dados.deallocate() }
    func comeca() { let t = Thread { [self] in prepara() }; t.name = "livro"; t.qualityOfService = .userInitiated; t.start() }
    func para() { e.withLockUnchecked { $0.vivo = false }; sinal.signal() }
    func soa(_ v: Bool) { e.withLockUnchecked { $0.soa = v } }
    var soando: Bool { e.withLockUnchecked { $0.soa } }
    var faminto: Bool { e.withLockUnchecked { $0.entra == $0.sai && !$0.acabou && $0.soa } }
    var lugar: (tr: Int, seg: Double, fim: Bool)? {
        e.withLockUnchecked { x in
            let q = x.sai * Self.N + x.dentro; guard let k = x.trilhos.last(where: { $0.base <= q }) ?? x.trilhos.first else { return nil }
            return (k.tr, k.de + Double(max(0, q - k.base)) / taxa * vel, x.acabou && x.sai == x.entra)
        }
    }

    // MARK: quem toca
    func sai(_ e0: UnsafeMutablePointer<Float>, _ d0: UnsafeMutablePointer<Float>, _ n: Int) {
        var k = 0
        while k < n {
            let (tem, b, i0, soa, qual) = e.withLockUnchecked { x in (x.sai < x.entra && (x.soa || alto > 0.001), x.sai % Self.blocos, x.dentro, x.soa && x.vivo, x.qual[x.sai % Self.blocos]) }
            if !tem { for i in k..<n { e0[i] = 0; d0[i] = 0 }; if !soa { alto = 0 }; return }
            let q = Ganhos.le(qual), m = min(n - k, Self.N - i0), p = dados + b * Self.N * Self.camadas, N = Self.N, alvo: Float = soa ? 1 : 0
            for i in 0..<m {
                let j = i0 + i; g.0 += (q.0 - g.0) * 0.0008; g.1 += (q.1 - g.1) * 0.0008; g.2 += (q.2 - g.2) * 0.0008; alto += (alvo - alto) * 0.003
                let a = p[j] + p[2 * N + j] * g.0 + p[4 * N + j] * g.1 + p[6 * N + j] * g.2, c = p[N + j] + p[3 * N + j] * g.0 + p[5 * N + j] * g.1 + p[7 * N + j] * g.2
                e0[k + i] = Self.segura(a) * alto; d0[k + i] = Self.segura(c) * alto
            }
            k += m; let virou = i0 + m >= N; e.withLockUnchecked { x in if virou { x.sai += 1; x.dentro = 0 } else { x.dentro = i0 + m } }; if virou { sinal.signal() }
        }
    }
    /// Perto do limite, dobra em vez de estourar.
    @inline(__always) private static func segura(_ x: Float) -> Float { let a = abs(x); return a <= 0.8 ? x : (x < 0 ? -1 : 1) * (0.8 + 0.19 * tanh((a - 0.8) / 0.19)) }

    // MARK: quem prepara
    private func prepara() {
        var l = [Float](repeating: 0, count: Self.N), r = l; if vel != 1 { ligaVelocidade() }
        while true {
            let (vivo, cheio, k) = e.withLockUnchecked { ($0.vivo, $0.entra - $0.sai >= Self.blocos, $0.entra) }; if !vivo { break }
            if cheio { _ = sinal.wait(timeout: .now() + 0.5); continue }
            guard bloco(&l, &r) else { if acabou { e.withLockUnchecked { $0.acabou = true }; break }; Thread.sleep(forTimeInterval: 0.15); continue }
            poeFolhas(); let mono = zip(l, r).map { ($0 + $1) * 0.5 }, c = cenario.passo(mono), b = k % Self.blocos, p = dados + b * Self.N * Self.camadas
            for (n, v) in [l, r, c.eco.l, c.eco.r, c.sons.l, c.sons.r, c.fundo.l, c.fundo.r].enumerated() { v.withUnsafeBufferPointer { (p + n * Self.N).update(from: $0.baseAddress!, count: Self.N) } }
            e.withLockUnchecked { $0.qual[b] = c.qual; $0.entra += 1 }
        }
        offline?.stop()
    }
    /// A folha pode chegar depois da voz: entra assim que chega, no lugar certo.
    private func poeFolhas() {
        postos.removeAll { x in guard let f = folha(x.tr) else { return cenario.pos > x.base + Int((x.t.dur - x.de) / vel * taxa) }; cenario.poe(f, base: x.base - Int(x.de / vel * taxa), ini: x.t.ini.map { $0 / vel }, dur: x.t.dur / vel); return true }
    }
    /// Abre o próximo arquivo. Falso quando ele ainda não existe.
    private func abre() -> Bool {
        if tr > ultimo { acabou = true; return false }; guard let t = trechos(tr), let f = try? AVAudioFile(forReading: t.u) else { return false }
        let q = f.processingFormat.sampleRate, de = min(max(0, seg), max(0, t.dur - 0.05)); f.framePosition = min(f.length, AVAudioFramePosition(de * q)); conv = nil
        if q != taxa, let a = AVAudioFormat(standardFormatWithSampleRate: q, channels: f.processingFormat.channelCount), let b = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: f.processingFormat.channelCount) { conv = AVAudioConverter(from: a, to: b) }
        let base = Int(Double(lidos) / vel); arq = f; postos.append((tr, base, de, t)); let k = tr; e.withLockUnchecked { x in x.trilhos.append((base, k, de)); if x.trilhos.count > 6 { x.trilhos.removeFirst() } }; tr += 1; seg = 0; return true
    }
    /// Lê até `n` quadros, passando de um arquivo pro outro sem buraco. O que faltar fica em silêncio; devolve quantos vieram.
    private func le(_ l: inout [Float], _ r: inout [Float], _ n: Int) -> Int {
        var k = 0
        while k < n {
            if arq == nil, !abre() { break }; guard let f = arq else { break }
            let fmt = f.processingFormat, quer = AVAudioFrameCount(n - k); guard let b = AVAudioPCMBuffer(pcmFormat: conv?.outputFormat ?? fmt, frameCapacity: quer) else { break }
            if let c = conv {
                var erro: NSError?
                c.convert(to: b, error: &erro) { m, st in
                    guard let x = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: m), f.framePosition < f.length, (try? f.read(into: x, frameCount: m)) != nil, x.frameLength > 0 else { st.pointee = .endOfStream; return nil }; st.pointee = .haveData; return x
                }
            } else if f.framePosition < f.length { try? f.read(into: b, frameCount: quer) }
            let m = Int(b.frameLength); if m == 0 { arq = nil; conv = nil; continue }; guard let p = b.floatChannelData else { break }; let d = fmt.channelCount > 1 ? p[1] : p[0]
            for i in 0..<m { l[k + i] = p[0][i]; r[k + i] = d[i] }; k += m; lidos += m
        }
        for i in k..<n { l[i] = 0; r[i] = 0 }; return k
    }
    private func bloco(_ l: inout [Float], _ r: inout [Float]) -> Bool {
        let N = Self.N; guard let m = offline, let j = jogador else { let k = le(&l, &r, N); if k == 0 { return false }; lidos += N - k; return true }
        // a velocidade precisa de um tanto de voz na frente; no fim do livro, silêncio empurra o que ficou lá dentro
        while agendado < Double(feito + N) * vel + 16384 {
            guard let fmt = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: 2), let b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 8192), let p = b.floatChannelData else { return false }
            var a = [Float](repeating: 0, count: 8192), c = a, k = le(&a, &c, 8192)
            if k == 0 { if !acabou || Double(feito) * vel >= Double(lidos) { return false }; k = 8192 }
            for i in 0..<k { p[0][i] = a[i]; p[1][i] = c[i] }; b.frameLength = AVAudioFrameCount(k); j.scheduleBuffer(b); agendado += Double(k)
        }
        guard let o = AVAudioPCMBuffer(pcmFormat: m.manualRenderingFormat, frameCapacity: AVAudioFrameCount(N)), (try? m.renderOffline(AVAudioFrameCount(N), to: o)) == .success, let p = o.floatChannelData, Int(o.frameLength) == N else { return false }
        for i in 0..<N { l[i] = p[0][i]; r[i] = p[1][i] }; feito += N; return true
    }
    private func ligaVelocidade() {
        guard let f = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: 2) else { return }; let m = AVAudioEngine(), j = AVAudioPlayerNode(), v = AVAudioUnitTimePitch(); v.rate = Float(vel); v.overlap = 12
        do {
            try m.enableManualRenderingMode(.offline, format: f, maximumFrameCount: AVAudioFrameCount(Self.N)); m.attach(j); m.attach(v); m.connect(j, to: v, format: f); m.connect(v, to: m.mainMixerNode, format: f); try m.start(); j.play(); offline = m; jogador = j
        } catch { offline = nil }
    }
}
