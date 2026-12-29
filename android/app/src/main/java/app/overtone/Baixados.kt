package app.overtone

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.Request
import org.json.JSONObject
import java.io.File
import kotlin.math.max

/** Com que qualidade o som vem: o arquivo como ele é, ou uma cópia mais leve feita pelo servidor. */
enum class Qualidade(val q: String) { ORIGINAL(""), ALTA("a"), LEVE("p");
    val nome get() = when (this) { ORIGINAL -> "Original"; ALTA -> "AAC 256 kbps"; LEVE -> "AAC 128 kbps" }
    companion object {
        fun de(k: String, padrao: Qualidade) = guardado.getString(k, null)?.let { v -> entries.firstOrNull { it.q == v } } ?: padrao
        fun poe(k: String, v: Qualidade) = guardado.edit().putString(k, v.q).apply()
        val agora get() = if (Rede.celular) de("qCelular", ALTA) else de("qWifi", ORIGINAL)
        val baixar get() = de("qBaixar", ORIGINAL)
    }
    /** O que pedir ao servidor. O Android não toca ALAC nem Atmos em Apple: o ALAC vem em FLAC, igual bit por bit, e o Atmos na cópia estéreo. */
    fun pra(x: Musica): String = when { this != ORIGINAL -> "?q=$q"; x.at -> "?q=a"; x.f.startsWith("ALAC") -> "?q=f"; else -> "" }
}

/** As músicas guardadas neste celular, pra ouvir sem rede. */
object Baixados {
    var tem by mutableStateOf(mapOf<String, String>()); private set
    var fila by mutableStateOf(listOf<String>()); private set
    val indo = mutableStateMapOf<String, Double>()
    private val tarefas = HashMap<String, Job>()
    private val indice get() = File(Pasta.dados, "baixados.json")
    fun abre() {
        if (!Casa.demo) runCatching { val o = JSONObject(indice.readText()); tem = o.keys().asSequence().associateWith { o.getString(it) }.filter { File(Pasta.musicas, it.value).exists() } }
        Pasta.musicas.listFiles()?.filter { it.name.endsWith(".meio") }?.forEach { it.delete() }
        // o que ficou esperando quando o app fechou continua
        runCatching { fila = org.json.JSONArray(guardado.getString("baixando", "[]")).textos().filter { it !in tem } }
    }
    private fun guarda() = Pasta.grava(indice, JSONObject(tem).toString().toByteArray())
    private fun guardaFila() = guardado.edit().putString("baixando", org.json.JSONArray(indo.keys.toList() + fila).toString()).apply()
    fun arquivo(id: String): File? = tem[id]?.takeIf { it.isNotEmpty() }?.let { File(Pasta.musicas, it) }
    /** Está neste celular, por ter sido baixada ou por já morar aqui. */
    fun aqui(id: String) = Casa.local && id in Acervo.porId || id in tem
    fun todas(l: List<String>) = l.isNotEmpty() && l.all { it in tem }
    fun andando(l: List<String>) = l.any { it in indo || it in fila }
    fun baixa(l: List<Musica>, quieto: Boolean = false) {
        if (!Casa.servidor) return; if (!quieto) Prontas.pediu(l.map { it.id }); val n = l.filter { !it.deAmigo && it.id !in tem && it.id !in indo && it.id !in fila }.map { it.id }.distinct()
        if (n.isEmpty()) return; fila = fila + n; if (!quieto) Recado.diz(if (n.size == 1) tr("Downloading", "Baixando") else tr("Downloading ${n.size} songs", "Baixando ${n.size} músicas")); segue()
    }
    fun segue() {
        if (!Casa.servidor || !Rede.tem) return
        while (indo.size < 2) {
            // (as que vêm sozinhas só andam no Wi-Fi)
            val id = fila.firstOrNull { !(Rede.celular && it in Prontas.minhas) } ?: break; fila = fila - id; indo[id] = 0.0
            tarefas[id] = vida.launch {
                var deu = false
                try { deu = traz(id) } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { android.util.Log.w("overtone", e) }
                indo.remove(id); tarefas.remove(id); if (!deu && id !in Prontas.minhas) Recado.diz(tr("A download stopped halfway.", "Um download parou no meio.")); guardaFila(); segue()
            }
        }
        guardaFila(); Trabalho.confere()
    }
    private suspend fun traz(id: String): Boolean {
        val x = Acervo.porId[id] ?: return true; val meio = File(Pasta.musicas, "$id.meio")
        val nome = withContext(Dispatchers.IO) {
            val c = Casa.rede.newBuilder().readTimeout(120, java.util.concurrent.TimeUnit.SECONDS).build().newCall(Request.Builder().url(Casa.url("/som/$id" + Qualidade.baixar.pra(x))).build())
            val fim = coroutineContext[Job]?.invokeOnCompletion { c.cancel() }
            try { c.execute().use { r ->
                val b = r.body; if (r.code != 200 || b == null) return@withContext null; val total = b.contentLength(); var n = 0L; var dito = 0.0
                b.byteStream().use { e -> meio.outputStream().use { s -> val p = ByteArray(65536); while (true) { ensureActive(); val k = e.read(p); if (k < 0) break; s.write(p, 0, k); n += k; if (total > 0) { val v = n.toDouble() / total; if (v - dito > 0.04) { dito = v; naTela { if (id in indo) indo[id] = v } } } } } }
                if (total > 0 && n != total) return@withContext null
                val ext = when (b.contentType()?.toString()?.substringBefore(';')) { "audio/flac", "audio/x-flac" -> "flac"; "audio/mpeg" -> "mp3"; "audio/ogg" -> "ogg"; "audio/wav" -> "wav"; else -> "m4a" }
                "$id.$ext".takeIf { File(Pasta.musicas, it).let { f -> f.delete(); meio.renameTo(f) } }
            } } finally { fim?.dispose(); meio.delete() }
        } ?: return false
        tem = tem + (id to nome); guarda(); return true
    }
    fun para(l: List<String>) { val s = l.toSet(); fila = fila.filter { it !in s }; for (id in l) { tarefas.remove(id)?.cancel(); indo.remove(id) }; segue() }
    fun tira(l: List<String>) { Prontas.tirou(l); para(l); for (id in l) arquivo(id)?.delete(); tem = tem - l.toSet(); guarda() }
    fun finge(l: List<String>) { tem = l.associateWith { "" } }
}

/** Deixa no celular, sozinho, o que você mais ouve. Só pelo Wi-Fi e até o tamanho que você escolher. */
object Prontas {
    val opcoes = listOf(500, 1000, 2000, 4000, 8000)
    private var l by mutableStateOf<Boolean?>(null); private var m by mutableStateOf<Int?>(null)
    var ligada: Boolean get() = l ?: guardado.getBoolean("prontas", false); set(v) { l = v; guardado.edit().putBoolean("prontas", v).apply(); if (v) roda() }
    var limite: Int get() = m ?: guardado.getInt("mbProntas", 1000); set(v) { m = v; guardado.edit().putInt("mbProntas", v).apply(); roda() }
    private fun conj(k: String) = guardado.getStringSet(k, emptySet())!!.toSet()
    private fun poe(k: String, v: Set<String>) = guardado.edit().putStringSet(k, v).apply()
    /** As que vieram por aqui, e não por um pedido da pessoa: só estas saem sozinhas. */
    private var mi by mutableStateOf<Set<String>?>(null)
    var minhas: Set<String> get() = mi ?: conj("prontasIds"); private set(v) { mi = v; poe("prontasIds", v) }
    private var mexendo = false
    /** A pessoa tirou uma que veio sozinha: não volta. */
    fun tirou(l: List<String>) { if (mexendo) return; val m = minhas intersect l.toSet(); if (m.isNotEmpty()) { minhas = minhas - m; poe("prontasNao", conj("prontasNao") + m) } }
    fun pediu(l: List<String>) { if (mexendo) return; val s = l.toSet(); if (minhas.any { it in s }) minhas = minhas - s; val r = conj("prontasNao"); if (r.any { it in s }) poe("prontasNao", r - s) }
    private fun peso(x: Musica): Long = (x.s * when (Qualidade.baixar) { Qualidade.ALTA -> 33_000; Qualidade.LEVE -> 17_000; else -> if (x.f.startsWith("FLAC") || x.f.startsWith("ALAC")) 115_000 else 42_000 }).toLong()
    fun roda() {
        val a = Acervo; val b = Baixados; if (!Casa.servidor || !ligada || a.musicas.isEmpty()) return
        val fav = a.ordemFav.sortedByDescending { a.vezes[it] ?: 0 }; val muito = a.vezes.filter { it.value >= 2 }.entries.sortedWith(compareBy({ -it.value }, { it.key })).map { it.key }
        val ja = HashSet<String>(); val quer = ArrayList<Musica>(); var soma = 0L; val teto = limite * 1_000_000L; val nao = conj("prontasNao"); val meus = minhas
        // uma da lista das mais tocadas pra cada favorita, até encher
        for (i in 0 until max(fav.size, muito.size)) for (l in listOf(fav, muito)) {
            val id = l.getOrNull(i) ?: continue; if (!ja.add(id)) continue; val x = a.porId[id] ?: continue; if (id in nao || Habito.descansa(id) || id !in meus && id in b.tem) continue
            val n = b.arquivo(id)?.length() ?: peso(x); if (soma + n > teto) continue; soma += n; quer += x
        }
        val saem = meus - quer.map { it.id }.toSet(); val novas = quer.filter { it.id !in b.tem }; mexendo = true
        try { if (saem.isNotEmpty()) { b.tira(saem.toList()); minhas = minhas - saem }; if (!Rede.celular && Rede.tem && novas.isNotEmpty()) { minhas = minhas + novas.map { it.id }; b.baixa(novas, true) } } finally { mexendo = false }
    }
    fun ocupa() = minhas.sumOf { Baixados.arquivo(it)?.length() ?: 0L }
}

/** Enquanto baixa, um aviso discreto segura o app acordado. */
class Trabalho : Service() {
    override fun onBind(i: Intent?): IBinder? = null
    override fun onStartCommand(i: Intent?, f: Int, id: Int): Int {
        val n = getSystemService(NotificationManager::class.java); n.createNotificationChannel(NotificationChannel("baixando", tr("Downloads", "Downloads"), NotificationManager.IMPORTANCE_LOW))
        val a = Notification.Builder(this, "baixando").setSmallIcon(R.drawable.ic_download_simple).setContentTitle(tr("Downloading songs", "Baixando músicas")).setOngoing(true).build()
        runCatching { if (Build.VERSION.SDK_INT >= 29) startForeground(41, a, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC) else startForeground(41, a) }.onFailure { stopSelf() }
        ligado = true; if (!precisa()) stopSelf(); return START_NOT_STICKY
    }
    override fun onTimeout(startId: Int, fgsType: Int) = stopSelf()
    override fun onDestroy() { ligado = false }
    companion object {
        private var ligado = false
        private fun precisa() = Baixados.indo.isNotEmpty()
        fun confere() { if (precisa() && !ligado) runCatching { ctx.startForegroundService(Intent(ctx, Trabalho::class.java)) } else if (!precisa() && ligado) ctx.stopService(Intent(ctx, Trabalho::class.java)) }
    }
}
