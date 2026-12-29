package app.overtone

import android.net.Uri
import android.os.SystemClock
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.Request
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.InputStream
import java.util.concurrent.TimeUnit
import kotlin.math.abs
import kotlin.math.min

/** O que um amigo está ouvindo agora. */
data class Ouvindo(val t: String, val a: String, val c: String, val s: Double, val d: Double, val toca: Boolean, val em: Long = System.currentTimeMillis()) { val seg get() = min(if (d > 0) d else Double.MAX_VALUE, s + if (toca) (System.currentTimeMillis() - em) / 1000.0 else 0.0) }
data class Amigo(val id: String, val nome: String, val visto: Double, val vivo: Boolean, val agora: Ouvindo?, /** o que ele deixa: ouvir junto e abrir a biblioteca */ val junto: Boolean = true, val estante: Boolean = true)
data class ItemJunto(val id: String, val quem: String, val m: Musica)
/** Uma playlist feita a dois: cada um põe as suas. */
data class ListaJunto(val id: String, val n: String, val com: List<String>, val l: List<ItemJunto>)
/** Uma playlist que um mandou pro outro. */
data class Dada(val id: String, val n: String, val msg: String, val quem: String, val pode: Boolean, val nova: Boolean, val pede: Boolean, val chegou: Boolean, val em: Double, val l: List<Musica>, val tem: Int)

/** A música é da biblioteca de um amigo: toca daqui, mas o arquivo é dele. */
val Musica.deAmigo get() = k.startsWith("amigo:")
val Musica.donoAmigo get() = if (deAmigo) k.removePrefix("amigo:") else ""

/** Os amigos: quem são, o que ouvem, ouvir junto e as playlists que vão e vêm. A conversa é direta e cifrada, de aparelho pra aparelho. */
object Amigos {
    var ligado by mutableStateOf(false); private set
    var ligando by mutableStateOf(false); private set
    var erro by mutableStateOf(""); private set
    var meuId by mutableStateOf(""); private set
    var nome by mutableStateOf(""); private set
    var mostra by mutableStateOf(true); private set
    var empresta by mutableStateOf(true); private set
    var estante by mutableStateOf(false); private set
    var esconde by mutableStateOf(setOf<String>()); private set
    var l by mutableStateOf(listOf<Amigo>()); private set
    /** Convites que eu aceitei e que ainda esperam o amigo abrir o app. */
    var espera by mutableStateOf(listOf<String>()); private set
    var listas by mutableStateOf(listOf<ListaJunto>()); private set
    var dei by mutableStateOf(listOf<Dada>()); private set
    var ganhei by mutableStateOf(listOf<Dada>()); private set
    /** Quem está ouvindo junto comigo. */
    var com by mutableStateOf(listOf<String>()); private set
    /** Com quem eu estou ouvindo junto. */
    var junto by mutableStateOf<String?>(null); private set
    /** O que está sendo guardado neste celular: quantas de quantas. */
    val guardando = mutableStateMapOf<String, Pair<Int, Int>>()
    val fora = HashMap<String, Musica>()
    /** De onde vêm o som e as capas dos amigos: uma porta que só existe dentro deste celular. */
    @Volatile var porta = ""; private set

    private val arq get() = File(Pasta.dados, "amigos.json")
    private var segredos = ""
    private var renovando = false
    private var deNovo = false
    private var contaJa: Job? = null
    private var contada = -1
    private val fila = Dispatchers.IO.limitedParallelism(1)

    // ---------------------------------------------------------------- a conversa com a ponte
    /** Fala com a ponte fora da linha da tela. As respostas ruins viram erro. */
    private suspend fun fala(o: JSONObject, emOrdem: Boolean = false): JSONObject {
        val r = withContext(if (emOrdem) fila else Dispatchers.IO) { runCatching { JSONObject(Nucleo.amigos(o.toString())) }.getOrDefault(JSONObject()) }
        val e = r.texto("erro"); if (e.isNotEmpty()) throw Falha(diz(e)); return r
    }
    /** Um pedido sem resposta. Eles saem na ordem em que foram feitos. */
    private fun manda(o: JSONObject, depois: (() -> Unit)? = null) { if (Casa.demo || !Nucleo.ha) return; vida.launch { try { fala(o, true); depois?.invoke() } catch (e: CancellationException) { throw e } catch (e: Exception) { Recado.diz(Casa.motivo(e)) } } }
    private fun renovaJa() { vida.launch { renova() } }

    private fun lido(): String {
        val o = runCatching { JSONObject(arq.readText()) }.getOrNull() ?: return "{}"
        Chaves.le("amigos")?.let { s -> runCatching { JSONObject(s) }.getOrNull()?.let { k -> segredos = s; k.keys().forEach { o.put(it, k.get(it)) } } }
        return o.toString()
    }
    /** As duas chaves vão pro cofre do Android; o resto, pra um arquivo do app. */
    private fun guarda(v: JSONObject) {
        val s = JSONObject().put("chave", v.opt("chave") ?: "").put("cofre", v.opt("cofre") ?: "").toString()
        if (s != segredos) { Chaves.poe("amigos", s); segredos = s }; v.remove("chave"); v.remove("cofre"); Pasta.grava(arq, v.toString().toByteArray())
    }

    /** Só liga sozinho pra quem já tem amigos ou um convite andando. */
    fun comeca() {
        if (Casa.demo) return
        val anda = runCatching { val o = JSONObject(arq.readText()); val c = o.optJSONArray("convites"); (o.optJSONArray("amigos")?.length() ?: 0) > 0 || (o.optJSONArray("espera")?.length() ?: 0) > 0 || c != null && (0 until c.length()).any { (c.optJSONArray(it)?.optDouble(1) ?: 0.0) > System.currentTimeMillis() / 1000.0 } }.getOrDefault(false)
        if (anda) vida.launch { liga() }
    }
    fun largaEspera(id: String) = manda(json("o" to "larga_espera", "id" to id)) { renovaJa() }
    suspend fun liga() {
        if (ligado || ligando || Casa.demo) return; if (!Nucleo.ha) { erro = tr("Friends don't run on this phone.", "Os amigos não rodam neste celular."); return }
        ligando = true; erro = ""
        try {
            leva(); val meu = lido(); val pasta = File(Pasta.dados, "amigos").path; val ok = withContext(Dispatchers.IO) { runCatching { Nucleo.amigosLiga(meu, pasta) }.getOrDefault(0) }
            ligado = ok == 1; if (!ligado) { if (erro.isEmpty()) erro = tr("I couldn't open the connection with your friends.", "Não consegui abrir a conexão com os amigos."); return }
            renova(); if (nome.isEmpty()) poeNome(Perfil.nome.ifEmpty { android.os.Build.MODEL ?: "Android" }); conta()
        } finally { ligando = false }
    }
    /** O app voltou pra frente, ou a rede mudou: as conexões cortadas são refeitas. */
    fun acorda() { if (ligado) manda(json("o" to "acorda")) { renovaJa() } }
    private var saiu = 0L
    fun foiPraTras() { saiu = android.os.SystemClock.elapsedRealtime() }
    /** Parado em segundo plano por um tempo, o Android pode ter fechado a porta por onde os amigos entram: abre outra, com a mesma identidade. */
    fun voltou() {
        val fora = if (saiu == 0L) 0L else android.os.SystemClock.elapsedRealtime() - saiu; saiu = 0L
        if (ligado && fora > 60_000 && junto == null && com.isEmpty() && !Tocador.tocando) manda(json("o" to "renasce")) { bibliotecaMudou(); renovaJa() } else acorda()
    }

    /** A biblioteca daqui, pra ponte saber o que é meu e o que pode sair. */
    private suspend fun leva() {
        val m = Acervo.musicas; if (m.isEmpty()) return
        val o = withContext(Dispatchers.Default) { json("o" to "minha", "l" to JSONArray(m.map { json("id" to it.id, "t" to it.t, "a" to it.a, "al" to it.al, "c" to it.c, "s" to it.s, "f" to it.f, "g" to it.gan) })) }
        try { fala(o, true) } catch (e: CancellationException) { throw e } catch (_: Exception) {}
    }
    fun bibliotecaMudou() { if (ligado && !Casa.demo) vida.launch { leva(); renova() } }

    suspend fun renova() {
        if (Casa.demo) return; if (renovando) { deNovo = true; return }; renovando = true
        try { do { deNovo = false; try { le(fala(json("o" to "estado"))) } catch (e: CancellationException) { throw e } catch (_: Exception) {} } while (deNovo) } finally { renovando = false }
    }
    private fun le(o: JSONObject) {
        porta = "http://127.0.0.1:${o.optInt("porta")}/${o.texto("segredo")}"
        meuId = o.texto("eu"); nome = o.texto("nome"); mostra = o.optBoolean("mostra"); empresta = o.optBoolean("empresta"); estante = o.optBoolean("estante"); esconde = o.textos("esconde").toSet(); com = o.textos("com"); espera = o.textos("espera")
        l = o.objetos("amigos").map { a ->
            val q = a.optJSONObject("agora")?.takeIf { it.texto("t").isNotEmpty() }?.let { g -> Ouvindo(g.texto("t"), g.texto("a"), g.texto("c").let { if (it.isEmpty()) "" else "am:$it" }, g.numero("s"), g.numero("d"), g.optBoolean("toca")) }
            Amigo(a.texto("id"), a.texto("nome").ifEmpty { tr("Friend", "Amigo") }, a.numero("visto"), a.optBoolean("vivo"), q, a.optBoolean("junto", true), a.optBoolean("estante", true))
        }.sortedWith(compareByDescending<Amigo> { it.vivo }.thenByDescending { it.visto })
        for (x in o.objetos("listas")) for (p in x.objetos("gente")) nomes[p.texto("id")] = p.texto("nome")
        listas = o.objetos("listas").map { x -> ListaJunto(x.texto("id"), x.texto("n"), x.textos("com"), x.objetos("l").mapNotNull { i -> i.optJSONObject("m")?.let { ItemJunto(i.texto("u"), i.texto("quem"), musica(it)) } }) }
        val d = { x: JSONObject -> Dada(x.texto("id"), x.texto("n"), x.texto("msg"), x.texto("quem"), x.optBoolean("pode"), x.optBoolean("nova"), x.optBoolean("pede"), x.optBoolean("chegou"), x.numero("em"), musicas(x), x.optInt("tem")) }
        dei = o.objetos("dei").map(d); ganhei = o.objetos("ganhei").map(d)
        junto?.let { j -> if (l.any { it.id == j && it.vivo }) caiu = 0 else if (caiu == 0L) caiu = ja() }
    }
    /** Uma música que veio da ponte: a minha, se eu também tenho; senão, a do amigo. */
    private fun musica(o: JSONObject): Musica {
        val id = o.texto("id"); if (o.optBoolean("meu")) Acervo.porId[id]?.let { return it }; val a = o.texto("a")
        return Musica(id, o.texto("t"), "", a, a, listOf(a), o.texto("al"), 0, o.numero("s"), o.texto("c").let { if (it.isEmpty()) "" else "am:$it" }, "", 0, 0.0, o.texto("f"), false, 0, o.numero("g"), "amigo:" + o.texto("dono")).also { fora[id] = it }
    }
    private fun musicas(o: JSONObject) = o.objetos("l").map(::musica)
    fun amigo(id: String) = l.firstOrNull { it.id == id }
    fun chama(id: String) = if (id == meuId) tr("you", "você") else amigo(id)?.nome ?: nomes[id] ?: tr("a friend", "um amigo")
    /** Quem está num grupo comigo sem ser meu amigo. */
    private val nomes = mutableMapOf<String, String>()
    val novas get() = ganhei.count { it.nova || it.pede }
    private fun ja() = SystemClock.elapsedRealtime()

    // ---------------------------------------------------------------- o que chega
    fun chegou(s: String) {
        val o = runCatching { JSONObject(s) }.getOrNull() ?: return; val v = o.optJSONObject("v") ?: JSONObject(); val t = if (o.opt("v") is String) o.texto("v") else ""; val q = v.texto("id"); val n = v.texto("n")
        when (o.texto("k")) {
            "guarda" -> guarda(v)
            "amigo_versao" -> Atualiza.soube(v.texto("v"), q, chama(q))
            "app_vem" -> Atualiza.andou(v.optInt("q"))
            "erro" -> erro = diz(t)
            "convite_morto" -> { Recado.diz(diz(t)); pede() }
            "amigo_novo" -> { Recado.diz(tr("$t is now your friend", "$t agora é seu amigo")); pede() }
            "amigo_caiu" -> { if (t == junto && caiu == 0L) caiu = ja(); pede() }
            "lista_nova" -> { Recado.diz(tr("New playlist with a friend: $n", "Playlist nova com um amigo: $n")); pede() }
            "ganhei" -> { Recado.diz(tr("You got a playlist: $n", "Chegou uma playlist: $n")); pede() }
            "respondeu" -> { Recado.diz(if (v.optBoolean("sim")) tr("${chama(q)} kept “$n”", "${chama(q)} guardou “$n”") else tr("${chama(q)} didn't want “$n”", "${chama(q)} não quis “$n”")); pede() }
            "guardando" -> { val a = v.optInt("q"); val b = v.optInt("n"); if (b > 0 && a < b) guardando[q] = a to b else { guardando.remove(q); pede() } }
            "pegou" -> pede()
            "jam" -> if (junto != null) recebe(v)
            "jam_fim" -> larga(tr("Your friend ended it. Your queue is back", "Seu amigo encerrou. Sua fila voltou"))
            "jam_gente" -> { Recado.diz(if (v.optBoolean("entrou")) tr("${chama(q)} is listening with you", "${chama(q)} está ouvindo com você") else tr("${chama(q)} left", "${chama(q)} saiu")); contada = -1; conta(); pede() }
            "jam_poe" -> { val m = musicas(v); if (m.isNotEmpty()) { if (v.optBoolean("ja")) Tocador.seguida(m) else Tocador.noFim(m); Recado.diz(if (m.size == 1) tr("${chama(q)} added ${m[0].t}", "${chama(q)} pôs ${m[0].t} na fila") else tr("${chama(q)} added ${m.size} songs", "${chama(q)} pôs ${m.size} músicas na fila")) } }
            "faz" -> Tocador.obedece(v.texto("c"), v.opt("v"))
            else -> pede()
        }
    }
    private var pedindo = false
    /** Vários avisos seguidos viram uma leitura só. */
    private fun pede() { if (pedindo) return; pedindo = true; vida.launch { delay(150); pedindo = false; renova() } }
    /** Um amigo quer o som ou a capa de uma música minha. */
    fun pediram(n: Long, tipo: Int, id: String, lado: String) {
        if (tipo == 0) { Entrega.som(n, id, Acervo.porId[id]?.at ?: false, Baixados.arquivo(id)); return }
        vida.launch {
            val q = lado.toIntOrNull() ?: 240
            val b = if (Casa.servidor) runCatching { Casa.pede("/capa/${Casa.cod(id)}/$q") }.getOrNull() else Capas.pega(id, q)?.let { i -> withContext(Dispatchers.Default) { java.io.ByteArrayOutputStream().also { i.compress(android.graphics.Bitmap.CompressFormat.JPEG, 88, it) }.toByteArray() } }
            withContext(Dispatchers.IO) { if (b != null) Nucleo.dados(n, b, b.size, b.size.toLong()); Nucleo.fim(n, if (b == null) 0 else 1) }
        }
    }

    // ---------------------------------------------------------------- contar o que toca aqui
    fun conta() {
        if (!ligado || Casa.demo) return; contaJa?.cancel()
        contaJa = vida.launch {
            delay(180); val t = Tocador; val x = t.fila.getOrNull(t.i) ?: return@launch; if (t.longe != null) return@launch
            val o = json("o" to "toca", "e" to json("id" to x.id, "t" to x.t, "a" to x.a, "al" to x.al, "c" to x.c.removePrefix("am:"), "s" to t.segundo, "d" to Relogio.dur, "i" to t.i, "toca" to t.tocando))
            if (junto == null && t.filaV != contada) { contada = t.filaV; o.put("fila", JSONArray(t.fila.map { it.id })) }; manda(o)
        }
    }

    // ---------------------------------------------------------------- ouvir junto
    private var deleL = listOf<Musica>(); private var deleI = 0; private var deleS = 0.0; private var deleToca = false; private var deleEm = 0L
    private val delePos get() = deleS + if (deleToca) (ja() - deleEm) / 1000.0 else 0.0
    private var antes: Tocador.Ponto? = null
    private var parei = false
    private var ajuste = 0L
    private var tentou = 0
    private var caiu = 0L
    private var passo: Job? = null
    var entrando by mutableStateOf<String?>(null); private set

    suspend fun entra(a: Amigo) {
        if (entrando != null || junto == a.id) return; entrando = a.id; val t = Tocador
        try {
            if (junto != null) sai(true); if (t.longe != null) t.voltaPraCa(); val o = fala(json("o" to "entra", "id" to a.id))
            Livros.desliga(); antes = t.lugarDaqui(); junto = a.id; parei = false; caiu = 0; deleL = emptyList(); deleI = 0; deleS = 0.0; deleToca = false; deleEm = ja(); ajuste = 0; tentou = 0; t.preparaJunto(); recebe(o)
            passo?.cancel(); passo = vida.launch { while (true) { delay(500); acompanha() } }
            Recado.diz(tr("Listening with ${a.nome}", "Ouvindo com ${a.nome}"))
        } catch (e: CancellationException) { throw e } catch (e: Exception) { Recado.diz(Casa.motivo(e)) } finally { entrando = null }
    }
    fun sai(quieto: Boolean = false) { if (junto == null) return; manda(json("o" to "sai")); larga(if (quieto) "" else tr("You left. Your queue is back", "Você saiu. Sua fila voltou")) }
    /** Quem me ouve deixa de ouvir. */
    fun encerra() = manda(json("o" to "acaba")) { renovaJa() }
    private fun larga(recado: String) {
        if (junto == null) return; junto = null; val p = passo; passo = null; caiu = 0; Tocador.devolve(antes); antes = null; contada = -1; conta(); if (recado.isNotEmpty()) Recado.diz(recado); pede(); p?.cancel()
    }
    private fun recebe(o: JSONObject) {
        val nova = o.has("l"); if (nova) deleL = musicas(o)
        if (o.has("i")) { deleI = o.optInt("i"); deleS = o.numero("s"); deleToca = o.optBoolean("toca"); deleEm = ja() }
        if (nova && deleI in deleL.indices) Tocador.segueFila(deleL, deleI, delePos, deleToca && !parei, junto?.let(::chama) ?: ""); acompanha()
    }
    /** De meio em meio segundo: a mesma música, no mesmo ponto, sem ficar mexendo à toa. */
    private fun acompanha() {
        if (junto == null) return; if (caiu > 0 && ja() - caiu > 20_000) { manda(json("o" to "sai")); larga(tr("The connection with your friend dropped. Your queue is back", "A conexão com seu amigo caiu. Sua fila voltou")); return }
        val t = Tocador; if (parei || deleI !in deleL.indices) return; val faz = (ja() - ajuste) / 1000.0; val pos = delePos; val dur = deleL[deleI].s
        if (t.i != deleI) {
            // perto do fim, cada um passa sozinho pra próxima: espera antes de puxar
            if (abs(t.i - deleI) == 1 && ja() - deleEm < 1500 && Relogio.dur - t.segundo < 3) return; if (t.i == deleI + 1 && dur > 0 && pos > dur - 3 && pos < dur + 6) return; if (faz < 2) return
            ajuste = ja(); tentou = 0; t.segueVai(deleI, pos, deleToca); return
        }
        if (!deleToca) { if (t.tocando) t.pausaAqui(seguindo = true); if (abs(t.segundo - deleS) > 0.4 && faz > 1.5) { ajuste = ja(); t.acerta(deleS) }; return }
        if (dur > 0 && pos > dur - 1.5) return; if (!t.tocando) { ajuste = ja(); t.segueVai(deleI, pos, true); return }; if (t.esperando) return
        val d = abs(pos - t.segundo); if (d > 2 && faz > 1.5 || d > 0.35 * (1 + min(4, tentou)) && faz > 3) { ajuste = ja(); tentou++; t.acerta(pos + 0.06) } else if (d < 0.2) tentou = 0
    }
    /** A pessoa parou ou voltou aqui; o amigo segue ouvindo. */
    fun parou(v: Boolean) { if (junto == null) return; parei = v; if (!v) { ajuste = 0; acompanha() } }
    fun botao(c: String, v: Any = 0) = manda(json("o" to "manda", "c" to c, "v" to v))
    /** Escolher uma música ouvindo junto põe ela na fila do amigo. */
    fun poe(m: List<Musica>, ja: Boolean) {
        val j = junto ?: return; val bons = m.filter { !it.deAmigo || it.donoAmigo == j }; if (bons.isEmpty()) return Recado.diz(tr("That one belongs to someone else, so it can't go here", "Essa é de outra pessoa: não dá pra pôr aqui"))
        val quem = chama(j); manda(json("o" to "poe_jam", "l" to bons.map { it.id }, "ja" to ja)) { Recado.diz(if (ja) tr("Plays after this one, for both of you", "Toca depois desta, nos dois") else tr("In $quem's queue", "Na fila de $quem")) }
    }

    // ---------------------------------------------------------------- os botões da página
    fun poeNome(v: String) { val s = v.trim().take(24); if (s.isEmpty() || !ligado) return; nome = s; manda(json("o" to "nome", "v" to s)) }
    fun poeMostra(v: Boolean) { mostra = v; manda(json("o" to "mostra", "v" to v)) { conta() } }
    fun poeEmpresta(v: Boolean) { empresta = v; manda(json("o" to "empresta", "v" to v)) }
    fun poeEstante(v: Boolean) { estante = v; manda(json("o" to "estante_liga", "v" to v)) }
    fun poeEsconde(id: String, v: Boolean) { esconde = if (v) esconde + id else esconde - id; manda(json("o" to "esconde", "id" to id, "v" to v)) { conta() } }
    suspend fun convite(): String? = try { fala(json("o" to "convite")).texto("v").ifEmpty { null } } catch (e: CancellationException) { throw e } catch (e: Exception) { Recado.diz(Casa.motivo(e)); null }
    suspend fun aceita(v: String) { val n = fala(json("o" to "aceita", "v" to v)).texto("v"); renova(); Recado.diz(if (n.isEmpty()) tr("Invite saved. You'll connect when you both have Overtone open", "Convite guardado. Vocês se ligam quando os dois abrirem o Overtone") else tr("You and $n are friends now", "Você e $n agora são amigos")) }
    fun desfaz(id: String) { if (junto == id) sai(); manda(json("o" to "tira", "id" to id)) { renovaJa() } }
    suspend fun novaLista(n: String, com: String, m: List<Musica>): String? = try { val o = fala(json("o" to "nova_lista", "n" to n, "com" to com, "l" to m.map { it.id })); renova(); o.texto("v").ifEmpty { null } } catch (e: CancellationException) { throw e } catch (e: Exception) { Recado.diz(Casa.motivo(e)); null }
    private fun muda(o: JSONObject, recado: String = "") = manda(o) { if (recado.isNotEmpty()) Recado.diz(recado); renovaJa() }
    fun poe(m: List<Musica>, x: ListaJunto) = muda(json("o" to "poe", "id" to x.id, "l" to m.map { it.id }), tr("Added to ${x.n}", "Entrou em ${x.n}"))
    fun tira(u: String, id: String) = muda(json("o" to "tira_de", "id" to id, "u" to u))
    fun apaga(x: ListaJunto) = muda(json("o" to "apaga_lista", "id" to x.id))
    /** Manda uma playlist minha. Com `pode`, o amigo escolhe se guarda no aparelho dele. */
    fun da(m: List<Musica>, n: String, msg: String, pra: String, pode: Boolean) = muda(json("o" to "da", "id" to pra, "n" to n, "msg" to msg, "l" to m.filter { !it.deAmigo }.map { it.id }, "pode" to pode), tr("Sent to ${chama(pra)}", "Mandei pra ${chama(pra)}"))
    fun recolhe(d: Dada) = muda(json("o" to "recolhe", "id" to d.id))
    fun dispensa(d: Dada) = muda(json("o" to "dispensa", "id" to d.id))
    fun responde(d: Dada, sim: Boolean) = muda(json("o" to "responde", "id" to d.id, "v" to sim))
    fun guardaAqui(d: Dada) = muda(json("o" to "guarda_dada", "id" to d.id))
    fun viu(d: Dada) { if (d.nova) muda(json("o" to "viu", "id" to d.id)) }
    suspend fun estanteDe(id: String): List<Musica> = if (Casa.demo) Acervo.musicas.take(24) else musicas(fala(json("o" to "estante_de", "id" to id)))
    fun pega(m: List<Musica>, de: String) = muda(json("o" to "pega", "id" to de, "l" to m.map { it.id }), tr("Keeping it on this phone", "Guardando neste celular"))
    /** O som de uma música de amigo. */
    fun som(x: Musica): Uri? = if (porta.isEmpty()) null else Uri.parse("$porta/s/${x.id}")

    /** A ponte fala português; quem usa o app em inglês lê em inglês. */
    private fun diz(e: String): String {
        val p = e.replace("O PC do seu amigo", "O aparelho do seu amigo").replace("O outro PC", "O outro aparelho").replace("deste PC", "deste celular"); if (!Lingua.en) return p
        return EN[p] ?: "Something went wrong with that."
    }
    private val EN = mapOf("A conexão caiu no meio." to "The connection dropped halfway.", "A conexão caiu." to "The connection dropped.", "A conexão parou." to "The connection stalled.", "Aqui só entram músicas suas." to "Only your own songs can go here.", "Esse convite já foi usado ou passou de um dia." to "That invite was already used, or is more than a day old.", "Esse convite é seu: mande pro seu amigo." to "That invite is yours. Send it to your friend.", "Seu amigo ainda não abriu a estante dele." to "Your friend hasn't opened their shelf yet.", "Seu amigo deixou só ouvir." to "Your friend only lets you listen.", "Seu amigo desligou o ouvir junto." to "Your friend turned off listening together.", "Seu amigo recolheu a playlist." to "Your friend took the playlist back.", "Vocês já são amigos aqui." to "You're already friends here.", "Vocês não são mais amigos aqui." to "You're not friends here anymore.", "Acabou o espaço no disco?" to "Is this phone out of space?", "Esse convite não está inteiro." to "That invite is missing a piece.", "Esse código não vale." to "That code isn't valid.", "Não consegui abrir a conexão com os amigos." to "I couldn't open the connection with your friends.", "O aparelho do seu amigo não está ligado agora." to "Your friend's device isn't on right now.", "O aparelho do seu amigo não respondeu." to "Your friend's device didn't answer.", "O outro aparelho respondeu errado." to "The other device gave a strange answer.", "Essa playlist não está mais aqui." to "That playlist isn't here anymore.", "Os amigos estão desligados." to "Friends are turned off.")

    /** Só pra ver as telas, com amigos inventados. */
    fun finge(vazio: Boolean = false) {
        ligado = true; meuId = "eu"; nome = "Lia"; if (vazio) return; val m = Acervo.mixes.firstOrNull()?.let { Acervo.m(it.l) } ?: return; if (m.size < 12) return; val q = { n: Int -> m[n % m.size] }; val agora = System.currentTimeMillis() / 1000.0
        l = listOf(Amigo("a1", "Theo", 0.0, true, Ouvindo(q(3).t, q(3).a, q(3).c, 71.0, q(3).s, true)), Amigo("a2", "Nina", agora - 5400, false, null))
        listas = listOf(ListaJunto("l1", "Road trip", listOf("a1"), (0 until 6).map { ItemJunto("u$it", if (it % 2 == 0) "eu" else "a1", q(it + 2)) })); empresta = true; estante = true
        ganhei = listOf(Dada("d1", "Songs for the rain", "Start with the third one", "a2", true, true, true, true, agora - 9000, (4 until 11).map(q), 0))
    }
}

/** Manda o som de uma música minha pra ponte, aos pedaços: do celular, se ela está aqui, ou do servidor. */
private object Entrega {
    private val rede by lazy { Casa.rede.newBuilder().readTimeout(60, TimeUnit.SECONDS).build() }
    fun som(n: Long, id: String, at: Boolean, arq: File?) { vida.launch(Dispatchers.IO) {
        val ok = runCatching {
            if (arq != null) arq.inputStream().use { passa(n, it, arq.length()) }
            else if (Casa.local) { val u = Locais.uri(id)!!; val tam = ctx.contentResolver.openAssetFileDescriptor(u, "r")!!.use { it.length }; ctx.contentResolver.openInputStream(u)!!.use { passa(n, it, tam) } }
            // Atmos vai como estéreo: nem todo aparelho sabe abrir o original
            else if (Casa.servidor) rede.newCall(Request.Builder().url(Casa.url("/som/$id" + if (at) "?q=a" else "")).build()).execute().use { r -> val b = r.body; r.code == 200 && b != null && passa(n, b.byteStream(), maxOf(0, b.contentLength())) }
            else false
        }.getOrDefault(false)
        Nucleo.fim(n, if (ok) 1 else 0)
    } }
    private fun passa(n: Long, e: InputStream, tam: Long): Boolean { val b = ByteArray(256 shl 10); while (true) { val k = e.read(b); if (k < 0) return true; if (k > 0 && Nucleo.dados(n, b, k, tam) == 0) return false } }
}
