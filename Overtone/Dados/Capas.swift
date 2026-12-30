import SwiftUI

/// O que a capa diz: a cor do fundo da página, e se ela aguenta ocupar a tela inteira.
struct Tom: Sendable, Equatable {
    /// A cor da capa clara o bastante pra ler no fundo escuro: roxo e azul escuros ganham branco até dar.
    static func viva(_ h: Double, _ s: Double, _ b: Double) -> Color {
        func canal(_ n: Double) -> Double { let k = (n + h * 6).truncatingRemainder(dividingBy: 6); return b - b * s * max(0, min(k, 4 - k, 1)) }
        let c = [canal(5), canal(3), canal(1)]; func luz(_ m: Double) -> Double { zip(c, [0.2126, 0.7152, 0.0722]).reduce(0) { $0 + pow($1.0 + (1 - $1.0) * m, 2.2) * $1.1 } }
        var m = 0.0; while m < 0.8, luz(m) < 0.36 { m += 0.04 }
        return Color(red: c[0] + (1 - c[0]) * m, green: c[1] + (1 - c[1]) * m, blue: c[2] + (1 - c[2]) * m)
    }
    var h = 0.67, s = 0.15, b = 0.12, forte = Color.marca, quadrada = false
    /// A cor da página, a de cima (mais clara) e a de baixo, que é a da barra. No visual antigo é tudo branco, e a cor fica só nas capas.
    var fundo: Color { Epoca.on ? .papel : Color(hue: h, saturation: s, brightness: b) }
    var alto: Color { Epoca.on ? .papel : Color(hue: h, saturation: s * 0.92, brightness: min(0.46, b * 1.5)) }
    var baixo: Color { Epoca.on ? (Epoca.claro ? Color(white: 0.97) : .papel) : Color(hue: h, saturation: s, brightness: b * 0.52) }
}

@MainActor final class Capas {
    static let eu = Capas()
    private let memoria = NSCache<NSString, UIImage>(); private var tons: [String: Tom] = [:], indo: [String: Task<UIImage?, Never>] = [:]
    init() { memoria.totalCostLimit = 140 << 20 }

    func ja(_ c: String, _ lado: Int) -> UIImage? { memoria.object(forKey: "\(c)/\(lado)" as NSString) }
    func pega(_ c: String, _ lado: Int) async -> UIImage? {
        if c.isEmpty { return nil }; let k = "\(c)/\(lado)"
        if let i = memoria.object(forKey: k as NSString) { return i }
        if let t = indo[k] { return await t.value }
        let t = Task.detached(priority: .userInitiated) { () -> UIImage? in
            if Casa.demo { return Inventada.capa(c, CGFloat(lado)) }
            if c.hasPrefix("lv:") { let u = Pasta.livros.appendingPathComponent("\(c.dropFirst(3))/capa.jpg"); return (try? Data(contentsOf: u)).flatMap(UIImage.init(data:)).map { $0.preparingForDisplay() ?? $0 } }
            if c.hasPrefix("pf:") { return (try? Data(contentsOf: FotosLista.arquivo(c))).flatMap(UIImage.init(data:)).map { $0.preparingForDisplay() ?? $0 } }
            if c.hasPrefix("am:") { if lado == Alta.lado || Amigos.porta.isEmpty { return nil }; guard let u = URL(string: "\(Amigos.porta)/c/\(c.dropFirst(3))/\(lado)"), let (b, _) = try? await Casa.sessao.data(from: u), let i = UIImage(data: b) else { return nil }; return i.preparingForDisplay() ?? i }
            let arq = Pasta.capas.appendingPathComponent("\(c.replacingOccurrences(of: ":", with: "-").replacingOccurrences(of: "/", with: "-"))-\(lado).jpg")
            if let b = try? Data(contentsOf: arq), let i = UIImage(data: b) { Espaco.usou(arq); return i.preparingForDisplay() ?? i }
            if c.hasPrefix("dz:") { let q = lado == 720 ? 800 : lado; guard let b = await Alta.bytes("https://cdn-images.dzcdn.net/images/cover/\(c.dropFirst(3))/\(q)x\(q)-000000-85-0-0.jpg"), let i = UIImage(data: b) else { return nil }; try? b.write(to: arq); return i.preparingForDisplay() ?? i }
            if c.hasPrefix("sv:") {
                guard let q = String(c.dropFirst(3)).addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_."))), let b = try? await Casa.fora("/capas/" + q), let i = UIImage(data: b) else { return nil }
                let k = min(1, CGFloat(lado) * 1.5 / max(1, i.size.height * i.scale)), t = CGSize(width: i.size.width * i.scale * k, height: i.size.height * i.scale * k), p = await i.byPreparingThumbnail(ofSize: t) ?? i
                try? p.jpegData(compressionQuality: 0.88)?.write(to: arq); return p
            }
            if c.hasPrefix("lvs:") { guard let b = try? await Casa.pede("/livros/capa?id=\(c.dropFirst(4))"), let i = UIImage(data: b) else { return nil }; try? b.write(to: arq); return i.preparingForDisplay() ?? i }
            if lado == Alta.lado { return await Self.grande(c, arq) }
            guard let b = try? await Casa.pede("/capa/\(c)/\(lado)"), let i = UIImage(data: b) else { return nil }
            try? b.write(to: arq); return i.preparingForDisplay() ?? i
        }
        indo[k] = t; let i = await t.value; indo[k] = nil; Espaco.confere()
        if let i { memoria.setObject(i, forKey: k as NSString, cost: Int(i.size.width * i.size.height * i.scale * i.scale * 4)) }
        return i
    }
    /// A capa na largura da tela: do servidor, se a de lá for grande o bastante; senão, a mesma na Apple ou na Deezer.
    nonisolated private static func grande(_ c: String, _ arq: URL) async -> UIImage? {
        let l = CGFloat(Alta.lado), nao = arq.appendingPathExtension("nao")
        if let b = try? await Casa.pede("/capa/\(c)/\(Alta.lado)"), let i = UIImage(data: b), i.size.width * i.scale >= l - 1 { try? b.write(to: arq); return i.preparingForDisplay() ?? i }
        if let d = (try? FileManager.default.attributesOfItem(atPath: nao.path))?[.modificationDate] as? Date, d.timeIntervalSinceNow > -30 * 86400 { return nil }
        guard Rede.eu.temRede, let x = await Acervo.eu.comCapa(c), let aqui = await Capas.eu.pega(c, 240) else { return nil }
        guard let b = await Alta.capa(aqui, x), let i = UIImage(data: b) else { if Rede.eu.temRede { try? Data().write(to: nao) }; return nil }
        try? b.write(to: arq); return i.preparingForDisplay() ?? i
    }
    /// Uma foto de fora (a do artista), pelo endereço que o servidor achou.
    func foto(_ nome: String) async -> UIImage? {
        if Casa.demo { return nil }; let k = "foto/\(nome)" as NSString; if let i = memoria.object(forKey: k) { return i }
        let arq = Pasta.capas.appendingPathComponent("foto-\(abs(nome.utf8.reduce(5381) { ($0 << 5) &+ $0 &+ Int($1) })).jpg")
        var b = try? Data(contentsOf: arq)
        if b == nil, let q = nome.addingPercentEncoding(withAllowedCharacters: .alphanumerics), let o = try? await Casa.json("/foto?a=\(q)", espera: 30), let s = o["u"] as? String, let u = URL(string: s), u.scheme == "https", let (d, r) = try? await Casa.sessao.data(from: u), (r as? HTTPURLResponse)?.statusCode == 200 { b = d; try? d.write(to: arq) }
        guard let b, let i = UIImage(data: b) else { return nil }
        memoria.setObject(i, forKey: k, cost: Int(i.size.width * i.size.height * 4)); return i
    }
    func tom(_ c: String) async -> Tom {
        if let t = tons[c] { return t }
        guard let i = await pega(c, 240) else { return Tom() }
        let t = await Task.detached { Self.olha(i) }.value; tons[c] = t; return t
    }
    func tomJa(_ c: String) -> Tom { tons[c] ?? Tom() }
    func ocupa() -> Int { ((try? FileManager.default.contentsOfDirectory(at: Pasta.capas, includingPropertiesForKeys: [.fileSizeKey])) ?? []).reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) } }
    func limpa() { memoria.removeAllObjects(); for f in (try? FileManager.default.contentsOfDirectory(at: Pasta.capas, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) } }

    nonisolated static func olha(_ i: UIImage) -> Tom {
        let n = 32; guard let cg = i.cgImage else { return Tom() }; var p = [UInt8](repeating: 0, count: n * n * 4)
        let ok = p.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .medium; c.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n)); return true
        }
        if !ok { return Tom() }
        func px(_ x: Int, _ y: Int) -> (Double, Double, Double) { let o = (y * n + x) * 4; return (Double(p[o]) / 255, Double(p[o + 1]) / 255, Double(p[o + 2]) / 255) }
        func hsb(_ c: (Double, Double, Double)) -> (h: Double, s: Double, b: Double) {
            let mx = max(c.0, c.1, c.2), mn = min(c.0, c.1, c.2), d = mx - mn; var h = 0.0
            if d > 0 { h = mx == c.0 ? (c.1 - c.2) / d : mx == c.1 ? (c.2 - c.0) / d + 2 : (c.0 - c.1) / d + 4; h /= 6; if h < 0 { h += 1 } }
            return (h, mx > 0 ? d / mx : 0, mx)
        }
        // a cor que mais aparece, valendo mais as vivas
        var peso = [Double](repeating: 0, count: 12), sh = peso, ss = peso, sb = peso
        for y in 0..<n { for x in 0..<n { let c = hsb(px(x, y)), w = 0.03 + c.s * c.b, k = min(11, Int(c.h * 12)); peso[k] += w; sh[k] += c.h * w; ss[k] += c.s * w; sb[k] += c.b * w } }
        let k = peso.indices.max { peso[$0] < peso[$1] } ?? 0, w = max(peso[k], 0.0001), h = sh[k] / w, s = ss[k] / w, b = sb[k] / w
        // a borda: lisa ou muito clara, a capa fica melhor inteira, num quadrado
        var borda: [Double] = []; for j in 0..<n { for (x, y) in [(j, 0), (j, n - 1), (0, j), (n - 1, j)] { let c = px(x, y); borda.append(0.3 * c.0 + 0.59 * c.1 + 0.11 * c.2) } }
        let m = borda.reduce(0, +) / Double(borda.count), v = (borda.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(borda.count)).squareRoot()
        return Tom(h: h, s: min(0.72, s * 0.95), b: min(0.3, max(0.15, b * 0.42)), forte: Tom.viva(h, min(0.8, max(0.25, s)), max(0.72, b)), quadrada: v < 0.05 || m > 0.8)
    }
}

/// De que tamanhos uma capa precisa, do que chega primeiro pro que a tela merece.
func passos(_ pontos: CGFloat) -> [Int] { pontos > 240 ? [240, 720, Alta.lado] : pontos > 80 ? [240, 720] : [240] }
func melhorJa(_ c: String, _ l: [Int]) -> UIImage? { for q in l.reversed() { if let i = MainActor.assumeIsolated({ Capas.eu.ja(c, q) }) { return i } }; return nil }

/// Uma capa quadrada. Enquanto não chega, fica o desenho da nota.
struct Capa: View {
    let c: String; var lado: CGFloat? = nil; var raio: CGFloat = 8; var grande = false; var letra = ""
    @State private var i: UIImage?
    @State private var de = ""
    var body: some View {
        let raio = Epoca.on && raio < 40 ? 0 : raio, q = passos(lado ?? (grande ? 200 : 60)), v = (de == c ? i : nil) ?? melhorJa(c, q)
        (Epoca.on ? Color.vaga : Color.white.opacity(0.07))
            .overlay { if let v { Image(uiImage: v).resizable().interpolation(.high).scaledToFill() } else if !letra.isEmpty { Inicial(c: letra, lado: lado ?? 60) } else { Ic("music-notes-simple", max(14, (lado ?? 60) * 0.3)).foregroundStyle(Color.t3) } }
            .aspectRatio(1, contentMode: .fit).frame(width: lado, height: lado).clipShape(RoundedRectangle(cornerRadius: raio, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: raio, style: .continuous).strokeBorder(Epoca.on ? Color.tinto.opacity(0.1) : .white.opacity(0.08), lineWidth: 0.5))
            .task(id: c) { for n in q { if let v = await Capas.eu.pega(c, n), !Task.isCancelled { i = v; de = c } } }
            .accessibilityHidden(true)
    }
}

/// Capas inventadas, só pra ver o app sem servidor.
enum Inventada {
    static func capa(_ c: String, _ lado: CGFloat) -> UIImage {
        var n = c.utf8.reduce(UInt64(1469598103934665603)) { ($0 ^ UInt64($1)) &* 1099511628211 }; func r() -> CGFloat { n = n &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(n >> 40) / CGFloat(1 << 24) }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: lado, height: lado), format: f).image { x in
            let h = r(), g = x.cgContext, cor = { (d: CGFloat, s: CGFloat, b: CGFloat) in UIColor(hue: (h + d).truncatingRemainder(dividingBy: 1), saturation: s, brightness: b, alpha: 1) }
            let d = CGGradient(colorsSpace: nil, colors: [cor(0, 0.7, 0.85).cgColor, cor(0.12, 0.8, 0.28).cgColor] as CFArray, locations: nil)!; g.drawLinearGradient(d, start: .zero, end: CGPoint(x: lado * r(), y: lado), options: .drawsAfterEndLocation)
            for _ in 0..<4 { let t = lado * (0.2 + r() * 0.6); g.setFillColor(cor(r() * 0.3, 0.6, 0.95).withAlphaComponent(0.35).cgColor); let q = CGRect(x: r() * lado - t / 2, y: r() * lado - t / 2, width: t, height: t); if n % 3 == 0 { g.fill(q) } else { g.fillEllipse(in: q) } }
        }
    }
}
