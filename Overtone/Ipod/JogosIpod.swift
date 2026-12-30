import AVFoundation
import SwiftUI

// Os jogos do iPod, na roda: Brick, Music Quiz e Paciência. As regras seguem as do DankPod (MIT, em Licenças).

// MARK: Brick
@MainActor @Observable final class BrickIpod: PecaIpod {
    enum Fase { case espera, joga, parado, fim }
    static let L = 320.0, cols = 10, filas = 6
    private(set) var A = 240.0
    private(set) var fase = Fase.espera
    private(set) var pontos = 0
    private(set) var vidas = 3
    private(set) var nivel = 1
    private(set) var pa = 160.0
    private(set) var bx = 160.0
    private(set) var by = 200.0
    private(set) var blocos: [Bool] = []
    private(set) var recorde = UserDefaults.standard.integer(forKey: "ipodBrick")
    /// Pra onde a raquete vai; ela desliza até lá.
    @ObservationIgnored private var alvo = 160.0
    @ObservationIgnored private var vx = 0.0
    @ObservationIgnored private var vy = 0.0
    @ObservationIgnored private var laco: Task<Void, Never>?
    let larga = 54.0, raio = 4.5
    init() { monta() }
    var acesa: Bool { fase == .joga }
    private func monta() { blocos = (0..<Self.cols * Self.filas).map { k in let x = k % Self.cols, y = k / Self.cols; switch (nivel - 1) % 4 { case 1: return (x + y) % 2 == 0; case 2: return x % 3 != 1 || y < 2; case 3: return abs(x * 2 - Self.cols + 1) <= y * 2 + 1; default: return true } }; recolhe() }
    private func recolhe() { fase = .espera; bx = pa; by = A - 24 }
    func quadro(_ x: Int, _ y: Int) -> CGRect { let w = Self.L / Double(Self.cols); return CGRect(x: Double(x) * w + 1, y: 26 + Double(y) * 13, width: w - 2, height: 11) }
    func gira(_ n: Int, _ v: Double) { if fase == .parado || fase == .fim { return }; alvo = min(Self.L - larga / 2, max(larga / 2, alvo + Double(n) * (v > 18 ? 26 : 15))); if fase == .espera { pa = alvo; bx = pa } }
    func centro() {
        switch fase {
        case .espera: let r = 175 * (1 + 0.1 * Double(nivel - 1)), g = Double.random(in: -0.5...0.5); vx = sin(g) * r; vy = -cos(g) * r; fase = .joga; roda()
        case .joga: fase = .parado; laco?.cancel()
        case .parado: fase = .joga; roda()
        case .fim: pontos = 0; vidas = 3; nivel = 1; monta()
        }
    }
    func some() { laco?.cancel(); if fase == .joga { fase = .parado } }
    private func roda() {
        laco?.cancel(); var antes = Date.now
        laco = Task { while !Task.isCancelled, fase == .joga { try? await Task.sleep(for: .milliseconds(15)); if Task.isCancelled { return }; let d = Date.now; passo(min(0.05, d.timeIntervalSince(antes))); antes = d } }
    }
    private func passo(_ dt: Double) {
        pa += (alvo - pa) * min(1, dt * 26)
        let n = max(1, Int(hypot(vx, vy) * dt / 4)); for _ in 0..<n { if fase == .joga { um(dt / Double(n)) } }
    }
    private func um(_ dt: Double) {
        bx += vx * dt; by += vy * dt
        if bx < raio { bx = raio; vx = abs(vx) }; if bx > Self.L - raio { bx = Self.L - raio; vx = -abs(vx) }; if by < 20 + raio { by = 20 + raio; vy = abs(vy) }
        let py = A - 18
        if vy > 0, by + raio >= py, by < py + 8, abs(bx - pa) < larga / 2 + raio { let r = min(420, hypot(vx, vy) * 1.012), g = (bx - pa) / (larga / 2) * .pi / 3; vx = sin(g) * r; vy = -abs(cos(g) * r); by = py - raio; bate(.light) }
        if by > A + raio { vidas -= 1; laco?.cancel(); bate(.heavy); if vidas == 0 { fase = .fim; if pontos > recorde { recorde = pontos; UserDefaults.standard.set(pontos, forKey: "ipodBrick") } } else { recolhe() }; return }
        for y in 0..<Self.filas { for x in 0..<Self.cols where blocos[y * Self.cols + x] {
            let q = quadro(x, y); if !q.insetBy(dx: -raio, dy: -raio).contains(CGPoint(x: bx, y: by)) { continue }
            blocos[y * Self.cols + x] = false; pontos += (Self.filas - y) * 10; if by > q.minY, by < q.maxY { vx = bx < q.midX ? -abs(vx) : abs(vx) } else { vy = by < q.midY ? -abs(vy) : abs(vy) }; bate(.soft)
            if !blocos.contains(true) { laco?.cancel(); nivel += 1; monta() }; return
        } }
    }
    private func bate(_ e: UIImpactFeedbackGenerator.FeedbackStyle) { if Ipod.eu.clique < 2 { UIImpactFeedbackGenerator(style: e).impactOccurred() } }
    fileprivate func mede(_ a: Double) { if abs(a - A) > 1 { A = a; if fase == .espera { by = A - 24 } } }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaBrick(p: self, u: u, tam: tam)) }
}
private struct VistaBrick: View {
    let p: BrickIpod, u: CGFloat, tam: CGSize
    private static let cores = ["#d23232", "#e1821e", "#d7cd28", "#2daf2d", "#2f86d8", "#7a4fc9"].map { Color(hex: $0) }
    var body: some View {
        let k = tam.width / BrickIpod.L
        ZStack {
            LinearGradient(colors: [Color(hex: "#dcecf8"), Color(hex: "#9cc4e4")], startPoint: .top, endPoint: .bottom)
            Canvas { c, _ in
                c.scaleBy(x: k, y: k)
                for y in 0..<BrickIpod.filas { for x in 0..<BrickIpod.cols where p.blocos[y * BrickIpod.cols + x] { let q = p.quadro(x, y); c.fill(Path(q.offsetBy(dx: 1, dy: 1.5)), with: .color(.black.opacity(0.3))); c.fill(Path(q), with: .color(Self.cores[y])); c.fill(Path(CGRect(x: q.minX, y: q.minY, width: q.width, height: 4)), with: .color(.white.opacity(0.32))) } }
                let r = CGRect(x: p.pa - p.larga / 2, y: p.A - 18, width: p.larga, height: 8); c.fill(Path(roundedRect: r, cornerRadius: 3), with: .linearGradient(Gradient(colors: [Color(hex: "#666b73"), .black]), startPoint: r.origin, endPoint: CGPoint(x: r.minX, y: r.maxY)))
                let b = CGRect(x: p.bx - p.raio, y: p.by - p.raio, width: 2 * p.raio, height: 2 * p.raio); c.fill(Path(ellipseIn: b), with: .radialGradient(Gradient(colors: [.white, Color(hex: "#7d828a"), Color(hex: "#2b2e33")]), center: CGPoint(x: b.midX - 1.5, y: b.midY - 1.5), startRadius: 0, endRadius: 2 * p.raio))
            }
            HStack { Text("\(p.pontos)"); Spacer(); Text(tr("Level \(p.nivel)", "Nível \(p.nivel)")); Spacer(); Text(String(repeating: "●", count: p.vidas)) }.font(fi(12 * u)).padding(.horizontal, 9 * u).frame(height: 20 * k).background(.white.opacity(0.55)).frame(maxHeight: .infinity, alignment: .top)
            if p.fase != .joga { VStack(spacing: 3 * u) { Text(p.fase == .fim ? tr("Game Over", "Fim de jogo") : p.fase == .parado ? tr("Paused", "Parado") : "Brick").font(fi(20 * u)); Text(p.fase == .fim ? tr("Best: \(p.recorde)", "Recorde: \(p.recorde)") : tr("Press the center button", "Aperte o botão do meio")).font(fi(12.5 * u, "")) }.padding(.horizontal, 16 * u).padding(.vertical, 9 * u).foregroundStyle(.white).background(.black.opacity(0.66), in: RoundedRectangle(cornerRadius: 8 * u)).offset(y: 26 * u) }
        }.frame(width: tam.width, height: tam.height).clipped().onAppear { p.mede(tam.height / k) }.onChange(of: tam) { p.mede(tam.height / k) }.accessibilityLabel("Brick, \(p.pontos)")
    }
}

// MARK: Music Quiz
@MainActor @Observable final class QuizIpod: PecaIpod {
    enum Fase { case comeca, pergunta, mostra, fim }
    private(set) var fase = Fase.comeca
    private(set) var l: [Musica] = []
    private(set) var certa = 0
    private(set) var i = 0
    private(set) var pontos = 0
    private(set) var n = 0
    private(set) var resta = 1.0
    private(set) var vidas = 3
    private(set) var pouco = false
    private(set) var recorde = UserDefaults.standard.integer(forKey: "ipodQuiz")
    @ObservationIgnored private var som: AVPlayer?
    @ObservationIgnored private var laco: Task<Void, Never>?
    @ObservationIgnored private var ja: Set<String> = []
    var acesa: Bool { fase == .pergunta || fase == .mostra }
    func gira(_ k: Int, _ v: Double) { if fase == .pergunta { i = min(l.count - 1, max(0, i + k)) } }
    func centro() { switch fase { case .comeca, .fim: pontos = 0; n = 0; vidas = 3; ja = []; Tocador.eu.cede(); if Livros.eu.ligado { Livros.eu.pausa(true) }; Tocador.eu.ligaSessao(); outra(); case .pergunta: responde(i); case .mostra: break } }
    func toca() -> Bool { fase == .pergunta || fase == .mostra }
    func lado(_ k: Int) -> Bool { toca() }
    func some() { cala(); if fase != .fim { fase = .comeca } }
    private func cala() { laco?.cancel(); laco = nil; som?.pause(); som = nil }
    private func outra() {
        cala(); var v = Set<String>(); let todas = Acervo.eu.musicas.filter { $0.s > 40 && !$0.deAmigo && (Rede.eu.temRede || Baixados.eu.arquivo($0.id) != nil) }
        guard let c = todas.filter({ !ja.contains($0.id) }).randomElement() else { pouco = true; fase = .comeca; return }; v.insert(c.ti.lowercased())
        var o: [Musica] = []; for x in todas.shuffled() { if o.count == 3 { break }; if v.insert(x.ti.lowercased()).inserted { o.append(x) } }
        guard o.count == 3, let t = Tocador.pedaco(c) else { pouco = true; fase = .comeca; return }
        pouco = false; ja.insert(c.id); certa = Int.random(in: 0...3); o.insert(c, at: certa); l = o; i = 0; n += 1; resta = 1; fase = .pergunta
        let a = AVPlayer(playerItem: AVPlayerItem(asset: t)); som = a; let onde = c.s * Double.random(in: 0.25...0.55)
        laco = Task {
            _ = await a.seek(to: CMTime(seconds: onde, preferredTimescale: 600)); if Task.isCancelled { return }; a.play()
            for _ in 0..<60 { if a.timeControlStatus == .playing || Task.isCancelled { break }; try? await Task.sleep(for: .milliseconds(100)) }
            while !Task.isCancelled, fase == .pergunta { try? await Task.sleep(for: .milliseconds(100)); if Task.isCancelled { return }; resta -= 0.01; if resta <= 0 { responde(-1) } }
        }
    }
    private func responde(_ k: Int) {
        laco?.cancel(); fase = .mostra; let bom = k == certa; if bom { pontos += max(1, Int(resta * 100)) } else { vidas -= 1 }; i = k; UINotificationFeedbackGenerator().notificationOccurred(bom ? .success : .error)
        laco = Task { try? await Task.sleep(for: .seconds(1.6)); if Task.isCancelled { return }; if vidas == 0 { cala(); fase = .fim; if pontos > recorde { recorde = pontos; UserDefaults.standard.set(pontos, forKey: "ipodQuiz") } } else { outra() } }
    }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaQuiz(p: self, u: u, tam: tam)) }
}
private struct VistaQuiz: View {
    let p: QuizIpod, u: CGFloat, tam: CGSize
    var body: some View {
        VStack(spacing: 0) {
            if p.fase == .comeca || p.fase == .fim {
                VStack(spacing: 7 * u) { Image(systemName: "music.note.list").font(.system(size: 42 * u)).foregroundStyle(Color(hex: "#2f86d8")); Text(p.fase == .fim ? tr("Score: \(p.pontos)", "Pontos: \(p.pontos)") : "Music Quiz").font(fi(20 * u)); Text(p.pouco ? tr("Not enough songs here", "Faltam músicas aqui") : tr("Best: \(p.recorde)\nPress the center button", "Recorde: \(p.recorde)\nAperte o botão do meio")).font(fi(13 * u, "")).foregroundStyle(.gray).multilineTextAlignment(.center) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack { Text(tr("Song \(p.n)", "Música \(p.n)")); Spacer(); Text(String(repeating: "●", count: p.vidas)).foregroundStyle(Color(hex: "#c8281c")); Spacer(); Text("\(p.pontos)") }.font(fi(13 * u)).padding(.horizontal, 12 * u).frame(height: 28 * u)
                TrilhoIpod(v: p.resta).frame(height: 13 * u).padding(.horizontal, 12 * u).padding(.bottom, 7 * u)
                ForEach(Array(p.l.enumerated()), id: \.element.id) { k, x in
                    let certa = p.fase == .mostra && k == p.certa, erro = p.fase == .mostra && k == p.i && k != p.certa, on = p.fase == .pergunta && k == p.i
                    HStack { VStack(alignment: .leading, spacing: 0) { Text(x.t).font(fi(15 * u)); Text(x.a).font(fi(12 * u, "")).opacity(0.75) }.lineLimit(1); Spacer(minLength: 0); if certa { Image(systemName: "checkmark") } else if erro { Image(systemName: "xmark") } }.font(fi(15 * u)).padding(.horizontal, 12 * u).frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(on || certa || erro ? .white : .black).background { if on { Azul() } else if certa { Color(hex: "#3f9f2c") } else if erro { Color(hex: "#c8281c") } }
                }
            }
        }.frame(width: tam.width, height: tam.height).background(.white)
    }
}

// MARK: Paciência
@MainActor @Observable final class PacienciaIpod: PecaIpod {
    enum Monte: Hashable { case baralho, aberta, casa(Int), coluna(Int) }
    static let ordem: [Monte] = [.baralho, .aberta] + (0..<4).map { .casa($0) } + (0..<7).map { .coluna($0) }
    /// Cada carta é um número: o naipe vezes 13 mais o valor. Naipes: ♠ ♥ ♦ ♣.
    private(set) var baralho: [Int] = []
    private(set) var abertas: [Int] = []
    private(set) var casas = [[Int]](repeating: [], count: 4)
    private(set) var colunas = [[Int]](repeating: [], count: 7)
    private(set) var viradas: Set<Int> = []
    private(set) var c = 0
    private(set) var pega: Monte?
    private(set) var ganhou = false
    init() { nova() }
    var onde: Monte { Self.ordem[c] }
    static func vermelha(_ k: Int) -> Bool { let n = k / 13; return n == 1 || n == 2 }
    private func nova() {
        var d = Array(0..<52).shuffled(); colunas = (0..<7).map { n in let q = Array(d.suffix(n + 1)); d.removeLast(n + 1); return q }; baralho = d; abertas = []; casas = [[Int]](repeating: [], count: 4); viradas = Set(colunas.compactMap(\.last)); c = 0; pega = nil; ganhou = false
    }
    func gira(_ n: Int, _ v: Double) { let q = Self.ordem.count; c = ((c + n) % q + q) % q }
    func lado(_ n: Int) -> Bool { gira(n, 0); return true }
    func menu() -> Bool { if pega != nil { pega = nil; return true }; return false }
    /// As cartas na mão: da coluna vem a sequência aberta inteira.
    var mao: [Int] { switch pega { case .aberta: abertas.last.map { [$0] } ?? []; case .casa(let i): casas[i].last.map { [$0] } ?? []; case .coluna(let i): solta(i); default: [] } }
    private func solta(_ i: Int) -> [Int] { Array(colunas[i].drop { !viradas.contains($0) }) }
    private func cabe(_ k: Int, _ m: Monte) -> Bool {
        switch m {
        case .casa(let i): if let t = casas[i].last { return t / 13 == k / 13 && k % 13 == t % 13 + 1 }; return k % 13 == 0
        case .coluna(let i): if let t = colunas[i].last { return viradas.contains(t) && Self.vermelha(t) != Self.vermelha(k) && k % 13 == t % 13 - 1 }; return k % 13 == 12
        default: return false
        }
    }
    private func tira(_ m: Monte, _ n: Int) { switch m { case .aberta: abertas.removeLast(n); case .casa(let i): casas[i].removeLast(n); case .coluna(let i): colunas[i].removeLast(n); if let t = colunas[i].last { viradas.insert(t) }; default: break } }
    func centro() {
        if ganhou { nova(); return }
        withAnimation(.easeOut(duration: 0.14)) {
            if let p = pega {
                let m = mao; pega = nil; if p == onde { return }
                if case .casa(let i) = onde, let k = m.last, cabe(k, onde) { tira(p, 1); casas[i].append(k) } else if case .coluna(let i) = onde, let j = m.firstIndex(where: { cabe($0, onde) }) { let q = Array(m[j...]); tira(p, q.count); colunas[i] += q } else { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
                ve()
            } else if onde == .baralho {
                if baralho.isEmpty { baralho = abertas.reversed(); abertas = [] } else { let k = baralho.removeLast(); abertas.append(k); viradas.insert(k) }
            } else { pega = onde; if mao.isEmpty { pega = nil } }
        }
    }
    /// Segurar o meio manda a carta de cima pra casa dela.
    func seguraCentro() { if pega != nil || ganhou { return }; pega = onde; let k = mao.last; pega = nil; if case .casa = onde { return }; if let k, let i = (0..<4).first(where: { cabe(k, .casa($0)) }) { withAnimation(.easeOut(duration: 0.14)) { tira(onde, 1); casas[i].append(k) }; ve() } }
    private func ve() { if casas.allSatisfy({ $0.count == 13 }) { ganhou = true } }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaPaciencia(p: self, u: u, tam: tam)) }
}
private struct VistaPaciencia: View {
    let p: PacienciaIpod, u: CGFloat, tam: CGSize
    var body: some View {
        let vao = 4 * u, w = (tam.width - vao * 8) / 7, h = w * 1.32, mao = Set(p.mao), y0 = 6 * u + h + 10 * u
        ZStack(alignment: .topLeading) {
            RadialGradient(colors: [Color(hex: "#2f9a52"), Color(hex: "#11552b")], center: .center, startRadius: 0, endRadius: tam.width * 0.7)
            Group {
                monte(p.baralho.isEmpty ? nil : -1, .baralho, w, h).offset(x: x(0, w, vao), y: 6 * u)
                monte(p.abertas.last, .aberta, w, h).offset(x: x(1, w, vao), y: 6 * u)
                ForEach(0..<4, id: \.self) { i in monte(p.casas[i].last, .casa(i), w, h).offset(x: x(3 + i, w, vao), y: 6 * u) }
                ForEach(0..<7, id: \.self) { i in
                    let l = p.colunas[i], livre = tam.height - y0 - h - 8 * u, soma = l.reduce(0.0) { $0 + (p.viradas.contains($1) ? 1 : 0.42) }, passo = min(h * 0.36, livre / max(1, soma))
                    ZStack(alignment: .top) {
                        if l.isEmpty { monte(nil, .coluna(i), w, h) }
                        ForEach(Array(l.enumerated()), id: \.element) { n, k in
                            let y = l.prefix(n).reduce(0.0) { $0 + (p.viradas.contains($1) ? passo : passo * 0.42) }
                            Carta(k: p.viradas.contains(k) ? k : -1, w: w, h: h, on: p.onde == .coluna(i) && n == l.count - 1, mao: mao.contains(k)).offset(y: y - (mao.contains(k) ? 4 * u : 0))
                        }
                    }.offset(x: x(i, w, vao), y: y0)
                }
            }
            if p.ganhou { VStack(spacing: 4 * u) { Text(tr("You win!", "Você ganhou!")).font(fi(22 * u)); Text(tr("Press the center button", "Aperte o botão do meio")).font(fi(12.5 * u, "")) }.padding(16 * u).foregroundStyle(.white).background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 8 * u)).frame(width: tam.width, height: tam.height) }
        }.frame(width: tam.width, height: tam.height).clipped()
    }
    private func x(_ i: Int, _ w: CGFloat, _ v: CGFloat) -> CGFloat { v + CGFloat(i) * (w + v) }
    @ViewBuilder private func monte(_ k: Int?, _ m: PacienciaIpod.Monte, _ w: CGFloat, _ h: CGFloat) -> some View {
        let on = p.onde == m; if let k { Carta(k: k, w: w, h: h, on: on, mao: p.pega == m) } else { RoundedRectangle(cornerRadius: w * 0.1).fill(.black.opacity(0.18)).overlay(RoundedRectangle(cornerRadius: w * 0.1).strokeBorder(on ? Color(hex: "#ffd23c") : .white.opacity(0.35), lineWidth: on ? 2.5 : 1)).frame(width: w, height: h) }
    }
}
private struct Carta: View {
    let k: Int, w: CGFloat, h: CGFloat, on: Bool, mao: Bool
    var body: some View {
        let f = RoundedRectangle(cornerRadius: w * 0.1), v = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"], s = ["♠\u{FE0E}", "♥\u{FE0E}", "♦\u{FE0E}", "♣\u{FE0E}"]
        ZStack {
            if k < 0 { f.fill(LinearGradient(colors: [Color(hex: "#5cb3ee"), Color(hex: "#1c5fa8")], startPoint: .top, endPoint: .bottom)); f.inset(by: w * 0.08).stroke(.white.opacity(0.6), lineWidth: 1) } else {
                f.fill(.white); let cor = PacienciaIpod.vermelha(k) ? Color(hex: "#cc1f1a") : Color.black
                HStack(spacing: 0) { Text(v[k % 13]).font(fi(w * 0.4)); Text(s[k / 13]).font(.system(size: w * 0.36)) }.fixedSize().foregroundStyle(cor).frame(width: w, height: h, alignment: .top)
                Text(s[k / 13]).font(.system(size: w * 0.6)).foregroundStyle(cor).offset(y: h * 0.17)
            }
        }.frame(width: w, height: h).overlay(f.strokeBorder(on || mao ? Color(hex: "#ffd23c") : .black.opacity(0.4), lineWidth: on || mao ? 2.5 : 0.7)).shadow(color: .black.opacity(mao ? 0.5 : 0.2), radius: mao ? 4 : 1, y: mao ? 3 : 0.5)
    }
}
