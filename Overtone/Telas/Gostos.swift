import SwiftUI

/// O que a pessoa disse que gosta: 1 gosta, 2 adora, -1 não quer. Pesa nas playlists do For You.
struct Gosto: Codable, Equatable {
    var g: [String: Int] = [:], a: [String: Int] = [:]
    static var atual: Gosto {
        get { UserDefaults.standard.data(forKey: "gosto84").flatMap { try? JSONDecoder().decode(Gosto.self, from: $0) } ?? Gosto() }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: "gosto84") }
    }
}

/// As bolhas: cada uma cresce quando a pessoa gosta, some quando não quer, e as outras se ajeitam em volta.
@MainActor @Observable final class Bolhas {
    struct B: Identifiable { let id, nome, ic: String; var v: Int, p: CGPoint, r: CGFloat }
    private(set) var l: [B] = []
    private(set) var larga: CGFloat = 0
    private(set) var parada = true
    @ObservationIgnored private var alto: CGFloat = 0
    @ObservationIgnored private var calor: CGFloat = 0
    static func raio(_ v: Int) -> CGFloat { v < 0 ? 0 : v == 0 ? 43 : v == 1 ? 60 : 78 }
    func monta(_ n: [(id: String, nome: String, ic: String)], _ ja: [String: Int], tela: CGSize) {
        alto = tela.height; larga = max(tela.width, CGFloat(n.count) * .pi * 52 * 52 / (alto * 0.84) + 30); let velhas = Dictionary(l.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        l = n.enumerated().map { i, x in
            let v = ja[x.id] ?? 0; if var b = velhas[x.id] { b.v = v; return b }
            return B(id: x.id, nome: x.nome, ic: x.ic, v: v, p: CGPoint(x: larga * (CGFloat(i) + 0.5) / CGFloat(max(1, n.count)), y: alto * (0.18 + 0.32 * CGFloat(i * 2 % 3))), r: Self.raio(v) * 0.4)
        }
        for _ in 0..<160 { passo() }; mexe()
    }
    func mexe() { calor = 1; parada = false }
    func muda(_ id: String, _ v: Int) { if let i = l.firstIndex(where: { $0.id == id }) { l[i].v = v; mexe() } }
    func passo() {
        if calor < 0.02 { if !parada { parada = true }; return }; calor *= 0.984; var q = l; let cx = larga / 2, cy = alto / 2
        for i in q.indices { q[i].r += (Self.raio(q[i].v) - q[i].r) * 0.16; q[i].p.x += (cx - q[i].p.x) * 0.006 * calor; q[i].p.y += (cy - q[i].p.y) * 0.014 * calor }
        for _ in 0..<4 {
            for i in q.indices where q[i].r > 2 { for j in q.indices where j > i && q[j].r > 2 {
                var dx = q[j].p.x - q[i].p.x, dy = q[j].p.y - q[i].p.y; if abs(dx) + abs(dy) < 0.01 { dx = 0.3; dy = 0.2 }
                let d = (dx * dx + dy * dy).squareRoot(), falta = q[i].r + q[j].r + 2 - d
                if falta > 0 { let k = falta / d / 2; q[i].p.x -= dx * k; q[i].p.y -= dy * k; q[j].p.x += dx * k; q[j].p.y += dy * k }
            } }
            for i in q.indices { let r = q[i].r; q[i].p.x = min(larga - r, max(r, q[i].p.x)); q[i].p.y = min(max(r, alto - r), max(r, q[i].p.y)) }
        }
        l = q
    }
}

/// A tela das bolhas: primeiro os estilos, depois os artistas.
struct TelaGostos: View {
    @Environment(\.dismiss) private var fecha
    @State private var gosto = Gosto.atual
    @State private var artistas = false
    @State private var quantos = 18
    @State private var b = Bolhas()
    private var pronto: Bool { gosto.a.values.filter { $0 > 0 }.count >= 3 }
    var body: some View {
        let v = artistas ? gosto.a : gosto.g, soma = CGFloat(v.values.filter { $0 > 0 }.reduce(0, +))
        VStack(spacing: 0) {
            HStack {
                Button { if artistas { artistas = false } else { fecha() } } label: { HStack(spacing: 5) { Image(systemName: "chevron.left").font(.system(size: 21, weight: .medium)); Text(artistas ? tr("Back", "Voltar") : tr("Account", "Conta")).font(.geist(17)) }.frame(height: 44).contentShape(Rectangle()) }
                Spacer()
                Button { if artistas { Gosto.atual = gosto; fecha(); Task { await Acervo.eu.sorteia(); Recado.eu.diz(tr("For You now follows your taste", "O Pra você agora segue o seu gosto")) } } else { artistas = true } } label: { Text(artistas ? tr("Done", "Pronto") : tr("Next", "Avançar")).font(.geist(17, 550)).foregroundStyle(artistas && !pronto ? Color.t3 : .rosa).frame(height: 44).contentShape(Rectangle()) }.disabled(artistas && !pronto)
            }.buttonStyle(.plain).foregroundStyle(Color.rosa).padding(.horizontal, 8)
            Text(artistas ? tr("Choose three or more\nof your favorites.", "Escolha três ou mais\ndos seus favoritos.") : tr("Tell us what you\u{2019}re into.", "Conta do que você gosta.")).font(.geist(31, 200)).multilineTextAlignment(.center).minimumScaleFactor(0.8).lineLimit(2).padding(.horizontal, 24).padding(.top, 18)
            Text(artistas ? tr("Tap once on the artists you like, or twice on the ones you love. Press and hold the ones you don\u{2019}t.", "Toque uma vez nos artistas que você gosta e duas nos que adora. Segure os que não quer.") : tr("Tap once on the genres you like, or twice on the ones you love. Press and hold the ones you don\u{2019}t.", "Toque uma vez nos estilos que você gosta e duas nos que adora. Segure os que não quer.")).font(.geist(15)).foregroundStyle(Color.t2).multilineTextAlignment(.center).lineSpacing(1).padding(.horizontal, 30).padding(.top, 10).padding(.bottom, 12)
            GeometryReader { g in campo.onAppear { arma(g.size) }.onChange(of: artistas) { b = Bolhas(); arma(g.size) }.onChange(of: quantos) { arma(g.size) }.onChange(of: gosto) { velho, novo in if velho != novo, novo == Gosto() || (artistas ? novo.a.isEmpty : novo.g.isEmpty) { arma(g.size) } } }
            ZStack {
                HStack { Button { if artistas { gosto.a = [:] } else { gosto.g = [:] } } label: { Text(tr("Reset", "Limpar")).frame(width: 110, height: 44).contentShape(Rectangle()) }; Spacer(); if artistas, Acervo.eu.artistas.count > quantos { Button { quantos += 12 } label: { Text(tr("More Artists", "Mais artistas")).frame(width: 120, height: 44).contentShape(Rectangle()) } } }.buttonStyle(.plain).font(.geist(16)).foregroundStyle(Color.rosa).padding(.horizontal, 12)
                ZStack { Circle().stroke(Color.rosa.opacity(0.45), lineWidth: 3); Circle().trim(from: 0, to: min(1, soma / 6)).stroke(Color.rosa, lineWidth: 6).rotationEffect(.degrees(-90)).animation(.easeOut(duration: 0.4), value: soma); Text(tr("YOU", "VOCÊ")).font(.geist(16)).foregroundStyle(Color.rosa) }.frame(width: 80, height: 80).accessibilityHidden(true)
            }.padding(.vertical, 14)
        }.background(Epoca.on ? Color.papel : Color(white: 0.04)).foregroundStyle(.tinto)
    }
    private var campo: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: b.parada)) { t in
                ZStack(alignment: .topLeading) { Color.clear; ForEach(b.l) { x in Bolha(x: x, foto: artistas).position(x.p).onTapGesture { poe(x.id, x.v >= 2 ? 0 : x.v + 1) }.onLongPressGesture(minimumDuration: 0.45) { poe(x.id, -1); UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
                    .accessibilityElement().accessibilityLabel(x.nome).accessibilityValue(x.v == 2 ? tr("Love", "Adora") : x.v == 1 ? tr("Like", "Gosta") : "").accessibilityAddTraits(.isButton).accessibilityHidden(x.v < 0).accessibilityAction(named: Text(tr("Don\u{2019}t want", "Não quero"))) { poe(x.id, -1) } } }
                    .frame(width: b.larga).onChange(of: t.date) { b.passo() }
            }
        }.defaultScrollAnchor(.center)
    }
    private func poe(_ id: String, _ v: Int) {
        if artistas { gosto.a[id] = v == 0 ? nil : v } else { gosto.g[id] = v == 0 ? nil : v }
        b.muda(id, v); UISelectionFeedbackGenerator().selectionChanged()
    }
    private func arma(_ t: CGSize) {
        if t.height < 100 { return }; let a = Acervo.eu
        if !artistas { b.monta(a.generos.filter { $0.k != "outros" }.map { ($0.k, $0.t, Self.desenho[$0.k] ?? "music.note") }, gosto.g, tela: t); return }
        // os mais ouvidos primeiro, com os dos estilos escolhidos na frente
        var pontos: [String: Double] = [:]; for x in a.musicas { let e = gosto.g[x.g] ?? 0; pontos[x.p, default: 0] += Double(min(30, a.vezes[x.id] ?? 0)) + 0.2 + Double(e) * (e < 0 ? 20 : 1.5) }
        let l = a.artistas.sorted { (pontos[$0.n] ?? 0, $1.n) > (pontos[$1.n] ?? 0, $0.n) }, ja = l.filter { gosto.a[$0.n] != nil }
        b.monta((ja + l.prefix(quantos).filter { gosto.a[$0.n] == nil }).map { ($0.n, $0.n, "") }, gosto.a, tela: t)
    }
    private static let desenho = ["kpop": "sparkles", "jpop": "star", "indie": "guitars", "dream": "cloud", "emo": "bolt.heart", "alt": "amplifier", "rock": "guitars", "metal": "bolt", "pop": "music.mic", "rnb": "waveform", "rap": "mic", "geek": "gamecontroller", "mpb": "leaf", "brasil": "party.popper", "jazz": "pianokeys", "chanson": "wineglass", "dourados": "radio", "eletro": "waveform.path", "trilha": "film", "calma": "moon", "latina": "sun.max"]
}
private struct Bolha: View {
    let x: Bolhas.B, foto: Bool
    @State private var i: UIImage?
    var body: some View {
        let r = max(0.5, x.r)
        ZStack {
            Circle().fill(Color.rosa)
            // como era: lisa sem escolher, escura e lavada em quem se gosta, e a foto forte em quem se adora
            if let i, x.v > 0 { Image(uiImage: i).resizable().scaledToFill().frame(width: r * 2, height: r * 2).grayscale(1).contrast(x.v > 1 ? 1.35 : 0.6).brightness(x.v > 1 ? 0.06 : -0.12).overlay { Color.rosa.blendMode(.multiply) }.overlay { LinearGradient(colors: [.clear, .black.opacity(0.4)], startPoint: .center, endPoint: .bottom) }.compositingGroup().clipShape(Circle()).transition(.opacity) }
            if !x.ic.isEmpty, x.v > 0 { VStack(spacing: r * 0.1) { Image(systemName: x.ic).font(.system(size: r * 0.72, weight: .ultraLight)).opacity(x.v > 1 ? 1 : 0.7).frame(height: r * 0.9); nome } } else if i != nil, x.v > 0 { nome.offset(y: r * 0.6) } else { nome.shadow(color: .black.opacity(i == nil ? 0 : 0.35), radius: 3) }
        }.foregroundStyle(Color(white: 1)).frame(width: r * 2, height: r * 2).contentShape(Circle()).opacity(x.v < 0 ? Double(min(1, r / 30)) : 1)
            .task(id: x.v > 0) { if foto, x.v > 0, i == nil { i = await Capas.eu.foto(x.id) } }
    }
    private var nome: some View { Text(x.nome).font(.geist(x.v > 0 ? 13 : 12, 550)).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.7).frame(maxWidth: max(1, x.r * 1.6)) }
}
