import SwiftUI

/// Arrumar uma playlist no visual antigo: o menos vermelho tira, os três riscos mudam de lugar. Desenhado aqui, sem depender do modo de editar do iOS.
struct EditaPlaylist<T: View>: View {
    let l: [Musica], muda: ([String]) -> Void
    @ViewBuilder let alto: () -> T
    /// Onde a lista está. Fora do que se observa, pra rolar não redesenhar tudo.
    private final class Guia { var rola: CGFloat = 0, fim: CGFloat = 0, rola0: CGFloat = 0, dedo: CGFloat = 0, dedo0: CGFloat = 0, base: CGFloat = 800 }
    private struct Medida: Equatable { let rola, fim: CGFloat }
    @State private var guia = Guia()
    @State private var pos = ScrollPosition(edge: .top)
    @State private var pega: Int?
    @State private var anda: CGFloat = 0
    @State private var aberta: String?
    private let h: CGFloat = 48
    private var alvo: Int { pega.map { min(l.count - 1, max(0, $0 + Int((anda / h).rounded()))) } ?? 0 }
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                alto()
                LazyVStack(spacing: 0) {
                    ForEach(Array(l.enumerated()), id: \.element.id) { i, x in
                        linha(x).opacity(pega == i ? 0 : 1).offset(y: desvio(i)).animation(pega == nil ? nil : .easeOut(duration: 0.18), value: alvo)
                            .accessibilityElement(children: .combine).accessibilityAction(named: Text(tr("Remove", "Tirar"))) { tira(x.id) }
                            .accessibilityAction(named: Text(tr("Move up", "Subir"))) { poe(i, i - 1) }.accessibilityAction(named: Text(tr("Move down", "Descer"))) { poe(i, i + 1) }
                    }
                }
                .overlay(alignment: .top) { if let p = pega, p < l.count { linha(l[p]).background(Color.papel).compositingGroup().shadow(color: .black.opacity(0.28), radius: 5, y: 1).offset(y: CGFloat(p) * h + anda).allowsHitTesting(false) } }
                .overlay(alignment: .trailing) { if aberta == nil { Color.clear.frame(width: 56).contentShape(Rectangle()).gesture(Puxa { e, aqui, tela in puxou(e, aqui, tela) }).accessibilityHidden(true) } }
            }.padding(.bottom, 24)
        }
        .scrollPosition($pos).scrollDisabled(pega != nil)
        .onScrollGeometryChange(for: Medida.self) { g in Medida(rola: g.contentOffset.y + g.contentInsets.top, fim: max(0, g.contentSize.height + g.contentInsets.top + g.contentInsets.bottom - g.containerSize.height)) } action: { _, m in guia.rola = m.rola; guia.fim = m.fim; if pega != nil { mede() } }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { guia.base = $0 }
        .task(id: pega) {
            // perto da ponta da tela, a lista anda sozinha
            while pega != nil, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16)); let g = guia, cima = 150 - g.dedo, baixo = g.dedo - (g.base - 160)
                let v: CGFloat = cima > 0 ? -min(12, cima / 7) : baixo > 0 ? min(12, baixo / 7) : 0; if v == 0 || pega == nil { continue }
                let n = min(g.fim, max(0, g.rola + v)); if abs(n - g.rola) > 0.3 { pos.scrollTo(y: n) }
            }
        }
    }
    private func desvio(_ i: Int) -> CGFloat { guard let p = pega, i != p else { return 0 }; let a = alvo; return i > p && i <= a ? -h : i < p && i >= a ? h : 0 }
    private func mede() { anda = guia.dedo - guia.dedo0 + guia.rola - guia.rola0 }
    private func puxou(_ e: UIGestureRecognizer.State, _ aqui: CGFloat, _ tela: CGFloat) {
        guia.dedo = tela
        switch e {
        case .began: let i = Int(aqui / h); if !l.indices.contains(i) { return }; guia.dedo0 = tela; guia.rola0 = guia.rola; anda = 0; pega = i; UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .changed: if pega != nil { mede() }
        case .ended: guard let p = pega else { return }; let a = alvo; pega = nil; anda = 0; poe(p, a)
        default: pega = nil; anda = 0
        }
    }
    private func poe(_ de: Int, _ pra: Int) { if de == pra || !l.indices.contains(de) || !l.indices.contains(pra) { return }; var n = l.map(\.id); n.insert(n.remove(at: de), at: pra); muda(n) }
    private func tira(_ id: String) { withAnimation(.easeOut(duration: 0.25)) { aberta = nil; muda(l.map(\.id).filter { $0 != id }) } }
    private func linha(_ x: Musica) -> some View {
        let abriu = aberta == x.id
        return HStack(spacing: 0) {
            Button { withAnimation(.easeOut(duration: 0.22)) { aberta = abriu ? nil : x.id } } label: { Circle().fill(Color(red: 1, green: 0.23, blue: 0.19)).frame(width: 22, height: 22).overlay { Rectangle().fill(Color(white: 1)).frame(width: 11, height: 1.6) }.rotationEffect(.degrees(abriu ? 90 : 0)).frame(width: 52, height: h).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(tr("Remove", "Tirar"))
            Capa(c: x.c, lado: 40, raio: 0)
            VStack(alignment: .leading, spacing: 2) { Text(x.t).font(.geist(15)); Text(x.a).font(.geist(11.5)).opacity(0.58) }.lineLimit(1).padding(.leading, 8)
            Spacer(minLength: 8)
            VStack(spacing: 3.5) { ForEach(0..<3, id: \.self) { _ in Rectangle().fill(.tinto.opacity(0.3)).frame(width: 22, height: 1.2) } }.padding(.trailing, margem)
        }.frame(height: h).offset(x: abriu ? -78 : 0)
            .overlay(alignment: .trailing) { if abriu { Button { tira(x.id) } label: { Text(tr("Delete", "Tirar")).font(.geist(17)).foregroundStyle(Color(white: 1)).frame(width: 78, height: h).background(Color(red: 1, green: 0.23, blue: 0.19)).contentShape(Rectangle()) }.buttonStyle(.plain).transition(.move(edge: .trailing)) } }
            .overlay(alignment: .bottom) { Traco(recuo: 52) }.clipped().contentShape(Rectangle())
            .onTapGesture { if aberta != nil { withAnimation(.easeOut(duration: 0.22)) { aberta = nil } } }
    }
}
/// Pega na hora em que o dedo encosta nos riscos, antes de a lista começar a rolar.
private struct Puxa: UIGestureRecognizerRepresentable {
    /// O momento, a altura dentro da lista e a altura na tela.
    let f: @MainActor (UIGestureRecognizer.State, CGFloat, CGFloat) -> Void
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let g = UILongPressGestureRecognizer(); g.minimumPressDuration = 0.04; return g }
    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) { f(g.state, context.converter.localLocation.y, g.location(in: nil).y) }
}
