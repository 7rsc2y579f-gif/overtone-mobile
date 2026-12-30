import SwiftUI

/// Em que ponto do dial a pessoa parou.
@MainActor @Observable final class Sintonia {
    static let eu = Sintonia()
    struct Ponto: Identifiable, Equatable { let k, t: String, l: [Musica]; let x: Musica; var id: String { k } }
    private(set) var pontos: [Ponto] = []
    var n = 0
    var fora = false
    private(set) var novas: [Quero.Item] = []
    private(set) var erro = ""
    @ObservationIgnored private var feita = -1

    static func titulo(_ g: String) -> String { tr("\(g) radio", "Rádio \(g)") }
    /// O nome da rádio que toca, se for uma do dial.
    func nome(_ de: String) -> String? { !de.isEmpty && pontos.contains { Self.titulo($0.t) == de } ? de : nil }
    func monta() {
        let a = Acervo.eu, v = a.musicas.count &* 31 &+ a.recentes.count; if v == feita && !pontos.isEmpty || a.musicas.isEmpty { return }; feita = v; let era = pontos.indices.contains(n) ? pontos[n].k : ""
        var p: [Ponto] = []
        let r = a.m(a.recentes); if let x = r.first { p.append(Ponto(k: "minha", t: tr("Mine", "Minha"), l: r, x: x)) }
        for g in a.generosFortes(24) { let l = a.m(g.l).sorted { peso($0) > peso($1) }; if l.count >= 6, let x = l.first(where: { y in !p.contains { $0.x.c == y.c } }) ?? l.first { p.append(Ponto(k: g.k, t: g.t, l: l, x: x)) } }
        pontos = p; n = p.firstIndex { $0.k == era } ?? (p.count > 1 ? 1 : 0)
    }
    private func peso(_ x: Musica) -> Int { (Acervo.eu.vezes[x.id] ?? 0) * 4 + (Acervo.eu.favoritas.contains(x.id) ? 6 : 0) }
    func toca(_ p: Ponto) {
        let nome = Self.titulo(p.t); Task {
            if p.k == "minha" { let l = await Acervo.eu.parecidas(p.l.prefix(12).map(\.id), 40); Tocador.eu.toca(l.isEmpty ? p.l.shuffled() : l, de: nome); return }
            // metade do que ela mais ouve nesse gênero, metade sorteada: é rádio, não é a lista de sempre
            let fortes = Array(p.l.prefix(30).shuffled().prefix(14)), resto = p.l.dropFirst(30).shuffled().prefix(26); let l = await Acervo.eu.espalha(([p.x] + (fortes + resto).shuffled()).reduce(into: [Musica]()) { if !$0.contains($1) { $0.append($1) } }); Tocador.eu.toca(l, de: nome)
        }
    }
    func descobre(outra: Bool = false) async {
        if Casa.demo { novas = Quero.inventados(8); return }; erro = ""
        for _ in 0..<12 {
            do { let o = try await Casa.json("/descobre" + (outra ? "?outra=1" : ""), espera: 30); let l = (o["l"] as? [[String: Any]] ?? []).compactMap(Quero.Item.init); if !l.isEmpty { novas = l }; if o["andando"] as? Bool != true || !l.isEmpty && !outra { return } } catch { erro = Casa.motivo(error); return }
            try? await Task.sleep(for: .seconds(3)); if Task.isCancelled { return }
        }
    }
}

struct Radio: View {
    @State private var dedo: CGFloat = 0
    private let passo: CGFloat = 150
    var body: some View { if Epoca.on { antiga } else { nova } }
    private var antiga: some View {
        let s = Sintonia.eu
        return Group { if s.fora { Descobertas() } else { RadioAntiga() } }.comBarra { BarraAntiga(mais: s.fora ? AnyView(Button { s.fora = false } label: { Text(tr("Done", "Pronto")).font(.geist(17)).foregroundStyle(Color.rosa).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(.plain)) : nil) { NomeBarra(t: s.fora ? tr("Discover", "Descobrir") : tr("Radio", "Rádio")) } }.foregroundStyle(.tinto).naCor("").task(id: Acervo.eu.musicas.count) { s.monta() }
    }
    @ViewBuilder private var nova: some View {
        let s = Sintonia.eu, a = Acervo.eu, p = s.pontos.indices.contains(s.n) ? s.pontos[s.n] : nil
        VStack(spacing: 0) {
            Titulo(t: tr("Radio", "Rádio"), fio: false)
            Duas(a: tr("From your library", "Do seu acervo"), b: tr("Discover", "Descobertas"), segunda: Binding(get: { s.fora }, set: { s.fora = $0 })).padding(.horizontal, margem).padding(.top, 8)
            if s.fora { Descobertas() } else if a.musicas.isEmpty { Espera(); Spacer() } else if let p { dial(s, p) } else { Spacer() }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).naCor(s.fora ? s.novas.first?.capa ?? p?.x.c ?? "" : p?.x.c ?? "").task(id: a.musicas.count) { s.monta() }.toolbar(.hidden, for: .navigationBar)
    }
    private func dial(_ s: Sintonia, _ p: Sintonia.Ponto) -> some View {
        GeometryReader { g in
            let L = g.size.width, lado = min(L * 0.66, g.size.height * 0.48), k = dedo / passo, toca = Tocador.eu.de == Sintonia.titulo(p.t)
            VStack(spacing: 0) {
                Spacer(minLength: 12)
                ZStack {
                    ForEach(Array(max(0, s.n - 2)...min(s.pontos.count - 1, s.n + 2)), id: \.self) { j in
                        let d = CGFloat(j - s.n) + k, f = min(1, abs(d)); let q = s.pontos[j]
                        Capa(c: q.x.c, lado: lado, raio: 14, grande: true).overlay { Color.black.opacity(0.5 * f).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous)) }
                            .overlay { if j == s.n, !toca || !Tocador.eu.anda { Ic("play-fill", 30).offset(x: 2).frame(width: 74, height: 74).background(.black.opacity(0.42), in: .circle).opacity(Double(1 - f * 2)) } }
                            .shadow(color: .black.opacity(0.4 * (1 - f)), radius: 30, y: 18).scaleEffect(1 - 0.32 * f).offset(x: d * lado * 0.9).zIndex(Double(2 - abs(d)))
                    }
                }.frame(width: L, height: lado).contentShape(Rectangle()).onTapGesture { if toca { Tocador.eu.alterna() } else { s.toca(p) } }.accessibilityElement().accessibilityLabel(Sintonia.titulo(p.t)).accessibilityAddTraits(.isButton)
                VStack(spacing: 6) { Text(p.t).font(.geist(p.t.count > 14 ? 26 : 32, 700)).tracking(-0.9).lineLimit(1).minimumScaleFactor(0.6); let x = toca ? Tocador.eu.atual ?? p.x : p.x; Text("\(x.t), \(x.a)").font(.geist(15.5)).foregroundStyle(.tinto.opacity(0.75)).lineLimit(1) }.padding(.horizontal, 24).padding(.top, 26).id(p.k).transition(.opacity)
                Spacer(minLength: 10)
                regua(L).frame(height: 70)
                HStack { nome(s.n - 1, .leading); Spacer(); nome(s.n + 1, .trailing) }.padding(.horizontal, margem).padding(.top, 2)
                Spacer(minLength: 14)
            }.frame(width: L, height: g.size.height).contentShape(Rectangle()).gesture(puxa(s))
        }
    }
    private func puxa(_ s: Sintonia) -> some Gesture {
        DragGesture(minimumDistance: 6).onChanged { e in
            var d = e.translation.width - CGFloat(base) * passo
            // cada estação que passa pela agulha dá um toque no dedo
            while d < -passo / 2, s.n < s.pontos.count - 1 { s.n += 1; base -= 1; d += passo; UISelectionFeedbackGenerator().selectionChanged() }
            while d > passo / 2, s.n > 0 { s.n -= 1; base += 1; d -= passo; UISelectionFeedbackGenerator().selectionChanged() }
            dedo = (s.n == 0 && d > 0) || (s.n == s.pontos.count - 1 && d < 0) ? d * 0.3 : d
        }.onEnded { _ in base = 0; withAnimation(.spring(duration: 0.4, bounce: 0.15)) { dedo = 0 } }
    }
    @State private var base = 0
    private func regua(_ L: CGFloat) -> some View {
        Canvas { c, t in
            let m = t.width / 2, y = t.height / 2
            for j in -24...24 { let x = m + CGFloat(j) * 15 + dedo, g = j % 10 == 0, v = max(0, 1 - pow(abs(x - m) / (t.width * 0.52), 2)); c.fill(Path(roundedRect: CGRect(x: x - 1, y: y - (g ? 15 : 9), width: 2, height: g ? 30 : 18), cornerRadius: 1), with: .color(.tinto.opacity((g ? 0.85 : 0.36) * v))) }
            c.fill(Path(roundedRect: CGRect(x: m - 2, y: 1, width: 4, height: t.height - 2), cornerRadius: 2), with: .color(.tinto))
        }.accessibilityHidden(true)
    }
    @ViewBuilder private func nome(_ j: Int, _ lado: Alignment) -> some View {
        let s = Sintonia.eu
        if s.pontos.indices.contains(j) { Button { withAnimation(.spring(duration: 0.4)) { s.n = j }; UISelectionFeedbackGenerator().selectionChanged() } label: { Text(s.pontos[j].t).font(.geist(15, 600)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(.tinto.opacity(0.7)).frame(minWidth: 60, minHeight: 40, alignment: lado).contentShape(Rectangle()) }.buttonStyle(Toque()) } else { Color.clear.frame(width: 60, height: 40) }
    }
}
/// Duas opções lado a lado, uma acesa.
struct Duas: View {
    let a, b: String
    @Binding var segunda: Bool
    var body: some View { if Epoca.on { Segmentos(l: [(false, a), (true, b)], v: $segunda) } else { nova } }
    private var nova: some View { HStack(spacing: 0) { um(a, !segunda) { segunda = false }; um(b, segunda) { segunda = true } }.padding(3).placa(0.13, .botao).animation(.easeOut(duration: 0.2), value: segunda) }
    private func um(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.geist(14.5, 600)).lineLimit(1).foregroundStyle(on ? Color.sobre.opacity(0.85) : Color.tinta.opacity(0.75)).frame(maxWidth: .infinity).frame(height: 34).placa(on ? 0.92 : 0, .botao).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) }
}

/// Músicas que a pessoa não tem, de gente parecida com quem ela ouve: um trecho e, se gostar, vai pro Comprar depois.
private struct Descobertas: View {
    var body: some View {
        let s = Sintonia.eu
        ScrollView {
            LazyVStack(spacing: 0) {
                if s.novas.isEmpty { if s.erro.isEmpty && !Casa.demo { ProgressView(tr("Looking for songs like yours", "Procurando músicas parecidas com as suas")).padding(.top, 90) } else { Vazio(ic: "radio", t: tr("Nothing here right now", "Nada por aqui agora"), s: s.erro) } }
                ForEach(s.novas) { x in LinhaZ(x: x, sub: x.por.isEmpty ? x.a : x.a) }
                if !s.novas.isEmpty { Button { Task { await s.descobre(outra: true) } } label: { Text(tr("Bring others", "Trazer outras")).font(.geist(15.5, 600)).padding(.horizontal, 22).frame(height: 44).placa(0.14, .botao) }.buttonStyle(Toque()).padding(.vertical, 24) }
            }.padding(.horizontal, margem).padding(.top, Epoca.on ? 0 : 14)
        }.task { if s.novas.isEmpty { await s.descobre() } }.onDisappear { Quero.eu.cala() }
    }
}
