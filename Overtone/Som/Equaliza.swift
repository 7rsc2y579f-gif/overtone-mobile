import AVFoundation
import MediaToolbox
import os
import SwiftUI

/// Uma faixa do equalizador, com as mesmas contas do PC.
struct Banda: Sendable, Equatable {
    enum Tipo: Sendable { case grave, pico, agudo }
    let tipo: Tipo, f: Double, q: Double; var g: Double
    /// b0, b1, b2, a1, a2, já divididos por a0.
    func conta(_ fs: Double) -> [Double] {
        let a = pow(10, g / 40), w = 2 * Double.pi * min(f, fs * 0.45) / fs, c = cos(w), al = sin(w) / (2 * q), r = 2 * a.squareRoot() * al; var n = [0.0, 0, 0], d = [1.0, 0, 0]
        switch tipo {
        case .pico: n = [1 + al * a, -2 * c, 1 - al * a]; d = [1 + al / a, -2 * c, 1 - al / a]
        case .grave:
            let x = a + 1, y = a - 1; n = [a * (x - y * c + r), 2 * a * (y - x * c), a * (x - y * c - r)]; d = [x + y * c + r, -2 * (y + x * c), x + y * c - r]
        case .agudo:
            let x = a + 1, y = a - 1; n = [a * (x + y * c + r), -2 * a * (y + x * c), a * (x + y * c - r)]; d = [x - y * c + r, 2 * (y - x * c), x - y * c - r]
        }
        return [n[0] / d[0], n[1] / d[0], n[2] / d[0], d[1] / d[0], d[2] / d[0]]
    }
    func resp(_ hz: Double) -> Double {
        let k = conta(48000), w = 2 * Double.pi * hz / 48000, c1 = cos(w), c2 = cos(2 * w), s1 = sin(w), s2 = sin(2 * w)
        let nr = k[0] + k[1] * c1 + k[2] * c2, ni = k[1] * s1 + k[2] * s2, dr = 1 + k[3] * c1 + k[4] * c2, di = k[3] * s1 + k[4] * s2; return 10 * log10((nr * nr + ni * ni) / (dr * dr + di * di))
    }
}

/// O equalizador deste iPhone. Desligado, o som nem passa por aqui.
@MainActor @Observable final class Equaliza {
    static let eu = Equaliza()
    static var prontos: [(String, [Double])] { [(tr("Flat", "Reto"), [0, 0, 0, 0, 0]), (tr("More bass", "Mais grave"), [6, 3, 0, 0, 1]), (tr("More treble", "Mais agudo"), [0, 0, 0, 3, 5]), (tr("Vocals up front", "Voz na frente"), [-2, 0, 4, 3, 0]), ("Rock", [4, 2, -1, 2, 4]), ("Pop", [-1, 2, 3, 2, -1]), (tr("Electronic", "Eletrônica"), [5, 1, -1, 1, 4]), (tr("Acoustic", "Acústico"), [1, 2, 1, 2, 2]), (tr("Soft", "Suave"), [2, 1, 0, -1, -3]), (tr("Low volume", "Volume baixo"), [6, 2, 0, 1, 4])] }
    static let hz = ["60", "230", "910", "3.6k", "12k"]
    var liga = UserDefaults.standard.bool(forKey: "eq") { didSet { UserDefaults.standard.set(liga, forKey: "eq"); passa(); Tocador.eu.trocaEq() } }
    var g = (UserDefaults.standard.array(forKey: "eqG") as? [Double]).flatMap { $0.count == 5 ? $0 : nil } ?? [0, 0, 0, 0, 0] { didSet { UserDefaults.standard.set(g, forKey: "eqG"); passa() } }
    init() { passa() }
    nonisolated static func bandas(_ g: [Double]) -> [Banda] { [Banda(tipo: .grave, f: 60, q: 0.7, g: g[0]), Banda(tipo: .pico, f: 230, q: 0.9, g: g[1]), Banda(tipo: .pico, f: 910, q: 0.9, g: g[2]), Banda(tipo: .pico, f: 3600, q: 0.9, g: g[3]), Banda(tipo: .agudo, f: 12000, q: 0.7, g: g[4])] }
    nonisolated static func soma(_ l: [Banda], _ hz: Double) -> Double { l.reduce(0) { $0 + $1.resp(hz) } }
    /// O quanto baixa tudo antes, pra que o que subiu não estoure.
    nonisolated static func folga(_ l: [Banda]) -> Double { max(0, (0...60).map { soma(l, 20 * pow(1000, Double($0) / 60)) }.max() ?? 0) }
    private func passa() { let l = liga ? Self.bandas(g) : [], f = Float(pow(10, -Self.folga(l) / 20)); FiltroEq.quer.withLock { $0 = FiltroEq.Quer(l: l, folga: f, v: $0.v + 1) } }

    /// Põe o filtro num item. O Atmos fica de fora: mexer nele derrubaria o som em volta.
    static func poe(_ p: AVPlayerItem) {
        Task {
            guard let t = try? await p.asset.loadTracks(withMediaType: .audio).first, Equaliza.eu.liga, p.audioMix == nil, let tap = FiltroEq.novo() else { return }
            let o = AVMutableAudioMixInputParameters(track: t); o.audioTapProcessor = tap; let m = AVMutableAudioMix(); m.inputParameters = [o]; p.audioMix = m
        }
    }
}

/// O que roda na linha do som. Só ele mexe no próprio estado.
final class FiltroEq {
    struct Quer: Sendable { var l: [Banda] = [], folga: Float = 1, v = 0 }
    static let quer = OSAllocatedUnfairLock(initialState: Quer())
    #if DEBUG
    nonisolated(unsafe) static var passou = 0
    #endif
    private var fs = 48000.0, v = -1, canais = 2, solto = false, k: [Double] = [], z: [Double] = [], alvo: Float = 1, folga: Float = 1
    func prepara(_ f: AudioStreamBasicDescription) { fs = f.mSampleRate; canais = max(1, Int(f.mChannelsPerFrame)); solto = f.mFormatFlags & kAudioFormatFlagIsNonInterleaved != 0; v = -1; z = [Double](repeating: 0, count: canais * 5 * 2); k = [] }
    func faz(_ l: UnsafeMutablePointer<AudioBufferList>, _ n: Int) {
        // se a tela está mexendo agora, este pedaço sai com o ajuste anterior
        if let q = Self.quer.withLockIfAvailable({ $0 }), q.v != v { let primeira = v < 0; v = q.v; k = q.l.flatMap { $0.conta(fs) }; alvo = q.folga; if primeira { folga = alvo } }
        if k.isEmpty { return }; let bs = UnsafeMutableAudioBufferListPointer(l), nb = k.count / 5, f0 = folga, passo = (alvo - f0) / Float(max(1, n))
        for c in 0..<canais {
            guard let b = solto ? (c < bs.count ? bs[c] : nil) : bs.first, let p = b.mData?.assumingMemoryBound(to: Float.self) else { continue }; let salto = solto ? 1 : canais, ini = solto ? 0 : c; if Int(b.mDataByteSize) < n * salto * 4 { continue }
            k.withUnsafeBufferPointer { k in z.withUnsafeMutableBufferPointer { z in
                for i in 0..<n { let j = i * salto + ini; var x = Double(p[j] * (f0 + passo * Float(i)))
                    for m in 0..<nb { let a = m * 5, e = (c * 5 + m) * 2, y = k[a] * x + z[e]; z[e] = k[a + 1] * x - k[a + 3] * y + z[e + 1]; z[e + 1] = k[a + 2] * x - k[a + 4] * y; x = y }
                    p[j] = Float(min(1, max(-1, x))) }
            } }
        }
        folga = alvo
        #if DEBUG
        Self.passou += 1
        #endif
    }
    static func novo() -> MTAudioProcessingTap? {
        var c = MTAudioProcessingTapCallbacks(version: kMTAudioProcessingTapCallbacksVersion_0, clientInfo: Unmanaged.passRetained(FiltroEq()).toOpaque(),
            init: { _, info, guarda in guarda.pointee = info }, finalize: { t in Unmanaged<FiltroEq>.fromOpaque(MTAudioProcessingTapGetStorage(t)).release() },
            prepare: { t, _, f in Unmanaged<FiltroEq>.fromOpaque(MTAudioProcessingTapGetStorage(t)).takeUnretainedValue().prepara(f.pointee) }, unprepare: { _ in },
            process: { t, n, _, l, feitos, marcas in
                guard MTAudioProcessingTapGetSourceAudio(t, n, l, marcas, nil, feitos) == noErr else { return }
                Unmanaged<FiltroEq>.fromOpaque(MTAudioProcessingTapGetStorage(t)).takeUnretainedValue().faz(l, feitos.pointee)
            })
        var t: MTAudioProcessingTap?; return MTAudioProcessingTapCreate(kCFAllocatorDefault, &c, kMTAudioProcessingTapCreationFlag_PostEffects, &t) == noErr ? t : nil
    }
}

struct PaginaEq: View {
    var body: some View { if Epoca.on { EqAntigo() } else { novo } }
    private var novo: some View {
        let e = Equaliza.eu
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Toggle(isOn: Binding(get: { e.liga }, set: { e.liga = $0 })) { Text(tr("Equalizer", "Equalizador")).font(.geist(17, 600)) }.tint(.green)
                Group {
                    Curva(g: e.g).frame(height: 56)
                    HStack(spacing: 0) { ForEach(0..<5, id: \.self) { k in Coluna(v: e.g[k], nome: Equaliza.hz[k]) { v in e.g[k] = v; if !e.liga { e.liga = true } } } }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) { ForEach(Equaliza.prontos, id: \.0) { n, v in let on = e.g == v
                        Button { e.g = v; if !e.liga { e.liga = true } } label: { Text(n).font(.geist(14, 600)).lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 6).foregroundStyle(on ? Color.sobre.opacity(0.85) : .tinto).frame(maxWidth: .infinity).frame(height: 42).background(.tinto.opacity(on ? 0.92 : 0.12), in: RoundedRectangle(cornerRadius: 11)) }.buttonStyle(Toque(escala: 0.97)).accessibilityAddTraits(on ? .isSelected : []) } }
                }.compositingGroup().opacity(e.liga ? 1 : 0.5)
                Text(tr("Off, the sound isn't touched. Dolby Atmos songs play as they are.", "Desligado, o som não é tocado. As músicas em Dolby Atmos tocam como são.")).font(.geist(13.5)).foregroundStyle(Color.t2)
            }.padding(.horizontal, margem).padding(.top, 10).padding(.bottom, 26)
        }.navigationTitle(tr("Equalizer", "Equalizador")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
    }
}
private struct Curva: View {
    let g: [Double]
    var body: some View {
        Canvas { c, t in
            let l = Equaliza.bandas(g), y = { (d: Double) in t.height / 2 - d / 11 * t.height / 2 }; var p = Path()
            for x in stride(from: 0, through: t.width, by: 3) { let q = CGPoint(x: x, y: y(Equaliza.soma(l, 20 * pow(1000, x / t.width)))); if x == 0 { p.move(to: q) } else { p.addLine(to: q) } }
            c.stroke(Path { $0.move(to: CGPoint(x: 0, y: y(0))); $0.addLine(to: CGPoint(x: t.width, y: y(0))) }, with: .color(.tinto.opacity(0.16)), lineWidth: 1)
            var f = p; f.addLine(to: CGPoint(x: t.width, y: y(0))); f.addLine(to: CGPoint(x: 0, y: y(0))); f.closeSubpath(); c.fill(f, with: .color(.tinto.opacity(0.1))); c.stroke(p, with: .color(.tinto), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }.accessibilityHidden(true)
    }
}
/// Uma faixa em pé, de -10 a +10.
private struct Coluna: View {
    let v: Double, nome: String, muda: (Double) -> Void
    @State private var de: Double?
    var body: some View {
        VStack(spacing: 8) {
            Text(v == 0 ? "0" : (v > 0 ? "+" : "−") + abs(v).formatted(.number.precision(.fractionLength(0...1)))).font(.geist(13, 600)).monospacedDigit()
            GeometryReader { g in let h = g.size.height, y = h * (1 - (v + 10) / 20)
                ZStack { Capsule().fill(.tinto.opacity(0.16)).frame(width: 5); Rectangle().fill(.tinto.opacity(0.3)).frame(width: 15, height: 1); Capsule().fill(.tinto.opacity(0.85)).frame(width: 5, height: abs(h / 2 - y)).position(x: g.size.width / 2, y: (h / 2 + y) / 2); Circle().fill(.tinto).frame(width: 24, height: 24).shadow(color: .black.opacity(0.3), radius: 4, y: 2).position(x: g.size.width / 2, y: y) }.frame(maxWidth: .infinity).contentShape(Rectangle())
                    .highPriorityGesture(DragGesture(minimumDistance: 3).onChanged { d in let i = de ?? v; de = i; let n = ((i - d.translation.height / h * 20) * 2).rounded() / 2, k = min(10, max(-10, n)); if k != v { if k == 0 { UISelectionFeedbackGenerator().selectionChanged() }; muda(k) } }.onEnded { _ in de = nil })
                    .onTapGesture(count: 2) { muda(0) }
            }.frame(height: 142)
            Text(nome).font(.geist(13)).foregroundStyle(Color.t2)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel(nome + " Hz").accessibilityValue("\(v) dB").accessibilityAdjustableAction { d in muda(min(10, max(-10, v + (d == .increment ? 1 : -1)))) }
    }
}
