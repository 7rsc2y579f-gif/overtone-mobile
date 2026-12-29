package app.overtone

import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import kotlinx.coroutines.launch
import org.json.JSONObject
import kotlin.math.abs

/** Uma música do catálogo que a pessoa não tem. */
data class ItemZ(val id: String, val t: String, val a: String, val al: String, val c: String, val i: String, val dz: String, val ap: String, val s: Double, val por: String, val tem: Boolean, val feita: Boolean) {
    /** A capa vem do catálogo, que guarda por este nome. */
    val capa get() = if (c.length == 32) "dz:$c" else ""
    val dados get() = json("t" to t, "a" to a, "al" to al, "s" to s, "i" to i, "dz" to (dz.toLongOrNull() ?: dz), "c" to c, "ap" to ap)
    /** O link pra comprar: o da Apple, quando se sabe. */
    val link get() = if (ap.startsWith("https://")) ap else "https://music.apple.com/search?term=" + Casa.cod("$a $t")
    companion object {
        fun de(o: JSONObject): ItemZ? { val t = o.texto("t"); if (t.isEmpty()) return null; val a = o.texto("a"); val dz = o.texto("dz"); val m = o.opt("tem"); return ItemZ(o.texto("id").ifEmpty { "z$dz$t$a" }, t, a, o.texto("al"), o.texto("c"), o.texto("i"), dz, o.texto("ap"), o.numero("s"), o.texto("por"), if (m is Boolean) m else o.texto("tem").isNotEmpty(), o.optBoolean("ok")) }
    }
}

/** A lista de comprar depois, a mesma do site e do PC. */
object Quero {
    var l by mutableStateOf(listOf<ItemZ>()); private set
    var pronta by mutableStateOf(false); private set
    var erro by mutableStateOf(""); private set
    private var f by mutableStateOf<Set<String>?>(null)
    val fortes: Set<String> get() = f ?: (guardado.getStringSet("queroMuito", null)?.toSet() ?: emptySet()).also { f = it }
    var ouvindo by mutableStateOf(""); private set
    private var p: ExoPlayer? = null

    suspend fun abre() { if (Casa.demo) { l = inventados(6); f = l.take(2).map { it.id }.toSet(); pronta = true; return }; if (!Casa.servidor) { pronta = true; return }; try { poe(Casa.json("/comprar")); erro = "" } catch (e: Exception) { erro = Casa.motivo(e) }; pronta = true }
    fun inventados(n: Int) = Acervo.albuns.takeLast(40).take(n).mapIndexedNotNull { i, o -> ItemZ("d$i", Acervo.m(o.l).lastOrNull()?.t ?: o.t, o.a, o.t, o.c.take(8).repeat(4), "", "${i + 1}", "", 200.0, Acervo.artistas.getOrNull(i)?.n ?: "", false, false) }
    private fun poe(o: JSONObject) { if (o.optJSONArray("c") != null) l = o.objetos("c").mapNotNull(ItemZ::de) }
    fun tem(x: ItemZ) = l.any { it.id == x.id || x.dz.isNotEmpty() && it.dz == x.dz }
    private fun manda(o: JSONObject, bom: String = "") { vida.launch { try { poe(Casa.json("/comprar", o)); abre(); if (bom.isNotEmpty()) Recado.diz(bom) } catch (e: Exception) { Recado.diz(Casa.motivo(e)) } } }
    fun guarda(x: ItemZ) = manda(json("poe" to listOf(x.dados)), tr("Saved to buy later", "Guardada pra comprar depois"))
    fun tira(x: ItemZ) { l = l.filter { it.id != x.id }; manda(json("tira" to listOf(x.id))) }
    fun feita(x: ItemZ) = manda(json("feita" to listOf(x.id), "sim" to true), tr("Marked as bought", "Marcada como comprada"))
    fun forte(x: ItemZ) { val n = if (x.id in fortes) fortes - x.id else fortes + x.id; f = n; guardado.edit().putStringSet("queroMuito", n).apply() }

    /** Toca o trecho de 30 segundos do catálogo. A música que tocava para e espera. */
    fun ouve(x: ItemZ) {
        if (ouvindo == x.id) { cala(); return }; cala(); if (x.dz.isEmpty() || !Casa.servidor) { Recado.diz(tr("This one has no preview.", "Essa não tem trecho pra ouvir.")); return }
        Tocador.cede(); if (Livros.ligado) Livros.pausa(true); Foco.pede(); ouvindo = x.id
        p = ExoPlayer.Builder(ctx).build().apply {
            addListener(object : Player.Listener { override fun onPlaybackStateChanged(e: Int) { if (e == Player.STATE_ENDED) cala() }; override fun onPlayerError(e: PlaybackException) { cala(); Recado.diz(tr("This one has no preview.", "Essa não tem trecho pra ouvir.")) } })
            setMediaItem(MediaItem.fromUri(Casa.url("/previa?i=" + x.dz))); prepare(); play()
        }
    }
    fun cala() { ouvindo = ""; val x = p; p = null; x?.release() }

    /** Um link de música da Apple ou da Deezer vira um item, pelos catálogos abertos das duas. */
    suspend fun doLink(t: String): ItemZ? {
        val u = Regex("https?://\\S+").find(t)?.value?.let(Uri::parse) ?: return null; val h = u.host ?: ""; val s = u.pathSegments
        suspend fun le(e: String) = Casa.bytes(e)?.let { runCatching { JSONObject(String(it)) }.getOrNull() }
        if (h.endsWith("music.apple.com") || h == "itunes.apple.com") {
            val id = u.getQueryParameter("i") ?: if ("song" in s) s.last() else ""; val pais = s.firstOrNull()?.takeIf { it.length == 2 && it.all(Char::isLetter) } ?: "us"; if (id.isEmpty() || !id.all(Char::isDigit)) return null
            val x = le("https://itunes.apple.com/lookup?id=$id&country=$pais")?.objetos("results")?.firstOrNull() ?: return null; val n = x.texto("trackName"); val a = x.texto("artistName"); if (n.isEmpty() || a.isEmpty()) return null
            val d = json("t" to n, "a" to a, "al" to x.texto("collectionName"), "s" to x.numero("trackTimeMillis") / 1000, "ap" to x.texto("trackViewUrl").ifEmpty { u.toString() })
            // (o trecho e a capa vêm da Deezer, quando ela tem a mesma)
            le("https://api.deezer.com/search?q=${Casa.cod("$a $n")}&limit=5")?.objetos("data")?.firstOrNull { abs(it.numero("duration") - d.numero("s")) < 4 }?.let { y -> val z = daDeezer(y); for (k in z.keys()) if (d.texto(k).isEmpty()) d.put(k, z.get(k)) }
            return ItemZ.de(d)
        }
        if (h.endsWith("deezer.com") && "track" in s && s.last().all(Char::isDigit)) return le("https://api.deezer.com/track/" + s.last())?.takeIf { it.has("title") }?.let { ItemZ.de(daDeezer(it)) }
        return null
    }
    private fun daDeezer(y: JSONObject): JSONObject { val al = y.optJSONObject("album") ?: JSONObject(); return json("t" to y.texto("title"), "a" to (y.optJSONObject("artist") ?: JSONObject()).texto("name"), "al" to al.texto("title"), "s" to y.numero("duration"), "i" to y.texto("isrc"), "dz" to y.texto("id"), "c" to al.texto("md5_image")) }
}
