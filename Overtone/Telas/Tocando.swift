import SwiftUI

/// Uma barra que engorda quando o dedo encosta. Só avisa o valor no fim, ou o tempo todo com `direto`.
struct Barra: View {
    let v: Double; var direto = false; let nome: String; let muda: (Double) -> Void
    @State private var dedo: Double?
    @State private var inicio = 0.0
    var body: some View {
        GeometryReader { g in
            let k = min(1, max(0, dedo ?? v)), h: CGFloat = dedo == nil ? 6 : 11
            ZStack(alignment: .leading) { Capsule().fill(.tinto.opacity(0.26)); Rectangle().fill(.tinto.opacity(dedo == nil ? 0.88 : 1)).frame(width: g.size.width * k) }.frame(height: h).clipShape(.capsule).frame(maxHeight: .infinity).contentShape(Rectangle())
                .gesture(Arrasto(pode: { _, d in abs(d.x) >= abs(d.y) }, anda: { d in if dedo == nil { inicio = v }; let n = min(1, max(0, inicio + d.x / g.size.width)); dedo = n; if direto { muda(n) } }, solta: { f in if f != nil, let d = dedo { muda(d) }; dedo = nil }))
        }.frame(height: 26).animation(.spring(duration: 0.3), value: dedo == nil)
            .accessibilityElement().accessibilityLabel(nome).accessibilityValue("\(Int(v * 100))%").accessibilityAdjustableAction { d in muda(min(1, max(0, v + (d == .increment ? 0.05 : -0.05)))) }
    }
}

enum Modo { case capa, letra, fila }

struct Tocando: View {
    @State private var modo: Modo = ["letra": .letra, "fila": .fila, "tunel": .fila][Demo.modo] ?? .capa
    @State private var tom = Tom()
    @State private var onde = Casa.demo && Demo.modo == "onde"
    /// Quanto a capa já foi puxada pra cima, a caminho do PC.
    @State private var puxa: CGFloat = Casa.demo && Demo.modo == "joga" ? 210 : 0
    /// Quanto a tela já desceu com o dedo.
    @State private var baixa: CGFloat = 0
    @State private var sobe = false
    private func fecha() { Caminho.eu.aberto = false }
    var body: some View {
        let t = Tocador.eu, x = t.atual ?? .sumida("")
        GeometryReader { g in
            let deitado = g.size.width > g.size.height, W = g.size.width, H = g.size.height, alto = min(W * 1.3, H * 0.6), vai = min(1, puxa / 190), b = bordas
            ZStack(alignment: .top) {
                LinearGradient(colors: [tom.alto, tom.fundo, tom.baixo], startPoint: .top, endPoint: .bottom)
                if deitado { Deitado(x: x) } else {
                    if modo == .capa {
                        CapaAlta(c: x.c, larga: W, alto: alto, some: 0.64, viva: true).id(x.c).transition(.opacity)
                            .overlay(alignment: .top) { LinearGradient(colors: [.black.opacity(0.4), .clear], startPoint: .top, endPoint: .bottom).frame(height: 100) }
                            .offset(y: -puxa).transition(.opacity)
                        if puxa > 0 { VStack(spacing: 5) { Text(vai >= 1 ? tr("Let go to play on the PC", "Solte pra tocar no PC") : tr("Pull up to send it to the PC", "Puxe pra mandar pro PC")).font(.geist(22, 700)); Text(tr("Continues at \(relogio(Relogio.eu.seg))", "Continua em \(relogio(Relogio.eu.seg))")).font(.geist(16)).foregroundStyle(.tinto.opacity(0.75)).monospacedDigit() }.opacity(Double(min(1, vai * 1.6))).offset(y: alto - puxa + 26) }
                    }
                    VStack(spacing: 0) {
                        Capsule().fill(.tinto.opacity(0.5)).frame(width: 40, height: 5).padding(.top, 6).padding(.bottom, 14).frame(maxWidth: .infinity).contentShape(Rectangle()).onTapGesture { fecha() }.accessibilityLabel(tr("Close", "Fechar")).accessibilityAddTraits(.isButton)
                        switch modo {
                        case .capa: Color.clear.frame(maxHeight: .infinity).accessibilityHidden(true); VersoAgora(x: x) { modo = .letra }.padding(.bottom, 16); Nome(x: x, grande: true)
                        case .letra: Nome(x: x, grande: false); VistaLetra(x: x)
                        case .fila: Nome(x: x, grande: false); VistaFila()
                        }
                        Controles(x: x, modo: $modo, onde: $onde)
                    }.padding(.top, b.top).padding(.bottom, max(14, b.bottom)).padding(.horizontal, margem + 2).opacity(max(0, 1 - 1.3 * vai))
                }
            }.animation(.easeInOut(duration: 0.45), value: x.c).frame(width: W, height: H).contentShape(Rectangle())
            .clipShape(RoundedRectangle(cornerRadius: baixa > 0 ? 44 : 0, style: .continuous)).offset(y: baixa).gesture(arrasta(H))
        }.ignoresSafeArea()
        .animation(.easeInOut(duration: 0.3), value: modo).foregroundStyle(.tinto)
        .task { if Casa.demo, Demo.modo == "deitado" { try? await Task.sleep(for: .seconds(1)); for c in cenasDaqui.compactMap({ $0 as? UIWindowScene }) { c.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) } } }
        .task(id: x.c) { tom = await Capas.eu.tom(x.c); await Vivas.eu.deixa(x) }
        .sheet(isPresented: $onde) { OndeTocar() }
    }
    /// Puxar pra baixo, de qualquer lugar, fecha a tela; pra cima, na capa, manda pro PC. Na letra e na fila, o meio é da rolagem.
    private func arrasta(_ H: CGFloat) -> Arrasto {
        Arrasto(pode: { p, v in
            if abs(v.x) > abs(v.y) { return false }
            if v.y > 0 { sobe = false; return modo == .capa || p.y < bordas.top + 110 || p.y > H - 250 }
            sobe = true; return modo == .capa && Tocador.eu.longe == nil && Ligados.eu.pc != nil
        }, anda: { d in
            if !sobe { baixa = max(0, d.y); return }
            let era = puxa; puxa = max(0, -d.y); if (era < 190) != (puxa < 190) { UIImpactFeedbackGenerator(style: .rigid).impactOccurred() }
        }, solta: { f in
            if !sobe, let (d, v) = f, d.y > 110 || (d.y > 20 && v.y > 700) { fecha(); return }
            let foi = sobe && f != nil && puxa >= 190
            withAnimation(.spring(duration: 0.38)) { baixa = 0; puxa = 0 }
            if foi, let d = Ligados.eu.pc { Task { await Ligados.eu.joga(d) } }
        })
    }
}

/// O verso que está sendo cantado, uma linha só. Tocar nele abre a letra.
struct VersoAgora: View {
    let x: Musica; let abre: () -> Void
    @State private var l: Letra?
    var body: some View {
        let s = Relogio.eu.seg + 0.15, v = l?.temTempo == true ? l?.versos.last { $0.em <= s }?.t ?? "" : ""
        Button(action: abre) { Text(v.isEmpty ? " " : v).font(.geist(16, 600)).foregroundStyle(.tinto.opacity(0.92)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).frame(height: 24).contentShape(Rectangle()).id(v).transition(.opacity) }
            .buttonStyle(.plain).allowsHitTesting(!v.isEmpty).animation(.easeInOut(duration: 0.3), value: v).task(id: x.id) { l = nil; let n = await Acervo.eu.letra(x); if !Task.isCancelled { l = n } }
    }
}

/// O iPhone de lado: a capa inteira na altura da tela e a letra grande.
struct Deitado: View {
    let x: Musica
    var body: some View {
        GeometryReader { g in
            let t = Tocador.eu, lado = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom, r = Relogio.eu, d = max(1, r.dur)
            HStack(spacing: 0) {
                CapaCheia(c: x.c, lado: Alta.lado, viva: .quadrada).frame(width: lado, height: lado).clipped().id(x.c).transition(.opacity).onTapGesture(count: 2) { Acervo.eu.favorita(x) }
                VStack(alignment: .leading, spacing: 0) {
                    VistaLetra(x: x, deitado: true)
                    HStack(spacing: 16) {
                        BotaoIc(ic: t.anda ? "pause-fill" : "play-fill", nome: t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"), tam: 28, area: 44) { t.alterna() }
                        Barra(v: r.seg / d, nome: tr("Position", "Posição")) { t.busca($0 * d) }; Text("-" + relogio(d - r.seg)).font(.geist(13.5, 500)).monospacedDigit().foregroundStyle(.tinto.opacity(0.7))
                        BotaoIc(ic: "skip-forward-fill", nome: tr("Next", "Próxima"), tam: 24, area: 44) { t.proxima() }
                    }.padding(.bottom, 6)
                }.padding(.leading, 34).padding(.trailing, max(24, bordasJa.right)).padding(.vertical, 12)
            }.frame(height: lado).ignoresSafeArea()
        }.persistentSystemOverlays(.hidden).statusBarHidden()
    }
}

struct Nome: View {
    let x: Musica, grande: Bool
    var body: some View {
        let a = Acervo.eu, fav = a.favoritas.contains(x.id), t = Tocador.eu
        HStack(spacing: 6) {
            if !grande { Capa(c: x.c, lado: 66, raio: 8).padding(.trailing, 8) }
            Cardapio {
                if let r = origem(t.de) { Button { Caminho.eu.vai(r) } label: { Label { Text(tr("Go to playlist", "Ir pra playlist")); Text(t.de) } icon: { Image("playlist") } } }
                if let o = a.album(x) { Button { Caminho.eu.vai(.album(o.k)) } label: { Label { Text(tr("Go to Album", "Ir pro álbum")); Text(o.t) } icon: { Image("disc") } } }
                ForEach(x.ps, id: \.self) { n in if a.porArtista[n] != nil { Button { Caminho.eu.vai(.artista(n)) } label: { Label { Text(tr("Go to Artist", "Ir pro artista")); Text(n) } icon: { Image("microphone-stage") } } } }
            } label: { VStack(alignment: .leading, spacing: grande ? 2 : 1) { Text(x.t.isEmpty ? " " : x.t).font(.geist(grande ? 23 : 18, 650)); Text(x.a).font(.geist(grande ? 17 : 15.5)).foregroundStyle(.tinto.opacity(0.66)) }.lineLimit(1).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain)
            if !x.deAmigo { BotaoIc(ic: fav ? "heart-fill" : "heart", nome: fav ? tr("Undo favorite", "Tirar das favoritas") : tr("Favorite", "Favoritar"), tam: 26) { a.favorita(x) }.contentTransition(.symbolEffect) }
            Cardapio { MenuMusica(x: x, noPlayer: true) } label: { Ic("dots-three", 26).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(tr("More", "Mais"))
        }.disabled(x.t.isEmpty)
    }
    private func origem(_ de: String) -> Rota? { let a = Acervo.eu; if Tocador.eu.longe != nil || de.isEmpty { return nil }; if let m = a.mixes.first(where: { $0.t == de }) { return .mix(m.k) }; if let p = a.playlists.first(where: { $0.n == de }) { return .lista(p.id) }; return de == tr("Favorite songs", "Favoritas") ? .favoritas : nil }
}

struct Tempo: View {
    let x: Musica
    var body: some View {
        let r = Relogio.eu, d = max(1, r.dur)
        VStack(spacing: 0) {
            Barra(v: r.seg / d, nome: tr("Position", "Posição")) { Tocador.eu.busca($0 * d) }
            HStack { Text(relogio(r.seg)).frame(width: 64, alignment: .leading); Spacer(); if x.at { Text("Dolby Atmos").font(.geist(11.5, 600)).foregroundStyle(.tinto.opacity(0.75)) } else { Selo(x: x, alto: 10.5).foregroundStyle(.tinto.opacity(0.85)) }; Spacer(); Text("-" + relogio(d - r.seg)).frame(width: 64, alignment: .trailing) }
                .font(.geist(12.5, 500)).monospacedDigit().foregroundStyle(.tinto.opacity(0.6)).frame(height: 26)
        }
    }
}

struct Controles: View {
    let x: Musica
    @Binding var modo: Modo
    @Binding var onde: Bool
    var body: some View {
        let t = Tocador.eu
        VStack(spacing: 0) {
            Tempo(x: x).padding(.top, 12)
            HStack { Spacer(); BotaoIc(ic: "skip-back-fill", nome: tr("Back", "Voltar"), tam: 36, area: 72) { t.volta() }; Spacer()
                Button { t.alterna(); UIImpactFeedbackGenerator(style: .soft).impactOccurred() } label: { ZStack { if t.esperando && t.longe == nil { ProgressView().controlSize(.large).tint(Color.tinta) } else { Ic(t.anda ? "pause-fill" : "play-fill", 58) } }.frame(width: 84, height: 80).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.85)).accessibilityLabel(t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"))
                Spacer(); BotaoIc(ic: "skip-forward-fill", nome: tr("Next", "Próxima"), tam: 36, area: 72) { t.proxima() }; Spacer() }.padding(.vertical, 10)
            HStack {
                pe("quotes", tr("Lyrics", "Letra"), modo == .letra) { modo = modo == .letra ? .capa : .letra }; Spacer()
                Button { onde = true } label: { HStack(spacing: 7) { Ic(t.longe == nil ? (Self.fone(t.saida) ? "headphones" : "airplay") : t.longe!.tipo == "iphone" ? "device-mobile" : "monitor", 24); if let d = t.longe { Text(tr("Playing on \(d.titulo)", "Tocando em \(d.titulo)")).font(.geist(13, 550)).lineLimit(1) } else if Self.fone(t.saida) { Text(t.saida).font(.geist(13, 500)).lineLimit(1) } }.foregroundStyle(.tinto.opacity(t.longe == nil ? 0.78 : 1)).padding(.horizontal, 10).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Where to Play", "Onde tocar"))
                Spacer(); pe("queue", tr("Queue", "Fila"), modo == .fila) { modo = modo == .fila ? .capa : .fila }.overlay(alignment: .topTrailing) { if modo != .fila, t.misturado || t.repetindo > 0 { Ic(t.repetindo == 2 ? "repeat-once" : t.repetindo == 1 ? "repeat" : "shuffle", 11).padding(4).placa(0.28, .redondo).offset(x: 5, y: -3).allowsHitTesting(false) } }
            }.padding(.horizontal, -9).padding(.top, 8)
        }
    }
    static func fone(_ s: String) -> Bool { !s.isEmpty && s != "Alto-falante" && s != "iPhone speaker" }
    private func pe(_ i: String, _ n: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Ic(i, 24).foregroundStyle(on ? Color.sobre.opacity(0.75) : Color.tinta.opacity(0.75)).frame(width: 42, height: 42).placa(on ? 0.82 : 0, .redondo) }.buttonStyle(Toque()).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : []) }
}

struct VistaFila: View {
    var body: some View {
        let t = Tocador.eu, l = t.seguem
        VStack(alignment: .leading, spacing: 0) {
            if let j = Amigos.eu.junto {
                HStack(spacing: 12) { Ic("headphones", 20); Text(tr("Listening with \(Amigos.eu.chama(j))", "Ouvindo com \(Amigos.eu.chama(j))")).font(.geist(15, 550)).lineLimit(1); Spacer(); Button(tr("Leave", "Sair")) { Amigos.eu.sai() }.font(.geist(14.5, 600)).padding(.horizontal, 14).frame(height: 34).placa(0.18, .botao).buttonStyle(Toque()) }.padding(.horizontal, 14).frame(height: 50).placa(0.09, .cartao(12)).padding(.vertical, 14)
            } else { HStack(spacing: 10) {
                pilula("shuffle", tr("Shuffle", "Misturar"), tr("Shuffle", "Misturar"), t.misturado) { t.alternaMistura() }; pilula(t.repetindo == 2 ? "repeat-once" : "repeat", tr("Repeat", "Repetir"), tr("Repeat", "Repetir"), t.repetindo > 0) { t.poeRepete((t.repetindo + 1) % 3) }
                pilula("infinity", tr("Autoplay", "Continuar com parecidas"), tr("Similar", "Parecidas"), t.infinito) { t.infinito.toggle() }; pilula("intersect", tr("Blend songs", "Emendar as músicas"), tr("Blend", "Emendar"), t.transicao) { t.transicao.toggle(); Recado.eu.diz(t.transicao ? tr("Songs blend into each other", "Uma música entra na outra") : tr("Songs play one after the other", "Uma música depois da outra")) }
            }.padding(.vertical, 14) }
            VStack(alignment: .leading, spacing: 1) { Text(Epoca.on ? tr("Up Next", "A seguir") : tr("Continue playing", "A seguir")).font(.geist(Epoca.on ? 17 : 20, Epoca.on ? 550 : 700)); if t.tunel { Text(tr("No signal. Going on with the ones on this iPhone.", "Sem sinal. Seguindo com as que estão no iPhone.")).font(.geist(14.5, 500)).foregroundStyle(.tinto.opacity(0.78)) } else if !t.de.isEmpty, t.longe == nil { Text(tr("From \(t.de)", "De \(t.de)")).font(.geist(13)).foregroundStyle(.tinto.opacity(0.6)) } }.padding(.bottom, 6)
            if l.isEmpty { Text(tr("Nothing next", "Nada a seguir")).foregroundStyle(.tinto.opacity(0.6)).frame(maxWidth: .infinity, maxHeight: .infinity) } else {
                List {
                    ForEach(l, id: \.0) { n, x in
                        let aqui = Baixados.eu.tem[x.id] != nil, some = t.tunel && !aqui
                        Button { t.vai(n) } label: { HStack(spacing: 12) { Capa(c: x.c, lado: 48, raio: 7); VStack(alignment: .leading, spacing: 1) { Text(x.t).font(.geist(15.5, 550)); Text(some ? tr("Comes back with the signal", "Volta quando tiver sinal") : x.a).font(.geist(13)).foregroundStyle(.tinto.opacity(0.6)) }.lineLimit(1); Spacer(minLength: 0); if t.tunel, aqui { Ic("arrow-line-down", 16).opacity(0.7).padding(.trailing, 10) } }.opacity(some ? 0.38 : 1).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(some)
                            .listRowInsets(EdgeInsets(top: 5, leading: 0, bottom: 5, trailing: 0)).listRowBackground(Color.clear).listRowSeparator(.hidden).deleteDisabled(true)
                            .segura { Button(role: .destructive) { t.tira(n) } label: { Label { Text(tr("Remove from Queue", "Tirar da fila")) } icon: { Image("minus-circle") } }; MenuMusica(x: x) }
                    }.onMove(perform: Amigos.eu.junto == nil ? { t.move($0, $1) } : nil)
                }.listStyle(.plain).scrollContentBackground(.hidden).scrollIndicators(.hidden).environment(\.editMode, .constant(.active)).environment(\.defaultMinListRowHeight, 40).padding(.trailing, -14)
                    .mask { LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            }
        }.frame(maxHeight: .infinity)
    }
    @ViewBuilder private func pilula(_ i: String, _ n: String, _ curto: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { if Epoca.on { antiga(i, n, curto, on, f) } else { Button(action: f) { VStack(spacing: 3) { Ic(i, 19); Text(curto).font(.geist(11, 550)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(.tinto.opacity(on ? 1 : 0.62)).frame(maxWidth: .infinity).frame(height: 50).placa(on ? 0.3 : 0.09, .cartao(12)) }.buttonStyle(Toque()).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : []) } }
    private func antiga(_ i: String, _ n: String, _ curto: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { let r = RoundedRectangle(cornerRadius: 5); return Button(action: f) { HStack(spacing: 4) { Ic(i, 13); Text(curto).font(.geist(12.5, 550)).lineLimit(1).minimumScaleFactor(0.7) }.padding(.horizontal, 5).foregroundStyle(on ? Color(white: 1) : Color.rosa).frame(maxWidth: .infinity).frame(height: 30).background(on ? Color.rosa : .clear, in: r).overlay(r.strokeBorder(Color.rosa, lineWidth: 1)).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : []) }
}

struct VistaLetra: View {
    let x: Musica; var deitado = false
    @State private var l: Letra?
    @State private var buscou = false
    @State private var solto = Date.distantPast
    @AppStorage("pronuncia") private var pron = false
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            if let l, !l.versos.isEmpty { corre(l) } else if buscou, deitado { VStack(alignment: .leading, spacing: 6) { Text(x.t).font(.geist(34, 700)).lineLimit(3); Text(x.a).font(.geist(20)).foregroundStyle(.tinto.opacity(0.7)) }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading) } else if buscou { Text(tr("No lyrics for this one", "Sem letra pra essa")).font(.geist(18, 500)).foregroundStyle(.tinto.opacity(0.6)).frame(maxWidth: .infinity, maxHeight: .infinity) } else { ProgressView().tint(Color.tinta).frame(maxWidth: .infinity, maxHeight: .infinity) }
            if l?.pronuncia == true { Button { pron.toggle() } label: { Text("あ").font(.system(size: 17, weight: .semibold)).foregroundStyle(pron ? Color.sobre : Color.tinta).frame(width: 40, height: 40).placa(pron ? 0.85 : 0.18, .redondo) }.buttonStyle(Toque()).padding(.bottom, 10).accessibilityLabel(tr("Pronunciation", "Pronúncia")) }
        }.task(id: x.id) { l = nil; buscou = false; let n = await Acervo.eu.letra(x); if !Task.isCancelled { l = n; buscou = true } }
    }
    private func corre(_ l: Letra) -> some View {
        let s = Relogio.eu.seg + 0.15, n = l.temTempo ? (l.versos.lastIndex { $0.em <= s } ?? -1) : -1
        return ScrollViewReader { r in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: Epoca.on ? .center : .leading, spacing: Epoca.on ? 15 : 24) {
                    Color.clear.frame(height: 20)
                    ForEach(l.versos) { v in Linha1(v: v, on: v.id == n, longe: l.temTempo ? abs(v.id - n) : 0, parado: solto > .now, pron: pron).id(v.id).onTapGesture { if l.temTempo { solto = .distantPast; Tocador.eu.busca(v.em) } } }
                    Color.clear.frame(height: 180)
                }
            }.simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { _ in solto = .now.addingTimeInterval(3.5) })
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.09), .init(color: .black, location: 0.84), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .onChange(of: n) { if n >= 0, solto < .now { withAnimation(.spring(duration: 0.6)) { r.scrollTo(n, anchor: UnitPoint(x: 0, y: Epoca.on ? 0.45 : 0.3)) } } }.onAppear { if n >= 0 { r.scrollTo(n, anchor: UnitPoint(x: 0, y: Epoca.on ? 0.45 : 0.3)) } }
        }
    }
}
private struct Linha1: View {
    let v: Verso, on: Bool, longe: Int, parado: Bool, pron: Bool
    var body: some View { if Epoca.on { antiga } else { nova } }
    /// No antigo: centrada e lisa, com o verso de agora em rosa.
    private var antiga: some View {
        VStack(spacing: 2) { Text(v.t.isEmpty ? "♪" : v.t).foregroundStyle(.tinto.opacity(on || longe == 0 ? 1 : 0.55)); if pron, !v.pronuncia.isEmpty { Text(v.pronuncia).font(.geist(14)).foregroundStyle(Color.t2) } }
            .font(.geist(20, on ? 550 : 400)).multilineTextAlignment(.center).frame(maxWidth: .infinity).animation(.easeOut(duration: 0.25), value: on).contentShape(Rectangle())
    }
    private var nova: some View {
        VStack(alignment: .leading, spacing: 3) {
            if on, !v.palavras.isEmpty { TimelineView(.periodic(from: .now, by: 1 / 15)) { _ in palavras } } else { Text(v.t.isEmpty ? "♪" : v.t).foregroundStyle(.tinto.opacity(on || longe == 0 ? 1 : 0.42)) }
            if pron, !v.pronuncia.isEmpty { Text(v.pronuncia).font(.geist(17, 500)).foregroundStyle(.tinto.opacity(on ? 0.75 : 0.36)) }
        }.font(.geist(29, 700)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading).blur(radius: on || parado || longe == 0 ? 0 : min(5, 0.8 + Double(longe) * 0.9)).scaleEffect(on ? 1 : 0.96, anchor: .leading).animation(.easeOut(duration: 0.35), value: on).contentShape(Rectangle())
    }
    /// Palavra por palavra, quando a letra diz o tempo de cada uma.
    private var palavras: Text { let s = Relogio.eu.seg + 0.1; return v.palavras.reduce(Text("")) { t, p in t + Text(p.1).foregroundStyle(.tinto.opacity(s >= p.0 ? 1 : 0.42)) } }
}

/// Este iPhone, o PC, e o que mais o AirPlay achar.
struct OndeTocar: View {
    @Environment(\.dismiss) private var fecha
    var body: some View {
        let g = Ligados.eu, t = Tocador.eu
        ScrollView { VStack(alignment: .leading, spacing: 6) {
            if Epoca.on { Text(tr("Where to Play", "Onde tocar")).font(.geist(17, 550)).frame(maxWidth: .infinity).padding(.bottom, 8) } else { Text(tr("Where to Play", "Onde tocar")).font(.geist(20, 650)).padding(.bottom, 8) }
            linha("device-mobile", tr("This iPhone", "Este iPhone"), t.longe == nil ? (!t.saida.isEmpty ? t.saida : t.tocando ? tr("Playing now", "Tocando agora") : tr("Paused", "Pausado")) : tr("Available", "Disponível"), t.longe == nil) { if let d = t.longe { Task { await g.trazPraCa(d) }; fecha() } }
            ForEach(g.outros.filter { $0.vivo || (!$0.id.isEmpty && Acervo.eu.porId[$0.id] != nil) }, id: \.ap) { d in
                let on = d.ap == t.longe?.ap, x = Acervo.eu.porId[d.id]
                linha(d.tipo == "iphone" ? "device-mobile" : "monitor", d.titulo, on ? (d.toca ? tr("Playing now", "Tocando agora") : tr("Paused", "Pausado")) : d.vivo ? (d.saida.isEmpty ? tr("Available", "Disponível") : d.saida) : tr("Continue here: \(x?.t ?? "")", "Continuar aqui: \(x?.t ?? "")"), on) { if !on { Task { if d.vivo { await g.leva(pra: d) } else { await g.trazPraCa(d) } }; fecha() } }
            }
            if let d = t.longe { HStack(spacing: 12) { Ic("speaker-none", 18); Barra(v: d.vol, direto: true, nome: tr("Volume on \(d.titulo)", "Volume no \(d.titulo)")) { t.volumeLonge($0, d) }; Ic("speaker-high", 18) }.foregroundStyle(.tinto.opacity(0.75)).padding(.vertical, 8) }
            if g.outros.isEmpty { Text(tr("Open Overtone on your PC and it shows up here.", "Abra o Overtone no PC pra ele aparecer aqui.")).font(.geist(14)).foregroundStyle(Color.t2).padding(.vertical, 6) }
            HStack(spacing: 14) { bola("airplay", false); VStack(alignment: .leading, spacing: 1) { Text("AirPlay").font(.geist(17, 560)); Text(tr("Speakers, TVs and headphones", "Caixas, TVs e fones")).font(.geist(13.5)).foregroundStyle(Color.t2) }; Spacer(); Ic("caret-right", 13).foregroundStyle(Color.t3) }.padding(.vertical, 8).overlay { AirPlay() }.accessibilityElement(children: .contain)
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading) }.modifier(FolhaNaCor()).presentationDetents([.height(min(560, 236 + 64 * CGFloat(g.outros.count) + (t.longe == nil ? 0 : 44)))]).presentationDragIndicator(Epoca.on ? .hidden : .visible).presentationCornerRadius(Epoca.on ? 4 : nil)
    }
    @ViewBuilder private func bola(_ i: String, _ on: Bool) -> some View { if Epoca.on { Ic(i, 22).foregroundStyle(Color.t2).frame(width: 34, height: 40) } else { bolaNova(i, on) } }
    private func bolaNova(_ i: String, _ on: Bool) -> some View { Ic(i, 22).foregroundStyle(on ? Color.sobre : Color.tinta).frame(width: 46, height: 46).placa(on ? 1 : 0.1, .redondo) }
    private func linha(_ i: String, _ t: String, _ s: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { HStack(spacing: 14) { bola(i, on); VStack(alignment: .leading, spacing: 1) { Text(t).font(.geist(17, 560)).foregroundStyle(on ? (Epoca.on ? Color.tinto : .marca) : .tinto); Text(s).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1) }; Spacer(); if on, Epoca.on { Image(systemName: "checkmark").font(.system(size: 17, weight: .medium)).foregroundStyle(Color.rosa) } else if on, Tocador.eu.anda { Pulso(anda: true).foregroundStyle(Color.marca) } }.padding(.vertical, 8).overlay(alignment: .bottom) { if Epoca.on { Traco(recuo: 0).padding(.trailing, -24) } }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.98)) }
}
