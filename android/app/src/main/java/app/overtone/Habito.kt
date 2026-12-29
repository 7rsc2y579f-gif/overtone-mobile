package app.overtone

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.min
import kotlin.math.round

/** O que sai do jeito de ouvir: a música que enjoou descansa um tempo, e a que tem o começo sempre pulado passa a começar dali. */
object Habito {
    data class Pausa(val n: Int = 1, val ate: Double = 0.0)
    private val ult = HashMap<String, String>(); private val pausa = HashMap<String, Pausa>(); private val intro = LinkedHashMap<String, List<Double>>(); private val ini = HashMap<String, Double>()
    private var v by mutableIntStateOf(0)
    private val arq get() = File(Pasta.dados, "habito.json")
    private val agora get() = System.currentTimeMillis() / 1000.0
    fun abre() { if (!Casa.demo) runCatching {
        val o = JSONObject(arq.readText()); fun cada(k: String, f: (String, JSONObject) -> Unit) = o.optJSONObject(k)?.let { x -> x.keys().forEach { f(it, x) } }
        cada("ult") { k, x -> ult[k] = x.getString(k) }; cada("pausa") { k, x -> x.getJSONArray(k).let { pausa[k] = Pausa(it.getInt(0), it.getDouble(1)) } }; cada("intro") { k, x -> x.getJSONArray(k).let { a -> intro[k] = (0 until a.length()).map(a::getDouble) } }; cada("ini") { k, x -> ini[k] = x.getDouble(k) }; v++
    } }
    private fun guarda() { v++; if (!Casa.demo) Pasta.grava(arq, JSONObject().put("ult", JSONObject(ult as Map<*, *>)).put("pausa", JSONObject().also { o -> pausa.forEach { (k, p) -> o.put(k, JSONArray().put(p.n).put(p.ate)) } }).put("intro", JSONObject().also { o -> intro.forEach { (k, l) -> o.put(k, JSONArray(l)) } }).put("ini", JSONObject(ini as Map<*, *>)).toString().toByteArray()) }

    // ---------------------------------------------------------------- descanso
    var ligado: Boolean
        get() { v; return guardado.getBoolean("descanso", true) }
        set(x) { guardado.edit().putBoolean("descanso", x).apply(); v++ }
    fun descansa(id: String): Boolean { v; return ligado && (pausa[id]?.ate ?: 0.0) > agora }
    fun ate(id: String): Double { v; return pausa[id]?.ate ?: 0.0 }
    /** Quem está descansando, começando por quem volta primeiro. */
    val dormindo: List<String> get() { v; val ja = agora; return pausa.filter { it.value.ate > ja }.entries.sortedBy { it.value.ate }.map { it.key } }
    /** Tira as que descansam, sem nunca deixar a lista vazia. */
    fun semCansadas(l: List<Musica>) = l.filter { !descansa(it.id) }.ifEmpty { l }
    fun descansar(x: Musica) {
        val antes = pausa[x.id]; val n = (antes?.n ?: 0) + 1; val sem = 3 * min(4, n); pausa[x.id] = Pausa(n, agora + sem * 604_800.0); ult.remove(x.id); guarda()
        Recado.diz(tr("${x.t} rests from shuffle for $sem weeks", "${x.t} descansa do aleatório por $sem semanas"), tr("Undo", "Desfazer")) { if (antes == null) pausa.remove(x.id) else pausa[x.id] = antes; guarda() }
    }
    fun acorda(id: String) { pausa[id]?.let { pausa[id] = it.copy(ate = 0.0) }; guarda() }
    /** Uma música terminou, ou a pessoa passou pra frente. Três das últimas quatro vezes puladas: ela enjoou. */
    fun saiu(x: Musica, ouviu: Double, pulou: Boolean) {
        val a = Acervo; if (Casa.demo || !ligado || x.deAmigo || x.s < 60 || !(x.id in a.favoritas || (a.vezes[x.id] ?: 0) >= 6)) return
        val foi = pulou && ouviu < x.s * 0.33; if (!foi && ouviu < x.s * 0.5) return
        val u = ((ult[x.id] ?: "") + if (foi) "1" else "0").takeLast(4)
        if (foi && u.count { it == '1' } >= 3 && !descansa(x.id)) { descansar(x); return }
        if ('1' in u) ult[x.id] = u else ult.remove(x.id); guarda()
    }

    // ---------------------------------------------------------------- o começo
    fun comeco(id: String): Double { v; return ini[id] ?: 0.0 }
    fun comeca(x: Musica, em: Double) { if (em > 0) ini[x.id] = round(em) else ini.remove(x.id); intro.remove(x.id); guarda(); Recado.diz(if (em > 0) tr("It starts at ${relogio(em)} from now on", "Ela começa em ${relogio(em)} daqui pra frente") else tr("It starts from the beginning again", "Ela volta a começar do início")) }
    /** Pulou o começo três vezes pro mesmo ponto: oferece começar dali. */
    fun pulou(x: Musica, de: Double, pra: Double) {
        if (Casa.demo || x.deAmigo || comeco(x.id) > 0 || de > 20 || pra < 5 || pra > 120 || pra - de < 4 || pra > x.s * 0.5) return
        val l = intro[x.id] ?: emptyList(); if (l.firstOrNull() == -1.0) return; val n = (l + round(pra)).takeLast(5); intro[x.id] = n
        if (intro.size > 400) intro.keys.firstOrNull { it != x.id }?.let { intro.remove(it) }; guarda()
        val u = n.takeLast(3); if (u.size < 3 || u.max() - u.min() > 9) return
        intro[x.id] = listOf(-1.0); guarda()   // (pergunta uma vez só)
        val m = u.min(); Recado.diz(tr("You always skip the start of ${x.t}", "Você sempre pula o começo de ${x.t}"), tr("Start at ${relogio(m)}", "Começar em ${relogio(m)}")) { comeca(x, m) }
    }
    fun esquece() { ult.clear(); pausa.clear(); intro.clear(); ini.clear(); arq.delete(); v++ }
    fun finge(l: List<Musica>) { l.forEachIndexed { i, x -> pausa[x.id] = Pausa(1, agora + (4 + i * 5) * 86400.0) }; v++ }
}
