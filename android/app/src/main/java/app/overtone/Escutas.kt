package app.overtone

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.util.Base64
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.max
import kotlin.math.min

/** O que toca neste celular vai pro ListenBrainz da pessoa. Conta na metade da música, ou aos 4 minutos. Sem rede, espera e manda depois. */
object Escutas {
    var nome by mutableStateOf(""); private set
    var ligado by mutableStateOf(false); private set
    var aviso by mutableStateOf(""); private set
    var espera by mutableStateOf(listOf<JSONObject>()); private set
    private var chave = ""
    private var mandando = false
    private var disse = "" to 0L
    private val arq get() = File(Pasta.dados, "escutas.json")
    fun abre() { chave = Chaves.le("lb") ?: ""; ligado = chave.isNotEmpty(); nome = guardado.getString("lbNome", "") ?: ""; espera = runCatching { JSONArray(arq.readText()).objetos() }.getOrDefault(emptyList()) }
    private suspend fun fala(c: String, corpo: JSONObject?, k: String): Pair<Int, JSONObject> {
        val r = Request.Builder().url("https://api.listenbrainz.org/1/$c").header("Authorization", "Token $k"); if (corpo != null) r.post(corpo.toString().toByteArray().toRequestBody("application/json".toMediaType()))
        val (s, b) = Casa.manda(r.build(), 25); return s to runCatching { JSONObject(String(b)) }.getOrDefault(JSONObject())
    }
    /** Devolve o que deu errado, ou nada. */
    suspend fun entra(t: String): String? {
        val k = t.trim(); if (k.isEmpty() || k.any { it.code !in 33..126 }) return tr("Paste the code from your ListenBrainz settings.", "Cole o código que aparece nos ajustes do ListenBrainz.")
        val (s, o) = try { fala("validate-token", null, k) } catch (e: java.io.IOException) { return tr("I couldn't reach ListenBrainz.", "Não consegui falar com o ListenBrainz.") }
        val n = o.texto("user_name"); if (s != 200 || !o.optBoolean("valid") || n.isEmpty()) return if (s >= 500) tr("ListenBrainz isn't answering right now.", "O ListenBrainz não está respondendo agora.") else tr("ListenBrainz doesn't know this code.", "O ListenBrainz não reconhece esse código.")
        Chaves.poe("lb", k); chave = k; nome = n; guardado.edit().putString("lbNome", n).apply(); ligado = true; aviso = ""; disse = "" to 0L; Tocador.soaAqui?.let { agora(it) }; manda(); return null
    }
    fun sai() { Chaves.poe("lb", null); chave = ""; nome = ""; ligado = false; aviso = ""; espera = emptyList(); guarda(); guardado.edit().remove("lbNome").apply() }
    private fun dados(x: JSONObject, quando: Boolean): JSONObject {
        val m = json("artist_name" to x.texto("a"), "track_name" to x.texto("t"), "additional_info" to json("media_player" to "Overtone", "submission_client" to "Overtone", "duration" to x.optInt("s"))); if (x.texto("al").isNotEmpty()) m.put("release_name", x.texto("al"))
        return JSONObject().put("track_metadata", m).also { if (quando) it.put("listened_at", x.optLong("em")) }
    }
    private fun escuta(x: Musica, em: Long) = json("a" to x.a, "t" to x.ti.ifEmpty { x.t }, "al" to x.al, "s" to x.s.toInt(), "em" to em / 1000)
    /** "Ouvindo agora", na página da pessoa. */
    fun agora(x: Musica) {
        val ja = System.currentTimeMillis(); if (!ligado || Casa.demo || x.t.isEmpty() || x.a.isEmpty() || disse.first == x.id && ja - disse.second < max(60.0, x.s) * 1000) return; disse = x.id to ja
        val c = json("listen_type" to "playing_now", "payload" to JSONArray().put(dados(escuta(x, ja), false))); val k = chave; vida.launch { runCatching { fala("submit-listens", c, k) } }
    }
    fun quando(dur: Double) = min(240.0, dur / 2)
    fun conta(x: Musica, desde: Long) { if (!ligado || Casa.demo || x.t.isEmpty() || x.a.isEmpty()) return; espera = (espera + escuta(x, desde)).takeLast(5000); guarda(); manda() }
    private fun guarda() = Pasta.grava(arq, JSONArray(espera).toString().toByteArray())
    /** Manda o que está esperando, de 100 em 100. */
    fun manda() {
        if (mandando || !ligado || espera.isEmpty() || Casa.demo) return; mandando = true
        vida.launch { try { while (ligado && espera.isNotEmpty()) {
            val l = espera.take(100); val k = chave; val (s, o) = try { fala("submit-listens", json("listen_type" to if (l.size == 1) "single" else "import", "payload" to JSONArray(l.map { dados(it, true) })), k) } catch (e: java.io.IOException) { break }
            if (k != chave) break
            if (s == 200) { espera = espera.drop(l.size); aviso = ""; guarda() }
            else if (s == 400) { espera = espera.drop(l.size); guarda() }   // (ele não quer essas: não adianta insistir)
            else { if (s == 401) aviso = if (o.texto("error").lowercase().contains("email")) tr("ListenBrainz only accepts songs after you confirm the account's email.", "O ListenBrainz só aceita depois que você confirmar o e-mail da conta.") else tr("ListenBrainz doesn't know this code anymore. Sign in again.", "O ListenBrainz não reconhece mais o código. Entre de novo."); break }
        } } finally { mandando = false } }
    }
}

/** O nome e a foto da pessoa. Com servidor, são os mesmos do PC: moram lá. */
object Perfil {
    var nome by mutableStateOf(""); private set
    var foto by mutableStateOf<Bitmap?>(null); private set
    private val arq get() = File(Pasta.dados, "perfil.jpg")
    private var indo = false
    fun abre() { if (Casa.demo) { nome = "Lia"; foto = Inventada.capa("perfil", 240) } else { nome = guardado.getString("perfilNome", "") ?: ""; foto = BitmapFactory.decodeFile(arq.path) } }
    /** O que ainda não chegou no servidor. */
    private var faltam: Set<String> get() = guardado.getStringSet("perfilFalta", emptySet())!!.toSet(); set(v) = guardado.edit().putStringSet("perfilFalta", v).apply()
    private fun fica(n: String) { nome = n; guardado.edit().putString("perfilNome", n).apply(); Amigos.poeNome(n) }
    fun poeNome(v: String) { val n = v.trim().take(24); if (n == nome) return; fica(n); faltam = faltam + "nome"; vida.launch { acerta() } }
    private fun jpg(i: Bitmap, q: Int) = ByteArrayOutputStream().also { i.compress(Bitmap.CompressFormat.JPEG, q, it) }.toByteArray()
    fun poeFoto(i: Bitmap?) { if (i != null) { val q = quadrada(i, 480); foto = q; Pasta.grava(arq, jpg(q, 88)) } else { foto = null; arq.delete() }; faltam = faltam + "foto"; vida.launch { acerta() } }
    /** Uma volta: manda o que mudou aqui e pega o que mudou no PC. */
    suspend fun acerta() {
        if (indo || !Casa.servidor) return; indo = true
        try {
            val f = faltam
            if (f.isNotEmpty()) {
                val l = JSONObject(); if ("nome" in f) l.put("nome", nome); if ("foto" in f) l.put("foto", foto?.let { "data:image/jpeg;base64," + Base64.encodeToString(jpg(quadrada(it, 192), 90), Base64.NO_WRAP) } ?: "")
                Casa.json("/perfil", json("l" to l)); if ("foto" in f) guardado.edit().putString("perfilFoto", l.texto("foto")).apply(); faltam = faltam - f
            }
            val l = Casa.json("/perfil?desde=0").optJSONObject("l") ?: return; val ainda = faltam
            if ("nome" !in ainda && l.has("nome") && l.texto("nome") != nome) fica(l.texto("nome"))
            if ("foto" !in ainda && l.has("foto") && l.texto("foto") != (guardado.getString("perfilFoto", "") ?: "")) {
                val t = l.texto("foto"); guardado.edit().putString("perfilFoto", t).apply()
                if (t.isEmpty()) { foto = null; arq.delete() } else { val b = Base64.decode(t.substringAfterLast(','), Base64.DEFAULT); BitmapFactory.decodeByteArray(b, 0, b.size)?.let { foto = it; Pasta.grava(arq, b) } }
            }
        } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (_: Exception) {} finally { indo = false }
    }
    fun esquece() { nome = ""; foto = null; arq.delete(); guardado.edit().remove("perfilNome").remove("perfilFoto").remove("perfilFalta").apply() }
    /** O meio da foto, num quadrado. */
    fun quadrada(i: Bitmap, lado: Int): Bitmap { val k = lado / max(1f, min(i.width, i.height).toFloat()); val w = i.width * k; val h = i.height * k; return Bitmap.createBitmap(lado, lado, Bitmap.Config.ARGB_8888).also { Canvas(it).drawBitmap(i, null, RectF((lado - w) / 2, (lado - h) / 2, (lado + w) / 2, (lado + h) / 2), Paint(Paint.FILTER_BITMAP_FLAG)) } }
}
/** A foto da pessoa num círculo, ou a primeira letra do nome. */
@Composable fun Rosto(lado: Dp = 30.dp, m: Modifier = Modifier) {
    val f = Perfil.foto; val n = Perfil.nome
    if (f != null) Image(remember(f) { f.asImageBitmap() }, null, m.size(lado).clip(CircleShape).border(0.5.dp, Color.White.copy(alpha = 0.18f), CircleShape), contentScale = ContentScale.Crop)
    else if (n.isNotEmpty()) Inicial(n, lado, m) else Box(m.size(lado).background(Color.White.copy(alpha = 0.16f), CircleShape), Alignment.Center) { Ic("user", lado * 0.56f) }
}
/** Um círculo com a letra de alguém. */
@Composable fun Inicial(n: String, lado: Dp, m: Modifier = Modifier) = Box(m.size(lado).background(Color.White.copy(alpha = 0.18f), CircleShape), Alignment.Center) { Txt(n.trim().take(1).uppercase(), lado.value * 0.44f, 600) }
