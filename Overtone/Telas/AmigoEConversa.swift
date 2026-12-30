import SwiftUI
import PhotosUI

/// O rosto de alguém: a foto que a pessoa escolheu, ou a primeira letra do nome.
struct Cara: View {
    let id: String; var lado: CGFloat = 40; var nome = ""
    var body: some View {
        let g = Amigos.eu, a = g.amigo(id)
        Group {
            if id == g.meuId { Rosto(lado: lado) }
            else if let c = a?.cara, !c.isEmpty { Capa(c: "am:" + c, lado: lado, raio: lado / 2, letra: String((a?.nome ?? "").prefix(1))) }
            else { Inicial(c: String((a?.nome ?? (nome.isEmpty ? g.chama(id) : nome)).prefix(1)), lado: lado) }
        }.accessibilityHidden(true)
    }
}
/// Vários rostos, um meio atrás do outro.
struct Caras: View {
    let ids: [String]; var lado: CGFloat = 28; var max = 4
    var body: some View { HStack(spacing: -lado * 0.3) { ForEach(ids.prefix(max), id: \.self) { Cara(id: $0, lado: lado) }; if ids.count > max { Text("+\(ids.count - max)").font(.geist(lado * 0.42, 600)).foregroundStyle(Color.t2).padding(.leading, lado * 0.45) } } }
}
private func rotulo(_ t: String, _ i: String) -> some View { Label { Text(t) } icon: { Image(i) } }

// MARK: a página de um amigo
struct PaginaAmigo: View {
    let id: String
    @State private var dois: [Musica] = []
    @State private var manda = false
    @State private var nova = false
    @State private var desfaz = false
    var body: some View {
        let g = Amigos.eu
        if let a = g.amigo(id) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    alto(a)
                    if !dois.isEmpty { voces(a) }
                    if !a.gostaMu.isEmpty { mais(a) }
                    if !a.gostaAl.isEmpty { albuns(a) }
                    let l = g.listas.filter { $0.com.contains(id) }
                    if !l.isEmpty { VStack(alignment: .leading, spacing: 14) { Cabeca(t: tr("Playlists together", "Playlists juntos")); VStack(spacing: Epoca.on ? 0 : 14) { ForEach(l) { LinhaLista(x: $0) } } } }
                }.padding(.top, 14).padding(.bottom, 28)
            }.naCor(a.agora?.c ?? a.ult?.c ?? a.gostaMu.first?.c ?? "").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Cardapio {
                Button { manda = true } label: { rotulo(tr("Send a playlist", "Mandar uma playlist"), "export") }
                Button { nova = true } label: { rotulo(tr("New playlist together", "Playlist nova juntos"), "playlist") }
                Button(role: .destructive) { desfaz = true } label: { rotulo(tr("End friendship", "Desfazer a amizade"), "user") }
            } label: { Ic("dots-three", 22) }.tint(Color.tinta).accessibilityLabel(tr("More", "Mais")) } }
            .sheet(isPresented: $manda) { MandaPlaylist(a: a) }.sheet(isPresented: $nova) { NovaLista(com: [id]) }
            .confirma(tr("End your friendship with \(a.nome)?", "Desfazer a amizade com \(a.nome)?"), isPresented: $desfaz, titleVisibility: .visible, aviso: tr("The playlists you sent each other disappear from both devices.", "As playlists que um mandou pro outro somem dos dois aparelhos.")) { Button(tr("End friendship", "Desfazer a amizade"), role: .destructive) { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast(); g.desfaz(id) } }
            .task(id: a.gostaAr.count + (a.vivo ? 1000 : 0)) { dois = Self.mistura(a) }
        } else { Sumiu() }
    }
    private func alto(_ a: Amigo) -> some View {
        let g = Amigos.eu, aqui = g.junto == id
        return VStack(spacing: 18) {
            if Epoca.on { HStack(spacing: 14) { Cara(id: id, lado: 84); VStack(alignment: .leading, spacing: 4) { Text(a.nome).font(.geist(23, 300)).lineLimit(2); EstadoAmigo(a: a) }; Spacer(minLength: 0) } } else {
            VStack(spacing: 10) {
                Cara(id: id, lado: 112).sombra(0.3, 18, 8)
                Text(a.nome).font(.geist(26, 700)).tracking(-0.5)
                EstadoAmigo(a: a)
            }.frame(maxWidth: .infinity)
            }
            if a.nega || a.falta { Text(a.falta ? tr("Your PC is already their friend. Send an invite so they accept this iPhone too.", "Seu PC já é amigo. Mande um convite pra aceitarem este iPhone também.") : tr("This friendship ended on the other side. A new invite brings it back.", "A amizade acabou do outro lado. Um convite novo refaz.")).font(.geist(14.5)).foregroundStyle(Color.t2).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
            if Epoca.on { VStack(spacing: 0) {
                Traco(recuo: 0)
                if aqui { AcaoRosa(t: tr("Stop Listening Along", "Parar de ouvir junto")) { g.sai() } } else if a.vivo, a.junto { AcaoRosa(t: g.entrando == id ? tr("Joining", "Entrando") : tr("Listen Along", "Ouvir junto")) { Task { await g.entra(a) } }.disabled(g.entrando != nil) }
                AcaoRosa(t: tr("Messages", "Conversa"), seta: true, conta: g.naoLidas(id)) { Caminho.eu.vai(.conversa(id)) }
                if a.estante, a.vivo || g.estantes[id] != nil { AcaoRosa(t: tr("Library", "Biblioteca"), seta: true) { Caminho.eu.vai(.estante(id)) } }
            }.padding(.horizontal, -margem) } else { HStack(spacing: 10) {
                if aqui { Largo(ic: "x", t: tr("Leave", "Sair"), alto: 44) { g.sai() } }
                else if a.vivo, a.junto { Largo(ic: "headphones", t: g.entrando == id ? tr("Joining", "Entrando") : tr("Listen", "Ouvir"), cheio: a.agora != nil, alto: 44) { Task { await g.entra(a) } }.disabled(g.entrando != nil).accessibilityLabel(tr("Listen along", "Ouvir junto")) }
                Largo(ic: "chat-centered-dots", t: tr("Chat", "Conversa"), alto: 44) { Caminho.eu.vai(.conversa(id)) }
                if a.estante, a.vivo || g.estantes[id] != nil { Largo(ic: "vinyl-record", t: tr("Library", "Biblioteca"), alto: 44) { Caminho.eu.vai(.estante(id)) } }
            } }
        }.padding(.horizontal, margem)
    }
    private func voces(_ a: Amigo) -> some View {
        Button { Tocador.eu.toca(dois, de: tr("You and \(a.nome)", "Você e \(a.nome)")) } label: {
            HStack(spacing: 14) { Mosaico(l: dois, lado: 72); VStack(alignment: .leading, spacing: 3) { Text(tr("You two", "Vocês dois")).font(.geist(18, 650)); Text(tr("What you both like, new every week", "O que os dois gostam, nova a cada semana")).font(.geist(14)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0); Ic("play-fill", 18).padding(.trailing, 4) }
                .padding(Epoca.on ? 0 : 12).placa(Epoca.on ? 0 : 0.1, .cartao(16)).contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.985)).padding(.horizontal, margem)
    }
    private func mais(_ a: Amigo) -> some View {
        let l = Array(a.gostaMu.prefix(6))
        return VStack(alignment: .leading, spacing: 10) { Cabeca(t: tr("On repeat", "O que mais ouve")); LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.offset) { i, x in if i > 0 { Traco() }; Linha(x: x) { Tocador.eu.toca(a.gostaMu, i, de: a.nome) } } }.padding(.horizontal, margem) }
    }
    private func albuns(_ a: Amigo) -> some View {
        VStack(alignment: .leading, spacing: 12) { Cabeca(t: tr("Favorite albums", "Álbuns favoritos")); Fita { ForEach(a.gostaAl) { x in Button { if x.deAmigo { Caminho.eu.vai(.dele(id, "al:" + x.a + "|" + x.al)) } else { Caminho.eu.vai(.album(x.k)) } } label: { Cartao(c: x.c, t: x.al, s: x.a) }.buttonStyle(Toque(escala: 0.97)) } } }
    }
    /// Trinta músicas que servem pros dois: as que os dois têm, as minhas dos artistas dele e, com ele ligado, as dele. Muda toda semana.
    static func mistura(_ a: Amigo) -> [Musica] {
        let ac = Acervo.eu, semana = Int(Date.now.timeIntervalSince1970 / 604_800); if a.gostaAr.isEmpty, a.gostaMu.isEmpty { return [] }
        let sorte = { (x: Musica) -> UInt64 in (x.id + "\(semana)").utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 } }, ordena = { (l: [Musica]) in l.map { (sorte($0), $0) }.sorted { $0.0 < $1.0 }.map(\.1) }
        let ambos = ordena(a.gostaMu.filter { !$0.deAmigo }), dele = a.vivo ? ordena(a.gostaMu.filter(\.deAmigo)) : [], meus = ordena(a.gostaAr.flatMap { n in Array(ordena(ac.m(ac.porArtista[n]?.l ?? [])).prefix(4)) })
        var ja = Set<String>(), r: [Musica] = []
        for i in 0..<30 { for l in [ambos, meus, dele] where l.indices.contains(i) && r.count < 30 { if ja.insert(l[i].id).inserted { r.append(l[i]) } } }
        return r.count < 6 ? [] : r
    }
}
/// O que ele faz agora, ou o que ouviu por último.
struct EstadoAmigo: View {
    let a: Amigo
    var body: some View {
        Group {
            if let x = a.agora { Text(x.toca ? "\(x.t), \(x.a)" : tr("Paused: ", "Pausado: ") + x.t) }
            else if let u = a.ult { Text(tr("Listened to \(u.t), \(haQuanto(a.ultEm))", "Ouviu \(u.t), \(haQuanto(a.ultEm))")) }
            else { Text(a.vivo ? tr("Nothing playing", "Nada tocando") : a.visto > 0 ? tr("Last seen \(haQuanto(a.visto))", "Visto \(haQuanto(a.visto))") : tr("Hasn't connected yet", "Ainda não se conectou")) }
        }.font(.geist(14)).foregroundStyle(Color.t2).lineLimit(1)
    }
}
/// Dar nome a uma playlist e escolher quem entra.
struct NovaLista: View {
    @State var com: Set<String>
    @State private var nome = ""
    @State private var indo = false
    @Environment(\.dismiss) private var fecha
    var body: some View {
        let g = Amigos.eu
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("New playlist together", "Playlist nova juntos")).font(.geist(22, 700))
            TextField(tr("Name", "Nome"), text: $nome).submitLabel(.done).padding(.horizontal, 14).frame(height: 50).placa(0.1, .cartao(13))
            ScrollView { VStack(spacing: 0) { ForEach(g.l) { a in let on = com.contains(a.id)
                Button { if on { com.remove(a.id) } else { com.insert(a.id) } } label: { HStack(spacing: 12) { Cara(id: a.id, lado: 40); Text(a.nome).font(.geist(16.5, 560)); Spacer(); Ic(on ? "check-circle" : "plus-circle", 22).foregroundStyle(on ? .tinto : Color.t3) }.frame(height: 56).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            } } }
            Largo(ic: "", t: tr("Create", "Criar"), cheio: true, alto: 50, faz: cria).disabled(vazio || indo).opacity(vazio ? 0.5 : 1)
        }.padding(24).padding(.top, 8).presentationDetents([.medium, .large]).presentationDragIndicator(.visible).modifier(FolhaNaCor())
    }
    private var vazio: Bool { com.isEmpty || nome.trimmingCharacters(in: .whitespaces).isEmpty }
    private func cria() {
        let n = nome.trimmingCharacters(in: .whitespaces), q = Amigos.eu.l.map(\.id).filter(com.contains); guard let um = q.first, !n.isEmpty else { return }; indo = true
        Task { if let i = await Amigos.eu.novaLista(n, com: um, []) { for x in q.dropFirst() { Amigos.eu.poePessoa(x, em: i) }; fecha(); Caminho.eu.vai(.listaJunto(i)) }; indo = false }
    }
}

// MARK: a conversa
struct PaginaConversa: View {
    let id: String
    @State private var t = ""
    @State private var re: Msg?
    @State private var escolhe = false
    var body: some View {
        let g = Amigos.eu, l = g.conversa.filter { $0.com == id }, n = g.chama(id)
        ScrollView {
            LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, x in
                let antes = i > 0 ? l[i - 1] : nil
                if let d = dia(x, antes) { Text(d).font(.geist(12.5)).foregroundStyle(Color.t2).padding(.top, 26).padding(.bottom, 4) }
                Fala(x: x, re: l.first { $0.id == x.re }, perto: antes?.meu == x.meu && dia(x, antes) == nil, nome: n) { re = x }
            } }.padding(.horizontal, margem).padding(.bottom, 14)
        }.defaultScrollAnchor(.bottom).scrollDismissesKeyboard(.interactively)
        .overlay { if l.isEmpty { Text(tr("Send \(n) a song", "Mande uma música pra \(n)")).font(.geist(16)).foregroundStyle(Color.t2) } }
        .safeAreaInset(edge: .bottom, spacing: 0) { escreve }
        .navigationTitle(n).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { Caminho.eu.vai(.amigo(id)) } label: { Cara(id: id, lado: 30) }.accessibilityLabel(n) } }
        .onAppear { g.aberta = id; g.leu(id) }.onDisappear { if g.aberta == id { g.aberta = "" } }.onChange(of: l.count) { _, _ in g.leu(id) }
        .sheet(isPresented: $escolhe) { EscolheMusicas { m in for x in m { g.fala(id, "", x, re: re?.id ?? ""); re = nil } } }
    }
    private var escreve: some View {
        VStack(spacing: 0) {
            if let r = re { HStack(spacing: 8) { Text(r.m?.t ?? r.t).lineLimit(1); Spacer(); Button { re = nil } label: { Ic("x", 13).frame(width: 32, height: 32) }.accessibilityLabel(tr("Cancel reply", "Cancelar a resposta")) }.font(.geist(13.5)).foregroundStyle(Color.t2).padding(.leading, 16).padding(.trailing, 6) }
            HStack(alignment: .bottom, spacing: 4) {
                Button { escolhe = true } label: { Ic("music-notes-simple", Epoca.on ? 23 : 20).foregroundStyle(Epoca.on ? Color.rosa : .tinto).frame(width: 44, height: Epoca.on ? 40 : 44) }.accessibilityLabel(tr("Send a song", "Mandar uma música"))
                TextField(Epoca.on ? tr("Message", "Mensagem") : "", text: $t, axis: .vertical).lineLimit(1...5).font(.geist(16)).padding(.vertical, Epoca.on ? 7 : 11).modifier(CampoFala()).accessibilityLabel(tr("Message", "Mensagem"))
                if Epoca.on { Button(tr("Send", "Mandar"), action: vai).font(.geist(17, 600)).foregroundStyle(limpo.isEmpty ? Color.t3 : Color.rosa).disabled(limpo.isEmpty).padding(.horizontal, 8).frame(height: 40) } else {
                Button(action: vai) { Ic("arrow-down", 18).rotationEffect(.degrees(180)).frame(width: 44, height: 44) }.disabled(limpo.isEmpty).opacity(limpo.isEmpty ? 0.35 : 1).accessibilityLabel(tr("Send", "Mandar")) }
            }
        }.foregroundStyle(.tinto).modifier(CaixaFala())
    }
    private var limpo: String { t.trimmingCharacters(in: .whitespacesAndNewlines) }
    private func vai() { if limpo.isEmpty { return }; Amigos.eu.fala(id, limpo, re: re?.id ?? ""); t = ""; re = nil }
    private func dia(_ x: Msg, _ a: Msg?) -> String? {
        let c = Calendar.current, d = Date(timeIntervalSince1970: x.em); if let a, c.isDate(d, inSameDayAs: Date(timeIntervalSince1970: a.em)) { return nil }
        if c.isDateInToday(d) { return tr("Today", "Hoje") }; if c.isDateInYesterday(d) { return tr("Yesterday", "Ontem") }; return d.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: Lingua.en ? "en" : "pt_BR")))
    }
}
/// A barra de escrever: um cartão, ou a faixa de ponta a ponta das mensagens de antes.
private struct CaixaFala: ViewModifier { func body(content: Content) -> some View { if Epoca.on { content.padding(.horizontal, 6).padding(.vertical, 5).background(Epoca.claro ? Color(white: 0.97) : Color(white: 0.09)).overlay(alignment: .top) { Rectangle().fill(Color.risco).frame(height: 0.5) } } else { content.placa(0.1, .cartao(22)).padding(.horizontal, 12).padding(.vertical, 8) } } }
private struct CampoFala: ViewModifier { func body(content: Content) -> some View { if Epoca.on { let f = RoundedRectangle(cornerRadius: 6); content.padding(.horizontal, 9).background(Epoca.claro ? Color(white: 1) : Color(white: 0.04), in: f).overlay(f.strokeBorder(Color.tinto.opacity(0.2), lineWidth: 0.5)).padding(.vertical, 2) } else { content } } }
private struct Fala: View {
    let x: Msg, re: Msg?, perto: Bool, nome: String, responde: () -> Void
    var body: some View {
        VStack(alignment: x.meu ? .trailing : .leading, spacing: 6) {
            if let r = re { HStack(spacing: 8) { Rectangle().fill(Color.t3).frame(width: 2, height: 14); Text(r.m?.t ?? r.t).font(.geist(13)).foregroundStyle(Color.t2).lineLimit(1) } }
            if let m = x.m { musica(m) }
            if !x.t.isEmpty { Text(x.t).font(.geist(16)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true).padding(.horizontal, x.meu ? 14 : 0).padding(.vertical, x.meu ? 8 : 0).foregroundStyle(Epoca.on && x.meu ? Color(white: 1) : .tinto).background(x.meu ? (Epoca.on ? Color.rosa : Color.chapa) : .clear, in: RoundedRectangle(cornerRadius: Epoca.on ? 16 : 18, style: .continuous)) }
            if x.meu, !x.foi { Text(tr("Arrives when \(nome) opens the app", "Chega quando \(nome) abrir o app")).font(.geist(12.5)).foregroundStyle(Color.t2) }
        }.padding(x.meu ? .leading : .trailing, 48).frame(maxWidth: .infinity, alignment: x.meu ? .trailing : .leading).padding(.top, perto ? 8 : 18).contentShape(Rectangle())
        .segura { Button(action: responde) { rotulo(tr("Reply", "Responder"), "quotes") }; if !x.t.isEmpty { Button { UIPasteboard.general.string = x.t } label: { rotulo(tr("Copy", "Copiar"), "copy") } }; if let m = x.m { Divider(); MenuMusica(x: m) } }
    }
    private func musica(_ m: Musica) -> some View {
        Button { Tocador.eu.toca([m], de: nome) } label: { HStack(spacing: 12) { Capa(c: m.c, lado: 48, raio: 7); VStack(alignment: .leading, spacing: 2) { Text(m.t).font(.geist(15.5, 600)); Text(m.a).font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(minLength: 8); Ic("play-fill", 14).opacity(0.75) }.padding(8).padding(.trailing, 8).frame(width: 270).placa(0.1, .cartao(13)) }.buttonStyle(Toque(escala: 0.98))
    }
}

// MARK: a playlist do grupo
struct PaginaListaJunto: View {
    let id: String
    @State private var sai = false
    @State private var escolhe = false
    @State private var proTema = false
    @State private var convite: Convite?
    @State private var pede = ""
    @State private var texto = ""
    @State private var alvo = ""
    @State private var foto: PhotosPickerItem?
    @State private var fotos = false
    @State private var novas: Set<String> = []
    @State private var sug: [Musica] = []
    @State private var viSug: [String] = []
    @State private var gente = false
    var body: some View {
        let g = Amigos.eu
        if let x = g.listas.first(where: { $0.id == id }) {
            ScrollView { VStack(spacing: 28) { alto(x); if x.l.isEmpty { Text(tr("Add the first ones. The others see them right away.", "Ponha as primeiras. Os outros veem na hora.")).font(.geist(15)).foregroundStyle(Color.t2).multilineTextAlignment(.center).padding(.horizontal, 30) }; partes(x); if !sug.isEmpty { sugestoes(x) } }.padding(.bottom, 28) }
            .naCor(x.foto.isEmpty ? x.l.first?.m.c ?? "" : "am:" + x.foto).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .topBarTrailing) { menu(x) } }
            .onAppear { novas = Set(x.novas(g.meuId).map(\.id)) }.onDisappear { g.viu(lista: id) }.task { if sug.isEmpty { await sugere(x) } }
            .sheet(isPresented: $escolhe) { EscolheMusicas { m in if proTema { g.poe(m, em: x, tema: x.tema) } else { g.poe(m, em: x) } } }.sheet(item: $convite) { Convida(c: $0, grupo: true) }.sheet(isPresented: $gente) { Gente(x: x) }
            .photosPicker(isPresented: $fotos, selection: $foto, matching: .images).onChange(of: foto) { _, f in guard let f else { return }; foto = nil; Task { if let b = try? await f.loadTransferable(type: Data.self), let i = UIImage(data: b) { g.poeFoto(x, i) } } }
            .aviso(titulo, isPresented: Binding(get: { !pede.isEmpty }, set: { if !$0 { pede = "" } })) { TextField("", text: $texto); Button("OK") { manda(x) }; Button(tr("Cancel", "Cancelar"), role: .cancel) {} }
            .confirma(tr("Leave \(x.n)? The others keep it.", "Sair de \(x.n)? Os outros continuam com ela."), isPresented: $sai, titleVisibility: .visible) { Button(tr("Leave", "Sair"), role: .destructive) { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast(); g.apaga(x) } }
        } else { Sumiu() }
    }
    private var titulo: String { pede == "nome" ? tr("Playlist name", "Nome da playlist") : pede == "tema" ? tr("Theme of the week", "Tema da semana") : tr("Comment", "Comentário") }
    private func abre(_ p: String, _ t: String = "", _ a: String = "") { texto = t; alvo = a; pede = p }
    private func manda(_ x: ListaJunto) { let t = texto.trimmingCharacters(in: .whitespacesAndNewlines), g = Amigos.eu; if t.isEmpty { return }; switch pede { case "nome": g.renomeia(x, t); case "tema": g.fazTema(x, t); default: g.comenta(x, alvo, t) } }
    private func sugere(_ x: ListaJunto) async {
        let tem = x.l.map(\.m.id), meus = tem.filter { Acervo.eu.porId[$0] != nil }, base = meus.isEmpty ? Array(Acervo.eu.recentes.prefix(10)) : Array(meus.shuffled().prefix(12)); if base.isEmpty { return }
        let l = await Acervo.eu.parecidas(base, 5, evita: tem + viSug); viSug += l.map(\.id); sug = l
    }

    private func alto(_ x: ListaJunto) -> some View {
        let g = Amigos.eu, l = x.l.map(\.m)
        return VStack(spacing: 16) {
            if Epoca.on { HStack(alignment: .top, spacing: 14) { if x.foto.isEmpty { Mosaico(l: l, lado: 118) } else { Capa(c: "am:" + x.foto, lado: 118) }; VStack(alignment: .leading, spacing: 4) { NomeAntigo(t: x.n); SubAntigo(t: l.isEmpty ? "" : quanto(l)); Button { gente = true } label: { Caras(ids: x.gente.map(\.id), lado: 26, max: 5).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("People in this playlist", "Quem está na playlist")) }; Spacer(minLength: 0) } } else {
            Group { if x.foto.isEmpty { Mosaico(l: l, lado: 210) } else { Capa(c: "am:" + x.foto, lado: 210, raio: 12) } }.sombra(0.35, 22, 12)
            VStack(spacing: 7) { Text(x.n).font(.geist(24, 700)).tracking(-0.4).multilineTextAlignment(.center); Button { gente = true } label: { HStack(spacing: 8) { Caras(ids: x.gente.map(\.id), lado: 26, max: 5); if !l.isEmpty { Text(quanto(l)).font(.geist(14.5)).foregroundStyle(.tinto.opacity(0.75)) } }.contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("People in this playlist", "Quem está na playlist")) }
            }
            if Epoca.on { VStack(spacing: 0) {
                Traco(recuo: 0)
                if !l.isEmpty { AcaoRosa(t: tr("Shuffle", "Misturar")) { Tocador.eu.toca(g.justa(x.l), de: x.n) } }
                AcaoRosa(t: tr("Add Songs", "Pôr músicas")) { proTema = false; escolhe = true }
                if !l.isEmpty { AcaoRosa(t: tr("Call Everyone to Listen", "Chamar todos pra ouvir")) { junta(l, x) } }
            }.padding(.horizontal, -margem) } else {
            HStack(spacing: 12) {
                Largo(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, de: x.n) }.disabled(l.isEmpty).opacity(l.isEmpty ? 0.5 : 1)
                if !l.isEmpty { Largo(ic: "shuffle", t: tr("Shuffle", "Misturar")) { Tocador.eu.toca(g.justa(x.l), de: x.n) } } else { Largo(ic: "plus", t: tr("Add songs", "Pôr músicas")) { proTema = false; escolhe = true } }
            }
            if !l.isEmpty { HStack(spacing: 12) { Largo(ic: "plus", t: tr("Add", "Pôr")) { proTema = false; escolhe = true }; Largo(ic: "headphones", t: tr("Call everyone", "Chamar todos")) { junta(l, x) } } }
            }
        }.padding(.horizontal, margem).padding(.top, 12)
    }
    private func junta(_ l: [Musica], _ x: ListaJunto) { if !Tocador.eu.tocando || !l.contains(where: { $0 == Tocador.eu.atual }) { Tocador.eu.toca(l, de: x.n) }; Amigos.eu.chamaTodos(x) }
    @ViewBuilder private func partes(_ x: ListaJunto) -> some View {
        let nv = x.l.filter { novas.contains($0.id) }, tema = x.temas.first { $0.id == x.tema }, resto = x.l.filter { !novas.contains($0.id) && ($0.tema.isEmpty || $0.tema != x.tema) }
        if !nv.isEmpty { bloco(tr("New since last time", "Novas desde a última vez"), "", nv, x) { Button { Tocador.eu.toca(nv.map(\.m), de: x.n) } label: { Ic("play-fill", 15).frame(width: 40, height: 36).placa(0.1, .botao) }.buttonStyle(Toque()).accessibilityLabel(tr("Play the new ones", "Tocar as novas")) } }
        if let t = tema {
            let l = x.l.filter { $0.tema == t.id && !novas.contains($0.id) }, falta = 3 - x.l.filter { $0.tema == t.id && $0.quem == Amigos.eu.meuId }.count, dias = max(1, Int(((t.ate - Date.now.timeIntervalSince1970) / 86400).rounded(.up)))
            bloco(t.n, tr("Theme of the week", "Tema da semana") + ", " + (dias == 1 ? tr("last day", "último dia") : tr("\(dias) days left", "faltam \(dias) dias")), l, x) { if falta > 0 { Button { proTema = true; escolhe = true } label: { Text(tr("Add \(falta)", "Pôr \(falta)")).font(.geist(14, 600)).padding(.horizontal, 14).frame(height: 36).placa(0.1, .botao) }.buttonStyle(Toque()) } }
        }
        if !resto.isEmpty { bloco(nv.isEmpty && tema == nil ? "" : tr("All", "Todas"), "", resto, x) { EmptyView() } }
    }
    private func bloco<B: View>(_ t: String, _ s: String, _ l: [ItemJunto], _ x: ListaJunto, @ViewBuilder _ b: () -> B) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !t.isEmpty { HStack { VStack(alignment: .leading, spacing: 2) { Titulinho(t: t); if !s.isEmpty { Text(s).font(.geist(13.5)).foregroundStyle(Color.t2) } }; Spacer(minLength: 8); b() }.padding(.horizontal, margem) }
            LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, o in if i > 0 { Traco() }; LinhaGrupo(o: o, x: x, comenta: { abre("dito", "", o.id) }) { Tocador.eu.toca(l.map(\.m), i, de: x.n) } } }.padding(.horizontal, margem)
        }
    }
    private func sugestoes(_ x: ListaJunto) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { VStack(alignment: .leading, spacing: 2) { Titulinho(t: tr("Suggestions", "Sugestões")); Text(tr("Yours, that fit this playlist", "Suas, que combinam com esta playlist")).font(.geist(13.5)).foregroundStyle(Color.t2) }; Spacer(); Button { Task { await sugere(x) } } label: { Ic("arrow-counter-clockwise", 18).frame(width: 40, height: 40) }.accessibilityLabel(tr("Others", "Outras")) }
            ForEach(sug) { m in HStack(spacing: 12) { Button { Tocador.eu.toca([m], de: x.n) } label: { HStack(spacing: 12) { Capa(c: m.c, lado: 48, raio: 6); VStack(alignment: .leading, spacing: 2) { Text(m.t).font(.geist(16, 500)); Text(m.a).font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(minLength: 0) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985)); Button { sug.removeAll { $0 == m }; Amigos.eu.poe([m], em: x); if sug.isEmpty { Task { await sugere(x) } } } label: { Ic("plus-circle", 24).frame(width: 44, height: 44) }.accessibilityLabel(tr("Add \(m.t)", "Pôr \(m.t)")) }.frame(minHeight: 58) }
        }.padding(.horizontal, margem)
    }
    private func menu(_ x: ListaJunto) -> some View {
        let g = Amigos.eu
        return Cardapio {
            Section { Button { Task { if let v = await g.convite(de: x) { convite = Convite(v: v) } } } label: { rotulo(tr("Invite with a link", "Convidar com um link"), "link-simple") }; Button { gente = true } label: { rotulo(tr("People", "Pessoas"), "users") } }
            Section {
                Button { g.sempreToca(x, !x.deixa) } label: { rotulo(x.deixa ? tr("Stop keeping copies", "Parar de guardar cópias") : tr("Always plays, even with everyone offline", "Sempre toca, mesmo sem ninguém ligado"), x.deixa ? "check-circle" : "download-simple") }
                if x.tema.isEmpty { Button { abre("tema") } label: { rotulo(tr("Theme of the week", "Tema da semana"), "sparkle") } }
                Button { fotos = true } label: { rotulo(x.foto.isEmpty ? tr("Choose a photo", "Escolher uma foto") : tr("Change photo", "Trocar a foto"), "camera") }
                if !x.foto.isEmpty { Button { g.poeFoto(x, nil) } label: { rotulo(tr("Remove photo", "Tirar a foto"), "x") } }
                Button { abre("nome", x.n) } label: { rotulo(tr("Rename", "Mudar o nome"), "pencil-simple") }
            }
            let velhos = x.temas.filter { $0.id != x.tema }; if !velhos.isEmpty { Cardapio { ForEach(velhos) { t in Button(t.n) { Tocador.eu.toca(x.l.filter { $0.tema == t.id }.map(\.m), de: t.n) } } } label: { rotulo(tr("Past themes", "Temas passados"), "clock-counter-clockwise") } }
            Button(role: .destructive) { sai = true } label: { rotulo(tr("Leave playlist", "Sair da playlist"), "x") }
        } label: { Ic("dots-three", 22) }.tint(Color.tinta).accessibilityLabel(tr("More", "Mais"))
    }
}
/// O nome de uma parte da playlist: em maiúsculas pequenas no antigo.
private struct Titulinho: View { let t: String; var body: some View { Group { if Epoca.on { Text(t.uppercased()).font(.geist(12.5)).tracking(1.7) } else { Text(t).font(.geist(20, 650)) } }.accessibilityLabel(t).accessibilityAddTraits(.isHeader) } }
/// Uma música do grupo: a capa com o rosto de quem pôs, quem já ouviu, e os comentários embaixo.
private struct LinhaGrupo: View {
    let o: ItemJunto, x: ListaJunto, comenta: () -> Void, toca: () -> Void
    var body: some View {
        let g = Amigos.eu, agora = Tocador.eu.atual == o.m, dito = x.dito.filter { $0.item == o.id }, ouviu = o.ouviu.filter { $0 != g.meuId && $0 != o.quem }
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 14) {
                Button(action: toca) { HStack(spacing: 14) {
                    Capa(c: o.m.c, lado: 48, raio: 6).overlay { if agora { ZStack { RoundedRectangle(cornerRadius: Epoca.on ? 0 : 6).fill(.black.opacity(0.5)); Pulso(anda: Tocador.eu.anda) } } }.overlay(alignment: .bottomTrailing) { Cara(id: o.quem, lado: 20, nome: o.nome).offset(x: 6, y: 5) }
                    VStack(alignment: .leading, spacing: 2) { Text(o.m.t).font(.geist(16, 500)); Text(o.m.a).font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1)
                    Spacer(minLength: 0); if !ouviu.isEmpty { Caras(ids: ouviu, lado: 18, max: 3).opacity(0.85).accessibilityElement().accessibilityLabel(tr("Heard by ", "Ouvida por ") + ouviu.map(g.chama).joined(separator: ", ")) }
                }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985)).accessibilityHint(tr("Added by ", "Quem pôs: ") + g.chama(o.quem))
                Cardapio { acoes } label: { Ic("dots-three", 22).foregroundStyle(Color.t2).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais"))
            }
            if o.votos > 0 { HStack(spacing: 10) { Text(tr("Remove? \(o.votos) of \(o.precisa)", "Tirar? \(o.votos) de \(o.precisa)")).font(.geist(13.5)).foregroundStyle(Color.t2); if o.quem != g.meuId { Button(o.votei ? tr("Undo my vote", "Desfazer meu voto") : tr("Vote to remove", "Votar pra tirar")) { g.tira(o.id, de: x.id) }.font(.geist(13.5, 600)).buttonStyle(Toque()) } }.padding(.leading, 62) }
            ForEach(dito.suffix(3)) { c in HStack(alignment: .top, spacing: 8) { Cara(id: c.quem, lado: 18); Text(c.t).font(.geist(14)).foregroundStyle(.tinto.opacity(0.85)).fixedSize(horizontal: false, vertical: true) }.padding(.leading, 62).segura { if c.quem == g.meuId { Button(role: .destructive) { g.descomenta(x, c.id) } label: { rotulo(tr("Delete comment", "Apagar comentário"), "trash") } } } }
        }.padding(.vertical, 7)
    }
    @ViewBuilder private var acoes: some View {
        let g = Amigos.eu
        Section { Button(action: comenta) { rotulo(tr("Comment", "Comentar"), "chat-centered-dots") }
            if o.quem == g.meuId || x.com.count < 2 && o.quem.isEmpty { Button(role: .destructive) { g.tira(o.id, de: x.id) } label: { rotulo(tr("Remove from playlist", "Tirar da playlist"), "minus-circle") } }
            else { Button { g.tira(o.id, de: x.id) } label: { rotulo(o.votei ? tr("Undo my vote", "Desfazer meu voto") : tr("Vote to remove", "Votar pra tirar"), "minus-circle") } } }
        Cardapio { MenuMusica(x: o.m) } label: { rotulo(tr("Song", "Música"), "music-note") }
    }
}
/// Quem está na playlist, e quem ainda pode entrar.
private struct Gente: View {
    let x: ListaJunto
    var body: some View {
        let g = Amigos.eu, x = g.listas.first { $0.id == self.x.id } ?? self.x, fora = g.l.filter { a in !x.gente.contains { $0.id == a.id } }
        ScrollView { VStack(alignment: .leading, spacing: 4) {
            Text(tr("People", "Pessoas")).font(.geist(22, 700)).padding(.bottom, 8)
            ForEach(x.gente) { p in HStack(spacing: 12) { Cara(id: p.id, lado: 40, nome: p.nome); Text(g.Chama(p.id)).font(.geist(16.5, 560)); Spacer(); let n = x.l.filter { $0.quem == p.id }.count; Text(n == 1 ? tr("1 song", "1 música") : tr("\(n) songs", "\(n) músicas")).font(.geist(14)).foregroundStyle(Color.t2) }.frame(height: 54) }
            if !fora.isEmpty { Text(tr("Add a friend", "Pôr um amigo")).font(.geist(16, 650)).padding(.top, 16); ForEach(fora) { a in Button { g.poePessoa(a.id, em: x.id) } label: { HStack(spacing: 12) { Cara(id: a.id, lado: 40); Text(a.nome).font(.geist(16.5, 560)); Spacer(); Ic("plus-circle", 22) }.frame(height: 54).contentShape(Rectangle()) }.buttonStyle(.plain) } }
        }.padding(24).padding(.top, 8) }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible).modifier(FolhaNaCor())
    }
}

// MARK: a biblioteca do amigo
private struct AlbumDele: Identifiable { let id, t, a, c: String; var l: [Musica] }
struct PaginaEstante: View {
    let id: String
    @State private var l: [Musica]?
    @State private var erro = ""
    @State private var q = ""
    @State private var parte = 0
    @State private var ordem = 0
    @State private var falta = false
    @State private var genero = ""
    @State private var albuns: [AlbumDele] = []
    @State private var artistas: [AlbumDele] = []
    @State private var musicas: [Musica] = []
    @State private var generos: [String] = []
    var body: some View {
        let n = Amigos.eu.chama(id)
        ScrollView {
            if !erro.isEmpty { Vazio(ic: "users", t: erro).padding(.top, 90) } else if l == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 180) } else {
                VStack(alignment: .leading, spacing: 16) { fichas; conteudo(n) }.padding(.top, 8).padding(.bottom, 28)
            }
        }.navigationTitle(tr("\(n)'s library", "Biblioteca de \(n)")).navigationBarTitleDisplayMode(.inline).searchable(text: $q, prompt: tr("Find in it", "Achar nela")).naCorDeAgora()
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Cardapio {
            Opcoes(t: tr("Sort", "Ordem"), l: [(0, tr("Matches my taste", "Combina comigo")), (1, tr("Name", "Nome")), (2, tr("Recently added", "Chegaram há pouco"))], v: $ordem)
            if generos.count > 1 { Cardapio { Opcoes(t: tr("Genre", "Gênero"), l: [("", tr("Every genre", "Todos os gêneros"))] + generos.map { ($0, $0) }, v: $genero) } label: { rotulo(genero.isEmpty ? tr("Genre", "Gênero") : genero, "squares-four") } }
        } label: { Ic("sliders-horizontal", 20) }.tint(Color.tinta).accessibilityLabel(tr("Sort and filter", "Ordenar e filtrar")) } }
        .task { if let x = Amigos.eu.estantes[id] { l = x }; if Casa.demo { return }; do { l = try await Amigos.eu.estante(de: id) } catch { if l == nil { erro = Casa.motivo(error) } } }
        .task(id: "\(l?.count ?? -1)|\(q)|\(ordem)|\(falta)|\(genero)") { if !q.isEmpty { try? await Task.sleep(for: .milliseconds(140)); if Task.isCancelled { return } }; arruma() }
    }
    private var fichas: some View { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) {
        Ficha(t: tr("Albums", "Álbuns"), on: parte == 0) { parte = 0 }; Ficha(t: tr("Artists", "Artistas"), on: parte == 1) { parte = 1 }; Ficha(t: tr("Songs", "Músicas"), on: parte == 2) { parte = 2 }
        Rectangle().fill(Color.risco).frame(width: 1, height: 20).padding(.horizontal, 6)
        Ficha(t: tr("I don't have", "Não tenho"), on: falta) { falta.toggle() }; if !genero.isEmpty { Ficha(t: genero, on: true, x: true) { genero = "" } }
    }.padding(.horizontal, margem) }.scrollBounceBehavior(.basedOnSize, axes: .horizontal) }
    @ViewBuilder private func conteudo(_ n: String) -> some View {
        if musicas.isEmpty { Text(tr("Nothing here", "Nada por aqui")).font(.geist(16)).foregroundStyle(Color.t2).frame(maxWidth: .infinity).padding(.top, 80) }
        else if parte == 2 {
            VStack(alignment: .leading, spacing: 12) { Dupla { Tocador.eu.toca(musicas, de: n) } mistura: { Tocador.eu.mistura(musicas, de: n) }; Text(quanto(musicas)).font(.geist(14)).foregroundStyle(Color.t2); LazyVStack(spacing: 0) { ForEach(Array(musicas.enumerated()), id: \.element.id) { i, x in if i > 0 { Traco() }; Linha(x: x) { Tocador.eu.toca(musicas, i, de: n) } } } }.padding(.horizontal, margem)
        } else {
            let l = parte == 0 ? albuns : artistas, redondo = parte == 1
            if Epoca.on { LazyVStack(spacing: 0) { ForEach(l) { o in Quadro(o: o, redondo: redondo) { Caminho.eu.vai(.dele(id, o.id)) } } } } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: redondo ? 3 : 2), spacing: 20) { ForEach(l) { o in Quadro(o: o, redondo: redondo) { Caminho.eu.vai(.dele(id, o.id)) } } }.padding(.horizontal, margem) }
        }
    }
    private func arruma() {
        guard let l else { return }; let ac = Acervo.eu
        if generos.isEmpty { generos = Dictionary(grouping: l.filter { !$0.g.isEmpty }, by: \.g).sorted { ($0.value.count, $1.key) > ($1.value.count, $0.key) }.prefix(14).map(\.key) }
        var v = l; if falta { v = v.filter(\.deAmigo) }; if !genero.isEmpty { v = v.filter { $0.g == genero } }; if !q.isEmpty { v = v.filter { ($0.t + " " + $0.a + " " + $0.al).localizedStandardContains(q) } }
        // quanto cada artista toca aqui: é o que diz se combina
        var peso: [String: Int] = [:]; if ordem == 0 { for x in ac.musicas { if let n = ac.vezes[x.id] { peso[x.p.lowercased(), default: 0] += n } } }
        let vale = { (x: Musica) in peso[x.p.lowercased()] ?? peso[x.a.lowercased()] ?? 0 }
        switch ordem { case 0: v = v.map { (vale($0), $0) }.sorted { ($1.0, $0.1.a, $0.1.al, $0.1.t) < ($0.0, $1.1.a, $1.1.al, $1.1.t) }.map(\.1); case 1: v.sort { ($0.t, $0.a) < ($1.t, $1.a) }; default: v.sort { $0.d > $1.d } }
        musicas = v; albuns = Self.junta(v.filter { !$0.al.isEmpty }, "al:") { ($0.al, $0.a) }; artistas = Self.junta(v, "ar:") { ($0.p, "") }
        if ordem == 1 { albuns.sort { $0.t.localizedStandardCompare($1.t) == .orderedAscending }; artistas.sort { $0.t.localizedStandardCompare($1.t) == .orderedAscending } }
    }
    /// Junta por álbum ou por artista, na ordem em que aparecem.
    private static func junta(_ l: [Musica], _ q: String, _ f: (Musica) -> (String, String)) -> [AlbumDele] {
        var onde: [String: Int] = [:], r: [AlbumDele] = []
        for x in l { let (t, a) = f(x), k = q == "al:" ? "al:" + a + "|" + t : "ar:" + t; if let i = onde[k] { r[i].l.append(x) } else { onde[k] = r.count; r.append(AlbumDele(id: k, t: t, a: a, c: x.c, l: [x])) } }; return r
    }
}
private struct Quadro: View {
    let o: AlbumDele, redondo: Bool, abre: () -> Void
    var body: some View {
        Button(action: abre) { if Epoca.on { VStack(spacing: 0) { HStack(spacing: 10) { Capa(c: o.c, lado: 56, raio: 0); VStack(alignment: .leading, spacing: 3) { Text(o.t).font(.geist(16)).lineLimit(1); Text(redondo ? quantas(o.l.count) : o.a).font(.geist(12)).foregroundStyle(Color.t2).lineLimit(1) }; Spacer(minLength: 6); Image(systemName: "chevron.right").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.t3) }.padding(.horizontal, margem).padding(.vertical, 8); Traco(recuo: margem) }.contentShape(Rectangle()) } else { VStack(alignment: redondo ? .center : .leading, spacing: 3) {
            CapaCheia(c: o.c, lado: 240).aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: redondo ? 200 : 10, style: .continuous)).padding(.bottom, 5)
            Text(o.t).font(.geist(15, 560)).lineLimit(1); if !redondo { Text(o.a).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1) }
        }.contentShape(Rectangle()) } }.buttonStyle(Toque(escala: 0.97)).segura { let m = o.l; Button { Tocador.eu.seguida(m) } label: { rotulo(tr("Play Next", "Tocar a seguir"), "queue") }; let d = m.filter(\.deAmigo); if let f = d.first { Button { Amigos.eu.pega(d, de: f.donoAmigo) } label: { rotulo(tr("Keep a copy", "Guardar uma cópia"), "download-simple") } } }
    }
}
/// Um álbum ou um artista da biblioteca de um amigo.
struct PaginaDele: View {
    let id, k: String
    @State private var l: [Musica] = []
    @State private var erro = ""
    var body: some View {
        let artista = k.hasPrefix("ar:"), p = k.dropFirst(3).split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map(String.init), t = artista ? String(k.dropFirst(3)) : p.last ?? "", n = Amigos.eu.chama(id), d = l.filter(\.deAmigo)
        ScrollView {
            if l.isEmpty { if erro.isEmpty { ProgressView().padding(.top, 180) } else { Vazio(ic: "users", t: erro).padding(.top, 90) } } else {
                if Epoca.on { AltoAntigo { Capa(c: l[0].c, lado: 118, raio: artista ? 59 : 2, grande: true) } nomes: { NomeAntigo(t: t); SubAntigo(t: artista ? "" : p.first ?? ""); SubAntigo(t: quanto(l)) } botoes: { HStack(spacing: 12) { Largo(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, de: t) }; if d.isEmpty { Largo(ic: "shuffle", t: tr("Shuffle", "Misturar")) { Tocador.eu.mistura(l, de: t) } } else { Largo(ic: "download-simple", t: tr("Keep a copy", "Guardar cópia")) { Amigos.eu.pega(d, de: id) } } } } } else {
                VStack(spacing: 16) {
                    Capa(c: l[0].c, lado: 210, raio: artista ? 105 : 12).sombra(0.35, 22, 12)
                    VStack(spacing: 4) { Text(t).font(.geist(23, 700)).multilineTextAlignment(.center); Text(artista ? quanto(l) : (p.first ?? "") + ", " + quanto(l)).font(.geist(15)).foregroundStyle(.tinto.opacity(0.75)).multilineTextAlignment(.center) }
                    HStack(spacing: 12) { Largo(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, de: t) }; if d.isEmpty { Largo(ic: "shuffle", t: tr("Shuffle", "Misturar")) { Tocador.eu.mistura(l, de: t) } } else { Largo(ic: "download-simple", t: tr("Keep a copy", "Guardar cópia")) { Amigos.eu.pega(d, de: id) } } }
                }.padding(.horizontal, margem).padding(.top, 12)
                }
                Faixas(l: l, de: t)
            }
        }.naCor(l.first?.c ?? "").navigationTitle(tr("From \(n)", "De \(n)")).navigationBarTitleDisplayMode(.inline)
        .task { if Amigos.eu.estantes[id] == nil { do { _ = try await Amigos.eu.estante(de: id) } catch { erro = Casa.motivo(error); return } }; let v = Amigos.eu.estantes[id] ?? []; l = artista ? v.filter { $0.p == t || $0.a == t } : v.filter { $0.al == t && $0.a == p.first }; if l.isEmpty { erro = tr("Nothing here", "Nada por aqui") } }
    }
}
