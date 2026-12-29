import AVFoundation
import SwiftUI

/// As capas no tamanho exato da tela: 1170 pontos de verdade, a largura do iPhone 16e. A parada e a que se mexe.
/// Só aceita uma imagem de fora se for a mesma que já está aqui.
enum Alta {
    static let lado = 1170

    static func cod(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "" }
    static func bytes(_ u: String, espera: TimeInterval = 20) async -> Data? {
        guard let u = URL(string: u), u.scheme == "https" else { return nil }; var r = URLRequest(url: u, timeoutInterval: espera); r.setValue("Overtone", forHTTPHeaderField: "User-Agent")
        guard let (d, q) = try? await Casa.sessao.data(for: r), (q as? HTTPURLResponse)?.statusCode == 200 else { return nil }; return d
    }
    /// O nome sem o que vem entre parênteses ou colchetes.
    static func limpa(_ s: String) -> String { var r = "", n = 0; for c in s { if c == "(" || c == "[" { n += 1 } else if c == ")" || c == "]" { n = max(0, n - 1) } else if n == 0 { r.append(c) } }; r = r.trimmingCharacters(in: .whitespaces); return r.isEmpty ? s : r }
    /// A imagem resumida em 16 por 16, pelo quadrado do meio.
    static func mini(_ i: UIImage) -> [Double]? {
        guard let g = i.cgImage else { return nil }; let n = 16, q = min(g.width, g.height); if q < 32 { return nil }
        guard let c = g.cropping(to: CGRect(x: (g.width - q) / 2, y: (g.height - q) / 2, width: q, height: q)) else { return nil }
        // (em dois passos, pra cada ponto ser a média do pedaço dele)
        func pinta(_ x: CGImage, _ l: Int) -> CGContext? { guard let k = CGContext(data: nil, width: l, height: l, bitsPerComponent: 8, bytesPerRow: l * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }; k.interpolationQuality = .high; k.draw(x, in: CGRect(x: 0, y: 0, width: l, height: l)); return k }
        guard let m = pinta(c, 128), let p = m.data?.bindMemory(to: UInt8.self, capacity: 128 * 128 * 4) else { return nil }; var r: [Double] = []; r.reserveCapacity(n * n * 3)
        for y in 0..<n { for x in 0..<n { var s = [0.0, 0.0, 0.0]; for j in 0..<8 { for k in 0..<8 { let o = ((y * 8 + j) * 128 + x * 8 + k) * 4; for e in 0..<3 { s[e] += Double(p[o + e]) } } }; r += s.map { $0 / 64 } } }
        return r
    }
    static func dif(_ a: [Double], _ b: [Double]) -> Double { zip(a, b).reduce(0) { $0 + abs($1.0 - $1.1) } / Double(max(1, a.count)) }

    /// Procura a mesma capa na Apple e na Deezer, já no tamanho pedido.
    static func capa(_ aqui: UIImage, _ x: Musica) async -> Data? {
        guard let re = mini(aqui) else { return nil }; let q = cod("\(x.p) \(limpa(x.ti.isEmpty ? x.t : x.ti))")
        func lista(_ u: String, _ k: String) async -> [[String: Any]] { guard let b = await bytes(u), let o = try? JSONSerialization.jsonObject(with: b) as? [String: Any] else { return [] }; return o[k] as? [[String: Any]] ?? [] }
        func tenta(_ l: [String], _ de: String, _ pra: String, _ gr: String) async -> Data? {
            var vi = Set<String>()
            for u in l where u.contains(de) && vi.insert(u).inserted {
                guard let b = await bytes(u.replacingOccurrences(of: de, with: pra)), let i = UIImage(data: b), let m = mini(i), dif(re, m) <= 6 else { continue }
                if let g = await bytes(u.replacingOccurrences(of: de, with: gr)), let n = UIImage(data: g), min(n.size.width, n.size.height) * n.scale > 720 { return g }
            }
            return nil
        }
        let ap = await lista("https://itunes.apple.com/search?term=\(q)&entity=song&limit=8&country=us", "results").compactMap { $0["artworkUrl100"] as? String }
        if let b = await tenta(ap, "100x100bb", "200x200bb", "\(lado)x\(lado)bb") { return b }
        let dz = await lista("https://api.deezer.com/search?q=\(q)&limit=8", "data").compactMap { ($0["album"] as? [String: Any])?["cover_medium"] as? String }
        return await tenta(dz, "250x250-000000-80", "250x250-000000-80", "\(lado)x\(lado)-000000-90")
    }
}

/// A capa que se mexe: a Apple publica um vídeo curto de alguns álbuns. Fica guardada no tamanho da tela.
@MainActor @Observable final class Vivas {
    static let eu = Vivas()
    /// Quadrada, ou em pé (3 por 4), que é a da tela bloqueada.
    enum Jeito: String, Sendable { case quadrada = "1x1", alta = "3x4" }
    private(set) var tem: Set<String> = []
    @ObservationIgnored private var indo: [String: Task<Void, Never>] = [:]
    static var pasta: URL { Pasta.vivas }
    static var ligada: Bool { UserDefaults.standard.object(forKey: "vivas") as? Bool ?? true }
    static var noCelular: Bool { UserDefaults.standard.bool(forKey: "vivasCel") }

    init() { for f in (try? FileManager.default.contentsOfDirectory(atPath: Pasta.vivas.path)) ?? [] where f.hasSuffix(".mp4") { tem.insert(String(f.dropLast(4))) } }
    func url(_ c: String, _ j: Jeito) -> URL? { !Self.ligada || Folego.eu.pouco || !tem.contains("\(c)-\(j.rawValue)") ? nil : Self.usa(Pasta.vivas.appendingPathComponent("\(c)-\(j.rawValue).mp4")) }
    private static func usa(_ u: URL) -> URL { Espaco.usou(u); return u }
    func ocupa() -> Int { Pasta.tamanho(Pasta.vivas) }
    func limpa() { tem = []; for f in (try? FileManager.default.contentsOfDirectory(at: Pasta.vivas, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) } }

    /// Traz a deste álbum, se existir. Quem já não achou só é procurada de novo depois de um mês.
    func deixa(_ x: Musica) async {
        if Casa.demo || !Self.ligada || x.c.isEmpty || x.al.isEmpty || tem.contains("\(x.c)-1x1") || tem.contains("\(x.c)-3x4") { return }
        if Rede.eu.celular && !Self.noCelular || !Rede.eu.temRede { return }
        if let t = indo[x.c] { return await t.value }
        let nao = Pasta.vivas.appendingPathComponent("\(x.c).nao"); if let d = (try? FileManager.default.attributesOfItem(atPath: nao.path))?[.modificationDate] as? Date, d.timeIntervalSinceNow > -30 * 86400 { return }
        let aqui = await Capas.eu.pega(x.c, 240), c = x.c, al = x.al, ar = x.p
        let t = Task {
            let r = await Task.detached(priority: .utility) { () -> [String]? in
                guard let v = await Self.acha(aqui, al, ar) else { return nil }; var r: [String] = []
                for (j, u) in v { let k = "\(c)-\(j.rawValue)"; if await Self.guarda(u, Pasta.vivas.appendingPathComponent(k + ".mp4"), j) { r.append(k) } }
                return v.isEmpty || !r.isEmpty ? r : nil   // (nada, sem erro: não existe; nil: a internet falhou)
            }.value
            if let r { if r.isEmpty { try? Data().write(to: nao) } else { self.tem.formUnion(r) } }
        }
        indo[c] = t; await t.value; indo[c] = nil; Espaco.confere()
    }

    // MARK: achar o vídeo certo
    private struct Versao { let l, a: Int, bits: Int, u: String }
    nonisolated private static func liso(_ s: String) -> String { String(s.lowercased().filter { $0.isLetter || $0.isNumber }) }
    nonisolated private static func semSelo(_ s: String) -> String { for f in [" - EP", " - Single"] where s.hasSuffix(f) { return String(s.dropLast(f.count)) }; return s }
    nonisolated private static func campo(_ l: String, _ k: String) -> String? {
        var de = l.startIndex
        while let r = l.range(of: k, range: de..<l.endIndex) {
            if r.lowerBound == l.startIndex || [",", ":"].contains(l[l.index(before: r.lowerBound)]) { let s = l[r.upperBound...]; return s.first == "\"" ? s.dropFirst().split(separator: "\"", omittingEmptySubsequences: false).first.map(String.init) : s.split(separator: ",").first.map(String.init) }
            de = r.upperBound
        }
        return nil
    }
    nonisolated private static func junta(_ base: String, _ u: String) -> String { u.hasPrefix("https://") ? u : String(base[..<(base.lastIndex(of: "/") ?? base.endIndex)]) + "/" + u }
    nonisolated private static func daApple(_ u: String) -> Bool { URL(string: u).map { $0.scheme == "https" && ($0.host ?? "").hasSuffix(".apple.com") } ?? false }
    nonisolated private static func versoes(_ t: String, _ base: String) -> [Versao] {
        var r: [Versao] = []; let l = t.split(whereSeparator: \.isNewline).map(String.init)
        for (n, x) in l.enumerated() where x.hasPrefix("#EXT-X-STREAM-INF:") && n + 1 < l.count {
            let c = campo(x, "CODECS=") ?? ""; if !(c.contains("hvc1") || c.contains("hev1") || c.contains("avc1")) { continue }; if let v = campo(x, "VIDEO-RANGE="), v != "SDR" { continue }
            let d = (campo(x, "RESOLUTION=") ?? "").split(separator: "x").compactMap { Int($0) }; if d.count != 2 { continue }
            r.append(Versao(l: d[0], a: d[1], bits: Int(campo(x, "AVERAGE-BANDWIDTH=") ?? campo(x, "BANDWIDTH=") ?? "") ?? 0, u: junta(base, l[n + 1].trimmingCharacters(in: .whitespaces))))
        }
        return r
    }
    /// nil: a internet falhou. Vazio: esse álbum não tem.
    nonisolated private static func acha(_ aqui: UIImage?, _ al: String, _ ar: String) async -> [(Jeito, String)]? {
        let q = Alta.cod("\(ar) \(Alta.limpa(al))"); guard let b = await Alta.bytes("https://itunes.apple.com/search?term=\(q)&entity=album&limit=12&country=us"), let o = try? JSONSerialization.jsonObject(with: b) as? [String: Any] else { return nil }
        let re = aqui.flatMap(Alta.mini), meu = liso(semSelo(al)), curto = liso(Alta.limpa(semSelo(al))), eu = liso(ar); var certos: [String] = [], talvez: [String] = []
        for x in o["results"] as? [[String: Any]] ?? [] {
            guard let n = x["collectionName"] as? String, let a = (x["artistName"] as? String).map(liso), let u = x["collectionViewUrl"] as? String, u.hasPrefix("https://music.apple.com/"), !a.isEmpty, !eu.isEmpty, a == eu || (eu.count > 3 && a.contains(eu)) || (a.count > 3 && eu.contains(a)) else { continue }
            if liso(semSelo(n)) == meu { certos.append(u) }
            else if liso(Alta.limpa(semSelo(n))) == curto, let re, let g = x["artworkUrl100"] as? String, let b = await Alta.bytes(g.replacingOccurrences(of: "100x100bb", with: "200x200bb")), let i = UIImage(data: b), let m = Alta.mini(i), Alta.dif(re, m) <= 9 { talvez.append(u) }   // outra edição: só com a mesma capa
        }
        for u in certos.prefix(2) + talvez.prefix(2) {
            guard let b = await Alta.bytes(u) else { return nil }; let p = String(decoding: b, as: UTF8.self); var listas: [String] = [], todas: [Versao] = []
            for r in p.ranges(of: "https://mvod") { let f = p[r.lowerBound...].prefix(600).prefix { !["\"", "\\", " ", "<", "'"].contains($0) }; let s = String(f); if s.hasSuffix(".m3u8"), daApple(s), !listas.contains(s) { listas.append(s) }; if listas.count == 6 { break } }
            for l in listas { guard let t = await Alta.bytes(l) else { return nil }; todas += versoes(String(decoding: t, as: UTF8.self), l) }
            var r: [(Jeito, String)] = []
            for j in [Jeito.quadrada, .alta] {
                let serve = todas.filter { v in let k = Double(v.l) / Double(max(1, v.a)); return j == .quadrada ? abs(k - 1) < 0.05 : abs(k - 0.75) < 0.03 }
                // a menor que ainda enche a tela; se nenhuma enche, a maior que tiver
                let cheia = serve.filter { $0.l >= Alta.lado }, m = cheia.map(\.l).min() ?? serve.map(\.l).max(); guard let v = serve.filter({ $0.l == m }).max(by: { $0.bits < $1.bits }), let b = await Alta.bytes(v.u) else { continue }
                let l = String(decoding: b, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init); if l.contains(where: { $0.hasPrefix("#EXT-X-KEY") }) { continue }
                guard let f = l.first(where: { $0.hasPrefix("#EXT-X-MAP:") }).flatMap({ campo($0, "URI=") }).map({ junta(v.u, $0) }), daApple(f), l.allSatisfy({ $0.hasPrefix("#") || $0.isEmpty || junta(v.u, $0) == f }) else { continue }
                r.append((j, f))
            }
            if !r.isEmpty { return r }
        }
        return []
    }

    // MARK: guardar no tamanho da tela
    nonisolated private static func guarda(_ u: String, _ pra: URL, _ j: Jeito) async -> Bool {
        guard let u = URL(string: u), let (t, r) = try? await Casa.sessao.download(from: u), (r as? HTTPURLResponse)?.statusCode == 200 else { return false }
        let cru = Pasta.vivas.appendingPathComponent("\(UUID().uuidString).cru.mp4"), novo = Pasta.vivas.appendingPathComponent("\(UUID().uuidString).cru.mp4"); defer { try? FileManager.default.removeItem(at: cru); try? FileManager.default.removeItem(at: novo) }
        guard (try? FileManager.default.moveItem(at: t, to: cru)) != nil else { return false }
        let l = CGFloat(Alta.lado), quer = CGSize(width: l, height: j == .quadrada ? l : l / 3 * 4), foi = await encolhe(cru, novo, quer)
        try? FileManager.default.removeItem(at: pra); return (try? FileManager.default.moveItem(at: foi ? novo : cru, to: pra)) != nil
    }
    /// Falso quando já está no tamanho, ou quando não deu: aí fica o vídeo como veio.
    nonisolated private static func encolhe(_ de: URL, _ pra: URL, _ quer: CGSize) async -> Bool {
        let v = AVURLAsset(url: de); guard let f = try? await v.loadTracks(withMediaType: .video).first, let t = try? await f.load(.naturalSize), t.width > quer.width + 2, let dur = try? await v.load(.duration), let fps = try? await f.load(.nominalFrameRate) else { return false }
        let k = AVMutableVideoCompositionLayerInstruction(assetTrack: f); k.setTransform(CGAffineTransform(scaleX: quer.width / t.width, y: quer.height / t.height), at: .zero)
        let i = AVMutableVideoCompositionInstruction(); i.timeRange = CMTimeRange(start: .zero, duration: dur); i.layerInstructions = [k]
        let c = AVMutableVideoComposition(); c.renderSize = quer; c.frameDuration = CMTime(value: 1, timescale: CMTimeScale(max(12, min(60, fps.rounded())))); c.instructions = [i]
        guard let e = AVAssetExportSession(asset: v, presetName: AVAssetExportPresetHEVCHighestQuality) else { return false }; e.videoComposition = c; e.shouldOptimizeForNetworkUse = false
        do { try await e.export(to: pra, as: .mp4); return true } catch { return false }
    }
    /// Os que saíram pra caber no limite.
    func sumiram(_ l: Set<String>) { tem.subtract(l) }
    /// O primeiro quadro, que a tela bloqueada mostra enquanto o vídeo não começa.
    nonisolated static func quadro(_ u: URL) async -> UIImage? { let g = AVAssetImageGenerator(asset: AVURLAsset(url: u)); g.appliesPreferredTrackTransform = true; return (try? await g.image(at: .zero)).map { UIImage(cgImage: $0.image) } }
}

/// O vídeo da capa em volta contínua, mudo, sem mexer com o som que toca.
struct Laco: UIViewRepresentable {
    let u: URL
    final class Vista: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        private var laco: AVPlayerLooper?, p: AVQueuePlayer?, qual: URL?, avisos: [NSObjectProtocol] = []
        func poe(_ u: URL) {
            if qual == u { return }; qual = u; let p = AVQueuePlayer(); p.isMuted = true; p.allowsExternalPlayback = false; p.preventsDisplaySleepDuringVideoPlayback = false
            laco = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: u)); self.p = p; let l = layer as! AVPlayerLayer; l.player = p; l.videoGravity = .resizeAspectFill; p.play()
            // (fora da tela não gasta bateria)
            for a in avisos { NotificationCenter.default.removeObserver(a) }; let c = NotificationCenter.default
            avisos = [c.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak p, weak l] _ in p?.pause(); l?.player = nil }, c.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak p, weak l] _ in l?.player = p; p?.play() }]
        }
        func para() { p?.pause(); laco?.disableLooping(); for a in avisos { NotificationCenter.default.removeObserver(a) }; avisos = [] }
    }
    func makeUIView(context: Context) -> Vista { let v = Vista(); v.isUserInteractionEnabled = false; v.poe(u); return v }
    func updateUIView(_ v: Vista, context: Context) { v.poe(u) }
    static func dismantleUIView(_ v: Vista, coordinator: ()) { v.para() }
}

/// Com menos de 20% de bateria fora da tomada, ou no Modo Pouca Energia, as capas param de se mexer. Volta sozinho ao carregar.
@MainActor @Observable final class Folego {
    static let eu = Folego()
    private(set) var pouco = false
    private init() {
        UIDevice.current.isBatteryMonitoringEnabled = true; mede(); let n = NotificationCenter.default
        for x in [UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification, .NSProcessInfoPowerStateDidChange] { n.addObserver(forName: x, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Folego.eu.mede() } } }
    }
    private func mede() { let d = UIDevice.current, v = ProcessInfo.processInfo.isLowPowerModeEnabled || d.batteryState == .unplugged && d.batteryLevel >= 0 && d.batteryLevel < 0.2; if v != pouco { pouco = v } }
}
