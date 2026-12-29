package app.overtone

import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.TransferListener
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.IOException

data class Marca(val fr: Int, val t: String, val seg: Double)
/** Um audiobook da estante, do jeito que ele está agora. */
data class LivroMeu(
    val id: String, val t: String = "", val a: String = "", val capa: Boolean = false, val modelo: Int = 0, val tom: Int = 0, val mulher: Boolean = false, val narra: String = "", val fala: String = "", val vel: Int = 100,
    val fr: Int = 0, val seg: Double = 0.0, val cap: Int = 0, val feito: Double = 0.0, val falta: Double = 0.0, val gr: List<Int> = emptyList(), val ntr: Int = 0, val caps: List<Pair<String, Int>> = emptyList(),
    val marcas: List<Marca> = emptyList(), val trecho: String = "", val pronto: Boolean = false, val som: Boolean = false, val ouvidas: Int = 0, val gravando: Boolean = false, val adianta: Boolean = false
) {
    val arte get() = if (capa) "lv:$id" else ""
    val nomeCap get() = caps.getOrNull(cap)?.first?.ifEmpty { null } ?: t
}
data class LivroPronto(val id: String, val k: String, val t: String, val a: String, val capa: Boolean) { val arte get() = if (capa) "lvs:$id" else "" }
class CapAberto(val t: String, val letras: Int, val le: Boolean, val comeco: String)
class LivroAberto(val t: String, val a: String, val capa: String, val horas: Double, val pag: Int, val caps: List<CapAberto>)
class FraseL(val i: Int, val p: Int, val fala: Boolean, val t: String)
class Elemento(val k: String, val liga: Boolean, val v: Double)
data class Cena(val lugar: String, val fundo: String, val sons: Boolean)

/** Os nomes das vozes e dos lugares, nas duas línguas. */
object Nomes {
    /** Os jeitos de narrar, na mesma ordem do miolo: nome, explicação e as duas vozes. */
    class Jeito(val n: Pair<String, String>, val s: Pair<String, String>, val narra: String, val fala: String) { val nome get() = tr(n.first, n.second); val diz get() = tr(s.first, s.second) }
    val jeitos = listOf(Jeito("Main" to "Principal", "Warm, tense when the scene calls for it" to "Calorosa, fica tensa quando a cena pede", "Achird", "Algenib"), Jeito("Natural" to "Natural", "Same voices, emotion only when the line calls for it" to "As mesmas vozes, e emoção só quando a frase pede", "Achird", "Algenib"), Jeito("Conversational" to "Conversa", "Like someone reading to a friend on the couch" to "Como alguém lendo pra um amigo no sofá", "Umbriel", "Umbriel"), Jeito("Brisk" to "Ligeira", "Straight to the point, light on emotion" to "Direta, sem enrolar e com pouca emoção", "Iapetus", "Iapetus"), Jeito("Theatrical" to "Teatral", "Full intonation, every character lives the scene" to "Muita entonação, cada personagem vive a cena", "Algieba", "Algenib"), Jeito("Neutral" to "Neutra", "A single reader, even from start to finish" to "Um leitor só, parelho do começo ao fim", "Schedar", "Schedar"))
    val vozes = listOf("Achird" to ("Warm" to "Calorosa"), "Algenib" to ("Gravelly" to "Rouca"), "Charon" to ("Serious" to "Séria"), "Iapetus" to ("Clear" to "Limpa"), "Enceladus" to ("Whispery" to "Sussurrada"), "Orus" to ("Firm" to "Firme"), "Schedar" to ("Even" to "Equilibrada"), "Umbriel" to ("Calm" to "Tranquila"), "Algieba" to ("Smooth" to "Macia"), "Rasalgethi" to ("Professor" to "De professor"), "Sadaltager" to ("Wise" to "Sábia"), "Puck" to ("Lively" to "Animada"))
    fun voz(k: String) = vozes.firstOrNull { it.first == k }?.second?.let { tr(it.first, it.second) } ?: k
    private val lugares = mapOf("rua" to ("Street" to "Rua"), "campo" to ("Open field" to "Campo aberto"), "floresta" to ("Forest" to "Floresta"), "quarto" to ("Bedroom" to "Quarto"), "sala" to ("Living room" to "Sala"), "corredor" to ("Hallway" to "Corredor"), "escada" to ("Stairwell" to "Escada"), "salao" to ("Hall" to "Salão"), "igreja" to ("Church" to "Igreja"), "porao" to ("Cellar" to "Porão"))
    fun lugar(k: String) = lugares[k]?.let { tr(it.first, it.second) } ?: ""
    fun elemento(k: String) = when (k) { "eco" -> tr("Echo of the place", "Eco do lugar"); "sons" -> tr("Knocks, doors, steps", "Batidas, portas, passos"); "chuva" -> tr("Rain", "Chuva"); "vento" -> tr("Wind", "Vento"); "noite" -> tr("Crickets", "Grilos"); "trem" -> tr("Train", "Trem"); else -> k }
    val modelos = listOf("Gemini 3.8 Flash", "Gemini 3.8 Flash Lite", "Gemini 3.1 Flash")
    /** Os recados do miolo chegam em português. */
    private val recados = mapOf(
        "A gravação falhou." to "The recording failed.", "A gravação veio cortada." to "The recording came cut off.", "A gravação veio pela metade." to "The recording came in half.", "Abra o livro de novo." to "Open the book again.", "Esse audiobook saiu do servidor." to "This audiobook is no longer on the server.",
        "Esse trecho não tem o que ler." to "There's nothing to read in this part.", "Falta a sua chave do Google." to "Your Google key is missing.", "Não consegui falar com o Google." to "I couldn't reach Google.", "Não consegui guardar a gravação." to "I couldn't save the recording. Is the phone full?", "Não consegui guardar o livro." to "I couldn't save the book.", "Não consegui guardar o som." to "I couldn't save the sound.",
        "Não sobrou nada pra ler." to "There was nothing left to read.", "O Google está com problema agora." to "Google is having trouble right now.", "O Google não reconhece a sua chave." to "Google doesn't recognize your key.", "O Google pediu uma pausa curta, já continua." to "Google asked for a short pause. It goes on by itself.", "O Google recusou a sua chave." to "Google refused your key.", "O Google recusou esse trecho." to "Google refused this part.",
        "O Google respondeu errado." to "Google answered something odd.", "O Google respondeu sem áudio." to "Google answered without audio.", "O servidor não conseguiu ler esse audiobook." to "The server couldn't read this audiobook.", "O servidor não respondeu, tento de novo já." to "The server didn't answer. I'll try again.", "O texto desse livro sumiu." to "This book's text is gone.", "O texto do livro sumiu." to "This book's text is gone.",
        "Os pedidos grátis de hoje acabaram." to "Today's free requests are over.", "Os pedidos grátis dessa voz acabaram por hoje." to "This voice's free requests are over for today.", "Esse arquivo está com defeito." to "This file is damaged.", "Não achei texto nesse livro." to "I found no text in this book.", "Não consegui abrir o arquivo." to "I couldn't open the file.", "Só abro EPUB, PDF e TXT." to "I open EPUB, PDF and TXT.",
        "As páginas desse PDF são fotos, não tem texto pra ler." to "This PDF's pages are photos, there's no text to read.", "A resposta veio cortada." to "The answer came cut off.", "Não consegui falar com o servidor. O Tailscale está aberto?" to "I couldn't reach the server. Is Tailscale on?", "O servidor recusou." to "The server refused.")
    fun recado(t: String) = if (!Lingua.en) t else recados[t] ?: Regex("O Google pediu pra esperar (\\d+) segundos\\.").matchEntire(t)?.let { "Google asked to wait ${it.groupValues[1]} seconds." } ?: t
}

/** O som de um trecho, lido do miolo aos poucos: a voz com a cena por cima. */
private class DoMiolo : DataSource {
    private var h = 0L; private var u: Uri? = null; private var resta = 0L
    override fun addTransferListener(t: TransferListener) {}
    override fun open(s: DataSpec): Long {
        u = s.uri; h = Nucleo.abre(s.uri.lastPathSegment ?: "", s.position); if (h == 0L) throw IOException("trecho")
        val t = Nucleo.tam(h) - s.position; if (t < 0) { close(); throw androidx.media3.datasource.DataSourceException(PlaybackException.ERROR_CODE_IO_READ_POSITION_OUT_OF_RANGE) }
        resta = if (s.length != C.LENGTH_UNSET.toLong()) minOf(s.length, t) else t; return resta
    }
    override fun read(b: ByteArray, de: Int, n: Int): Int { if (n == 0) return 0; if (resta <= 0) return C.RESULT_END_OF_INPUT; val k = Nucleo.le(h, b, de, minOf(n.toLong(), resta).toInt()); if (k <= 0) return C.RESULT_END_OF_INPUT; resta -= k; return k }
    override fun getUri(): Uri? = u
    override fun close() { if (h != 0L) Nucleo.fecha(h); h = 0L; u = null }
}
private class FonteLivro(private val outro: DataSource) : DataSource {
    private var d: DataSource? = null
    override fun addTransferListener(t: TransferListener) = outro.addTransferListener(t)
    override fun open(s: DataSpec): Long { val x = if (s.uri.scheme == "ovlivro") DoMiolo() else outro; d = x; return x.open(s) }
    override fun read(b: ByteArray, o: Int, n: Int) = d!!.read(b, o, n)
    override fun getUri(): Uri? = d?.uri
    override fun close() { d?.close(); d = null }
}

/** A estante. Quem grava, guarda e sincroniza é o miolo do PC; aqui fica quem toca e o que a tela mostra. */
object Livros {
    var l by mutableStateOf(listOf<LivroMeu>()); private set
    /** Um livro é o dono do som agora. */
    var ligado by mutableStateOf(false); private set
    var quer by mutableStateOf(false); private set
    var id by mutableStateOf(""); private set
    /** Falta gravar o trecho de agora. */
    var espera by mutableStateOf(false); private set
    var aviso by mutableStateOf(""); private set
    var temChave by mutableStateOf(false); private set
    var sobra by mutableStateOf(0); private set
    var prontos by mutableStateOf(listOf<LivroPronto>()); private set
    var lendo by mutableStateOf<Pair<Int, Int>?>(null); private set
    var novo by mutableStateOf<LivroAberto?>(null)
    var provando by mutableStateOf(""); private set
    var som by mutableStateOf(false); private set
    var elementos by mutableStateOf(listOf<Elemento>()); private set
    var cena by mutableStateOf<Cena?>(null); private set
    /** Onde está e quanto dura o capítulo, na velocidade normal. */
    var tempo by mutableStateOf(0.0 to 1.0); private set
    var sonoCap by mutableStateOf<Int?>(null); private set
    /** O fim da leitura de um arquivo, pra quem está esperando. */
    var visto: Player? = null; private set

    private var p: ExoPlayer? = null
    private var vez = 0L
    private var conto: Job? = null
    private var olho: Job? = null
    private var pedi = 0
    private var nome: Pair<String, String>? = null
    private val fila = Dispatchers.IO.limitedParallelism(1)

    val atual: LivroMeu? get() = if (ligado) meta(id) else null
    fun meta(q: String) = l.firstOrNull { it.id == q }
    val ha get() = Nucleo.ha || Casa.demo

    fun abre() {
        if (Casa.demo || !Nucleo.ha) return
        faz(json("o" to "chave", "v" to (Chaves.le("voz") ?: ""))); casa()
    }
    /** O endereço do servidor mudou, ou acabou de chegar. */
    fun casa() = faz(json("o" to "casa", "v" to if (Casa.servidor) Casa.endereco else ""))
    fun lingua() = faz(json("o" to "lingua", "en" to Lingua.en))
    fun buscaProntos() { if (Casa.servidor) faz(json("o" to "prontos")) }

    /** Os pedidos vão um atrás do outro; depois de cada um a tela se acerta. */
    private fun faz(o: JSONObject, depois: ((JSONObject?) -> Unit)? = null) {
        if (Casa.demo || !Nucleo.ha) return; pedi++
        vida.launch { val r = withContext(fila) { runCatching { Nucleo.livros(o.toString()) }.getOrDefault("null") }; depois?.invoke(runCatching { JSONObject(r) }.getOrNull()); olha() }
    }
    private fun olha() { if (olho?.isActive == true) { denovo = true; return }; olho = vida.launch { do { denovo = false; le() } while (denovo) } }
    private var denovo = false
    private suspend fun le() {
        val n = pedi
        val (e, t, c) = withContext(fila) { listOf("estante", "tempo", "cena").map { runCatching { JSONObject(Nucleo.livros("""{"o":"$it"}""")) }.getOrNull() } }
        if (e == null || n != pedi) { if (n != pedi) denovo = true; return }
        l = withContext(Dispatchers.Default) { e.objetos("l").map(::livro) }
        id = e.texto("id"); ligado = e.optBoolean("ligado"); quer = e.optBoolean("quer") && ligado; espera = e.optBoolean("espera"); aviso = Nomes.recado(e.texto("aviso")); temChave = e.optBoolean("chave"); sobra = e.optInt("sobra")
        prontos = e.objetos("prontos").map { LivroPronto(it.texto("id"), it.texto("k"), it.texto("t"), it.texto("a"), it.optBoolean("capa")) }
        e.optJSONObject("el")?.let { o -> som = o.optBoolean("liga"); elementos = o.optJSONArray("v")?.listas()?.map { Elemento(it.optString(0), it.optBoolean(2), it.optDouble(3, 0.5)) } ?: emptyList() }
        tempo = if (t != null) t.numero("s") to maxOf(1.0, t.numero("d")) else 0.0 to 1.0; cena = c?.let { Cena(it.texto("lugar"), it.texto("fundo"), it.optBoolean("sons")) }
        sonoCap?.let { if (atual?.cap != it) { sonoCap = null; if (Sono.ligado) Sono.tira() } }
    }
    private fun livro(o: JSONObject) = LivroMeu(
        o.texto("id"), o.texto("t"), o.texto("a"), o.optBoolean("capa"), o.optInt("modelo"), o.optInt("tom"), o.optBoolean("mulher"), o.texto("narra"), o.texto("fala"), o.optInt("vel", 100), o.optInt("fr"), o.numero("seg"), o.optInt("cap"), o.numero("feito"), o.numero("falta"),
        o.optJSONArray("gr")?.listas()?.map { it.optInt(0) } ?: emptyList(), o.optInt("ntr"), o.optJSONArray("caps")?.listas()?.map { it.optString(0) to it.optInt(1) } ?: emptyList(), o.objetos("marcas").map { Marca(it.optInt("fr"), it.texto("t"), it.numero("seg")) },
        o.texto("trecho"), o.optBoolean("pronto"), o.optBoolean("som"), o.optInt("ouvidas"), o.optBoolean("gravando"), o.optBoolean("adianta"))

    /** O que o miolo conta. */
    fun chegou(s: String) {
        val o = runCatching { JSONObject(s) }.getOrNull() ?: return
        when (o.texto("k")) {
            "lvt" -> o.optJSONObject("v")?.let(::comando)
            "lvLe" -> { val v = o.optJSONObject("v"); if (lendo != null && v != null) lendo = v.optInt("p") to v.optInt("t") }
            "lvLido" -> { if (lendo == null) return; val bom = o.optBoolean("v"); if (!bom) { lendo = null; return }; val n = nome; nome = null; if (n != null) faz(json("o" to "nomeia", "t" to n.first, "a" to n.second)); faz(json("o" to "novo")) { r -> if (lendo != null) { lendo = null; novo = r?.let(::aberto) } } }
            "aviso" -> Recado.diz(Nomes.recado(o.texto("v")))
            "cala" -> Tocador.cede()
            "lv" -> { if (o.texto("v") == "fim") Recado.diz(tr("The book is over", "O livro acabou")); if (o.texto("v") == "prova" && p?.isPlaying != true) provando = ""; olha() }
        }
    }
    private fun aberto(o: JSONObject) = LivroAberto(o.texto("t"), o.texto("a"), o.texto("capa"), o.numero("h"), o.optInt("pag"), o.optJSONArray("caps")?.listas()?.map { CapAberto(it.optString(0), it.optInt(1), it.optBoolean(2), if (it.isNull(3)) "" else it.optString(3)) } ?: emptyList())

    // o tocador
    private fun motor(): ExoPlayer = p ?: run {
        val f = DefaultDataSource.Factory(ctx)
        ExoPlayer.Builder(ctx).setMediaSourceFactory(DefaultMediaSourceFactory(DataSource.Factory { FonteLivro(f.createDataSource()) }))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_SPEECH).build(), false).setWakeMode(C.WAKE_MODE_LOCAL).build().also { x ->
                p = x
                x.addListener(object : Player.Listener {
                    override fun onIsPlayingChanged(s: Boolean) { diz() }
                    override fun onMediaItemTransition(i: MediaItem?, porque: Int) { diz() }
                    override fun onPlaybackStateChanged(e: Int) { if (e == Player.STATE_ENDED) { diz(true); provando = "" } }
                    override fun onPlayerError(e: PlaybackException) { android.util.Log.w("overtone", "livro", e); provando = ""; if (ligado) { pausa(true); Recado.diz(tr("I couldn't play this part.", "Não consegui tocar esse trecho.")) } }
                })
            }
    }
    private fun item(o: JSONObject): MediaItem {
        val i = o.texto("id"); val arq = o.texto("p"); val m = meta(id); val prova = i.startsWith("lvprova")
        return MediaItem.Builder().setMediaId(i).setUri(if (arq.isNotEmpty()) Uri.fromFile(File(arq)) else Uri.Builder().scheme("ovlivro").authority("t").appendPath(i).build())
            .setMediaMetadata(MediaMetadata.Builder().setTitle(if (prova) tr("Voice sample", "Amostra da voz") else m?.nomeCap ?: o.texto("t")).setArtist(o.texto("t")).setMediaType(MediaMetadata.MEDIA_TYPE_AUDIO_BOOK_CHAPTER).apply { val c = m?.arte ?: ""; if (c.isNotEmpty() && !prova) setArtworkUri(Uri.Builder().scheme("ovcapa").authority("c").appendPath(c).build()) }.build()).build()
    }
    private fun comando(v: JSONObject) {
        vez = v.optLong("vez", vez)
        when (v.texto("c")) {
            "toca" -> {
                val x = motor(); val f = v.objetos("l").map(::item); if (f.isEmpty()) return; val prova = f[0].mediaId.startsWith("lvprova"); val s = v.optBoolean("som", true)
                if (s) { Tocador.cede(); Foco.pede() }
                if (!prova) { provando = ""; assume() }
                x.volume = 1f; x.setMediaItems(f, v.optInt("i").coerceIn(0, f.size - 1), (v.numero("s") * 1000).toLong()); x.prepare(); x.playWhenReady = s; conta()
            }
            "fila" -> { val x = p ?: return; val f = v.objetos("l").map(::item); val eu = x.currentMediaItem?.mediaId ?: return; val k = f.indexOfFirst { it.mediaId == eu }; if (k < 0) return; val n = x.currentMediaItemIndex; if (n + 1 < x.mediaItemCount) x.removeMediaItems(n + 1, x.mediaItemCount); x.addMediaItems(f.drop(k + 1)); diz() }
            "pausa" -> { p?.pause(); diz() }
            "continua" -> { Tocador.cede(); Foco.pede(); assume(); p?.let { if (it.playbackState == Player.STATE_IDLE) it.prepare(); it.play() }; conta() }
            "busca" -> { p?.seekTo((v.numero("s") * 1000).toLong()); diz() }
            "vel" -> motor().playbackParameters = PlaybackParameters(v.optInt("v", 100) / 100f)
            "larga" -> { p?.stop(); p?.clearMediaItems(); conto?.cancel(); conto = null; provando = "" }
        }
    }
    /** O livro vira o dono dos botões do Android. */
    private fun assume() { if (visto == null) { visto = LivroVisto(motor()); Servico.troca() }; Servico.precisa(); Servico.mudou() }
    private fun conta() { if (conto?.isActive == true) return; conto = vida.launch { while (isActive) { diz(); if (atual?.pronto == true) olha(); delay(if (p?.isPlaying == true) 300 else 1500); if (!ligado && provando.isEmpty()) break } } }
    private fun diz(fim: Boolean = false) {
        val x = p ?: return; val i = x.currentMediaItem?.mediaId ?: return; val o = json("o" to "onde", "vez" to vez, "id" to i, "s" to x.currentPosition / 1000.0, "som" to x.isPlaying, "fim" to fim).toString()
        vida.launch(fila) { runCatching { Nucleo.livros(o) } }
    }

    // os botões
    fun toca(q: String, fr: Int? = null, seg: Double? = null) {
        if (Casa.demo) { id = q; ligado = true; quer = true; return }
        val m = meta(q) ?: return; if (!m.pronto && !temChave && !m.som) { Caminho.chaveVoz = true; return }
        Tocador.cede(); Foco.pede(); id = q; ligado = true; quer = true
        faz(JSONObject().put("o", "toca").put("id", q).apply { if (fr != null) put("fr", fr); if (seg != null) put("seg", seg) })
    }
    fun continua(q: String) { if (ligado && id == q) pausa(false) else toca(q) }
    fun alterna() = pausa(quer)
    fun pausa(v: Boolean) { if (!ligado || v == !quer) return; quer = !v; if (Casa.demo) return; if (v) p?.pause() else { Tocador.cede(); Foco.pede() }; faz(json("o" to "pausa", "v" to v)) }
    /** Uma música vai tocar: o livro guarda o lugar e sai. */
    fun desliga() {
        paraProva(); if (!ligado) return; diz(); ligado = false; quer = false; espera = false; sonoCap = null; if (Casa.demo) return
        p?.pause(); visto = null; Servico.troca(); faz(json("o" to "desliga"))
    }
    fun pula(s: Double) { if (ligado && !espera) faz(json("o" to "pula", "s" to s)) }
    fun capitulo(d: Int) = faz(json("o" to "capitulo", "d" to d))
    fun buscaNoCapitulo(s: Double) { tempo = s to tempo.second; faz(json("o" to "busca", "v" to s)) }
    fun velocidade(v: Int) { val m = atual ?: l.firstOrNull() ?: return; faz(json("o" to "vel", "id" to m.id, "v" to v)) }
    fun marca() = faz(json("o" to "marca")) { r -> if (r != null) Recado.diz(if (r.has("erro")) Nomes.recado(r.texto("erro")) else if (r.opt("ok") == false) tr("Bookmark removed", "Marcador tirado") else tr("Bookmarked", "Marcado aqui")) }
    fun tiraMarca(q: String, i: Int) = faz(json("o" to "tira_marca", "id" to q, "i" to i))
    fun tentaJa() = faz(json("o" to "tenta"))
    fun adianta(q: String, v: Boolean) = faz(json("o" to "adianta", "id" to q, "v" to v))
    fun esvazia(q: String) = faz(json("o" to "esvazia", "id" to q))
    fun apaga(q: String) { if (id == q) desliga(); l = l.filter { it.id != q }; faz(json("o" to "apaga", "id" to q)) }
    val prefereMulher get() = guardado.getBoolean("vozMulher", false)
    fun mulher(q: String, v: Boolean) { guardado.edit().putBoolean("vozMulher", v).apply(); faz(json("o" to "mulher", "id" to q, "v" to v)) }
    fun jeito(q: String, i: Int) = faz(json("o" to "jeito", "id" to q, "tom" to i))
    fun escolhe(q: String, modelo: Int? = null, narra: String? = null, fala: String? = null) = faz(JSONObject().put("o", "escolhe").put("id", q).apply { modelo?.let { put("modelo", it) }; narra?.let { put("narra", it) }; fala?.let { put("fala", it) } })
    fun poeChave(v: String?) { val t = v?.trim().orEmpty(); Chaves.poe("voz", t.ifEmpty { null }); temChave = t.isNotEmpty(); faz(json("o" to "chave", "v" to t)); if (t.isNotEmpty()) tentaJa() }
    suspend fun adormece() { val x = p; if (x != null) { for (k in 0 until 80) { if (!x.isPlaying) break; x.volume = 1 - k / 80f; delay(100) } }; pausa(true); x?.volume = 1f }
    fun dormeNoFim(v: Boolean) { sonoCap = if (v) atual?.cap else null; faz(json("o" to if (v) "sono_cap" else "sem_sono")) }

    // as vozes e a cena
    fun prova(voz: String, modelo: Int) { if (provando == voz) { paraProva(); return }; if (!temChave) { Caminho.chaveVoz = true; return }; if (ligado) pausa(true); provando = voz; faz(json("o" to "prova", "voz" to voz, "modelo" to modelo)) }
    fun paraProva() { if (provando.isEmpty()) return; provando = ""; if (!ligado) p?.pause(); faz(json("o" to "para_prova")) }
    fun ligaSom(v: Boolean) { som = v; faz(json("o" to "el", "liga" to v)) }
    fun elemento(k: String, on: Boolean? = null, v: Double? = null, guarda: Boolean = true) {
        elementos = elementos.map { if (it.k == k) Elemento(k, on ?: it.liga, v ?: it.v) else it }
        faz(JSONObject().put("o", "el").put("k", k).put("guarda", guarda).apply { if (on != null) put("on", on); if (v != null) put("v", v) })
    }
    fun elementosNormais() { ligaSom(true); elementos.forEach { elemento(it.k, true, 0.5) } }

    // pôr na estante
    fun le(f: File, com: Pair<String, String>? = null) { novo = null; nome = com; lendo = 0 to 0; faz(json("o" to "le", "p" to f.path)) }
    /** Um arquivo que a pessoa escolheu: vem uma cópia, porque quem lê é o miolo. */
    fun le(u: Uri) {
        if (!ha) { Recado.diz(tr("Audiobooks don't run on this phone.", "Os audiobooks não rodam neste celular.")); return }
        novo = null; nome = null; lendo = 0 to 0
        vida.launch {
            val f = withContext(Dispatchers.IO) { runCatching {
                val n = ctx.contentResolver.query(u, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null } ?: u.lastPathSegment ?: "livro"
                val t = ctx.contentResolver.getType(u) ?: ""; val e = n.substringAfterLast('.', "").lowercase().takeIf { it in listOf("epub", "pdf", "txt") } ?: when { "epub" in t -> "epub"; "pdf" in t -> "pdf"; t.startsWith("text/") -> "txt"; else -> n.substringAfterLast('.', "") }
                val d = File(ctx.cacheDir, "aberto").apply { deleteRecursively(); mkdirs() }; val f = File(d, n.substringBeforeLast('.').replace(Regex("[\\\\/:*?\"<>|]"), " ").trim().take(80).ifEmpty { "livro" } + "." + e)
                ctx.contentResolver.openInputStream(u)!!.use { a -> f.outputStream().use { a.copyTo(it) } }; f
            }.getOrNull() }
            if (lendo == null) return@launch; if (f == null) { lendo = null; Recado.diz(tr("I couldn't open the file.", "Não consegui abrir o arquivo.")) } else faz(json("o" to "le", "p" to f.path))
        }
    }
    fun deixaDeLer() { lendo = null; novo = null; nome = null; faz(json("o" to "larga")) }
    fun escolheCap(i: Int, v: Boolean) = faz(json("o" to "cap", "i" to i, "v" to v)) { r -> if (novo != null && r != null) novo = aberto(r) }
    /** Guarda o que está aberto. Volta o livro, ou nada se não deu. */
    suspend fun cria(t: String, a: String, narra: String, fala: String, modelo: Int, tom: Int, mulher: Boolean): String? {
        if (Casa.demo) return "demo"; guardado.edit().putString("vozNarra", narra).putString("vozFala", fala).putInt("vozTom", tom).putBoolean("vozMulher", mulher).apply(); val antes = l.map { it.id }
        val r = withContext(fila) { Nucleo.livros(json("o" to "nomeia", "t" to t, "a" to a).toString()); runCatching { JSONObject(Nucleo.livros(json("o" to "cria", "narra" to narra, "fala" to fala, "modelo" to modelo, "tom" to tom, "mulher" to mulher).toString())) }.getOrNull() }
        novo = null; val i = r?.texto("ok").orEmpty(); if (i.isEmpty()) { Recado.diz(Nomes.recado(r?.texto("erro").orEmpty())); return null }
        if (i in antes) Recado.diz(tr("It was already on your shelf, so you keep your place", "Ele já estava na sua estante, com o lugar onde você parou")); pedi++; le(); return i
    }
    suspend fun pega(x: LivroPronto): String? {
        if (Casa.demo) return "demo"; val r = withContext(Dispatchers.IO) { runCatching { JSONObject(Nucleo.livros(json("o" to "pega", "id" to x.id).toString())) }.getOrNull() }
        val i = r?.texto("ok").orEmpty(); if (i.isEmpty()) { Recado.diz(Nomes.recado(r?.texto("erro").orEmpty())); return null }; pedi++; le(); return i
    }
    suspend fun texto(q: String, c: Int): List<FraseL> {
        if (Casa.demo) return conto1().mapIndexed { i, t -> FraseL(i, i, false, t) }
        return withContext(Dispatchers.IO) { runCatching { JSONArray(Nucleo.livros(json("o" to "texto", "id" to q, "c" to c).toString())).listas().map { FraseL(it.optInt(0), it.optInt(1), it.optBoolean(2), it.optString(3)) } }.getOrDefault(emptyList()) }
    }
    /** Quanto dura cada capítulo, na velocidade normal. */
    suspend fun duracoes(q: String): List<Double> { if (Casa.demo) return List(9) { 1500.0 + it * 90 }; return withContext(Dispatchers.IO) { runCatching { val a = JSONArray(Nucleo.livros(json("o" to "caps", "id" to q).toString())); List(a.length()) { a.optDouble(it, 0.0) } }.getOrDefault(emptyList()) } }

    /** Só pra ver as telas, com livros inventados. */
    fun finge(abre: Boolean) {
        val c = List(9) { tr("Chapter ${it + 1}", "Capítulo ${it + 1}") to it * 84 }; val t = conto1()[3]
        l = listOf(Triple("demo", tr("The Blue Door", "A porta azul"), "V. Morozov"), Triple("d2", tr("Winter Letters", "Cartas de inverno"), "I. Petrov"), Triple("d3", tr("The Last Station", "A última estação"), "N. Orlov"), Triple("d4", tr("Salt and Snow", "Sal e neve"), "E. Volkov"))
            .mapIndexed { i, n -> LivroMeu(n.first, n.second, n.third, i != 2, 0, 0, false, "Achird", "Algenib", 100, if (i == 3) 0 else 3, 0.0, if (i == 3) 0 else 2, if (i == 3) 0.0 else 0.26, if (i == 3) 15800.0 else 11700.0, listOf(0, 1, 2), 48, c, listOf(Marca(87, conto1()[2], 0.0)), t, false, true, if (i == 3) 0 else 9000) }
        prontos = listOf(LivroPronto("s1", "p1", tr("The Gardener", "O jardineiro"), "M. Levin", true), LivroPronto("s2", "p2", tr("Two Rivers", "Dois rios"), "A. Belov", true))
        temChave = true; sobra = 14; id = "demo"; som = true; cena = Cena("corredor", "chuva", true); tempo = 412.0 to 1690.0; elementos = listOf("eco", "sons", "chuva", "vento", "noite", "trem").map { Elemento(it, true, 0.5) }; if (abre) { ligado = true; quer = true }
    }
    fun fingeAberto() { novo = LivroAberto(tr("The Blue Door", "A porta azul"), "V. Morozov", "", 4.4, 212, List(9) { CapAberto(tr("Chapter ${it + 1}", "Capítulo ${it + 1}"), 24000, it > 0, conto1()[it % 6]) }) }
    private fun conto1() = listOf(tr("The rain began a little after six, thin, almost without a sound.", "A chuva começou um pouco depois das seis, fina, quase sem barulho."), tr("Anna stopped at the blue door and, for a moment, forgot why she had come back.", "Anna parou diante da porta azul e, por um instante, esqueceu por que tinha voltado."), tr("“Who's there?” asked a voice from the other side.", "— Quem está aí? — perguntou uma voz do outro lado."), tr("She didn't answer. She heard the footsteps in the hallway, slow, and then the latch turning.", "Ela não respondeu. Ouviu os passos no corredor, lentos, e depois o trinco girando devagar."), tr("“I knew you would come,” said the old man, without raising his eyes. “Come in, the tea is still hot.”", "— Eu sabia que você viria — disse o velho, sem levantar os olhos. — Entre, o chá ainda está quente."), tr("The room smelled of wood and old paper. Outside, the wind pushed the rain against the windows.", "A sala cheirava a madeira e papel antigo. Lá fora, o vento empurrava a chuva contra os vidros."))
}
