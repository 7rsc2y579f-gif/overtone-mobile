import CoreSpotlight
import SwiftUI

@main struct OvertoneApp: App {
    @Environment(\.scenePhase) private var fase
    @UIApplicationDelegateAdaptor(Gira.self) private var gira
    init() {
        Epoca.barra()
    }
    @AppStorage("classico") private var classico = false
    @AppStorage("classicoPreto") private var preto = false
    var body: some Scene {
        WindowGroup { Raiz().task { Espelho.eu.comeca() }.preferredColorScheme(Ipod.eu.ligado ? (Ipod.eu.claroFora ? .light : .dark) : classico && !preto ? .light : .dark).tint(classico ? Color.rosa : Color(white: 1)) }
            .onChange(of: fase) { _, f in if f == .background { Livros.eu.salva(); Amigos.eu.segura(true) }; if f == .active, Ipod.eu.ligado { Task { await Acervo.eu.voltou() }; return }; if f == .active { Amigos.eu.segura(false); Amigos.eu.acorda() }; if f == .active, Casa.pronta { Ligados.eu.religa(); Espelho.eu.conta(); Task { await Acervo.eu.voltou(); await Perfil.eu.acerta(); Prontas.eu.roda(); Espaco.confere() } } }
    }
}

/// O iPhone só vira de lado na tela de tocar.
final class Gira: NSObject, UIApplicationDelegate {
    static var pode = false
    func application(_ a: UIApplication, configurationForConnecting s: UISceneSession, options o: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let i = o.shortcutItem { Pedido.faz(i.type) }; let c = UISceneConfiguration(name: nil, sessionRole: s.role); c.delegateClass = Cena.self; return c
    }
    func application(_ a: UIApplication, supportedInterfaceOrientationsFor w: UIWindow?) -> UIInterfaceOrientationMask { Self.pode ? .allButUpsideDown : .portrait }
    @MainActor static func deixa(_ v: Bool) {
        if pode == v { return }; pode = v
        for c in cenasDaqui.compactMap({ $0 as? UIWindowScene }) { var t = c.keyWindow?.rootViewController; while let v = t { v.setNeedsUpdateOfSupportedInterfaceOrientations(); t = v.presentedViewController }; if !v { c.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) } }
    }
}

/// Recebe o toque longo no ícone quando o app já estava aberto.
final class Cena: NSObject, UIWindowSceneDelegate {
    func windowScene(_ w: UIWindowScene, performActionFor i: UIApplicationShortcutItem, completionHandler f: @escaping (Bool) -> Void) { Pedido.faz(i.type); f(true) }
}

enum Aba: String, Hashable, CaseIterable { case inicio, novo, radio, amigos, biblioteca, busca, conta }

/// Onde a pessoa está. A tela de tocar também usa, pra abrir o álbum ou o artista por trás dela.
@MainActor @Observable final class Caminho {
    static let eu = Caminho()
    var aba = Aba.inicio { didSet { if oldValue != aba, oldValue != .busca, oldValue != .conta { antes = oldValue } } }
    /// De onde se saiu pra buscar ou mexer nos Ajustes, no visual antigo.
    private(set) var antes = Aba.inicio
    /// A altura da barra de baixo, que no antigo fica por cima das páginas.
    var pe: CGFloat = 0
    var aberto = false
    var pilhas: [Aba: [Rota]] = [:]
    var creditos: Musica?
    var poeEm: [Musica]?
    var onde = false
    var chaveVoz = false
    var cartao: Musica?
    /// Um convite de amigo que chegou por link e ainda não foi respondido.
    var convite = ""
    /// O que foi pedido de fora do app antes da biblioteca chegar.
    var pedido = ""
    /// Um link de música que veio de outro app, pra busca achar.
    var elo = ""
    var lingua = Lingua.escolha
    /// Muda quando o visual troca, pra tudo nascer de novo.
    var visual = 0
    func pilha(_ a: Aba) -> Binding<[Rota]> { Binding(get: { self.pilhas[a] ?? [] }, set: { self.pilhas[a] = $0 }) }
    func vai(_ r: Rota) { aberto = false; if Epoca.on, r == .amigos || r == .ajustes { aba = r == .amigos ? .amigos : .conta; pilhas[aba] = []; return }; if pilhas[aba]?.last != r { pilhas[aba, default: []].append(r) } }
}

struct Raiz: View {
    @State private var pronta = Casa.pronta
    var body: some View {
        ZStack {
            Color.papel.ignoresSafeArea()
            if pronta { if Ipod.eu.ligado { TelaIpod().id(Caminho.eu.lingua) } else { Abas().id(Caminho.eu.lingua + "\(Caminho.eu.visual)").font(.geist(16)) } } else { Entrada { pronta = true } }
            if !Ipod.eu.ligado { VStack { if Epoca.on, Recado.eu.botao.isEmpty { Spacer() }; MostraRecado().padding(.top, 8); Spacer() } }
            VolumeEscondido().frame(width: 1, height: 1).offset(x: -500)
        }
        .onReceive(NotificationCenter.default.publisher(for: .saiu)) { _ in pronta = false }
    }
}
extension Notification.Name { static let saiu = Notification.Name("saiu") }

struct Abas: View {
    @State private var vistas: Set<Aba> = []
    @State private var teclado = false
    var body: some View {
        @Bindable var c = Caminho.eu
        VStack(spacing: 0) {
            // cada aba nasce na primeira visita e fica viva, com a página e a rolagem onde estavam
            ZStack { ForEach(Aba.allCases, id: \.self) { a in if a == c.aba || a != .conta && vistas.contains(a) { Pilha(aba: a).opacity(a == c.aba || c.aba == .conta && a == c.antes ? 1 : 0).allowsHitTesting(a == c.aba).accessibilityHidden(a != c.aba).zIndex(a == .conta ? 2 : 0).transition(a == .conta ? .move(edge: .bottom) : .identity) } } }.animation(.easeOut(duration: 0.34), value: c.aba == .conta)
            if !teclado, !Epoca.on { Pe() }
        }.overlay(alignment: .bottom) { if Epoca.on, !teclado, c.aba != .conta { Pe().onGeometryChange(for: CGFloat.self) { $0.size.height } action: { c.pe = $0 }.onDisappear { c.pe = 0 } } }
        .onChange(of: c.aba, initial: true) { _, a in vistas.insert(a) }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in teclado = true }.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in teclado = false }
        .onChange(of: c.aberto) { _, v in Gira.deixa(Epoca.on || v && !Livros.eu.ligado) }.onAppear { if Epoca.on { Gira.deixa(true) } }
        .accessibilityHidden(c.aberto)
        // a tela de tocar sobe por cima de tudo e desce com o dedo
        .overlay { ZStack { Color.black.opacity(c.aberto ? 0.55 : 0).allowsHitTesting(false); if c.aberto { Group { if Livros.eu.ligado { TocaLivro() } else if Epoca.on { TocandoAntigo() } else { Tocando() } }.transition(.move(edge: .bottom)).zIndex(1) } }.ignoresSafeArea().animation(.spring(duration: 0.42, bounce: 0), value: c.aberto) }
        .overlay { if Epoca.on { GeometryReader { g in if g.size.width > g.size.height { LadoAntigo() } }.ignoresSafeArea() } }
        .sheet(isPresented: $c.chaveVoz) { ChaveVoz() }
        .sheet(isPresented: Binding(get: { Livros.eu.novo != nil }, set: { if !$0 { Livros.eu.novo = nil } })) { if let v = Livros.eu.novo { Confere(v: v) } }
        .onOpenURL { u in if u.isFileURL { c.aberto = false; c.aba = .biblioteca; c.vai(.livros); Livros.eu.le(u) } else if u.scheme == "overtone" { c.convite = u.absoluteString; c.aberto = false; c.aba = .biblioteca; c.vai(.amigos) } }
        .onContinueUserActivity(CSSearchableItemActionType) { v in if let i = v.userInfo?[CSSearchableItemActivityIdentifier] as? String { Pedido.faz(i) } }
        .sheet(item: $c.cartao) { FazCartao(x: $0) }
        .sheet(item: $c.creditos) { Creditos(x: $0) }
        .sheet(isPresented: Binding(get: { c.poeEm != nil }, set: { if !$0 { c.poeEm = nil } })) { PoeEmPlaylist(l: c.poeEm ?? []) }
        .task { await Acervo.eu.abre(); if Casa.demo { Demo.abre() } else { Tocador.eu.lembra(); Ligados.eu.liga(); Amigos.eu.comeca(); Prontas.eu.roda(); if !c.pedido.isEmpty { Pedido.faz(c.pedido) }; Pedido.noIcone(); Pedido.naBusca(); Atalhos.updateAppShortcutParameters(); Task { await Perfil.eu.acerta() } }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-prova") { await Prova.roda() }
            #endif
        }
    }
}

struct Pilha: View {
    let aba: Aba
    var body: some View { NavigationStack(path: Caminho.eu.pilha(aba)) { raiz.sobreAsAbas().navigationDestination(for: Rota.self) { Destino(r: $0).sobreAsAbas() } }.environment(\.aba, aba) }
    @ViewBuilder private var raiz: some View { switch aba { case .inicio: Inicio(); case .novo: Novo(); case .radio: Radio(); case .biblioteca: if Epoca.on { BibliotecaAntiga() } else { Biblioteca() }; case .busca: Busca(); case .amigos: PaginaAmigos(); case .conta: Ajustes() } }
}
struct Destino: View {
    let r: Rota; private var a: Acervo { .eu }
    var body: some View { if Epoca.on { pagina.modifier(Moldura()) } else { pagina.toolbarRole(.editor) } }
    @ViewBuilder private var pagina: some View {
        switch r {
        case .album(let k): if let o = a.porAlbum[k] { PaginaAlbum(o: o) } else { Sumiu() }
        case .artista(let n): if let o = a.porArtista[n] { PaginaArtista(o: o) } else { Sumiu() }
        case .mix(let k): if let o = a.mixes.first(where: { $0.k == k }) { PaginaGrupo(o: o) } else { Sumiu() }
        case .genero(let k): if let o = a.generos.first(where: { $0.k == k }) { PaginaGenero(o: o) } else { Sumiu() }
        case .epoca(let k): if let o = a.epocas.first(where: { $0.k == k }) { PaginaGrupo(o: o) } else { Sumiu() }
        case .lista(let i): if let p = a.playlists.first(where: { $0.id == i }) { PaginaPlaylist(p: p) } else { Sumiu() }
        case .favoritas: PaginaLista(titulo: tr("Favorite songs", "Favoritas"), sub: tr("Everything you gave a heart", "Tudo que ganhou um coração"), l: a.m(a.ordemFav.reversed()), coracao: true)
        case .playlists: TodasPlaylists(); case .artistas: TodosArtistas(); case .albuns: TodosAlbuns(); case .musicas: TodasMusicas(); case .generos: TodosGeneros(); case .baixadas: Baixadas(); case .ajustes: Ajustes(); case .comprar: ComprarDepois(); case .livros: PaginaLivros(); case .livro(let i): PaginaLivro(id: i); case .livrosServidor: PaginaServidor(); case .faxina: Faxina(); case .mes: PaginaMes(); case .eq: PaginaEq()
        case .amigos: PaginaAmigos(); case .amigosAjustes: PaginaAmigosAjustes(); case .amigo(let i): PaginaAmigo(id: i); case .conversa(let i): PaginaConversa(id: i); case .dele(let i, let k): PaginaDele(id: i, k: k); case .estante(let i): PaginaEstante(id: i); case .listaJunto(let i): PaginaListaJunto(id: i); case .dada(let i): PaginaDada(id: i); case .escondidas: PaginaEscondidas()
        case .versoes(let i): if let x = a.porId[i] { PaginaVersoes(x: x) } else { Sumiu() }
        case .descanso: PaginaDescanso(); case .ajuste(let q): PaginaAjuste(q: q)
        case .adicionadas: GradeAlbuns(titulo: tr("Recently added", "Chegaram há pouco"), l: a.novidades(200))
        case .recentes: PaginaLista(titulo: tr("Recently played", "Tocadas há pouco"), sub: "", l: a.m(a.recentes), coracao: false)
        }
    }
}
struct Sumiu: View { var body: some View { Vazio(ic: "music-notes-simple", t: tr("This isn't in your library anymore", "Isso não está mais na sua biblioteca")) } }
struct Vazio: View {
    let ic, t: String; var s = ""
    var body: some View { VStack(spacing: 12) { Ic(ic, 40).foregroundStyle(Color.t3); Text(t).font(.geist(18, 600)).multilineTextAlignment(.center); if !s.isEmpty { Text(s).font(.geist(15)).foregroundStyle(Color.t2).multilineTextAlignment(.center) } }.padding(40).frame(maxWidth: .infinity, maxHeight: .infinity) }
}

/// O endereço do servidor, na primeira vez.
struct Entrada: View {
    let pronto: () -> Void
    @State private var t = Casa.endereco
    @State private var erro = ""
    @State private var indo = false
    @FocusState private var foco: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer(); Text("Overtone").font(.geist(38, 700)); Text(tr("Type your music server's address. It stays only on this iPhone.", "Digite o endereço do seu servidor de músicas. Ele fica só neste iPhone.")).foregroundStyle(Color.t2)
            TextField("https://", text: $t).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.go).focused($foco).onSubmit(entra).padding(16).placa(0.1, .cartao(14)).padding(.top, 10)
            if !erro.isEmpty { Text(erro).font(.geist(14)).foregroundStyle(Color.alerta) }
            Button(action: entra) { ZStack { if indo { ProgressView().tint(Color.sobre) } else { Text(tr("Connect", "Conectar")).font(.geist(17, 600)) } }.frame(maxWidth: .infinity).frame(height: 52).foregroundStyle(.sobre).placa(1, .botao) }.buttonStyle(Toque(escala: 0.97)).disabled(indo || t.isEmpty)
            Spacer(); Spacer()
        }.padding(.horizontal, 28).onAppear { foco = true }
    }
    private func entra() {
        guard let u = Casa.arruma(t) else { erro = tr("That doesn't look like an address.", "Isso não parece um endereço."); return }; erro = ""; indo = true; let antes = Casa.endereco; Casa.endereco = u
        Task { do { let o = try await Casa.json("", espera: 40); if o["tem"] == nil && o["lendo"] == nil { throw Falha(tr("That address answered, but it isn't the music server.", "Esse endereço respondeu, mas não é o servidor de músicas.")) }; Ligados.eu.religa(); pronto() } catch { Casa.endereco = antes; erro = Casa.motivo(error) }; indo = false }
    }
}

/// Abre direto numa tela, pra fotografar o app com a biblioteca inventada: -demo -tela album
@MainActor enum Demo {
    static func abre() {
        let a = Acervo.eu, v = ProcessInfo.processInfo.arguments, c = Caminho.eu; let q = Demo.modo
        guard let m = a.mixes.first else { return }; let l = a.m(m.l), n = l.firstIndex { q == "lossless" ? !$0.at && $0.bi > 0 : $0.at } ?? 0; Tocador.eu.finge(l, n)
        if q.hasPrefix("ipod") { Ipod.eu.finge(q); return }
        switch q {
        case "antigonovo": c.aba = .novo; case "antigoradio": c.aba = .radio; case "antigobusca": c.aba = .busca; case "antigoartista": c.vai(.artista(a.albuns[2].a)); case "antigoletra": c.aberto = true; case "antigoajustes": c.vai(.ajustes); case "antigoeq": c.vai(.eq)
        case "antigo": c.aba = .inicio; case "antigobib", "antigoestante", "antigomusicas": c.aba = .biblioteca; case "antigotoca", "antigofaixas": c.aberto = true; case "antigolado": Gira.deixa(true); Task { try? await Task.sleep(for: .seconds(1)); for s in cenasDaqui.compactMap({ $0 as? UIWindowScene }) { s.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) } }
        case "antigoalbum": c.aba = .biblioteca; c.vai(.album(a.albuns[2].k)); case "ajvisual": c.vai(.ajuste(.visual))
        case "amigos", "amigosvazio": Amigos.eu.finge(vazio: q == "amigosvazio"); c.aba = .biblioteca; c.vai(.amigos)
        case "amigo": Amigos.eu.finge(); c.aba = .biblioteca; c.vai(.amigo("a1")); case "conversa": Amigos.eu.finge(); c.aba = .biblioteca; c.vai(.conversa("a1")); case "estante": Amigos.eu.finge(); c.aba = .biblioteca; c.vai(.estante("a1")); case "dele": Amigos.eu.finge(); c.aba = .biblioteca; if let x = Amigos.eu.estantes["a1"]?.first(where: { !$0.al.isEmpty }) { c.vai(.dele("a1", "al:" + x.a + "|" + x.al)) }
        case "listajunto": Amigos.eu.finge(); c.aba = .biblioteca; c.vai(.listaJunto("l1")); case "dada": Amigos.eu.finge(); c.aba = .biblioteca; c.vai(.dada("d1"))
        case "servidor": Livros.eu.finge(abre: false); Servidor.eu.finge(); c.aba = .biblioteca; c.vai(.livrosServidor); case "baixadas": Baixados.eu.finge(l.prefix(9).map(\.id)); c.aba = .biblioteca; c.vai(.baixadas)
        case "ajsom": c.vai(.ajuste(.som)); case "ajcapas": c.vai(.ajuste(.capas)); case "ajespaco": Baixados.eu.finge(l.prefix(9).map(\.id)); c.vai(.ajuste(.espaco)); case "ajservidor": c.vai(.ajuste(.servidor)); case "ajgeral": c.vai(.ajuste(.geral))
        case "descanso": Habito.eu.finge(Array(l.prefix(4))); c.vai(.descanso)
        case "novo": c.aba = .novo; case "radio": c.aba = .radio; case "biblioteca": c.aba = .biblioteca; case "busca": c.aba = .busca
        case "album": c.aba = .biblioteca; c.vai(.album(a.albuns[2].k)); case "artista": c.aba = .biblioteca; c.vai(.artista(a.artistas[1].n)); case "mix": c.vai(.mix(m.k)); case "genero": c.aba = .busca; c.vai(.genero(a.generos[0].k))
        case "musicas": c.aba = .biblioteca; c.vai(.musicas); case "artistas": c.aba = .biblioteca; c.vai(.artistas); case "albuns": c.aba = .biblioteca; c.vai(.albuns); case "ajustes": c.vai(.ajustes); case "favoritas": c.vai(.favoritas)
        case "toca", "lossless", "letra", "fila", "onde", "joga", "deitado": c.aberto = true
        case "tunel": Tocador.eu.finge(l, n, tunel: true); Baixados.eu.finge(l.enumerated().filter { $0.offset % 5 != 1 && $0.offset % 5 != 3 }.map(\.element.id)); c.aberto = true
        case "livros", "antigolivros": Livros.eu.finge(abre: false); Servidor.eu.finge(); c.aba = .biblioteca; c.vai(.livros); case "livro": Livros.eu.finge(abre: false); c.aba = .biblioteca; c.vai(.livros); c.vai(.livro("demo")); case "ouve", "ouvetexto", "elementos": Livros.eu.finge(abre: true); c.aberto = true; case "barralivro": Livros.eu.finge(abre: true)
        case "faxina": c.aba = .biblioteca; c.vai(.faxina); case "mes": c.aba = .biblioteca; c.vai(.mes); case "eq": Equaliza.eu.liga = true; Equaliza.eu.g = [5, 2, -1, 1, 3]; c.aba = .biblioteca; c.vai(.eq); case "cartao": c.cartao = l[n]
        case "frase": c.aba = .busca; case "novas": c.aba = .radio; Sintonia.eu.fora = true; case "comprar": c.aba = .biblioteca; c.vai(.comprar)
        default: break
        }
    }
    static var modo: String { let v = ProcessInfo.processInfo.arguments; return v.firstIndex(of: "-tela").flatMap { $0 + 1 < v.count ? v[$0 + 1] : nil } ?? "" }
}
