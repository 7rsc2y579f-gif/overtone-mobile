import SwiftUI
import UniformTypeIdentifiers

/// A capa de um livro, em pé. Sem capa, o nome dele faz as vezes.
struct CapaLivro: View {
    let c, t: String, tem: Bool, larga: CGFloat; var raio: CGFloat = 7
    @State private var i: UIImage?
    var body: some View {
        let h = Double(t.utf8.reduce(UInt32(7)) { $0 &* 31 &+ UInt32($1) } % 360) / 360
        ZStack {
            if let i { Image(uiImage: i).resizable().interpolation(.high).scaledToFill() }
            else { LinearGradient(colors: [Color(hue: h, saturation: 0.35, brightness: 0.42), Color(hue: h, saturation: 0.45, brightness: 0.22)], startPoint: .top, endPoint: .bottom).overlay(alignment: .topLeading) { Text(t).font(.system(size: larga * 0.13, weight: .semibold, design: .serif)).multilineTextAlignment(.leading).lineLimit(5).minimumScaleFactor(0.6).foregroundStyle(.white.opacity(0.92)).padding(larga * 0.1) } }
        }.frame(width: larga, height: larga * 1.5).clipShape(RoundedRectangle(cornerRadius: raio, style: .continuous)).overlay(RoundedRectangle(cornerRadius: raio, style: .continuous).strokeBorder(.white.opacity(0.1), lineWidth: 0.5))
            .task(id: c) { if tem { for q in larga > 130 ? [240, 720] : [240] { if let v = await Capas.eu.pega(c, q) { i = v } } } }.accessibilityHidden(true)
    }
}
extension CapaLivro { init(_ m: LivroMeu, _ larga: CGFloat, raio: CGFloat = Epoca.on ? 2 : 7) { self.init(c: m.arte, t: m.t, tem: m.capa, larga: larga, raio: raio) } }

/// "2 h 10 min", "18 min".
func horas(_ s: Double) -> String { let m = max(1, Int(s / 60)); return m < 60 ? "\(m) min" : tr("\(m / 60) hr \(m % 60) min", "\(m / 60) h \(m % 60) min") }
/// Uma linha fina de quanto já foi.
struct Fio: View { let v: Double; var body: some View { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.tinto.opacity(0.18)); Capsule().fill(.tinto.opacity(0.85)).frame(width: max(3, g.size.width * min(1, max(0, v)))) } }.frame(height: 3).accessibilityHidden(true) } }

// MARK: a estante
struct PaginaLivros: View {
    @State private var escolhe = false
    var body: some View {
        let e = Livros.eu, l = e.l, resto = Array(l.dropFirst()), casa = Servidor.eu.fora, fora = e.prontos.filter { p in !l.contains { $0.som == p.id } }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Epoca.on ? 0 : 16) {
                if let n = e.lendo { HStack(spacing: 14) { ProgressView(); Text(n.t > 0 ? tr("Reading page \(n.p) of \(n.t)", "Lendo a página \(n.p) de \(n.t)") : tr("Opening the book", "Abrindo o livro")).monospacedDigit(); Spacer(); Button(tr("Cancel", "Cancelar")) { e.deixaDeLer() }.font(.geist(15, 600)) }.font(.geist(15)).padding(.horizontal, margem).frame(height: 44) }
                if l.isEmpty, fora.isEmpty, casa.isEmpty { vazio } else {
                    if let m = l.first { if Epoca.on { LivroAgoraAntigo(m: m) } else { Agora(m: m) } }
                    if !resto.isEmpty { cab(tr("On your shelf", "Na sua estante")); grade(resto) }
                    if !fora.isEmpty { cab(tr("Already recorded", "Já gravados"))
                        if Epoca.on { ForEach(fora) { p in Button { if let i = e.pega(p) { Caminho.eu.vai(.livro(i)) } } label: { LinhaLivro(c: p.arte, t: p.t, tem: p.capa, s: horas(p.dur)) }.buttonStyle(.plain) } } else { Tres { ForEach(fora) { p in Button { if let i = e.pega(p) { Caminho.eu.vai(.livro(i)) } } label: { rotulo(CapaLivro(c: p.arte, t: p.t, tem: p.capa, larga: Tres<EmptyView>.larga), p.t, horas(p.dur)) }.buttonStyle(Toque(escala: 0.97)) } } } }
                    if !casa.isEmpty { cab(tr("On your server", "No seu servidor"), .livrosServidor); if Epoca.on { ForEach(casa.prefix(6)) { LivroDaCasa(x: $0) } } else { Tres { ForEach(casa.prefix(6)) { LivroDaCasa(x: $0) } } }
                        if casa.count > 6, Epoca.on { AcaoRosa(t: tr("See All \(casa.count)", "Ver os \(casa.count)"), seta: true) { Caminho.eu.vai(.livrosServidor) } } else if casa.count > 6 { NavigationLink(value: Rota.livrosServidor) { Text(tr("See all \(casa.count)", "Ver os \(casa.count)")).font(.geist(15, 600)).frame(maxWidth: .infinity).frame(height: 46).placa(0.1, .cartao(12)) }.buttonStyle(Toque(escala: 0.98)).padding(.horizontal, margem) } }
                }
            }.padding(.top, Epoca.on ? 0 : 8).padding(.bottom, 24)
        }.navigationTitle("Audiobooks").navigationBarTitleDisplayMode(.inline).onAppear { Espelho.eu.conta() }.naCor(l.first?.capa == true ? l.first!.arte : "", l.first?.capa == true ? nil : Tom())
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { escolhe = true } label: { Ic("plus", 22) }.tint(Color.tinta).accessibilityLabel(tr("Add a book", "Pôr um livro")) } }
        .fileImporter(isPresented: $escolhe, allowedContentTypes: [.epub, .pdf, .plainText]) { r in if case .success(let u) = r { e.le(u) } }
        .task { await e.buscaProntos(); await Servidor.eu.busca() }.refreshable { await e.buscaProntos(); await Servidor.eu.busca() }
    }
    private func cab(_ t: String, _ r: Rota? = nil) -> some View { Cabeca(t: t, r: r).padding(.top, Epoca.on ? 22 : 14).padding(.bottom, Epoca.on ? 4 : 0) }
    private var vazio: some View {
        VStack(spacing: 14) {
            Ic("headphones", 44).foregroundStyle(Color.t2); Text(tr("Turn a book into an audiobook", "Transforme um livro em audiobook")).font(.geist(20, 650)).multilineTextAlignment(.center)
            Text(tr("Open a PDF, EPUB or TXT and a narrator reads it for you, with your own free Google key.", "Abra um PDF, EPUB ou TXT e um narrador lê pra você, com a sua própria chave grátis do Google.")).font(.geist(15)).foregroundStyle(Color.t2).multilineTextAlignment(.center)
            Button { escolhe = true } label: { Text(tr("Open a book", "Abrir um livro")).font(.geist(16, 600)).foregroundStyle(Color.noCheio).padding(.horizontal, 26).frame(height: Epoca.on ? 40 : 48).placa(cheia, .botao) }.buttonStyle(Toque(escala: 0.96)).padding(.top, 8)
        }.padding(.horizontal, 36).padding(.top, 110).frame(maxWidth: .infinity)
    }
    @ViewBuilder private func grade(_ l: [LivroMeu]) -> some View {
        if Epoca.on { ForEach(l) { m in NavigationLink(value: Rota.livro(m.id)) { LinhaLivro(c: m.arte, t: m.t, tem: m.capa, s: m.ouvidas == 0 ? m.a : tr("\(horas(m.falta)) left", "faltam \(horas(m.falta))")) }.buttonStyle(.plain).segura { MenuLivro(m: m) } } } else { Tres { ForEach(l) { m in NavigationLink(value: Rota.livro(m.id)) { rotulo(CapaLivro(m, Tres<EmptyView>.larga), m.t, m.ouvidas == 0 ? m.a : tr("\(horas(m.falta)) left", "faltam \(horas(m.falta))")) }.buttonStyle(Toque(escala: 0.97)).segura { MenuLivro(m: m) } } } }
    }
    private func rotulo(_ c: CapaLivro, _ t: String, _ s: String) -> some View { VStack(alignment: .leading, spacing: 2) { c.padding(.bottom, 5); Text(t).font(.geist(14, 560)).lineLimit(1); Text(s).font(.geist(12.5)).foregroundStyle(Color.t2).lineLimit(1) }.frame(width: Tres<EmptyView>.larga, alignment: .leading) }
}
/// Um livro do servidor: um toque traz o arquivo e abre pra conferir. Outro toque desiste.
struct LivroDaCasa: View {
    let x: LivroCasa
    var body: some View {
        let s = Servidor.eu, vem = s.indo == x.id, larga = Tres<EmptyView>.larga
        Button { s.abre(x) } label: {
            if Epoca.on { LinhaLivro(c: x.arte, t: x.t, tem: !x.capa.isEmpty, s: vem ? tr("Opening", "Abrindo") : x.a.isEmpty ? Espaco.peso(x.tam) : x.a, vem: vem) } else { VStack(alignment: .leading, spacing: 2) {
                CapaLivro(c: x.arte, t: x.t, tem: !x.capa.isEmpty, larga: larga).overlay { if vem { ZStack { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.black.opacity(0.6)); if s.feito > 0, s.feito < 1 { ZStack { Circle().stroke(.tinto.opacity(0.25), lineWidth: 3); Circle().trim(from: 0, to: s.feito).stroke(.tinto, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)) }.frame(width: 36, height: 36) } else { ProgressView().tint(Color.tinta) } } } }.padding(.bottom, 5)
                Text(x.t).font(.geist(14, 560)).lineLimit(1); Text(vem ? tr("Opening", "Abrindo") : x.a.isEmpty ? Espaco.peso(x.tam) : x.a).font(.geist(12.5)).foregroundStyle(Color.t2).lineLimit(1)
            }.frame(width: larga, alignment: .leading) }
        }.buttonStyle(Toque(escala: 0.97)).accessibilityLabel("\(x.t), \(x.a)")
    }
}
/// Todos os livros do servidor, com busca.
struct PaginaServidor: View {
    @State private var q = ""
    var body: some View {
        let s = Servidor.eu, k = Servidor.liso(q), l = s.fora.filter { k.isEmpty || Servidor.liso($0.t + $0.a).contains(k) }
        ScrollView {
            if s.l.isEmpty { if s.erro.isEmpty { ProgressView().frame(maxWidth: .infinity).padding(.top, 180) } else { Vazio(ic: "wifi-high", t: tr("The server didn't answer", "O servidor não respondeu"), s: s.erro).padding(.top, 80) } }
            else if l.isEmpty { Vazio(ic: "magnifying-glass", t: q.isEmpty ? tr("They're all on your shelf", "Todos já estão na sua estante") : tr("Nothing for \u{201C}\(q)\u{201D}", "Nada com \u{201C}\(q)\u{201D}")).padding(.top, 80) }
            else { VStack(alignment: .leading, spacing: 14) { Text(tr("Tap a book to choose the voices and start listening.", "Toque num livro pra escolher as vozes e começar a ouvir.")).font(.geist(14)).foregroundStyle(Color.t2).padding(.horizontal, margem); if Epoca.on { LazyVStack(spacing: 0) { ForEach(l) { LivroDaCasa(x: $0) } } } else { Tres { ForEach(l) { LivroDaCasa(x: $0) } } } }.padding(.vertical, 8) }
        }.scrollDismissesKeyboard(.immediately).searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: tr("Title or author", "Título ou autor"))
        .navigationTitle(tr("On your server", "No seu servidor")).navigationBarTitleDisplayMode(.inline).naCorDeAgora().task { await s.busca() }.refreshable { await s.busca() }.onDisappear { if s.indo != nil, Livros.eu.novo == nil, Livros.eu.lendo == nil { s.deixa() } }
    }
}
/// Três colunas, na mesma medida das outras páginas.
struct Tres<V: View>: View {
    @ViewBuilder let c: () -> V
    @MainActor static var larga: CGFloat { let w = cenasDaqui.compactMap { ($0 as? UIWindowScene)?.screen.bounds }.first.map { min($0.width, $0.height) } ?? 390; return ((w - margem * 2 - 26) / 3).rounded(.down) }
    var body: some View { LazyVGrid(columns: Array(repeating: GridItem(.fixed(Self.larga), spacing: 13, alignment: .top), count: 3), alignment: .leading, spacing: 18) { c() }.padding(.horizontal, margem) }
}
/// O livro que está sendo ouvido, no alto da estante.
private struct Agora: View {
    let m: LivroMeu
    var body: some View {
        let e = Livros.eu, anda = e.ligado && e.quer && e.id == m.id
        HStack(alignment: .center, spacing: 18) {
            NavigationLink(value: Rota.livro(m.id)) { CapaLivro(m, 124, raio: 9).sombra(0.35, 14, 8) }.buttonStyle(Toque(escala: 0.98)).accessibilityLabel(m.t)
            VStack(alignment: .leading, spacing: 4) {
                Text(m.t).font(.geist(21, 680)).lineLimit(3); if !m.a.isEmpty { Text(m.a).font(.geist(15)).foregroundStyle(Color.t2).lineLimit(1) }
                if m.ouvidas > 0 { Text(m.nomeCap).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1).padding(.top, 6); Fio(v: m.feito).padding(.vertical, 5) }
                HStack(spacing: 12) {
                    Button { anda ? e.pausa(true) : e.continua(m.id) } label: { HStack(spacing: 7) { Ic(anda ? "pause-fill" : "play-fill", 14); Text(anda ? tr("Pause", "Pausar") : m.ouvidas > 0 ? tr("Continue", "Continuar") : tr("Listen", "Ouvir")).font(.geist(15, 600)) }.foregroundStyle(.sobre).padding(.horizontal, 16).frame(height: 38).placa(1, .botao) }.buttonStyle(Toque(escala: 0.96))
                    Text(horas(m.falta)).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1)
                }.padding(.top, 6)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, margem)
    }
}
struct MenuLivro: View {
    let m: LivroMeu; var abre = false
    var body: some View {
        let e = Livros.eu
        if !m.gr.isEmpty { Button { e.esvazia(m.id) } label: { Label { Text(tr("Free up space", "Liberar espaço")); Text(tr("Keeps the book and your place", "O livro e o seu lugar ficam")) } icon: { Image("arrow-line-down") } } }
        Button(role: .destructive) { if abre { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast() }; e.apaga(m.id) } label: { Label { Text(tr("Remove book", "Tirar o livro")) } icon: { Image("trash") } }
    }
}

/// Antes de entrar na estante, a pessoa confere o que vai ser lido.
struct Confere: View {
    @State var v: LivroAberto
    @State private var narra = (UserDefaults.standard.stringArray(forKey: "vozes") ?? []).first ?? "Achird"
    @State private var fala = (UserDefaults.standard.stringArray(forKey: "vozes") ?? []).last ?? "Algenib"
    @State private var tom = min(Narra.jeitos.count - 1, max(0, UserDefaults.standard.integer(forKey: "tom")))
    @State private var mulher = UserDefaults.standard.bool(forKey: "vozMulher")
    @State private var modelo = 0
    @State private var indo = false
    @Environment(\.dismiss) private var fecha
    var body: some View {
        let n = v.caps.filter(\.le).reduce(0) { $0 + $1.p.reduce(0) { $0 + $1.count + 1 } }
        NavigationStack {
            Form { Group {
                Section { TextField(tr("Title", "Título"), text: $v.t).font(.geist(18, 600)); TextField(tr("Author", "Autor"), text: $v.a) } footer: { Text(tr("About \(horas(Double(n) / Narra.ritmo)) of audio.", "Mais ou menos \(horas(Double(n) / Narra.ritmo)) de áudio.")) }
                Section { EscolheJeito(v: Binding(get: { tom }, set: { tom = $0; narra = Narra.jeitos[$0].2; fala = Narra.jeitos[$0].3 }), modelo: modelo); EscolheVoz(t: tr("Narrator", "Narrador"), v: $narra, modelo: modelo); EscolheVoz(t: tr("Characters", "Personagens"), v: $fala, modelo: modelo); MulherFala(v: $mulher); EscolheModelo(m: $modelo) } header: { Text(tr("Voices", "Vozes")).textCase(nil) }
                Section { ForEach($v.caps) { $c in Toggle(isOn: $c.le) { Text(c.t.isEmpty ? tr("Beginning", "Começo") : c.t).lineLimit(2); Text(c.p.first ?? "").font(.geist(13)).foregroundStyle(Color.t2).lineLimit(1) }.tint(.green) } } header: { Text(tr("What gets read", "O que vai ser lido")).textCase(nil) }
            }.listRowBackground(Color.linhaLista) }.scrollContentBackground(.hidden).textCase(nil)
            .navigationTitle(tr("New audiobook", "Novo audiobook")).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Cancel", "Cancelar")) { fecha() } }
                ToolbarItem(placement: .confirmationAction) { if indo { ProgressView() } else { Button(tr("Add", "Pôr")) { indo = true; Task { let i = await Livros.eu.cria(v, narra: narra, fala: fala, modelo: modelo, tom: tom, mulher: mulher); indo = false; if let i { fecha(); Caminho.eu.vai(.livro(i)) } } }.disabled(!v.caps.contains(where: \.le)) } }
            }
        }.modifier(FolhaNaCor()).interactiveDismissDisabled(indo)
    }
}
struct EscolheVoz: View {
    let t: String; @Binding var v: String; let modelo: Int
    var body: some View { NavigationLink { ListaVozes(t: t, v: $v, modelo: modelo) } label: { LabeledContent(t, value: Narra.nome(v)) } }
}
struct MulherFala: View {
    @Binding var v: Bool
    var body: some View { Toggle(isOn: $v) { VStack(alignment: .leading, spacing: 2) { Text(tr("Woman's voice for female characters", "Voz de mulher pras personagens")); Text(tr("Works out who is speaking. The narrator plays the men.", "Percebe sozinho quem fala. O narrador faz os homens.")).font(.geist(13.5)).foregroundStyle(Color.t2) } } }
}
struct EscolheJeito: View {
    @Binding var v: Int; let modelo: Int
    var body: some View { NavigationLink { ListaJeitos(v: $v, modelo: modelo) } label: { LabeledContent(tr("Narration", "Narração"), value: Narra.jeitos[min(max(0, v), Narra.jeitos.count - 1)].0) } }
}
private struct ListaJeitos: View {
    @Binding var v: Int; let modelo: Int
    var body: some View {
        List { Section { ForEach(0..<Narra.jeitos.count, id: \.self) { i in
            let x = Narra.jeitos[i], k = "jeito\(i)"
            HStack(spacing: 12) {
                Button { v = i } label: { HStack(spacing: 12) { Ic("check", 17).opacity(v == i ? 1 : 0); VStack(alignment: .leading, spacing: 2) { Text(x.0).font(.geist(16.5, v == i ? 600 : 450)); Text(x.1).font(.geist(13.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }; Spacer() }.padding(.vertical, 9).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(v == i ? .isSelected : [])
                BotaoIc(ic: Livros.eu.provando == k ? "pause-fill" : "play-fill", nome: tr("Hear this style", "Ouvir esse jeito"), tam: 16) { Livros.eu.prova(k, modelo) }
            }.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 8))
        } } footer: { Text(tr("The first time you hear a style uses one of the day's free requests. After that it is saved.", "A primeira vez que você ouve um jeito gasta um dos pedidos grátis do dia. Depois ele fica guardado.")) }.listRowBackground(Color.linhaLista) }
        .scrollContentBackground(.hidden).navigationTitle(tr("Narration", "Narração")).navigationBarTitleDisplayMode(.inline).onDisappear { Livros.eu.paraProva() }
    }
}
struct EscolheModelo: View { @Binding var m: Int; var body: some View { EscolheAjuste(t: tr("Model", "Modelo"), l: (0..<3).map { ($0, Narra.modelos[$0].1) }, v: $m) } }
private struct ListaVozes: View {
    let t: String; @Binding var v: String; let modelo: Int
    var body: some View {
        List { Section { ForEach(Narra.vozes, id: \.0) { k, n in
            HStack(spacing: 12) {
                Button { v = k } label: { HStack(spacing: 12) { Ic("check", 17).opacity(v == k ? 1 : 0); Text(n).font(.geist(16.5, v == k ? 600 : 400)); Spacer() }.frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(v == k ? .isSelected : [])
                BotaoIc(ic: Livros.eu.provando == k ? "pause-fill" : "play-fill", nome: tr("Hear this voice", "Ouvir essa voz"), tam: 16) { Livros.eu.prova(k, modelo) }
            }.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 8))
        } } footer: { Text(tr("The first time you hear a voice uses one of the day's free requests. After that it is saved.", "A primeira vez que você ouve uma voz gasta um dos pedidos grátis do dia. Depois ela fica guardada.")) }.listRowBackground(Color.linhaLista) }
        .scrollContentBackground(.hidden).navigationTitle(t).navigationBarTitleDisplayMode(.inline).onDisappear { Livros.eu.paraProva() }
    }
}

// MARK: a página do livro
struct PaginaLivro: View {
    let id: String
    @State private var vozes = false
    var body: some View {
        let e = Livros.eu
        if let m = e.meta(id) {
            let anda = e.ligado && e.quer && e.id == id, x = e.texto(id), agora = m.cap(m.fr)
            ScrollView {
                if Epoca.on { AltoAntigo { CapaLivro(m, 104, raio: 2) } nomes: {
                    NomeAntigo(t: m.t); if !m.a.isEmpty { Text(m.a).font(.geist(15)).foregroundStyle(Color.rosa).lineLimit(2) }
                    SubAntigo(t: m.ouvidas > 0 ? tr("\(horas(m.falta)) left", "faltam \(horas(m.falta))") : horas(m.falta)); if m.ouvidas > 0 { FioRosa(v: m.feito).padding(.top, 14) }
                } botoes: { Contorno(ic: anda ? "pause-fill" : "play-fill", t: anda ? tr("Pause", "Pausar") : m.ouvidas > 0 ? tr("Continue", "Continuar") : tr("Listen", "Ouvir"), cheio: true) { anda ? e.pausa(true) : e.continua(id) } } } else {
                VStack(spacing: 6) {
                    CapaLivro(m, 156, raio: 10).sombra(0.35, 20, 10).padding(.top, 8).padding(.bottom, 12)
                    Text(m.t).font(.geist(23, 700)).multilineTextAlignment(.center).lineLimit(3); if !m.a.isEmpty { Text(m.a).font(.geist(16)).foregroundStyle(Color.t2) }
                    if m.ouvidas > 0 { Fio(v: m.feito).frame(width: 156).padding(.top, 10); Text(tr("\(horas(m.falta)) left", "Faltam \(horas(m.falta))")).font(.geist(13.5)).foregroundStyle(Color.t2) } else { Text(horas(m.falta)).font(.geist(13.5)).foregroundStyle(Color.t2) }
                    Button { anda ? e.pausa(true) : e.continua(id) } label: { HStack(spacing: 8) { Ic(anda ? "pause-fill" : "play-fill", 16); Text(anda ? tr("Pause", "Pausar") : m.ouvidas > 0 ? tr("Continue", "Continuar") : tr("Listen", "Ouvir")).font(.geist(17, 600)) }.foregroundStyle(.sobre).frame(maxWidth: .infinity).frame(height: 50).placa(1, .botao) }.buttonStyle(Toque(escala: 0.97)).padding(.top, 14)
                }.frame(maxWidth: .infinity).padding(.horizontal, margem)
                }
                if !m.pronto { naFrente(m).padding(.top, 22) }
                if !e.aviso.isEmpty, e.id == id || e.adianta?.id == id { HStack(spacing: 10) { Text(e.aviso).font(.geist(14)).foregroundStyle(Color.alerta); Spacer(); Button(tr("Try now", "Tentar já")) { e.tentaJa() }.font(.geist(14, 600)) }.padding(.horizontal, margem).padding(.top, 10) }
                if !m.marcas.isEmpty { Cabeca(t: tr("Bookmarks", "Marcadores")).padding(.top, 26); LazyVStack(spacing: 0) { ForEach(m.marcas, id: \.self) { v in linha(v.t.isEmpty ? m.t : v.t, nil, false) { e.toca(id, v.fr, m.pronto ? v.seg : nil) }.segura { Button(role: .destructive) { e.tiraMarca(id, v) } label: { Label { Text(tr("Remove", "Tirar")) } icon: { Image("trash") } } }; Traco(recuo: margem) } } }
                Cabeca(t: tr("Chapters", "Capítulos")).padding(.top, 26)
                LazyVStack(spacing: 0) { ForEach(Array(m.caps.enumerated()), id: \.offset) { k, c in
                    if k > 0 { Traco(recuo: margem) }; linha(c.t.isEmpty ? m.t : c.t, x.map { horas(Self.dura($0, m, k)) }, k == agora && m.ouvidas > 0) { e.toca(id, c.fr) }
                } }.padding(.bottom, 28)
            }.naCor(m.capa ? m.arte : "", m.capa ? nil : Tom()).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItemGroup(placement: .topBarTrailing) { if !m.pronto { Button { vozes = true } label: { Ic("user", 20) }.tint(Color.tinta).accessibilityLabel(tr("Voices", "Vozes")) }; Cardapio { MenuLivro(m: m, abre: true) } label: { Ic("dots-three", 22) }.tint(Color.tinta).accessibilityLabel(tr("More", "Mais")) } }
            .sheet(isPresented: $vozes) { VozesDoLivro(id: id) }
        } else { Sumiu() }
    }
    static func dura(_ x: TextoLivro, _ m: LivroMeu, _ k: Int) -> Double { let a = m.caps[k].fr, z = k + 1 < m.caps.count ? m.caps[k + 1].fr : x.fr.count; return a < z && z <= x.fr.count ? Double(x.fr[a..<z].reduce(0) { $0 + $1.peso }) / Narra.ritmo : 0 }
    private func naFrente(_ m: LivroMeu) -> some View {
        let e = Livros.eu, vai = e.adianta?.id == m.id, n = m.gr.count
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) { Text(vai ? tr("Recording ahead", "Gravando na frente") : tr("Record ahead", "Gravar na frente")).font(.geist(16, 560)); Text(n >= m.ntr ? tr("The whole book is on this iPhone", "O livro inteiro está neste iPhone") : vai ? tr("\(n) of \(m.ntr) parts. Keep the app open.", "\(n) de \(m.ntr) partes. Deixe o app aberto.") : tr("\(n) of \(m.ntr) parts saved", "\(n) de \(m.ntr) partes guardadas")).font(.geist(13.5)).foregroundStyle(Color.t2) }
            Spacer(minLength: 8); if vai { ProgressView().padding(.trailing, 2) }
            if n < m.ntr { BotaoIc(ic: vai ? "x" : "download-simple", nome: vai ? tr("Stop", "Parar") : tr("Record ahead", "Gravar na frente"), tam: 20) { if !e.temChave { Caminho.eu.chaveVoz = true } else { e.grava(naFrente: m.id, !vai) } }.placa(0.14, .redondo) } else { Ic("check", 20).frame(width: 44, height: 44) }
        }.padding(.horizontal, margem)
    }
    private func linha(_ t: String, _ s: String?, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { HStack(spacing: 12) { if on { Pulso(anda: Livros.eu.ligado && Livros.eu.quer && Livros.eu.id == id) }; Text(t).font(.geist(16, on ? 650 : 450)).lineLimit(2).multilineTextAlignment(.leading); Spacer(minLength: 8); if let s { Text(s).font(.geist(13.5)).monospacedDigit().foregroundStyle(Color.t2) } }.frame(minHeight: 50).padding(.horizontal, margem).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985))
    }
}
struct VozesDoLivro: View {
    let id: String
    var body: some View {
        let e = Livros.eu
        if let m = e.meta(id) {
            NavigationStack {
                Form { Section { EscolheJeito(v: Binding(get: { e.meta(id)?.tom ?? 0 }, set: { e.jeito(id, $0) }), modelo: m.modelo); EscolheVoz(t: tr("Narrator", "Narrador"), v: Binding(get: { e.meta(id)?.narra ?? m.narra }, set: { e.escolhe(id, narra: $0) }), modelo: m.modelo); EscolheVoz(t: tr("Characters", "Personagens"), v: Binding(get: { e.meta(id)?.fala ?? m.fala }, set: { e.escolhe(id, fala: $0) }), modelo: m.modelo); MulherFala(v: Binding(get: { e.meta(id)?.mulher ?? false }, set: { e.mulher(id, $0) })); EscolheModelo(m: Binding(get: { e.meta(id)?.modelo ?? 0 }, set: { e.escolhe(id, modelo: $0) })) } footer: { Text(tr("What is already recorded keeps its voice. If the model runs out of free requests, another one takes over.", "O que já foi gravado continua com a voz que tinha. Se acabarem os pedidos grátis do modelo, outro assume.")) }.listRowBackground(Color.linhaLista) }
                    .scrollContentBackground(.hidden).navigationTitle(tr("Voices", "Vozes")).navigationBarTitleDisplayMode(.inline)
            }.modifier(FolhaNaCor()).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
    }
}

// MARK: a tela de ouvir
struct TocaLivro: View {
    @State private var texto = Demo.modo == "ouvetexto"
    @State private var tom = Tom()
    @State private var baixa: CGFloat = 0
    @State private var elementos = Casa.demo && Demo.modo == "elementos"
    @State private var caps = false
    var body: some View {
        let e = Livros.eu
        GeometryReader { g in
            let H = g.size.height, b = bordas
            if let m = e.atual {
                ZStack(alignment: .top) {
                    LinearGradient(colors: [tom.alto, tom.fundo, tom.baixo], startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 0) {
                        if Epoca.on { ZStack { Text(m.t).font(.geist(16, 550)).lineLimit(1).padding(.horizontal, 48); HStack { BotaoIc(ic: "caret-down", nome: tr("Close", "Fechar"), tam: 21) { Caminho.eu.aberto = false }.foregroundStyle(Color.rosa); Spacer() }.padding(.horizontal, -12) }.frame(height: 44) } else {
                        Capsule().fill(.tinto.opacity(0.5)).frame(width: 40, height: 5).padding(.top, 6).padding(.bottom, 14).frame(maxWidth: .infinity).contentShape(Rectangle()).onTapGesture { Caminho.eu.aberto = false }.accessibilityLabel(tr("Close", "Fechar")).accessibilityAddTraits(.isButton) }
                        if texto { nome(m, false); TextoAndando(m: m) } else {
                            GeometryReader { q in let w = min(q.size.width * 0.74, (q.size.height - 24) / 1.5); CapaLivro(m, max(60, w), raio: Epoca.on ? 2 : 12).sombra(0.4, 26, 14).frame(maxWidth: .infinity, maxHeight: .infinity) }
                            if !m.pronto { Text(e.espera ? tr("Recording this part", "Gravando esse trecho") : m.trecho).font(.geist(Epoca.on ? 14.5 : 16)).foregroundStyle(.tinto.opacity(0.72)).lineLimit(2, reservesSpace: true).multilineTextAlignment(Epoca.on ? .center : .leading).frame(maxWidth: .infinity, alignment: Epoca.on ? .center : .leading).contentShape(Rectangle()).onTapGesture { texto = true }.padding(.bottom, 12) }
                            nome(m, true)
                        }
                        if !e.aviso.isEmpty { HStack { Text(e.aviso).lineLimit(2); Spacer(); Button(tr("Try now", "Tentar já")) { e.tentaJa() }.fontWeight(.semibold) }.font(.geist(13.5)).foregroundStyle(Color.alerta).padding(.top, 8) }
                        TempoLivro().padding(.top, 10); botoes; pe(m)
                    }.padding(.top, b.top).padding(.bottom, max(14, b.bottom)).padding(.horizontal, margem + 2)
                }.frame(width: g.size.width, height: H).contentShape(Rectangle()).clipShape(RoundedRectangle(cornerRadius: baixa > 0 && !Epoca.on ? 44 : 0, style: .continuous)).offset(y: baixa).gesture(arrasta(H))
                .task(id: m.arte) { tom = m.capa ? await Capas.eu.tom(m.arte) : Tom() }
                .sheet(isPresented: $caps) { CapitulosLivro(id: m.id) }
            }
        }.ignoresSafeArea().animation(.easeInOut(duration: 0.3), value: texto).foregroundStyle(.tinto).sheet(isPresented: $elementos) { FolhaElementos() }
    }
    private func arrasta(_ H: CGFloat) -> Arrasto {
        Arrasto(pode: { p, v in v.y > 0 && abs(v.y) > abs(v.x) && (!texto || p.y < bordas.top + 110 || p.y > H - 250) }, anda: { baixa = max(0, $0.y) },
                solta: { f in if let (d, v) = f, d.y > 110 || (d.y > 20 && v.y > 700) { Caminho.eu.aberto = false; return }; withAnimation(.spring(duration: 0.38)) { baixa = 0 } })
    }
    private func nome(_ m: LivroMeu, _ grande: Bool) -> some View {
        HStack(spacing: Epoca.on && grande ? 0 : 14) {
            if !grande { CapaLivro(m, 44, raio: Epoca.on ? 2 : 5) } else if Epoca.on { Color.clear.frame(width: 44, height: 1) }
            Button { Caminho.eu.aba = .biblioteca; Caminho.eu.vai(.livro(m.id)) } label: { VStack(alignment: Epoca.on && grande ? .center : .leading, spacing: 2) { Text(m.nomeCap).font(.geist(Epoca.on ? (grande ? 18 : 16) : grande ? 22 : 18, Epoca.on ? 550 : 650)); Text(Epoca.on && !m.a.isEmpty ? m.a : m.t).font(.geist(Epoca.on ? 14 : grande ? 16.5 : 15)).foregroundStyle(.tinto.opacity(0.66)) }.lineLimit(1).frame(maxWidth: .infinity, alignment: Epoca.on && grande ? .center : .leading).contentShape(Rectangle()) }.buttonStyle(.plain)
            let on = m.marcas.contains { $0.fr == m.fr }; BotaoIc(ic: "push-pin", nome: tr("Bookmark this sentence", "Marcar essa frase"), tam: 24) { Livros.eu.marca() }.foregroundStyle(Epoca.on ? Color.rosa : .tinto).opacity(Epoca.on ? (on ? 1 : 0.55) : on ? 1 : 0.7)
        }
    }
    private var botoes: some View {
        let e = Livros.eu
        return HStack(spacing: 0) {
            BotaoIc(ic: "skip-back-fill", nome: tr("Previous chapter", "Capítulo anterior"), tam: 24, area: 52) { e.capitulo(-1) }; Spacer(); Salto(s: -15); Spacer()
            Button { e.alterna(); UIImpactFeedbackGenerator(style: .soft).impactOccurred() } label: { ZStack { if e.espera && e.quer { ProgressView().controlSize(.large).tint(Color.tinta) } else { Ic(e.quer ? "pause-fill" : "play-fill", 56) } }.frame(width: 78, height: 78).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.85)).accessibilityLabel(e.quer ? tr("Pause", "Pausar") : tr("Play", "Tocar"))
            Spacer(); Salto(s: 30); Spacer(); BotaoIc(ic: "skip-forward-fill", nome: tr("Next chapter", "Próximo capítulo"), tam: 24, area: 52) { e.capitulo(1) }
        }.padding(.vertical, 10).padding(.horizontal, -8)
    }
    private func pe(_ m: LivroMeu) -> some View {
        HStack {
            if !m.pronto { icone("quotes", tr("Text", "Texto"), texto) { texto.toggle() }; Spacer() }
            Cardapio { ForEach(Narra.vels, id: \.self) { v in Button { Livros.eu.velocidade(v) } label: { if m.vel == v { Label(Self.vel(v), image: "check") } else { Text(Self.vel(v)) } } } } label: { Text(Self.vel(m.vel)).font(.geist(16, 600)).monospacedDigit().frame(minWidth: 48, minHeight: 42).contentShape(Rectangle()) }.buttonStyle(.plain).foregroundStyle(Epoca.on ? Color.rosa : .tinto.opacity(0.8)).accessibilityLabel(tr("Speed", "Velocidade")); Spacer()
            if !m.pronto { icone("sliders-horizontal", tr("Scene sounds", "Sons da cena"), false) { elementos = true }; Spacer() }
            Cardapio { MenuSono() } label: { Self.sinal("moon", Sono.eu.ligado) }.buttonStyle(.plain).accessibilityLabel(tr("Sleep Timer", "Parar sozinho")); Spacer()
            icone("list-bullets", tr("Chapters", "Capítulos"), false) { caps = true }
        }.padding(.horizontal, -9).padding(.top, 8)
    }
    /// O desenho de um botão do pé: no antigo, um quadradinho cor-de-rosa quando está ligado.
    @ViewBuilder static func sinal(_ i: String, _ on: Bool) -> some View {
        if Epoca.on { Ic(i, 21).foregroundStyle(on ? Color(white: 1) : Color.rosa).frame(width: 38, height: 30).background(on ? Color.rosa : .clear, in: RoundedRectangle(cornerRadius: 5)).frame(width: 42, height: 42).contentShape(Rectangle()) }
        else { Ic(i, 24).foregroundStyle(on ? Color.sobre.opacity(0.75) : Color.tinta.opacity(0.75)).frame(width: 42, height: 42).placa(on ? 0.82 : 0, .redondo) }
    }
    static func vel(_ v: Int) -> String { (Double(v) / 100).formatted(.number.precision(.fractionLength(0...2))) + "×" }
    private func icone(_ i: String, _ n: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Self.sinal(i, on) }.buttonStyle(Toque()).accessibilityLabel(n).accessibilityAddTraits(on ? .isSelected : []) }
}
/// Voltar 15, avançar 30.
private struct Salto: View {
    let s: Int
    var body: some View { Button { Livros.eu.pula(Double(s)) } label: { ZStack { Ic("arrow-clockwise", 38).scaleEffect(x: s < 0 ? -1 : 1); Text("\(abs(s))").font(.geist(11.5, 700)).offset(y: 1) }.frame(width: 56, height: 56).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(s < 0 ? tr("Back \(-s) seconds", "Voltar \(-s) segundos") : tr("Forward \(s) seconds", "Avançar \(s) segundos")) }
}
private struct TempoLivro: View {
    var body: some View {
        let e = Livros.eu, t = e.tempo(), v = Double(max(50, e.atual?.vel ?? 100)) / 100
        VStack(spacing: 0) {
            if Epoca.on { Corredor(v: t.s / t.d, agulha: true, nome: tr("Place in the chapter", "Lugar no capítulo")) { e.buscaNoCapitulo($0 * t.d) } } else { Barra(v: t.s / t.d, nome: tr("Place in the chapter", "Lugar no capítulo")) { e.buscaNoCapitulo($0 * t.d) } }
            HStack { Text(relogio(t.s / v)); Spacer(); if let m = e.atual { Text(tr("\(horas(m.falta)) left in the book", "faltam \(horas(m.falta)) do livro")) }; Spacer(); Text("-" + relogio((t.d - t.s) / v)) }.font(.geist(12.5, 500)).monospacedDigit().foregroundStyle(.tinto.opacity(0.6)).frame(height: 24)
        }
    }
}
/// O texto do capítulo andando com a voz. Tocar numa frase leva a leitura pra ela.
private struct TextoAndando: View {
    let m: LivroMeu
    @State private var solto = Date.distantPast
    var body: some View {
        let x = Livros.eu.texto(m.id), c = m.cap(m.fr), a = m.caps.indices.contains(c) ? m.caps[c].fr : 0, z = c + 1 < m.caps.count ? m.caps[c + 1].fr : x?.fr.count ?? 0
        ScrollViewReader { r in
            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 0) { if let x, a < z, z <= x.fr.count { ForEach(a..<z, id: \.self) { i in
                    let f = x.fr[i], on = i == m.fr
                    Button { solto = .distantPast; Livros.eu.toca(m.id, i) } label: { Text(f.t).font(.geist(f.p == 0 ? 23 : 20, f.p == 0 ? 700 : 550)).lineSpacing(5).multilineTextAlignment(.leading).foregroundStyle(.tinto.opacity(on ? 1 : 0.42)).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).padding(.top, i > a && x.fr[i - 1].p != f.p ? 18 : 6).id(i)
                } } }.padding(.vertical, 90)
            }
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.08), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .onScrollPhaseChange { _, n in if n == .interacting { solto = .now } }
            .onAppear { r.scrollTo(m.fr, anchor: UnitPoint(x: 0.5, y: 0.35)) }
            .onChange(of: m.fr) { _, n in if Date.now.timeIntervalSince(solto) > 6 { withAnimation(.easeInOut(duration: 0.5)) { r.scrollTo(n, anchor: UnitPoint(x: 0.5, y: 0.35)) } } }
        }
    }
}
private struct CapitulosLivro: View {
    let id: String
    @Environment(\.dismiss) private var fecha
    var body: some View {
        let e = Livros.eu
        if let m = e.meta(id) { let agora = m.cap(m.fr), x = e.texto(id)
            NavigationStack { ScrollViewReader { r in List {
                if !m.marcas.isEmpty { Section(tr("Bookmarks", "Marcadores")) { ForEach(m.marcas, id: \.self) { v in Button { e.toca(id, v.fr, m.pronto ? v.seg : nil); fecha() } label: { Text(v.t).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain) }.onDelete { s in for k in s { e.tiraMarca(id, m.marcas[k]) } } }.listRowBackground(Color.clear) }
                ForEach(Array(m.caps.enumerated()), id: \.offset) { k, c in Button { e.toca(id, c.fr); fecha() } label: { HStack { Text(c.t.isEmpty ? m.t : c.t).fontWeight(k == agora ? (Epoca.on ? .medium : .bold) : .regular).lineLimit(2); Spacer(); if let x { Text(horas(PaginaLivro.dura(x, m, k))).font(.geist(13.5)).foregroundStyle(Color.t2) } }.contentShape(Rectangle()) }.buttonStyle(.plain).listRowBackground(Color.clear).id(k) }
            }.listStyle(.plain).scrollContentBackground(.hidden).onAppear { r.scrollTo(agora, anchor: .center) } }.navigationTitle(tr("Chapters", "Capítulos")).navigationBarTitleDisplayMode(.inline) }.modifier(FolhaNaCor()).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
    }
}

/// Os sons da cena. Em cima, o que tem agora; o resto fica guardado embaixo.
struct FolhaElementos: View {
    @State private var todos = false
    var body: some View {
        let e = Elementos.eu, l = Livros.eu, o = l.cenaDeAgora, f = o?.fundo ?? "", lugar = o?.lugar ?? "nenhum"
        let agora = [lugar == "nenhum" ? nil : "eco", f.isEmpty ? nil : f, (l.cenas[l.vez]?.sons.isEmpty ?? true) ? nil : "sons"].compactMap { $0 }
        let outros = (["eco"] + Lugar.fundos.map(\.id) + ["sons"]).filter { !agora.contains($0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack { VStack(alignment: .leading, spacing: 2) { Text(tr("Scene sounds", "Sons da cena")).font(.geist(21, 700)); Text(lugar == "nenhum" ? tr("The story sets the scene, you set the volume", "A história monta a cena, você ajusta") : tr("Now: \(Lugar.nome(Lugar.lugares, lugar))", "Agora: \(Lugar.nome(Lugar.lugares, lugar))")).font(.geist(14)).foregroundStyle(Color.t2) }; Spacer(); Toggle("", isOn: Binding(get: { e.liga }, set: { e.liga = $0 })).labelsHidden().tint(.green).accessibilityLabel(tr("Scene sounds", "Sons da cena")) }.padding(.bottom, 14)
                Group {
                    ForEach(agora, id: \.self) { linha($0, lugar) }
                    if agora.isEmpty { Text(tr("This scene is only the voice.", "Essa cena é só a voz.")).font(.geist(15)).foregroundStyle(Color.t2).padding(.vertical, 12) }
                    Button { withAnimation(.easeInOut(duration: 0.25)) { todos.toggle() } } label: { HStack(spacing: 6) { Text(tr("Other sounds", "Outros sons")).font(.geist(15, 600)); Ic("caret-down", 13).rotationEffect(.degrees(todos ? 180 : 0)); Spacer() }.foregroundStyle(Color.t2).frame(height: 48).contentShape(Rectangle()) }.buttonStyle(.plain)
                    if todos { ForEach(outros, id: \.self) { linha($0, "nenhum") }; Button(tr("Back to normal", "Voltar ao normal")) { e.volta() }.font(.geist(15, 600)).frame(height: 48) }
                }.opacity(e.liga ? 1 : 0.35).disabled(!e.liga)
            }.padding(.horizontal, margem).padding(.top, 26).padding(.bottom, 20)
        }.scrollBounceBehavior(.basedOnSize).foregroundStyle(.tinto).modifier(FolhaNaCor()).presentationDetents([.height(360), .large]).presentationDragIndicator(.visible)
    }
    private func linha(_ k: String, _ lugar: String) -> some View {
        let e = Elementos.eu, u = e.de(k), n = k == "eco" ? tr("Echo", "Eco") + (lugar == "nenhum" ? "" : tr(" of the place", " do lugar")) : k == "sons" ? tr("Knocks, doors, steps", "Batidas, portas, passos") : Lugar.nome(Lugar.fundos, k)
        return VStack(spacing: 2) {
            HStack { Text(n).font(.geist(16, 500)); Spacer(); Toggle("", isOn: Binding(get: { u.on }, set: { v in e.muda(k) { $0.on = v } })).labelsHidden().tint(.green).accessibilityLabel(n) }.frame(height: 38)
            Barra(v: u.v / 100, direto: true, nome: n) { v in e.muda(k) { $0.v = v * 100; $0.on = true } }.opacity(u.on ? 1 : 0.35)
        }.padding(.bottom, 10)
    }
}

// MARK: a chave
struct ChaveVoz: View {
    @State private var t = ""
    @Environment(\.dismiss) private var fecha
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("Your Google key", "A sua chave do Google")).font(.geist(22, 700)); Text(tr("The narrator is Google's Gemini, free for a while each day. Create a key in AI Studio with your account and paste it here. It stays only on this iPhone, and only the book's text goes to Google.", "O narrador é o Gemini do Google, grátis por um tanto todo dia. Crie uma chave no AI Studio com a sua conta e cole aqui. Ela fica só neste iPhone, e só o texto do livro vai pro Google.")).foregroundStyle(Color.t2)
            Link(tr("Create a key", "Criar uma chave"), destination: URL(string: "https://aistudio.google.com/apikey")!).font(.geist(16, 600))
            SecureField(tr("Key", "Chave"), text: $t).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done).onSubmit(guarda).padding(16).placa(0.1, .cartao(14))
            Button(action: guarda) { Text(tr("Save", "Guardar")).font(.geist(17, 600)).frame(maxWidth: .infinity).frame(height: Epoca.on ? 40 : 52).foregroundStyle(Color.noCheio).placa(cheia, .botao) }.buttonStyle(Toque(escala: 0.97)).disabled(t.isEmpty); Spacer(minLength: 0)
        }.padding(24).padding(.top, 8).modifier(FolhaNaCor()).presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }
    private func guarda() { if t.isEmpty { return }; Livros.eu.poeChave(t); t = ""; fecha(); Recado.eu.diz(tr("Key saved on this iPhone", "Chave guardada neste iPhone")) }
}
struct AjusteLivros: View {
    var body: some View {
        let e = Livros.eu
        Section { if e.temChave { dado(tr("Google key", "Chave do Google"), tr("Saved", "Guardada")); dado(tr("Free requests left today", "Pedidos grátis que sobram hoje"), "\(Cota.sobra)"); Button(role: .destructive) { e.poeChave(nil) } label: { Text(tr("Remove key", "Tirar a chave")).foregroundStyle(Epoca.on ? Color.rosa : .red) } } else { Button(tr("Add your Google key", "Pôr a sua chave do Google")) { Caminho.eu.chaveVoz = true } } }
            header: { if !Epoca.on { Text("Audiobooks").textCase(nil) } } footer: { Text(tr("Each request records about 5 minutes. While a book plays, the next part is recorded even with the screen off. To record ahead without listening, keep the app open.", "Cada pedido grava uns 5 minutos. Com um livro tocando, o próximo trecho grava até com a tela apagada. Pra gravar na frente sem ouvir, deixe o app aberto.")).font(.geist(13)).foregroundStyle(Color.t2) }
    }
    private func dado(_ t: String, _ v: String) -> some View { HStack { Text(t); Spacer(minLength: 8); Text(v).foregroundStyle(Color.t2) } }
}

// MARK: a barra de baixo e o Início
struct LivroTocado: View {
    let m: LivroMeu
    var body: some View {
        let e = Livros.eu
        HStack(spacing: 4) {
            Button { Caminho.eu.aberto = true } label: { HStack(spacing: 12) { CapaLivro(m, 28, raio: 4).frame(width: 40); VStack(alignment: .leading, spacing: 1) { Text(m.nomeCap).font(.geist(15, 600)).lineLimit(1); Text(m.t).font(.geist(13)).foregroundStyle(.tinto.opacity(0.62)).lineLimit(1) }; Spacer(minLength: 0) }.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityHint(tr("Opens the player", "Abre a tela de tocar"))
            BotaoIc(ic: e.quer ? "pause-fill" : "play-fill", nome: e.quer ? tr("Pause", "Pausar") : tr("Play", "Tocar"), tam: 25, area: 44) { e.alterna() }
            BotaoIc(ic: "x", nome: tr("Close the book", "Fechar o livro"), tam: 20, area: 44) { e.desliga() }
        }.padding(.leading, margem).padding(.trailing, margem - 11).padding(.vertical, 5)
    }
}
/// Uma linha discreta no Início, só quando tem livro no meio.
struct SegueLivro: View {
    let m: LivroMeu
    var body: some View {
        HStack(spacing: 14) {
            Button { Caminho.eu.aba = .biblioteca; Caminho.eu.pilhas[.biblioteca] = [.livros, .livro(m.id)] } label: { HStack(spacing: 14) { CapaLivro(m, 40, raio: 5); VStack(alignment: .leading, spacing: 2) { Text(m.t).font(.geist(16, 560)).lineLimit(1); Text("\(m.nomeCap), " + tr("\(horas(m.falta)) left", "faltam \(horas(m.falta))")).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1) }; Spacer(minLength: 0) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985))
            BotaoIc(ic: "play-fill", nome: tr("Continue listening", "Continuar ouvindo"), tam: 18) { Livros.eu.continua(m.id) }.placa(0.14, .redondo)
        }.padding(.horizontal, margem)
    }
}
