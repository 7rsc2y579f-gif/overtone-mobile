import AVFoundation
import SwiftUI

/// O que a pessoa quer comprar um dia. Mora no servidor dela, o mesmo do PC.
@MainActor @Observable final class Quero {
    static let eu = Quero()
    struct Item: Identifiable, Equatable, Sendable {
        let id, t, a, al, c, i, dz, ap: String, s: Double, por: String, tem, feita: Bool
        init?(_ o: [String: Any]) {
            func s(_ k: String) -> String { (o[k] as? String) ?? (o[k] as? NSNumber)?.stringValue ?? "" }
            t = s("t"); a = s("a"); if t.isEmpty { return nil }; al = s("al"); c = s("c"); i = s("i"); dz = s("dz"); ap = s("ap"); por = s("por"); self.s = (o["s"] as? NSNumber)?.doubleValue ?? 0; id = s("id").isEmpty ? "z\(s("dz"))\(t)\(a)" : s("id"); tem = o["tem"] as? Bool ?? !(o["tem"] as? String ?? "").isEmpty; feita = o["ok"] as? Bool ?? false
        }
        /// A capa vem do catálogo, que guarda por este nome.
        var capa: String { c.count == 32 ? "dz:" + c : "" }
        var dados: [String: Any] { ["t": t, "a": a, "al": al, "s": s, "i": i, "dz": Int(dz).map { $0 as Any } ?? dz, "c": c, "ap": ap] }
        /// O link pra comprar: o da Apple, quando se sabe.
        var link: URL? { URL(string: ap.hasPrefix("https://") ? ap : "https://music.apple.com/search?term=" + Alta.cod("\(a) \(t)")) }
    }
    private(set) var l: [Item] = []
    private(set) var pronta = false
    private(set) var erro = ""
    private(set) var fortes = Set(UserDefaults.standard.stringArray(forKey: "queroMuito") ?? [])
    private(set) var ouvindo = ""
    @ObservationIgnored private var p: AVPlayer?
    @ObservationIgnored private var fim: NSObjectProtocol?

    func abre() async { if Casa.demo { l = Self.inventados(6); fortes = Set(l.prefix(2).map(\.id)); pronta = true; return }; do { poe(try await Casa.json("/comprar")); erro = "" } catch { erro = Casa.motivo(error) }; pronta = true }
    static func inventados(_ n: Int) -> [Item] { Acervo.eu.albuns.suffix(40).prefix(n).enumerated().compactMap { i, o in Item(["id": "d\(i)", "t": Acervo.eu.m(o.l).last?.t ?? o.t, "a": o.a, "al": o.t, "c": String(repeating: String(o.c.prefix(8)), count: 4), "dz": "\(i + 1)", "por": Acervo.eu.artistas[i].n]) } }
    private func poe(_ o: [String: Any]) { if let c = o["c"] as? [[String: Any]] { l = c.compactMap(Item.init) } }
    func tem(_ x: Item) -> Bool { l.contains { $0.id == x.id || (!x.dz.isEmpty && $0.dz == x.dz) } }
    func guarda(_ x: Item) { Task { do { poe(try await Casa.json("/comprar", ["poe": [x.dados]])); await abre(); Recado.eu.diz(tr("Saved to buy later", "Guardada pra comprar depois")) } catch { Recado.eu.diz(Casa.motivo(error)) } } }
    func tira(_ x: Item) { l.removeAll { $0.id == x.id }; Task { do { _ = try await Casa.json("/comprar", ["tira": [x.id]]) } catch { Recado.eu.diz(Casa.motivo(error)) }; await abre() } }
    func feita(_ x: Item) { Task { do { _ = try await Casa.json("/comprar", ["feita": [x.id], "sim": true] as [String: Any]); await abre(); Recado.eu.diz(tr("Marked as bought", "Marcada como comprada")) } catch { Recado.eu.diz(Casa.motivo(error)) } } }
    func forte(_ x: Item) { if !fortes.insert(x.id).inserted { fortes.remove(x.id) }; UserDefaults.standard.set(Array(fortes), forKey: "queroMuito") }

    /// Toca o trecho de 30 segundos do catálogo. A música que tocava para e espera.
    func ouve(_ x: Item) {
        if ouvindo == x.id { cala(); return }; cala(); guard !x.dz.isEmpty, let u = Casa.url("/previa?i=" + x.dz) else { Recado.eu.diz(tr("This one has no preview.", "Essa não tem trecho pra ouvir.")); return }
        if Tocador.eu.tocando { Tocador.eu.pausaAqui() }; try? AVAudioSession.sharedInstance().setCategory(.playback); try? AVAudioSession.sharedInstance().setActive(true); let i = AVPlayerItem(url: u); p = AVPlayer(playerItem: i); ouvindo = x.id
        fim = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: i, queue: .main) { _ in MainActor.assumeIsolated { Quero.eu.cala() } }; p?.play()
    }
    func cala() { p?.pause(); p = nil; ouvindo = ""; if let fim { NotificationCenter.default.removeObserver(fim) }; fim = nil }

    // MARK: o link copiado
    /// Um link de música da Apple ou da Deezer vira um item, pelos catálogos abertos das duas.
    static func doLink(_ u: URL) async -> Item? {
        let h = u.host ?? "", q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if h.hasSuffix("music.apple.com") || h == "itunes.apple.com" {
            let id = q.first { $0.name == "i" }?.value ?? (u.path.contains("/song/") ? u.lastPathComponent : ""), pais = u.pathComponents.dropFirst().first.flatMap { $0.count == 2 ? $0 : nil } ?? "us"
            guard !id.isEmpty, id.allSatisfy(\.isNumber), let b = await Alta.bytes("https://itunes.apple.com/lookup?id=\(id)&country=\(pais)"), let o = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any], let x = (o["results"] as? [[String: Any]])?.first, let t = x["trackName"] as? String, let a = x["artistName"] as? String else { return nil }
            // (o trecho e a capa vêm da Deezer, quando ela tem a mesma)
            var d: [String: Any] = ["t": t, "a": a, "al": x["collectionName"] as? String ?? "", "s": ((x["trackTimeMillis"] as? NSNumber)?.doubleValue ?? 0) / 1000, "ap": x["trackViewUrl"] as? String ?? u.absoluteString]
            if let b = await Alta.bytes("https://api.deezer.com/search?q=\(Alta.cod("\(a) \(t)"))&limit=5"), let o = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any], let y = (o["data"] as? [[String: Any]])?.first(where: { abs((($0["duration"] as? NSNumber)?.doubleValue ?? 0) - (d["s"] as? Double ?? 0)) < 4 }) { d.merge(daDeezer(y)) { v, n in (v as? String)?.isEmpty == true ? n : v } }
            return Item(d)
        }
        if h.hasSuffix("deezer.com"), u.path.contains("/track/"), u.lastPathComponent.allSatisfy(\.isNumber), let b = await Alta.bytes("https://api.deezer.com/track/" + u.lastPathComponent), let o = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any], o["title"] != nil { return Item(daDeezer(o)) }
        return nil
    }
    private static func daDeezer(_ y: [String: Any]) -> [String: Any] {
        let al = y["album"] as? [String: Any] ?? [:]; return ["t": y["title"] as? String ?? "", "a": (y["artist"] as? [String: Any])?["name"] as? String ?? "", "al": al["title"] as? String ?? "", "s": (y["duration"] as? NSNumber)?.doubleValue ?? 0, "i": y["isrc"] as? String ?? "", "dz": (y["id"] as? NSNumber)?.stringValue ?? "", "c": al["md5_image"] as? String ?? ""]
    }
}

/// Uma música que a pessoa não tem: a capa do catálogo, o trecho e o botão de guardar.
struct LinhaZ: View {
    let x: Quero.Item; var sub = ""; var apagada = false; var lista = false
    var body: some View {
        let q = Quero.eu, toca = q.ouvindo == x.id
        HStack(spacing: 12) {
            Capa(c: x.capa, lado: 52, raio: 7).grayscale(apagada ? 1 : 0).brightness(apagada ? -0.12 : 0)
            VStack(alignment: .leading, spacing: 2) { Text(x.t).font(.geist(Epoca.on ? 16.5 : 16, Epoca.on ? 400 : 550)); Text(sub.isEmpty ? x.a : sub).font(.geist(13.5)).foregroundStyle(.tinto.opacity(0.62)) }.lineLimit(1); Spacer(minLength: 0)
            if !lista, Epoca.on { let tem = q.tem(x); Button { if !tem { q.guarda(x) } } label: { Text(tem ? tr("SAVED", "GUARDADA") : tr("SAVE", "GUARDAR")).font(.geist(12, 560)).foregroundStyle(tem ? Color.t2 : Color.rosa).padding(.horizontal, 9).frame(height: 26).overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(tem ? Color.t3 : Color.rosa, lineWidth: 1)).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).fixedSize() } else if !lista { let tem = q.tem(x); BotaoIc(ic: tem ? "check" : "plus", nome: tem ? tr("Saved", "Guardada") : tr("Buy Later", "Comprar depois"), tam: 20, area: 40) { if !tem { q.guarda(x) } } }
            Button { q.ouve(x) } label: { Ic(toca ? "pause-fill" : "play-fill", Epoca.on ? 11 : 15).frame(width: Epoca.on ? 28 : 34, height: Epoca.on ? 28 : 34).placa(toca ? 0.32 : 0.15, .redondo).overlay { if Epoca.on { Circle().strokeBorder(Color.rosa, lineWidth: 1) } }.frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(toca ? tr("Stop preview", "Parar o trecho") : tr("Hear a preview", "Ouvir um trecho"))
        }.frame(height: Epoca.on ? 64 : 66).overlay(alignment: .bottom) { if Epoca.on { Traco(recuo: 0).padding(.trailing, -margem) } }
    }
}

struct ComprarDepois: View {
    /// O número que o iOS dá pra área de transferência: enquanto não muda, o link já foi oferecido.
    @AppStorage("coladoVi") private var vi = 0
    @State private var link = false
    @State private var indo = false
    var body: some View {
        let q = Quero.eu, ab = q.l.filter { !$0.feita && !$0.tem }, muito = ab.filter { q.fortes.contains($0.id) }, outro = ab.filter { !q.fortes.contains($0.id) }, ja = q.l.filter { $0.tem || $0.feita }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if link { cartao.padding(.bottom, 18) }
                if !q.pronta { ProgressView().frame(maxWidth: .infinity).padding(.top, 120) }
                else if q.l.isEmpty { Vazio(ic: "shopping-bag", t: q.erro.isEmpty ? tr("Nothing to buy", "Nada pra comprar") : tr("I couldn't open the list", "Não consegui abrir a lista"), s: q.erro.isEmpty ? tr("Copy a song link in Apple Music or Deezer and come back here.", "Copie o link de uma música na Apple Music ou na Deezer e volte aqui.") : q.erro).padding(.top, 60) }
                parte(tr("Want it badly", "Quero muito"), muito, false); parte(tr("Some other day", "Outro dia"), outro, !muito.isEmpty); parte(tr("Already yours", "Já é sua"), ja, false)
            }.padding(.horizontal, margem).padding(.vertical, 12)
        }.refreshable { await q.abre() }.navigationTitle(tr("Buy Later", "Comprar depois")).navigationBarTitleDisplayMode(.inline).naCor(ab.first?.capa ?? "")
        .toolbar { if !ab.isEmpty { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: ab.compactMap { $0.link?.absoluteString }.joined(separator: "\n")) { Ic("export", 20) }.tint(Color.tinta).accessibilityLabel(tr("Send the links", "Enviar os links")) } } }
        .task { await q.abre() }.onAppear(perform: olha).onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in olha() }.onDisappear { q.cala() }
    }
    @ViewBuilder private func parte(_ t: String, _ l: [Quero.Item], _ apaga: Bool) -> some View {
        if !l.isEmpty {
            Group { if Epoca.on { Cabeca(t: t).padding(.horizontal, -margem) } else { Text(t).font(.geist(20, 650)) } }.padding(.top, 14).padding(.bottom, 4)
            ForEach(l) { x in let q = Quero.eu; LinhaZ(x: x, apagada: apaga, lista: true).contentShape(Rectangle()).segura {
                Button { q.forte(x) } label: { Label { Text(q.fortes.contains(x.id) ? tr("Some other day", "Deixar pra outro dia") : tr("Want it badly", "Quero muito")) } icon: { Image("heart") } }
                if let u = x.link { Link(destination: u) { Label { Text(tr("Open in Apple Music", "Abrir na Apple Music")) } icon: { Image("shopping-bag") } } }
                Button { q.feita(x) } label: { Label { Text(tr("I bought it", "Já comprei")) } icon: { Image("check") } }; Button(role: .destructive) { q.tira(x) } label: { Label { Text(tr("Remove", "Tirar da lista")) } icon: { Image("trash") } }
            } }
        }
    }
    private var cartao: some View {
        HStack(spacing: 12) {
            Ic("link-simple", 22); VStack(alignment: .leading, spacing: 1) { Text(tr("Save the copied link?", "Guardar o link copiado?")).font(.geist(16, 600)); Text(tr("A song link, copied just now", "Um link que você copiou agora há pouco")).font(.geist(13)).foregroundStyle(.tinto.opacity(0.65)) }.lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0)
            Button(action: guarda) { ZStack { if indo { ProgressView().tint(Color.noCheio) } else { Text(tr("Save", "Guardar")).font(.geist(14.5, 600)) } }.foregroundStyle(Color.noCheio).padding(.horizontal, 15).frame(height: Epoca.on ? 30 : 36).placa(cheia, .botao) }.buttonStyle(Toque()).disabled(indo)
        }.padding(.horizontal, Epoca.on ? 0 : 14).padding(.vertical, 13).placa(Epoca.on ? 0 : 0.14, .cartao(16)).overlay(alignment: .bottom) { if Epoca.on { Traco(recuo: 0).padding(.trailing, -margem) } }
    }
    /// Só pergunta ao iOS se há um link copiado. O conteúdo só é lido quando a pessoa toca em Guardar.
    private func olha() { let b = UIPasteboard.general; link = Casa.demo || (b.hasURLs && b.changeCount != vi) }
    private func guarda() {
        let b = UIPasteboard.general; indo = true
        Task { if let u = b.url, let x = await Quero.doLink(u) { Quero.eu.guarda(x) } else { Recado.eu.diz(tr("That isn't a song link I know.", "Esse não é um link de música que eu conheça.")) }; indo = false; vi = b.changeCount; withAnimation { link = false } }
    }
}
