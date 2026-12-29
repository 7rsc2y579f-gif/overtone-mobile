package app.overtone

import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** As músicas que já estão no celular, no mesmo formato da lista do servidor: daí pra frente o app é igual. */
object Locais {
    val licenca: String get() = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
    fun pode() = ctx.checkSelfPermission(licenca) == PackageManager.PERMISSION_GRANTED
    private val meu get() = File(Pasta.dados, "local.json")
    private val sons get() = File(Pasta.dados, "local-sons.json")
    @Volatile private var capas: Map<String, Long> = emptyMap()

    fun uri(id: String): Uri? = id.removePrefix("t").toLongOrNull()?.let { ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, it) }

    suspend fun le(): JSONObject = withContext(Dispatchers.IO) {
        if (!pode()) throw Falha(tr("Overtone needs your permission to see the songs on this phone.", "O Overtone precisa da sua permissão pra ver as músicas deste celular."))
        val l = JSONArray(); val gs = JSONObject(); val c = HashMap<String, Long>(); val velho = runCatching { JSONObject(sons.readText()) }.getOrDefault(JSONObject()); val novo = JSONObject()
        val novas = Build.VERSION.SDK_INT >= 30
        val q = mutableListOf("_id", "title", "artist", "album", "album_id", "track", "duration", "year", "date_added", "mime_type", "_size"); if (novas) q += listOf("genre", "album_artist", "bitrate")
        ctx.contentResolver.query(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, q.toTypedArray(), "is_music != 0 AND duration >= 30000", null, "title")?.use { k ->
            val n = q.withIndex().associate { it.value to it.index }
            fun t(x: String) = n[x]?.let { k.getString(it) }?.takeIf { it != "<unknown>" }?.trim() ?: ""
            fun i(x: String) = n[x]?.let { k.getLong(it) } ?: 0L
            while (k.moveToNext()) {
                val id = "t${i("_id")}"; val al = i("album_id"); c.putIfAbsent("tel:$al", i("_id")); val g = t("genre"); if (g.isNotEmpty()) gs.put(g, g)
                val marca = "${i("_size")}"; val mime = t("mime_type"); val taxa = i("bitrate") / 1000
                val som = velho.optJSONArray(id)?.takeIf { it.optString(0) == marca }?.optString(1) ?: formato(id, mime, taxa)
                novo.put(id, JSONArray().put(marca).put(som))
                val faixa = i("track").toInt().let { if (it >= 1000) it % 1000 else it }
                l.put(JSONArray().put(id).put(t("title")).put(t("artist")).put(t("album")).put(faixa).put(i("duration") / 1000).put(0).put("tel:$al").put(t("album_artist")).put(g).put(i("year")).put(i("date_added") / 86400).put(som))
            }
        } ?: throw Falha(tr("I couldn't read the songs on this phone.", "Não consegui ler as músicas deste celular."))
        capas = c; Pasta.grava(sons, novo.toString().toByteArray())
        val m = runCatching { JSONObject(meu.readText()) }.getOrDefault(JSONObject())
        JSONObject().put("tem", true).put("v", "local").put("gs", gs).put("l", l).put("g", m.optJSONArray("g") ?: JSONArray())
            .put("m", JSONObject().put("p", m.optJSONArray("p") ?: JSONArray()).put("r", m.optJSONArray("r") ?: JSONArray()).put("t", JSONArray()).put("q", m.optJSONObject("q") ?: JSONObject()))
    }
    /** O FLAC diz no começo do arquivo quantos bits e em que taxa foi gravado. */
    private fun formato(id: String, mime: String, taxa: Long): String {
        if (mime.contains("flac")) runCatching {
            val b = ByteArray(26); uri(id)?.let { u -> ctx.contentResolver.openInputStream(u)?.use { var n = 0; while (n < 26) { val r = it.read(b, n, 26 - n); if (r < 0) break; n += r } } }
            if (String(b, 0, 4, Charsets.ISO_8859_1) == "fLaC") {
                val u = { i: Int -> b[i].toInt() and 255 }; val hz = (u(18) shl 12) or (u(19) shl 4) or (u(20) shr 4); val bits = (((u(20) and 1) shl 4) or (u(21) shr 4)) + 1
                if (hz > 0) return "FLAC $bits/" + (if (hz % 1000 == 0) "${hz / 1000}" else java.util.Locale.US.let { "%.1f".format(it, hz / 1000.0) }).replace('.', ',')
            }
        }
        val n = when { mime.contains("flac") -> "FLAC"; mime.contains("mpeg") -> "MP3"; mime.contains("mp4") || mime.contains("aac") || mime.contains("m4a") -> "M4A"; mime.contains("ogg") -> "OGG"; mime.contains("opus") -> "OPUS"; mime.contains("wav") -> "WAV"; else -> "" }
        return if (taxa > 0 && n.isNotEmpty() && n != "FLAC") "$n $taxa" else n
    }
    fun capa(c: String, lado: Int): Bitmap? {
        val s = capas[c] ?: return null
        return runCatching {
            if (Build.VERSION.SDK_INT >= 29) ctx.contentResolver.loadThumbnail(ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, s), Size(lado, lado), null)
            else ctx.contentResolver.openInputStream(ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), c.removePrefix("tel:").toLong()))?.use { android.graphics.BitmapFactory.decodeStream(it) }
        }.getOrNull()
    }
    private var espera: Job? = null
    fun guarda() {
        if (!Casa.local) return; espera?.cancel()
        espera = vida.launch { delay(400); val a = Acervo; val o = JSONObject().put("g", JSONArray(a.ordemFav)).put("p", JSONArray(a.playlists.map { it.json() })).put("r", JSONArray(a.recentes.take(300))).put("q", JSONObject(a.vezes)).toString(); withContext(Dispatchers.IO) { Pasta.grava(meu, o.toByteArray()) } }
    }
    /** Sem servidor, a letra vem do LRCLIB, que é aberto. Só vão o nome da música e o do artista. */
    var procuraLetra: Boolean get() = guardado.getBoolean("letrasFora", true); set(v) = guardado.edit().putBoolean("letrasFora", v).apply()
    suspend fun letra(x: Musica): Letra? {
        if (!procuraLetra || !Rede.tem) return null
        val b = Casa.bytes("https://lrclib.net/api/get?artist_name=${Casa.cod(x.p.ifEmpty { x.a })}&track_name=${Casa.cod(x.t)}&album_name=${Casa.cod(x.al)}&duration=${x.s.toInt()}") ?: return null
        return withContext(Dispatchers.Default) { runCatching { val o = JSONObject(String(b)); Letra.lrc(o.texto("syncedLyrics").ifEmpty { o.texto("plainLyrics") }.ifEmpty { return@runCatching Letra(emptyList()) }) }.getOrNull() }
    }
}
