import CryptoKit
import SwiftUI

/// Os aparelhos da mesma pessoa se acham pelo servidor dela. A lista de amigos vai fechada com a chave de quem vai ler: o servidor guarda, mas não abre.
@MainActor @Observable final class MeusAparelhos {
    static let eu = MeusAparelhos()
    struct Veio: Identifiable, Equatable { let id, nome: String }
    /// Os amigos que o PC mandou e que a pessoa ainda não aceitou aqui.
    private(set) var veio: [Veio] = []
    @ObservationIgnored private lazy var chave: Curve25519.KeyAgreement.PrivateKey = {
        if let s = Chaves.le("aparelho"), let b = Data(base64Encoded: s), let k = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: b) { return k }
        let k = Curve25519.KeyAgreement.PrivateKey(); Chaves.poe("aparelho", k.rawRepresentation.base64EncodedString()); return k
    }()
    private var publica: String { chave.publicKey.rawRepresentation.map { String(format: "%02x", $0) }.joined() }
    private var vistos: Set<String> { get { Set(UserDefaults.standard.stringArray(forKey: "amigosVistos") ?? []) } set { UserDefaults.standard.set(Array(newValue), forKey: "amigosVistos") } }

    /// Deixa a chave pública deste iPhone no servidor, pros outros aparelhos saberem pra quem fechar.
    func apresenta(_ l: [String: Any]) async {
        var o = l["aparelhos"] as? [String: Any] ?? [:]; let meu = ["n": UIDevice.current.name, "so": "ios", "id": Amigos.eu.meuId]
        if let ja = o[publica] as? [String: String], ja == meu || Amigos.eu.meuId.isEmpty { return }
        o[publica] = meu; _ = try? await Casa.json("/perfil", ["l": ["aparelhos": o]])
    }
    func recebe(_ v: Any?) {
        struct Lista: Decodable { struct A: Decodable { let id, nome: String }; let l: [A] }
        guard let o = (v as? [String: Any])?[publica] as? [String: Any], let e = (o["e"] as? String).flatMap({ Data(base64Encoded: $0) }), let c = (o["c"] as? String).flatMap({ Data(base64Encoded: $0) }),
              let dele = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: e), let s = try? chave.sharedSecretFromKeyAgreement(with: dele) else { return }
        let k = s.hkdfDerivedSymmetricKey(using: SHA256.self, salt: e + chave.publicKey.rawRepresentation, sharedInfo: Data("overtone amigos 1".utf8), outputByteCount: 32)
        guard let cx = try? ChaChaPoly.SealedBox(combined: c), let b = try? ChaChaPoly.open(cx, using: k), let l = try? JSONDecoder().decode(Lista.self, from: b) else { return }
        let ja = vistos; veio = l.l.prefix(60).filter { !ja.contains($0.id) }.map { Veio(id: $0.id, nome: String($0.nome.prefix(40))) }
    }
    /// Os que ainda não estão aqui.
    var novos: [Veio] { veio.filter { Amigos.eu.amigo($0.id) == nil && $0.id != Amigos.eu.meuId } }
    func aceita() async { let l = novos; vistos.formUnion(l.map(\.id)); await Amigos.eu.traz(l.map { ["id": $0.id, "nome": $0.nome] }); veio = [] }
    func dispensa() { vistos.formUnion(veio.map(\.id)); veio = [] }
}
/// O aviso na página dos amigos: quem veio do PC, e o sim ou não da pessoa.
struct DoPC: View {
    var body: some View {
        let m = MeusAparelhos.eu, l = m.novos
        if !l.isEmpty { VStack(alignment: .leading, spacing: 0) {
            Cabeca(t: tr("From your PC", "Do seu PC")).padding(.top, Epoca.on ? 18 : 6).padding(.bottom, 8)
            ForEach(l) { x in HStack(spacing: 12) { Image(systemName: "person.crop.circle").font(.system(size: 34, weight: .ultraLight)).foregroundStyle(Color.rosa); Text(x.nome).font(.geist(16)).lineLimit(1); Spacer() }.padding(.horizontal, margem).frame(height: 50) }
            HStack(spacing: 12) { Largo(ic: "", t: tr("Add Here Too", "Pôr aqui também"), cheio: true) { Task { await m.aceita() } }; Largo(ic: "", t: tr("Not Now", "Agora não")) { m.dispensa() } }.padding(.horizontal, margem).padding(.vertical, 8)
        } }
    }
}
