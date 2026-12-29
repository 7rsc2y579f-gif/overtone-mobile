import SwiftUI

/// Um botão largo, da largura da página ou dividido com outro.
struct Largo: View {
    let ic, t: String; var cheio = false; var alto: CGFloat = 46; let faz: () -> Void
    var body: some View { Button(action: faz) { HStack(spacing: 8) { if !ic.isEmpty { Ic(ic, 17) }; Text(t).font(.geist(15.5, 600)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(cheio ? .black.opacity(0.88) : .white).padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: alto).background(cheio ? Color.white : Color.chapa, in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }.buttonStyle(Toque(escala: 0.97)) }
}
/// "agora", "há 2 h", "ontem".
func haQuanto(_ em: Double) -> String { if em <= 0 { return "" }; let d = Date(timeIntervalSince1970: em); if Date.now.timeIntervalSince(d) < 60 { return tr("just now", "agora mesmo") }; let f = RelativeDateTimeFormatter(); f.locale = Locale(identifier: Lingua.en ? "en" : "pt_BR"); f.unitsStyle = .short; return f.localizedString(for: d, relativeTo: .now) }

struct PaginaAmigos: View {
    @State private var recebi = false
    @State private var convite: Convite?
    @State private var fazendo = false
    @State private var desfaz: Amigo?
    @State private var manda: Amigo?
    @State private var nova: Amigo?
    @State private var nome = ""
    var body: some View {
        let g = Amigos.eu
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !g.erro.isEmpty, !g.ligado { Vazio(ic: "users", t: g.erro).frame(minHeight: 260); Largo(ic: "arrow-clockwise", t: tr("Try again", "Tentar de novo")) { Task { await g.liga() } }.padding(.horizontal, margem) }
                else if !g.ligado { ProgressView().frame(maxWidth: .infinity).padding(.top, 180) }
                else {
                    if g.l.isEmpty { comeco } else { ForEach(g.l) { a in CartaoAmigo(a: a, desfaz: { desfaz = a }, manda: { manda = a }, nova: { nome = ""; nova = a }) }; if !g.com.isEmpty { meOuvem } }
                    ForEach(g.espera, id: \.self) { i in Esperando { g.larga(espera: i) } }
                    HStack(spacing: 12) { Largo(ic: "link-simple", t: fazendo ? tr("Creating", "Criando") : tr("Invite", "Convidar"), cheio: g.l.isEmpty) { chama() }.disabled(fazendo); Largo(ic: "users", t: tr("I got an invite", "Recebi um convite")) { recebi = true } }.padding(.horizontal, margem).padding(.top, 2)
                    if !g.ganhei.isEmpty { Cabeca(t: tr("Sent to you", "Mandaram pra você")).padding(.top, 14); ForEach(g.ganhei) { LinhaDada(d: $0, minha: false) } }
                    if !g.listas.isEmpty { Cabeca(t: tr("Made together", "Feitas a dois")).padding(.top, 14); ForEach(g.listas) { LinhaLista(x: $0) } }
                    if !g.dei.isEmpty { Cabeca(t: tr("Sent by you", "Você mandou")).padding(.top, 14); ForEach(g.dei) { LinhaDada(d: $0, minha: true) } }
                    if !g.l.isEmpty { regras.padding(.top, 14) }
                }
            }.padding(.top, 8).padding(.bottom, 28)
        }.navigationTitle(tr("Friends", "Amigos")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
        .onAppear { if !Caminho.eu.convite.isEmpty { recebi = true } }.onChange(of: Caminho.eu.convite) { _, v in if !v.isEmpty { recebi = true } }
        .task { await g.liga(); await g.renova() }.refreshable { g.acorda(); try? await Task.sleep(for: .seconds(1)); await g.renova() }
        .sheet(item: $convite) { Convida(c: $0) }.sheet(isPresented: $recebi) { Recebe() }.sheet(item: $manda) { MandaPlaylist(a: $0) }
        .alert(tr("New playlist with \(nova?.nome ?? "")", "Playlist nova com \(nova?.nome ?? "")"), isPresented: Binding(get: { nova != nil }, set: { if !$0 { nova = nil } }), presenting: nova) { a in
            TextField(tr("Name", "Nome"), text: $nome); Button(tr("Create", "Criar")) { let n = nome.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Task { if let i = await g.novaLista(n, com: a.id, []) { Caminho.eu.vai(.listaJunto(i)) } } } }; Button(tr("Cancel", "Cancelar"), role: .cancel) {}
        }
        .confirmationDialog(tr("End your friendship with \(desfaz?.nome ?? "")?", "Desfazer a amizade com \(desfaz?.nome ?? "")?"), isPresented: Binding(get: { desfaz != nil }, set: { if !$0 { desfaz = nil } }), titleVisibility: .visible, presenting: desfaz) { a in Button(tr("End friendship", "Desfazer a amizade"), role: .destructive) { g.desfaz(a.id) } } message: { _ in Text(tr("The playlists you sent each other disappear from both devices.", "As playlists que um mandou pro outro somem dos dois aparelhos.")) }
    }
    private func chama() { fazendo = true; Task { if let v = await Amigos.eu.convite() { convite = Convite(v: v) }; fazendo = false } }
    private var comeco: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(tr("Listen together with a friend", "Ouça junto com um amigo")).font(.geist(26, 700)).tracking(-0.5)
            ponto("headphones", tr("Same song, same second", "A mesma música, no mesmo segundo"), tr("Either of you can pause, skip or add to the queue.", "Qualquer um pausa, pula ou põe na fila."))
            ponto("playlist", tr("Playlists for two", "Playlists a dois"), tr("Each one adds their own songs, and both can play them.", "Cada um põe as suas, e os dois ouvem tudo."))
            ponto("link-simple", tr("Straight from one to the other", "Direto de um pro outro"), tr("Encrypted, with no account and no company in the middle.", "Cifrado, sem conta e sem empresa no meio."))
        }.padding(.horizontal, margem).padding(.top, 18).padding(.bottom, 12)
    }
    private func ponto(_ i: String, _ t: String, _ s: String) -> some View { HStack(alignment: .top, spacing: 14) { Ic(i, 22).frame(width: 44, height: 44).background(Color.chapa, in: .circle); VStack(alignment: .leading, spacing: 3) { Text(t).font(.geist(16.5, 600)); Text(s).font(.geist(14.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }.padding(.top, 2) } }
    private var meOuvem: some View {
        let g = Amigos.eu, n = g.com.map(g.chama).joined(separator: ", ")
        return HStack(spacing: 12) { Ic("headphones", 20); Text(tr("\(n) listening with you", "\(n) ouvindo com você")).font(.geist(15, 550)).lineLimit(2); Spacer(); Button(tr("End", "Encerrar")) { g.encerra() }.font(.geist(14.5, 600)).padding(.horizontal, 14).frame(height: 36).background(.white.opacity(0.16), in: .capsule).buttonStyle(Toque()) }.padding(.horizontal, 16).padding(.vertical, 12).background(Color.chapa, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).padding(.horizontal, margem)
    }
    private var regras: some View {
        let g = Amigos.eu
        return VStack(alignment: .leading, spacing: 0) {
            Cabeca(t: tr("What they can do", "O que eles podem")).padding(.bottom, 8)
            VStack(spacing: 0) {
                chave(tr("See what I'm playing", "Ver o que estou ouvindo"), g.mostra) { g.poeMostra($0) }; Traco(recuo: 16)
                chave(tr("Listen along with me", "Ouvir junto comigo"), g.empresta) { g.poeEmpresta($0) }; Traco(recuo: 16)
                chave(tr("Browse my library", "Abrir minha biblioteca"), g.estante) { g.poeEstante($0) }
                if !g.esconde.isEmpty { Traco(recuo: 16); NavigationLink(value: Rota.escondidas) { HStack { Text(tr("Hidden from friends", "Escondido dos amigos")); Spacer(); Text("\(g.esconde.count)").foregroundStyle(Color.t2); Ic("caret-right", 13).foregroundStyle(Color.t3) }.padding(.horizontal, 16).frame(height: 52).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.99)) }
            }.background(Color.chapa, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).padding(.horizontal, margem)
            Text(tr("To hide a song or an artist, press and hold it.", "Pra esconder uma música ou um artista, segure o dedo nele.")).font(.geist(13)).foregroundStyle(Color.t2).padding(.horizontal, margem + 16).padding(.top, 8)
        }
    }
    private func chave(_ t: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View { Toggle(t, isOn: Binding(get: { v }, set: f)).tint(.green).padding(.horizontal, 16).frame(height: 52) }
}

/// Um amigo: o que ele ouve agora e o que dá pra fazer.
private struct CartaoAmigo: View {
    let a: Amigo, desfaz, manda, nova: () -> Void
    var body: some View {
        let g = Amigos.eu, aqui = g.junto == a.id
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                if let x = a.agora { Capa(c: x.c, lado: 58, raio: 9) } else { Inicial(c: String(a.nome.prefix(1)), lado: 58) }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) { Text(a.nome).font(.geist(17, 650)).lineLimit(1); if a.vivo { Circle().fill(Color(hex: "#7ddc9a")).frame(width: 7, height: 7).accessibilityLabel(tr("Online", "Ligado agora")) } }
                    if let x = a.agora { Text(x.t).font(.geist(14.5, 500)).foregroundStyle(.white.opacity(0.9)).lineLimit(1); Text(x.toca ? x.a : tr("Paused", "Pausado") + ", " + x.a).font(.geist(13)).foregroundStyle(Color.t2).lineLimit(1) }
                    else { Text(a.vivo ? tr("Nothing playing", "Nada tocando") : a.visto > 0 ? tr("Last seen \(haQuanto(a.visto))", "Visto \(haQuanto(a.visto))") : tr("Hasn't connected yet", "Ainda não se conectou")).font(.geist(14)).foregroundStyle(Color.t2).lineLimit(1) }
                }
                Spacer(minLength: 0)
                Menu {
                    Section { Button(action: manda) { Label { Text(tr("Send a playlist", "Mandar uma playlist")) } icon: { Image("export") } }; Button(action: nova) { Label { Text(tr("New playlist for two", "Playlist nova a dois")) } icon: { Image("playlist") } } }
                    Button(role: .destructive, action: desfaz) { Label { Text(tr("End friendship", "Desfazer a amizade")) } icon: { Image("user") } }
                } label: { Ic("dots-three", 24).frame(width: 40, height: 44, alignment: .trailing).contentShape(Rectangle()) }.accessibilityLabel(tr("More", "Mais"))
            }
            if let x = a.agora, x.d > 0 { TimelineView(.periodic(from: .now, by: 1)) { _ in GeometryReader { q in ZStack(alignment: .leading) { Capsule().fill(.white.opacity(0.16)); Capsule().fill(.white.opacity(0.8)).frame(width: q.size.width * min(1, x.seg / x.d)) } }.frame(height: 3) } }
            if aqui || a.vivo {
                if aqui || a.junto || a.estante {
                    HStack(spacing: 10) {
                        if aqui { Largo(ic: "x", t: tr("Leave", "Sair"), alto: 42) { g.sai() } }
                        else if a.junto { Largo(ic: "headphones", t: g.entrando == a.id ? tr("Joining", "Entrando") : tr("Listen along", "Ouvir junto"), cheio: a.agora != nil, alto: 42) { Task { await g.entra(a) } }.disabled(g.entrando != nil) }
                        if a.estante { Largo(ic: "vinyl-record", t: tr("Library", "Biblioteca"), alto: 42) { Caminho.eu.vai(.estante(a.id)) }.disabled(!a.vivo).opacity(a.vivo ? 1 : 0.45) }
                    }
                }
                if !aqui, !a.junto || !a.estante { nota(a.junto ? tr("\(a.nome) keeps the library private.", "\(a.nome) deixa a biblioteca fechada.") : a.estante ? tr("\(a.nome) turned listening along off.", "\(a.nome) desligou o ouvir junto.") : tr("\(a.nome) turned listening along and the library off.", "\(a.nome) desligou o ouvir junto e a biblioteca.")) }
            } else { nota(tr("Overtone is closed on their device. Listening along and the library come back when they open it.", "O Overtone está fechado no aparelho dele. Ouvir junto e a biblioteca voltam quando ele abrir.")) }
        }.padding(16).background(Color.chapa, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.horizontal, margem)
    }
    private func nota(_ t: String) -> some View { Text(t).font(.geist(13.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
}
/// Um convite aceito que ainda espera o amigo abrir o app.
private struct Esperando: View {
    let larga: () -> Void
    var body: some View { HStack(spacing: 14) { Ic("link-simple", 22).frame(width: 44, height: 44).background(.white.opacity(0.08), in: .circle); VStack(alignment: .leading, spacing: 3) { Text(tr("Waiting for your friend", "Esperando o seu amigo")).font(.geist(16, 600)); Text(tr("You connect when you both have Overtone open.", "Vocês se ligam quando os dois abrirem o Overtone.")).font(.geist(13.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0); Button(tr("Cancel", "Cancelar"), action: larga).font(.geist(14.5, 600)).buttonStyle(Toque()) }.padding(16).background(Color.chapa, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.horizontal, margem) }
}
private struct LinhaLista: View {
    let x: ListaJunto
    var body: some View { NavigationLink(value: Rota.listaJunto(x.id)) { Uma(l: x.l.map(\.m), t: x.n, s: tr("With \(x.com.map(Amigos.eu.chama).joined(separator: ", "))", "Com \(x.com.map(Amigos.eu.chama).joined(separator: ", "))") + ", " + (x.l.count == 1 ? tr("1 song", "1 música") : tr("\(x.l.count) songs", "\(x.l.count) músicas"))) }.buttonStyle(Toque(escala: 0.985)) }
}
private struct LinhaDada: View {
    let d: Dada, minha: Bool
    var body: some View {
        let g = Amigos.eu, q = g.guardando[d.id]
        NavigationLink(value: Rota.dada(d.id)) { Uma(l: d.l, t: d.n, s: q.map { tr("Keeping \($0.0) of \($0.1)", "Guardando \($0.0) de \($0.1)") } ?? (minha ? tr("To \(g.chama(d.quem))", "Pra \(g.chama(d.quem))") + (d.chegou ? "" : tr(", waiting for them to connect", ", esperando ele se conectar")) : tr("From \(g.chama(d.quem)), \(haQuanto(d.em))", "De \(g.chama(d.quem)), \(haQuanto(d.em))")), novo: !minha && d.nova) }.buttonStyle(Toque(escala: 0.985))
    }
}
private struct Uma: View {
    let l: [Musica], t, s: String; var novo = false
    var body: some View { HStack(spacing: 14) { Mosaico(l: l, lado: 56); VStack(alignment: .leading, spacing: 2) { Text(t).font(.geist(16.5, 550)).lineLimit(1); Text(s).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1) }; Spacer(minLength: 0); if novo { Circle().fill(.white).frame(width: 8, height: 8).accessibilityLabel(tr("New", "Nova")) }; Ic("caret-right", 13).foregroundStyle(Color.t3) }.contentShape(Rectangle()).padding(.horizontal, margem) }
}

/// O convite pronto pra mandar.
struct Convite: Identifiable { let v: String; var id: String { v }
    var texto: String { tr("Join me on Overtone. Copy this message, open Friends in Overtone and choose \"I got an invite\":\n\(v)", "Vem ouvir comigo no Overtone. Copie esta mensagem, abra Amigos no Overtone e escolha \"Recebi um convite\":\n\(v)") }
}
private struct Convida: View {
    let c: Convite
    @Environment(\.dismiss) private var fecha
    @State private var copiou = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Your invite is ready", "O convite está pronto")).font(.geist(22, 700)); Text(tr("Send it to one person. It works once, for one day. You connect when you both have Overtone open.", "Mande pra uma pessoa. Ele vale uma vez, por um dia. Vocês se ligam quando os dois estiverem com o Overtone aberto.")).font(.geist(15)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            ShareLink(item: c.texto) { HStack(spacing: 8) { Ic("export", 18); Text(tr("Send invite", "Mandar o convite")).font(.geist(16.5, 600)) }.foregroundStyle(.black.opacity(0.88)).frame(maxWidth: .infinity).frame(height: 50).background(.white, in: RoundedRectangle(cornerRadius: 13, style: .continuous)) }.buttonStyle(Toque(escala: 0.97))
            Largo(ic: copiou ? "check" : "link-simple", t: copiou ? tr("Copied", "Copiado") : tr("Copy", "Copiar"), alto: 50) { UIPasteboard.general.setItems([["public.utf8-plain-text": c.texto]], options: [.expirationDate: Date.now.addingTimeInterval(86400)]); copiou = true }
        }.padding(24).padding(.top, 8).presentationDetents([.height(300)]).presentationDragIndicator(.visible).modifier(FolhaNaCor()).onChange(of: Amigos.eu.l.count) { _, _ in fecha() }
    }
}
private struct Recebe: View {
    @Environment(\.dismiss) private var fecha
    @State private var t = Caminho.eu.convite
    @State private var erro = ""
    @State private var indo = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Paste the invite", "Cole o convite")).font(.geist(22, 700)); Text(tr("The whole message works too. If your friend is away, the invite waits for them.", "Pode ser a mensagem inteira. Se o seu amigo não estiver com o app aberto, o convite espera por ele.")).font(.geist(15)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) { TextField("overtone:", text: $t).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.go).onSubmit(entra).padding(.horizontal, 14).frame(height: 50).background(Color.chapa, in: RoundedRectangle(cornerRadius: 13, style: .continuous)); PasteButton(payloadType: String.self) { l in if let v = l.first { DispatchQueue.main.async { t = v; entra() } } }.labelStyle(.iconOnly).tint(.white.opacity(0.2)) }
            if !erro.isEmpty { Text(erro).font(.geist(14)).foregroundStyle(Color(hex: "#ff9b8a")).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 8); Largo(ic: "", t: indo ? tr("Connecting", "Conectando") : tr("Become friends", "Virar amigo"), cheio: true, alto: 50, faz: entra).disabled(indo || t.isEmpty).opacity(t.isEmpty ? 0.5 : 1)
        }.padding(24).padding(.top, 8).presentationDetents([.height(320)]).presentationDragIndicator(.visible).modifier(FolhaNaCor()).onDisappear { Caminho.eu.convite = "" }
    }
    private func entra() { if indo || t.isEmpty { return }; indo = true; erro = ""; Task { await Amigos.eu.liga(); do { try await Amigos.eu.aceita(t); fecha() } catch { erro = Casa.motivo(error) }; indo = false } }
}
/// Escolher uma playlist minha, ou as favoritas, e mandar pra alguém.
struct MandaPlaylist: View {
    let a: Amigo; var pronta: (String, [Musica])? = nil
    @Environment(\.dismiss) private var fecha
    @State private var quem: (String, [Musica])?
    @State private var msg = ""
    @State private var pode = true
    var body: some View {
        let ac = Acervo.eu
        NavigationStack {
            Group {
                if let q = quem ?? pronta {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 14) { Mosaico(l: q.1, lado: 72); VStack(alignment: .leading, spacing: 3) { Text(q.0).font(.geist(18, 650)).lineLimit(2); Text(quanto(q.1)).font(.geist(14)).foregroundStyle(Color.t2) } }
                        TextField(tr("Say something (optional)", "Escreva algo (se quiser)"), text: $msg, axis: .vertical).lineLimit(2...4).padding(14).background(Color.chapa, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        Toggle(tr("They can keep it on their device", "Pode guardar no aparelho dele"), isOn: $pode).tint(.green); Text(pode ? tr("The songs stay locked inside their Overtone. They never become loose files.", "As músicas ficam trancadas no Overtone dele. Nunca viram arquivos soltos.") : tr("It plays only while your device is on.", "Só toca enquanto o seu aparelho estiver ligado.")).font(.geist(13.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true)
                        Spacer(); Largo(ic: "export", t: tr("Send to \(a.nome)", "Mandar pra \(a.nome)"), cheio: true, alto: 50) { Amigos.eu.da(q.1, q.0, msg, pra: a.id, pode: pode); fecha() }
                    }.padding(24)
                } else {
                    List {
                        if !ac.favoritas.isEmpty { linha(tr("Favorite songs", "Favoritas"), ac.m(ac.ordemFav.reversed())) }
                        ForEach(ac.playlists.filter { !ac.m($0.l).isEmpty }) { p in linha(p.n, ac.m(p.l)) }
                    }.listStyle(.plain).scrollContentBackground(.hidden)
                }
            }.navigationTitle(tr("Send a playlist", "Mandar uma playlist")).navigationBarTitleDisplayMode(.inline).background(Color.clear)
        }.presentationDetents([.large]).presentationDragIndicator(.visible).modifier(FolhaNaCor())
    }
    private func linha(_ n: String, _ l: [Musica]) -> some View { Button { quem = (n, l) } label: { HStack(spacing: 14) { Mosaico(l: l, lado: 52); VStack(alignment: .leading, spacing: 2) { Text(n).font(.geist(16.5, 500)).lineLimit(1); Text(quanto(l)).font(.geist(13)).foregroundStyle(Color.t2) }; Spacer() }.contentShape(Rectangle()) }.buttonStyle(.plain).listRowInsets(EdgeInsets(top: 6, leading: margem, bottom: 6, trailing: margem)).listRowBackground(Color.clear).listRowSeparator(.hidden) }
}

/// A folha que sobe na cor da página de trás, em vez do cinza do sistema.
struct FolhaNaCor: ViewModifier {
    @State private var tom: Tom?
    func body(content: Content) -> some View { let c = Tocador.eu.atual?.c ?? "", t = c.isEmpty ? Cores.eu.tom[Caminho.eu.aba] ?? Tom() : tom ?? Capas.eu.tomJa(c); content.task(id: c) { tom = c.isEmpty ? nil : await Capas.eu.tom(c) }.presentationBackground { LinearGradient(colors: [t.fundo, t.baixo], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }.foregroundStyle(.white) }
}

/// Uma playlist feita a dois.
struct PaginaListaJunto: View {
    let id: String
    @State private var apaga = false
    @State private var escolhe = false
    var body: some View {
        let g = Amigos.eu
        if let x = g.listas.first(where: { $0.id == id }) {
            let l = x.l.map(\.m)
            ScrollView {
                VStack(spacing: 16) { Mosaico(l: l, lado: 200).shadow(color: .black.opacity(0.35), radius: 22, y: 12); VStack(spacing: 4) { Text(x.n).font(.geist(22, 700)).multilineTextAlignment(.center); Text([tr("With \(x.com.map(g.chama).joined(separator: ", "))", "Com \(x.com.map(g.chama).joined(separator: ", "))"), l.isEmpty ? "" : quanto(l)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.geist(15)).foregroundStyle(.white.opacity(0.75)).lineLimit(1) }
                    HStack(spacing: 12) { Largo(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(l, de: x.n) }.disabled(l.isEmpty).opacity(l.isEmpty ? 0.5 : 1); Largo(ic: "plus", t: tr("Add songs", "Pôr músicas")) { escolhe = true } } }.padding(.horizontal, margem).padding(.top, 12).padding(.bottom, 18)
                if l.isEmpty { Text(tr("Add the first ones. Your friend sees them right away.", "Ponha as primeiras. O seu amigo vê na hora.")).font(.geist(15)).foregroundStyle(Color.t2).multilineTextAlignment(.center).padding(30) }
                LazyVStack(spacing: 0) { ForEach(Array(x.l.enumerated()), id: \.element.id) { i, o in if i > 0 { Traco() }; Linha(x: o.m, sub: o.m.a + " · " + g.chama(o.quem)) { Tocador.eu.toca(l, i, de: x.n) }.swipeTira(o.quem == g.meuId ? { g.tira(o.id, de: x.id) } : nil) } }.padding(.horizontal, margem).padding(.bottom, 24)
            }.naCor(l.first?.c ?? "").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Menu { Button(role: .destructive) { apaga = true } label: { Label { Text(tr("Remove from this iPhone", "Tirar deste iPhone")) } icon: { Image("trash") } } } label: { Ic("dots-three", 22) }.tint(.white).accessibilityLabel(tr("More", "Mais")) } }
            .confirmationDialog(tr("Remove \(x.n)? Your friend keeps their copy.", "Tirar \(x.n)? O seu amigo continua com a dele."), isPresented: $apaga, titleVisibility: .visible) { Button(tr("Remove", "Tirar"), role: .destructive) { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast(); g.apaga(x) } }
            .sheet(isPresented: $escolhe) { EscolheMusicas { g.poe($0, em: x) } }
        } else { Sumiu() }
    }
}
extension View { @ViewBuilder func swipeTira(_ f: (() -> Void)?) -> some View { if let f { contextMenu { Button(role: .destructive, action: f) { Label { Text(tr("Remove from playlist", "Tirar da playlist")) } icon: { Image("minus-circle") } } } } else { self } } }

/// Procurar e marcar várias músicas de uma vez.
struct EscolheMusicas: View {
    let pronto: ([Musica]) -> Void
    @Environment(\.dismiss) private var fecha
    @State private var q = ""
    @State private var m: [Musica] = []
    @State private var l: [Musica] = []
    var body: some View {
        NavigationStack {
            List(l) { x in let on = m.contains(x); Button { if on { m.removeAll { $0 == x } } else { m.append(x) } } label: { HStack(spacing: 12) { Capa(c: x.c, lado: 46, raio: 6); VStack(alignment: .leading, spacing: 2) { Text(x.t).font(.geist(16, 500)); Text(x.a).font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(minLength: 0); Ic(on ? "check-circle" : "plus-circle", 22).foregroundStyle(on ? .white : Color.t3) }.contentShape(Rectangle()) }.buttonStyle(.plain).listRowInsets(EdgeInsets(top: 5, leading: margem, bottom: 5, trailing: margem)).listRowBackground(Color.clear).listRowSeparator(.hidden).accessibilityAddTraits(on ? .isSelected : []) }
                .listStyle(.plain).scrollContentBackground(.hidden).searchable(text: $q, placement: .navigationBarDrawer(displayMode: .always), prompt: tr("Find a song", "Achar uma música")).navigationTitle(m.isEmpty ? tr("Add songs", "Pôr músicas") : tr("\(m.count) selected", "\(m.count) escolhidas")).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarLeading) { Button(tr("Cancel", "Cancelar")) { fecha() } }; ToolbarItem(placement: .topBarTrailing) { Button(tr("Add", "Pôr")) { pronto(m); fecha() }.disabled(m.isEmpty) } }
                .task(id: q) { try? await Task.sleep(for: .milliseconds(120)); if Task.isCancelled { return }; let a = Acervo.eu; l = q.isEmpty ? (a.m(a.recentes) + a.m(a.ordemFav.reversed()).filter { !a.recentes.contains($0.id) }) : Array(TodasMusicas.arruma(q, "q").prefix(200)) }
        }.presentationDragIndicator(.visible).modifier(FolhaNaCor())
    }
}

/// Uma playlist que um mandou pro outro.
struct PaginaDada: View {
    let id: String
    @State private var apaga = false
    var body: some View {
        let g = Amigos.eu, minha = g.dei.contains { $0.id == id }
        if let d = (g.ganhei + g.dei).first(where: { $0.id == id }) {
            let q = g.guardando[d.id], tudo = d.tem >= d.l.filter(\.deAmigo).count
            ScrollView {
                VStack(spacing: 16) {
                    Mosaico(l: d.l, lado: 200).shadow(color: .black.opacity(0.35), radius: 22, y: 12)
                    VStack(spacing: 5) { Text(d.n).font(.geist(22, 700)).multilineTextAlignment(.center); Text((minha ? tr("To \(g.chama(d.quem))", "Pra \(g.chama(d.quem))") : tr("From \(g.chama(d.quem))", "De \(g.chama(d.quem))")) + " · " + quanto(d.l)).font(.geist(15)).foregroundStyle(.white.opacity(0.75)).lineLimit(1); if !d.msg.isEmpty { Text("\u{201C}\(d.msg)\u{201D}").font(.geist(16, 500)).multilineTextAlignment(.center).padding(.top, 6) } }
                    if !minha, d.pede { VStack(spacing: 10) { HStack(spacing: 12) { Largo(ic: "check", t: tr("Accept", "Aceitar"), cheio: true) { g.responde(d, true) }; Largo(ic: "x", t: tr("No, thanks", "Não quero")) { g.responde(d, false); _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast() } }; Text(tr("Accepting keeps the songs on this iPhone.", "Aceitar guarda as músicas neste iPhone.")).font(.geist(13)).foregroundStyle(Color.t2) } }
                    else { HStack(spacing: 12) { Largo(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(d.l, de: d.n) }; if !minha, d.pode { Largo(ic: tudo ? "check" : "arrow-down", t: q.map { tr("\($0.0) of \($0.1)", "\($0.0) de \($0.1)") } ?? (tudo ? tr("On this iPhone", "Neste iPhone") : tr("Keep", "Guardar"))) { g.guardaAqui(d) }.disabled(tudo || q != nil) } } }
                    if !minha, !d.pode { Text(tr("Listen only: it plays while your friend is online.", "Só pra ouvir: toca enquanto o seu amigo estiver ligado.")).font(.geist(13)).foregroundStyle(Color.t2) }
                }.padding(.horizontal, margem).padding(.top, 12)
                Faixas(l: d.l, de: d.n)
            }.naCor(d.l.first?.c ?? "").navigationBarTitleDisplayMode(.inline).onAppear { if !minha { g.viu(d) } }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Menu { Button(role: .destructive) { apaga = true } label: { Label { Text(minha ? tr("Take it back", "Pegar de volta") : tr("Remove", "Tirar daqui")) } icon: { Image("trash") } } } label: { Ic("dots-three", 22) }.tint(.white).accessibilityLabel(tr("More", "Mais")) } }
            .confirmationDialog(minha ? tr("Take \(d.n) back? It disappears from your friend's device.", "Pegar \(d.n) de volta? Ela some do aparelho do seu amigo.") : tr("Remove \(d.n) from this iPhone?", "Tirar \(d.n) deste iPhone?"), isPresented: $apaga, titleVisibility: .visible) { Button(minha ? tr("Take it back", "Pegar de volta") : tr("Remove", "Tirar"), role: .destructive) { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast(); if minha { g.recolhe(d) } else { g.dispensa(d) } } }
        } else { Sumiu() }
    }
}

/// A biblioteca de um amigo, quando ele deixa.
struct PaginaEstante: View {
    let id: String
    @State private var l: [Musica]?
    @State private var erro = ""
    @State private var q = ""
    var body: some View {
        let g = Amigos.eu, n = g.chama(id), v = (l ?? []).filter { q.isEmpty || ($0.t + " " + $0.a + " " + $0.al).localizedStandardContains(q) }
        ScrollView {
            if !erro.isEmpty { Vazio(ic: "users", t: erro).padding(.top, 90) } else if l == nil { ProgressView().frame(maxWidth: .infinity).padding(.top, 180) } else {
                VStack(spacing: 12) { Dupla { Tocador.eu.toca(v, de: n) } mistura: { Tocador.eu.mistura(v, de: n) }.disabled(v.isEmpty); Text(quanto(v)).font(.geist(14)).foregroundStyle(Color.t2).frame(maxWidth: .infinity, alignment: .leading) }.padding(.horizontal, margem).padding(.top, 8)
                LazyVStack(spacing: 0) { ForEach(Array(v.enumerated()), id: \.element.id) { i, x in if i > 0 { Traco() }; Linha(x: x) { Tocador.eu.toca(v, i, de: n) } } }.padding(.horizontal, margem).padding(.bottom, 24)
            }
        }.navigationTitle(tr("\(n)'s library", "Biblioteca de \(n)")).navigationBarTitleDisplayMode(.inline).searchable(text: $q, prompt: tr("Find in it", "Achar nela")).naCorDeAgora()
        .task { if l == nil { do { l = try await g.estante(de: id).sorted { ($0.a, $0.al, $0.t) < ($1.a, $1.al, $1.t) } } catch { erro = Casa.motivo(error) } } }
    }
}
/// O que os amigos não veem.
struct PaginaEscondidas: View {
    var body: some View {
        let g = Amigos.eu
        List(g.esconde.sorted(), id: \.self) { k in
            let ar = k.hasPrefix("a:"), x = Acervo.eu.porId[k], nome = ar ? String(k.dropFirst(2)) : x?.t ?? tr("A song that left your library", "Uma música que saiu da biblioteca")
            HStack(spacing: 14) { Capa(c: ar ? Acervo.eu.porArtista[nome]?.c ?? "" : x?.c ?? "", lado: 46, raio: ar ? 23 : 6); VStack(alignment: .leading, spacing: 2) { Text(nome).font(.geist(16.5, 500)); Text(ar ? tr("Artist", "Artista") : x?.a ?? "").font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(); Button(tr("Show", "Mostrar")) { g.poeEsconde(k, false) }.font(.geist(14, 600)).padding(.horizontal, 14).frame(height: 34).background(.white.opacity(0.14), in: .capsule).buttonStyle(Toque()) }.listRowInsets(EdgeInsets(top: 6, leading: margem, bottom: 6, trailing: margem)).listRowBackground(Color.clear).listRowSeparator(.hidden)
        }.listStyle(.plain).scrollContentBackground(.hidden).navigationTitle(tr("Hidden from friends", "Escondido dos amigos")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
    }
}
