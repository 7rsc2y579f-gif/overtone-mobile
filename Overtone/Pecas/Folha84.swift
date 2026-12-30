import SwiftUI

// As folhas que sobem de baixo, os avisos e as chaves de ligar, desenhados como em 2015. No visual de sempre, tudo aqui vira o menu do próprio iOS.

/// O que está aberto por cima do app. Fica numa janela só dele, pra aparecer também em cima da tela de tocar e das outras folhas.
@MainActor @Observable final class Acoes {
    static let eu = Acoes()
    enum Jeito { case menu, lista, aviso }
    struct Aberta: Identifiable { let id = UUID(); let c, t, s: String, jeito: Jeito, corpo: AnyView }
    private(set) var atual: Aberta?
    @ObservationIgnored private var janela: UIWindow?
    @ObservationIgnored private weak var antes: UIWindow?
    func abre<C: View>(c: String = "", t: String = "", s: String = "", _ jeito: Jeito = .menu, @ViewBuilder _ corpo: () -> C) {
        guard let cena = cenasDaqui.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }) else { return }
        let w = janela ?? UIWindow(windowScene: cena)
        if janela == nil { let h = UIHostingController(rootView: CamadaAcoes()); h.view.backgroundColor = .clear; w.rootViewController = h; w.backgroundColor = .clear; w.windowLevel = .alert - 1; janela = w }
        if w.isHidden { antes = cena.keyWindow }
        w.overrideUserInterfaceStyle = Epoca.claro ? .light : .dark; w.isHidden = false; if jeito == .aviso { w.makeKey() }
        let n = Aberta(c: c, t: t, s: s, jeito: jeito, corpo: AnyView(corpo()))
        withAnimation(.easeOut(duration: 0.28)) { atual = n }
    }
    func fecha() {
        withAnimation(.easeOut(duration: 0.24)) { atual = nil }
        Task { try? await Task.sleep(for: .milliseconds(300)); if atual == nil, let w = janela { w.isHidden = true; w.rootViewController = nil; janela = nil; antes?.makeKey() } }
    }
}
extension EnvironmentValues { @Entry var naFolha = false }

private struct CamadaAcoes: View {
    var body: some View {
        let a = Acoes.eu.atual
        ZStack(alignment: .bottom) {
            if let a {
                Color.black.opacity(0.4).ignoresSafeArea().transition(.opacity).onTapGesture { if a.jeito != .aviso { Acoes.eu.fecha() } }.accessibilityHidden(true)
                if a.jeito == .aviso { Aviso(a: a).frame(maxWidth: .infinity, maxHeight: .infinity).transition(.scale(scale: 1.15).combined(with: .opacity)) } else { FolhaDeBaixo(a: a).id(a.id).transition(.move(edge: .bottom)) }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom).font(.geist(16)).foregroundStyle(.tinto).tint(Color.rosa).toggleStyle(ChaveAntiga()).environment(\.naFolha, true).accessibilityAddTraits(.isModal)
    }
}
private extension View {
    /// O branco leitoso que deixa passar um pouco da cor de trás.
    func leitoso() -> some View { background { ZStack { VidroAntigo(); Color.dia(Color(white: 1).opacity(0.72), Color(white: 0.17).opacity(0.6)) } }.clipShape(RoundedRectangle(cornerRadius: 4)) }
}
/// Os blocos: o alto com a capa, as opções em grupos e o Cancelar separado.
private struct FolhaDeBaixo: View {
    let a: Acoes.Aberta
    var body: some View {
        let alto: CGFloat = a.jeito == .lista ? 50 : 44
        VStack(spacing: 8) {
            ViewThatFits(in: .vertical) { bloco; ScrollView { bloco }.scrollBounceBehavior(.basedOnSize) }.leitoso()
            Button { Acoes.eu.fecha() } label: { Text(tr("Cancel", "Cancelar")).font(.geist(a.jeito == .lista ? 17 : 20, 550)).foregroundStyle(Color.rosa).frame(maxWidth: .infinity).frame(height: alto).background(Color.dia(Color(white: 1), Color(white: 0.17)), in: RoundedRectangle(cornerRadius: 4)).contentShape(Rectangle()) }.buttonStyle(.plain)
        }.padding(.horizontal, 8).padding(.bottom, 4).padding(.top, 8).frame(maxWidth: 460)
    }
    private var bloco: some View {
        VStack(spacing: 0) {
            if !a.t.isEmpty {
                VStack(spacing: 2) { Text(a.t).font(.geist(12.5, 550)).lineLimit(a.s.isEmpty ? 4 : 1); if !a.s.isEmpty { Text(a.s).font(.geist(11.5)).lineLimit(a.c.isEmpty ? 4 : 1) } }.multilineTextAlignment(.center).foregroundStyle(.tinto.opacity(0.7)).padding(.horizontal, a.c.isEmpty ? 14 : 46).padding(.vertical, 6).frame(maxWidth: .infinity, minHeight: 44)
                    .overlay(alignment: .leading) { if !a.c.isEmpty { Capa(c: a.c, lado: 36, raio: 0).padding(.leading, 4) } }
                Rectangle().fill(.tinto.opacity(0.24)).frame(height: 2)
            }
            Group(sections: a.corpo) { g in
                let cheias = g.filter { !$0.content.isEmpty }
                ForEach(cheias) { s in
                    if s.id != cheias.first?.id { Rectangle().fill(.tinto.opacity(a.jeito == .lista ? 0.2 : 0.24)).frame(height: a.jeito == .lista ? 0.5 : 2) }
                    if !s.header.isEmpty { s.header.font(.geist(12)).foregroundStyle(.tinto.opacity(0.6)).frame(maxWidth: .infinity).frame(height: 26); Fio84() }
                    ForEach(s.content) { x in x; if x.id != s.content.last?.id { Fio84() } }
                }
            }.buttonStyle(LinhaAcao(lista: a.jeito == .lista)).controlGroupStyle(GrupoAcao())
        }
    }
}
private struct Fio84: View { var body: some View { Rectangle().fill(.tinto.opacity(0.2)).frame(height: 0.5) } }
private struct GrupoAcao: ControlGroupStyle { func makeBody(configuration: Configuration) -> some View { VStack(spacing: 0) { Group(subviews: configuration.content) { l in ForEach(l) { x in x; if x.id != l.last?.id { Fio84() } } } } } }
/// Uma opção da folha: fecha a folha e faz o que foi pedido.
private struct LinhaAcao: PrimitiveButtonStyle {
    var lista = false
    func makeBody(configuration c: Configuration) -> some View { Button { Acoes.eu.fecha(); c.trigger() } label: { c.label }.buttonStyle(Cara(lista: lista)) }
    private struct Cara: ButtonStyle {
        let lista: Bool
        func makeBody(configuration c: Configuration) -> some View {
            Group { if lista { c.label.font(.geist(16)).foregroundStyle(.tinto.opacity(0.82)).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).frame(minHeight: 50) } else { c.label.labelStyle(.titleOnly).font(.geist(20.5)).foregroundStyle(Color.rosa).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: 44) } }.background(.tinto.opacity(c.isPressed ? 0.12 : 0)).contentShape(Rectangle())
        }
    }
}
/// O aviso no meio da tela, com um campo e os botões lado a lado.
private struct Aviso: View {
    let a: Acoes.Aberta
    var body: some View {
        VStack(spacing: 0) {
            Text(a.t).font(.geist(17, 550)).multilineTextAlignment(.center).padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 14)
            Group(subviews: a.corpo) { l in
                l.first.textFieldStyle(.plain).font(.geist(14)).padding(.horizontal, 6).frame(height: 27).background(Color.papel).overlay(Rectangle().strokeBorder(.tinto.opacity(0.35), lineWidth: 0.5)).padding(.horizontal, 16).padding(.bottom, 18)
                Fio84()
                // o Cancelar sempre à esquerda, como era
                HStack(spacing: 0) { ForEach(Array(l.dropFirst().reversed())) { x in x; if x.id != l.dropFirst().first?.id { Rectangle().fill(.tinto.opacity(0.2)).frame(width: 0.5) } } }.frame(height: 44)
            }.buttonStyle(BotaoAviso())
        }.frame(width: 270).leitoso().clipShape(RoundedRectangle(cornerRadius: 7))
    }
}
private struct BotaoAviso: PrimitiveButtonStyle { func makeBody(configuration c: Configuration) -> some View { Button { Acoes.eu.fecha(); c.trigger() } label: { c.label.font(.geist(17, c.role == .cancel ? 400 : 550)).foregroundStyle(Color.rosa).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle()) }.buttonStyle(.plain) } }

/// Um menu: o do iOS no visual de sempre, a folha que sobe de baixo no antigo.
struct Cardapio<C: View, R: View>: View {
    var c = "", t = "", s = ""
    @ViewBuilder let menu: () -> C
    @ViewBuilder let label: () -> R
    @Environment(\.naFolha) private var dentro
    var body: some View {
        if !Epoca.on { Menu(content: menu, label: label) } else if dentro { Button(action: abre, label: label) } else { Button(action: abre, label: label).buttonStyle(.plain) }
    }
    private func abre() { Acoes.eu.abre(c: c, t: t, s: s, .menu, menu) }
}
/// Escolher um entre vários dentro de um menu.
struct Opcoes<T: Hashable>: View {
    let t: String, l: [(T, String)]; @Binding var v: T
    var body: some View { if Epoca.on { ForEach(l, id: \.0) { o in Button { v = o.0 } label: { HStack(spacing: 8) { Text(o.1); if v == o.0 { Image(systemName: "checkmark").font(.system(size: 15, weight: .semibold)) } } } } } else { Picker(t, selection: $v) { ForEach(l, id: \.0) { Text($0.1).tag($0.0) } } } }
}
/// O toque longo que abre a folha. Cancela o toque de baixo, pra não tocar a música junto.
private struct Segura: UIGestureRecognizerRepresentable {
    let f: () -> Void
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let g = UILongPressGestureRecognizer(); g.minimumPressDuration = 0.45; return g }
    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) { if g.state == .began { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); f() } }
}
extension View {
    @ViewBuilder func segura<M: View>(c: String = "", t: String = "", s: String = "", @ViewBuilder _ menu: @escaping () -> M) -> some View {
        if Epoca.on { gesture(Segura { Acoes.eu.abre(c: c, t: t, s: s, .menu, menu) }) } else if t.isEmpty { contextMenu { menu() } } else { contextMenu { menu() } preview: { Previa(c: c, t: t, s: s) } }
    }
    @ViewBuilder func confirma<A: View>(_ t: String, isPresented p: Binding<Bool>, titleVisibility: Visibility = .visible, aviso: String = "", @ViewBuilder _ acoes: @escaping () -> A) -> some View {
        if Epoca.on { onChange(of: p.wrappedValue) { _, v in if v { p.wrappedValue = false; Acoes.eu.abre(t: t, s: aviso, .menu, acoes) } } } else { confirmationDialog(t, isPresented: p, titleVisibility: titleVisibility, actions: acoes) { if !aviso.isEmpty { Text(aviso) } } }
    }
    @ViewBuilder func aviso<A: View>(_ t: String, isPresented p: Binding<Bool>, @ViewBuilder _ acoes: @escaping () -> A) -> some View {
        if Epoca.on { onChange(of: p.wrappedValue) { _, v in if v { Acoes.eu.abre(t: t, .aviso, acoes) } }.onChange(of: Acoes.eu.atual?.id) { _, n in if n == nil, p.wrappedValue { p.wrappedValue = false } } } else { alert(t, isPresented: p, actions: acoes) }
    }
}
/// Mandar um texto pra outro app, de onde não há um botão do próprio iOS.
@MainActor func envia(_ t: String) {
    guard let c = cenasDaqui.compactMap({ $0 as? UIWindowScene }).first, var v = c.windows.first(where: { $0.windowLevel == .normal })?.rootViewController else { return }
    while let p = v.presentedViewController { v = p }; v.present(UIActivityViewController(activityItems: [t], applicationActivities: nil), animated: true)
}

/// A chave de ligar do iOS 8: verde cheia, ou branca com contorno.
struct ChaveAntiga: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        HStack(spacing: 10) { c.label; Spacer(minLength: 0)
            Capsule().fill(c.isOn ? Color(red: 0.298, green: 0.851, blue: 0.392) : Color.papel).overlay { Capsule().strokeBorder(.tinto.opacity(c.isOn ? 0 : 0.13), lineWidth: 1.5) }.frame(width: 51, height: 31)
                .overlay(alignment: c.isOn ? .trailing : .leading) { Circle().fill(Color(white: 1)).shadow(color: .black.opacity(0.28), radius: 2.5, y: 2).padding(1.5) }.contentShape(Capsule()).onTapGesture { withAnimation(.spring(duration: 0.25)) { c.isOn.toggle() } }
        }.accessibilityElement(children: .combine).accessibilityAddTraits(.isToggle).accessibilityValue(c.isOn ? tr("On", "Ligado") : tr("Off", "Desligado")).accessibilityAction { c.isOn.toggle() }
    }
}
/// Escolher um valor nos Ajustes: no antigo, a linha abre uma página com o risquinho no escolhido.
struct EscolheAjuste<T: Hashable>: View {
    let t: String, l: [(T, String)]; @Binding var v: T
    var body: some View {
        if Epoca.on { NavigationLink { Pagina(t: t, l: l, v: $v).modifier(Moldura(de: tr("Back", "Voltar"))) } label: { HStack { Text(t); Spacer(minLength: 8); Text(l.first { $0.0 == v }?.1 ?? "").foregroundStyle(Color.t2).lineLimit(1) } } } else { Picker(t, selection: $v) { ForEach(l, id: \.0) { Text($0.1).tag($0.0) } } }
    }
    private struct Pagina: View {
        let t: String, l: [(T, String)]; @Binding var v: T
        @State private var aqui: T?
        var body: some View { List { ForEach(l, id: \.0) { o in Button { aqui = o.0; v = o.0 } label: { HStack { Text(o.1).foregroundStyle(.tinto); Spacer(); if (aqui ?? v) == o.0 { Image(systemName: "checkmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.rosa) } }.contentShape(Rectangle()) }.buttonStyle(.plain) }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }.emGrupos().navigationTitle(t).navigationBarTitleDisplayMode(.inline) }
    }
}

/// A barra de cima das abas: a conta na esquerda, o nome no meio e a lupa na direita. As páginas passam por baixo dela.
struct BarraAntiga<C: View>: View {
    var mais: AnyView? = nil
    @ViewBuilder let centro: () -> C
    var body: some View {
        ZStack {
            centro()
            HStack(spacing: 0) {
                Button { Caminho.eu.aba = .conta } label: { Group { if let f = Perfil.eu.foto { Image(uiImage: f).resizable().interpolation(.high).scaledToFill().frame(width: 23, height: 23).clipShape(Circle()).frame(width: 27, height: 27).overlay { Circle().strokeBorder(Color.rosa, lineWidth: 1.2) } } else { Traco84(q: .pessoa).foregroundStyle(Color.rosa) } }.frame(width: 44, height: 44, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Settings", "Ajustes"))
                Spacer(); if let mais { mais }; LupaAntiga(cor: .rosa)
            }
        }.padding(.horizontal, margem).frame(maxWidth: .infinity).frame(height: 44).background { VidroAntigo().ignoresSafeArea(edges: .top) }.overlay(alignment: .bottom) { Rectangle().fill(.tinto.opacity(0.3)).frame(height: 0.5) }
    }
}
struct LupaAntiga: View {
    let cor: Color
    var body: some View { Button { Caminho.eu.aba = .busca } label: { FormaAba.lupa.stroke(style: StrokeStyle(lineWidth: 2.1)).frame(width: 24, height: 24).scaleEffect(0.78, anchor: .trailing).foregroundStyle(cor).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Search", "Buscar")) }
}
/// O vidro branco do iOS 8, que o sistema ainda tem: deixa passar bem de leve a cor do que está atrás.
struct VidroAntigo: UIViewRepresentable {
    func makeUIView(context: Context) -> UIVisualEffectView { let v = UIVisualEffectView(effect: UIBlurEffect(style: Epoca.claro ? .extraLight : .dark)); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ v: UIVisualEffectView, context: Context) { v.effect = UIBlurEffect(style: Epoca.claro ? .extraLight : .dark) }
}
/// Os desenhos do player de 2015, no traço fino.
struct Traco84: View {
    enum Qual { case mistura, repete, umaSo, fila, tela, pessoa }
    let q: Qual; var alto: CGFloat = 20
    var body: some View {
        Group { switch q {
        case .mistura: Self.mistura.stroke(style: fio)
        case .repete: Self.repete.stroke(style: fio)
        case .umaSo: ZStack { Self.repete.stroke(style: fio); Text("1").font(.geist(8.5, 600)) }
        case .fila: ZStack { Self.pontos.fill(); Self.linhas.stroke(style: StrokeStyle(lineWidth: 1.3)) }
        case .tela: ZStack { Self.tela.stroke(style: StrokeStyle(lineWidth: 1.4)); Self.bico.fill() }
        case .pessoa: ZStack { Circle().strokeBorder(lineWidth: 1.2).frame(width: 26, height: 26); Self.busto.fill().frame(width: 26, height: 20).clipShape(Circle().inset(by: 2.2).size(width: 26, height: 26).offset(y: -3)) }
        } }.frame(width: 26, height: 20).scaleEffect(alto / 20).frame(width: 26 * alto / 20, height: alto).accessibilityHidden(true)
    }
    private var fio: StrokeStyle { StrokeStyle(lineWidth: 1.4, lineCap: .butt, lineJoin: .miter) }
    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private static func seta(_ q: inout Path, _ x: CGFloat, _ y: CGFloat, _ d: CGFloat) { q.move(to: p(x - 3.4 * d, y - 3.4)); q.addLine(to: p(x, y)); q.addLine(to: p(x - 3.4 * d, y + 3.4)) }
    static let mistura: Path = { var q = Path()
        q.move(to: p(1, 5)); q.addLine(to: p(5, 5)); q.addCurve(to: p(18, 15), control1: p(11, 5), control2: p(12, 15)); q.addLine(to: p(24.4, 15))
        q.move(to: p(1, 15)); q.addLine(to: p(5, 15)); q.addCurve(to: p(18, 5), control1: p(11, 15), control2: p(12, 5)); q.addLine(to: p(24.4, 5))
        seta(&q, 25, 5, 1); seta(&q, 25, 15, 1); return q }()
    static let repete: Path = { var q = Path()
        q.move(to: p(2.4, 11)); q.addCurve(to: p(8, 5), control1: p(2.4, 7), control2: p(4.4, 5)); q.addLine(to: p(20.4, 5)); seta(&q, 21, 5, 1)
        q.move(to: p(23.6, 9)); q.addCurve(to: p(18, 15), control1: p(23.6, 13), control2: p(21.6, 15)); q.addLine(to: p(5.6, 15)); seta(&q, 5, 15, -1); return q }()
    static let pontos: Path = { var q = Path(); for y in [3.0, 10, 17] { q.addEllipse(in: CGRect(x: 1.5, y: y - 1.1, width: 2.2, height: 2.2)) }; return q }()
    static let linhas: Path = { var q = Path(); for y in [3.0, 10, 17] { q.move(to: p(7, y)); q.addLine(to: p(25, y)) }; return q }()
    static let tela: Path = { var q = Path(); q.move(to: p(7.5, 14.5)); q.addLine(to: p(2, 14.5)); q.addLine(to: p(2, 1.5)); q.addLine(to: p(24, 1.5)); q.addLine(to: p(24, 14.5)); q.addLine(to: p(18.5, 14.5)); return q }()
    static let bico: Path = { var q = Path(); q.addLines([p(13, 10.4), p(20, 18.6), p(6, 18.6)]); q.closeSubpath(); return q }()
    static let busto: Path = { var q = Path(ellipseIn: CGRect(x: 8.9, y: 1.6, width: 8.2, height: 10.6)); q.addRect(CGRect(x: 10.8, y: 10, width: 4.4, height: 5)); q.addEllipse(in: CGRect(x: 3.4, y: 13.6, width: 19.2, height: 13)); return q }()
}
struct NomeBarra: View { let t: String; var body: some View { Text(t).font(.geist(17, 550)).lineLimit(1).accessibilityAddTraits(.isHeader) } }
extension View {
    /// Põe a barra antiga em cima de uma página de aba.
    func comBarra<B: View>(@ViewBuilder _ b: () -> B) -> some View { safeAreaInset(edge: .top, spacing: 0) { b() }.toolbar(.hidden, for: .navigationBar) }
    /// O espaço das abas embaixo, já que no antigo a página passa por trás delas.
    @ViewBuilder func sobreAsAbas() -> some View { if Epoca.on { safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: Caminho.eu.pe) } } else { self } }
}
/// Uma linha com capa, nome, quanto tem e os três pontos.
struct Fileira<M: View>: View {
    let r: Rota; let c, t, s: String; var lado: CGFloat = 56; var arte: AnyView? = nil; var ponta = false; @ViewBuilder let menu: () -> M
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                NavigationLink(value: r) { HStack(spacing: 8) { Group { if let arte { arte } else { Capa(c: c, lado: lado, raio: 0) } }.frame(width: lado, height: lado); VStack(alignment: .leading, spacing: 3) { Text(t).font(.geist(15)).lineLimit(lado > 50 ? 2 : 1); if !s.isEmpty { Text(s).font(.geist(11.5)).foregroundStyle(Color.t2).lineLimit(1) } }; Spacer(minLength: 6) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.99))
                if M.self != EmptyView.self { Cardapio(c: c, t: t, s: s, menu: menu) { Pontos(cor: .rosa) }.accessibilityLabel(tr("More", "Mais")) } else { Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.t3) }
            }.padding(.trailing, margem).padding(.vertical, lado > 50 ? 8 : 4)
            Rectangle().fill(Color.risco).frame(height: 0.5).padding(.trailing, ponta ? 0 : margem)
        }.padding(.leading, margem)
    }
}
struct Pontos: View { let cor: Color; var body: some View { HStack(spacing: 2.6) { ForEach(0..<3, id: \.self) { _ in Circle().frame(width: 3, height: 3) } }.foregroundStyle(cor).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) } }
/// O A a Z rosa na beira direita: passa o dedo e a lista vai junto.
struct IndiceAntigo: View {
    let l: [String]; let vai: (String) -> Void
    @State private var ultima = ""
    var body: some View {
        GeometryReader { g in
            let h = min(15, g.size.height / CGFloat(max(1, l.count)))
            VStack(spacing: 0) { ForEach(l, id: \.self) { Text($0).font(.geist(10.5, 550)).frame(width: 15, height: h) } }.foregroundStyle(Color.rosa).contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { e in let k = l[min(l.count - 1, max(0, Int(e.location.y / h)))]; if k != ultima { ultima = k; UISelectionFeedbackGenerator().selectionChanged(); vai(k) } }.onEnded { _ in ultima = "" }).frame(maxHeight: .infinity)
        }.frame(width: 15).accessibilityHidden(true)
    }
}

// MARK: as linhas das páginas que a Apple não tinha
/// O botão cheio do visual de sempre vira só contorno no antigo.
@MainActor var cheia: Double { Epoca.on ? 0.1 : 1 }
extension Color { static var noCheio: Color { Epoca.on ? .rosa : .sobre } }
extension View {
    /// No antigo, toda linha tem a mesma folga e um fio embaixo que vai até a borda.
    @ViewBuilder func linha84(_ folga: CGFloat = 8) -> some View { if Epoca.on { VStack(spacing: 0) { self.padding(.vertical, folga); Traco(recuo: margem) } } else { self } }
    /// Um cartão arredondado no de sempre; no antigo, uma linha da página como as outras.
    @ViewBuilder func caixa84(_ h: CGFloat, _ v: CGFloat, _ r: CGFloat) -> some View { if Epoca.on { padding(.horizontal, margem).linha84() } else { padding(.horizontal, h).padding(.vertical, v).placa(0.1, .cartao(r)).padding(.horizontal, margem) } }
    /// Várias linhas juntas: cartão no de sempre, de ponta a ponta entre dois fios no antigo.
    @ViewBuilder func grupo84(_ r: CGFloat) -> some View { if Epoca.on { VStack(spacing: 0) { Traco(recuo: 0); self; Traco(recuo: 0) } } else { placa(0.1, .cartao(r)).padding(.horizontal, margem) } }
}
/// Uma ação escrita em rosa, na largura da página.
struct AcaoRosa: View {
    let t: String; var seta = false; var conta = 0; let f: () -> Void
    @Environment(\.realce) private var realce
    var body: some View { VStack(spacing: 0) { Button(action: f) { HStack(spacing: 8) { Text(t).font(.geist(17)).lineLimit(1); Spacer(minLength: 6); if conta > 0 { Text("\(conta)").font(.geist(17)) }; if seta { Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.t3) } }.foregroundStyle(realce ?? .rosa).padding(.horizontal, margem).frame(height: 47.5).contentShape(Rectangle()) }.buttonStyle(.plain); Traco(recuo: margem) } }
}
/// Um livro na estante: a capa em pé, o nome e o autor.
struct LinhaLivro: View {
    let c, t: String, tem: Bool, s: String; var vem = false
    var body: some View { VStack(spacing: 0) { HStack(spacing: 12) { CapaLivro(c: c, t: t, tem: tem, larga: 44, raio: 0); VStack(alignment: .leading, spacing: 3) { Text(t).font(.geist(16)).lineLimit(2).multilineTextAlignment(.leading); if !s.isEmpty { Text(s).font(.geist(12)).foregroundStyle(Color.t2).lineLimit(1) } }; Spacer(minLength: 6); if vem { ProgressView() } else { Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.t3) } }.padding(.horizontal, margem).padding(.vertical, 7).contentShape(Rectangle()); Traco(recuo: margem + 56) } }
}

/// Onde tocar, na folha de 2015: um aparelho por linha e o risquinho no que está tocando.
@MainActor func abreOnde84() {
    Acoes.eu.abre(t: tr("Where to Play", "Onde tocar"), .lista) {
        let g = Ligados.eu, t = Tocador.eu
        Button { if let d = t.longe { Task { await g.trazPraCa(d) } } } label: { Aparelho84(ic: "iphone", t: tr("This iPhone", "Este iPhone"), s: t.saida, on: t.longe == nil) }
        ForEach(g.outros.filter { $0.vivo || (!$0.id.isEmpty && Acervo.eu.porId[$0.id] != nil) }, id: \.ap) { d in
            let on = d.ap == t.longe?.ap
            Button { if !on { Task { if d.vivo { await g.leva(pra: d) } else { await g.trazPraCa(d) } } } } label: { Aparelho84(ic: d.tipo == "iphone" ? "iphone" : "desktopcomputer", t: d.titulo, s: d.vivo ? d.saida : tr("Continue here: \(Acervo.eu.porId[d.id]?.t ?? "")", "Continuar aqui: \(Acervo.eu.porId[d.id]?.t ?? "")"), on: on) }
        }
        Aparelho84(ic: "airplayaudio", t: "AirPlay", s: "", on: false).font(.geist(16)).foregroundStyle(.tinto.opacity(0.82)).padding(.horizontal, 10).frame(minHeight: 50).overlay { AirPlay() }
    }
}
private struct Aparelho84: View {
    let ic, t, s: String, on: Bool
    var body: some View { HStack(spacing: 11) { Image(systemName: ic).font(.system(size: 19, weight: .light)).frame(width: 28); VStack(alignment: .leading, spacing: 1) { Text(t); if !s.isEmpty { Text(s).font(.geist(10.5)).opacity(0.7) } }.lineLimit(1); Spacer(minLength: 6); if on { Image(systemName: "checkmark").font(.system(size: 14, weight: .medium)).foregroundStyle(Color.rosa) } }.contentShape(Rectangle()) }
}
