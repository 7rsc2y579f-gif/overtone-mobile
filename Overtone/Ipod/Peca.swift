import SwiftUI

/// A letra da tela do iPod.
func fi(_ t: CGFloat, _ p: String = "Bold") -> Font { .custom("HelveticaNeue" + (p.isEmpty ? "" : "-" + p), fixedSize: t) }

/// Uma tela do iPod que não é lista: relógio, cronômetro, foto, jogo. A roda e os botões falam com ela.
@MainActor protocol PecaIpod: AnyObject {
    /// A tela não apaga enquanto ela está aberta.
    var acesa: Bool { get }
    /// Não deixa sair pelo Menu.
    var prende: Bool { get }
    func gira(_ n: Int, _ v: Double)
    func centro()
    func seguraCentro()
    /// Verdadeiro quando a tela usou o botão, e o iPod não faz mais nada com ele.
    func menu() -> Bool
    func toca() -> Bool
    func lado(_ n: Int) -> Bool
    func some()
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView
}
extension PecaIpod {
    var acesa: Bool { false }
    var prende: Bool { false }
    func gira(_ n: Int, _ v: Double) {}
    func centro() {}
    func seguraCentro() {}
    func menu() -> Bool { false }
    func toca() -> Bool { false }
    func lado(_ n: Int) -> Bool { false }
    func some() {}
}

/// Um texto comprido que a roda corre.
@MainActor @Observable final class TextoIpod: PecaIpod {
    /// Em pedaços: um texto só, muito alto, o iOS não desenha.
    let partes: [String]; private(set) var y: CGFloat = 0
    @ObservationIgnored fileprivate var alto: CGFloat = 0
    @ObservationIgnored fileprivate var janela: CGFloat = 0
    init(_ t: String) {
        partes = t.split(separator: "\n", omittingEmptySubsequences: false).flatMap { l -> [String] in
            var r: [String] = [], a = ""; for p in l.split(separator: " ", omittingEmptySubsequences: false) { if a.count > 500 { r.append(a); a = "" }; a += (a.isEmpty ? "" : " ") + p }; return r + [a.isEmpty ? " " : a]
        }
    }
    func gira(_ n: Int, _ v: Double) { withAnimation(.easeOut(duration: 0.12)) { y = min(max(0, alto - janela), max(0, y + CGFloat(n) * (v > 16 ? 60 : 22))) } }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaTexto(p: self, u: u, tam: tam)) }
}
private struct VistaTexto: View {
    let p: TextoIpod, u: CGFloat, tam: CGSize
    var body: some View {
        VStack(alignment: .leading, spacing: 3 * u) { ForEach(Array(p.partes.enumerated()), id: \.offset) { Text($1) } }.font(fi(13.5 * u, "")).lineSpacing(3 * u).frame(maxWidth: .infinity, alignment: .leading).padding(12 * u).fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { p.alto = $0; p.janela = tam.height }.offset(y: -p.y).frame(width: tam.width, height: tam.height, alignment: .top).background(.white).clipped()
    }
}

/// Uma barra só: brilho e limite de volume.
@MainActor @Observable final class BarraValor: PecaIpod {
    let de: String, ate: String, diz: String; private(set) var v: Double
    @ObservationIgnored private let poe: (Double) -> Void
    init(_ v: Double, de: String, ate: String, diz: String = "", poe: @escaping (Double) -> Void) { self.v = v; self.de = de; self.ate = ate; self.diz = diz; self.poe = poe }
    func gira(_ n: Int, _ x: Double) { v = min(1, max(0.05, v + Double(n) * 0.03)); poe(v) }
    func centro() { Ipod.eu.menu() }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView {
        AnyView(VStack(spacing: 16 * u) {
            HStack(spacing: 10 * u) { Image(systemName: de).font(.system(size: 14 * u)); TrilhoIpod(v: v).frame(height: 16 * u); Image(systemName: ate).font(.system(size: 18 * u)) }
            if !diz.isEmpty { Text(diz).font(fi(12.5 * u, "")).foregroundStyle(.gray).multilineTextAlignment(.center) }
        }.padding(.horizontal, 22 * u).frame(width: tam.width, height: tam.height).background(.white))
    }
}
/// A barra azul de vidro do iPod.
struct TrilhoIpod: View {
    let v: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                LinearGradient(colors: [Color(hex: "#d2d5d9"), Color(hex: "#f6f7f8")], startPoint: .top, endPoint: .bottom).border(Color(hex: "#aeb1b6"), width: 0.8)
                LinearGradient(stops: [.init(color: Color(hex: "#8fd0f6"), location: 0), .init(color: Color(hex: "#3b93df"), location: 0.5), .init(color: Color(hex: "#2b7fd0"), location: 0.51), .init(color: Color(hex: "#4ba2e6"), location: 1)], startPoint: .top, endPoint: .bottom).frame(width: g.size.width * min(1, max(0, v)))
            }
        }
    }
}

/// O que aparece à direita do menu quando a linha não é de música: um desenho grande com reflexo.
struct PreviaIpod: View {
    let ic: String, tam: CGSize
    var body: some View {
        let l = tam.width * 0.5
        ZStack {
            LinearGradient(colors: [Color(hex: "#6e747d"), Color(hex: "#23262b"), Color(hex: "#0b0c0e")], startPoint: .top, endPoint: .bottom)
            VStack(spacing: l * 0.06) { simbolo(l); simbolo(l).scaleEffect(y: -1).opacity(0.28).mask { LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.5)) } }.offset(y: l * 0.42)
        }.frame(width: tam.width, height: tam.height).accessibilityHidden(true)
    }
    private func simbolo(_ l: CGFloat) -> some View { Image(systemName: ic).resizable().scaledToFit().fontWeight(.light).foregroundStyle(LinearGradient(colors: [.white, Color(hex: "#aab0b8")], startPoint: .top, endPoint: .bottom)).frame(width: l, height: l) }
}

/// A busca com a roda: ela escolhe a letra, o meio escreve, a seta de trás apaga e a da frente mostra tudo.
@MainActor @Observable final class BuscaIpod: PecaIpod {
    static let letras = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789").map(String.init) + ["␣", "⌫", "✓"]
    private(set) var texto = ""; private(set) var i = 0
    private(set) var achadas: [Musica] = []
    @ObservationIgnored private let abre: (String) -> Void
    init(_ abre: @escaping (String) -> Void) { self.abre = abre }
    func gira(_ n: Int, _ v: Double) { let q = Self.letras.count; i = ((i + n) % q + q) % q }
    func centro() {
        switch Self.letras[i] { case "✓": pronto(); case "⌫": apaga(); case "␣": if !texto.isEmpty { texto += " " }; default: texto += Self.letras[i]; procura() }
    }
    func lado(_ n: Int) -> Bool { if n < 0 { apaga() } else { pronto() }; return true }
    private func apaga() { if !texto.isEmpty { texto.removeLast(); procura() } }
    private func pronto() { let t = texto.trimmingCharacters(in: .whitespaces); if !t.isEmpty { abre(t) } }
    private func procura() { let t = texto.trimmingCharacters(in: .whitespaces); achadas = t.isEmpty ? [] : Array(Acervo.eu.musicas.lazy.filter { $0.t.localizedStandardContains(t) || $0.a.localizedStandardContains(t) }.prefix(5)) }
    func vista(_ u: CGFloat, _ tam: CGSize) -> AnyView { AnyView(VistaBusca(p: self, u: u, tam: tam)) }
}
private struct VistaBusca: View {
    let p: BuscaIpod, u: CGFloat, tam: CGSize
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(p.achadas) { x in VStack(alignment: .leading, spacing: 0) { Text(x.t).font(fi(14 * u)); Text(x.a).font(fi(11.5 * u, "")).foregroundStyle(.gray) }.lineLimit(1).padding(.horizontal, 11 * u).frame(height: 35 * u) }
                if p.achadas.isEmpty { Text(p.texto.isEmpty ? tr("Turn the wheel, press the center to type", "Gire a roda e aperte o meio pra escrever") : tr("No results", "Nada encontrado")).font(fi(14 * u, "")).foregroundStyle(.gray).multilineTextAlignment(.center).padding(20 * u).frame(maxWidth: .infinity, maxHeight: .infinity) }
                Spacer(minLength: 0)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).clipped()
            HStack(spacing: 6 * u) { Image(systemName: "magnifyingglass").foregroundStyle(.gray); Text(p.texto.isEmpty ? " " : p.texto).lineLimit(1).truncationMode(.head); Rectangle().fill(Color(hex: "#2f86d8")).frame(width: 2, height: 16 * u); Spacer(minLength: 0) }.font(fi(15 * u)).padding(.horizontal, 10 * u).frame(height: 28 * u).background(.white, in: RoundedRectangle(cornerRadius: 6 * u)).overlay(RoundedRectangle(cornerRadius: 6 * u).strokeBorder(Color(hex: "#9a9ea5"), lineWidth: 1)).padding(6 * u).background(Color(hex: "#d3d6da"))
            HStack(spacing: 0) {
                ForEach(-5...5, id: \.self) { d in
                    let q = BuscaIpod.letras.count, l = BuscaIpod.letras[((p.i + d) % q + q) % q]
                    Text(l).font(fi((d == 0 ? 21 : 15) * u)).foregroundStyle(d == 0 ? .white : .white.opacity(1 - Double(abs(d)) * 0.14)).frame(maxWidth: .infinity, maxHeight: .infinity).background { if d == 0 { Azul() } }
                }
            }.frame(height: 34 * u).background(Color(hex: "#3a3e45"))
        }.frame(width: tam.width, height: tam.height).background(.white).accessibilityElement(children: .ignore).accessibilityLabel(p.texto + ", " + BuscaIpod.letras[p.i])
    }
}
