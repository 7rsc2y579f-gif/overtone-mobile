package app.overtone

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.time.LocalDate

/** A biblioteca inteira, do jeito que o app mostra. */
object Acervo {
    enum class Estado { VAZIO, LENDO, PRONTO, FALHOU }
    var estado by mutableStateOf(Estado.VAZIO); private set
    var porque by mutableStateOf(""); private set
    var musicas by mutableStateOf(listOf<Musica>()); private set
    var albuns by mutableStateOf(listOf<Album>()); private set
    var artistas by mutableStateOf(listOf<Artista>()); private set
    var playlists by mutableStateOf(listOf<Playlist>()); private set
    var recentes by mutableStateOf(listOf<String>()); private set
    var favoritas by mutableStateOf(setOf<String>()); private set
    var ordemFav by mutableStateOf(listOf<String>()); private set
    var vezes by mutableStateOf(mapOf<String, Int>()); private set
    var nomeGenero by mutableStateOf(mapOf<String, String>()); private set
    var mixes by mutableStateOf(listOf<Grupo>()); private set
    var generos by mutableStateOf(listOf<Grupo>()); private set
    var epocas by mutableStateOf(listOf<Grupo>()); private set
    var maisOuvidos by mutableStateOf(listOf<String>()); private set
    var unicas by mutableStateOf(listOf<String>()); private set
    var porId: Map<String, Musica> = emptyMap(); private set
    var porAlbum: Map<String, Album> = emptyMap(); private set
    var porArtista: Map<String, Artista> = emptyMap(); private set
    private var d = JSONObject()
    private var fi: Any = JSONObject.NULL
    private var lendo = false
    private var viDia: LocalDate? = null

    fun comCapa(c: String) = musicas.firstOrNull { it.c == c }
    fun m(l: List<String>): List<Musica> = l.mapNotNull { porId[it] ?: Amigos.fora[it] }
    fun album(x: Musica) = porAlbum[x.k]
    /** A mesma música em outros discos: ao vivo, remix, acústica. */
    fun versoes(x: Musica): List<Musica> { val b = x.ti.lowercase(); if (b.isEmpty()) return emptyList(); return m(porArtista[x.p]?.l ?: emptyList()).filter { it.p == x.p && it.ti.lowercase() == b } }

    private val arq get() = File(Pasta.dados, "lista.json")
    suspend fun abre() {
        if (lendo || !Casa.pronta) return; lendo = true
        try {
            if (Casa.local) { if (musicas.isEmpty()) estado = Estado.LENDO; d = Locais.le(); fi = JSONObject.NULL; monta(); return }
            if (d.length() == 0) withContext(Dispatchers.IO) { runCatching { JSONObject(if (Casa.demo) ctx.assets.open("demo.json").bufferedReader().readText() else arq.readText()) }.getOrNull() }?.let { o -> o.optJSONObject("d")?.let { d = it; fi = o.opt("fi") ?: JSONObject.NULL; monta() } }
            if (Casa.demo) return
            if (musicas.isEmpty()) estado = Estado.LENDO
            while (true) {
                val v = d.texto("v"); val n = Casa.json(if (v.isEmpty()) "" else "?v=" + Casa.cod(v), espera = 40)
                // (com "lendo" e a lista junto, a lista já serve)
                if (n.has("lendo") && !n.has("l") && !n.optBoolean("igual")) { delay(2000); continue }
                if (n.optBoolean("igual")) { n.opt("g")?.let { d.put("g", it) }; n.opt("m")?.let { d.put("m", it) } }
                else if (n.optJSONArray("l") != null) d = n else throw Falha(tr("That address answered, but it isn't the music server.", "Esse endereço respondeu, mas não é o servidor de músicas."))
                break
            }
            runCatching { Casa.json("/fichas") }.getOrNull()?.let { fi = it }
            monta(); val s = tudo(); withContext(Dispatchers.IO) { Pasta.grava(arq, s.toByteArray()) }
        } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { if (musicas.isEmpty()) { porque = Casa.motivo(e); estado = Estado.FALHOU } } finally { lendo = false }
    }
    private suspend fun tudo(): String { val a = d; val b = fi; return withContext(Dispatchers.Default) { JSONObject().put("d", a).put("fi", b).toString() } }
    private class Lido(val l: List<Musica>, val al: List<Album>, val ar: List<Artista>, val g: List<String>, val p: List<Playlist>, val r: List<String>, val q: Map<String, Int>, val gs: Map<String, String>)

    private suspend fun monta() {
        try {
            val s = Cerebro.cru("carrega", tudo())
            val t = withContext(Dispatchers.Default) { val o = JSONObject(s); val q = o.optJSONObject("q") ?: JSONObject(); val gs = o.optJSONObject("gs") ?: JSONObject()
                Lido(o.objetos("l").map(Musica::le), o.objetos("al").map { Album(it.texto("k"), it.texto("t"), it.texto("a"), it.optInt("y"), it.texto("c"), it.numero("d"), it.textos("l")) }, o.objetos("ar").map { Artista(it.texto("n"), it.texto("c"), it.textos("l"), it.textos("pa"), it.optBoolean("so")) }, o.textos("g"), o.objetos("p").map(Playlist::le), o.textos("r"), q.keys().asSequence().associateWith { q.optInt(it) }, gs.keys().asSequence().associateWith { gs.texto(it) }) }
            porId = t.l.associateBy { it.id }; porAlbum = t.al.associateBy { it.k }; porArtista = t.ar.associateBy { it.n }
            musicas = t.l; albuns = t.al; artistas = t.ar.filter { !it.so }; playlists = t.p; recentes = t.r; ordemFav = t.g; favoritas = t.g.toSet(); vezes = t.q; nomeGenero = t.gs
            sorteia(); estado = Estado.PRONTO; Amigos.bibliotecaMudou(); if (Casa.demo) android.util.Log.i("overtone", "pronta")
        } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { android.util.Log.w("overtone", e); if (musicas.isEmpty()) { porque = Casa.motivo(e); estado = Estado.FALHOU } }
    }
    private suspend fun grupos(f: String) = runCatching { Cerebro.lista(f, 0).objetos().map(Grupo::le) }.getOrDefault(emptyList())
    /** Os mixes mudam uma vez por dia. */
    suspend fun sorteia() {
        viDia = LocalDate.now()
        mixes = grupos("mixes").map { x -> val v = x.l.filter { !Habito.descansa(it) }; if (v.isEmpty()) x else x.copy(l = v) }
        generos = grupos("generos"); epocas = grupos("epocas")
        maisOuvidos = runCatching { Cerebro.lista("artistas", 16).textos() }.getOrDefault(emptyList())
        val todas = musicas.map { it.id }; unicas = runCatching { Cerebro.lista("versoes", todas).textos() }.getOrDefault(todas)
    }
    suspend fun voltou() { if (viDia != LocalDate.now() && musicas.isNotEmpty()) sorteia(); abre() }
    suspend fun trocaLingua() { if (d.length() > 0) monta() }
    fun esquece() {
        d = JSONObject(); fi = JSONObject.NULL; musicas = emptyList(); albuns = emptyList(); artistas = emptyList(); mixes = emptyList(); generos = emptyList(); epocas = emptyList(); playlists = emptyList(); recentes = emptyList()
        favoritas = emptySet(); ordemFav = emptyList(); vezes = emptyMap(); maisOuvidos = emptyList(); unicas = emptyList(); porId = emptyMap(); porAlbum = emptyMap(); porArtista = emptyMap(); estado = Estado.VAZIO; arq.delete()
    }

    // ---------------------------------------------------------------- o que a pessoa muda
    private fun contaPraFrente() { val o = json("q" to vezes, "g" to favoritas); vida.launch { runCatching { Cerebro.cru("gostos", o.toString()) } }; if (Casa.local) Locais.guarda() }
    fun favorita(x: Musica) {
        val sim = x.id !in favoritas; marca(x.id, sim); if (Casa.demo || Casa.local) return
        vida.launch { try { Casa.pede("/gosto", json("id" to x.id, "sim" to sim)) } catch (e: Exception) { marca(x.id, !sim); Recado.diz(Casa.motivo(e)) } }
    }
    private fun marca(id: String, sim: Boolean) { ordemFav = ordemFav - id; if (sim) { favoritas = favoritas + id; ordemFav = ordemFav + id } else favoritas = favoritas - id; contaPraFrente() }
    fun ouviu(id: String) {
        recentes = listOf(id) + (recentes - id); vezes = vezes + (id to (vezes[id] ?: 0) + 1); contaPraFrente()
        if (Casa.servidor) vida.launch { runCatching { Casa.pede("/ouvi", json("id" to id)) } }
    }
    private fun recebe(o: JSONObject) { o.optJSONObject("m")?.optJSONArray("p")?.let { playlists = it.objetos().map(Playlist::le) } }
    private fun aqui(l: List<Playlist>) { playlists = l; Locais.guarda() }
    suspend fun fazPlaylist(nome: String, l: List<String>): String? {
        if (Casa.local) { val p = Playlist("p" + java.util.UUID.randomUUID().toString().take(8), nome, l.distinct()); aqui(playlists + p); return p.id }
        return try { val o = Casa.json("/playlist", json("n" to nome, "l" to l)); recebe(o); o.texto("id").ifEmpty { null } } catch (e: Exception) { Recado.diz(Casa.motivo(e)); null }
    }
    fun poe(l: List<String>, em: Playlist) {
        val diz = { n: Int -> if (n == 0) tr("Already in ${em.n}", "Já está em ${em.n}") else tr("Added to ${em.n}", "Entrou em ${em.n}") }
        if (Casa.local) { val novas = l.filter { it !in em.l }; aqui(playlists.map { if (it.id == em.id) it.copy(l = it.l + novas) else it }); Recado.diz(diz(novas.size)) }
        else mexe(json("id" to em.id, "poe" to l), diz)
    }
    fun muda(p: Playlist, nome: String) = if (Casa.local) aqui(playlists.map { if (it.id == p.id) it.copy(n = nome) else it }) else mexe(json("id" to p.id, "n" to nome))
    fun arruma(p: Playlist, l: List<String>) { playlists = playlists.map { if (it.id == p.id) it.copy(l = l) else it }; if (Casa.local) Locais.guarda() else mexe(json("id" to p.id, "l" to l)) }
    fun apaga(p: Playlist) = if (Casa.local) aqui(playlists.filter { it.id != p.id }) else mexe(json("id" to p.id, "apaga" to true))
    private fun mexe(c: JSONObject, diz: ((Int) -> String)? = null) { vida.launch { try { val o = Casa.json("/playlist", c); recebe(o); if (diz != null) Recado.diz(diz(o.optInt("pos", 1))) } catch (e: Exception) { Recado.diz(Casa.motivo(e)) } } }

    // ---------------------------------------------------------------- o que os outros pedem
    /** "3 do Queen, 5 indies": se for um pedido, a lista pronta. Se for só um nome, nada. */
    suspend fun frase(t: String, sal: Int, tira: List<String>): Pedidos? = runCatching { Cerebro.objeto("frase", json("t" to t, "sal" to sal, "tira" to tira)) }.getOrNull()?.let { o -> Pedidos(o.textos("l"), o.objetos("p").map { Pedidos.Um(it.texto("txt"), it.texto("n"), it.optInt("tem"), it.texto("nao")) }) }
    suspend fun busca(q: String): Achado? = runCatching { Cerebro.objeto("busca", q) }.getOrNull()?.let { Achado(it.textos("l"), it.textos("ar"), it.textos("al")) }
    suspend fun parecidas(de: List<String>, n: Int = 24, evita: List<String> = emptyList()): List<Musica> = m(runCatching { Cerebro.lista("parecidas", json("de" to de.filter { it in porId }, "n" to n, "evita" to evita)).textos() }.getOrDefault(emptyList())).filter { !Habito.descansa(it.id) }
    suspend fun espalha(l: List<Musica>): List<Musica> { val r = m(runCatching { Cerebro.lista("espalha", l.map { it.id }).textos() }.getOrDefault(emptyList())); return if (r.size == l.size) r else l.shuffled() }

    /** O que está fixado no alto da biblioteca. Fica só neste celular. */
    var fixados by mutableStateOf(runCatching { JSONArray(guardado.getString("fixados", "[]")).textos() }.getOrDefault(emptyList())); private set
    fun fixa(q: String) { fixados = if (q in fixados) fixados - q else (listOf(q) + fixados).take(6); guardado.edit().putString("fixados", JSONArray(fixados).toString()).apply() }

    // ---------------------------------------------------------------- letra
    private val letras = HashMap<String, Letra>()
    suspend fun letra(x: Musica): Letra? {
        letras[x.id]?.let { return it }
        if (Casa.demo) { val l = listOf("This line already went by", "and this one is playing now", "the next one waits right here", "a little further down the page"); return Letra((0 until 14).map { Verso(it * 7.0 + 2, l[it % 4], emptyList()) }) }
        val l = if (Casa.local) Locais.letra(x) ?: return null else {
            var o = runCatching { Casa.json("/letra/" + x.id) }.getOrNull() ?: return null
            if ((o.optJSONArray("l")?.length() ?: 0) == 0 || o.optBoolean("mais")) runCatching { Casa.json("/letra/${x.id}?longe=1", espera = 30) }.getOrNull()?.let { if ((it.optJSONArray("l")?.length() ?: 0) > 0) o = it }
            withContext(Dispatchers.Default) { Letra.le(o.optJSONArray("l")) }
        }
        if (letras.size > 40) letras.clear(); letras[x.id] = l; return l
    }
}
