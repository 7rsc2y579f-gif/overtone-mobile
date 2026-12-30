import SwiftUI

/// O nome e a foto da pessoa. São os mesmos do PC: moram no servidor dela.
@MainActor @Observable final class Perfil {
    static let eu = Perfil()
    private(set) var nome = UserDefaults.standard.string(forKey: "perfilNome") ?? ""
    private(set) var foto: UIImage?
    @ObservationIgnored private let arq = Pasta.dados.appendingPathComponent("perfil.jpg")
    @ObservationIgnored private var indo = false
    @ObservationIgnored private var cartao = "?"
    init() { if Casa.demo { nome = "Lia"; foto = Inventada.capa("perfil", 240) } else { foto = (try? Data(contentsOf: arq)).flatMap(UIImage.init(data:)) } }

    /// O que ainda não chegou no servidor.
    private var faltam: Set<String> { get { Set(UserDefaults.standard.stringArray(forKey: "perfilFalta") ?? []) } set { UserDefaults.standard.set(Array(newValue), forKey: "perfilFalta") } }
    func poeNome(_ v: String) { let n = String(v.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)); if n == nome { return }; nome = n; UserDefaults.standard.set(n, forKey: "perfilNome"); Amigos.eu.poeNome(n); faltam.insert("nome"); Task { await acerta() } }
    func poeFoto(_ i: UIImage?) {
        if let i { let q = Self.quadrada(i, 480); foto = q; try? q.jpegData(compressionQuality: 0.88)?.write(to: arq) } else { foto = nil; try? FileManager.default.removeItem(at: arq) }
        Amigos.eu.poeCara(); faltam.insert("foto"); Task { await acerta() }
    }
    /// Uma volta: manda o que mudou aqui e pega o que mudou no PC.
    func acerta() async {
        if indo || Casa.demo || !Casa.pronta { return }; indo = true; defer { indo = false }; let f = faltam
        if !f.isEmpty {
            var l: [String: Any] = [:]; if f.contains("nome") { l["nome"] = nome }
            if f.contains("foto") { l["foto"] = foto.flatMap { Self.quadrada($0, 192).jpegData(compressionQuality: 0.9) }.map { "data:image/jpeg;base64," + $0.base64EncodedString() } ?? "" }
            if (try? await Casa.json("/perfil", ["l": l])) != nil { UserDefaults.standard.set(l["foto"] as? String ?? UserDefaults.standard.string(forKey: "perfilFoto") ?? "", forKey: "perfilFoto"); faltam.subtract(f) }
        }
        let fl = FotosLista.eu, subir = fl.faltam
        if !subir.isEmpty, let o = try? await Casa.json("/perfil?desde=0"), let l = o["l"] as? [String: Any] { let eram = fl.tem; do { _ = try await Casa.json("/perfil", ["l": ["capasP": fl.junta(l["capasP"], subir)]]); fl.subiu(subir, eram) } catch { Recado.eu.diz(Casa.motivo(error)) } }
        // só o que mudou desde a última vez; a primeira, ou um servidor que recomeçou, vem inteira
        var n = UserDefaults.standard.integer(forKey: "perfilN"); guard var o = try? await Casa.json("/perfil?desde=\(n)", espera: 40) else { return }
        if (o["n"] as? Int ?? 0) < n { n = 0; guard let q = try? await Casa.json("/perfil?desde=0", espera: 40) else { return }; o = q }
        guard let l = o["l"] as? [String: Any] else { return }; let ainda = faltam
        if l["capasP"] != nil || n == 0 { fl.recebe(l["capasP"]) }
        if let v = l["medidas"] { await Acervo.eu.recebeMedidas(v) }
        if l["amigosC"] != nil || n == 0 || !MeusAparelhos.eu.veio.isEmpty { MeusAparelhos.eu.recebe(l["amigosC"]) }
        UserDefaults.standard.set(o["n"] as? Int ?? 0, forKey: "perfilN")
        if n == 0 || l["aparelhos"] != nil || cartao != Amigos.eu.meuId, let t = n == 0 ? l : (try? await Casa.json("/perfil?desde=0"))?["l"] as? [String: Any] { await MeusAparelhos.eu.apresenta(t); cartao = Amigos.eu.meuId }
        if !ainda.contains("nome"), let n = l["nome"] as? String, n != nome { nome = n; UserDefaults.standard.set(n, forKey: "perfilNome"); Amigos.eu.poeNome(n) }
        if !ainda.contains("foto"), let t = l["foto"] as? String, t != UserDefaults.standard.string(forKey: "perfilFoto") {
            UserDefaults.standard.set(t, forKey: "perfilFoto"); if t.isEmpty { foto = nil; try? FileManager.default.removeItem(at: arq) } else if let v = t.split(separator: ",").last, let b = Data(base64Encoded: String(v)), let i = UIImage(data: b) { foto = i; try? b.write(to: arq) }; Amigos.eu.poeCara()
        }
    }
    func esquece() { nome = ""; foto = nil; try? FileManager.default.removeItem(at: arq); FotosLista.eu.esquece(); for k in ["perfilN", "perfilNome", "perfilFoto", "perfilFalta"] { UserDefaults.standard.removeObject(forKey: k) } }
    /// O meio da foto, num quadrado.
    nonisolated static func quadrada(_ i: UIImage, _ lado: CGFloat) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; let k = lado / max(1, min(i.size.width, i.size.height)), w = i.size.width * k, h = i.size.height * k
        return UIGraphicsImageRenderer(size: CGSize(width: lado, height: lado), format: f).image { _ in i.draw(in: CGRect(x: (lado - w) / 2, y: (lado - h) / 2, width: w, height: h)) }
    }
}

/// A foto da pessoa num círculo, ou a primeira letra do nome.
struct Rosto: View {
    var lado: CGFloat = 30
    var body: some View {
        let p = Perfil.eu
        Group {
            if let f = p.foto { Image(uiImage: f).resizable().interpolation(.high).scaledToFill() }
            else if let c = p.nome.first { Inicial(c: String(c), lado: lado) }
            else { Ic("user", lado * 0.56).frame(width: lado, height: lado).foregroundStyle(Color(white: 1)).background(Epoca.on ? Inicial.fundo : AnyShapeStyle(Color.white.opacity(0.16))) }
        }.frame(width: lado, height: lado).clipShape(.circle).overlay(Circle().strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
    }
}
/// Um círculo com a letra de alguém.
struct Inicial: View { let c: String, lado: CGFloat
    static var fundo: AnyShapeStyle { Epoca.on ? AnyShapeStyle(LinearGradient(colors: [Color(red: 0.66, green: 0.69, blue: 0.74), Color(red: 0.52, green: 0.54, blue: 0.58)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.white.opacity(0.18)) }
    var body: some View { Text(c.uppercased()).font(.system(size: lado * 0.44, weight: .semibold)).foregroundStyle(Color(white: 1)).frame(width: lado, height: lado).background(Self.fundo, in: .circle) } }
