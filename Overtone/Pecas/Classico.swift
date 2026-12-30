import SwiftUI

// As peças do visual antigo que o app inteiro usa: o papel branco ou preto, os botões de contorno, o alto das páginas e as listas dos Ajustes.

extension Color {
    /// O fundo da página: branco, ou preto pra quem escolheu a tela preta.
    static var papel: Color { Epoca.claro ? Color(white: 1) : Color(white: 0) }
    /// O fundo das listas em grupos, com as linhas por cima.
    static var mesa: Color { Epoca.claro ? Color(red: 0.796, green: 0.82, blue: 0.85) : Color(white: 0.1) }
    /// Um aviso que precisa ser lido, no claro e no escuro.
    static var alerta: Color { Epoca.claro ? Color(red: 0.78, green: 0.25, blue: 0.08) : Color(red: 1, green: 0.79, blue: 0.66) }
    /// As barras de cima e de baixo, um tom acima da página.
    /// O quadradinho de uma capa que ainda não chegou.
    static var vaga: Color { Epoca.claro ? Color(red: 0.91, green: 0.91, blue: 0.93) : Color(white: 0.16) }
    static var linhaLista: Color { !Epoca.on ? .tinto.opacity(0.09) : Epoca.claro ? Color(white: 0.975) : Color(white: 0.17) }
}

/// Onde a placa vai: um botão, um botão redondo ou um cartão.
enum Placa { case botao, redondo, cartao(CGFloat) }
private struct Placado: ViewModifier {
    let op: Double, p: Placa
    func body(content: Content) -> some View { if Epoca.on { antigo(content) } else { novo(content) } }
    @ViewBuilder private func novo(_ c: Content) -> some View {
        switch p {
        case .botao: c.background(.tinto.opacity(op), in: .capsule)
        case .redondo: c.background(.tinto.opacity(op), in: .circle)
        case .cartao(let r): c.background(.tinto.opacity(op), in: RoundedRectangle(cornerRadius: r, style: .continuous))
        }
    }
    @ViewBuilder private func antigo(_ c: Content) -> some View {
        let f = RoundedRectangle(cornerRadius: 5)
        switch p {
        case .botao: if op > 0 { c.relevo(op >= 0.5) } else { c }
        case .redondo: if op >= 0.5 { c.background(Color.rosa, in: .circle) } else { c.foregroundStyle(Color.rosa) }
        case .cartao: if op >= 0.5 { c.background(Color.rosa, in: f) } else { c.background(.tinto.opacity(op > 0 ? (Epoca.claro ? 0.05 : 0.1) : 0), in: f) }
        }
    }
}
extension View {
    /// O fundo de um botão ou cartão: vidro no visual de sempre, contorno ou cor cheia no antigo.
    func placa(_ op: Double, _ p: Placa) -> some View { modifier(Placado(op: op, p: p)) }
    /// Sombra só no visual de sempre: o antigo era plano.
    @ViewBuilder func sombra(_ op: Double, _ raio: CGFloat, _ y: CGFloat) -> some View { if Epoca.on { self } else { shadow(color: .black.opacity(op), radius: raio, y: y) } }
}

/// O alto de toda página do antigo: a arte à esquerda, os nomes do lado e os botões embaixo, com um fio fechando.
struct AltoAntigo<A: View, T: View, B: View>: View {
    @ViewBuilder let arte: () -> A
    @ViewBuilder let nomes: () -> T
    @ViewBuilder let botoes: () -> B
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) { arte(); VStack(alignment: .leading, spacing: 3) { nomes() }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
            botoes()
        }.padding(.horizontal, margem).padding(.vertical, 14).background(FundoAlto()).overlay(alignment: .bottom) { Color(white: Epoca.claro ? 0.72 : 0.02).frame(height: 0.7) }
    }
}
/// O cinza-claro atrás da capa, no alto de um disco ou de uma lista.
struct FundoAlto: View { var body: some View { LinearGradient(colors: Epoca.claro ? [Color(white: 0.985), Color(white: 0.895)] : [Color(white: 0.16), Color(white: 0.09)], startPoint: .top, endPoint: .bottom) } }
struct NomeAntigo: View { let t: String; var body: some View { Text(t).font(.geist(17, 550)).lineLimit(3) } }
struct SubAntigo: View { let t: String; var body: some View { if !t.isEmpty { Text(t).font(.geist(13)).foregroundStyle(Color.t2).lineLimit(2) } } }

/// Um grupo de coração ou de ícone, no lugar da capa.
struct ArteIcone: View {
    let ic: String; var lado: CGFloat = 118
    var body: some View { RoundedRectangle(cornerRadius: 2).fill(LinearGradient(colors: [Color(red: 0.45, green: 0.72, blue: 0.97), Color(red: 0.08, green: 0.34, blue: 0.78)], startPoint: .top, endPoint: .bottom)).frame(width: lado, height: lado).overlay { Ic(ic, lado * 0.42).foregroundStyle(Color(white: 1)) } }
}

/// O quadradinho colorido dos Ajustes.
struct IconeAjuste: View {
    let ic: String
    static let cores: [String: String] = ["device-mobile": "#8e8e93", "speaker-high": "#ff2d55", "vinyl-record": "#ff9500", "book-open": "#ff9500", "users": "#4cd964", "headphones": "#5856d6", "moon-stars": "#5856d6", "cloud-arrow-down": "#34aadc", "plugs-connected": "#007aff", "gear-six": "#8e8e93"]
    var body: some View { let c = Color(hex: Self.cores[ic] ?? "#8e8e93"); Ic(ic, 19).foregroundStyle(Color(white: 1)).frame(width: 29, height: 29).background { let f = RoundedRectangle(cornerRadius: 6, style: .continuous); ZStack { f.fill(c.gradient); LinearGradient(colors: [Color(white: 1).opacity(0.5), Color(white: 1).opacity(0.12)], startPoint: .top, endPoint: .bottom).frame(height: 14).frame(maxHeight: .infinity, alignment: .top).clipShape(f); f.strokeBorder(.black.opacity(0.25), lineWidth: 0.6) } } }
}

/// O que fica dentro da barra de cima, embaixo do nome.
struct NaBarra: ViewModifier { func body(content: Content) -> some View { if Epoca.on { content.background(LinearGradient(colors: Prata.claro ? [Color(white: 0.83), Color(white: 0.76)] : [Color(white: 0.17), Color(white: 0.12)], startPoint: .top, endPoint: .bottom)).overlay(alignment: .bottom) { Prata.fio.frame(height: 0.7) } } else { content } } }
/// A primeira linha das listas: misturar tudo.
struct LinhaMistura: View {
    let l: [Musica], de: String
    var body: some View { Button { Tocador.eu.mistura(l, de: de) } label: { HStack(spacing: 10) { Ic("shuffle", 17); Text(tr("Shuffle", "Misturar")).font(.geist(17)); Spacer() }.foregroundStyle(Color.rosa).frame(height: 36).contentShape(Rectangle()) }.buttonStyle(.plain) }
}
/// Uma página de ajustes: lista em grupos no antigo, formulário no visual de sempre.
struct Folha<C: View>: View { @ViewBuilder let c: () -> C; var body: some View { if Epoca.on { List { c() } } else { Form { c() } } } }

extension View {
    /// As páginas em lista. No antigo: de ponta a ponta, em grupos, sobre cinza-claro ou preto.
    @ViewBuilder func emGrupos() -> some View {
        if Epoca.on { listStyle(.insetGrouped).scrollContentBackground(.hidden).background(Listrado()) } else { scrollContentBackground(.hidden).contentMargins(.horizontal, margem, for: .scrollContent) }
    }
}

/// Um álbum na página do artista: a capa, o ano e as faixas embaixo, numeradas.
struct AlbumAberto: View {
    let o: Album
    var body: some View {
        let l = Acervo.eu.m(o.l)
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                NavigationLink(value: Rota.album(o.k)) { HStack(spacing: 14) { Capa(c: o.c, lado: 84); VStack(alignment: .leading, spacing: 3) { NomeAntigo(t: o.t).lineLimit(2); SubAntigo(t: [quanto(l), o.y > 0 ? String(o.y) : ""].filter { !$0.isEmpty }.joined(separator: ", ")) }; Spacer(minLength: 0) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.98))
                BotaoIc(ic: "play-fill", nome: tr("Play \(o.t)", "Tocar \(o.t)"), tam: 20) { Tocador.eu.toca(l, de: o.t) }.foregroundStyle(Color.rosa)
            }.padding(.vertical, 12)
            ForEach(Array(l.enumerated()), id: \.element.id) { i, x in Traco(); Linha(x: x, n: x.n > 0 ? x.n : i + 1) { Tocador.eu.toca(l, i, de: o.t) } }
        }.padding(.horizontal, margem).overlay(alignment: .bottom) { Rectangle().fill(Color.risco).frame(height: 0.5) }
    }
}

/// O livro de agora, no alto da estante.
struct LivroAgoraAntigo: View {
    let m: LivroMeu
    var body: some View {
        let e = Livros.eu, anda = e.ligado && e.quer && e.id == m.id
        AltoAntigo { NavigationLink(value: Rota.livro(m.id)) { CapaLivro(m, 104, raio: 2) }.buttonStyle(Toque(escala: 0.98)).accessibilityLabel(m.t) } nomes: {
            NomeAntigo(t: m.t); if !m.a.isEmpty { Text(m.a).font(.geist(15)).foregroundStyle(Color.rosa).lineLimit(1) }
            SubAntigo(t: m.ouvidas > 0 ? m.nomeCap : horas(m.falta))
            if m.ouvidas > 0 { VStack(alignment: .leading, spacing: 6) { FioRosa(v: m.feito); SubAntigo(t: m.feito >= 1 ? tr("Finished", "Terminado") : tr("\(horas(m.falta)) left", "faltam \(horas(m.falta))")) }.padding(.top, 14) }
        } botoes: {
            HStack(spacing: 10) { Contorno(ic: anda ? "pause-fill" : "play-fill", t: anda ? tr("Pause", "Pausar") : m.ouvidas > 0 ? tr("Continue", "Continuar") : tr("Listen", "Ouvir"), cheio: true) { anda ? e.pausa(true) : e.continua(m.id) }; Contorno(ic: "list", t: tr("Chapters", "Capítulos")) { Caminho.eu.vai(.livro(m.id)) } }
        }
    }
}
struct FioRosa: View { let v: Double; var body: some View { GeometryReader { g in ZStack(alignment: .leading) { Rectangle().fill(.tinto.opacity(0.16)); Rectangle().fill(Color.rosa).frame(width: g.size.width * min(1, max(0, v))) } }.frame(height: 2) } }

/// O equalizador do antigo: o painel com as cinco faixas e, embaixo, a lista de ajustes prontos com o risquinho no escolhido.
struct EqAntigo: View {
    var body: some View {
        let e = Equaliza.eu
        List { Group {
            Section { Toggle(isOn: Binding(get: { e.liga }, set: { e.liga = $0 })) { Text(tr("Equalizer", "Equalizador")).font(.geist(17)) }.tint(.green) } footer: { Text(tr("Off, the sound isn't touched. Dolby Atmos songs play as they are.", "Desligado, o som não é tocado. As músicas em Dolby Atmos tocam como são.")).font(.geist(13)).foregroundStyle(Color.t2) }
            Section { HStack(spacing: 0) { ForEach(0..<5, id: \.self) { k in FaixaAntiga(v: e.g[k], nome: Equaliza.hz[k]) { v in e.g[k] = v; if !e.liga { e.liga = true } } } }.padding(.vertical, 8).opacity(e.liga ? 1 : 0.45) }
            Section { ForEach(Equaliza.prontos, id: \.0) { n, v in let on = e.liga && e.g == v
                Button { e.g = v; if !e.liga { e.liga = true } } label: { HStack { Text(n).font(.geist(17)).foregroundStyle(Color.tinto); Spacer(); if on { Image(systemName: "checkmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.rosa) } }.contentShape(Rectangle()) }.accessibilityAddTraits(on ? .isSelected : []) }
            } header: { TituloGrupo(t: tr("Presets", "Prontos")) }
        }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }.emGrupos().navigationTitle(tr("Equalizer", "Equalizador")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
    }
}
struct TituloGrupo: View { let t: String; var body: some View { if Epoca.on { Text(t).font(.geist(16, 700)).foregroundStyle(Prata.claro ? Color(red: 0.3, green: 0.34, blue: 0.42) : Color(white: 0.75)).shadow(color: Prata.luz, radius: 0, y: Prata.claro ? 1 : -1).textCase(nil) } else { Text(t).font(.geist(15, 600)).foregroundStyle(.tinto.opacity(0.85)).textCase(nil) } } }
private struct FaixaAntiga: View {
    let v: Double, nome: String, muda: (Double) -> Void
    @State private var de: Double?
    var body: some View {
        VStack(spacing: 8) {
            Text(v == 0 ? "0" : (v > 0 ? "+" : "−") + abs(v).formatted(.number.precision(.fractionLength(0...1)))).font(.geist(13)).monospacedDigit().foregroundStyle(v == 0 ? Color.t2 : Color.rosa)
            GeometryReader { g in trilho(g.size.width, g.size.height) }.frame(height: 176)
            Text(nome).font(.geist(12)).foregroundStyle(Color.t2)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel(nome + " Hz").accessibilityValue("\(v) dB").accessibilityAdjustableAction { d in muda(min(10, max(-10, v + (d == .increment ? 1 : -1)))) }
    }
    private func trilho(_ w: CGFloat, _ h: CGFloat) -> some View {
        let r: CGFloat = 14, util = h - r * 2, y = r + util * (1 - (v + 10) / 20), meio = h / 2
        return ZStack {
            ForEach(0..<5, id: \.self) { i in Rectangle().fill(.tinto.opacity(i == 2 ? 0.3 : 0.12)).frame(width: i == 2 ? 26 : 16, height: 1).position(x: w / 2, y: r + util * CGFloat(i) / 4) }
            Rectangle().fill(.tinto.opacity(0.22)).frame(width: 2, height: util).position(x: w / 2, y: meio)
            Rectangle().fill(Color.rosa).frame(width: 2, height: abs(meio - y)).position(x: w / 2, y: (meio + y) / 2)
            Circle().fill(Color(white: 1)).overlay(Circle().strokeBorder(.black.opacity(0.1), lineWidth: 0.5)).shadow(color: .black.opacity(0.28), radius: 3, y: 2).frame(width: 28, height: 28).position(x: w / 2, y: y)
        }.contentShape(Rectangle())
            .highPriorityGesture(DragGesture(minimumDistance: 3).onChanged { d in let i = de ?? v; de = i; let n = ((i - d.translation.height / util * 20) * 2).rounded() / 2, k = min(10, max(-10, n)); if k != v { if k == 0 { UISelectionFeedbackGenerator().selectionChanged() }; muda(k) } }.onEnded { _ in de = nil })
            .onTapGesture(count: 2) { muda(0) }
    }
}
