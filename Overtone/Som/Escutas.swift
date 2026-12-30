import Security
import SwiftUI

/// Um segredo guardado nas Chaves do iPhone. Não vai pro backup nem pra outro aparelho.
enum Chaves {
    private static func base(_ k: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "overtone", kSecAttrAccount as String: k] }
    static func le(_ k: String) -> String? {
        var q = base(k); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne; var r: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess ? (r as? Data).map { String(decoding: $0, as: UTF8.self) } : nil
    }
    @discardableResult static func poe(_ k: String, _ v: String?) -> Bool {
        SecItemDelete(base(k) as CFDictionary); guard let v else { return true }
        var q = base(k); q[kSecValueData as String] = Data(v.utf8); q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

/// O que toca neste iPhone vai pro ListenBrainz da pessoa. Conta na metade da música, ou aos 4 minutos. Sem rede, espera e manda depois.
@MainActor @Observable final class Escutas {
    static let eu = Escutas()
    struct Escuta: Codable, Sendable { let a, t, al: String, s: Double, em: Int }
    private(set) var nome = UserDefaults.standard.string(forKey: "lbNome") ?? ""
    private(set) var ligado = false
    private(set) var aviso = ""
    private(set) var espera: [Escuta] = []
    @ObservationIgnored private var chave = Chaves.le("lb") ?? ""
    @ObservationIgnored private var mandando = false
    @ObservationIgnored private var disse: (String, Date) = ("", .distantPast)
    @ObservationIgnored private let arq = Pasta.dados.appendingPathComponent("escutas.json")
    private static let casa = "https://api.listenbrainz.org/1/"

    init() { ligado = !chave.isEmpty; if let b = try? Data(contentsOf: arq), let l = try? JSONDecoder().decode([Escuta].self, from: b) { espera = l } }

    private func fala(_ c: String, _ corpo: Any?, _ k: String) async throws -> (Int, [String: Any]) {
        var r = URLRequest(url: URL(string: Self.casa + c)!, timeoutInterval: 25); r.setValue("Token " + k, forHTTPHeaderField: "Authorization")
        if let corpo { r.httpMethod = "POST"; r.httpBody = try JSONSerialization.data(withJSONObject: corpo); r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (d, q) = try await Casa.sessao.data(for: r); return ((q as? HTTPURLResponse)?.statusCode ?? 0, (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:])
    }
    /// Devolve o que deu errado, ou nada.
    func entra(_ k: String) async -> String? {
        let k = k.trimmingCharacters(in: .whitespacesAndNewlines); if k.isEmpty || !k.allSatisfy({ $0.isASCII && !$0.isWhitespace }) { return tr("Paste the code from your ListenBrainz settings.", "Cole o código que aparece nos ajustes do ListenBrainz.") }
        do {
            let (s, o) = try await fala("validate-token", nil, k)
            guard s == 200, o["valid"] as? Bool == true, let n = o["user_name"] as? String else { return s == 0 || s >= 500 ? tr("ListenBrainz isn't answering right now.", "O ListenBrainz não está respondendo agora.") : tr("ListenBrainz doesn't know this code.", "O ListenBrainz não reconhece esse código.") }
            guard Chaves.poe("lb", k) else { return tr("The iPhone didn't let me store the code.", "O iPhone não deixou guardar o código.") }
            chave = k; nome = n; UserDefaults.standard.set(n, forKey: "lbNome"); ligado = true; aviso = ""; disse = ("", .distantPast); if let x = Tocador.eu.soaAqui { agora(x) }; manda(); return nil
        } catch { return tr("I couldn't reach ListenBrainz.", "Não consegui falar com o ListenBrainz.") }
    }
    func sai() { Chaves.poe("lb", nil); chave = ""; nome = ""; ligado = false; aviso = ""; espera = []; guarda(); UserDefaults.standard.removeObject(forKey: "lbNome") }

    private static func dados(_ x: Escuta, _ quando: Bool) -> [String: Any] {
        var m: [String: Any] = ["artist_name": x.a, "track_name": x.t, "additional_info": ["media_player": "Overtone", "submission_client": "Overtone", "duration": Int(x.s)] as [String: Any]]; if !x.al.isEmpty { m["release_name"] = x.al }
        return quando ? ["listened_at": x.em, "track_metadata": m] : ["track_metadata": m]
    }
    private func escuta(_ x: Musica, _ em: Date) -> Escuta { Escuta(a: x.a, t: x.ti.isEmpty ? x.t : x.ti, al: x.al, s: x.s, em: Int(em.timeIntervalSince1970)) }
    /// "Ouvindo agora", na página da pessoa.
    func agora(_ x: Musica) {
        if !ligado || Casa.demo || x.t.isEmpty || x.a.isEmpty || (disse.0 == x.id && Date.now.timeIntervalSince(disse.1) < max(60, x.s)) { return }; disse = (x.id, .now)
        let e = escuta(x, .now), k = chave; Task { _ = try? await fala("submit-listens", ["listen_type": "playing_now", "payload": [Self.dados(e, false)]] as [String: Any], k) }
    }
    static func quando(_ dur: Double) -> Double { min(240, dur / 2) }
    func conta(_ x: Musica, desde: Date) {
        if !ligado || Casa.demo || x.t.isEmpty || x.a.isEmpty { return }; espera.append(escuta(x, desde)); if espera.count > 5000 { espera.removeFirst(espera.count - 5000) }; guarda(); manda()
    }
    private func guarda() { if let b = try? JSONEncoder().encode(espera) { try? b.write(to: arq, options: .atomic) } }
    /// Manda o que está esperando, de 100 em 100.
    func manda() {
        if mandando || !ligado || espera.isEmpty || Casa.demo { return }; mandando = true
        Task {
            defer { mandando = false }
            while ligado, !espera.isEmpty {
                let l = Array(espera.prefix(100)), k = chave
                guard let (s, o) = try? await fala("submit-listens", ["listen_type": l.count == 1 ? "single" : "import", "payload": l.map { Self.dados($0, true) }] as [String: Any], k) else { return }
                if k != chave { return }
                if s == 200 { espera.removeFirst(min(l.count, espera.count)); aviso = ""; guarda() }
                else if s == 401 { let e = (o["error"] as? String ?? "").lowercased(); aviso = e.contains("email") ? tr("ListenBrainz only accepts songs after you confirm the account's email.", "O ListenBrainz só aceita depois que você confirmar o e-mail da conta.") : tr("ListenBrainz doesn't know this code anymore. Sign in again.", "O ListenBrainz não reconhece mais o código. Entre de novo."); return }
                else if s == 400 { espera.removeFirst(min(l.count, espera.count)); guarda() }   // (ele não quer essas: não adianta insistir)
                else { return }
            }
        }
    }
}

/// A parte do ListenBrainz nos Ajustes.
struct AjusteEscutas: View {
    @State private var abre = false
    @State private var chave = ""
    @State private var erro = ""
    @State private var indo = false
    var body: some View {
        let e = Escutas.eu
        Section {
            if e.ligado { LabeledContent("ListenBrainz", value: e.nome); if !e.espera.isEmpty { LabeledContent(tr("Waiting to be sent", "Esperando pra mandar"), value: "\(e.espera.count)") }; Button(tr("Sign out", "Sair"), role: .destructive) { e.sai() } }
            else { Button(tr("Connect ListenBrainz", "Conectar o ListenBrainz")) { chave = ""; erro = ""; abre = true } }
        } header: { Text(tr("What you listen to", "O que você ouve")).font(.geist(15, 600)).foregroundStyle(.tinto.opacity(0.85)).textCase(nil) } footer: { Text(e.aviso.isEmpty ? tr("Each song counts at half of it, or at 4 minutes. Without signal it waits here and goes later.", "Cada música conta na metade, ou aos 4 minutos. Sem sinal, ela espera aqui e vai depois.") : e.aviso).font(.geist(13)).foregroundStyle(e.aviso.isEmpty ? Color.t2 : Color(hex: "#ff9b8a")) }
        .sheet(isPresented: $abre) {
            VStack(alignment: .leading, spacing: 14) {
                Text(tr("Connect ListenBrainz", "Conectar o ListenBrainz")).font(.geist(22, 700)); Text(tr("Open your account's settings there, copy the user token and paste it here. It stays only on this iPhone.", "Abra os ajustes da sua conta lá, copie o user token e cole aqui. Ele fica só neste iPhone.")).foregroundStyle(Color.t2)
                Link(tr("Open the page", "Abrir a página"), destination: URL(string: "https://listenbrainz.org/settings/")!).font(.geist(16, 600))
                SecureField(tr("Code", "Código"), text: $chave).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.go).onSubmit(entra).padding(16).background(Color.chapa, in: RoundedRectangle(cornerRadius: 14))
                if !erro.isEmpty { Text(erro).font(.geist(14)).foregroundStyle(Color(hex: "#ff9b8a")) }
                Button(action: entra) { ZStack { if indo { ProgressView().tint(Color.sobre) } else { Text(tr("Connect", "Conectar")).font(.geist(17, 600)) } }.frame(maxWidth: .infinity).frame(height: 52).foregroundStyle(.sobre).background(.tinto, in: .capsule) }.buttonStyle(Toque(escala: 0.97)).disabled(indo || chave.isEmpty); Spacer(minLength: 0)
            }.padding(24).modifier(FolhaNaCor()).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
    }
    private func entra() { indo = true; erro = ""; Task { if let e = await Escutas.eu.entra(chave) { erro = e } else { abre = false; Recado.eu.diz(tr("ListenBrainz connected", "ListenBrainz conectado")) }; indo = false; chave = "" } }
}
