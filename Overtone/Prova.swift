#if DEBUG
import AVFoundation
import SwiftUI

/// Usa o app de verdade contra o servidor de prova (ferramentas/servidor_de_prova.py) e conta o que funcionou. Não vai na versão final.
@MainActor enum Prova {
    static func diz(_ ok: Bool, _ t: String) { FileHandle.standardError.write(Data("\(ok ? "OK" : "NAO") \(t)\n".utf8)) }
    static func ate(_ s: Double, _ f: () -> Bool) async -> Bool { let t = Date.now; while Date.now.timeIntervalSince(t) < s { if f() { return true }; try? await Task.sleep(for: .milliseconds(100)) }; return f() }
    /// Um livro inventado, com um tom no lugar da voz: estante, disco, emenda, velocidade, espera e a vez da música.
    static func livros() async {
        let e = Livros.eu, p = Array(repeating: "The rain began a little after six, thin, almost without a sound. She stopped at the blue door.", count: 160)
        guard let q = await e.cria(LivroAberto(t: "Prova", caps: [Capitulo(t: "One", p: p), Capitulo(t: "Two", p: p)]), narra: "Achird", fala: "Algenib", modelo: 0, tom: 0, mulher: false), let m = e.meta(q) else { diz(false, "cria livro"); return }
        diz(m.ntr > 4 && m.caps.count == 2, "cria livro: \(m.ntr) trechos, \(m.caps.count) capítulos"); let tom = (0..<96000).map { i in Int16(sin(Double(i) * 0.06) * 6000 * (i % 24000 < 4000 ? 0 : 1)) }
        for t in 0..<3 { e.provaPoe(q, t, tom) }; diz(e.meta(q)?.gr.count == 3, "guarda 3 trechos: \(e.ocupa(q)) bytes")
        e.toca(q, 0); diz(await ate(6) { e.seg > 1 && e.vez == 0 }, "livro toca: \(e.seg)"); diz(await ate(6) { e.vez == 1 && e.seg > 0.5 }, "passa pro trecho seguinte: \(e.vez) \(e.seg)")
        e.pula(-15); diz(await ate(4) { e.vez == 0 }, "volta 15: \(e.vez)"); e.pausa(true); let s = e.seg; try? await Task.sleep(for: .seconds(1)); diz(!e.quer && abs(e.seg - s) < 0.1, "pausa"); e.pausa(false)
        e.velocidade(150); let a = Date.now; e.toca(q, m.fr, 0); _ = await ate(6) { e.seg > 3 }; let r = Date.now.timeIntervalSince(a); diz(r > 1.4 && r < 2.9, "3 s a 1,5x em \(r) s")
        diz(await ate(12) { e.espera && e.vez >= 2 }, "espera o que falta gravar: \(e.vez) \(e.espera)"); e.marca(); diz(e.meta(q)?.marcas.count == 1, "marcador")
        if let x = Acervo.eu.musicas.first(where: { $0.f.hasPrefix("FLAC") }) { Tocador.eu.toca([x], de: "prova"); diz(await ate(10) { Relogio.eu.seg > 1 } && !e.ligado, "a música assume do livro"); e.continua(q); diz(await ate(5) { !Tocador.eu.tocando } && e.ligado, "o livro assume da música") }
        e.pausa(true); await espelho(q)
        e.apaga(q); diz(e.meta(q) == nil && !e.ligado, "apaga livro")
        diz(await ate(8) { (UserDefaults.standard.stringArray(forKey: "livrosFora") ?? []).isEmpty }, "avisa os outros aparelhos que saiu")
        let v = try? await Casa.json("/livros/estante"); diz((v?["fora"] as? [String: Any])?[q] != nil && (v?["l"] as? [Any])?.isEmpty == true, "saiu do servidor")
    }
    /// O livro sobe, some daqui e volta inteiro, como se este fosse outro aparelho.
    static func espelho(_ q: String) async {
        let e = Livros.eu, s = Espelho.eu; s.comeca(); s.conta()
        func servidor() async -> [String: Any] { let v = try? await Casa.json("/livros/estante"); return (v?["l"] as? [[String: Any]])?.first { $0["id"] as? String == q } ?? [:] }
        var d: [String: Any] = [:]; for _ in 0..<40 { d = await servidor(); if (d["gr"] as? [String: Any])?.count == 3, Int(Espelho.num(d["fr"])) == e.meta(q)?.fr { break }; try? await Task.sleep(for: .milliseconds(300)) }
        diz((d["gr"] as? [String: Any])?.count == 3 && d["texto"] as? Bool == true, "sobe o livro: \((d["gr"] as? [String: Any])?.count ?? 0) trechos"); guard let m = e.meta(q) else { return }
        diz(Int(Espelho.num(d["fr"])) == m.fr && (d["marcas"] as? [Any])?.count == 1, "sobe o lugar: \(d["fr"] ?? "") e \(m.fr)")
        let x = Livros.som(m, 2), tam = (try? Data(contentsOf: x))?.count ?? 0; diz(x.pathExtension == "flac" && tam > 1000, "grava em FLAC: \(tam)")
        e.tira(q); diz(e.meta(q) == nil, "some daqui"); s.esquece()
        diz(await ate(10) { e.meta(q) != nil }, "o livro volta sozinho"); let n = e.meta(q); diz(n?.fr == m.fr && abs((n?.seg ?? -9) - m.seg) < 0.1 && n?.marcas.count == 1 && n?.caps.count == 2, "volta no mesmo lugar: \(n?.fr ?? -1) \(n?.seg ?? -1)")
        let de = e.trechoDe(q) ?? 0; diz(await ate(12) { (de..<3).allSatisfy { e.meta(q)?.gr[$0] != nil } }, "o som volta do trecho \(de) em diante: \(e.meta(q)?.gr.keys.sorted() ?? [])")
        diz(await s.busca(q, 0) == true && e.meta(q)?.gr[0] != nil, "traz um trecho antigo em vez de gravar"); diz(await s.busca(q, 5) == nil, "o que ninguém gravou, grava")
        // o PC ouviu mais um pouco
        let fr = m.caps.count > 1 ? 7 : 0; _ = try? await Casa.json("/livros/estante", ["id": q, "fr": fr, "seg": 1.5, "ouvidas": 10, "pos": Int(Date.now.timeIntervalSince1970) + 3]); await s.corre(5); s.conta()
        diz(await ate(8) { e.meta(q)?.fr == fr && e.meta(q)?.seg == 1.5 }, "segue o lugar do PC: \(e.meta(q)?.fr ?? -1)")
        e.continua(q); diz(await ate(8) { e.ligado && e.quer && e.seg > 2 && e.vez == 0 }, "continua de onde o PC parou: \(e.vez) \(e.seg)"); e.pausa(true)
    }
    static func roda() async {
        let a = Acervo.eu, t = Tocador.eu, r = Relogio.eu; diz(!a.musicas.isEmpty, "biblioteca: \(a.musicas.count) músicas, \(a.albuns.count) álbuns, \(a.mixes.count) mixes, estado \(a.estado)")
        await livros()
        await Amigos.eu.liga(); diz(await ate(25) { Amigos.eu.ligado }, "liga com os amigos: \(Amigos.eu.erro)"); let cv = await Amigos.eu.convite(); diz(cv?.hasPrefix("overtone:") == true && (cv?.count ?? 0) > 60, "faz um convite: \(cv?.count ?? 0) letras")
        for f in ["FLAC", "ALAC", "M4A", "ATMOS"] {
            guard let x = a.musicas.first(where: { $0.f.hasPrefix(f) }) else { diz(false, "sem \(f) na lista"); continue }
            t.toca([x, a.musicas[0], a.musicas[1]], de: "prova"); let ok = await ate(12) { r.seg > 1.5 }; diz(ok, "toca \(f): \(r.seg) de \(r.dur), \(t.estado)")
        }
        let l = Array(a.musicas.prefix(5)); t.infinito = false; t.toca(l, de: "prova"); _ = await ate(10) { r.seg > 1 }
        Equaliza.eu.g = [6, 0, 0, 0, 4]; Equaliza.eu.liga = true; let q0 = r.seg; diz(await ate(5) { r.seg > q0 + 1.5 } && FiltroEq.quer.withLock { $0.l.count } == 5 && FiltroEq.passou > 0, "equalizador no som: \(FiltroEq.passou) pedaços"); Equaliza.eu.liga = false
        t.busca(30); diz(await ate(8) { r.seg > 31 }, "pula pra 30 s: \(r.seg)")
        t.proxima(); diz(await ate(10) { t.atual == l[1] && r.seg > 1 }, "próxima: \(t.atual?.t ?? "-") \(r.seg)")
        t.busca(r.dur - 2); diz(await ate(15) { t.atual == l[2] && r.seg > 1 && r.seg < 9 }, "passa sozinha pra seguinte: \(t.atual == l[2]) \(r.seg)")
        t.transicao = true; t.busca(r.dur - 9); diz(await ate(20) { t.atual == l[3] && r.seg > 7 }, "emenda na seguinte: \(t.atual == l[3]) \(r.seg)"); t.transicao = false
        t.move(IndexSet(integer: 0), 0); t.seguida([a.musicas[9]]); diz(t.seguem.first?.1 == a.musicas[9] && t.anda, "tocar a seguir")
        let s0 = r.seg; diz(await ate(4) { r.seg > s0 + 1 }, "mexer na fila não corta o som")
        t.alternaMistura(); diz(await ate(5) { t.misturado && t.lugar == 0 } && t.atual == l[3], "misturar mantém a que toca")
        t.vai(t.fila.count - 1); _ = await ate(8) { r.seg > 1 }; t.busca(r.dur - 2); diz(await ate(10) { !t.anda }, "para no fim da lista")
        t.tocaAqui(); diz(await ate(8) { r.seg > 1 && t.anda }, "toca de novo depois do fim")
        let v = await a.letra(l[0]); diz(v?.temTempo == true && v?.versos.count == 3 && v?.versos[1].palavras.count == 2 && v?.pronuncia == true, "letra: \(v?.versos.map(\.pronuncia) ?? [])")
        Baixados.eu.baixa([l[0]]); diz(await ate(25) { Baixados.eu.tem[l[0].id] != nil }, "baixa: \(Baixados.eu.tem[l[0].id] ?? "-") \(Baixados.eu.ocupa()) bytes")
        t.toca([l[0]], de: "prova"); diz(await ate(8) { r.seg > 1.5 }, "toca a baixada: \(r.seg)")
        let id = await a.fazPlaylist("Prova", [l[0].id]); diz(id != nil && a.playlists.contains { $0.id == id }, "playlist nova")
        diz(await ate(10) { Ligados.eu.outros.contains { $0.tipo == "pc" } }, "vê o PC")
        a.favorita(l[2]); diz(await ate(15) { !t.anda }, "o PC pausa o iPhone")
        diz(await ate(15) { t.longe != nil && t.atual == l[3] && t.anda && t.mostra.count == 5 }, "mostra o que o PC toca: \(t.longe?.titulo ?? "-") \(t.atual?.t ?? "-") fila \(t.mostra.count)")
        t.proxima(); if let d = t.longe { await Ligados.eu.trazPraCa(d) }; diz(await ate(10) { t.longe == nil && t.tocando && t.atual == l[3] && r.seg > 21 }, "traz pro iPhone no mesmo segundo: \(r.seg)")
        if let d = Ligados.eu.outros.first { await Ligados.eu.leva(pra: d); diz(await ate(5) { !t.tocando }, "manda pro PC") }
        FileHandle.standardError.write(Data("FIM\n".utf8)); Caminho.eu.aberto = true
    }
}
extension Tocador { var estado: String { "\(tocando ? "tocando" : "parado")\(esperando ? ", esperando" : "")" } }
#endif
