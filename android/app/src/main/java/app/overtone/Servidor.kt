package app.overtone

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.runInterruptible
import kotlinx.coroutines.withContext
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.Normalizer
import java.util.concurrent.TimeUnit

/** Um livro escrito (EPUB, PDF, TXT) da estante do servidor. */
data class LivroCasa(val id: String, val t: String, val a: String, val ext: String, val capa: String, val tam: Long) { val arte get() = if (capa.isEmpty()) "" else "sv:$capa" }

/** Os livros que já estão no servidor, pra virar audiobook com um toque. */
object Servidor {
    var l by mutableStateOf(listOf<LivroCasa>()); private set
    var pronta by mutableStateOf(false); private set
    var erro by mutableStateOf(""); private set
    var indo by mutableStateOf(""); private set
    var feito by mutableStateOf(0.0); private set
    private var j: Job? = null
    private val arq get() = File(Pasta.dados, "servidor.json")
    /** Sem acento, sem sinal, em minúsculas. */
    fun liso(t: String) = Normalizer.normalize(t, Normalizer.Form.NFD).filter { it.isLetterOrDigit() }.lowercase()
    fun mesmo(t: String, a: String, u: String, b: String): Boolean { val x = liso(t); val c = liso(a); val d = liso(b); return x.isNotEmpty() && x == liso(u) && (c == d || c.isEmpty() || d.isEmpty()) }
    /** Os que ainda não estão na estante. */
    val fora: List<LivroCasa> get() { val m = Livros.l; return l.filter { x -> m.none { mesmo(it.t, it.a, x.t, x.a) } } }

    suspend fun busca() {
        if (Casa.demo) return; if (!Casa.servidor) { l = emptyList(); pronta = true; return }
        if (l.isEmpty()) withContext(Dispatchers.IO) { runCatching { le(JSONArray(arq.readText())) }.getOrNull() }?.let { l = it; pronta = true }
        try {
            val o = JSONObject(String(Casa.fora("/api/estado", 30))); val e = JSONArray(); for (k in listOf("estante", "itens")) o.objetos(k).forEach { e.put(it) }
            l = withContext(Dispatchers.Default) { le(e) }; erro = ""; withContext(Dispatchers.IO) { runCatching { arq.writeText(JSONArray(l.map { json("id" to it.id, "titulo" to it.t, "autor" to it.a, "ext" to it.ext, "capa" to it.capa, "tamanho" to it.tam) }).toString()) } }
        } catch (x: CancellationException) { throw x } catch (x: Exception) { if (l.isEmpty()) erro = Casa.motivo(x) }
        pronta = true
    }
    private fun le(a: JSONArray): List<LivroCasa> {
        val ja = HashSet<String>()
        return a.objetos().mapNotNull { o -> val e = o.texto("ext").lowercase().trim('.'); val t = o.texto("titulo").trim(); val i = o.texto("id"); if (e !in listOf("epub", "pdf", "txt") || t.isEmpty() || i.isEmpty() || !ja.add(liso(t) + "/" + liso(o.texto("autor")))) null else LivroCasa(i, t, o.texto("autor").trim(), e, o.texto("capa"), o.optLong("tamanho")) }
            .sortedWith(compareBy(java.text.Collator.getInstance()) { it.t })
    }
    /** Traz o arquivo e já abre pra escolher as vozes. Tocar de novo cancela. */
    fun abre(x: LivroCasa) {
        val era = indo; cancela(); if (era == x.id || Casa.demo) return; indo = x.id; feito = 0.0
        j = vida.launch {
            try {
                val f = File(ctx.cacheDir, "doServidor").apply { deleteRecursively(); mkdirs() }.resolve("livro." + x.ext)
                runInterruptible(Dispatchers.IO) {
                    val c = Casa.rede.newBuilder().readTimeout(120, TimeUnit.SECONDS).build().newCall(Request.Builder().url(Casa.endereco + "/api/livro/" + Casa.cod(x.id) + "/arquivo").build())
                    c.execute().use { r ->
                        if (r.code == 404) throw Falha(tr("The server lists this book, but its file is gone.", "O servidor lista esse livro, mas o arquivo não está mais lá.")); if (r.code != 200) throw Falha(tr("The server answered ${r.code}.", "O servidor respondeu ${r.code}."))
                        val b = r.body!!; val tam = b.contentLength().takeIf { it > 0 } ?: x.tam; var foi = 0L; val buf = ByteArray(64 * 1024)
                        b.byteStream().use { e -> f.outputStream().use { s -> while (true) { if (Thread.interrupted()) { c.cancel(); throw InterruptedException() }; val n = e.read(buf); if (n < 0) break; s.write(buf, 0, n); foi += n; if (tam > 0) { val p = minOf(0.98, foi.toDouble() / tam); if (p - feito > 0.02) naTela { if (indo == x.id) feito = p } } } } }
                    }
                }
                feito = 1.0; Livros.le(f, x.t to x.a); while (Livros.lendo != null) delay(150)
            } catch (e: CancellationException) { throw e } catch (e: Exception) { if (indo == x.id) Recado.diz(Casa.motivo(e)) }
            if (indo == x.id) { indo = ""; feito = 0.0 }
        }
    }
    fun cancela() { if (indo.isEmpty()) return; j?.cancel(); j = null; indo = ""; feito = 0.0; if (Livros.lendo != null) Livros.deixaDeLer() }
    fun esquece() { cancela(); l = emptyList(); pronta = false; erro = ""; arq.delete() }
    fun finge() {
        val n = listOf("Winter Harbor" to "I. Sokolova", "The Glass Orchard" to "P. Lermov", "Letters from the North" to "A. Zaitsev", "A Quiet Estate" to "V. Morozov", "The Iron Samovar" to "D. Belov", "Seven Roads" to "E. Volkov", "The Miller's Daughter" to "N. Orlova", "Snow on the Steppe" to "G. Antonov", "The Last Troika" to "M. Rudin", "House by the Birches" to "I. Sokolova", "Smoke and Tea" to "P. Lermov")
        l = n.mapIndexed { i, x -> LivroCasa("s$i", x.first, x.second, "epub", if (i == 4) "" else "s$i", 900_000L + i * 340_000) }; indo = "s2"; feito = 0.6; pronta = true
    }
}
