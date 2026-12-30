import Foundation

struct Musica: Codable, Identifiable, Hashable, Sendable {
    let id, t, ti, a, p: String, ps: [String], al: String, n: Int, s: Double, c, g: String, y: Int, d: Double, f: String, at: Bool, bi: Int, gan: Double, k: String
    static func == (a: Musica, b: Musica) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
    /// Uma música que saiu da pasta, mas ainda está numa fila.
    static func sumida(_ id: String) -> Musica { Musica(id: id, t: "", ti: "", a: "", p: "", ps: [], al: "", n: 0, s: 0, c: "", g: "", y: 0, d: 0, f: "", at: false, bi: 0, gan: 0, k: "") }
}
struct Album: Codable, Identifiable, Hashable, Sendable { let k, t, a: String, y: Int, c: String, d: Double, l: [String]; var id: String { k } }
struct Artista: Codable, Identifiable, Hashable, Sendable { let n, c: String, l, pa: [String], so: Bool; var id: String { n } }
struct Grupo: Codable, Identifiable, Hashable, Sendable { let k, t, s: String, cor: [String], c: String; var l: [String]; let tipo: String; var id: String { k } }
struct Playlist: Codable, Identifiable, Hashable, Sendable { let id: String; var n: String; var l: [String] }

struct Tudo: Codable, Sendable { let l: [Musica], al: [Album], ar: [Artista], g: [String], p: [Playlist], r: [String], q: [String: Int], gs: [String: String] }
struct Achado: Codable, Sendable { let l, ar, al: [String] }
/// Uma frase entendida: as músicas escolhidas e cada pedido, com o que não deu pra entender.
struct Pedidos: Codable, Sendable, Equatable { struct Um: Codable, Sendable, Equatable { let txt, n: String, tem: Int, nao: String }; let l: [String], p: [Um] }

struct Verso: Sendable, Identifiable { let id: Int, em: Double, t: String, palavras: [(Double, String)]; var pronuncia = "" }
struct Letra: Sendable { var versos: [Verso]; var temTempo: Bool; var pronuncia: Bool }

/// Pra onde dá pra ir dentro de uma aba.
enum Rota: Hashable { case album(String), artista(String), mix(String), genero(String), epoca(String), lista(String), favoritas, playlists, artistas, albuns, musicas, generos, baixadas, adicionadas, recentes, ajustes, comprar, livros, livro(String), livrosServidor, faxina, mes, eq, amigos, amigosAjustes, amigo(String), conversa(String), dele(String, String), estante(String), listaJunto(String), dada(String), escondidas, versoes(String), descanso, ajuste(Ajuste) }
/// As páginas de dentro dos Ajustes.
enum Ajuste: String, Hashable { case visual, som, livros, capas, espaco, geral, servidor, tudo, perfil }

struct Falha: LocalizedError { let texto: String; init(_ t: String) { texto = t }; var errorDescription: String? { texto } }
