import SwiftUI

/// A tela de tocar de antes: a capa de ponta a ponta, a agulha embaixo dela, os botões cheios e o volume de metal. O botão do canto vira a capa e mostra o disco.
struct TocandoAntigo: View {
    @State private var modo: Modo = ["letra": .letra, "antigoletra": .letra, "fila": .fila, "tunel": .fila][Demo.modo] ?? .capa
    @State private var tom = Tom()
    @State private var baixa: CGFloat = 0
    var body: some View {
        let t = Tocador.eu, x = t.atual ?? .sumida(""), a = Acervo.eu, fav = a.favoritas.contains(x.id)
        GeometryReader { g in
            let W = g.size.width, H = g.size.height, b = bordas, r = Relogio.eu, d = max(1, r.dur), alto = min(W, H - b.bottom - 330)
            ZStack(alignment: .top) {
                // a capa vai até o alto da tela, por trás da hora, como era
                VStack(spacing: 0) {
                    ZStack {
                        CapaCheia(c: x.c, lado: Alta.lado, viva: .quadrada).frame(width: W, height: alto).clipped().overlay(alignment: .top) { LinearGradient(colors: [Color.papel.opacity(0.42), .clear], startPoint: .top, endPoint: .bottom).frame(height: b.top + 14).allowsHitTesting(false) }
                        // tocar na capa mostra a letra por cima dela, e tocar de novo volta
                        if modo == .letra { Color.black.opacity(0.74); VistaLetra(x: x).padding(.horizontal, margem).padding(.top, b.top + 40).environment(\.colorScheme, .dark).transition(.opacity) }
                    }.frame(width: W, height: alto).clipped().contentShape(Rectangle()).onTapGesture { letra() }.accessibilityAction(named: Text(tr("Lyrics", "Letra"))) { letra() }
                    Corredor(v: r.seg / d, agulha: true, nome: tr("Position", "Posição")) { t.busca($0 * d) }.padding(.top, -14).zIndex(2)
                    HStack { Text(relogio(r.seg)); Spacer(); Text("-" + relogio(d - r.seg)) }.font(.geist(13)).monospacedDigit().opacity(0.8).padding(.horizontal, 13).padding(.top, 3).padding(.bottom, 16)
                    VStack(spacing: 4) { Letreiro(t: x.t.isEmpty ? " " : x.t, tam: 20, peso: 550); Letreiro(t: x.al.isEmpty ? x.a : x.a + " \u{2014} " + x.al, tam: 15).opacity(0.75) }.padding(.horizontal, 20).contentShape(Rectangle()).onTapGesture { if let o = a.album(x) { Caminho.eu.aberto = false; Caminho.eu.vai(.album(o.k)) } }.accessibilityAddTraits(.isButton).accessibilityHint(tr("Go to Album", "Ir pro álbum"))
                    Spacer(minLength: 0).frame(maxHeight: 65)
                    HStack(spacing: 0) {
                        Button { a.favorita(x) } label: { Image(systemName: fav ? "heart.fill" : "heart").font(.system(size: 24, weight: .light)).frame(width: 52, height: 52).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Favorite", "Favoritar")).foregroundStyle(fav ? Color.rosa : tinta).disabled(x.deAmigo); Spacer(minLength: 0)
                        BotaoIc(ic: "skip-back-fill", nome: tr("Back", "Voltar"), tam: 35, area: 60) { t.volta() }; Spacer(minLength: 0)
                        Button { t.alterna() } label: { Group { if t.anda { HStack(spacing: 8) { Rectangle().frame(width: 9, height: 29); Rectangle().frame(width: 9, height: 29) } } else { Ic("play-fill", 38) } }.frame(width: 64, height: 64).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar")); Spacer(minLength: 0)
                        BotaoIc(ic: "skip-forward-fill", nome: tr("Next", "Próxima"), tam: 35, area: 60) { t.proxima() }; Spacer(minLength: 0)
                        Button { withAnimation(.spring(duration: 0.36)) { modo = .fila } } label: { Traco84(q: .fila, alto: 19).frame(width: 52, height: 52).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Up Next", "A seguir"))
                    }.padding(.horizontal, -3)
                    Spacer(minLength: 0).frame(maxHeight: 52)
                    HStack(spacing: 8) {
                        Ic("speaker-none", 13).opacity(0.45)
                        Corredor(v: t.longe?.vol ?? Volume.eu.v, direto: true, nome: "Volume") { v in if let q = t.longe { t.volumeLonge(v, q) } else { Volume.eu.poe(v) } }
                        Button { abreOnde84() } label: { Traco84(q: .tela, alto: 18).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Where to Play", "Onde tocar")).foregroundStyle(t.longe == nil ? tinta : .rosa)
                    }.padding(.leading, 32).padding(.trailing, 20)
                    Spacer(minLength: 0).frame(maxHeight: 52)
                    HStack(spacing: 0) {
                        Button { Caminho.eu.cartao = x } label: { Image(systemName: "square.and.arrow.up").font(.system(size: 20, weight: .light)).offset(y: -2).frame(width: 46, height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Share", "Enviar")); Spacer(minLength: 0)
                        pe(.mistura, tr("Shuffle", "Misturar"), t.misturado) { t.alternaMistura() }; Spacer(minLength: 0)
                        pe(t.repetindo == 2 ? .umaSo : .repete, tr("Repeat", "Repetir"), t.repetindo > 0) { t.poeRepete((t.repetindo + 1) % 3) }; Spacer(minLength: 0)
                        Cardapio(c: x.c, t: x.t, s: x.al.isEmpty ? x.a : x.a + " \u{2014} " + x.al) { Button { letra() } label: { Text(modo == .letra ? tr("Hide Lyrics", "Esconder a letra") : tr("Show Lyrics", "Mostrar a letra")) }; MenuMusica(x: x, noPlayer: true) } label: { Ic("dots-three", 21).frame(width: 46, height: 44).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais"))
                    }.padding(.horizontal, 1)
                    Spacer(minLength: 0).layoutPriority(-1)
                    Color.clear.frame(height: max(6, b.bottom))
                }
                HStack { Button { if modo == .letra { letra() } else { Caminho.eu.aberto = false } } label: { Circle().fill(Color.papel.opacity(0.62)).frame(width: 24, height: 24).overlay { Image(systemName: "chevron.down").font(.system(size: 13, weight: .medium)).offset(y: 1) }.frame(width: 48, height: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(tr("Close", "Fechar")); Spacer() }.padding(.top, b.top)
                if modo == .fila { seguir(b.top, b.bottom).transition(.move(edge: .bottom)).zIndex(5) }
            }.frame(width: W, height: H).background { ZStack { Color.papel; Color.clear.overlay { CapaCheia(c: x.c, lado: 120) }.clipped().blur(radius: 60, opaque: true).saturation(1.55).opacity(Epoca.claro ? 0.5 : 0.28) } }.contentShape(Rectangle())
                .clipped().offset(y: baixa)
                .gesture(Arrasto(pode: { p, v in v.y > abs(v.x) && (modo == .capa || p.y < b.top + 44 || modo != .fila && p.y > alto + 20) }, anda: { d in baixa = max(0, d.y) }, solta: { f in if let (d, v) = f, d.y > 110 || (d.y > 20 && v.y > 700) { Caminho.eu.aberto = false; return }; withAnimation(.spring(duration: 0.38)) { baixa = 0 } }))
        }.ignoresSafeArea().foregroundStyle(tinta).task(id: x.c) { tom = await Capas.eu.tom(x.c); await Vivas.eu.deixa(x) }
    }
    /// As letras num tom bem escuro da cor da capa; na tela preta, brancas.
    private var tinta: Color { Epoca.claro ? Color(hue: tom.h, saturation: min(1, tom.s * 1.25), brightness: tom.s > 0.55 && (tom.h < 0.1 || tom.h > 0.93) ? 0.6 : tom.s > 0.35 ? 0.2 : 0.09) : Color(white: 1) }
    private func letra() { withAnimation(.easeInOut(duration: 0.3)) { modo = modo == .letra ? .capa : .letra } }
    /// O que vem depois, numa folha branca por cima.
    private func seguir(_ topo: CGFloat, _ pe: CGFloat) -> some View {
        VStack(spacing: 0) {
            ZStack { Text(tr("Up Next", "A seguir")).font(.geist(17, 550)); HStack { Spacer(); Button { withAnimation(.spring(duration: 0.36)) { modo = .capa } } label: { Text(tr("Done", "Pronto")).font(.geist(17, 550)).foregroundStyle(Color.rosa).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(.plain) } }.frame(height: 44).padding(.horizontal, 8).padding(.top, topo).background(Color.barraAlta.opacity(0.7)).overlay(alignment: .bottom) { Color.risco.frame(height: 0.5) }
            FilaAntiga().padding(.bottom, pe)
        }.background { ZStack { Color.papel; Color.clear.overlay { CapaCheia(c: Tocador.eu.atual?.c ?? "", lado: 120) }.clipped().blur(radius: 60, opaque: true).saturation(1.4).opacity(0.4) } }.foregroundStyle(.tinto)
    }
    private func pe(_ i: Traco84.Qual, _ n: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Traco84(q: i, alto: 19).frame(width: 40, height: 32).background(.tinto.opacity(on ? 0.16 : 0), in: RoundedRectangle(cornerRadius: 5)).frame(width: 46, height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : []) }
}
/// A fila: a que toca no alto, a tarja com Pôr e Limpar, e as próximas com a capa colada na borda.
private struct FilaAntiga: View {
    @State private var antes = false
    var body: some View {
        let t = Tocador.eu, l = antes ? t.passadas : t.seguem, r = Relogio.eu
        VStack(spacing: 0) {
            if let x = t.atual { linha(x, false).frame(height: 48).overlay(alignment: .bottomLeading) { GeometryReader { g in Rectangle().fill(Color.rosa).frame(width: g.size.width * min(1, max(0, r.seg / max(1, r.dur)))) }.frame(height: 1) } }
            HStack(spacing: 22) {
                Text(antes ? tr("HISTORY", "JÁ TOCARAM") : t.tunel ? tr("NO SIGNAL: SONGS ON THIS IPHONE", "SEM SINAL: AS DESTE IPHONE") : t.de.isEmpty || t.longe != nil ? tr("UP NEXT", "A SEGUIR") : tr("UP NEXT: FROM \(t.de.uppercased())", "A SEGUIR: DE \(t.de.uppercased())")).font(.geist(12.5)).lineLimit(1); Spacer(minLength: 0)
                if antes || !t.passadas.isEmpty { Button { antes.toggle() } label: { Text(antes ? tr("Up Next", "A seguir") : tr("History", "Já tocaram")).fixedSize().frame(height: 30).contentShape(Rectangle()) } }
                if !antes { Button { Caminho.eu.aberto = false; Caminho.eu.aba = .busca } label: { Text(tr("Add", "Pôr")).frame(height: 30).contentShape(Rectangle()) } }
                if !antes, Amigos.eu.junto == nil, !l.isEmpty { Button { t.limpa() } label: { Text(tr("Clear", "Limpar")).frame(height: 30).contentShape(Rectangle()) } }
            }.font(.geist(13)).buttonStyle(Toque()).padding(.horizontal, 8).frame(height: 24).background(.tinto.opacity(0.16))
            if let j = Amigos.eu.junto { HStack { Text(tr("Listening with \(Amigos.eu.chama(j))", "Ouvindo com \(Amigos.eu.chama(j))")).font(.geist(14)).lineLimit(1); Spacer(); Button(tr("Leave", "Sair")) { Amigos.eu.sai() }.font(.geist(14, 550)).foregroundStyle(Color.rosa).buttonStyle(Toque()) }.padding(.horizontal, margem).frame(height: 44) }
            if l.isEmpty { Text(tr("Nothing next", "Nada a seguir")).font(.geist(16)).foregroundStyle(Color.t2).frame(maxWidth: .infinity, maxHeight: .infinity) } else {
                List { ForEach(l, id: \.0) { n, x in
                    let some = t.tunel && Baixados.eu.tem[x.id] == nil
                    Button { t.vai(n) } label: { linha(x, some) }.buttonStyle(.plain).disabled(some).opacity(some ? 0.4 : 1).listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparatorTint(.tinto.opacity(0.25)).alignmentGuide(.listRowSeparatorLeading) { _ in 0 }.deleteDisabled(true)
                        .segura(c: x.c, t: x.t, s: x.a) { Button(role: .destructive) { t.tira(n) } label: { Text(tr("Remove from Queue", "Tirar da fila")) }; MenuMusica(x: x) }
                }.onMove(perform: Amigos.eu.junto == nil && !antes ? { t.move($0, $1) } : nil) }.listStyle(.plain).scrollContentBackground(.hidden).environment(\.editMode, .constant(.active)).environment(\.defaultMinListRowHeight, 48)
            }
            HStack(spacing: 0) { op(tr("Autoplay", "Parecidas"), t.infinito) { t.infinito.toggle() }; op(tr("Blend", "Emendar"), t.transicao) { t.transicao.toggle() } }.frame(height: 44).overlay(alignment: .top) { Rectangle().fill(.tinto.opacity(0.2)).frame(height: 0.5) }
        }
    }
    private func linha(_ x: Musica, _ some: Bool) -> some View { HStack(spacing: 12) { Capa(c: x.c, lado: 48, raio: 0); VStack(alignment: .leading, spacing: 1) { Text(x.t).font(.geist(15.5)); Text(some ? tr("Comes back with the signal", "Volta quando tiver sinal") : x.a + (x.al.isEmpty ? "" : " \u{2014} " + x.al)).font(.geist(12.5)).opacity(0.62) }.lineLimit(1); Spacer(minLength: 0) }.contentShape(Rectangle()) }
    private func op(_ n: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { HStack(spacing: 5) { if on { Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)) }; Text(n).font(.geist(15)) }.foregroundStyle(on ? Color.rosa : Color.t2).frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityAddTraits(on ? .isSelected : []) }
}
/// Um nome que não cabe anda devagar, some nas pontas, e descansa quando volta ao começo.
struct Letreiro: View {
    let t: String, tam: CGFloat; var peso = 400
    @Environment(\.accessibilityReduceMotion) private var quieto
    @State private var larga: CGFloat = 0
    @State private var cabe: CGFloat = 0
    @State private var anda = false
    var body: some View {
        let passa = larga > cabe + 1 && cabe > 0 && !quieto, vao: CGFloat = 44, dur = Double((larga + vao) / 32)
        Text(t).lineLimit(1).font(.geist(tam, peso)).opacity(passa ? 0 : 1).frame(maxWidth: .infinity)
            .background { Text(t).font(.geist(tam, peso)).fixedSize().hidden().onGeometryChange(for: CGFloat.self) { $0.size.width } action: { larga = $0 } }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cabe = $0 }
            .overlay(alignment: .leading) { if passa {
                HStack(spacing: vao) { Text(t); Text(t) }.font(.geist(tam, peso)).lineLimit(1).fixedSize().padding(.leading, 10).offset(x: anda ? -(larga + vao) : 0).frame(width: cabe, alignment: .leading).clipped()
                    .mask { HStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing).frame(width: 10); Color.black; LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 10) } }
                    .task(id: "\(t)\(Int(cabe))\(Int(larga))") { anda = false; while !Task.isCancelled { try? await Task.sleep(for: .seconds(3)); if Task.isCancelled { return }; withAnimation(.linear(duration: dur)) { anda = true }; try? await Task.sleep(for: .seconds(dur)); var z = Transaction(); z.disablesAnimations = true; withTransaction(z) { anda = false } } }
            } }.accessibilityElement(children: .ignore).accessibilityLabel(t)
    }
}
/// Um botão só de contorno, na cor da página.
struct Contorno: View {
    let ic, t: String; var cheio = false; var largo = false; let f: () -> Void
    @Environment(\.realce) private var realce
    var body: some View { let c = realce ?? Color.tinta; Button(action: f) { HStack(spacing: 6) { if !ic.isEmpty { Ic(ic, 12) }; Text(t.uppercased()).font(.geist(largo ? 13 : 11.5, largo ? 550 : 400)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(c).padding(.horizontal, 12).frame(maxWidth: largo ? .infinity : nil).frame(height: largo ? 38 : 28).overlay(Capsule().strokeBorder(c.opacity(largo ? 1 : 0.6), lineWidth: largo ? 1 : 0.7)).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.96)) }
}
/// Virou o iPhone de lado: as capas tomam a tela.
struct LadoAntigo: View {
    @State private var l: [Album] = []
    @State private var foco = 0
    var body: some View {
        FlowDeitado(l: l, foco: $foco).task(id: Acervo.eu.albuns.count) { l = Acervo.eu.albuns.sorted { $0.a != $1.a ? $0.a.localizedStandardCompare($1.a) == .orderedAscending : $0.y < $1.y }; if let x = Tocador.eu.atual, let i = l.firstIndex(where: { $0.k == x.k }) { foco = i } }
    }
}

/// Escolher a cara do app: a de sempre, a antiga, ou virar um iPod.
struct AjusteVisual: View {
    @State private var antigo = Epoca.on
    @State private var preto = Epoca.preto
    @State private var icone = UIApplication.shared.alternateIconName != nil
    var body: some View {
        Folha { Group {
            Section {
                Picker(tr("Look", "Visual"), selection: $antigo) { Text("Overtone").tag(false); Text(tr("Classic", "Antigo")).tag(true) }.pickerStyle(.inline).labelsHidden()
            } header: { TituloGrupo(t: tr("Look", "Visual")) } footer: { Text(tr("Classic is how the iPhone's music app used to be. Turn the iPhone sideways for Cover Flow.", "O antigo é como o app de música do iPhone era. Vire o iPhone de lado pro Cover Flow.")).font(.geist(13)).foregroundStyle(Color.t2) }
            if antigo { Section { Picker(tr("Background", "Fundo"), selection: $preto) { Text(tr("White", "Branco")).tag(false); Text(tr("Black", "Preto")).tag(true) }.pickerStyle(.inline).labelsHidden() } header: { TituloGrupo(t: tr("Background", "Fundo")) } }
            Section { Toggle(isOn: $icone) { HStack(spacing: 14) { Image("IconeAntigo").resizable().frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 10.5, style: .continuous)); Text(tr("Classic icon", "Ícone antigo")).font(.geist(17)) } }.tint(.green) } footer: { Text(tr("Changes Overtone on your Home Screen.", "Muda o Overtone na sua tela de início.")).font(.geist(13)).foregroundStyle(Color.t2) }
        }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }.emGrupos().navigationTitle(tr("Look", "Visual")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
            .onChange(of: antigo) { _, v in
                // cada visual guarda os Ajustes num lugar: leva a pessoa junto, na mesma página
                let c = Caminho.eu; Epoca.poe(v)
                if v { c.pilhas[c.aba] = []; c.pilhas[.conta] = [.ajuste(.tudo), .ajuste(.visual)]; c.aba = .conta } else { c.pilhas[.conta] = []; c.pilhas[.inicio] = [.ajustes, .ajuste(.visual)]; c.aba = .inicio }
            }.onChange(of: preto) { _, v in Epoca.poePreto(v) }
            .onChange(of: icone) { _, v in if v != (UIApplication.shared.alternateIconName != nil) { UIApplication.shared.setAlternateIconName(v ? "AppIconClassic" : nil) { e in if e != nil { Task { @MainActor in icone = UIApplication.shared.alternateIconName != nil } } } } }
    }
}
