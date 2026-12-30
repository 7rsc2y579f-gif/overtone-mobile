import SwiftUI

/// Um botão largo, da largura da página ou dividido com outro.
struct Largo: View {
    let ic, t: String; var cheio = false; var alto: CGFloat = 46; let faz: () -> Void
    var body: some View { Button(action: faz) { HStack(spacing: 8) { if !ic.isEmpty { Ic(ic, 17) }; Text(t).font(.geist(15.5, 600)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(cheio ? Color.sobre.opacity(0.88) : .tinto).padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: alto).background(cheio ? Color.tinto : Color.chapa, in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }.buttonStyle(Toque(escala: 0.97)) }
}
/// "agora", "há 2 h", "ontem".
func haQuanto(_ em: Double) -> String { if em <= 0 { return "" }; let d = Date(timeIntervalSince1970: em); if Date.now.timeIntervalSince(d) < 60 { return tr("just now", "agora mesmo") }; let f = RelativeDateTimeFormatter(); f.locale = Locale(identifier: Lingua.en ? "en" : "pt_BR"); f.unitsStyle = .short; return f.localizedString(for: d, relativeTo: .now) }

struct PaginaAmigos: View {
    @State private var recebi = false
    @State private var convite: Convite?
    @State private var fazendo = false
    @State private var nova = false
    /// O que aconteceu enquanto o app estava fechado: fica na tela até a pessoa sair dela.
    @State private var vi = -1.0
    var body: some View {
        let g = Amigos.eu
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !g.erro.isEmpty, !g.ligado { Vazio(ic: "users", t: g.erro).frame(minHeight: 260); Largo(ic: "arrow-clockwise", t: tr("Try again", "Tentar de novo")) { Task { await g.liga() } }.padding(.horizontal, margem) }
                else if !g.ligado { ProgressView().frame(maxWidth: .infinity).padding(.top, 180) }
                else { tudo }
            }.padding(.top, 8).padding(.bottom, 28)
        }.navigationTitle(tr("Friends", "Amigos")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
        .toolbar { if g.ligado, !g.l.isEmpty { ToolbarItemGroup(placement: .topBarTrailing) {
            Menu { Button { chama() } label: { Label { Text(tr("Invite a friend", "Convidar um amigo")) } icon: { Image("link-simple") } }; Button { recebi = true } label: { Label { Text(tr("I got an invite", "Recebi um convite")) } icon: { Image("users") } }; Button { nova = true } label: { Label { Text(tr("New playlist together", "Playlist nova juntos")) } icon: { Image("playlist") } } } label: { Ic("plus", 20) }.tint(Color.tinta).accessibilityLabel(tr("Add", "Pôr"))
            NavigationLink(value: Rota.amigosAjustes) { Ic("sliders-horizontal", 20) }.tint(Color.tinta).accessibilityLabel(tr("What they can do", "O que eles podem"))
        } } }
        .onAppear { if !Caminho.eu.convite.isEmpty { recebi = true } }.onChange(of: Caminho.eu.convite) { _, v in if !v.isEmpty { recebi = true } }
        .task { await g.liga(); await g.renova(); if vi < 0 { vi = g.feedVi } }.refreshable { g.acorda(); try? await Task.sleep(for: .seconds(1)); await g.renova() }
        .onDisappear { if let u = g.feed.map(\.em).max() { g.viuFeed(u) }; vi = -1 }
        .sheet(item: $convite) { Convida(c: $0) }.sheet(isPresented: $recebi) { Recebe() }.sheet(isPresented: $nova) { NovaLista(com: []) }
    }
    private func chama() { if fazendo { return }; fazendo = true; Task { if let v = await Amigos.eu.convite() { convite = Convite(v: v) }; fazendo = false } }
    @ViewBuilder private var tudo: some View {
        let g = Amigos.eu, tocando = g.l.filter { $0.agora != nil }, resto = g.l.filter { $0.agora == nil }, notas = vi < 0 ? [] : Array(g.feed.filter { $0.em > vi }.suffix(5).reversed())
        if let c = g.chamado { Chamado(quem: c.quem, n: c.n) }
        if g.l.isEmpty { comeco } else {
            ForEach(tocando) { AgoraDele(a: $0) }
            if !g.com.isEmpty { meOuvem }
            if !notas.isEmpty { VStack(alignment: .leading, spacing: 0) { Cabeca(t: tr("While you were away", "Enquanto você estava fora")).padding(.bottom, 6); ForEach(notas) { LinhaNota(n: $0) } }.padding(.top, 6) }
            ForEach(resto) { LinhaAmigo(a: $0) }
        }
        ForEach(g.espera, id: \.self) { i in Esperando { g.larga(espera: i) } }
        if g.l.isEmpty { HStack(spacing: 12) { Largo(ic: "link-simple", t: fazendo ? tr("Creating", "Criando") : tr("Invite", "Convidar"), cheio: true) { chama() }.disabled(fazendo); Largo(ic: "users", t: tr("I got an invite", "Recebi um convite")) { recebi = true } }.padding(.horizontal, margem).padding(.top, 2) }
        if !g.ganhei.isEmpty { Cabeca(t: tr("Sent to you", "Mandaram pra você")).padding(.top, 14); ForEach(g.ganhei) { LinhaDada(d: $0, minha: false) } }
        if !g.listas.isEmpty { Cabeca(t: tr("Playlists together", "Playlists juntos")).padding(.top, 14); ForEach(g.listas) { LinhaLista(x: $0) } }
        else if !g.l.isEmpty { Largo(ic: "playlist", t: tr("New playlist together", "Playlist nova juntos")) { nova = true }.padding(.horizontal, margem).padding(.top, 10) }
        if !g.dei.isEmpty { Cabeca(t: tr("Sent by you", "Você mandou")).padding(.top, 14); ForEach(g.dei) { LinhaDada(d: $0, minha: true) } }
    }
    private var comeco: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(tr("Music with your friends", "Música com os seus amigos")).font(.geist(26, 700)).tracking(-0.5)
            ponto("headphones", tr("Same song, same second", "A mesma música, no mesmo segundo"), tr("Either of you can pause, skip or add to the queue.", "Qualquer um pausa, pula ou põe na fila."))
            ponto("playlist", tr("Playlists together", "Playlists juntos"), tr("Each one adds their own songs, and everyone can play them.", "Cada um põe as suas, e todos ouvem tudo."))
            ponto("link-simple", tr("Straight from one to the other", "Direto de um pro outro"), tr("Encrypted, with no account and no company in the middle.", "Cifrado, sem conta e sem empresa no meio."))
        }.padding(.horizontal, margem).padding(.top, 18).padding(.bottom, 12)
    }
    private func ponto(_ i: String, _ t: String, _ s: String) -> some View { HStack(alignment: .top, spacing: 14) { Ic(i, 22).frame(width: 44, height: 44).background(Color.chapa, in: .circle); VStack(alignment: .leading, spacing: 3) { Text(t).font(.geist(16.5, 600)); Text(s).font(.geist(14.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }.padding(.top, 2) } }
    private var meOuvem: some View {
        let g = Amigos.eu, n = g.com.map(g.chama).joined(separator: ", ")
        return HStack(spacing: 12) { Ic("headphones", 20); Text(tr("\(n) listening with you", "\(n) ouvindo com você")).font(.geist(15, 550)).lineLimit(2); Spacer(); Button(tr("End", "Encerrar")) { g.encerra() }.font(.geist(14.5, 600)).padding(.horizontal, 14).frame(height: 36).background(.tinto.opacity(0.16), in: .capsule).buttonStyle(Toque()) }.padding(.horizontal, 16).padding(.vertical, 12).background(Color.chapa, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).padding(.horizontal, margem)
    }
}
/// O que os amigos podem fazer com o que é seu.
struct PaginaAmigosAjustes: View {
    var body: some View { ScrollView { regras.padding(.top, 14).padding(.bottom, 28) }.navigationTitle(tr("Friends", "Amigos")).navigationBarTitleDisplayMode(.inline).naCorDeAgora() }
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
/// Um amigo ouvindo agora: a capa grande, a música andando e o botão de entrar.
private struct AgoraDele: View {
    let a: Amigo
    var body: some View {
        let g = Amigos.eu, aqui = g.junto == a.id, x = a.agora
        VStack(spacing: 14) {
            Button { Caminho.eu.vai(.amigo(a.id)) } label: { HStack(spacing: 16) {
                Capa(c: x?.c ?? "", lado: 104, raio: 11)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) { Cara(id: a.id, lado: 24); Text(a.nome).font(.geist(14.5, 600)).foregroundStyle(.tinto.opacity(0.85)).lineLimit(1) }.padding(.bottom, 4)
                    Text(x?.t ?? "").font(.geist(18, 650)).lineLimit(2).multilineTextAlignment(.leading); Text((x?.toca == true ? "" : tr("Paused, ", "Pausado, ")) + (x?.a ?? "")).font(.geist(14.5)).foregroundStyle(Color.t2).lineLimit(1)
                }; Spacer(minLength: 0)
            }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985))
            if let x, x.d > 0 { TimelineView(.periodic(from: .now, by: 1)) { _ in GeometryReader { q in ZStack(alignment: .leading) { Capsule().fill(.tinto.opacity(0.16)); Capsule().fill(.tinto.opacity(0.8)).frame(width: q.size.width * min(1, x.seg / x.d)) } }.frame(height: 3) } }
            HStack(spacing: 10) {
                if aqui { Largo(ic: "x", t: tr("Leave", "Sair"), alto: 42) { g.sai() } } else if a.junto { Largo(ic: "headphones", t: g.entrando == a.id ? tr("Joining", "Entrando") : tr("Listen along", "Ouvir junto"), cheio: true, alto: 42) { Task { await g.entra(a) } }.disabled(g.entrando != nil) }
                Largo(ic: "chat-centered-dots", t: tr("Chat", "Conversa"), alto: 42) { Caminho.eu.vai(.conversa(a.id)) }.overlay(alignment: .topTrailing) { if g.naoLidas(a.id) > 0 { Circle().fill(.tinto).frame(width: 9, height: 9).padding(8) } }
            }
        }.padding(16).background(Color.chapa, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).padding(.horizontal, margem)
    }
}
/// Um amigo que não está ouvindo nada agora: a última que ele ouviu.
private struct LinhaAmigo: View {
    let a: Amigo
    var body: some View {
        let n = Amigos.eu.naoLidas(a.id)
        NavigationLink(value: Rota.amigo(a.id)) { HStack(spacing: 14) {
            Cara(id: a.id, lado: 52).overlay(alignment: .bottomTrailing) { if a.vivo { Circle().fill(Color(hex: "#7ddc9a")).frame(width: 11, height: 11).overlay { Circle().stroke(.black.opacity(0.5), lineWidth: 2) }.accessibilityLabel(tr("Online", "Ligado agora")) } }
            VStack(alignment: .leading, spacing: 3) { Text(a.nome).font(.geist(16.5, 600)).lineLimit(1); if a.nega { Text(tr("Needs a new invite", "Precisa de um convite novo")).font(.geist(14)).foregroundStyle(Color.t2) } else { EstadoAmigo(a: a) } }
            Spacer(minLength: 0); if n > 0 { Button { Caminho.eu.vai(.conversa(a.id)) } label: { Text("\(n)").font(.geist(13, 700)).foregroundStyle(.sobre.opacity(0.85)).frame(minWidth: 24, minHeight: 24).background(.tinto, in: .capsule) }.accessibilityLabel(tr("\(n) new messages", "\(n) mensagens novas")) }
            else if let u = a.ult { Capa(c: u.c, lado: 40, raio: 6) }
        }.contentShape(Rectangle()).padding(.horizontal, margem).padding(.vertical, 2) }.buttonStyle(Toque(escala: 0.985))
    }
}
private struct LinhaNota: View {
    let n: Nota
    var body: some View {
        let g = Amigos.eu, l = g.listas.first { $0.id == n.lista }?.n ?? ""
        let t = n.k == "playlist" ? tr("made you a playlist: \(n.t)", "fez uma playlist pra você: \(n.t)") : n.k == "grupo" ? tr("added you to \(l)", "chamou você pra \(l)") : n.k == "pos" ? (n.n > 1 ? tr("added \(n.n) songs to \(l)", "pôs \(n.n) músicas em \(l)") : tr("added \(n.t) to \(l)", "pôs \(n.t) em \(l)")) : tr("in \(l): \(n.t)", "em \(l): \(n.t)")
        Button { if !l.isEmpty { Caminho.eu.vai(.listaJunto(n.lista)) } } label: { HStack(spacing: 12) { Cara(id: n.quem, lado: 32); (Text(g.chama(n.quem)).fontWeight(.semibold) + Text(" " + t).foregroundStyle(Color.t2)).font(.geist(14.5)).lineLimit(2).multilineTextAlignment(.leading); Spacer(minLength: 6); Text(haQuanto(n.em)).font(.geist(12.5)).foregroundStyle(Color.t2) }.padding(.horizontal, margem).padding(.vertical, 7).contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985))
    }
}
/// Alguém tocou uma playlist do grupo e chamou.
private struct Chamado: View {
    let quem, n: String
    var body: some View { HStack(spacing: 14) { Cara(id: quem, lado: 44); Text(tr("\(Amigos.eu.chama(quem)) is playing \(n)", "\(Amigos.eu.chama(quem)) está ouvindo \(n)")).font(.geist(15.5, 600)).lineLimit(2); Spacer(minLength: 0); Button(tr("Join", "Entrar")) { Amigos.eu.atende() }.font(.geist(14.5, 600)).foregroundStyle(.sobre.opacity(0.88)).padding(.horizontal, 16).frame(height: 38).background(.tinto, in: .capsule).buttonStyle(Toque()); Button { Amigos.eu.chamado = nil } label: { Ic("x", 14).frame(width: 30, height: 38) }.accessibilityLabel(tr("Dismiss", "Dispensar")) }.padding(14).background(Color.chapa, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.horizontal, margem) }
}
/// Um convite aceito que ainda espera o amigo abrir o app.
private struct Esperando: View {
    let larga: () -> Void
    var body: some View { HStack(spacing: 14) { Ic("link-simple", 22).frame(width: 44, height: 44).background(.tinto.opacity(0.08), in: .circle); VStack(alignment: .leading, spacing: 3) { Text(tr("Waiting for your friend", "Esperando o seu amigo")).font(.geist(16, 600)); Text(tr("You connect when you both have Overtone open.", "Vocês se ligam quando os dois abrirem o Overtone.")).font(.geist(13.5)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }; Spacer(minLength: 0); Button(tr("Cancel", "Cancelar"), action: larga).font(.geist(14.5, 600)).buttonStyle(Toque()) }.padding(16).background(Color.chapa, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.horizontal, margem) }
}
struct LinhaLista: View {
    let x: ListaJunto
    var body: some View {
        let g = Amigos.eu, n = x.novas(g.meuId).count
        NavigationLink(value: Rota.listaJunto(x.id)) { HStack(spacing: 14) {
            if x.foto.isEmpty { Mosaico(l: x.l.map(\.m), lado: 60) } else { Capa(c: "am:" + x.foto, lado: 60, raio: 8) }
            VStack(alignment: .leading, spacing: 5) { Text(x.n).font(.geist(16.5, 600)).lineLimit(1); HStack(spacing: 8) { Caras(ids: x.gente.map(\.id).filter { $0 != g.meuId }, lado: 20); Text(n > 0 ? (n == 1 ? tr("1 new", "1 nova") : tr("\(n) new", "\(n) novas")) : x.l.count == 1 ? tr("1 song", "1 música") : tr("\(x.l.count) songs", "\(x.l.count) músicas")).font(.geist(13.5, n > 0 ? 600 : 400)).foregroundStyle(n > 0 ? .tinto : Color.t2) } }
            Spacer(minLength: 0); Ic("caret-right", 13).foregroundStyle(Color.t3)
        }.contentShape(Rectangle()).padding(.horizontal, margem) }.buttonStyle(Toque(escala: 0.985))
    }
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
    var body: some View { HStack(spacing: 14) { Mosaico(l: l, lado: 56); VStack(alignment: .leading, spacing: 2) { Text(t).font(.geist(16.5, 550)).lineLimit(1); Text(s).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1) }; Spacer(minLength: 0); if novo { Circle().fill(.tinto).frame(width: 8, height: 8).accessibilityLabel(tr("New", "Nova")) }; Ic("caret-right", 13).foregroundStyle(Color.t3) }.contentShape(Rectangle()).padding(.horizontal, margem) }
}

/// O convite pronto pra mandar.
struct Convite: Identifiable { let v: String; var id: String { v }
    var texto: String { tr("Join me on Overtone. Copy this message, open Friends in Overtone and choose \"I got an invite\":\n\(v)", "Vem ouvir comigo no Overtone. Copie esta mensagem, abra Amigos no Overtone e escolha \"Recebi um convite\":\n\(v)") }
}
struct Convida: View {
    let c: Convite; var grupo = false
    @Environment(\.dismiss) private var fecha
    @State private var copiou = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Your invite is ready", "O convite está pronto")).font(.geist(22, 700)); Text(grupo ? tr("Anyone who opens it within a day joins this playlist and becomes your friend here.", "Quem abrir em até um dia entra nesta playlist e vira seu amigo aqui.") : tr("Send it to one person. It works once, for one day. You connect when you both have Overtone open.", "Mande pra uma pessoa. Ele vale uma vez, por um dia. Vocês se ligam quando os dois estiverem com o Overtone aberto.")).font(.geist(15)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            ShareLink(item: c.texto) { HStack(spacing: 8) { Ic("export", 18); Text(tr("Send invite", "Mandar o convite")).font(.geist(16.5, 600)) }.foregroundStyle(.sobre.opacity(0.88)).frame(maxWidth: .infinity).frame(height: 50).background(.tinto, in: RoundedRectangle(cornerRadius: 13, style: .continuous)) }.buttonStyle(Toque(escala: 0.97))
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
            HStack(spacing: 10) { TextField("overtone:", text: $t).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.go).onSubmit(entra).padding(.horizontal, 14).frame(height: 50).background(Color.chapa, in: RoundedRectangle(cornerRadius: 13, style: .continuous)); PasteButton(payloadType: String.self) { l in if let v = l.first { DispatchQueue.main.async { t = v; entra() } } }.labelStyle(.iconOnly).tint(.tinto.opacity(0.2)) }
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
    func body(content: Content) -> some View { let c = Tocador.eu.atual?.c ?? "", t = c.isEmpty ? Cores.eu.tom[Caminho.eu.aba] ?? Tom() : tom ?? Capas.eu.tomJa(c); content.task(id: c) { tom = c.isEmpty ? nil : await Capas.eu.tom(c) }.presentationBackground { LinearGradient(colors: [t.fundo, t.baixo], startPoint: .top, endPoint: .bottom).ignoresSafeArea() }.foregroundStyle(.tinto) }
}


/// Procurar e marcar várias músicas de uma vez.
struct EscolheMusicas: View {
    let pronto: ([Musica]) -> Void
    @Environment(\.dismiss) private var fecha
    @State private var q = ""
    @State private var m: [Musica] = []
    @State private var l: [Musica] = []
    var body: some View {
        NavigationStack {
            List(l) { x in let on = m.contains(x); Button { if on { m.removeAll { $0 == x } } else { m.append(x) } } label: { HStack(spacing: 12) { Capa(c: x.c, lado: 46, raio: 6); VStack(alignment: .leading, spacing: 2) { Text(x.t).font(.geist(16, 500)); Text(x.a).font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(minLength: 0); Ic(on ? "check-circle" : "plus-circle", 22).foregroundStyle(on ? .tinto : Color.t3) }.contentShape(Rectangle()) }.buttonStyle(.plain).listRowInsets(EdgeInsets(top: 5, leading: margem, bottom: 5, trailing: margem)).listRowBackground(Color.clear).listRowSeparator(.hidden).accessibilityAddTraits(on ? .isSelected : []) }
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
                    VStack(spacing: 5) { Text(d.n).font(.geist(22, 700)).multilineTextAlignment(.center); Text((minha ? tr("To \(g.chama(d.quem))", "Pra \(g.chama(d.quem))") : tr("From \(g.chama(d.quem))", "De \(g.chama(d.quem))")) + " · " + quanto(d.l)).font(.geist(15)).foregroundStyle(.tinto.opacity(0.75)).lineLimit(1); if !d.msg.isEmpty { Text("\u{201C}\(d.msg)\u{201D}").font(.geist(16, 500)).multilineTextAlignment(.center).padding(.top, 6) } }
                    if !minha, d.pede { VStack(spacing: 10) { HStack(spacing: 12) { Largo(ic: "check", t: tr("Accept", "Aceitar"), cheio: true) { g.responde(d, true) }; Largo(ic: "x", t: tr("No, thanks", "Não quero")) { g.responde(d, false); _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast() } }; Text(tr("Accepting keeps the songs on this iPhone.", "Aceitar guarda as músicas neste iPhone.")).font(.geist(13)).foregroundStyle(Color.t2) } }
                    else { HStack(spacing: 12) { Largo(ic: "play-fill", t: tr("Play", "Tocar"), cheio: true) { Tocador.eu.toca(d.l, de: d.n) }; if !minha, d.pode { Largo(ic: tudo ? "check" : "arrow-down", t: q.map { tr("\($0.0) of \($0.1)", "\($0.0) de \($0.1)") } ?? (tudo ? tr("On this iPhone", "Neste iPhone") : tr("Keep", "Guardar"))) { g.guardaAqui(d) }.disabled(tudo || q != nil) } } }
                    if !minha, !d.pode { Text(tr("Listen only: it plays while your friend is online.", "Só pra ouvir: toca enquanto o seu amigo estiver ligado.")).font(.geist(13)).foregroundStyle(Color.t2) }
                }.padding(.horizontal, margem).padding(.top, 12)
                Faixas(l: d.l, de: d.n)
            }.naCor(d.l.first?.c ?? "").navigationBarTitleDisplayMode(.inline).onAppear { if !minha { g.viu(d) } }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Menu { Button(role: .destructive) { apaga = true } label: { Label { Text(minha ? tr("Take it back", "Pegar de volta") : tr("Remove", "Tirar daqui")) } icon: { Image("trash") } } } label: { Ic("dots-three", 22) }.tint(Color.tinta).accessibilityLabel(tr("More", "Mais")) } }
            .confirmationDialog(minha ? tr("Take \(d.n) back? It disappears from your friend's device.", "Pegar \(d.n) de volta? Ela some do aparelho do seu amigo.") : tr("Remove \(d.n) from this iPhone?", "Tirar \(d.n) deste iPhone?"), isPresented: $apaga, titleVisibility: .visible) { Button(minha ? tr("Take it back", "Pegar de volta") : tr("Remove", "Tirar"), role: .destructive) { _ = Caminho.eu.pilhas[Caminho.eu.aba]?.popLast(); if minha { g.recolhe(d) } else { g.dispensa(d) } } }
        } else { Sumiu() }
    }
}

/// O que os amigos não veem.
struct PaginaEscondidas: View {
    var body: some View {
        let g = Amigos.eu
        List(g.esconde.sorted(), id: \.self) { k in
            let ar = k.hasPrefix("a:"), x = Acervo.eu.porId[k], nome = ar ? String(k.dropFirst(2)) : x?.t ?? tr("A song that left your library", "Uma música que saiu da biblioteca")
            HStack(spacing: 14) { Capa(c: ar ? Acervo.eu.porArtista[nome]?.c ?? "" : x?.c ?? "", lado: 46, raio: ar ? 23 : 6); VStack(alignment: .leading, spacing: 2) { Text(nome).font(.geist(16.5, 500)); Text(ar ? tr("Artist", "Artista") : x?.a ?? "").font(.geist(13.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(); Button(tr("Show", "Mostrar")) { g.poeEsconde(k, false) }.font(.geist(14, 600)).padding(.horizontal, 14).frame(height: 34).background(.tinto.opacity(0.14), in: .capsule).buttonStyle(Toque()) }.listRowInsets(EdgeInsets(top: 6, leading: margem, bottom: 6, trailing: margem)).listRowBackground(Color.clear).listRowSeparator(.hidden)
        }.listStyle(.plain).scrollContentBackground(.hidden).navigationTitle(tr("Hidden from friends", "Escondido dos amigos")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
    }
}
