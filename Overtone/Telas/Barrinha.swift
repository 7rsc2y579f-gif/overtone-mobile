import SwiftUI

/// A cor de cada aba. Quem manda é a página que está aberta nela; a barra de baixo acompanha.
@MainActor @Observable final class Cores {
    static let eu = Cores()
    private(set) var tom: [Aba: Tom] = [:]
    func poe(_ a: Aba, _ t: Tom) { if tom[a] != t { tom[a] = t } }
}
extension EnvironmentValues { @Entry var aba = Aba.inicio }

/// A página inteira na cor de uma capa, do alto até a barra.
struct NaCor: ViewModifier {
    let c: String; var fixo: Tom? = nil; var pinta = false; var faixa = true; var lista = false
    @Environment(\.aba) private var aba
    @State private var tom: Tom?
    @State private var visto = false
    @ViewBuilder func body(content: Content) -> some View { if Epoca.on { content.modifier(NaCapa(c: c, pinta: pinta, faixa: faixa, lista: lista)) } else { nova(content) } }
    private func nova(_ content: Content) -> some View {
        let t = fixo ?? tom ?? Capas.eu.tomJa(c)
        return content.background { LinearGradient(stops: [.init(color: t.alto, location: 0), .init(color: t.fundo, location: 0.55), .init(color: t.baixo, location: 1)], startPoint: .top, endPoint: .bottom).ignoresSafeArea().animation(.easeOut(duration: 0.5), value: t) }
            .onAppear { visto = true; Cores.eu.poe(aba, t) }.onDisappear { visto = false }
            .onChange(of: fixo) { _, n in if visto, let n { Cores.eu.poe(aba, n) } }
            .task(id: c) { if fixo == nil { tom = await Capas.eu.tom(c); if visto, let tom { Cores.eu.poe(aba, tom) } } }
    }
}
extension View {
    func naCor(_ c: String, _ fixo: Tom? = nil, pinta: Bool = false, faixa: Bool = true, lista: Bool = false) -> some View { modifier(NaCor(c: c, fixo: fixo, pinta: pinta, faixa: faixa, lista: lista)) }
    /// A cor da música que está tocando, ou da última que tocou.
    func naCorDeAgora() -> some View { naCor(Tocador.eu.atual?.c ?? Acervo.eu.recentes.first.flatMap { Acervo.eu.porId[$0]?.c } ?? "") }
}

/// O alto das abas: o nome grande e os botões da página.
struct Titulo<B: View>: View {
    let t: String; var fio = true; @ViewBuilder let botoes: () -> B
    var body: some View { if Epoca.on { antigo } else { novo } }
    private var antigo: some View { ZStack { Text(t).font(.geist(17, 600)).accessibilityAddTraits(.isHeader); HStack(spacing: 0) { Spacer(); botoes() }.foregroundStyle(Color.tinta) }.frame(maxWidth: .infinity).frame(height: 44).padding(.horizontal, margem - 11).background { Color.barraAlta.ignoresSafeArea(edges: .top) }.overlay(alignment: .bottom) { if fio { Rectangle().fill(.tinto.opacity(0.2)).frame(height: 0.5) } }.navigationTitle(t) }
    private var novo: some View { HStack(spacing: 4) { Text(t).font(.geist(30, 700)).tracking(-0.7).lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader); Spacer(minLength: 8); botoes() }.frame(height: 44).padding(.leading, margem).padding(.trailing, margem - 11).padding(.top, 4) }
}
extension Titulo where B == EmptyView { init(t: String, fio: Bool = true) { self.init(t: t, fio: fio) { EmptyView() } } }

/// A barra colada embaixo: o que está tocando e as abas.
struct Pe: View {
    var body: some View {
        let c = Caminho.eu, x = Tocador.eu.atual, t = Cores.eu.tom[c.aba] ?? Tom()
        VStack(spacing: 0) {
            if let m = Livros.eu.atual { Fio(v: m.feito); LivroTocado(m: m) } else if let x { if Epoca.on { TocadaAntiga(x: x) } else { AndaFina(); Tocada(x: x) } } else if Epoca.on { Color.risco.frame(height: 0.5) }
            if Epoca.on { HStack(spacing: 0) { aba(.inicio, "", tr("For You", "Pra você")); aba(.novo, "", tr("New", "Novo")); aba(.radio, "", tr("Radio", "Rádio")); aba(.amigos, "", tr("Friends", "Amigos")); aba(.biblioteca, "", tr("My Music", "Minha música")) }.padding(.top, 3).padding(.bottom, bordasJa.bottom > 0 ? -23 : 0) } else { HStack(spacing: 0) {
                aba(.inicio, "house", tr("Home", "Início")); aba(.novo, "squares-four", tr("New", "Novo")); aba(.radio, "radio", tr("Radio", "Rádio")); aba(.biblioteca, "vinyl-record", tr("Library", "Biblioteca")); aba(.busca, "magnifying-glass", tr("Search", "Buscar"))
            }.padding(.top, 5).padding(.horizontal, 6).padding(.bottom, -8) }
        }.background { Group { if Epoca.on { VidroAntigo() } else { t.baixo } }.ignoresSafeArea(edges: .bottom).animation(.easeOut(duration: 0.5), value: t) }
    }
    private func aba(_ a: Aba, _ i: String, _ n: String) -> some View {
        let c = Caminho.eu, on = c.aba == a || Epoca.on && c.aba == .busca && c.antes == a
        return Button { if c.aba == a { c.pilhas[a] = [] } else { c.aba = a } } label: { VStack(spacing: 3) { if Epoca.on { FormaAba(a: a, on: on) } else { Ic(on && i != "magnifying-glass" ? i + "-fill" : i, 24) }; Text(n).font(.geist(Epoca.on ? 10 : 10.5, Epoca.on ? 400 : on ? 600 : 500)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(on ? Color.tinta : .tinto.opacity(0.55)).frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle()) }
            .buttonStyle(Toque(escala: 0.92)).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : [])
    }
}
/// O tempo da música, num fio.
private struct AndaFina: View { var body: some View { let r = Relogio.eu; GeometryReader { g in ZStack(alignment: .leading) { Color.tinto.opacity(0.14); Color.tinta.opacity(0.85).frame(width: g.size.width * min(1, max(0, r.seg / max(1, r.dur)))) } }.frame(height: 2).accessibilityHidden(true) } }

private struct Tocada: View {
    let x: Musica
    @State private var sobe: CGFloat = 0
    var body: some View {
        let t = Tocador.eu, pc = Ligados.eu.pc
        HStack(spacing: 4) {
            Button { Caminho.eu.aberto = true } label: {
                HStack(spacing: 12) {
                    Capa(c: x.c, lado: 40, raio: 6).offset(y: sobe).zIndex(1)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(x.t.isEmpty ? " " : x.t).font(.geist(15, 600)).lineLimit(1)
                        if let d = t.longe { HStack(spacing: 4) { Ic(d.tipo == "iphone" ? "device-mobile" : "monitor", 12); Text(d.titulo).lineLimit(1) }.font(.geist(13, 500)).foregroundStyle(.tinto.opacity(0.75)) }
                        else if let j = Amigos.eu.junto { HStack(spacing: 4) { Ic("headphones", 12); Text(tr("With \(Amigos.eu.chama(j))", "Com \(Amigos.eu.chama(j))")).lineLimit(1) }.font(.geist(13, 500)).foregroundStyle(.tinto.opacity(0.75)) }
                        else { Text(Sintonia.eu.nome(t.de) ?? x.a).font(.geist(13)).foregroundStyle(.tinto.opacity(0.62)).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint(tr("Opens the player", "Abre a tela de tocar"))
            BotaoIc(ic: t.anda ? "pause-fill" : "play-fill", nome: t.anda ? tr("Pause", "Pausar") : tr("Play", "Tocar"), tam: 25, area: 44) { t.alterna() }
            BotaoIc(ic: "skip-forward-fill", nome: tr("Next", "Próxima"), tam: 22, area: 44) { t.proxima() }
        }.padding(.leading, margem).padding(.trailing, margem - 11).padding(.vertical, 6).contentShape(Rectangle())
        .segura { if Amigos.eu.junto != nil { Button(role: .destructive) { Amigos.eu.sai() } label: { Label { Text(tr("Stop listening together", "Parar de ouvir junto")) } icon: { Image("x") } } }; MenuMusica(x: x) }
        // puxar a capa pra cima joga a música pro PC; um puxão curto abre a tela de tocar
        .simultaneousGesture(DragGesture(minimumDistance: 14).onChanged { e in if e.translation.height < 0, abs(e.translation.height) > abs(e.translation.width) { sobe = max(-90, e.translation.height * 0.8) } }.onEnded { e in
            let longe = e.translation.height < -120 && abs(e.translation.height) > abs(e.translation.width); withAnimation(.spring(duration: 0.35)) { sobe = 0 }
            if longe, let pc, t.longe == nil { Task { await Ligados.eu.joga(pc) } } else if e.translation.height < -24, abs(e.translation.height) > abs(e.translation.width) { Caminho.eu.aberto = true }
        })
    }
}
