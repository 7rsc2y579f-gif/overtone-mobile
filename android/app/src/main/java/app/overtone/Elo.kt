package app.overtone

import android.net.Uri
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.Request
import org.json.JSONObject
import java.text.Normalizer
import java.util.concurrent.TimeUnit

/** Um link de música de outro app (Spotify, YouTube, Apple Music, Deezer): descobre qual é a música e acha a mesma na biblioteca. Só o próprio link vai pra fora. */
object Elo {
    private val casas = listOf("spotify.com", "spotify.link", "youtube.com", "youtu.be", "music.apple.com", "itunes.apple.com", "deezer.com", "deezer.page.link", "tidal.com", "soundcloud.com")
    /** O link que há no texto, se for de um desses. */
    fun link(t: String): Uri? {
        val i = t.indexOf("https://"); if (i < 0) return null; val u = Uri.parse(t.substring(i).takeWhile { !it.isWhitespace() }); val h = u.host?.lowercase() ?: return null
        return u.takeIf { casas.any { h == it || h.endsWith(".$it") } }
    }
    suspend fun qual(u: Uri): Pair<String, String> = withContext(Dispatchers.IO) {
        val h = u.host!!.lowercase()
        if ("youtu" in h) {
            val o = JSONObject(pega("https://www.youtube.com/oembed?format=json&url=" + Uri.encode(u.toString())).first); val t = o.optString("title"); val a = o.optString("author_name").removeSuffix(" - Topic")
            return@withContext if (" - " in t) limpa(t.substringAfter(" - ")) to t.substringBefore(" - ") else limpa(t) to a
        }
        val id = u.getQueryParameter("i") ?: u.lastPathSegment?.removePrefix("id") ?: ""
        if ("apple.com" in h && id.isNotEmpty() && id.all(Char::isDigit)) {
            val x = JSONObject(pega("https://itunes.apple.com/lookup?id=$id&country=" + (u.pathSegments.firstOrNull()?.takeIf { it.length == 2 } ?: "us")).first).optJSONArray("results")?.optJSONObject(0)
            if (x != null) return@withContext limpa(x.optString("trackName").ifEmpty { x.optString("collectionName") }) to x.optString("artistName")
        }
        val (s, fim) = pega(u.toString()); val f = Uri.parse(fim); val p = f.pathSegments; val k = p.indexOf("track")
        if ("deezer" in h && k >= 0 && p.getOrNull(k + 1)?.all(Char::isDigit) == true) { val o = JSONObject(pega("https://api.deezer.com/track/" + p[k + 1]).first); return@withContext limpa(o.optString("title")) to (o.optJSONObject("artist")?.optString("name") ?: "") }
        val t = marca(s, "og:title")
        if ("spotify" in (f.host ?: h)) limpa(t) to marca(s, "og:description").substringBefore(" · ") else if (" - " in t) limpa(t.substringAfter(" - ")) to t.substringBefore(" - ") else limpa(t) to ""
    }
    /** As da biblioteca que são essa música: o mesmo nome, do mesmo artista. */
    fun daqui(t: String, a: String): List<String> {
        val n = chao(t); val q = chao(a.substringBefore(",")); if (n.isEmpty()) return emptyList()
        return Acervo.musicas.filter { chao(limpa(it.t)) == n }.filter { val d = chao(it.a); q.isEmpty() || q in d || d.isNotEmpty() && d in q }.map { it.id }
    }
    private fun chao(s: String) = Normalizer.normalize(s, Normalizer.Form.NFKD).lowercase().filter { it.isLetterOrDigit() }
    /** Sem "(Official Video)", "[4K]" nem "feat. alguém". */
    private val sobra = Regex("""\s*[(\[][^)\]]*(official|video|audio|lyric|visuali|remaster|4k|hd|feat|ft\.|clipe|oficial)[^)\]]*[)\]]""", RegexOption.IGNORE_CASE)
    private val com = Regex("""\s+(feat|ft)\.? .*$""", RegexOption.IGNORE_CASE)
    private fun limpa(s: String) = s.replace(sobra, "").replace(com, "").trim().ifEmpty { s }
    private fun marca(s: String, n: String): String { val k = "property=\"$n\" content=\""; val i = s.indexOf(k); if (i < 0) return ""; return s.substring(i + k.length).substringBefore('"').replace("&quot;", "\"").replace("&#x27;", "'").replace("&#39;", "'").replace("&amp;", "&") }
    /** O texto da página e o endereço em que ela terminou. */
    private fun pega(u: String): Pair<String, String> = Casa.rede.newBuilder().callTimeout(14, TimeUnit.SECONDS).build().newCall(Request.Builder().url(u).header("User-Agent", "Mozilla/5.0").build()).execute().use { (it.body?.string() ?: "") to it.request.url.toString() }
}
