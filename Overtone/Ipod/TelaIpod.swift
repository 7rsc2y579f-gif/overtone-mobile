import SwiftUI

private func fo(_ t: CGFloat, _ p: String = "Bold") -> Font { .custom("HelveticaNeue" + (p.isEmpty ? "" : "-" + p), fixedSize: t) }

struct TelaIpod: View {
    var body: some View {
        let e = Ipod.eu
        GeometryReader { g in
            let W = g.size.width, H = g.size.height
            ZStack {
                if W > H, let q = e.pag.peca as? FotosIpod {
                    q.vista(H / 300, g.size).contentShape(Rectangle()).onTapGesture { e.centro() }.gesture(DragGesture(minimumDistance: 24).onEnded { v in if abs(v.translation.width) > abs(v.translation.height) { v.translation.width < 0 ? e.proxima() : e.volta() } })
                } else if W > H, e.pag.peca == nil { FlowDeitado(l: e.albuns, foco: Binding(get: { e.foco }, set: { e.foco = $0; e.mexeu() })).onAppear { e.preparaFlow() } } else { empe(W, H) }
                if e.apagado { Color.black.contentShape(Rectangle()).onTapGesture { e.acende() }.accessibilityLabel(tr("Wake the screen", "Acender a tela")).accessibilityAddTraits(.isButton) }
            }.frame(width: W, height: H)
        }.ignoresSafeArea().persistentSystemOverlays(e.apagado ? .hidden : .automatic).statusBarHidden()
        .preferredColorScheme(e.claroFora ? .light : .dark)
        .task { await Acervo.eu.abre(); if Casa.demo { Demo.abre() } else { Tocador.eu.lembra(); Prontas.eu.roda() }; e.abre() }.onAppear { Gira.deixa(true); e.abre() }
        .onChange(of: e.pag.peca == nil || e.pag.peca is FotosIpod) { _, v in if e.ligado { Gira.deixa(v) } }.onChange(of: e.pag.peca?.acesa ?? false) { _, v in UIApplication.shared.isIdleTimerDisabled = v }
        .onChange(of: Acervo.eu.musicas.count) { e.atualiza() }.onChange(of: Tocador.eu.atual == nil) { e.atualiza() }.onChange(of: Rede.eu.temRede) { e.atualiza() }.onChange(of: Volume.eu.v) { _, v in e.segura(v) }.task(id: Tocador.eu.atual?.id) { await e.pegaLetra() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in e.acende() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in e.mexeu() }
    }
    /// As medidas são as de um iPhone 11 (414 de largura); `k` acerta pros outros.
    private func empe(_ W: CGFloat, _ H: CGFloat) -> some View {
        let e = Ipod.eu, k = W / 414, m = Metal.de(e.corpo), u = e.cheio ? k : k * 0.886, vidro = CGSize(width: 382 * u, height: (e.cheio ? 330 : 290) * u), roda = e.cheio ? 320 * k : 250 * k
        let topo = e.cheio ? max(48 * k, bordas.top + 2) : (H - 664 * k) / 2 + 24 * k, meio = e.cheio ? H - 266 * k : (H - 664 * k) / 2 + 470 * k
        return ZStack {
            if e.cheio { Aluminio(m: m) } else { fora(m); CorpoSolto(m: m, raio: 32 * k, larga: 396 * k, alta: 664 * k) }
            Vidro(u: u).frame(width: vidro.width, height: vidro.height).allowsHitTesting(!e.trava).position(x: W / 2, y: topo + vidro.height / 2)
            Roda(d: roda, m: m).allowsHitTesting(!e.trava).position(x: W / 2, y: meio)
            Trava(k: k, m: m).position(x: e.cheio ? W - 50 * k : W - 84 * k, y: e.cheio ? 25 * k : (H - 664 * k) / 2 - 5 * k)
        }
    }
    @ViewBuilder private func fora(_ m: Metal) -> some View {
        if Ipod.eu.fundoPreto { Color.black } else { let c = m.claro ? ["#3a3b3f", "#0d0d0f"] : ["#f7f7f9", "#c9c9ce"]; GeometryReader { g in RadialGradient(colors: c.map { Color(hex: $0) }, center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: g.size.height * 0.62) } }
    }
}

/// A chavinha de cima do iPod: empurrada pra direita trava tudo e mostra o laranja.
private struct Trava: View {
    let k: CGFloat, m: Metal
    var body: some View {
        let on = Ipod.eu.trava, w = 46 * k, h = 11 * k
        Button { withAnimation(.easeOut(duration: 0.16)) { Ipod.eu.trava.toggle() } } label: {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule().fill(on ? Color(hex: "#ff7a1a") : Color(white: 0.16)).overlay(Capsule().strokeBorder(.black.opacity(0.45), lineWidth: 0.8))
                Capsule().fill(LinearGradient(stops: m.corpo, startPoint: .top, endPoint: .bottom)).overlay(Capsule().strokeBorder(.black.opacity(0.35), lineWidth: 0.6)).frame(width: w * 0.6).padding(1)
            }.frame(width: w, height: h).frame(width: 74 * k, height: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Hold").accessibilityValue(on ? tr("On", "Ligada") : tr("Off", "Desligada"))
    }
}

/// O vidro preto e a tela dentro dele. `u` é quanto vale um ponto da tela do iPod.
private struct Vidro: View {
    let u: CGFloat
    var body: some View {
        let e = Ipod.eu, f = RoundedRectangle(cornerRadius: 12 * u, style: .continuous)
        ZStack { f.fill(Color(hex: "#08080a")); dentro.clipShape(RoundedRectangle(cornerRadius: 5 * u)).padding(7 * u) }
            .overlay { f.inset(by: -1).stroke(LinearGradient(colors: [.black.opacity(0.35), .black.opacity(0.12), .white.opacity(0.4)], startPoint: .top, endPoint: .bottom), lineWidth: 2) }
            .environment(\.colorScheme, .light).accessibilityElement(children: .contain).accessibilityLabel(e.pag.t)
    }
    private var dentro: some View {
        let e = Ipod.eu, p = e.pag, n = e.pilha.count
        return GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Color.white
                Group {
                    switch p.tipo {
                    case .lista(let meio): Linhas(u: u, p: p, larga: meio ? g.size.width * 0.52 : g.size.width, tudo: g.size)
                    case .flow: FlowIpod(u: u, tam: g.size).padding(.top, 30 * u)
                    case .tocando: AgoraIpod(u: u, tam: CGSize(width: g.size.width, height: g.size.height - 30 * u)).padding(.top, 30 * u)
                    case .peca: if let q = p.peca { q.vista(u, CGSize(width: g.size.width, height: g.size.height - 30 * u)).padding(.top, 30 * u) }
                    }
                }.id(n).transition(.asymmetric(insertion: .move(edge: e.indo ? .trailing : .leading), removal: .move(edge: e.indo ? .leading : .trailing)))
                Alto1(u: u, t: p.t).frame(width: p.tipo == .lista(meio: true) ? g.size.width * 0.52 : g.size.width, height: 30 * u)
                if !e.letra.isEmpty { Text(e.letra).font(fo(54 * u)).foregroundStyle(.white).frame(width: 92 * u, height: 92 * u).background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 10 * u)).position(x: g.size.width / 2, y: g.size.height / 2) }
                let r = Recado.eu.texto; if !r.isEmpty { Text(r).font(fo(14 * u)).foregroundStyle(.white).multilineTextAlignment(.center).padding(12 * u).background(.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 8 * u)).frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 20 * u) }
            }.foregroundStyle(.black)
        }
    }
}
/// A faixa prateada de cima: o nome da página, se toca, e a bateria.
private struct Alto1: View {
    let u: CGFloat, t: String
    @State private var carga: Float = -1
    @State private var cabo = false
    var body: some View {
        let anda = Livros.eu.ligado ? Livros.eu.quer : Tocador.eu.anda, tem = Livros.eu.ligado || Tocador.eu.atual != nil
        HStack(spacing: 8 * u) {
            Text(t).font(fo(15 * u)).lineLimit(1); Spacer(minLength: 4 * u)
            if Ipod.eu.horaNoAlto { TimelineView(.everyMinute) { x in Text(x.date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Ipod.eu.local))).font(fo(13 * u)).monospacedDigit() }.fixedSize() }
            if Ipod.eu.trava { Image(systemName: "lock.fill").resizable().scaledToFit().frame(width: 10 * u, height: 12 * u).foregroundStyle(Color(hex: "#5b5f66")) }
            if tem { Image(systemName: anda ? "play.fill" : "pause.fill").resizable().scaledToFit().frame(width: 11 * u, height: 11 * u).foregroundStyle(Color(hex: "#2b7fd0")) }
            let c = CGFloat(carga < 0 ? 1 : carga)
            HStack(spacing: 1 * u) {
                RoundedRectangle(cornerRadius: 2 * u).fill(.white).overlay(alignment: .leading) { LinearGradient(colors: c <= 0.2 && !cabo ? [Color(hex: "#f0897c"), Color(hex: "#cf2d1c")] : [Color(hex: "#a5e08a"), Color(hex: "#4aa52c")], startPoint: .top, endPoint: .bottom).frame(width: 23 * u * c).padding(2 * u) }.overlay(RoundedRectangle(cornerRadius: 2 * u).strokeBorder(Color(hex: "#55585d"), lineWidth: 1)).frame(width: 27 * u, height: 13 * u).overlay { if cabo { Image(systemName: "bolt.fill").font(.system(size: 8 * u)).foregroundStyle(.black.opacity(0.75)) } }
                Rectangle().fill(Color(hex: "#55585d")).frame(width: 2 * u, height: 5 * u)
            }.accessibilityLabel(tr("Battery \(Int(c * 100))%", "Bateria \(Int(c * 100))%"))
        }.padding(.horizontal, 9 * u).frame(maxHeight: .infinity).foregroundStyle(.black)
        .background(LinearGradient(stops: [.init(color: Color(hex: "#fdfdfd"), location: 0), .init(color: Color(hex: "#d3d6da"), location: 0.55), .init(color: Color(hex: "#b9bdc3"), location: 1)], startPoint: .top, endPoint: .bottom)).overlay(alignment: .bottom) { Rectangle().fill(Color(hex: "#85898f")).frame(height: 0.7) }
        .onAppear { UIDevice.current.isBatteryMonitoringEnabled = true; le() }.onDisappear { if !Ipod.eu.ligado { UIDevice.current.isBatteryMonitoringEnabled = false } }.onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in le() }.onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in le() }
    }
    private func le() { let d = UIDevice.current; carga = d.batteryLevel; cabo = d.batteryState == .charging || d.batteryState == .full }
}
private struct Linhas: View {
    let u: CGFloat, p: Ipod.Pag, larga: CGFloat, tudo: CGSize
    var body: some View {
        let e = Ipod.eu, alta = p.itens.first.map { $0.c != nil || !$0.s.isEmpty } ?? false, area = tudo.height - 30 * u, c = max(1, e.cabem), h = area / CGFloat(c), q = p.itens.count
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    if q == 0 { Text(Acervo.eu.musicas.isEmpty ? tr("Opening your library", "Abrindo sua biblioteca") : tr("Nothing here yet", "Nada aqui ainda")).font(fo(15 * u)).foregroundStyle(.gray).multilineTextAlignment(.center).padding(12 * u).frame(maxWidth: .infinity, maxHeight: .infinity) }
                    else { ForEach(p.topo..<min(q, p.topo + c), id: \.self) { i in linha(p.itens[i], i == p.sel, alta).frame(height: h) }; Spacer(minLength: 0) }
                }
                if q > c { ZStack(alignment: .top) { Color(hex: "#e4e6e9"); let t = max(18 * u, area * CGFloat(c) / CGFloat(q)); Capsule().fill(LinearGradient(colors: [Color(hex: "#7cc0f0"), Color(hex: "#2f86d8")], startPoint: .leading, endPoint: .trailing)).padding(.horizontal, 1).frame(height: t).offset(y: (area - t) * CGFloat(p.topo) / CGFloat(max(1, q - c))) }.frame(width: 9 * u).overlay(alignment: .leading) { Rectangle().fill(Color(hex: "#bfc2c7")).frame(width: 0.7) } }
            }.frame(width: larga, height: area).background(.white).padding(.top, 30 * u).background(.white).compositingGroup().shadow(color: .black.opacity(larga < tudo.width ? 0.4 : 0), radius: 4).zIndex(1)
            if larga < tudo.width {
                let ic = p.itens.indices.contains(p.sel) ? p.itens[p.sel].ic : nil, t = CGSize(width: tudo.width - larga, height: tudo.height)
                ZStack { Passeia(lado: tudo.height * 1.3); if ic == "agora" { FotoFlow(c: Livros.eu.atual.map { $0.capa ? "lv:" + $0.id : "" } ?? Tocador.eu.atual?.c ?? "", lado: tudo.height).transition(.opacity) } else if let ic { PreviaIpod(ic: ic, tam: t).id(ic).transition(.opacity) } }.frame(width: t.width, height: t.height).clipped().animation(.easeInOut(duration: 0.28), value: ic)
            }
        }
    }
    private func linha(_ x: Ipod.Item, _ on: Bool, _ alta: Bool) -> some View {
        HStack(spacing: 8 * u) {
            if let c = x.c { FotoFlow(c: c, lado: 44 * u).padding(.leading, -11 * u) }
            VStack(alignment: .leading, spacing: 1 * u) { Text(x.t).font(fo((alta ? 15 : 16.5) * u)); if !x.s.isEmpty { Text(x.s).font(fo(12 * u, "")).foregroundStyle(on ? .white.opacity(0.85) : .gray) } }.lineLimit(1); Spacer(minLength: 4 * u)
            if !x.v.isEmpty { Text(x.v).font(fo(14 * u, "Medium")).foregroundStyle(on ? .white.opacity(0.9) : Color(hex: "#6d7076")).lineLimit(1).fixedSize() }
            if x.seta { Image(systemName: "chevron.right").font(.system(size: 11.5 * u, weight: .heavy)).foregroundStyle(on ? .white : Color(hex: "#8a8a8a")) }
        }.padding(.horizontal, 11 * u).frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(on ? .white : .black).background { if on { Azul() } }.accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }
}
/// As capas passeando devagar do lado do menu.
private struct Passeia: View {
    let lado: CGFloat
    @State private var c = ""
    @State private var foi = false
    @Environment(\.accessibilityReduceMotion) private var quieto
    var body: some View {
        ZStack { Color.black; if !c.isEmpty { FotoFlow(c: c, lado: lado).offset(x: foi ? -lado * 0.09 : lado * 0.09, y: foi ? -lado * 0.05 : lado * 0.05).id(c).transition(.opacity) } }
            .task(id: Acervo.eu.albuns.count) {
                let l = Acervo.eu.albuns; if l.isEmpty { return }; c = Tocador.eu.atual?.c ?? l.randomElement()?.c ?? ""
                while !Task.isCancelled { if Ipod.eu.apagado { try? await Task.sleep(for: .seconds(2)); continue }; if !quieto { withAnimation(.linear(duration: 9)) { foi.toggle() } }; try? await Task.sleep(for: .seconds(9)); if Task.isCancelled || Ipod.eu.apagado { continue }; if let n = l.randomElement()?.c { withAnimation(.easeInOut(duration: 1)) { c = n } } }
            }.accessibilityHidden(true)
    }
}
private struct FlowIpod: View {
    let u: CGFloat, tam: CGSize
    var body: some View {
        let e = Ipod.eu, l = e.albuns, h = tam.height - 30 * u, lado = h * 0.62
        ZStack(alignment: .bottom) {
            Color.white
            if l.isEmpty { Text(tr("Nothing here yet", "Nada aqui ainda")).font(fo(15 * u)).foregroundStyle(.gray).frame(maxHeight: .infinity) } else {
                VStack { Flow(l: l, foco: Binding(get: { e.foco }, set: { e.foco = $0; e.mexeu() }), lado: lado, fundo: .white) { _ in e.centro() }.padding(.top, 14 * u); Spacer(minLength: 0) }
                if l.indices.contains(e.foco) { VStack(spacing: 1 * u) { Text(l[e.foco].t).font(fo(15.5 * u)); Text(l[e.foco].a).font(fo(13.5 * u, "Medium")).foregroundStyle(Color(hex: "#555555")) }.lineLimit(1).padding(.horizontal, 20 * u).padding(.bottom, 9 * u) }
            }
        }.frame(width: tam.width, height: h).clipped()
    }
}
/// O que está tocando: a capa inclinada com reflexo, e a barra que vira volume quando a roda gira.
private struct AgoraIpod: View {
    let u: CGFloat, tam: CGSize
    var body: some View {
        let livro = Livros.eu.atual, x = Tocador.eu.atual, t = Tocador.eu, lado = min(150 * u, tam.height - 100 * u)
        let c = livro.map { $0.capa ? "lv:" + $0.id : "" } ?? x?.c ?? ""
        ZStack(alignment: .bottom) {
            Color.white
            HStack(alignment: .top, spacing: 18 * u) {
                VStack(spacing: 1) { FotoFlow(c: c, lado: lado); FotoFlow(c: c, lado: lado).scaleEffect(y: -1).opacity(0.3).mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.24)) }.frame(height: lado * 0.25, alignment: .top).clipped() }.rotation3DEffect(.degrees(14), axis: (x: 0, y: 1, z: 0), anchor: UnitPoint(x: 0, y: 0.4), perspective: 0.45)
                VStack(alignment: .leading, spacing: 4 * u) {
                    Text(livro?.t ?? x?.t ?? tr("Nothing playing", "Nada tocando")).font(fo(18.5 * u)).lineLimit(3); Text(livro?.a ?? x?.a ?? "").font(fo(14.5 * u, "Medium")).foregroundStyle(Color(hex: "#444444")).lineLimit(1); if livro == nil { Text(x?.al ?? "").font(fo(14.5 * u, "Medium")).foregroundStyle(Color(hex: "#444444")).lineLimit(1) }
                    if let livro { Text("\(Int(livro.feito * 100))%").font(fo(12.5 * u, "")).foregroundStyle(.gray).padding(.top, 4 * u) } else if x != nil { HStack(spacing: 7 * u) { Text(tr("\(t.lugar + 1) of \(t.mostra.count)", "\(t.lugar + 1) de \(t.mostra.count)")); if t.misturado { Image(systemName: "shuffle") }; if t.repetindo > 0 { Image(systemName: t.repetindo == 2 ? "repeat.1" : "repeat") } }.font(fo(12.5 * u, "")).foregroundStyle(.gray).padding(.top, 4 * u) }
                }.padding(.top, 8 * u); Spacer(minLength: 0)
            }.padding(.leading, 18 * u).padding(.trailing, 10 * u).padding(.top, 24 * u).frame(height: tam.height, alignment: .top)
            if Ipod.eu.modo == .letra, livro == nil { LetraIpod(u: u, tam: tam) } else { BarraIpod(u: u, livro: livro?.feito).padding(.horizontal, 14 * u).padding(.bottom, 15 * u) }
        }.frame(width: tam.width, height: tam.height)
    }
}
/// A letra na tela toda, seguindo a música. A roda corre pra cima e pra baixo.
private struct LetraIpod: View {
    let u: CGFloat, tam: CGSize
    var body: some View {
        let e = Ipod.eu, l = e.versos, agora = e.verso, i = min(max(0, l.count - 1), max(0, agora + e.desvio))
        VStack(spacing: 9 * u) {
            ForEach(-3...3, id: \.self) { d in let k = i + d; Text(l.indices.contains(k) ? l[k].t : " ").font(fo((k == agora ? 16.5 : 14) * u, k == agora ? "Bold" : "Medium")).foregroundStyle(k == agora ? .black : Color(white: 0.55)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8) }
        }.padding(.horizontal, 16 * u).frame(width: tam.width, height: tam.height).background(.white).clipped()
    }
}
private struct BarraIpod: View {
    let u: CGFloat, livro: Double?
    var body: some View {
        let e = Ipod.eu, r = Relogio.eu, vol = e.volumeAte > .now, s = e.procura ?? r.seg, d = max(1, r.dur), v = vol ? Volume.eu.v : livro ?? min(1, max(0, s / d))
        if livro == nil, !vol, e.modo == .estrela {
            let n = Tocador.eu.atual.flatMap { e.estrelas[$0.id] } ?? 0
            HStack(spacing: 13 * u) { ForEach(1...5, id: \.self) { k in Image(systemName: k <= n ? "star.fill" : "circle.fill").font(.system(size: (k <= n ? 17 : 5) * u)).foregroundStyle(k <= n ? Color(hex: "#2b7fd0") : Color(hex: "#8a8e95")).frame(width: 20 * u) } }.frame(maxWidth: .infinity).frame(height: 18 * u).accessibilityLabel(tr("Rating \(n)", "Nota \(n)"))
        } else if livro == nil, !vol, e.modo == .mistura {
            HStack(spacing: 0) { Image(systemName: "shuffle").font(.system(size: 13 * u, weight: .bold)).padding(.trailing, 10 * u); ForEach([false, true], id: \.self) { k in let on = Tocador.eu.misturado == k; Text(k ? tr("Songs", "Músicas") : tr("Off", "Não")).font(fo(12.5 * u)).foregroundStyle(on ? .white : .black).frame(width: 82 * u, height: 20 * u).background { if on { Azul() } else { Color(hex: "#e6e8eb") } } } }.frame(maxWidth: .infinity).frame(height: 18 * u)
        } else {
        HStack(spacing: 10 * u) {
            if vol { Image(systemName: "speaker.fill") } else if livro == nil { Text(relogio(s)) }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    LinearGradient(colors: [Color(hex: "#d2d5d9"), Color(hex: "#f6f7f8")], startPoint: .top, endPoint: .bottom).border(Color(hex: "#aeb1b6"), width: 0.8)
                    if e.modo != .corre || vol { LinearGradient(stops: [.init(color: Color(hex: "#8fd0f6"), location: 0), .init(color: Color(hex: "#3b93df"), location: 0.5), .init(color: Color(hex: "#2b7fd0"), location: 0.51), .init(color: Color(hex: "#4ba2e6"), location: 1)], startPoint: .top, endPoint: .bottom).frame(width: g.size.width * v) }
                    else { Rectangle().fill(Color(hex: "#2b7fd0")).frame(width: 11 * u, height: 11 * u).rotationEffect(.degrees(45)).offset(x: g.size.width * v - 5.5 * u) }
                }
            }.frame(height: 15 * u)
            if vol { Image(systemName: "speaker.wave.3.fill") } else if livro == nil { Text("-" + relogio(d - s)) }
        }.font(fo(13 * u)).monospacedDigit().foregroundStyle(.black).frame(height: 18 * u)
        }
    }
}
