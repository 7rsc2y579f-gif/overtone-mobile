import SwiftUI

/// Uma capa da fila, com fundo opaco: uma passa na frente da outra.
struct FotoFlow: View {
    let c: String, lado: CGFloat; var nitida = true
    @State private var i: UIImage?
    @State private var dono = ""
    var body: some View {
        let q = lado > 110 && nitida ? [240, 720] : [240]
        Color(white: 0.16).overlay { if let v = i ?? melhorJa(c, q) { Image(uiImage: v).resizable().interpolation(.high).scaledToFill() } else { Ic("music-notes-simple", lado * 0.3).foregroundStyle(.white.opacity(0.3)) } }
            .frame(width: lado, height: lado).clipped().task(id: c + (nitida ? "+" : "")) { if dono != c { i = nil; dono = c }; for n in q { if let v = await Capas.eu.pega(c, n), !Task.isCancelled { i = v } } }
    }
}
/// As capas em volta de um ponto da fila. `p` anda entre uma e outra, e a tela segue.
private struct Prateleira: View, Animatable {
    var p: Double; let l: [Album], lado: CGFloat, fundo: Color, tocou: (Int) -> Void
    var animatableData: Double { get { p } set { p = newValue } }
    var body: some View {
        let k = Int(p.rounded()), a = max(0, k - 7), b = min(l.count - 1, k + 7)
        ZStack { if a <= b { ForEach(a...b, id: \.self) { i in capa(i, Double(i) - p) } } }
    }
    private func capa(_ i: Int, _ d: Double) -> some View {
        let c = min(1, max(-1, d)), h = lado * 1.36
        return VStack(spacing: 1) {
            FotoFlow(c: l[i].c, lado: lado, nitida: abs(d) < 2.6)
            FotoFlow(c: l[i].c, lado: lado, nitida: abs(d) < 2.6).scaleEffect(y: -1).opacity(0.32).mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.34)) }.frame(height: lado * 0.36 - 1, alignment: .top).clipped().background(fundo)
        }.frame(width: lado, height: h).rotation3DEffect(.degrees(-62 * c), axis: (x: 0, y: 1, z: 0), anchor: UnitPoint(x: 0.5, y: 0.37), perspective: 0.55).scaleEffect(1 - 0.16 * abs(c), anchor: UnitPoint(x: 0.5, y: 0.37)).offset(x: lado * (0.68 * c + 0.27 * (d - c))).zIndex(-abs(d)).onTapGesture { tocou(i) }
            .accessibilityElement().accessibilityLabel("\(l[i].t), \(l[i].a)").accessibilityAddTraits(.isButton).accessibilityHidden(abs(d) > 2)
    }
}
/// O Cover Flow: passa com o dedo, com a roda ou tocando numa capa do lado.
struct Flow: View {
    let l: [Album]; @Binding var foco: Int; let lado: CGFloat; var fundo = Color.black; let abre: (Int) -> Void
    @State private var p = 0.0
    @State private var de: Double?
    var body: some View {
        Prateleira(p: p, l: l, lado: lado, fundo: fundo) { i in if i == foco { abre(i) } else { foco = i } }
            .frame(maxWidth: .infinity).frame(height: lado * 1.36).contentShape(Rectangle()).clipped()
            .gesture(Arrasto(pode: { _, v in abs(v.x) > abs(v.y) && l.count > 1 }, anda: { d in
                let a = de ?? p; if de == nil { de = a }; p = min(Double(l.count - 1) + 0.3, max(-0.3, a - d.x / (lado * 0.7))); let n = min(l.count - 1, max(0, Int(p.rounded()))); if n != foco { foco = n; UISelectionFeedbackGenerator().selectionChanged() }
            }, solta: { f in
                de = nil; let n = min(l.count - 1, max(0, Int((p - min(6, max(-6, (f?.1.x ?? 0) * 0.16 / (lado * 0.7)))).rounded()))); foco = n; withAnimation(.spring(duration: 0.55, bounce: 0)) { p = Double(n) }
            }))
            .onAppear { p = Double(foco) }.onChange(of: foco) { _, n in if de == nil { withAnimation(.spring(duration: 0.34, bounce: 0)) { p = Double(n) } } }
            .onChange(of: l.count) { foco = min(foco, max(0, l.count - 1)); p = Double(foco) }
    }
}
/// O iPhone de lado: as capas na tela inteira. Tocar na do meio vira ela, com as músicas atrás.
struct FlowDeitado: View {
    let l: [Album]; @Binding var foco: Int
    @State private var virou = false
    var body: some View {
        GeometryReader { g in
            let H = g.size.height, lado = H * 0.6, o = l.indices.contains(foco) ? l[foco] : nil
            ZStack {
                Color.black
                VStack(spacing: 0) {
                    Flow(l: l, foco: $foco, lado: lado) { _ in withAnimation(.easeInOut(duration: 0.45)) { virou = true } }.padding(.top, H * 0.09)
                    if let o { VStack(spacing: 2) { Text(o.t).font(.custom("HelveticaNeue-Bold", fixedSize: 17)); Text(o.a).font(.custom("HelveticaNeue", fixedSize: 15)).foregroundStyle(.white.opacity(0.6)) }.lineLimit(1).offset(y: -lado * 0.2) }; Spacer(minLength: 0)
                }.opacity(virou ? 0.25 : 1).allowsHitTesting(!virou)
                if let o { atras(o, H).rotation3DEffect(.degrees(virou ? 0 : 180), axis: (x: 0, y: 1, z: 0), perspective: 0.5).opacity(virou ? 1 : 0).scaleEffect(virou ? 1 : 0.7).allowsHitTesting(virou) }
            }.contentShape(Rectangle()).onTapGesture { if virou { withAnimation(.easeInOut(duration: 0.4)) { virou = false } } }
        }.ignoresSafeArea().foregroundStyle(.white).persistentSystemOverlays(.hidden).statusBarHidden().onChange(of: foco) { virou = false }
    }
    private func atras(_ o: Album, _ H: CGFloat) -> some View {
        let q = Acervo.eu.m(o.l), agora = Tocador.eu.atual
        return VStack(spacing: 0) {
            HStack(spacing: 10) { FotoFlow(c: o.c, lado: 40); VStack(alignment: .leading, spacing: 1) { Text(o.t).font(.custom("HelveticaNeue-Bold", fixedSize: 15)); Text(o.a).font(.custom("HelveticaNeue", fixedSize: 13)).opacity(0.65) }.lineLimit(1); Spacer(minLength: 0) }.padding(8).background(LinearGradient(colors: [Color(white: 0.99), Color(white: 0.78)], startPoint: .top, endPoint: .bottom))
            ScrollView { LazyVStack(spacing: 0) { ForEach(Array(q.enumerated()), id: \.element.id) { i, x in
                Button { Tocador.eu.toca(q, i, de: o.t) } label: { HStack(spacing: 10) { Text("\(i + 1)").foregroundStyle(agora == x ? .white : .gray).frame(width: 24, alignment: .trailing); Text(x.t).lineLimit(1); Spacer(minLength: 6); Text(relogio(x.s)).foregroundStyle(agora == x ? .white : .gray).monospacedDigit() }.font(.custom("HelveticaNeue-Bold", fixedSize: 14)).foregroundStyle(agora == x ? .white : .black).padding(.horizontal, 10).frame(height: 38).background { if agora == x { Azul() } else { Color(white: i % 2 == 0 ? 1 : 0.95) } } }.buttonStyle(.plain)
            } } }.scrollIndicators(.visible)
        }.foregroundStyle(.black).background(.white).frame(width: H * 1.05, height: H * 0.84).clipShape(RoundedRectangle(cornerRadius: 4))
    }
}
/// O azul de quem está escolhido no iPod.
struct Azul: View { var body: some View { LinearGradient(stops: [.init(color: Color(hex: "#5cb3ee"), location: 0), .init(color: Color(hex: "#2f86d8"), location: 0.5), .init(color: Color(hex: "#2273c8"), location: 0.51), .init(color: Color(hex: "#2e82d4"), location: 1)], startPoint: .top, endPoint: .bottom) } }
