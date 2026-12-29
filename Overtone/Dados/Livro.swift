import Foundation
import PDFKit
import Vision

/// Abre um livro (EPUB, PDF ou TXT) e devolve só o que se lê: capítulos, parágrafos, capa, título e autor. As mesmas regras do PC.
struct Capitulo: Identifiable, Sendable { let id = UUID(); var t = "", p: [String] = [], le = true }
struct LivroAberto: Sendable { var t = "", a = "", lang = "", capa: Data?, caps: [Capitulo] = [], pag = 0, arquivo = "" }

private func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p) }
extension NSRegularExpression { func acha(_ s: String) -> Bool { firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil } }
private extension String {
    var junta: String { replacingOccurrences(of: "\u{ad}", with: "").split(whereSeparator: \.isWhitespace).joined(separator: " ") }
    var letras: String { String(lowercased().filter(\.isLetter)) }
}
private extension Character { var ehNumero: Bool { isASCII && isNumber } }

enum Leitura {
    static func abre(_ u: URL, anda: @escaping @Sendable (Int, Int) -> Bool) throws -> LivroAberto {
        let ext = u.pathExtension.lowercased(); var l: LivroAberto
        switch ext {
        case "epub": l = try Epub.abre(u); case "pdf": l = try LePdf.abre(u, anda); case "txt": l = try txt(u)
        default: throw Falha(tr("I can open EPUB, PDF and TXT.", "Só abro EPUB, PDF e TXT."))
        }
        l.arquivo = u.lastPathComponent; if l.t.trimmingCharacters(in: .whitespaces).isEmpty { l.t = u.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ") }
        l.caps = l.caps.compactMap { var c = $0; c.p.removeAll { !$0.contains { $0.isLetter || $0.isNumber } }; c.le = vale(c); return c.p.isEmpty ? nil : c }.flatMap(reparte)
        if l.caps.isEmpty { throw Falha(tr("I found no text in this book.", "Não achei texto nesse livro.")) }
        if !l.caps.contains(where: \.le) { for i in l.caps.indices { l.caps[i].le = true } }
        if l.lang.isEmpty || l.lang.lowercased().hasPrefix("un") { l.lang = lingua(l.caps) }; l.lang = String(l.lang.lowercased().prefix(2)); return l
    }
    /// Capítulo de horas a fio: corta nos títulos de dentro, ou em partes de uns 35 minutos.
    private static func reparte(_ c: Capitulo) -> [Capitulo] {
        if !c.le || c.p.reduce(0, { $0 + $1.utf8.count }) < 110_000 { return [c] }
        let d = c.p.indices.filter { titulo(c.p[$0]) }; var o: [Capitulo] = []
        if d.count >= 2 {
            if d[0] > 0 { o.append(Capitulo(t: c.t, p: Array(c.p[..<d[0]]))) }
            for (i, k) in d.enumerated() { let f = i + 1 < d.count ? d[i + 1] : c.p.count; if f > k + 1 { o.append(Capitulo(t: c.p[k], p: Array(c.p[(k + 1)..<f]))) } }
            return o.map { var x = $0; x.le = vale(x); return x }
        }
        var p: [String] = [], n = 1, s = 0; func nome() -> String { c.t.isEmpty ? tr("Part \(n)", "Parte \(n)") : tr("\(c.t), part \(n)", "\(c.t), parte \(n)") }
        for x in c.p { s += x.utf8.count; p.append(x); if s > 32_000 { o.append(Capitulo(t: nome(), p: p)); p = []; n += 1; s = 0 } }
        if !p.isEmpty { o.append(Capitulo(t: nome(), p: p)) }; return o
    }
    private static func txt(_ u: URL) throws -> LivroAberto {
        guard let b = try? Data(contentsOf: u) else { throw Falha(tr("I couldn't open the file.", "Não consegui abrir o arquivo.")) }
        let s = texto(b).replacingOccurrences(of: "\r\n", with: "\n"), bl = (s.contains("\n\n") ? s.components(separatedBy: "\n\n") : s.components(separatedBy: "\n")).map(\.junta).filter { !$0.isEmpty }
        var caps = [Capitulo()]; for b in bl { if titulo(b) { caps.append(Capitulo(t: b)) } else { caps[caps.count - 1].p.append(b) } }
        return LivroAberto(caps: caps)
    }
    static func texto(_ b: Data) -> String {
        if b.starts(with: [0xff, 0xfe]) || b.starts(with: [0xfe, 0xff]) { return String(data: b, encoding: .utf16) ?? "" }
        let s = String(data: b, encoding: .utf8) ?? String(data: b, encoding: .windowsCP1252) ?? String(decoding: b, as: UTF8.self); return s.hasPrefix("\u{feff}") ? String(s.dropFirst()) : s
    }

    private static let nao = re("(?i)^(sum[áa]rio|[íi]ndice.*|contents|table of contents|cr[ée]ditos|copyright.*|folha de rosto|capa|cover|title ?page|colof[ãa]o|colophon|ficha .*|refer[êe]ncias.*|bibliografia|bibliography|notas( de rodap[ée])?|notes|endnotes|footnotes|index|landmarks|outros t[íi]tulos.*|also by.*|sobre (o|a) (autor|autora|editora|livro)|about the (author|publisher)|newsletter.*|conhe[çc]a .*|half ?title.*|agradecimentos|acknowledge?ments?)$")
    private static let legal = re("(?i)\\bISBN\\b|all rights reserved|todos os direitos (desta edi[çc][ãa]o )?reservados|cip-brasil|dados internacionais de cataloga|library of congress|project gutenberg(-tm)? license|^dados de copyright$")
    private static let tit = re("(?i)^((cap[íi]tulo|chapter|parte|part|livro|book|canto|ato|act|cap\\.)\\s+([ivxlcdm]+|\\d+|um|dois|tr[êe]s|quatro|cinco|seis|sete|oito|nove|dez|onze|doze|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|primeir[oa]|segund[oa]|terceir[oa])\\b|(pr[óo]logo|ep[íi]logo|pref[áa]cio|posf[áa]cio|introdu[çc][ãa]o|prologue|epilogue|preface|foreword|introduction|conclus[ãa]o|conclusion|ap[êe]ndice|appendix)\\s*$)")
    private static func vale(_ c: Capitulo) -> Bool {
        let n = c.p.reduce(0) { $0 + $1.count }; if n < 60 || nao.acha(c.t.trimmingCharacters(in: .whitespaces)) { return false }
        if n < 7000, c.p.contains(where: legal.acha) { return false }
        // uma lista de capítulos dentro do livro: quase tudo linha curta terminando em número
        let num = c.p.filter { $0.utf8.count < 90 && ($0.last?.ehNumero ?? false) }.count; return !(c.p.count >= 6 && num * 10 >= c.p.count * 6)
    }
    private static func lingua(_ c: [Capitulo]) -> String {
        let s = c.filter(\.le).flatMap(\.p).prefix(120).joined(separator: " ").lowercased().split { !$0.isLetter }; var n: [Substring: Int] = [:]; for w in s { n[w, default: 0] += 1 }
        let v = [("pt", ["não", "que", "uma", "com", "ele", "você", "mais"]), ("en", ["the", "and", "of", "was", "that", "with", "you"]), ("es", ["el", "los", "una", "con", "pero", "las", "más"])].map { l in (l.0, l.1.reduce(0) { $0 + (n[Substring($1)] ?? 0) }) }
        return v.max { $0.1 < $1.1 }.flatMap { $0.1 > 3 ? $0.0 : nil } ?? "pt"
    }
    /// Linha curta com cara de título de capítulo.
    static func titulo(_ s: String) -> Bool { let n = s.count; return n < 90 && (s.first?.isUppercase ?? false) && !(n > 30 && s.contains(",")) && !s.hasSuffix(",") && !s.hasSuffix(";") && !(n > 40 && s.hasSuffix(".")) && tit.acha(s) }

    /// Divide a fita nos cortes. Antes do primeiro corte também é livro (capa, dedicatória).
    static func corta(_ fita: [String], _ c0: [(Int, String)]) -> [Capitulo] {
        let c = c0.enumerated().sorted { $0.element.0 != $1.element.0 ? $0.element.0 < $1.element.0 : $0.offset < $1.offset }.map { ($0.element.0, $0.element.1.contains("<") ? $0.element.1.replacingOccurrences(of: "<[^>]*>", with: " ", options: .regularExpression).junta : $0.element.1) }
        var d: [(Int, String)] = []
        for x in c { if let u = d.last, u.0 == x.0 { if x.1 != u.1, !x.1.isEmpty { d[d.count - 1].1 = u.1.isEmpty ? x.1 : (u.1.hasSuffix(".") ? String(u.1.dropLast()) : u.1) + ". " + x.1 } } else { d.append(x) } }
        if d.first.map({ $0.0 > 0 }) ?? true { d.insert((0, ""), at: 0) }
        func so(_ s: String) -> String { String(s.lowercased().filter { $0.isLetter || $0.isNumber }) }
        var o: [Capitulo] = []
        for (i, x) in d.enumerated() {
            let f = min(fita.count, i + 1 < d.count ? d[i + 1].0 : fita.count); if x.0 >= f { continue }; var p = Array(fita[x.0..<f]), t = x.1
            // o título impresso no começo do texto sai de lá: ele é lido uma vez só
            var resto = Substring(so(t)); while !resto.isEmpty, p.count > 1 { let a = so(p[0]); if a.isEmpty { p.removeFirst(); continue }; if !resto.hasPrefix(a) { break }; p.removeFirst(); resto = resto.dropFirst(a.count) }
            if t.isEmpty, p.count > 1, titulo(p[0]) || p[0].count < 8 && p[0].allSatisfy({ $0.ehNumero || "IVXLCDM. ".contains($0) }) { t = p.removeFirst() }
            // "Capítulo 1" e logo embaixo o nome dele, todo em maiúscula
            if p.count > 1, t.count < 16, tit.acha(t) { let n = p[0].count; if n > 2, n < 80, p[0].contains(where: \.isLetter), !p[0].contains(where: \.isLowercase) { let y = p.removeFirst().lowercased(); t = (t.hasSuffix(".") ? String(t.dropLast()) : t) + ". " + y.prefix(1).uppercased() + y.dropFirst() } }
            o.append(Capitulo(t: t, p: p))
        }
        return o
    }
}

// MARK: EPUB
private struct Zip {
    let b: [UInt8]; private var l: [String: (Int, Int, Int)] = [:]
    var nomes: [String] { Array(l.keys) }
    private func n2(_ i: Int) -> Int? { i >= 0 && i + 2 <= b.count ? Int(b[i]) | Int(b[i + 1]) << 8 : nil }
    private func n4(_ i: Int) -> Int? { guard let a = n2(i), let c = n2(i + 2) else { return nil }; return a | c << 16 }
    init?(_ d: Data) {
        b = [UInt8](d); if b.count < 22 { return nil }; var f = b.count - 22; let ate = max(0, b.count - 66000)
        while f >= ate, !(b[f] == 0x50 && b[f + 1] == 0x4b && b[f + 2] == 5 && b[f + 3] == 6) { f -= 1 }
        guard f >= ate, let n = n2(f + 10), var i = n4(f + 16) else { return nil }
        for _ in 0..<n {
            guard n4(i) == 0x02014b50, let m = n2(i + 10), let c = n4(i + 20), let a = n2(i + 28), let x = n2(i + 30), let k = n2(i + 32), let onde = n4(i + 42), i + 46 + a <= b.count else { break }
            l[String(decoding: b[(i + 46)..<(i + 46 + a)], as: UTF8.self).replacingOccurrences(of: "\\", with: "/")] = (onde, c, m); i += 46 + a + x + k
        }
    }
    private func acha(_ n: String) -> (Int, Int, Int)? { l[n] ?? l.first { $0.key.caseInsensitiveCompare(n) == .orderedSame }?.value }
    func tem(_ n: String) -> Bool { acha(n) != nil }
    func pega(_ n: String) -> Data? {
        guard let (o, c, m) = acha(n), let x = n2(o + 26), let y = n2(o + 28) else { return nil }; let i = o + 30 + x + y; guard c <= 96 << 20, i + c <= b.count else { return nil }
        let d = Data(b[i..<(i + c)]); return m == 0 ? d : m == 8 ? try? (d as NSData).decompressed(using: .zlib) as Data : nil
    }
    func texto(_ n: String) -> String? { pega(n).map(Leitura.texto) }
}
private enum Epub {
    enum No { case texto(String), abre(String, String, Bool), fecha(String) }
    /// Anda pelo XML ou HTML sem montar árvore: texto, marca que abre (nome, atributos, se já fecha) e marca que fecha.
    static func anda(_ s: String, _ f: (No) -> Void) {
        let b = Array(s.utf8), n = b.count; var i = 0
        func str(_ a: Int, _ z: Int) -> String { a < z ? String(decoding: b[a..<z], as: UTF8.self) : "" }
        func bate(_ i: Int, _ t: StaticString) -> Bool { let c = t.utf8CodeUnitCount; if i + c > n { return false }; for k in 0..<c where b[i + k] != t.utf8Start[k] { return false }; return true }
        func ate(_ i: Int, _ t: StaticString) -> Int { var k = i; while k < n { if bate(k, t) { return k }; k += 1 }; return n }
        func nome(_ s: String) -> String { String(s.split(separator: ":").last ?? "") }
        while i < n {
            var a = i; while a < n, b[a] != 0x3c { a += 1 }; if a > i { f(.texto(str(i, a))) }; if a >= n { break }
            if bate(a, "<!--") { i = min(n, ate(a + 4, "-->") + 3); continue }
            if bate(a, "<![CDATA[") { let e = ate(a + 9, "]]>"); f(.texto(str(a + 9, e))); i = min(n, e + 3); continue }
            var e = a + 1, asp: UInt8 = 0; while e < n { let c = b[e]; if asp == 0 { if c == 0x22 || c == 0x27 { asp = c } else if c == 0x3e { break } } else if c == asp { asp = 0 }; e += 1 }
            if e >= n { break }; i = e + 1; if a + 1 >= e || b[a + 1] == 0x3f || b[a + 1] == 0x21 { continue }
            let fecha = b[a + 1] == 0x2f, de = a + (fecha ? 2 : 1); var k = de; while k < e, b[k] > 0x20, b[k] != 0x2f { k += 1 }
            if fecha { f(.fecha(nome(str(de, k)))) } else { f(.abre(nome(str(de, k)), str(k, e), b[e - 1] == 0x2f)) }
        }
    }
    static func attr(_ a: String, _ k: String) -> String? {
        var r = a[...]
        while let p = r.range(of: k) {
            let antes = p.lowerBound == a.startIndex ? nil : a[a.index(before: p.lowerBound)]; r = r[p.upperBound...]; if let antes, !antes.isWhitespace { continue }
            var q = r.drop(while: \.isWhitespace); guard q.first == "=" else { continue }; q = q.dropFirst().drop(while: \.isWhitespace); guard let asp = q.first, asp == "\"" || asp == "'" else { continue }
            return solta(String(q.dropFirst().prefix { $0 != asp }))
        }
        return nil
    }
    private static let nomes: [String: String] = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "ensp": " ", "emsp": " ", "thinsp": " ", "mdash": "—", "ndash": "–", "hellip": "…", "ldquo": "“", "rdquo": "”", "lsquo": "‘", "rsquo": "’", "laquo": "«", "raquo": "»", "shy": "\u{ad}", "ordm": "º", "ordf": "ª", "deg": "°", "copy": "©", "bull": "·", "middot": "·", "szlig": "ß", "aelig": "æ", "oslash": "ø", "iexcl": "¡", "iquest": "¿", "euro": "€", "pound": "£", "sect": "§", "times": "×", "frac12": "½"]
    private static let acentos: [(String, String)] = [("acute", "\u{301}"), ("grave", "\u{300}"), ("circ", "\u{302}"), ("tilde", "\u{303}"), ("uml", "\u{308}"), ("cedil", "\u{327}"), ("ring", "\u{30a}")]
    /// Troca &amp;, &#233; e companhia pela letra.
    static func solta(_ s: String) -> String {
        if !s.contains("&") { return s }; var o = "", r = s[...]
        while let a = r.firstIndex(of: "&") {
            o += r[..<a]; r = r[a...]; guard let f = r.prefix(12).firstIndex(of: ";") else { o += "&"; r = r.dropFirst(); continue }
            let n = String(r[r.index(after: a)..<f]); var c: String?
            if n.hasPrefix("#x") || n.hasPrefix("#X") { c = UInt32(n.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String($0) } } else if n.hasPrefix("#") { c = UInt32(n.dropFirst()).flatMap(Unicode.Scalar.init).map { String($0) } }
            else { c = nomes[n]; if c == nil, let l = n.first, let k = acentos.first(where: { $0.0 == n.dropFirst() }) { c = (String(l) + k.1).precomposedStringWithCanonicalMapping } }
            if let c { o += c; r = r[r.index(after: f)...] } else { o += "&"; r = r.dropFirst() }
        }
        return o + r
    }
    /// O caminho de um arquivo dito a partir de outro.
    private static func perto(_ base: String, _ r0: String) -> String {
        let s = String(r0.prefix { $0 != "#" }), r = s.removingPercentEncoding ?? s; var v = r.hasPrefix("/") ? [] : Array(base.split(separator: "/").map(String.init).dropLast())
        for p in r.split(separator: "/") { if p == "." { continue }; if p == ".." { _ = v.popLast() } else { v.append(String(p)) } }; return v.joined(separator: "/")
    }

    private struct Pagina { var p: [String] = [], h: [(Int, String)] = [], id: [String: Int] = [:] }
    private static let bloco: Set<String> = ["p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "li", "br", "tr", "blockquote", "section", "article", "body", "hr", "dt", "dd", "td", "figure", "ul", "ol", "table", "pre"], mudas: Set<String> = ["head", "script", "style", "svg", "rt", "rp", "figcaption", "math", "nav"], hs: Set<String> = ["h1", "h2", "h3", "h4", "h5", "h6"]
    private static func pagina(_ s: String) -> Pagina {
        var o = Pagina(), b = "", mudo: [String] = [], nota: (String, String, Int)?, tit: Int?
        func fecha() { let t = b.junta; b = ""; if !t.isEmpty { o.p.append(t) } }
        anda(s) { n in
            switch n {
            case .texto(let t): if !mudo.isEmpty { return }; if nota != nil { nota!.1 += solta(t) } else { b += solta(t) }
            case .abre(let n0, let a, let ja):
                let n = n0.lowercased(); if mudas.contains(n) { if !ja { mudo.append(n) }; return }; if !mudo.isEmpty { return }
                if bloco.contains(n) { if n == "br" { b += " " } else { fecha() } }
                if let i = attr(a, "id") ?? attr(a, "name"), o.id[i] == nil { o.id[i] = o.p.count }
                // número de nota no meio da frase: guardado à parte, some se for só número ou asterisco
                if nota != nil { if nota!.0 == n, !ja { nota!.2 += 1 } } else if !ja, n == "sup" || n == "a" && (a.contains("noteref") || (attr(a, "href") ?? "").contains("#")) { nota = (n, "", 1) }
                if hs.contains(n) { tit = o.p.count }
            case .fecha(let n0):
                let n = n0.lowercased(); if mudo.last == n { mudo.removeLast(); return }; if !mudo.isEmpty { return }
                if let x = nota, x.0 == n { nota!.2 -= 1; if x.2 <= 1 { nota = nil; let l = x.1.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "[]()")); if !(l.count <= 4 && l.allSatisfy { $0.ehNumero || "*†‡".contains($0) }) { b += x.1 } } }
                if bloco.contains(n) { if let x = nota { b += x.1; nota = nil }; fecha(); if hs.contains(n), let k = tit { tit = nil; if k < o.p.count { o.h.append((k, o.p[k...].joined(separator: ". "))) } } }
            }
        }
        fecha(); return o
    }
    static func abre(_ u: URL) throws -> LivroAberto {
        let ruim = Falha(tr("This EPUB is damaged.", "Esse EPUB está com defeito.")); guard let d = try? Data(contentsOf: u) else { throw Falha(tr("I couldn't open the file.", "Não consegui abrir o arquivo.")) }; guard let z = Zip(d) else { throw ruim }
        if z.tem("META-INF/rights.xml") || (z.texto("META-INF/encryption.xml") ?? "").contains("xmlenc#aes") { throw Falha(tr("This book has copy protection, I can't read it.", "Esse livro tem trava de cópia, não consigo ler.")) }
        var opf = ""; if let c = z.texto("META-INF/container.xml") { anda(c) { if case .abre("rootfile", let a, _) = $0, opf.isEmpty { opf = attr(a, "full-path") ?? "" } } }
        if !z.tem(opf) { guard let k = z.nomes.first(where: { $0.hasSuffix(".opf") }) else { throw ruim }; opf = k }; guard let x = z.texto(opf) else { throw ruim }
        typealias Item = (via: String, tipo: String, prop: String)
        var l = LivroAberto(), man: [String: Item] = [:], esp: [(String, Bool)] = [], capa = "", dentro = "", ncx = ""
        anda(x) { n in
            switch n {
            case .abre(let n, let a, let ja):
                switch n {
                case "item": if let i = attr(a, "id"), let h = attr(a, "href") { man[i] = (perto(opf, h), attr(a, "media-type") ?? "", attr(a, "properties") ?? "") }
                case "itemref": if let i = attr(a, "idref") { esp.append((i, attr(a, "linear") != "no")) }
                case "spine": ncx = attr(a, "toc") ?? ""
                case "meta": if attr(a, "name") == "cover" { capa = attr(a, "content") ?? "" }
                default: break
                }
                if !ja { dentro = n }
            case .fecha: dentro = ""
            case .texto(let t):
                let t = solta(t).junta; if t.isEmpty { return }
                switch dentro { case "title": if l.t.isEmpty { l.t = t }; case "creator": l.a += (l.a.isEmpty ? "" : ", ") + t; case "language": if l.lang.isEmpty { l.lang = t }; default: break }
            }
        }
        func foto(_ v: String?) -> Data? { guard let v, let b = z.pega(v), b.count > 2500, UIImage(data: b) != nil else { return nil }; return b }
        l.capa = foto((man.values.first { $0.prop.contains("cover-image") } ?? man[capa] ?? man.first { $0.value.tipo.hasPrefix("image/") && ($0.key.lowercased().contains("cover") || $0.value.via.lowercased().contains("cover") || $0.value.via.lowercased().contains("capa")) }?.value)?.via)
        if l.capa == nil, let m = esp.first.flatMap({ man[$0.0] }), let s = z.texto(m.via) { var f: String?; anda(s) { if case .abre(let n, let a, _) = $0, f == nil, n == "img" || n == "image" { f = attr(a, "src") ?? attr(a, "xlink:href") ?? attr(a, "href") } }; l.capa = foto(f.map { perto(m.via, $0) }) }
        // tudo numa fita só de parágrafos; os capítulos são cortes nela
        var fita: [String] = [], arq: [String: (Int, [String: Int])] = [:], tits: [(Int, String)] = [], cortes: [(Int, String)] = [], comeco: [Int] = []; func ehNav(_ m: Item) -> Bool { m.prop.split(separator: " ").contains("nav") }
        for (i, sim) in esp where sim { guard let m = man[i], !ehNav(m), arq[m.via] == nil, let s = z.texto(m.via) else { continue }; let f = pagina(s), k = fita.count; comeco.append(k); arq[m.via] = (k, f.id); tits += f.h.map { ($0.0 + k, $0.1) }; fita += f.p }
        func acha(_ base: String, _ h: String) -> Int? { guard let (k, ids) = arq[perto(base, h)] else { return nil }; let p = h.split(separator: "#", maxSplits: 1); return k + (p.count > 1 ? ids[String(p[1]).removingPercentEncoding ?? String(p[1])] ?? 0 : 0) }
        if let n = man.values.first(where: ehNav)?.via, let s = z.texto(n) {
            var em = false, fim = false, a_: String?, t = ""
            anda(s) { x in
                switch x {
                case .abre("nav", let a, _): em = !fim && (attr(a, "epub:type").map { $0.contains("toc") } ?? true)
                case .fecha("nav"): if em { fim = true }; em = false
                case .abre("a", let a, _): if em { a_ = attr(a, "href"); t = "" }
                case .fecha("a"): if let h = a_ { a_ = nil; if let k = acha(n, h) { cortes.append((k, t.junta)) } }
                case .texto(let x): if a_ != nil { t += solta(x) }
                default: break
                }
            }
        }
        if cortes.count < 2, let n = man[ncx]?.via ?? man.values.first(where: { $0.tipo.contains("dtbncx") })?.via, let s = z.texto(n) {
            cortes = []; var t = "", em = false
            anda(s) { x in switch x { case .abre("navLabel", _, _): em = true; t = ""; case .fecha("navLabel"): em = false; case .texto(let x): if em { t += solta(x) }; case .abre("content", let a, _): if let h = attr(a, "src"), let k = acha(n, h) { cortes.append((k, t.junta)) }; default: break } }
        }
        // índice pobre: vale o título que está na própria página
        if cortes.count < 3, tits.count > cortes.count * 2 { cortes = tits }; if cortes.isEmpty { cortes = comeco.map { ($0, "") } }
        l.caps = Leitura.corta(fita, cortes); return l
    }
}

// MARK: PDF
private enum LePdf {
    struct Risca { var pag = 0, x0 = 0.0, x1 = 0.0, y = 0.0, tam = 0.0, t = "" }
    static func abre(_ u: URL, _ anda: (Int, Int) -> Bool) throws -> LivroAberto {
        guard let d = PDFDocument(url: u) else { throw Falha(tr("I couldn't open this PDF.", "Não consegui abrir esse PDF.")) }; if d.isLocked, !d.unlock(withPassword: "") { throw Falha(tr("This PDF asks for a password.", "Esse PDF pede senha.")) }
        let n = d.pageCount; var l = LivroAberto(), alt: [Int: Double] = [:], v: [Risca] = [], letras = 0; l.pag = n
        for i in 0..<n {
            autoreleasepool { if let p = d.page(at: i) { let c = p.bounds(for: .cropBox); alt[i] = c.height; for r in riscas(p, i, c) { letras += r.t.utf8.count; v.append(r) } } }
            if i % 4 == 0, !anda(i, n) { throw CancellationError() }; if i == 40, letras < 400 { break }   // foto de página não tem letra
        }
        if letras < min(n, 41) * 25 { v = try fotos(d, &alt, anda); if v.reduce(0, { $0 + $1.t.utf8.count }) < n * 25 { throw Falha(tr("The pages are photos and I found no text in them.", "As páginas desse PDF são fotos e não achei texto nelas.")) } }
        if let p = d.page(at: 0) { let c = p.bounds(for: .cropBox), k = 900 / max(1, c.height); l.capa = p.thumbnail(of: CGSize(width: c.width * k, height: 900), for: .cropBox).jpegData(compressionQuality: 0.88) }
        l.t = (d.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String ?? "").junta; l.a = (d.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String ?? "").junta
        let b = l.t.lowercased(); if l.t.count < 3 || b.contains("microsoft word") || [".indd", ".doc", ".docx", ".pdf"].contains(where: b.hasSuffix) { l.t = "" }
        var toc: [(Int, Int, String)] = []; func desce(_ o: PDFOutline, _ nivel: Int) { for i in 0..<o.numberOfChildren { if let c = o.child(at: i) { if let p = c.destination?.page { toc.append((nivel, d.index(for: p), (c.label ?? "").junta)) }; if nivel < 4 { desce(c, nivel + 1) } } } }; if let r = d.outlineRoot { desce(r, 1) }
        v = v.compactMap { var x = $0; x.t = ligas(x.t).junta; return x.t.isEmpty ? nil : x }; let (fita, cortes) = pagina(v, alt, toc); l.caps = Leitura.corta(fita, cortes); return l
    }
    private static func riscas(_ p: PDFPage, _ i: Int, _ c: CGRect) -> [Risca] {
        guard let s = p.selection(for: c) else { return [] }
        return s.selectionsByLine().compactMap { l in
            guard let t = l.string, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }; let b = l.bounds(for: p); if b.width < 0.5 || b.height > max(60, b.width * 3) { return nil }
            var tam = 0.0; if let a = l.attributedString, a.length > 0 { a.enumerateAttribute(.font, in: NSRange(location: 0, length: a.length)) { f, _, _ in if let f = f as? UIFont { tam = max(tam, Double(f.pointSize)) } } }
            if tam < 3 { tam = Double(b.height) * 0.8 }; return Risca(pag: i, x0: b.minX - c.minX, x1: b.maxX - c.minX, y: c.maxY - b.minY, tam: tam, t: t)
        }
    }
    /// Páginas que são fotos: quem lê é o leitor de texto do próprio iPhone, sem internet.
    private static func fotos(_ d: PDFDocument, _ alt: inout [Int: Double], _ anda: (Int, Int) -> Bool) throws -> [Risca] {
        var o: [Risca] = []; let n = d.pageCount
        for i in 0..<n {
            if !anda(i, n) { throw CancellationError() }
            autoreleasepool {
                guard let p = d.page(at: i) else { return }; let c = p.bounds(for: .cropBox), k = 2200 / max(c.width, c.height); let g = p.thumbnail(of: CGSize(width: c.width * k, height: c.height * k), for: .cropBox); guard let cg = g.cgImage else { return }
                let q = VNRecognizeTextRequest(); q.recognitionLevel = .accurate; q.usesLanguageCorrection = true; q.automaticallyDetectsLanguage = true; try? VNImageRequestHandler(cgImage: cg).perform([q])
                var v = (q.results ?? []).compactMap { r -> Risca? in guard let t = r.topCandidates(1).first?.string else { return nil }; let b = r.boundingBox; return Risca(pag: i, x0: b.minX * c.width, x1: b.maxX * c.width, y: (1 - b.minY) * c.height, tam: b.height * c.height, t: t) }
                // na foto cada linha sai com uma altura, conforme as letras que tem: as parecidas ficam com a do meio
                let a = v.map(\.tam).sorted(); if !a.isEmpty { let m = a[a.count / 2]; for j in v.indices where v[j].tam > m * 0.6 && v[j].tam < m * 1.45 { v[j].tam = m } }; alt[i] = c.height; o += v
            }
        }
        return o
    }
    private static func ligas(_ s: String) -> String {
        var o = ""; for c in s.unicodeScalars { switch c { case "ﬁ": o += "fi"; case "ﬂ": o += "fl"; case "ﬀ": o += "ff"; case "ﬃ": o += "ffi"; case "ﬄ": o += "ffl"; default: if c.value > 8, c.value != 0xfffd { o.unicodeScalars.append(c) } } }; return o.precomposedStringWithCanonicalMapping
    }
    private static let nota = re("^(\\d{1,3}|\\*{1,3})\\s*[\\p{Lu}“«]"), linhaSum = re("^(.*?\\p{L}.*?)[\\s.…·_]{2,}\\s*(\\d{1,4})\\s*$")

    /// Das linhas soltas de cada página pros parágrafos: tira cabeçalho e número, junta a palavra partida, acha os títulos.
    private static func pagina(_ l0: [Risca], _ alt: [Int: Double], _ toc: [(Int, Int, String)]) -> ([String], [(Int, String)]) {
        var l = l0, h: [Int: Int] = [:]; for x in l { h[Int((x.tam * 2).rounded()), default: 0] += x.t.utf8.count }; let corpo = Double(h.max { $0.value < $1.value }?.key ?? 20) / 2, imp0 = sumario(l, alt)
        // cabeçalho e rodapé: na beira da página e iguais em várias, fora o número
        func beira(_ x: Risca) -> Bool { let a = alt[x.pag] ?? 800; return x.y < a * 0.11 || x.y > a * 0.89 }
        var v: [String: Set<Int>] = [:], igual: [String: Int] = [:]; for x in l where beira(x) { v[x.t.letras, default: []].insert(x.pag); igual[x.t, default: 0] += 1 }
        l.removeAll { x in
            if !beira(x) { return false }; let n = x.t.count, num = n < 12 && x.t.contains { $0.ehNumero } && !x.t.contains(where: \.isLetter) || n < 8 && x.t.allSatisfy { "ivxlc".contains($0) }
            return num || (v[x.t.letras]?.count ?? 0) >= 3 && (!Leitura.titulo(x.t) || (igual[x.t] ?? 0) >= 3)
        }
        var pe = (0, false); l.removeAll { x in if pe.0 != x.pag { pe = (x.pag, false) }; if !pe.1, x.y > (alt[x.pag] ?? 800) * 0.5, x.t.count > 15, x.tam < corpo * 0.93 || x.t.contains("(N. d"), nota.acha(x.t) { pe.1 = true }; return pe.1 }
        var esq: [Int: (Double, Double)] = [:]; for (p, v) in Dictionary(grouping: l, by: \.pag) { let a = v.map(\.x0).sorted(), b = v.map(\.x1).sorted(); esq[p] = (a[a.count / 4], b[b.count * 3 / 4]) }
        var vaos: [Double] = []; for (a, b) in zip(l, l.dropFirst()) where a.pag == b.pag && b.y > a.y { vaos.append(b.y - a.y) }; vaos.sort(); let vao = vaos.isEmpty ? corpo * 1.3 : vaos[vaos.count / 2]
        var fita: [String] = [], cortes: [(Int, String)] = [], pagi: [Int: Int] = [:], ant: Risca?, eraTit = false
        func fim(_ s: String) -> Bool { guard let c = s.reversed().first(where: { !"”\"’»)".contains($0) }) else { return false }; return ".!?…:".contains(c) }
        for x in l {
            let (e, d) = esq[x.pag] ?? (0, 500), tit = x.tam > corpo * 1.18 && x.t.count < 80 && x.t.contains(where: \.isLetter) || Leitura.titulo(x.t); if pagi[x.pag] == nil { pagi[x.pag] = fita.count }
            var quebra = true
            if let a = ant {
                if tit != eraTit { quebra = true } else if tit { quebra = a.pag != x.pag || x.y - a.y > x.tam * 2.6 }
                else {
                    let muda = a.pag != x.pag, recuo = x.x0 > e + corpo * 0.7 && x.x0 < e + corpo * 6, longe = !muda && x.y - a.y > vao * 1.45, curta = a.x1 < d - (d - e) * 0.12
                    quebra = (recuo || curta || longe) && (fim(a.t) || longe) || (x.t.hasPrefix("—") || x.t.hasPrefix("–")) && fim(a.t)
                }
            }
            if quebra || fita.isEmpty { if tit { cortes.append((fita.count, "")) }; fita.append(x.t) } else {
                let u = fita.count - 1, parte = ["-", "\u{ad}", "‐"].contains { fita[u].hasSuffix($0) } && (fita[u].dropLast().last?.isLetter ?? false) && (x.t.first?.isLowercase ?? false)
                if parte { fita[u].removeLast() } else { fita[u] += "\u{1}" }; fita[u] += x.t
            }
            eraTit = tit; ant = x
        }
        var conta: [String: Int] = [:]; for p in fita { for w in p.split(whereSeparator: { $0 == " " || $0 == "\u{1}" }) { let k = w.lowercased().trimmingCharacters(in: CharacterSet.letters.inverted); if !k.isEmpty { conta[k, default: 0] += 1 } } }
        fita = fita.map { cola($0, conta) }; for i in cortes.indices { cortes[i].1 = fita[cortes[i].0] }; let total = fita.reduce(0) { $0 + $1.utf8.count }, caras = { (k: Int) in fita[k].letras }
        // o índice do próprio PDF ganha dos títulos adivinhados
        let ni = (1...3).first { n in toc.filter { $0.0 <= n }.count >= 3 } ?? 1
        let t: [(Int, String)] = toc.filter { $0.0 <= ni }.compactMap { t in for p in t.1..<(t.1 + 6) { if let k = pagi[p] { let a = t.2.letras; let ja = (k..<max(k, min(k + 14, fita.count))).first { let b = caras($0); return b.count > 2 && a.contains(b) }; return (ja ?? k, t.2) } }; return nil }
        let imp: [(Int, String)] = imp0.compactMap { (p, t) in guard let k = pagi[p] else { return nil }; let a = t.letras; let i = (k..<max(k, min(k + 14, fita.count))).first { let b = caras($0); return b.count > 2 && (a.contains(b) || b.hasPrefix(a) || parecido(a, b) > 0.72) } ?? k; return (i, t) }
        if t.count >= 3 { cortes = t } else if imp.count >= 3 { cortes = imp } else { let forte = cortes.filter { Leitura.titulo($0.1) }; if forte.count >= 3 { cortes = forte }; if cortes.count > 6, total / cortes.count < 900 { cortes = [] } }
        if cortes.count < 2, total > 60000 { var s = 0, n = 1; cortes = [(0, tr("Part 1", "Parte 1"))]; for (i, p) in fita.enumerated() { s += p.utf8.count; if s > 30000 { s = 0; n += 1; cortes.append((i + 1, tr("Part \(n)", "Parte \(n)"))) } } }
        return (fita, cortes)
    }
    /// Junta de novo a palavra que a quebra de linha partiu sem deixar hífen, olhando se ela aparece inteira no resto do livro.
    private static func cola(_ p: String, _ conta: [String: Int]) -> String {
        if !p.contains("\u{1}") { return p }; func n(_ w: String) -> Int { conta[w.lowercased()] ?? 0 }; var o = ""
        for (i, x) in p.split(separator: "\u{1}", omittingEmptySubsequences: false).enumerated() {
            if i > 0 {
                let a = String(o.reversed().prefix(while: \.isLetter).reversed()), b = String(x.prefix(while: \.isLetter)), ab = n(a + b), so = min(n(a), n(b))
                let junto = !a.isEmpty && !b.isEmpty && (b.first?.isLowercase ?? false) && (ab > 0 && so < 4 && ab * 2 >= so || so <= 1 && n(a) <= 1 && n(b) <= 1 && a.count < 9 && b.count < 7); if !junto { o += " " }
            }
            o += x
        }
        return o
    }
    /// O sumário impresso nas primeiras páginas: cada título é procurado no alto de uma página mais pra frente.
    private static func sumario(_ l: [Risca], _ alt: [Int: Double]) -> [(Int, String)] {
        var por: [Int: [String]] = [:]; let ult = l.last?.pag ?? 0
        for x in l where x.pag < 25 || x.pag * 8 < ult { let s = x.t as NSString; if let m = linhaSum.firstMatch(in: x.t, range: NSRange(location: 0, length: s.length)) { let t = s.substring(with: m.range(at: 1)); if t.count < 90 { por[x.pag, default: []].append(t.trimmingCharacters(in: CharacterSet(charactersIn: " .…·"))) } } }
        let pg = por.filter { $0.value.count >= 4 }.sorted { $0.key < $1.key }; guard let fim = pg.last?.key else { return [] }
        let topo = l.filter { $0.pag > fim && $0.y < (alt[$0.pag] ?? 800) * 0.5 && $0.t.count < 110 }.map { ($0.pag, $0.t.letras) }.filter { $0.1.count > 3 }; var o: [(Int, String)] = [], i = 0
        for t in pg.flatMap(\.value) { let a = t.letras; if a.count < 4 || i >= topo.count { continue }; if let k = topo[i...].firstIndex(where: { $0.1 == a || $0.1.count > 8 && a.hasPrefix($0.1) || a.count > 8 && $0.1.hasPrefix(a) || a.count > 5 && parecido(a, $0.1) > 0.72 }) { o.append((topo[k].0, t)); i = k + 1 } }
        return o
    }
    /// Quanto dois textos se parecem, de 0 a 1, pelos pares de letras.
    private static func parecido(_ a: String, _ b: String) -> Double {
        let x = Array(a), y = Array(b); if x.count > y.count * 2 || y.count > x.count * 2 || x.count < 2 || y.count < 2 { return 0 }; var m: [String: Int] = [:]; for (p, q) in zip(y, y.dropFirst()) { m[String([p, q]), default: 0] += 1 }
        var k = 0; for (p, q) in zip(x, x.dropFirst()) { let s = String([p, q]); if let c = m[s], c > 0 { m[s] = c - 1; k += 2 } }; return Double(k) / Double(x.count + y.count - 2)
    }
}
