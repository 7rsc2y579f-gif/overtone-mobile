import PhotosUI
import SwiftUI

/// Uma linha dos ajustes: o desenho num quadradinho, o nome e o que está valendo.
private struct LinhaAjuste: View {
    let ic, t: String; var v = ""
    var body: some View { HStack(spacing: 14) { if !Epoca.on { Ic(ic, 19).frame(width: 32, height: 32).placa(0.14, .cartao(9)) }; Text(t).lineLimit(1); Spacer(minLength: 8); if !v.isEmpty { Text(v).font(.geist(Epoca.on ? 16 : 15)).foregroundStyle(Color.t2).lineLimit(1).contentTransition(.numericText()) } }.frame(minHeight: Epoca.on ? 38 : 34) }
}
private extension View {
    /// O jeito de todas as páginas de ajustes: vidro escuro sobre a cor da página.
    func ajustes(_ t: String) -> some View { emGrupos().contentMargins(.top, Epoca.on ? 18 : nil, for: .scrollContent).navigationTitle(t).navigationBarTitleDisplayMode(.inline).textCase(nil).naCorDeAgora() }
}
private func alto(_ t: String) -> some View { TituloGrupo(t: t) }
private func pe(_ t: String) -> some View { Text(t).font(.geist(13)).foregroundStyle(Color.t2) }

struct Ajustes: View { var body: some View { if Epoca.on { Conta84() } else { AjusteTudo() } } }
/// A Conta do app de 2015: quem é, duas linhas e as ações em rosa.
private struct Conta84: View {
    @State private var gostos = false
    var body: some View {
        let g = Amigos.eu, nome = Perfil.eu.nome
        Folha { Group {
            Section { NavigationLink(value: Rota.ajuste(.perfil)) { HStack(spacing: 8) { Rosto(lado: 56); Text(nome.isEmpty ? tr("Your name", "Seu nome") : nome).font(.geist(17)).lineLimit(1); Spacer(minLength: 0) }.padding(.vertical, 2) } }
            Section {
                Button { gostos = true } label: { HStack { LinhaAjuste(ic: "heart", t: tr("Choose Artists For You", "Escolher artistas pra você")); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.t3) }.contentShape(Rectangle()) }.buttonStyle(.plain)
                NavigationLink(value: Rota.amigosAjustes) { LinhaAjuste(ic: "users", t: tr("Friends", "Amigos"), v: g.l.isEmpty ? "" : "\(g.l.count)") }
                NavigationLink(value: Rota.ajuste(.tudo)) { LinhaAjuste(ic: "gear-six", t: tr("Settings", "Ajustes")) }
            }
            Section { rosa(tr("Your Month", "Seu mês")) { Caminho.eu.vai(.mes) }; rosa(tr("Turn Into an iPod", "Virar um iPod")) { Ipod.eu.entra() } }
        }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }.listSectionSpacing(36).contentMargins(.top, 16, for: .scrollContent).scrollIndicators(.hidden).ajustes(tr("Account", "Conta")).fullScreenCover(isPresented: $gostos) { TelaGostos() }
            .comBarra { ZStack { NomeBarra(t: tr("Account", "Conta")); HStack { Spacer(); Button { Caminho.eu.aba = Caminho.eu.antes } label: { Text(tr("Done", "Pronto")).font(.geist(17, 550)).foregroundStyle(Color.rosa).frame(height: 44).contentShape(Rectangle()) }.buttonStyle(.plain) } }.padding(.horizontal, 8).frame(height: 44).background { VidroAntigo().ignoresSafeArea(edges: .top) }.overlay(alignment: .bottom) { Rectangle().fill(.tinto.opacity(0.3)).frame(height: 0.5) } }
    }
    private func rosa(_ t: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.geist(17.5)).foregroundStyle(Color.rosa).frame(maxWidth: .infinity, minHeight: 38, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain) }
}
private struct AjusteTudo: View {
    @State private var gostos = false
    @State private var ocupa = ""
    var body: some View {
        let g = Amigos.eu, l = Livros.eu
        Folha { Group {
            if !Epoca.on { Section { CartaoPerfil() } }
            Section {
                NavigationLink(value: Rota.ajuste(.visual)) { LinhaAjuste(ic: "device-mobile", t: tr("Look", "Visual"), v: Epoca.on ? tr("Classic", "Antigo") : "Overtone") }
                if !Epoca.on { Button { Ipod.eu.entra() } label: { HStack(spacing: 14) { Image(systemName: "ipod").font(.system(size: 17)).foregroundStyle(Color(white: 1)).frame(width: Epoca.on ? 29 : 32, height: Epoca.on ? 29 : 32).background(Color(white: Epoca.on ? 0.2 : 0.28), in: RoundedRectangle(cornerRadius: Epoca.on ? 6.5 : 9, style: .continuous)); Text(tr("Turn into an iPod", "Virar um iPod")).foregroundStyle(.tinto); Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.t3) }.frame(minHeight: 34).contentShape(Rectangle()) }.buttonStyle(.plain) }
                NavigationLink(value: Rota.ajuste(.som)) { LinhaAjuste(ic: "speaker-high", t: tr("Sound", "Som"), v: Rede.escolha("qWifi", .original).nome) }
                NavigationLink(value: Rota.ajuste(.capas)) { LinhaAjuste(ic: "vinyl-record", t: tr("Covers", "Capas"), v: Espaco.nome(Espaco.limite)) }
                NavigationLink(value: Rota.ajuste(.livros)) { LinhaAjuste(ic: "book-open", t: "Audiobooks", v: l.temChave ? "" : tr("Add key", "Pôr a chave")) }
            }
            Section {
                if !Epoca.on { Button { gostos = true } label: { LinhaAjuste(ic: "heart", t: tr("Your taste", "Seu gosto")).contentShape(Rectangle()) }.buttonStyle(.plain) }
                if !Epoca.on { NavigationLink(value: Rota.amigos) { LinhaAjuste(ic: "users", t: tr("Friends", "Amigos"), v: g.l.isEmpty ? "" : "\(g.l.count)") }
                NavigationLink(value: Rota.mes) { LinhaAjuste(ic: "headphones", t: tr("Your Month", "Seu mês")) } }
                NavigationLink(value: Rota.descanso) { LinhaAjuste(ic: "moon-stars", t: tr("Resting songs", "Músicas descansando"), v: Habito.eu.dormindo.isEmpty ? "" : "\(Habito.eu.dormindo.count)") }
            }
            Section {
                NavigationLink(value: Rota.ajuste(.espaco)) { LinhaAjuste(ic: "cloud-arrow-down", t: tr("Storage and offline", "Espaço e sem sinal"), v: ocupa) }
                NavigationLink(value: Rota.ajuste(.servidor)) { LinhaAjuste(ic: "plugs-connected", t: tr("Server", "Servidor")) }
                NavigationLink(value: Rota.ajuste(.geral)) { LinhaAjuste(ic: "gear-six", t: tr("Language and more", "Idioma e mais")) }
            }
        }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }
        .listSectionSpacing(Epoca.on ? 36 : 18).ajustes(tr("Settings", "Ajustes")).task { ocupa = Espaco.peso(await Espaco.medidas().total) }.fullScreenCover(isPresented: $gostos) { TelaGostos() }
    }
}

/// A foto e o nome, iguais aos do PC.
private struct CartaoPerfil: View {
    @State private var nome = Perfil.eu.nome
    @State private var foto: PhotosPickerItem?
    @State private var escolhe = false
    @FocusState private var foco: Bool
    var body: some View {
        let p = Perfil.eu
        HStack(spacing: 16) {
            Cardapio {
                Button { escolhe = true } label: { Label { Text(p.foto == nil ? tr("Choose a photo", "Escolher uma foto") : tr("Change photo", "Trocar a foto")) } icon: { Image("camera") } }
                if p.foto != nil { Button(role: .destructive) { p.poeFoto(nil) } label: { Label { Text(tr("Remove photo", "Tirar a foto")) } icon: { Image("trash") } } }
            } label: { Rosto(lado: Epoca.on ? 56 : 72).overlay(alignment: .bottomTrailing) { if !Epoca.on { Ic("camera", 14).foregroundStyle(.sobre.opacity(0.85)).frame(width: 26, height: 26).placa(1, .redondo).offset(x: 3, y: 3) } } }.buttonStyle(.plain).accessibilityLabel(tr("Your photo", "Sua foto"))
            VStack(alignment: .leading, spacing: 3) {
                TextField(tr("Your name", "Seu nome"), text: $nome).font(.geist(Epoca.on ? 18 : 21, Epoca.on ? 400 : 650)).focused($foco).submitLabel(.done).autocorrectionDisabled().onSubmit { p.poeNome(nome) }.onChange(of: nome) { _, v in if v.count > 24 { nome = String(v.prefix(24)) } }
                if !Epoca.on { Text(tr("The same on your PC, and what friends see", "O mesmo do PC, e o que os amigos veem")).font(.geist(13)).foregroundStyle(Color.t2).fixedSize(horizontal: false, vertical: true) }
            }
        }.padding(.vertical, Epoca.on ? 3 : 6)
        .photosPicker(isPresented: $escolhe, selection: $foto, matching: .images)
        .onChange(of: foto) { _, v in guard let v else { return }; Task { if let b = try? await v.loadTransferable(type: Data.self), let i = UIImage(data: b) { p.poeFoto(i) } else { Recado.eu.diz(tr("I couldn't open this photo", "Não consegui abrir essa foto")) }; foto = nil } }
        .onChange(of: foco) { _, v in if !v { p.poeNome(nome) } }.onChange(of: p.nome) { _, v in if !foco { nome = v } }.onDisappear { p.poeNome(nome) }
    }
}

struct PaginaAjuste: View {
    let q: Ajuste
    var body: some View { switch q { case .visual: AjusteVisual(); case .som: AjusteSom(); case .livros: Folha { Group { AjusteLivros() }.listRowBackground(Color.linhaLista) }.ajustes("Audiobooks"); case .capas: AjusteCapas(); case .espaco: AjusteEspaco(); case .geral: AjusteGeral(); case .servidor: AjusteServidor(); case .tudo: AjusteTudo(); case .perfil: Folha { Group { Section { CartaoPerfil() } header: { Text(tr("The name and photo you choose are the same on your PC, and are what friends see.", "O nome e a foto que você escolher são os mesmos do PC, e o que os amigos veem.")).font(.geist(12)).foregroundStyle(Color.t2).textCase(nil).padding(.bottom, 4) } }.listRowBackground(Color.linhaLista).listRowSeparatorTint(Color.risco) }.ajustes(tr("Account", "Conta")) } }
}

private struct AjusteSom: View {
    @AppStorage("qWifi") private var wifi = Qualidade.original
    @AppStorage("qCelular") private var cel = Qualidade.alta
    @AppStorage("qBaixar") private var bai = Qualidade.original
    @AppStorage("parelho") private var parelho = true
    @AppStorage("descanso") private var descanso = true
    var body: some View {
        Folha { Group {
            Section { EscolheAjuste(t: tr("On Wi-Fi", "No Wi-Fi"), l: op, v: $wifi); EscolheAjuste(t: tr("On mobile data", "Nos dados móveis"), l: op, v: $cel); EscolheAjuste(t: tr("Downloads", "Downloads"), l: op, v: $bai) } header: { alto(tr("Quality", "Qualidade")) } footer: { pe(tr("AAC uses much less data than the original.", "O AAC gasta bem menos dados que o original.")) }
            Section {
                NavigationLink(value: Rota.eq) { LabeledContent(tr("Equalizer", "Equalizador"), value: Equaliza.eu.liga ? tr("On", "Ligado") : tr("Off", "Desligado")) }
                Toggle(tr("Even volume", "Volume parelho"), isOn: $parelho).tint(.green)
                Toggle(tr("Blend songs", "Emendar as músicas"), isOn: Binding(get: { Tocador.eu.transicao }, set: { Tocador.eu.transicao = $0 })).tint(.green)
            } header: { alto(tr("Playback", "Reprodução")) } footer: { pe(tr("Blend songs fades each one into the next over 6 seconds.", "Emendar faz uma entrar enquanto a outra sai, por 6 segundos.")) }
            Section { Toggle(tr("Rest songs I keep skipping", "Descansar as que eu sempre pulo"), isOn: $descanso).tint(.green) } footer: { pe(tr("Skip a favorite 3 times out of 4 and it stays out of shuffle for a few weeks. You can still play it.", "Pule uma favorita 3 de 4 vezes e ela fica fora do aleatório por umas semanas. Dá pra tocar ela mesmo assim.")) }
        }.listRowBackground(Color.linhaLista) }.ajustes(tr("Sound", "Som"))
    }
    private var op: [(Qualidade, String)] { Qualidade.allCases.map { ($0, $0.nome) } }
}

private struct AjusteCapas: View {
    @AppStorage("mbCapas") private var mb = 500
    @AppStorage("vivas") private var vivas = true
    @AppStorage("vivasCel") private var vivasCel = false
    @State private var m = Espaco.Medidas()
    @State private var limpa = false
    var body: some View {
        Folha { Group {
            Section {
                EscolheAjuste(t: tr("Limit", "Limite"), l: Espaco.opcoes.map { ($0, Espaco.nome($0)) }, v: $mb)
                if Epoca.on { LabeledContent(tr("In use", "Em uso"), value: Espaco.peso(m.capas + m.vivas)) } else { VStack(alignment: .leading, spacing: 10) {
                    HStack { Text(tr("In use", "Em uso")); Spacer(); Text(Espaco.peso(m.capas + m.vivas)).foregroundStyle(Color.t2).monospacedDigit() }
                    if mb > 0 { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(.tinto.opacity(0.14)); Capsule().fill(.tinto.opacity(0.85)).frame(width: max(6, g.size.width * min(1, Double(m.capas + m.vivas) / Double(mb * 1_000_000)))) } }.frame(height: 6) }
                }.padding(.vertical, 4) }
            } header: { alto(tr("Space for covers", "Espaço das capas")) } footer: { pe(tr("Past the limit, the ones you haven't seen for the longest time leave first. They come back when you open them again.", "Passou do limite, saem primeiro as que faz mais tempo que você não vê. Elas voltam quando você abrir de novo.")) }
            Section { Toggle(tr("Covers that move", "Capas que se mexem"), isOn: $vivas).tint(.green); if vivas { Toggle(tr("Also bring them on mobile data", "Trazer também nos dados móveis"), isOn: $vivasCel).tint(.green) } } footer: { pe(tr("Some albums have a short video as the cover. Each one takes a few MB.", "Alguns álbuns têm um vídeo curto como capa. Cada um ocupa alguns MB.")) }
            Section { Button(tr("Clear covers", "Limpar as capas"), role: .destructive) { limpa = true } }
        }.listRowBackground(Color.linhaLista) }.ajustes(tr("Covers", "Capas")).task { m = await Espaco.medidas() }
        .onChange(of: mb) { Espaco.confere(ja: true); Task { try? await Task.sleep(for: .seconds(1)); m = await Espaco.medidas() } }
        .confirma(tr("Clear \(Espaco.peso(m.capas + m.vivas)) of covers? They come back as you use the app.", "Limpar \(Espaco.peso(m.capas + m.vivas)) de capas? Elas voltam conforme você usa o app."), isPresented: $limpa, titleVisibility: .visible) { Button(tr("Clear covers", "Limpar as capas"), role: .destructive) { Capas.eu.limpa(); Vivas.eu.limpa(); Task { m = await Espaco.medidas() } } }
    }
}

private struct AjusteEspaco: View {
    @State private var m = Espaco.Medidas()
    @State private var tira = false
    var body: some View {
        @Bindable var p = Prontas.eu; let b = Baixados.eu, partes: [(String, Int, Double)] = [(tr("Songs", "Músicas"), m.musicas, 0.95), ("Audiobooks", m.livros, 0.62), (tr("Covers", "Capas"), m.capas, 0.38), (tr("Covers that move", "Capas que se mexem"), m.vivas, 0.22)]
        Folha { Group {
            Section {
                if Epoca.on { LabeledContent(tr("Used", "Usado"), value: Espaco.peso(m.total)); LabeledContent(tr("Available", "Livre"), value: Espaco.peso(m.livre)); ForEach(partes.filter { $0.1 > 0 }, id: \.0) { x in LabeledContent(x.0, value: Espaco.peso(x.1)) } } else { VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) { Text(Espaco.peso(m.total)).font(.geist(26, 700)).monospacedDigit(); Spacer(); Text(tr("\(Espaco.peso(m.livre)) free on the iPhone", "\(Espaco.peso(m.livre)) livres no iPhone")).font(.geist(13.5)).foregroundStyle(Color.t2) }
                    GeometryReader { g in HStack(spacing: 2) { ForEach(partes, id: \.0) { x in if x.1 > 0 { RoundedRectangle(cornerRadius: 2).fill(.tinto.opacity(x.2)).frame(width: max(3, (g.size.width - 6) * Double(x.1) / Double(max(1, m.total)))) } } } }.frame(height: 12).clipShape(.capsule)
                    ForEach(partes, id: \.0) { x in HStack(spacing: 10) { Circle().fill(.tinto.opacity(x.2)).frame(width: 9, height: 9); Text(x.0).font(.geist(15)); Spacer(); Text(Espaco.peso(x.1)).font(.geist(15)).foregroundStyle(Color.t2).monospacedDigit() } }
                }.padding(.vertical, 8) }
            }
            Section {
                Toggle(tr("Always ready without signal", "Sempre prontas sem sinal"), isOn: $p.ligada).tint(.green)
                if p.ligada { EscolheAjuste(t: tr("Up to", "Até"), l: Prontas.opcoes.map { ($0, Espaco.nome($0)) }, v: $p.limite); LabeledContent(tr("On this iPhone now", "Neste iPhone agora"), value: "\(p.minhas.filter { b.tem[$0] != nil }.count)") }
            } header: { alto(tr("Offline", "Sem sinal")) } footer: { pe(tr("Your favorites and most played songs download on their own, only on Wi-Fi. When your taste changes, they change too. What you downloaded yourself never leaves.", "Suas favoritas e as mais tocadas baixam sozinhas, só no Wi-Fi. Quando o seu gosto muda, elas mudam junto. O que você baixou nunca sai.")) }
            Section { NavigationLink(value: Rota.baixadas) { LabeledContent(tr("Downloaded songs", "Músicas baixadas"), value: "\(b.tem.count)") }; if !b.tem.isEmpty { Button(tr("Remove all downloaded songs", "Tirar todas as baixadas"), role: .destructive) { tira = true } } }
        }.listRowBackground(Color.linhaLista) }.ajustes(tr("Storage and offline", "Espaço e sem sinal")).task(id: b.tem.count) { m = await Espaco.medidas() }
        .confirma(tr("Remove \(b.tem.count) songs from this iPhone? They stay on your server.", "Tirar \(b.tem.count) músicas deste iPhone? Elas continuam no seu servidor."), isPresented: $tira, titleVisibility: .visible) { Button(tr("Remove", "Tirar"), role: .destructive) { Prontas.eu.ligada = false; b.tira(Array(b.tem.keys)) } }
    }
}

private struct AjusteGeral: View {
    @State private var lingua = Lingua.escolha
    var body: some View {
        Folha { Group {
            Section { EscolheAjuste(t: tr("Language", "Idioma"), l: [("", tr("Same as iPhone", "O do iPhone")), ("en", "English"), ("pt", "Português")], v: $lingua) }
            AjusteEscutas()
            Section { NavigationLink { Licencas() } label: { Text(tr("Licenses", "Licenças")) } }
        }.listRowBackground(Color.linhaLista) }.ajustes(tr("Language and more", "Idioma e mais"))
        .onChange(of: lingua) { _, n in Lingua.escolha = n; Task { await Acervo.eu.trocaLingua(); Caminho.eu.lingua = n } }
    }
}

private struct AjusteServidor: View {
    @State private var sair = false
    /// nil: ainda medindo. Negativo: não respondeu.
    @State private var ms: Int?
    var body: some View {
        let a = Acervo.eu
        Folha { Group {
            Section {
                HStack(spacing: Epoca.on ? 0 : 12) { if Epoca.on { Text(tr("Status", "Estado")); Spacer() } else { Circle().fill(ms == nil ? Color.t3 : (ms ?? -1) < 0 ? Color.alerta : .green).frame(width: 9, height: 9) }; Text(ms == nil ? tr("Checking", "Conferindo") : (ms ?? -1) < 0 ? tr("Didn't answer", "Não respondeu") : tr("Connected", "Conectado")).foregroundStyle(Epoca.on ? Color.t2 : .tinto); if !Epoca.on { Spacer() }; if !Epoca.on, let ms, ms >= 0 { Text("\(ms) ms").foregroundStyle(Color.t2).monospacedDigit() } }
                LabeledContent(tr("Address", "Endereço")) { Text(Casa.demo ? "demo" : Casa.endereco.replacingOccurrences(of: "https://", with: "")).lineLimit(1).truncationMode(.middle) }
                LabeledContent(tr("Songs", "Músicas"), value: a.musicas.count.formatted()); LabeledContent(tr("Albums", "Álbuns"), value: a.albuns.count.formatted())
            } footer: { if (ms ?? 0) < 0 { pe(tr("If the server is at home, check that Tailscale is on.", "Se o servidor fica em casa, veja se o Tailscale está ligado.")) } }
            Section { Button(tr("Check again", "Conferir de novo")) { Task { await mede() } }; Button(tr("Change server", "Trocar de servidor"), role: .destructive) { sair = true } }
        }.listRowBackground(Color.linhaLista) }.ajustes(tr("Server", "Servidor")).task { await mede() }
        .confirma(tr("Change server? The songs you downloaded leave this iPhone.", "Trocar de servidor? As músicas baixadas saem deste iPhone."), isPresented: $sair, titleVisibility: .visible) { Button(tr("Change server", "Trocar de servidor"), role: .destructive) { Tocador.eu.pausaAqui(); Prontas.eu.ligada = false; Baixados.eu.tira(Array(Baixados.eu.tem.keys)); Capas.eu.limpa(); Vivas.eu.limpa(); Habito.eu.esquece(); Perfil.eu.esquece(); Servidor.eu.esquece(); Pedido.esquece(); Acervo.eu.esquece(); Casa.endereco = ""; Caminho.eu.pilhas = [:]; Caminho.eu.aba = .inicio; NotificationCenter.default.post(name: .saiu, object: nil) } }
    }
    private func mede() async { if Casa.demo { ms = 18; return }; ms = nil; let t = Date.now; let foi = (try? await Casa.pede("/perfil?desde=999999999", espera: 8)) != nil; ms = foi ? Int(Date.now.timeIntervalSince(t) * 1000) : -1 }
}

/// A mesma música em outros discos.
struct PaginaVersoes: View {
    let x: Musica
    var body: some View {
        let l = Acervo.eu.versoes(x)
        ScrollView {
            VStack(alignment: .leading, spacing: 4) { Text(x.ti.isEmpty ? x.t : x.ti).font(.geist(Epoca.on ? 23 : 26, Epoca.on ? 300 : 700)).tracking(Epoca.on ? 0 : -0.5); Text(tr("\(l.count) versions by \(x.p)", "\(l.count) versões de \(x.p)")).font(.geist(15)).foregroundStyle(Color.t2) }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).padding(.top, 8)
            LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, v in if i > 0 { Traco() }; Linha(x: v, sub: [v.al, v.y > 0 ? String(v.y) : "", relogio(v.s)].filter { !$0.isEmpty }.joined(separator: " · ")) { Tocador.eu.toca(l, i, de: x.ti) } } }.padding(.horizontal, margem).padding(.top, 14).padding(.bottom, 24)
        }.navigationBarTitleDisplayMode(.inline).naCor(x.c)
    }
}
/// As músicas que o aleatório deixou de lado por umas semanas.
struct PaginaDescanso: View {
    var body: some View {
        let h = Habito.eu, l = Acervo.eu.m(h.dormindo)
        ScrollView {
            if l.isEmpty { Vazio(ic: "moon-stars", t: tr("No songs resting", "Nenhuma descansando"), s: tr("When you keep skipping a favorite, it leaves shuffle for a few weeks and shows up here.", "Quando você vive pulando uma favorita, ela sai do aleatório por umas semanas e aparece aqui.")).padding(.top, 80) }
            else {
                Text(tr("They stay out of shuffle and mixes until the day below. You can still play them.", "Elas ficam fora do aleatório e dos mixes até o dia que aparece embaixo. Dá pra tocar mesmo assim.")).font(.geist(14)).foregroundStyle(Color.t2).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, margem).padding(.top, 8)
                LazyVStack(spacing: 0) { ForEach(Array(l.enumerated()), id: \.element.id) { i, x in if i > 0 { Traco() }; HStack(spacing: 8) {
                    Button { Tocador.eu.toca([x], de: tr("Resting songs", "Músicas descansando")) } label: { HStack(spacing: 12) { Capa(c: x.c, lado: 48, raio: 6); VStack(alignment: .leading, spacing: 2) { Text(x.t).font(.geist(16, 500)).lineLimit(1); Text(tr("Back on \(dia(h.ate(x.id)))", "Volta em \(dia(h.ate(x.id)))")).font(.geist(13.5)).foregroundStyle(Color.t2) }; Spacer(minLength: 0) }.contentShape(Rectangle()) }.buttonStyle(Toque(escala: 0.985))
                    Button(tr("Wake", "Acordar")) { withAnimation { h.acorda(x.id) } }.font(.geist(14, 600)).padding(.horizontal, 14).frame(height: 34).placa(0.14, .botao).buttonStyle(Toque())
                }.frame(minHeight: 60) } }.padding(.horizontal, margem).padding(.top, 10).padding(.bottom, 24)
            }
        }.navigationTitle(tr("Resting songs", "Músicas descansando")).navigationBarTitleDisplayMode(.inline).naCorDeAgora()
    }
    private func dia(_ d: Date) -> String { d.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: Lingua.en ? "en" : "pt_BR"))) }
}
