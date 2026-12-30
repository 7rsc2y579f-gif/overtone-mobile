import SwiftUI

/// O Início do visual antigo: o que chegou em três capas, o que tocou em linhas, e as listas.
struct InicioAntigo: View {
    var body: some View {
        let a = Acervo.eu, novos = a.novidades(3), rec = Array(a.m(a.recentes).prefix(8)), listas = a.mixes.prefix(10)
        VStack(spacing: 0) {
            Titulo(t: tr("My Music", "Minha música")) { NavigationLink(value: Rota.ajustes) { Rosto(lado: 28).frame(width: 44, height: 44).contentShape(Rectangle()) }.buttonStyle(Toque()).accessibilityLabel(tr("Settings", "Ajustes")) }
            ScrollView {
                if a.musicas.isEmpty { Espera() } else {
                    LazyVStack(spacing: 0) {
                        Cabeca(t: tr("Recently Added", "Chegaram há pouco"), r: .adicionadas).padding(.vertical, 11)
                        HStack(alignment: .top, spacing: 10) { ForEach(novos) { o in CaixaAntiga(c: o.c, t: o.t, s: o.a, r: .album(o.k)) { Tocador.eu.toca(a.m(o.l), de: o.t) } } }.padding(.horizontal, margem).padding(.bottom, 16)
                        if !rec.isEmpty {
                            Traco(recuo: 0); Cabeca(t: tr("Recently Played", "Tocadas há pouco"), r: .recentes).padding(.vertical, 11); Traco(recuo: margem)
                            ForEach(Array(rec.enumerated()), id: \.element.id) { i, x in Linha(x: x) { Tocador.eu.toca(rec, i, de: tr("Recently played", "Tocadas há pouco")) }.padding(.horizontal, margem); Traco(recuo: margem + 60) }
                        }
                        Cabeca(t: "Playlists", r: .playlists).padding(.top, 22).padding(.bottom, 11); Traco(recuo: margem)
                        if !a.favoritas.isEmpty { NavigationLink(value: Rota.favoritas) { LinhaCaixa(c: a.m(a.ordemFav).last?.c ?? "", t: tr("Favorite Songs", "Favoritas"), s: quanto(a.m(a.ordemFav))) }.buttonStyle(.plain) }
                        ForEach(Array(listas)) { o in NavigationLink(value: Rota.mix(o.k)) { LinhaCaixa(c: o.c, t: o.t, s: quanto(a.m(o.l))) }.buttonStyle(.plain) }
                    }.padding(.bottom, 24)
                }
            }.refreshable { await a.abre() }
        }.foregroundStyle(.tinto).naCorDeAgora().toolbar(.hidden, for: .navigationBar)
    }
}
/// Uma capa com o botão de tocar no canto e o nome embaixo.
struct CaixaAntiga: View {
    let c, t, s: String, r: Rota; let toca: () -> Void
    var body: some View {
        NavigationLink(value: r) {
            VStack(alignment: .leading, spacing: 1) {
                Color.clear.aspectRatio(1, contentMode: .fit).overlay { CapaCheia(c: c, lado: 240) }.clipped().shadow(color: .black.opacity(0.4), radius: 2.5, y: 1.5).padding(.bottom, 6)
                Text(t).font(.geist(12.5, 600)).lineLimit(1); Text(s).font(.geist(11.5)).foregroundStyle(Color.t2).lineLimit(1)
            }.contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.98)).overlay(alignment: .top) { Color.clear.aspectRatio(1, contentMode: .fit).allowsHitTesting(false).overlay(alignment: .bottomTrailing) { Button(action: toca) { Circle().fill(Color(white: 1).opacity(0.86)).frame(width: 26, height: 26).overlay { Ic("play-fill", 11).foregroundStyle(Color.rosa).offset(x: 1) }.padding(7).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(tr("Play \(t)", "Tocar \(t)")) } }
    }
}
/// Uma lista numa linha: a capa pequena, o nome, quanto tem e a seta.
struct LinhaCaixa: View {
    let c, t, s: String
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) { Capa(c: c, lado: 52); VStack(alignment: .leading, spacing: 2) { Text(t).font(.geist(16)); Text(s).font(.geist(12.5)).foregroundStyle(Color.t2) }.lineLimit(1); Spacer(minLength: 6); Ic("caret-right", 12).foregroundStyle(Color.t3) }.padding(.horizontal, margem).padding(.vertical, 5)
            Traco(recuo: margem + 66)
        }.contentShape(Rectangle())
    }
}
/// O que chegou, como era o Novo: um destaque por vez, com o nome em cima, e as capas em duas fileiras.
struct VitrineAntiga: View {
    let l: [Album]
    var body: some View {
        let a = Acervo.eu, resto = Array(l.dropFirst(4))
        VStack(spacing: 14) {
            Fita(vao: 12) { ForEach(Array(l.prefix(4))) { o in NavigationLink(value: Rota.album(o.k)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("NEW ALBUM", "ÁLBUM NOVO")).font(.geist(10.5, 550)).foregroundStyle(Color.rosa); Text(o.t).font(.geist(17)); Text(o.a).font(.geist(14)).foregroundStyle(Color.t2)
                    Color.clear.frame(height: 190).overlay { CapaCheia(c: o.c, lado: 720) }.clipped().padding(.top, 6)
                }.lineLimit(1).containerRelativeFrame(.horizontal) { w, _ in max(200, w - 24) }.contentShape(Rectangle())
            }.buttonStyle(Toque(escala: 0.985)) } }.padding(.top, 10)
            if !resto.isEmpty {
                Traco(recuo: margem); Cabeca(t: tr("New Albums", "Álbuns novos"), r: .adicionadas)
                Fita(vao: 10) { ForEach(Array(stride(from: 0, to: resto.count, by: 2)), id: \.self) { i in VStack(spacing: 12) { ForEach(Array(resto[i..<min(resto.count, i + 2)])) { o in CaixaAntiga(c: o.c, t: o.t, s: o.a, r: .album(o.k)) { Tocador.eu.toca(a.m(o.l), de: o.t) } } }.frame(width: 116) } }
            }
        }
    }
}
/// O rádio de antes: as estações em destaque deslizando em cima, as suas em quadrados embaixo.
struct RadioAntiga: View {
    var body: some View {
        let s = Sintonia.eu, p = s.pontos
        ScrollView { VStack(spacing: 0) {
            Fita(vao: 12) { ForEach(Array(p.prefix(5))) { q in quadro(q, 212) } }.padding(.vertical, 14)
            Traco(recuo: 0); Cabeca(t: tr("My Stations", "Minhas estações")).padding(.vertical, 12)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 16) { ForEach(Array(p.dropFirst(5))) { q in quadro(q, nil) } }.padding(.horizontal, margem)
        }.padding(.bottom, 24) }
    }
    private func quadro(_ q: Sintonia.Ponto, _ lado: CGFloat?) -> some View {
        let on = Tocador.eu.de == Sintonia.titulo(q.t)
        return Button { Sintonia.eu.toca(q) } label: {
            VStack(spacing: 6) { Color.clear.aspectRatio(1, contentMode: .fit).overlay { CapaCheia(c: q.x.c, lado: lado == nil ? 240 : 720) }.clipped(); Text(q.t).font(.geist(lado == nil ? 12.5 : 15, on ? 550 : 400)).foregroundStyle(on ? Color.rosa : .tinto).lineLimit(1) }.frame(width: lado).contentShape(Rectangle())
        }.buttonStyle(Toque(escala: 0.98)).accessibilityLabel(Sintonia.titulo(q.t))
    }
}
/// Os gêneros em linhas.
struct GenerosAntigos: View {
    var body: some View { LazyVStack(spacing: 0) { ForEach(Acervo.eu.generos) { g in NavigationLink(value: Rota.genero(g.k)) { LinhaCaixa(c: g.c, t: g.t, s: quanto(Acervo.eu.m(g.l))) }.buttonStyle(.plain) } } }
}
/// O alto do álbum: a capa pequena de um lado, o nome do outro.
struct CabecaAlbum: View {
    let o: Album, l: [Musica], g: String
    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                Capa(c: o.c, lado: 118, grande: true).shadow(color: .black.opacity(0.4), radius: 3, y: 2)
                VStack(alignment: .leading, spacing: 3) {
                    Text(o.t).font(.geist(17, 550)).lineLimit(3)
                    Button { Caminho.eu.vai(.artista(o.a)) } label: { Text(o.a).font(.geist(15)).foregroundStyle(Color.rosa).lineLimit(1) }.buttonStyle(Toque()).disabled(Acervo.eu.porArtista[o.a] == nil)
                    Text(quanto(l)).font(.geist(13)).foregroundStyle(Color.t2); Text([g, o.y > 0 ? String(o.y) : ""].filter { !$0.isEmpty }.joined(separator: ", ")).font(.geist(13)).foregroundStyle(Color.t2).lineLimit(1)
                    if let x = l.first, x.at || x.bi > 0 { Selo(x: x, alto: 9.5, fundo: false).foregroundStyle(Color.t2).padding(.top, 3) }
                }
                Spacer(minLength: 0)
            }
            Trio(l: l, de: o.t, tinta: .black).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, margem).padding(.top, abaixoDoAlto + 14).padding(.bottom, 14).background(FundoAlto()).overlay(alignment: .bottom) { Color(white: Epoca.claro ? 0.72 : 0.02).frame(height: 0.7) }
    }
}
