import SwiftUI

// MARK: Faxina
/// Uma carta por vez: pra esquerda sai, pra direita fica. O que sai passa 30 dias na lixeira do servidor.
struct Faxina: View {
    struct Feita { let x: Musica, sai: Bool }
    @State private var l: [Musica] = []
    @State private var i = 0
    @State private var feitas: [Feita] = []
    @State private var estado = 0            // 0 esperando, 1 pronta, 2 só leitura, 3 não respondeu
    @State private var erro = ""
    @State private var dx: CGFloat = 0
    @State private var voando = false
    @State private var fila: Task<Void, Never>?
    var body: some View {
        VStack(spacing: 0) {
            switch estado {
            case 0: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            case 2: Vazio(ic: "music-notes-simple", t: tr("Your music folder is read-only", "A pasta está só pra leitura"), s: tr("The server can't move songs to the trash yet.", "O servidor ainda não deixa mover músicas pra lixeira."))
            case 3: Vazio(ic: "wifi-high", t: tr("The server didn't answer", "O servidor não respondeu"), s: erro)
            default: if i < l.count { mesa } else { fim }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).navigationTitle(tr("Clean up", "Faxina")).navigationBarTitleDisplayMode(.inline).naCor(l.indices.contains(i) ? l[i].c : "")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { volta() } label: { Text(tr("Undo", "Desfazer")).font(.geist(16, 600)) }.tint(Color.tinta).disabled(feitas.isEmpty || voando).opacity(feitas.isEmpty ? 0 : 1).accessibilityHidden(feitas.isEmpty) } }
        .task { if estado != 1 { await abre() } }
        .onDisappear { if feitas.contains(where: \.sai) { let f = fila; Task { await f?.value; await Acervo.eu.abre() } } }
    }
    private var mesa: some View {
        let x = l[i], mbs = feitas.filter(\.sai).reduce(0.0) { $0 + Self.mb($1.x) }
        return GeometryReader { g in
            let w = max(120, min(g.size.width - 72, g.size.height - 230))
            VStack(spacing: 0) {
                Text(mbs > 0 ? tr("\(Self.peso(mbs)) freed", "\(Self.peso(mbs)) liberados") : tr("\(l.count - i) to look at", "\(l.count - i) pra ver")).font(.geist(14.5)).monospacedDigit().foregroundStyle(Color.t2).frame(height: 30)
                Spacer(minLength: 6)
                ZStack {
                    if i + 1 < l.count { Capa(c: l[i + 1].c, lado: w, raio: 14, grande: true).scaleEffect(0.93 + 0.07 * min(1, abs(dx) / 200)).opacity(0.55) }
                    Capa(c: x.c, lado: w, raio: 14, grande: true)
                        .overlay(alignment: dx < 0 ? .topTrailing : .topLeading) { Text(dx < 0 ? tr("Goes", "Sai") : tr("Stays", "Fica")).font(.geist(19, 700)).foregroundStyle(.sobre).padding(.horizontal, 16).frame(height: 38).placa(1, .botao).padding(16).opacity(min(1, max(0, (abs(dx) - 18) / 60))) }
                        .sombra(0.35, 22, 12).offset(x: dx, y: abs(dx) * 0.05).rotationEffect(.degrees(Double(dx) / 28)).id(x.id)
                        .gesture(DragGesture(minimumDistance: 8).onChanged { if !voando { dx = $0.translation.width } }.onEnded { v in let p = v.predictedEndTranslation.width; if abs(v.translation.width) > 90 || abs(p) > 260 { decide(v.translation.width < 0) } else { withAnimation(.spring(duration: 0.35)) { dx = 0 } } })
                }.frame(maxWidth: .infinity)
                Spacer(minLength: 14)
                VStack(spacing: 4) { Text(x.t).font(.geist(22, 680)).lineLimit(1); Text(x.a).font(.geist(16)).foregroundStyle(.tinto.opacity(0.75)).lineLimit(1); Text(Self.conta(x)).font(.geist(13.5)).foregroundStyle(Color.t2).lineLimit(1) }.padding(.horizontal, margem)
                HStack(spacing: 34) {
                    bola("trash", tr("Goes", "Sai"), false) { decide(true) }
                    bola(tocaEssa(x) ? "pause-fill" : "play-fill", tr("Listen", "Ouvir"), true) { if tocaEssa(x) || Tocador.eu.atual == x { Tocador.eu.alterna() } else { Tocador.eu.toca([x], de: tr("Clean up", "Faxina"), s: min(45, x.s * 0.3)) } }
                    bola("check", tr("Stays", "Fica"), false) { decide(false) }
                }.padding(.vertical, 22)
            }.frame(maxWidth: .infinity)
        }
    }
    private func tocaEssa(_ x: Musica) -> Bool { Tocador.eu.atual == x && Tocador.eu.anda }
    private func bola(_ i: String, _ n: String, _ p: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Ic(i, 25).frame(width: 62, height: 62).placa(p ? 0.08 : 0.16, .redondo) }.buttonStyle(Toque(escala: 0.92)).accessibilityLabel(n) }
    private var fim: some View {
        let s = feitas.filter(\.sai), m = s.reduce(0.0) { $0 + Self.mb($1.x) }
        return VStack(spacing: 14) {
            Vazio(ic: "check-circle", t: s.isEmpty ? tr("Nothing left to look at", "Tudo visto") : tr("\(Self.peso(m)) freed", "\(Self.peso(m)) liberados"), s: s.isEmpty ? tr("Songs you rarely play show up here after a month in the library.", "As que quase não tocam aparecem aqui depois de um mês na biblioteca.") : tr("They stay in the server's trash for 30 days.", "Elas ficam 30 dias na lixeira do servidor.")).frame(maxHeight: 280)
            if !s.isEmpty { Button(tr("Bring them all back", "Devolver todas")) { manda("volta", s.map(\.x.id)); feitas.removeAll { $0.sai } }.font(.geist(16, 600)).padding(.horizontal, 22).frame(height: 46).placa(0.14, .botao).buttonStyle(Toque()) }
        }.frame(maxHeight: .infinity)
    }
    private func decide(_ sai: Bool) {
        if voando || i >= l.count { return }; voando = true; let x = l[i]; UIImpactFeedbackGenerator(style: sai ? .medium : .light).impactOccurred()
        withAnimation(.easeIn(duration: 0.2)) { dx = sai ? -560 : 560 }
        Task { try? await Task.sleep(for: .milliseconds(210)); feitas.append(Feita(x: x, sai: sai)); if sai, Tocador.eu.atual == x, Tocador.eu.anda { Tocador.eu.alterna() }; i += 1; dx = 0; voando = false; manda(sai ? "sai" : "fica", [x.id]) }
    }
    private func volta() { guard let u = feitas.popLast() else { return }; if let k = l.firstIndex(of: u.x) { withAnimation(.easeOut(duration: 0.2)) { i = k } }; manda("volta", [u.x.id]) }
    /// Uma de cada vez, na ordem: desfazer nunca chega antes do que ele desfaz.
    private func manda(_ k: String, _ ids: [String]) {
        if Casa.demo || ids.isEmpty { return }; let antes = fila
        fila = Task { await antes?.value; do { let r = try await Casa.json("/faxina", [k: ids]); if let e = r["erro"] as? String { Recado.eu.diz(e) } } catch { Recado.eu.diz(Casa.motivo(error)) } }
    }
    private func abre() async {
        var ja = Set<String>()
        if !Casa.demo { do { let r = try await Casa.json("/faxina"); if r["pode"] as? String != "sim" { estado = 2; return }; ja = Set(r["f"] as? [String] ?? []) } catch { erro = Casa.motivo(error); estado = 3; return } }
        let a = Acervo.eu, hoje = Date.now.timeIntervalSince1970 / 86400, pl = Set(a.playlists.flatMap(\.l)); var v: [(Double, Musica)] = []
        for x in a.musicas { let n = a.vezes[x.id] ?? 0, dias = hoje - x.d; if n > 3 || a.favoritas.contains(x.id) || pl.contains(x.id) || ja.contains(x.id) || (dias <= 30 && !Casa.demo) { continue }; let velha = 1 + min(1500, max(0, dias)) / 365; v.append((Self.mb(x) * velha / Double(1 + 3 * n), x)) }
        l = v.sorted { $0.0 > $1.0 }.map(\.1); i = 0; feitas = []; estado = 1
    }
    /// O tamanho aproximado, pelo formato e pela duração.
    static func mb(_ x: Musica) -> Double {
        let p = x.f.split(separator: " ").map(String.init), q = p.count > 1 ? p[1].replacingOccurrences(of: ",", with: ".") : "", s = q.split(separator: "/").compactMap { Double($0) }; var k = 320.0
        if p.first == "ATMOS" { k = 800 } else if s.count == 2 { k = s[0] * s[1] * 2 * (s[0] > 16 ? 0.66 : 0.62) } else if let v = Double(q), v > 0 { k = v }; return k * x.s / 8000
    }
    static func peso(_ m: Double) -> String { m >= 1000 ? (m / 1024).formatted(.number.precision(.fractionLength(1))) + " GB" : "\(Int(m.rounded())) MB" }
    private static func conta(_ x: Musica) -> String {
        let n = Acervo.eu.vezes[x.id] ?? 0, d = Date.now.timeIntervalSince1970 / 86400 - x.d, a = Int(d / 365), m = max(1, Int(d / 30.4))
        return (n == 0 ? tr("Never played", "Nunca ouvida") : n == 1 ? tr("Played once", "Ouvida 1 vez") : tr("Played \(n) times", "Ouvida \(n) vezes")) + ", " + (a > 0 ? (a == 1 ? tr("here for a year", "aqui há 1 ano") : tr("here for \(a) years", "aqui há \(a) anos")) : m == 1 ? tr("here for a month", "aqui há 1 mês") : tr("here for \(m) months", "aqui há \(m) meses")) + ", " + peso(mb(x))
    }
}

// MARK: o mês
struct Mes { var nome = "", min = 0.0, l: [Musica] = [], n: [Int] = [], ar: [Artista] = [] }
struct PaginaMes: View {
    @State private var q = Calendar.current.component(.day, from: .now) < 4 && !Casa.demo ? 1 : 0
    @State private var m: Mes?
    @State private var erro = ""
    @State private var foto: UIImage?
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) { Ficha(t: tr("This month", "Este mês"), on: q == 0) { q = 0 }; Ficha(t: tr("Last month", "Mês passado"), on: q == 1) { q = 1 } }.padding(.horizontal, margem).padding(.top, 4)
                if let m { if let x = m.l.first { cheio(m, x) } else { Vazio(ic: "headphones", t: tr("Nothing played in \(m.nome)", "Nada ouvido em \(m.nome)"), s: tr("The songs you play show up here.", "As músicas que você ouvir aparecem aqui.")).padding(.top, 80) } }
                else if !erro.isEmpty { Vazio(ic: "wifi-high", t: tr("The server didn't answer", "O servidor não respondeu"), s: erro).padding(.top, 80) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 180) }
            }.padding(.bottom, 26)
        }.navigationTitle(tr("Your month", "Seu mês")).navigationBarTitleDisplayMode(.inline).naCor(m?.l.first?.c ?? "")
        .toolbar { if let foto { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: Image(uiImage: foto), preview: SharePreview(m?.nome ?? "", image: Image(uiImage: foto))) { Ic("export", 20) }.tint(Color.tinta) } } }
        .task(id: q) { m = nil; foto = nil; erro = ""; do { let r = try await Self.conta(q); if Task.isCancelled { return }; m = r; if let x = r.l.first { foto = await Cartoes.mes(r, x) } } catch { if !Task.isCancelled { erro = Casa.motivo(error) } } }
    }
    @ViewBuilder private func cheio(_ m: Mes, _ x: Musica) -> some View {
        if Epoca.on {
            AltoAntigo { Capa(c: x.c, lado: 118, grande: true) } nomes: { NomeAntigo(t: m.nome); SubAntigo(t: horas(m.min * 60)); if let a = m.ar.first { SubAntigo(t: tr("Mostly with \(a.n)", "Quase sempre com \(a.n)")) } } botoes: { Trio(l: m.l, de: m.nome, tinta: .black) }
        } else {
        HStack(alignment: .center, spacing: 18) {
            Capa(c: x.c, lado: 132, raio: 10, grande: true).sombra(0.35, 16, 8)
            VStack(alignment: .leading, spacing: 5) { Text(m.nome).font(.geist(29, 720)).lineLimit(1).minimumScaleFactor(0.7); Text(horas(m.min * 60)).font(.geist(17, 550)); if let a = m.ar.first { Text(tr("Mostly with \(a.n)", "Quase sempre com \(a.n)")).font(.geist(15)).foregroundStyle(Color.t2).lineLimit(2) } }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, margem).padding(.top, 20)
        Trio(l: m.l, de: m.nome, tinta: .black).frame(maxWidth: .infinity).padding(.top, 20)
        }
        Cabeca(t: tr("Most played", "Mais ouvidas")).padding(.top, 26)
        VStack(spacing: 0) { ForEach(Array(m.l.prefix(10).enumerated()), id: \.element.id) { i, y in if i > 0 { Traco() }; Linha(x: y) { Tocador.eu.toca(m.l, i, de: m.nome) } } }.padding(.horizontal, margem).padding(.top, 6)
        if m.ar.count > 1 { Cabeca(t: tr("Who kept you company", "Quem te acompanhou")).padding(.top, 24).padding(.bottom, 12)
            Fita(vao: 14) { ForEach(m.ar.prefix(12)) { o in NavigationLink(value: Rota.artista(o.n)) { VStack(spacing: 7) { Capa(c: o.c, lado: 104, raio: 52); Text(o.n).font(.geist(14, 550)).lineLimit(1).frame(width: 104) } }.buttonStyle(Toque(escala: 0.96)) } } }
    }
    /// 0 é este mês, 1 é o passado: a conta até o começo dele, menos a do mês de agora.
    static func conta(_ q: Int) async throws -> Mes {
        let c = Calendar.current, dia = c.component(.day, from: .now), quando = c.date(byAdding: .month, value: -q, to: .now) ?? .now, f = DateFormatter(); f.locale = Locale(identifier: Lingua.en ? "en" : "pt_BR"); f.dateFormat = "LLLL"; var o = Mes(nome: f.string(from: quando).capitalized)
        let a = Acervo.eu; var n: [String: Double] = [:]
        if Casa.demo { for (i, x) in a.musicas.prefix(24).enumerated() { n[x.id] = Double(30 - i) }; o.min = 1684 } else {
            let ate = dia + (q == 0 ? 0 : c.range(of: .day, in: .month, for: quando)?.count ?? 30), r = try await Casa.json("/escutas?dias=\(ate)"), tira = q == 0 ? [:] : try await Casa.json("/escutas?dias=\(dia)")["n"] as? [String: Any] ?? [:]
            for (k, v) in r["n"] as? [String: Any] ?? [:] { let d = ((v as? NSNumber)?.doubleValue ?? 0) - ((tira[k] as? NSNumber)?.doubleValue ?? 0); if d > 0 { n[k] = d } }
            let p = c.dateComponents([.year, .month], from: quando), ym = String(format: "%d-%02d", p.year ?? 0, p.month ?? 0); for (k, v) in r["d"] as? [String: Any] ?? [:] where k.hasPrefix(ym) { o.min += (v as? NSNumber)?.doubleValue ?? 0 }
        }
        let l = n.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.compactMap { k, v in a.porId[k].map { ($0, v) } }; var de: [String: Double] = [:]; for (x, v) in l { de[x.p, default: 0] += v }
        if o.min == 0 { o.min = l.reduce(0.0) { $0 + $1.0.s * $1.1 / 60 } }
        o.l = l.prefix(60).map(\.0); o.n = l.prefix(60).map { Int($0.1) }; o.ar = de.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.compactMap { a.porArtista[$0.key] }; return o
    }
}

// MARK: os cartões
/// As imagens de mandar pros outros, desenhadas no tamanho de um story ou de um post.
@MainActor enum Cartoes {
    static func foto<V: View>(_ v: V, _ t: CGSize) -> UIImage? { let r = ImageRenderer(content: v.frame(width: t.width, height: t.height).environment(\.colorScheme, .dark)); r.scale = 3; r.isOpaque = true; return r.uiImage }
    static func mes(_ m: Mes, _ x: Musica) async -> UIImage? {
        let c = await Capas.eu.pega(x.c, 720), t = await Capas.eu.tom(x.c)
        return foto(ZStack {
            LinearGradient(colors: [t.alto, t.fundo, t.baixo], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 0) {
                Text(m.nome).font(.geist(40, 740)); Text(horas(m.min * 60)).font(.geist(19, 550)).foregroundStyle(.white.opacity(0.75)).padding(.bottom, 22)
                if let c { Image(uiImage: c).resizable().scaledToFill().frame(width: 296, height: 296).clipShape(RoundedRectangle(cornerRadius: 14)) }
                VStack(alignment: .leading, spacing: 9) { ForEach(Array(m.l.prefix(5).enumerated()), id: \.element.id) { i, y in HStack(spacing: 12) { Text("\(i + 1)").font(.geist(16, 700)).frame(width: 14); VStack(alignment: .leading, spacing: 0) { Text(y.t).font(.geist(15.5, 600)); Text(y.a).font(.geist(12.5)).foregroundStyle(.white.opacity(0.7)) }.lineLimit(1) } } }.padding(.top, 22); Spacer(minLength: 0)
            }.padding(32)
        }.foregroundStyle(.white), CGSize(width: 360, height: 640))
    }
}
/// Escolher o verso e o formato, ver como fica, e enviar.
struct FazCartao: View {
    let x: Musica
    @State private var alto = true
    @State private var capa: UIImage?
    @State private var tom = Tom()
    @State private var letra: Letra?
    @State private var de: Int?
    @State private var q = 1
    @State private var pronta: UIImage?
    @Environment(\.dismiss) private var fecha
    private var tam: CGSize { alto ? CGSize(width: 360, height: 640) : CGSize(width: 360, height: 360) }
    private var versos: [Verso] { letra?.versos.filter { !$0.t.trimmingCharacters(in: .whitespaces).isEmpty } ?? [] }
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                GeometryReader { g in let k = min((g.size.width - margem * 2) / tam.width, g.size.height / tam.height); cartao.frame(width: tam.width, height: tam.height).clipShape(RoundedRectangle(cornerRadius: 18 / k)).overlay { RoundedRectangle(cornerRadius: 18 / k).strokeBorder(.white.opacity(0.14), lineWidth: 1 / k) }.scaleEffect(k).frame(width: g.size.width, height: g.size.height) }.frame(minHeight: 200).padding(.vertical, 12)
                if !versos.isEmpty {
                    HStack { Text(tr("Pick a line", "Escolha um verso")).font(.geist(15, 600)); Spacer(); if de != nil { Button(tr("No lyrics", "Sem letra")) { de = nil }.font(.geist(14.5, 600)).foregroundStyle(Color.t2) } }.padding(.horizontal, margem).padding(.bottom, 4)
                    ScrollView { LazyVStack(alignment: .leading, spacing: 0) { ForEach(Array(versos.enumerated()), id: \.offset) { i, v in let on = de.map { i >= $0 && i < $0 + q } ?? false
                        Button { toca(i) } label: { Text(v.t).font(.geist(16.5, on ? 650 : 450)).foregroundStyle(.white.opacity(on ? 1 : 0.5)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain) } }.padding(.horizontal, margem) }.frame(height: 190)
                }
            }.foregroundStyle(.white).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(tr("Close", "Fechar")) { fecha() } }
                ToolbarItem(placement: .principal) { Picker(tr("Format", "Formato"), selection: $alto) { Text("Story").tag(true); Text("Post").tag(false) }.pickerStyle(.segmented).frame(width: 150) }
                ToolbarItem(placement: .confirmationAction) { if let pronta { ShareLink(item: Image(uiImage: pronta), preview: SharePreview(x.t, image: Image(uiImage: pronta))) { Text(tr("Send", "Enviar")).fontWeight(.semibold) } } }
            }
            .task { tom = await Capas.eu.tom(x.c); capa = await Capas.eu.pega(x.c, 720); letra = await Acervo.eu.letra(x); refaz() }
            .onChange(of: alto) { refaz() }.onChange(of: de) { refaz() }.onChange(of: q) { refaz() }
        }.presentationBackground { LinearGradient(colors: [tom.fundo, tom.baixo], startPoint: .top, endPoint: .bottom).overlay(.black.opacity(0.25)).ignoresSafeArea() }.presentationDragIndicator(.visible)
    }
    /// O verso tocado começa o trecho; tocar num dos três seguintes estica até ele.
    private func toca(_ i: Int) { if let d = de, i > d, i < d + 4, i >= d + q { q = i - d + 1 } else if de == i, q == 1 { de = nil } else { de = i; q = 1 } }
    private func refaz() { pronta = Cartoes.foto(cartao, tam) }
    @ViewBuilder private var arte: some View { if let capa { Image(uiImage: capa).resizable().scaledToFill() } else { Color.white.opacity(0.1) } }
    private var cartao: some View {
        ZStack {
            LinearGradient(colors: [tom.alto, tom.fundo, tom.baixo], startPoint: .top, endPoint: .bottom)
            if let d = de, d < versos.count {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer(minLength: 0); VStack(alignment: .leading, spacing: alto ? 12 : 7) { ForEach(d..<min(versos.count, d + q), id: \.self) { Text(versos[$0].t).font(.geist(alto ? 31 : 25, 700)).lineLimit(4).minimumScaleFactor(0.6) } }; Spacer(minLength: 12)
                    HStack(spacing: 12) { arte.frame(width: 50, height: 50).clipShape(RoundedRectangle(cornerRadius: 7)); VStack(alignment: .leading, spacing: 1) { Text(x.t).font(.geist(15.5, 650)); Text(x.a).font(.geist(13.5)).foregroundStyle(.white.opacity(0.7)) }.lineLimit(1) }
                }.padding(30).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 0) { arte.frame(width: alto ? 300 : 232, height: alto ? 300 : 232).clipShape(RoundedRectangle(cornerRadius: 14)).sombra(0.35, 20, 10); Text(x.t).font(.geist(alto ? 25 : 19, 700)).lineLimit(alto ? 2 : 1).padding(.top, alto ? 24 : 14); Text(x.a).font(.geist(alto ? 17 : 14.5)).foregroundStyle(.white.opacity(0.72)).lineLimit(1).padding(.top, 2) }.frame(width: alto ? 300 : 232, alignment: .leading)
            }
        }.foregroundStyle(.white)
    }
}
