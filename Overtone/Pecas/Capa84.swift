import SwiftUI

// O visual antigo segue o app de música do iOS 8.4: página branca, rosa no que se toca, e álbum, artista e playlist inteiros na cor da capa. Tudo desenhado aqui.

extension EnvironmentValues {
    /// A cor dos nomes numa página pintada pela capa. Vazia nas páginas brancas.
    @Entry var realce: Color? = nil
}

/// As cores de uma capa: o fundo vem da borda, os nomes do que mais contrasta com ele.
struct Paleta: Sendable, Equatable {
    var fundo = [0.93, 0.93, 0.94], nome = [0.1, 0.1, 0.12]
    /// A cor da barra de cima, quando ela fica por cima de uma foto.
    var barra: [Double]? = nil
    /// As páginas de playlist eram claras, com a cor das capas só no alto.
    var clara = false
    static var lista: Paleta { Epoca.claro ? Paleta(fundo: [0.992, 0.992, 0.98], nome: [0.02, 0.02, 0.02], clara: true) : Paleta(fundo: [0, 0, 0], nome: [1, 1, 1], clara: true) }
    var escura: Bool { Self.luz(fundo) < 0.24 }
    static func cor(_ c: [Double]) -> Color { Color(red: c[0], green: c[1], blue: c[2]) }
    static func luz(_ c: [Double]) -> Double { func l(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }; return 0.2126 * l(c[0]) + 0.7152 * l(c[1]) + 0.0722 * l(c[2]) }
    static func contraste(_ a: [Double], _ b: [Double]) -> Double { let x = luz(a), y = luz(b); return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
    nonisolated static func tira(_ i: UIImage) -> Paleta {
        let n = 36; guard let cg = i.cgImage else { return Paleta() }; var p = [UInt8](repeating: 0, count: n * n * 4)
        let ok = p.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .medium; c.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n)); return true
        }
        if !ok { return Paleta() }
        func junta(_ so: (Int, Int) -> Bool) -> [(n: Int, c: [Double])] {
            var g: [Int: (Int, [Double])] = [:]
            for y in 0..<n { for x in 0..<n where so(x, y) { let o = (y * n + x) * 4, c = [Double(p[o]) / 255, Double(p[o + 1]) / 255, Double(p[o + 2]) / 255], k = Int(c[0] * 5.99) * 36 + Int(c[1] * 5.99) * 6 + Int(c[2] * 5.99); var v = g[k] ?? (0, [0, 0, 0]); v.0 += 1; for j in 0..<3 { v.1[j] += c[j] }; g[k] = v } }
            return g.values.map { v in (n: v.0, c: v.1.map { $0 / Double(v.0) }) }.sorted { $0.n > $1.n }
        }
        func viva(_ c: [Double]) -> Double { let a = c.max() ?? 0, b = c.min() ?? 0; return a <= 0 ? 0 : (a - b) / a }
        guard var f = junta({ x, y in x < 3 || x >= n - 3 || y < 3 || y >= n - 3 }).first?.c else { return Paleta() }
        // meio-termo não deixa ler nem branco nem preto: escurece um pouco
        let l = luz(f); if l > 0.13, l < 0.3 { let k = pow(0.13 / l, 1 / 2.2); f = f.map { $0 * k } }
        let base = luz(f) < 0.24 ? [1.0, 1, 1] : [0.07, 0.07, 0.08]
        let a = junta { _, _ in true }.filter { $0.n >= 5 && viva($0.c) > 0.25 && contraste($0.c, f) >= 5 }.max { Double($0.n) * viva($0.c) < Double($1.n) * viva($1.c) }?.c
        if let a { return Paleta(fundo: f, nome: a) }
        // sem uma cor viva que dê pra ler: a cor clara que mais aparece, ou o branco puxado pro tom do fundo
        let c = junta { _, _ in true }.filter { $0.n >= 14 && contraste($0.c, f) >= 5.5 }.max { Double($0.n) * (0.25 + viva($0.c)) < Double($1.n) * (0.25 + viva($1.c)) }?.c
        let m = f.max() ?? 0, puro = m > 0.04 ? f.map { $0 / m } : [0.72, 0.8, 1], puxa = zip(base, puro).map { $0 * 0.74 + $1 * (base[0] > 0.5 ? 0.26 : 0) }
        return Paleta(fundo: f, nome: c.map { viva($0) > 0.08 ? $0 : puxa } ?? puxa)
    }
    @MainActor static var prontas: [String: Paleta] = [:]
    @MainActor static func de(_ c: String) async -> Paleta? {
        if let p = prontas[c] { return p }; guard let i = await Capas.eu.pega(c, 240) else { return nil }
        let p = await Task.detached { tira(i) }.value; if prontas.count > 400 { prontas = [:] }; prontas[c] = p; return p
    }
}

/// O que a página de dentro conta pra moldura: as cores dela, quando é pintada pela capa.
struct Pinta: PreferenceKey { static let defaultValue: Paleta? = nil; static func reduce(value: inout Paleta?, nextValue: () -> Paleta?) { value = value ?? nextValue() } }

/// O fundo de uma página do antigo: branco, ou a cor da capa quando a página é de um disco, artista ou lista.
struct NaCapa: ViewModifier {
    let c: String, pinta: Bool, faixa: Bool; var lista = false
    @State private var p: Paleta?
    func body(content: Content) -> some View {
        let q = lista ? Paleta.lista : pinta && !c.isEmpty ? p ?? Paleta.prontas[c] : nil
        content.foregroundStyle(q.map { AnyShapeStyle(Paleta.cor($0.nome)) } ?? AnyShapeStyle(.tinto)).preference(key: Pinta.self, value: q)
            .overlay { if faixa, let q { GeometryReader { g in let t = g.safeAreaInsets.top; brilho(q).frame(height: t, alignment: .top).clipped().offset(y: -t) }.allowsHitTesting(false) } }
            .background { ZStack(alignment: .top) { Color.papel; if let q { Paleta.cor(q.fundo); if faixa { brilho(q) } } }.ignoresSafeArea() }
            .animation(.easeOut(duration: 0.3), value: q)
            .task(id: c) { if pinta, !lista, !c.isEmpty { p = await Paleta.de(c) } }
    }
}
extension NaCapa {
    /// A luz da capa que desce do alto da tela e some na cor da página.
    fileprivate func brilho(_ q: Paleta) -> some View {
        ZStack { Paleta.cor(q.fundo); Color.clear.overlay { CapaCheia(c: c, lado: 120) }.clipped().blur(radius: 50, opaque: true).saturation(q.clara ? 1 : 1.4).opacity(q.clara ? 0.5 : 0.75).mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom) } }.frame(height: q.clara ? 270 : 340).clipped()
    }
}
/// A moldura de toda página aberta por cima de uma aba: a volta com nome, e a barra que some nas pintadas.
struct Moldura: ViewModifier {
    var de = ""
    @Environment(\.aba) private var aba
    @State private var q: Paleta?
    func body(content: Content) -> some View {
        let jeito: ColorScheme = q.map { $0.escura ? .dark : .light } ?? (Epoca.claro ? .light : .dark)
        content.toolbar { ToolbarItem(placement: .topBarLeading) { BotaoVolta(cor: q.map { Paleta.cor($0.barra ?? $0.nome) } ?? .rosa, de: de) }.sharedBackgroundVisibility(.hidden); if aba != .conta, aba != .busca { ToolbarItem(placement: .topBarTrailing) { LupaAntiga(cor: q.map { Paleta.cor($0.barra ?? $0.nome) } ?? .rosa) }.sharedBackgroundVisibility(.hidden) } }
            .navigationBarBackButtonHidden(true).background { Volta().frame(width: 0, height: 0) }
            .environment(\.realce, q.map { Paleta.cor($0.nome) }).environment(\.colorScheme, jeito)
            .toolbarColorScheme(jeito, for: .navigationBar).toolbarBackgroundVisibility(q == nil ? .automatic : .hidden, for: .navigationBar)
            .onPreferenceChange(Pinta.self) { n in MainActor.assumeIsolated { if q != n { q = n } } }
    }
}
/// A volta do iOS 8: a seta fina e o nome de onde se veio.
private struct BotaoVolta: View {
    let cor: Color; var de = ""
    @Environment(\.dismiss) private var volta
    @Environment(\.aba) private var aba
    @State private var nome = ""
    var body: some View {
        Button { volta() } label: { HStack(spacing: 5) { Image(systemName: "chevron.left").font(.system(size: 21, weight: .semibold)); Text(nome).font(.geist(17)).lineLimit(1).fixedSize() }.foregroundStyle(cor).frame(height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain).accessibilityLabel(tr("Back", "Voltar"))
            .onAppear {
                if !nome.isEmpty { return }; if !de.isEmpty { nome = de; return }
                let raiz: String = switch aba { case .inicio: tr("For You", "Pra você"); case .novo: tr("New", "Novo"); case .radio: tr("Radio", "Rádio"); case .amigos: tr("Friends", "Amigos"); case .biblioteca: tr("My Music", "Minha música"); case .busca: tr("Search", "Buscar"); case .conta: tr("Account", "Conta") }
                let l = Caminho.eu.pilhas[aba] ?? []; let n = l.count <= 1 ? raiz : Self.curto(l[l.count - 2]); nome = n.isEmpty || n.count > 14 ? tr("Back", "Voltar") : n
            }
    }
}
extension BotaoVolta {
    /// O nome da página de trás, quando ela tem um.
    fileprivate static func curto(_ r: Rota) -> String {
        let a = Acervo.eu
        switch r { case .album(let k): return a.porAlbum[k]?.t ?? ""; case .artista(let n): return n; case .genero(let k): return a.generos.first { $0.k == k }?.t ?? ""; case .mix(let k): return a.mixes.first { $0.k == k }?.t ?? ""; case .lista(let i): return a.playlists.first { $0.id == i }?.n ?? ""; case .livros: return "Audiobooks"; case .ajuste(.tudo): return tr("Settings", "Ajustes"); case .ajuste(.perfil): return tr("Account", "Conta"); default: return "" }
    }
}
/// O gesto de voltar pela borda continua valendo com o botão desenhado aqui.
private struct Volta: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Dono { Dono() }
    func updateUIViewController(_ v: Dono, context: Context) {}
    final class Dono: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); navigationController?.interactivePopGestureRecognizer?.delegate = self; navigationController?.interactivePopGestureRecognizer?.isEnabled = true }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { (navigationController?.viewControllers.count ?? 0) > 1 }
    }
}

/// Os desenhos das abas, no traço fino da época: apagados em contorno, acesos cheios.
struct FormaAba: View {
    let a: Aba, on: Bool
    var body: some View {
        Group { switch a {
        case .inicio: Image(systemName: on ? "heart.fill" : "heart").font(.system(size: 24, weight: .light))
        case .amigos: Image(systemName: on ? "person.2.fill" : "person.2").font(.system(size: 19, weight: .light))
        case .conta: EmptyView()
        case .novo: traco(Self.estrela)
        case .radio: if on { Self.disco.fill(style: FillStyle(eoFill: true)) } else { Self.ondas([5, 8.2, 11.4]).stroke(style: StrokeStyle(lineWidth: 1.1, lineCap: .round)).overlay { Self.ponto.fill() } }
        case .biblioteca: traco(Self.notas)
        case .busca: Self.lupa.stroke(style: StrokeStyle(lineWidth: on ? 2 : 1.1, lineCap: .round))
        } }.frame(width: 24, height: 24).accessibilityHidden(true)
    }
    private func traco(_ p: Path) -> some View { ZStack { if on { p.fill() }; p.stroke(style: StrokeStyle(lineWidth: 1.1, lineJoin: .miter)) } }
    private static func quadro(_ p: inout Path, _ l: [(CGFloat, CGFloat)]) { p.addLines(l.map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath() }
    private static func cabeca(_ p: inout Path, _ x: CGFloat, _ y: CGFloat) { p.addPath(Path(ellipseIn: CGRect(x: -3.1, y: -2.5, width: 6.2, height: 5)), transform: CGAffineTransform(translationX: x, y: y).rotated(by: -0.32)) }
    static let notas: Path = { var p = Path(); quadro(&p, [(6.6, 2.9), (18.5, 0.8), (18.5, 5), (6.6, 7.2)]); p.move(to: CGPoint(x: 6.6, y: 7.2)); p.addLine(to: CGPoint(x: 6.6, y: 20.2)); p.move(to: CGPoint(x: 18.5, y: 5)); p.addLine(to: CGPoint(x: 18.5, y: 17.8)); cabeca(&p, 3.7, 20.8); cabeca(&p, 15.6, 18.4); return p }()
    static let estrela: Path = { var p = Path(); quadro(&p, (0..<10).map { i in let r = i % 2 == 0 ? 11.4 : 4.36, t = Double(i) * .pi / 5 - .pi / 2; return (CGFloat(12 + r * cos(t)), CGFloat(12.8 + r * sin(t))) }); return p }()
    static let ponto = Path(ellipseIn: CGRect(x: 10, y: 10, width: 4, height: 4))
    static func ondas(_ r: [CGFloat]) -> Path { var p = Path(); for q in r { for m in [0.0, Double.pi] { let c = CGPoint(x: 12, y: 12); p.move(to: CGPoint(x: 12 + q * cos(m - 0.75), y: 12 + q * sin(m - 0.75))); p.addArc(center: c, radius: q, startAngle: .radians(m - 0.75), endAngle: .radians(m + 0.75), clockwise: false) } }; return p }
    static let disco: Path = { var p = Path(ellipseIn: CGRect(x: 0.3, y: 0.3, width: 23.4, height: 23.4)); p.addPath(ponto); p.addPath(ondas([5, 8.2]).strokedPath(StrokeStyle(lineWidth: 1.2, lineCap: .round))); return p }()
    static let lupa: Path = { var p = Path(ellipseIn: CGRect(x: 2, y: 2, width: 15, height: 15)); p.move(to: CGPoint(x: 15, y: 15)); p.addLine(to: CGPoint(x: 22, y: 22)); return p }()
}

/// O círculo de tocar em cima da capa.
struct TocaCapa: View {
    var lado: CGFloat = 28; let nome: String; var borda: CGFloat = 8; var on = false; var claro = false; let toca: () -> Void
    var body: some View { Button(action: toca) { Circle().fill(Color(white: claro ? 1 : 0.93).opacity(claro ? 1 : 0.82)).overlay { if claro { Circle().strokeBorder(.black.opacity(0.13), lineWidth: 0.7) } }.frame(width: lado, height: lado).overlay { Ic(on ? "pause-fill" : "play-fill", lado * 0.42).foregroundStyle(Color(white: claro ? 0.4 : 0.2)).offset(x: on ? 0 : lado * 0.04) }.padding(borda).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(nome) }
}
/// A linha de misturar, entre dois fios, com o desenho na direita.
struct LinhaMistura: View {
    @Environment(\.realce) private var realce
    let l: [Musica], de: String
    var body: some View { Button { Tocador.eu.mistura(l, de: de) } label: { HStack { Text(tr("Shuffle", "Misturar")).font(.geist(15)); Spacer(); Traco84(q: .mistura, alto: 17) }.foregroundStyle(realce ?? .tinto).frame(height: 47.5).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(l.isEmpty) }
}
/// O que se escolhe ver na biblioteca: o nome rosa no meio de um fio, que abre a folha com os desenhos.
struct Escolhe<T: Hashable>: View {
    let l: [(T, String, String)]; @Binding var v: T; @Binding var soAqui: Bool
    var body: some View {
        HStack(spacing: 14) {
            Color.risco.frame(height: 0.5)
            Button { Acoes.eu.abre(.lista) {
                ForEach(l, id: \.0) { o in Button { v = o.0 } label: { HStack(spacing: 11) { Group { if o.2 == "square.stack" { DiscoNota() } else { Image(systemName: o.2).font(.system(size: 20, weight: .light)) } }.frame(width: 28); Text(o.1); Spacer(); if v == o.0 { Image(systemName: "checkmark").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.rosa) } } } }
                Section { SoAqui(v: $soAqui) }
            } } label: { HStack(spacing: 5) { Text(l.first { $0.0 == v }?.1 ?? "").font(.geist(17.5)); Bico() }.foregroundStyle(Color.rosa).fixedSize().frame(height: 30).contentShape(Rectangle().inset(by: -10)) }.buttonStyle(.plain)
            Color.risco.frame(height: 0.5)
        }.padding(.horizontal, margem)
    }
    private struct SoAqui: View { @Binding var v: Bool; var body: some View { Toggle(isOn: $v) { VStack(alignment: .leading, spacing: 2) { Text(tr("Show Music Available Offline", "Mostrar só o deste iPhone")).font(.geist(16)); Text(tr("Only show music stored on this iPhone.", "Mostra só o que está guardado aqui.")).font(.geist(10.5)).opacity(0.75) }.foregroundStyle(.tinto.opacity(0.82)) }.padding(.horizontal, 10).frame(height: 56) } }
}

/// O que está tocando: pausar na esquerda, o nome no meio, o menu na direita e o tempo num fio rosa em cima.
struct TocadaAntiga: View {
    let x: Musica
    var body: some View {
        let t = Tocador.eu
        VStack(spacing: 0) {
            Color.risco.frame(height: 0.5)
            HStack(spacing: 0) {
                BotaoIc(ic: t.anda ? "pause-fill" : "play-fill", nome: t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"), tam: 17, area: 46) { t.alterna() }.foregroundStyle(Color.rosa)
                Button { Caminho.eu.aberto = true } label: {
                    VStack(spacing: 1) {
                        Text(x.t.isEmpty ? " " : x.t).font(.geist(12.5)); Text(t.longe.map(\.titulo) ?? Amigos.eu.junto.map { tr("With \(Amigos.eu.chama($0))", "Com \(Amigos.eu.chama($0))") } ?? Sintonia.eu.nome(t.de) ?? (x.al.isEmpty ? x.a : x.a + " \u{2014} " + x.al)).font(.geist(11)).foregroundStyle(Color.t2)
                    }.lineLimit(1).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityHint(tr("Opens the player", "Abre a tela de tocar"))
                Cardapio(c: x.c, t: x.t, s: x.a) { if Amigos.eu.junto != nil { Button(role: .destructive) { Amigos.eu.sai() } label: { Text(tr("Stop listening together", "Parar de ouvir junto")) } }; MenuMusica(x: x) } label: { Pontos(cor: .rosa).padding(.trailing, margem) }.accessibilityLabel(tr("More", "Mais"))
            }.frame(height: 40)
            Tempo()
        }.simultaneousGesture(DragGesture(minimumDistance: 14).onEnded { e in
            let x = e.translation.width, y = e.translation.height
            if y < -24, abs(y) > abs(x) { Caminho.eu.aberto = true } else if abs(x) > 60, abs(x) > abs(y) * 1.5 { if x < 0 { t.proxima() } else { t.volta() } }
        })
    }
    private struct Tempo: View { var body: some View { let r = Relogio.eu; GeometryReader { g in ZStack(alignment: .leading) { Color.tinto.opacity(0.14); Color.rosa.frame(width: g.size.width * min(1, max(0, r.seg / max(1, r.dur)))) } }.frame(height: 1.5).accessibilityHidden(true) } }
}

/// Os discos empilhados com uma nota dentro.
struct DiscoNota: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Path { p in p.move(to: CGPoint(x: 4.5, y: 0.6)); p.addLine(to: CGPoint(x: 16.5, y: 0.6)); p.move(to: CGPoint(x: 2.5, y: 3)); p.addLine(to: CGPoint(x: 18.5, y: 3)) }.stroke(lineWidth: 1.1)
            Rectangle().strokeBorder(lineWidth: 1.2).frame(width: 21, height: 17).overlay { Image(systemName: "music.note").font(.system(size: 10)) }
        }.frame(width: 21, height: 22.5).accessibilityHidden(true)
    }
}
