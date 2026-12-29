package app.overtone

import android.os.Build
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.min

/** Outro aparelho da pessoa, e o que toca nele. `id` é a música. */
data class Aparelho(val ap: String, val nome: String, val tipo: String, val saida: String, val vivo: Boolean, val id: String, val i: Int, val s: Double, val d: Double, val toca: Boolean, val vol: Double, val rep: Int, val fv: Int, val em: Long = System.currentTimeMillis()) {
    val celular get() = tipo == "iphone"
    val titulo get() = nome.ifEmpty { if (celular) "iPhone" else "PC" }
    val icone get() = if (celular) "device-mobile" else "monitor"
    companion object { fun le(o: JSONObject): Aparelho? { val ap = o.texto("ap"); return if (ap.isEmpty()) null else Aparelho(ap, o.texto("nome"), o.texto("tipo").ifEmpty { "pc" }, o.texto("saida"), o.optBoolean("vivo"), o.texto("id"), o.optInt("i"), o.numero("s"), o.numero("d"), o.optBoolean("toca"), o.numero("vol"), o.optInt("rep"), o.optInt("fv")) } }
}

/** Este celular e o PC: um vê o que o outro toca e manda nele. A conversa passa só pelo servidor da pessoa. */
object Ligados {
    var outros by mutableStateOf(listOf<Aparelho>()); private set
    val ap: String by lazy { guardado.getString("ap", null) ?: ("and-" + java.util.UUID.randomUUID().toString().replace("-", "").take(16)).also { guardado.edit().putString("ap", it).apply() } }
    private var espera: Job? = null
    private var conversa: Job? = null
    private var vi = ""
    private var contada = -1
    private var evita = 0L
    /** O servidor conhece só "pc" e "iphone": o celular entra como celular, com o próprio nome. */
    fun cartao(): JSONObject = json("ap" to ap, "nome" to (Build.MODEL ?: "").take(40).ifEmpty { "Android" }, "tipo" to "iphone")

    fun conta() {
        Amigos.conta(); if (!Casa.servidor) return; espera?.cancel()
        espera = vida.launch {
            delay(220); val t = Tocador; if (t.fila.isEmpty()) return@launch; val c = cartao(); c.put("saida", t.saida()); val x = t.fila.getOrNull(t.i)?.takeIf { !it.deAmigo }
            // música de amigo não existe pros meus outros aparelhos: eles veem só as minhas
            val aqui = t.longe == null; val minhas = t.fila.take(max(0, t.i)).count { !it.deAmigo }
            c.put("e", json("id" to (x?.id ?: ""), "i" to minhas, "s" to if (aqui) Relogio.seg else 0.0, "d" to if (aqui) Relogio.dur else x?.s ?: 0.0, "toca" to (t.tocando && x != null), "vol" to Volume.v, "rep" to t.repete, "alt" to t.misturado))
            val v = t.filaV; if (v != contada) c.put("fila", JSONArray(t.fila.filter { !it.deAmigo }.map { it.id }))
            try { Casa.pede("/junto", c); contada = v } catch (e: CancellationException) { throw e } catch (_: Exception) {}
        }
    }
    private fun Tocador.saida() = if (Foco.fone) Foco.saida else ""

    /** Fica com um pedido aberto: o servidor só responde quando algo muda. */
    fun liga() {
        if (conversa != null || !Casa.servidor) return
        conversa = vida.launch {
            var falhas = 0
            while (isActive) {
                val o = try { Casa.json("/junto", cartao().put("vi", vi).put("espera", true), espera = 45) } catch (e: CancellationException) { throw e } catch (_: Exception) {
                    falhas++; vi = ""; contada = -1; if (falhas == 2) { outros = emptyList(); if (Tocador.longe != null) Tocador.voltaPraCa() }
                    delay(min(60, 5 * falhas) * 1000L); null
                } ?: continue
                if (falhas > 0) { falhas = 0; conta() }
                val v = o.texto("v"); if (v != vi) { vi = v; outros = o.objetos("l").mapNotNull(Aparelho::le); olha() }
                for (m in o.objetos("manda")) Tocador.obedece(m.texto("o"), m.opt("v"))
            }
        }
    }
    fun religa() { conversa?.cancel(); conversa = null; vi = ""; liga(); conta() }
    fun para() { conversa?.cancel(); conversa = null; espera?.cancel(); vi = ""; contada = -1; outros = emptyList(); if (Tocador.longe != null) Tocador.voltaPraCa() }

    /** Outro aparelho tocando, e este parado: mostra ele. */
    private suspend fun olha() {
        val t = Tocador; val l = t.longe; val ocupado = t.tocando || Livros.ligado && Livros.quer || System.currentTimeMillis() < evita
        val d = if (l != null) outros.firstOrNull { it.ap == l.ap && it.vivo } else if (ocupado) null else outros.firstOrNull { it.vivo && it.toca && it.id.isNotEmpty() }
        if (d == null) { if (l != null) t.voltaPraCa(); return }
        val mesma = l?.ap == d.ap && l.fv == d.fv; t.mostraLonge(d, null); if (mesma) return
        val f = fila(d); val agora = t.longe; if (f != null && agora?.ap == d.ap) t.mostraLonge(agora, f.first)
    }
    private suspend fun fila(d: Aparelho): Pair<List<Musica>, Double>? {
        val o = try { Casa.json("/junto?ap=" + Casa.cod(d.ap)) } catch (e: CancellationException) { throw e } catch (_: Exception) { return null }
        if (o.optJSONArray("l") == null) return null; return o.textos("l").map { Acervo.porId[it] ?: Musica.sumida(it) } to if (o.has("s")) o.numero("s") else d.s
    }
    fun manda(o: String, v: Any?, d: Aparelho) { vida.launch { try { pede(o, v, d) } catch (e: CancellationException) { throw e } catch (e: Exception) { Recado.diz(Casa.motivo(e)) } } }
    private suspend fun pede(o: String, v: Any?, d: Aparelho) { val c = json("para" to d.ap, "o" to o); if (v != null) c.put("v", v); Casa.pede("/manda", c) }

    /** O PC que está ligado agora, se tiver um. */
    val pc: Aparelho? get() = outros.firstOrNull { it.vivo && !it.celular }
    /** A capa puxada pra cima: a música continua no PC, no mesmo segundo. */
    suspend fun joga(d: Aparelho) { val s = Relogio.seg; if (leva(d)) Recado.diz(tr("Playing on ${d.titulo} from ${relogio(s)}", "Tocando no ${d.titulo}, em ${relogio(s)}")) }
    /** Passa a música, a fila e o segundo pra este celular. */
    suspend fun trazPraCa(d: Aparelho) {
        evita = System.currentTimeMillis() + 8000; val t = Tocador
        val (l, s) = fila(d) ?: return Recado.diz(tr("That device didn't answer.", "Esse aparelho não respondeu."))
        if (d.vivo) runCatching { pede("pausa", null, d) }; if (t.longe != null) t.voltaPraCa()
        val f = l.filter { it.t.isNotEmpty() }; t.toca(f, max(0, f.indexOfFirst { it.id == d.id }), s = s)
    }
    /** Passa a que toca aqui (ou em outro aparelho) pra este. */
    suspend fun leva(d: Aparelho): Boolean {
        val t = Tocador; val f = t.mostra; val s = Relogio.seg; val de = t.longe; if (f.isEmpty()) { Recado.diz(tr("Pick a song first", "Escolha uma música primeiro")); return false }; if (de?.ap == d.ap) return false
        val minhas = f.filter { !it.deAmigo }; if (minhas.isEmpty()) { Recado.diz(tr("Your friend's songs only play here.", "As músicas do seu amigo só tocam aqui.")); return false }
        return try {
            pede("fila", json("l" to minhas.map { it.id }, "i" to f.take(t.lugar).count { !it.deAmigo }, "s" to s, "toca" to true), d); evita = 0
            if (de != null) runCatching { pede("pausa", null, de) } else t.pausaAqui(); true
        } catch (e: CancellationException) { throw e } catch (e: Exception) { Recado.diz(Casa.motivo(e)); false }
    }
}
