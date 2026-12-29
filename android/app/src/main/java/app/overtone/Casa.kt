package app.overtone

import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import okhttp3.Call
import okhttp3.Callback
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** O que continua mesmo com a tela trocando. */
val vida = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate + kotlinx.coroutines.CoroutineExceptionHandler { _, e -> android.util.Log.w("overtone", e) })

/** De onde vêm as músicas: do servidor da pessoa, ou deste celular. O endereço é digitado no app e fica só aqui. */
object Casa {
    var demo = false
    private var e by mutableStateOf<String?>(null)
    private var l by mutableStateOf<Boolean?>(null)
    var endereco: String
        get() = e ?: (guardado.getString("casa", "") ?: "").also { e = it }
        set(v) { e = v; guardado.edit().putString("casa", v).apply() }
    /** Sem servidor: as músicas que já estão no celular. */
    var local: Boolean
        get() = l ?: guardado.getBoolean("local", false).also { l = it }
        set(v) { l = v; guardado.edit().putBoolean("local", v).apply() }
    val servidor: Boolean get() = !demo && !local && endereco.isNotEmpty()
    val pronta: Boolean get() = demo || local || endereco.isNotEmpty()

    /** "minha-casa.exemplo:8443/" vira "https://minha-casa.exemplo:8443". */
    fun arruma(t: String): String? {
        var s = t.trim(); if (s.isEmpty()) return null; if (!s.contains("://")) s = "https://$s"
        val u = s.toHttpUrlOrNull() ?: return null
        return u.newBuilder().encodedPath("/").query(null).fragment(null).username("").password("").build().toString().trimEnd('/')
    }
    fun url(caminho: String) = "$endereco/api/musica$caminho"
    val rede: OkHttpClient = OkHttpClient.Builder().connectTimeout(12, TimeUnit.SECONDS).readTimeout(30, TimeUnit.SECONDS).build()
    private val JSON = "application/json".toMediaType()

    suspend fun manda(r: Request, espera: Int = 20): Pair<Int, ByteArray> {
        val c = rede.newBuilder().readTimeout(espera.toLong(), TimeUnit.SECONDS).callTimeout(espera.toLong() + 15, TimeUnit.SECONDS).build().newCall(r)
        return suspendCancellableCoroutine { k ->
            k.invokeOnCancellation { c.cancel() }
            c.enqueue(object : Callback {
                override fun onFailure(call: Call, e: IOException) { if (k.isActive) k.resumeWithException(e) }
                override fun onResponse(call: Call, response: Response) { try { val b = response.use { it.body?.bytes() ?: ByteArray(0) }; if (k.isActive) k.resume(response.code to b) } catch (e: IOException) { if (k.isActive) k.resumeWithException(e) } }
            })
        }
    }
    suspend fun pede(caminho: String, corpo: JSONObject? = null, espera: Int = 20): ByteArray {
        if (demo) throw Falha("demo")
        if (endereco.isEmpty()) throw Falha(tr("Type your server's address first.", "Digite antes o endereço do servidor."))
        val r = Request.Builder().url(url(caminho)); if (corpo != null) r.header("X-Correio", "1").post(corpo.toString().toByteArray().toRequestBody(JSON))
        val (c, b) = manda(r.build(), espera)
        if (c !in 200..299) throw Falha(runCatching { JSONObject(String(b)).texto("erro") }.getOrDefault("").ifEmpty { tr("The server answered $c.", "O servidor respondeu $c.") })
        return b
    }
    suspend fun json(caminho: String, corpo: JSONObject? = null, espera: Int = 20): JSONObject {
        val b = pede(caminho, corpo, espera)
        return withContext(Dispatchers.Default) { runCatching { JSONObject(String(b)) }.getOrNull() } ?: throw Falha(tr("I didn't understand the server's answer.", "Não entendi a resposta do servidor."))
    }
    /** Confere se nesse endereço mora o servidor de músicas, sem trocar nada ainda. Devolve o que deu errado. */
    suspend fun prova(u: String): String? { val era = endereco; e = u; return try { val o = json("", espera = 40); if (o.has("tem") || o.has("lendo") || o.has("l")) null else tr("That address answered, but it isn't the music server.", "Esse endereço respondeu, mas não é o servidor de músicas.") } catch (x: kotlinx.coroutines.CancellationException) { throw x } catch (x: org.json.JSONException) { tr("That address answered, but it isn't the music server.", "Esse endereço respondeu, mas não é o servidor de músicas.") } catch (x: Exception) { motivo(x) } finally { e = era } }
    /** O que é do servidor, mas não é música: os livros e as capas deles. */
    suspend fun fora(caminho: String, espera: Int = 20): ByteArray {
        if (!servidor) throw Falha("demo"); val (c, b) = manda(Request.Builder().url(endereco + caminho).build(), espera)
        if (c != 200) throw Falha(tr("The server answered $c.", "O servidor respondeu $c.")); return b
    }
    /** Uma imagem ou lista de fora da casa. */
    suspend fun bytes(u: String, espera: Int = 20): ByteArray? {
        if (demo || !u.startsWith("https://") || u.toHttpUrlOrNull() == null) return null
        return runCatching { manda(Request.Builder().url(u).header("User-Agent", "Overtone").build(), espera) }.getOrNull()?.takeIf { it.first == 200 }?.second
    }
    fun cod(s: String): String = android.net.Uri.encode(s)

    /** O motivo, dito de um jeito que dá pra resolver. */
    fun motivo(e: Throwable): String = when (e) {
        is Falha -> e.texto
        is java.net.UnknownHostException -> if (Rede.tem) tr("I couldn't find that address. Is Tailscale on?", "Não achei esse endereço. O Tailscale está ligado?") else tr("No internet.", "Sem internet.")
        is javax.net.ssl.SSLException -> tr("The address didn't open with https. Try starting it with http://", "O endereço não abriu com https. Tente começar com http://")
        is IOException -> if (Rede.tem) tr("The server didn't answer. Is Tailscale on?", "O servidor não respondeu. O Tailscale está ligado?") else tr("No internet.", "Sem internet.")
        else -> e.message ?: e.javaClass.simpleName
    }
}

/** A rede agora: se tem, e se é a do chip. */
object Rede {
    var tem by mutableStateOf(true); private set
    var celular by mutableStateOf(false); private set
    var mudou: () -> Unit = {}
    fun liga() {
        val c = ctx.getSystemService(ConnectivityManager::class.java) ?: return
        fun le(k: NetworkCapabilities?) = naTela { val a = tem to celular; tem = k != null; celular = k?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == false; if (a != tem to celular) mudou() }
        le(c.getNetworkCapabilities(c.activeNetwork))
        runCatching { c.registerDefaultNetworkCallback(object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(n: Network, k: NetworkCapabilities) = le(k)
            override fun onLost(n: Network) = le(null)
        }) }
    }
}

/** As pastas onde o app guarda o que é dele. */
object Pasta {
    val dados by lazy { cria(ctx.filesDir, "dados") }
    val capas by lazy { cria(ctx.cacheDir, "capas") }
    val musicas by lazy { cria(ctx.filesDir, "musicas") }
    val livros by lazy { cria(ctx.filesDir, "livros") }
    val mandar by lazy { cria(ctx.cacheDir, "mandar") }
    private fun cria(d: File, n: String) = File(d, n).apply { mkdirs() }
    fun tamanho(f: File): Long = f.walkBottomUp().filter { it.isFile }.sumOf { it.length() }
    /** Grava inteiro ou não grava. */
    fun grava(f: File, b: ByteArray) { runCatching { val n = File(f.path + ".novo"); n.writeBytes(b); if (!n.renameTo(f)) { f.delete(); n.renameTo(f) } } }
}
