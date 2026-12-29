package app.overtone

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.database.StandaloneDatabaseProvider
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.TransferListener
import androidx.media3.datasource.cache.CacheDataSource
import androidx.media3.datasource.cache.LeastRecentlyUsedCacheEvictor
import androidx.media3.datasource.cache.SimpleCache
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/** Os segundos mudam o tempo todo. Ficam separados pra só a barra se redesenhar. */
object Relogio { var seg by mutableDoubleStateOf(0.0); var dur by mutableDoubleStateOf(0.0) }

/** O volume do celular, de 0 a 1. */
object Volume {
    private val am by lazy { ctx.getSystemService(AudioManager::class.java) }
    var v by mutableDoubleStateOf(1.0); private set
    private val teto by lazy { max(1, am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)) }
    private fun le() { val n = am.getStreamVolume(AudioManager.STREAM_MUSIC).toDouble() / teto; if (n != v) { v = n; Ligados.conta() } }
    fun liga() { v = am.getStreamVolume(AudioManager.STREAM_MUSIC).toDouble() / teto; ctx.contentResolver.registerContentObserver(android.provider.Settings.System.CONTENT_URI, true, object : ContentObserver(Handler(Looper.getMainLooper())) { override fun onChange(s: Boolean) = le() }) }
    fun poe(x: Double) { val n = x.coerceIn(0.0, 1.0); v = n; runCatching { am.setStreamVolume(AudioManager.STREAM_MUSIC, Math.round(n * teto).toInt(), 0) } }
}

/** Quem pode soar agora, e por onde o som sai. */
object Foco {
    private val am by lazy { ctx.getSystemService(AudioManager::class.java) }
    var saida by mutableStateOf(""); private set
    var fone by mutableStateOf(false); private set
    private var meu = false
    private var volta = false
    private val pedido: AudioFocusRequest by lazy {
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN).setAudioAttributes(android.media.AudioAttributes.Builder().setUsage(android.media.AudioAttributes.USAGE_MEDIA).setContentType(android.media.AudioAttributes.CONTENT_TYPE_MUSIC).build()).setAcceptsDelayedFocusGain(false).setOnAudioFocusChangeListener({ c -> naTela { mudou(c) } }, Handler(Looper.getMainLooper())).build()
    }
    fun pede(): Boolean { volta = false; if (meu) return true; meu = am.requestAudioFocus(pedido) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED; return meu }
    private fun mudou(c: Int): Unit = when (c) {
        AudioManager.AUDIOFOCUS_LOSS -> { meu = false; volta = false; am.abandonAudioFocusRequest(pedido); para() }
        AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> { val v = Tocador.tocando || Livros.ligado && Livros.quer; para(); volta = v }
        AudioManager.AUDIOFOCUS_GAIN -> { meu = true; if (volta) { volta = false; if (Livros.ligado) Livros.pausa(false) else Tocador.tocaAqui() }; Unit }
        else -> {}   // (um aviso rápido: o próprio Android abaixa o volume)
    }
    private fun para() { if (Livros.ligado) Livros.pausa(true) else if (Tocador.tocando) Tocador.pausaAqui() }
    fun liga() {
        val r = object : BroadcastReceiver() { override fun onReceive(c: Context?, i: Intent?) { if (i?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) { volta = false; para() } } }
        androidx.core.content.ContextCompat.registerReceiver(ctx, r, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY), androidx.core.content.ContextCompat.RECEIVER_EXPORTED)
        am.registerAudioDeviceCallback(object : AudioDeviceCallback() { override fun onAudioDevicesAdded(l: Array<out AudioDeviceInfo>?) = le(); override fun onAudioDevicesRemoved(l: Array<out AudioDeviceInfo>?) = le() }, Handler(Looper.getMainLooper())); le()
    }
    private fun le() {
        val sem = setOf(AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, 26, 27); val fio = setOf(AudioDeviceInfo.TYPE_WIRED_HEADPHONES, AudioDeviceInfo.TYPE_WIRED_HEADSET); val usb = setOf(AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_HEADSET)
        val l = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS); val d = l.firstOrNull { it.type in sem } ?: l.firstOrNull { it.type in usb } ?: l.firstOrNull { it.type in fio }
        fone = d != null; saida = when { d == null -> tr("Phone speaker", "Alto-falante"); d.type in fio -> tr("Headphones", "Fone de ouvido"); else -> d.productName?.toString() ?: tr("Headphones", "Fone de ouvido") }; Ligados.conta()
    }
}

/** De onde vem cada som: arquivo, música do celular, amigo ou servidor. O do servidor passa por um cofre pequeno, pra voltar sem baixar de novo. */
private class Fonte(private val direto: DataSource, private val cofre: DataSource) : DataSource {
    private var d: DataSource? = null
    override fun addTransferListener(t: TransferListener) { direto.addTransferListener(t); cofre.addTransferListener(t) }
    override fun open(s: DataSpec): Long { val x = if (s.key != null) cofre else direto; d = x; return x.open(s) }
    override fun read(b: ByteArray, o: Int, n: Int) = d!!.read(b, o, n)
    override fun getUri(): Uri? = d?.uri
    override fun getResponseHeaders(): Map<String, List<String>> = d?.responseHeaders ?: emptyMap()
    override fun close() { d?.close(); d = null }
}
private val cofre by lazy { SimpleCache(File(ctx.cacheDir, "som"), LeastRecentlyUsedCacheEvictor(256L shl 20), StandaloneDatabaseProvider(ctx)) }

/** De que lugar da fila é um item. */
private class Vaga(var n: Int)

private class Motor(val p: ExoPlayer) { val visto = Visto(p) }

/** Quem toca. Quando o som está em outro aparelho, os mesmos botões mandam nele. */
object Tocador {
    // o que toca neste celular
    var fila by mutableStateOf(listOf<Musica>()); private set
    var i by mutableIntStateOf(0); private set
    var tocando by mutableStateOf(false); private set
    var esperando by mutableStateOf(false); private set
    var de by mutableStateOf(""); private set
    var misturado by mutableStateOf(false); private set
    var repete by mutableIntStateOf(0); private set
    private var inf by mutableStateOf(true); private var tra by mutableStateOf(false); private var par by mutableStateOf(true)
    var infinito: Boolean get() = inf; set(v) { inf = v; guardado.edit().putBoolean("infinito", v).apply(); if (v) estica() }
    var transicao: Boolean get() = tra; set(v) { tra = v; guardado.edit().putBoolean("transicao", v).apply(); solta(); prepara() }
    var parelho: Boolean get() = par; set(v) { par = v; guardado.edit().putBoolean("parelho", v).apply(); if (cruza == null) a?.p?.volume = ganho(i) }
    /** Sem sinal, a fila segue só com as que estão neste celular. As outras ficam no lugar, esperando. */
    var tunel by mutableStateOf(false); private set
    // o outro aparelho, quando é ele que está na tela
    var longe by mutableStateOf<Aparelho?>(null); private set
    var filaLonge by mutableStateOf(listOf<Musica>()); private set
    var filaV = 0; private set

    private var a: Motor? = null
    private var b: Motor? = null
    private var antes = listOf<Musica>()
    private var ouvidos = 0.0
    private var contou = false
    private var contouFora = false
    private var desde = 0L
    private var ultimo = 0.0
    private var cruza: Job? = null
    private var esticando = false
    private var falhas = 0
    private var relogioLonge: Job? = null
    private var pulou = listOf<Musica>()
    private var vez = 0
    /** O fim desta já foi contado. */
    private var dita = false

    // ---------------------------------------------------------------- o que a tela mostra
    val mostra get() = if (longe == null) fila else filaLonge
    val lugar get() = longe?.i ?: i
    val atual: Musica? get() { val x = mostra.getOrNull(lugar); val l = longe; return if (l != null && x?.id != l.id) Acervo.porId[l.id] else x }
    val anda get() = longe?.toca ?: tocando
    val repetindo get() = longe?.rep ?: repete
    /** A que soa neste celular agora, se estiver tocando. */
    val soaAqui get() = if (tocando && longe == null) aqui else null
    private val aqui get() = fila.getOrNull(i)
    val visto: Player get() = motor().visto

    fun liga() {
        repete = guardado.getInt("repete", 0); inf = guardado.getBoolean("infinito", true); tra = guardado.getBoolean("transicao", false); par = guardado.getBoolean("parelho", true)
        vida.launch { while (true) { delay(250); if (longe == null && a != null && cruzaPronta()) passou() } }
    }
    private fun cruzaPronta() = tocando || a!!.p.playbackState == Player.STATE_READY

    // ---------------------------------------------------------------- os dois tocadores
    private fun novo(): Motor {
        val eq = Equaliza.liga
        val r = object : DefaultRenderersFactory(ctx) {
            // com o equalizador, o som passa por ele em 16 bits; sem, os 24 bits vão inteiros
            override fun buildAudioSink(c: Context, fl: Boolean, v: Boolean): AudioSink = DefaultAudioSink.Builder(c).setEnableFloatOutput(!eq).setAudioProcessors(if (eq) arrayOf(FiltroEq()) else emptyArray()).build()
        }
        val direto = DefaultDataSource.Factory(ctx, DefaultHttpDataSource.Factory().setConnectTimeoutMs(12_000).setReadTimeoutMs(60_000))
        val guardada = CacheDataSource.Factory().setCache(cofre).setUpstreamDataSourceFactory(direto).setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR)
        val p = ExoPlayer.Builder(ctx, r).setMediaSourceFactory(DefaultMediaSourceFactory(DataSource.Factory { Fonte(direto.createDataSource(), guardada.createDataSource()) }))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(), false).setWakeMode(C.WAKE_MODE_NETWORK).build()
        val m = Motor(p)
        p.addListener(object : Player.Listener {
            override fun onMediaItemTransition(x: MediaItem?, porque: Int) { if (m === a && porque == Player.MEDIA_ITEM_TRANSITION_REASON_AUTO) trocou(x?.localConfiguration?.tag as? Vaga) }
            override fun onPlaybackStateChanged(e: Int) { if (m !== a) return; val esp = e == Player.STATE_BUFFERING && tocando; if (esp != esperando) { esperando = esp; if (esp) vigia() }; if (e == Player.STATE_ENDED && tocando) acabou() }
            override fun onPlayerError(e: PlaybackException) { android.util.Log.w("overtone", "som", e); if (m === a && tocando) falhou() }
        }); return m
    }
    private fun motor() = a ?: novo().also { a = it }
    private fun outro() = b ?: novo().also { b = it }

    private fun item(n: Int): MediaItem? {
        val x = fila.getOrNull(n) ?: return null; if (Casa.demo) return null; val o = MediaItem.Builder().setMediaId(x.id).setTag(Vaga(n)); val arq = Baixados.arquivo(x.id)
        when {
            arq != null -> o.setUri(Uri.fromFile(arq))
            x.deAmigo -> o.setUri(Amigos.som(x) ?: return null)
            Casa.local -> o.setUri(Locais.uri(x.id) ?: return null)
            Casa.servidor -> { val q = Qualidade.agora.pra(x); o.setUri(Casa.url("/som/${x.id}$q")).setCustomCacheKey(x.id + q) }
            else -> return null
        }
        return o.setMediaMetadata(MediaMetadata.Builder().setTitle(x.t).setArtist(x.a).setAlbumTitle(x.al).setIsPlayable(true).setIsBrowsable(false).setMediaType(MediaMetadata.MEDIA_TYPE_MUSIC).apply { if (x.c.isNotEmpty()) setArtworkUri(Uri.Builder().scheme("ovcapa").authority("c").appendPath(x.c).build()) }.build()).build()
    }
    private fun comeco(x: Musica?): Double { if (x == null || Amigos.junto != null) return 0.0; val s = Habito.comeco(x.id); return if (s > 0 && s < x.s - 20) s else 0.0 }
    /** Ligou ou desligou o equalizador: os tocadores são refeitos, no mesmo segundo. */
    fun trocaEq() { val s = segundo; val ja = tocando; val tinha = a != null; val x = a; val y = b; paraCruza(); a = null; b = null; if (tinha) { if (fila.isNotEmpty()) comeca(s, ja, conta = false) else motor(); Servico.troca() }; x?.p?.release(); y?.p?.release() }
    /** Volume parelho: as gravadas muito alto descem um pouco. */
    private fun ganho(n: Int): Float { val x = fila.getOrNull(n) ?: return 1f; return if (parelho) min(1.0, 10.0.pow(x.gan / 20)).toFloat() else 1f }

    // ---------------------------------------------------------------- fila deste celular
    fun toca(l: List<Musica>, n0: Int = 0, de: String = "", s: Double = 0.0, ja: Boolean = true, misturado: Boolean = false, antes: List<Musica> = emptyList()) {
        if (l.isEmpty()) return; val n = n0.coerceIn(0, l.size - 1)
        if (Amigos.junto != null) { if (ja) Amigos.poe(listOf(l[n]), true); return }
        longe?.let { d -> this.de = de; Ligados.manda("fila", json("l" to l.filter { !it.deAmigo }.map { it.id }, "i" to l.take(n).count { !it.deAmigo }, "s" to s, "toca" to true), d); return }
        fila = l; i = n; this.de = de; this.misturado = misturado; this.antes = antes; filaV++; comeca(s, ja); estica()
    }
    fun mistura(l: List<Musica>, de: String = "") { if (l.isEmpty()) return; vida.launch { toca(Acervo.espalha(Habito.semCansadas(l)), 0, de, misturado = true, antes = l) } }
    /** Duas playlists numa só: cada uma no ritmo do tamanho dela, e as que se emendam bem ficam perto. */
    fun junta(a: List<Musica>, b: List<Musica>, de: String) { vida.launch {
        val ja = a.toSet(); val x = Acervo.espalha(Habito.semCansadas(a)); val y = Acervo.espalha(Habito.semCansadas(b.filter { it !in ja })); val r = ArrayList<Musica>(); var i = 0; var j = 0
        while (i < x.size || j < y.size) if (j >= y.size || i < x.size && i.toDouble() / x.size <= j.toDouble() / y.size) r += x[i++] else r += y[j++]
        toca(r, 0, de, misturado = true, antes = a + b.filter { it !in ja })
    } }
    private fun paraCruza() { cruza?.cancel(); cruza = null; b?.p?.run { pause(); clearMediaItems() } }

    private fun comeca(s0: Double, ja: Boolean, conta: Boolean = true) {
        paraCruza(); val m = motor(); val s = if (s0 > 0.5) s0 else comeco(aqui)
        if (conta) { dita = false; ouvidos = 0.0; contou = false; contouFora = false; desde = System.currentTimeMillis() - (s * 1000).toLong() }; ultimo = s; Relogio.seg = s; Relogio.dur = aqui?.s ?: 0.0
        val x = item(i); if (x == null) { m.p.stop(); m.p.clearMediaItems(); tocando = false; esperando = false; this.conta(); return }
        if (ja) { Livros.desliga(); Foco.pede() }; tocando = ja; esperando = ja
        m.p.volume = ganho(i); m.p.setMediaItem(x, (s * 1000).toLong()); m.p.playWhenReady = ja; m.p.prepare(); if (ja) { Servico.precisa(); vigia() }; prepara(); this.conta()
    }
    /** Qual vem depois, contando a repetição. */
    private val proximo: Int? get() {
        if (fila.isEmpty()) return null; val r = if (Amigos.junto == null) repete else 0; if (r == 2) return i
        val l = (i + 1 until fila.size).toList() + if (r == 1) (0..i).toList() else emptyList(); return if (tunel) l.firstOrNull { Baixados.aqui(fila[it].id) } else l.firstOrNull()
    }
    /** Parada esperando a rede por tempo demais: segue com uma que já está no celular, se tiver. */
    private fun vigia() { val k = ++vez; val x = aqui ?: return; vida.launch {
        delay(if (tunel || !Rede.tem) 4000 else 9000)
        if (k == vez && esperando && tocando && longe == null && aqui == x && !Baixados.aqui(x.id) && fila.drop(i + 1).any { Baixados.aqui(it.id) }) { falhas = max(1, falhas); falhou() }
    } }
    /** A rede sumiu ou voltou. */
    fun rede(tem: Boolean) { if (!Casa.servidor) return; if (tem) { if (tunel) sai(); Escutas.manda() } else if (fila.isNotEmpty() && longe == null) entraNoTunel() }
    private fun entraNoTunel() { if (tunel || Amigos.junto != null) return; tunel = true; pulou = emptyList(); solta(); prepara(); if (proximo == null && infinito) estica() }
    private fun sai() {
        tunel = false; val depois = fila.drop(i + 1).toSet(); val ficou = pulou.filter { it !in depois }; pulou = emptyList()
        if (ficou.isNotEmpty()) { fila = fila.take(i + 1) + ficou + fila.drop(i + 1); filaV++ }; solta(); prepara(); conta(); if (tocando && a?.p?.mediaItemCount == 0) comeca(ultimo, true)
    }
    /** As que ficaram pra trás no túnel voltam pra fila quando o sinal volta. */
    private fun deixaPraDepois(de: Int, ate: Int) { if (tunel && ate > de + 1) pulou = pulou + fila.subList(de + 1, ate).filter { !Baixados.aqui(it.id) } }
    /** Tira o que já estava esperando a vez, quando a ordem muda. */
    private fun solta() { a?.p?.run { val n = currentMediaItemIndex + 1; if (mediaItemCount > n) removeMediaItems(n, mediaItemCount) }; if (cruza == null) b?.p?.clearMediaItems() }
    private fun prepara() {
        val m = a ?: return; if (m.p.mediaItemCount == 0) return; val n = proximo ?: return
        if (transicao && Amigos.junto == null) { if (cruza == null) outro().p.run { if (mediaItemCount == 0) item(n)?.let { volume = 0f; playWhenReady = false; setMediaItem(it, (comeco(fila[n]) * 1000).toLong()); prepare() } } }
        else if (m.p.mediaItemCount == m.p.currentMediaItemIndex + 1) item(n)?.let { m.p.addMediaItem(it) }
        // o servidor já vai fazendo a cópia leve da próxima
        val x = fila[n]; val q = Qualidade.agora.pra(x); if (q.isNotEmpty() && Casa.servidor && !x.deAmigo && !Baixados.aqui(x.id)) vida.launch { runCatching { Casa.pede("/adianta/${x.id}$q") } }
    }
    private fun trocou(v: Vaga?) {
        val m = a ?: return; val n = v?.n ?: return; if (cruza != null || n !in fila.indices) return
        terminou(); if (n > i) deixaPraDepois(i, n); i = n; val k = m.p.currentMediaItemIndex; if (k > 0) m.p.removeMediaItems(0, k); novaMusica(); val s = comeco(aqui); if (s > 0) { m.p.seekTo((s * 1000).toLong()); ultimo = s; Relogio.seg = s }
    }
    private fun novaMusica() {
        if (Sono.noFim) { Sono.tira(); a?.p?.pause(); b?.p?.pause(); tocando = false; esperando = false }
        dita = false; ouvidos = 0.0; contou = false; contouFora = false; desde = System.currentTimeMillis(); ultimo = 0.0; falhas = 0; Relogio.seg = 0.0; Relogio.dur = aqui?.s ?: 0.0
        if (cruza == null) a?.p?.volume = ganho(i); prepara(); conta(); estica()
    }
    /** Tocou até o fim, ou quase. */
    private fun terminou() { if (dita) return; dita = true; aqui?.let { if (Amigos.junto == null) Habito.saiu(it, ouvidos, false) } }
    private fun acabou() {
        if (cruza != null) return; terminou(); val n = proximo
        if (n != null) { if (Sono.noFim) { Sono.tira(); i = n; comeca(0.0, false); return }; if (n > i) deixaPraDepois(i, n); i = n; comeca(0.0, true); estica() }
        else { tocando = false; esperando = false; a?.p?.clearMediaItems(); Relogio.seg = 0.0; ultimo = 0.0; if (Sono.noFim) Sono.tira(); conta() }
    }
    private fun falhou() {
        // sem sinal: segue com a próxima que está no celular
        val x = aqui
        if (Amigos.junto == null && x != null && !Baixados.aqui(x.id) && (tunel || !Rede.tem || falhas >= 1)) {
            val era = tunel; tunel = true; val n = proximo; if (n != null && n != i) { pulou = pulou + x; if (n > i) deixaPraDepois(i, n); i = n; falhas = 0; comeca(0.0, true); if (!era) espreita(); return }; tunel = era
        }
        falhas++
        if (falhas > 3) { falhas = 0; pausaAqui(); Recado.diz(if (x?.deAmigo == true) tr("Your friend's device didn't answer.", "O aparelho do seu amigo não respondeu.") else if (Casa.local) tr("This phone couldn't play that file.", "Este celular não conseguiu tocar esse arquivo.") else tr("The server didn't answer. Is Tailscale on?", "O servidor não respondeu. O Tailscale está ligado?")); return }
        val s = Relogio.seg; vida.launch { delay(1500); if (tocando && aqui == x) comeca(s, true, conta = false) }
    }
    /** O celular diz que tem rede, mas o servidor sumiu: pergunta de vez em quando se ele voltou. */
    private fun espreita() { vida.launch { while (tunel) { delay(12_000); if (tunel && Rede.tem && runCatching { Casa.pede("/junto", Ligados.cartao(), espera = 6) }.isSuccess) { sai(); return@launch } } } }

    private fun passou() {
        val m = a ?: return; if (m.p.mediaItemCount == 0) return; val s = m.p.currentPosition / 1000.0
        if (tocando && s > ultimo && s - ultimo < 1.5) ouvidos += s - ultimo; ultimo = s; Relogio.seg = s
        val d = m.p.duration; if (d != C.TIME_UNSET && d > 1000 && abs(d / 1000.0 - Relogio.dur) > 0.5) Relogio.dur = d / 1000.0
        val x = aqui ?: return; if (ouvidos >= 30 && !contou) { contou = true; if (!x.deAmigo) Acervo.ouviu(x.id) }
        if (!contouFora && Relogio.dur > 30 && ouvidos >= Escutas.quando(Relogio.dur)) { contouFora = true; Escutas.conta(x, desde) }
        val falta = Relogio.dur - s; if (transicao && Amigos.junto == null && tocando && cruza == null && repete != 2 && !Sono.noFim && falta > 0.5 && falta <= 6 && Relogio.dur > 40 && b?.p?.playbackState == Player.STATE_READY) proximo?.let { cruzaPra(it, falta) }
    }
    /** Uma música entra enquanto a outra sai. */
    private fun cruzaPra(n: Int, dura: Double) {
        val sai = a!!; val entra = b!!; val v0 = sai.p.volume; val t0 = SystemClock.elapsedRealtime(); terminou(); if (n > i) deixaPraDepois(i, n); a = entra; b = sai; entra.p.volume = 0f; entra.p.play(); i = n; Servico.troca()
        cruza = vida.launch {
            while (true) { val k = min(1.0, (SystemClock.elapsedRealtime() - t0) / 1000.0 / dura); entra.p.volume = ganho(i) * sin(k * PI / 2).toFloat(); sai.p.volume = v0 * cos(k * PI / 2).toFloat(); if (k >= 1) break; delay(40) }
            cruza = null; sai.p.pause(); sai.p.clearMediaItems(); prepara()
        }
        novaMusica()
    }
    /** A lista acabou? Segue com parecidas, da própria biblioteca. */
    private fun estica() {
        if (!infinito || Amigos.junto != null || esticando || longe != null || repete != 0 || fila.isEmpty() || !(fila.size - i <= 4 || tunel && proximo == null)) return; esticando = true
        vida.launch { try {
            val v = filaV; var l = Acervo.parecidas(fila.drop(max(0, i - 3)).takeLast(6).map { it.id }, if (tunel) 80 else 12, fila.map { it.id }); if (tunel) l = l.filter { Baixados.aqui(it.id) }.take(12)
            if (v == filaV && l.isNotEmpty()) { fila = fila + l; filaV++; prepara(); Ligados.conta(); guarda() }
        } finally { esticando = false } }
    }
    fun estacao(x: List<Musica>, nome: String) { vida.launch { toca(x.take(1) + Acervo.parecidas(x.take(10).map { it.id }, 30), 0, nome) } }

    // ---------------------------------------------------------------- os botões
    fun alterna() { val d = longe; if (d != null) { longe = d.copy(toca = !d.toca, s = Relogio.seg, em = System.currentTimeMillis()); marcaLonge(); Ligados.manda(if (d.toca) "pausa" else "toca", null, d) } else if (tocando) pausaAqui() else tocaAqui() }
    fun tocaAqui() {
        if (fila.isEmpty()) return; Amigos.parou(false); val m = a; if (m == null || m.p.mediaItemCount == 0) { comeca(Relogio.seg, true); return }
        Livros.desliga(); Foco.pede(); Servico.precisa(); m.p.volume = ganho(i); tocando = true; if (m.p.playbackState == Player.STATE_IDLE) m.p.prepare(); m.p.play(); conta()
    }
    /** Um livro vai tocar. */
    fun cede() { if (tocando) pausaAqui() }
    /** O som vai sumindo e para, pra não acordar ninguém. */
    suspend fun adormece() { if (longe != null) { alterna(); return }; val m = a ?: return; val v = m.p.volume; for (k in 0 until 80) { if (!tocando) break; m.p.volume = v * (1 - k / 80f); delay(100) }; if (tocando) pausaAqui(); m.p.volume = v }
    fun pausaAqui(seguindo: Boolean = false) { if (!seguindo) Amigos.parou(true); if (cruza != null) { paraCruza(); a?.p?.volume = ganho(i) }; a?.p?.pause(); tocando = false; esperando = false; conta(); guarda() }
    fun proxima() {
        if (Amigos.junto != null) { Amigos.botao("proxima"); return }; longe?.let { Ligados.manda("proxima", null, it); return }; if (fila.isEmpty()) return
        aqui?.let { if (ouvidos > 0.5) Habito.saiu(it, ouvidos, true) }
        if (tunel) { val n = (if (repete == 2) (i + 1 until fila.size).firstOrNull { Baixados.aqui(fila[it].id) } else proximo) ?: return; if (n > i) deixaPraDepois(i, n); i = n } else if (i + 1 < fila.size) i++ else if (repete > 0) i = 0 else return
        filaMudou(true)
    }
    fun volta() { if (Amigos.junto != null) { Amigos.botao("volta"); return }; longe?.let { Ligados.manda("volta", null, it); return }; if (Relogio.seg > 3 || i == 0) busca(0.0) else { i--; filaMudou(true) } }
    private fun filaMudou(recomeca: Boolean) { if (recomeca) { comeca(0.0, true); estica() } else { filaV++; (a?.p?.currentMediaItem?.localConfiguration?.tag as? Vaga)?.n = i; solta(); prepara(); conta(); guarda() } }
    fun vai(n: Int) { if (Amigos.junto != null) { Amigos.botao("vai", n); return }; longe?.let { Ligados.manda("vai", n, it); return }; if (n !in fila.indices) return; i = n; filaMudou(true) }
    fun busca(s: Double) {
        if (Amigos.junto != null) { Relogio.seg = s; Amigos.botao("busca", s); return }
        longe?.let { d -> Relogio.seg = s; longe = d.copy(s = s, em = System.currentTimeMillis()); Ligados.manda("busca", s, d); return }
        aqui?.let { Habito.pulou(it, Relogio.seg, s) }; Relogio.seg = s; acerta(s); conta()
    }
    /** Pula pra um ponto da que toca neste celular. */
    fun acerta(s: Double) { ultimo = s; val m = a ?: return; if (m.p.mediaItemCount > 0) m.p.seekTo((s * 1000).toLong()) }
    fun poeRepete(n: Int) { if (Amigos.junto != null) return; longe?.let { d -> longe = d.copy(rep = n); Ligados.manda("repete", n, d); return }; repete = n; guardado.edit().putInt("repete", n).apply(); solta(); prepara(); conta() }
    fun alternaMistura() {
        if (longe != null || Amigos.junto != null) return; val x = aqui ?: return
        if (misturado) { misturado = false; if (antes.isNotEmpty()) { val f = if (x in antes) antes else listOf(x) + antes; fila = f; i = f.indexOf(x) }; antes = emptyList(); filaMudou(false) }
        else { val o = fila; misturado = true; vida.launch { val r = Acervo.espalha(o.filter { it != x }); if (longe != null || !misturado) return@launch; val y = aqui ?: x; antes = o; fila = listOf(y) + (r + x).filter { it != y }; i = 0; filaMudou(false) } }
    }
    fun seguida(l: List<Musica>) {
        if (l.isEmpty()) return; if (Amigos.junto != null) { Amigos.poe(l, true); return }; if (longe != null) { mudaLonge { f, n -> f.addAll(min(f.size, n + 1), l) }; return }; if (fila.isEmpty()) { toca(l); return }
        fila = fila.take(i + 1) + l + fila.drop(i + 1); filaMudou(false); Recado.diz(tr("Playing next", "Toca a seguir"))
    }
    fun noFim(l: List<Musica>) { if (l.isEmpty()) return; if (Amigos.junto != null) { Amigos.poe(l, false); return }; if (longe != null) { mudaLonge { f, _ -> f.addAll(l) }; return }; if (fila.isEmpty()) { toca(l); return }; fila = fila + l; filaMudou(false); Recado.diz(tr("Added to the queue", "Entrou na fila")) }
    /** Lugares contados na fila inteira. Só muda o que vem depois da que toca. */
    fun move(de: Int, pra: Int) { if (Amigos.junto != null || de == pra) return; val f = { l: MutableList<Musica>, n: Int -> if (de in l.indices && pra in l.indices && de > n && pra > n) l.add(pra, l.removeAt(de)) }; if (longe != null) { mudaLonge(f); return }; val l = fila.toMutableList(); f(l, i); fila = l; filaMudou(false) }
    fun tira(n: Int) { if (Amigos.junto != null) return; if (longe != null) { mudaLonge { f, _ -> if (n in f.indices) f.removeAt(n) }; return }; if (n !in fila.indices || n == i) return; fila = fila.toMutableList().also { it.removeAt(n) }; if (n < i) i--; filaMudou(false) }
    private fun mudaLonge(faz: (MutableList<Musica>, Int) -> Unit) { val d = longe ?: return; val f = filaLonge.toMutableList(); faz(f, d.i); filaLonge = f; Ligados.manda("fila", json("l" to f.map { it.id }, "i" to d.i, "s" to Relogio.seg, "toca" to d.toca), d) }

    // ---------------------------------------------------------------- o outro aparelho
    fun mostraLonge(d: Aparelho, f: List<Musica>?) { longe = d; if (f != null) filaLonge = f; marcaLonge(); if (relogioLonge == null) relogioLonge = vida.launch { while (true) { delay(500); marcaLonge() } } }
    private fun marcaLonge() { val d = longe ?: return; Relogio.seg = min(if (d.d > 0) d.d else Double.MAX_VALUE, d.s + if (d.toca) (System.currentTimeMillis() - d.em) / 1000.0 else 0.0); Relogio.dur = if (d.d > 0) d.d else atual?.s ?: 0.0 }
    fun volumeLonge(v: Double, d: Aparelho) { longe = longe?.copy(vol = v); Ligados.manda("volume", v, d) }
    fun voltaPraCa() { longe = null; filaLonge = emptyList(); relogioLonge?.cancel(); relogioLonge = null; Relogio.seg = segundo; Relogio.dur = aqui?.s ?: 0.0 }
    /** Um pedido que veio de outro aparelho. */
    fun obedece(o: String, v: Any?) {
        val n = (v as? Number)?.toDouble() ?: 0.0; if (longe != null && o != "volume") voltaPraCa()
        when (o) {
            "toca" -> tocaAqui(); "pausa" -> pausaAqui(); "alterna" -> alterna(); "proxima" -> proxima(); "volta" -> volta(); "busca" -> busca(n); "vai" -> vai(n.toInt()); "repete" -> poeRepete(n.toInt().coerceIn(0, 2)); "volume" -> Volume.poe(n)
            "fila" -> {
                val q = v as? JSONObject ?: return; val ids = q.textos("l"); val l = Acervo.m(ids); if (l.isEmpty()) return
                val quer = ids.getOrNull(q.optInt("i")) ?: ""; val k = max(0, l.indexOfFirst { it.id == quer }); val s = q.numero("s"); val ja = q.optBoolean("toca", true)
                // a mesma música no mesmo ponto: só a fila mudou, o som não pode engasgar
                if (aqui?.id == l[k].id && abs(Relogio.seg - s) < 8 && (a?.p?.mediaItemCount ?: 0) > 0) { fila = l; i = k; misturado = false; antes = emptyList(); filaMudou(false); if (ja != tocando) { if (ja) tocaAqui() else pausaAqui() } } else toca(l, k, s = s, ja = ja)
            }
        }
    }

    // ---------------------------------------------------------------- ouvir junto com um amigo
    class Ponto(val fila: List<Musica>, val i: Int, val de: String, val misturado: Boolean, val antes: List<Musica>, val s: Double)
    /** O segundo de verdade, sem esperar a barra andar. */
    val segundo: Double get() = a?.p?.takeIf { it.mediaItemCount > 0 }?.let { it.currentPosition / 1000.0 } ?: ultimo
    fun lugarDaqui() = if (fila.isEmpty()) null else Ponto(fila, i, de, misturado, antes, segundo)
    fun preparaJunto() { paraCruza(); tunel = false; pulou = emptyList(); solta() }
    fun segueFila(l: List<Musica>, n: Int, s: Double, ja: Boolean, de: String) { val mesma = aqui?.id == l[n].id && (a?.p?.mediaItemCount ?: 0) > 0; fila = l; i = n; this.de = de; misturado = false; antes = emptyList(); if (mesma) filaMudou(false) else { filaV++; comeca(s, ja) } }
    fun segueVai(n: Int, s: Double, ja: Boolean) { if (n !in fila.indices) return; i = n; comeca(max(0.0, s), ja) }
    /** A fila de antes volta parada, no mesmo ponto. */
    fun devolve(l: Ponto?) { if (l != null) { fila = l.fila; i = l.i; de = l.de; misturado = l.misturado; antes = l.antes; filaV++; comeca(l.s, false) } else limpa() }
    fun limpa() { paraCruza(); a?.p?.run { stop(); clearMediaItems() }; fila = emptyList(); i = 0; de = ""; filaV++; tocando = false; esperando = false; ultimo = 0.0; Relogio.seg = 0.0; Relogio.dur = 0.0; conta() }

    // ---------------------------------------------------------------- contar pros outros, e lembrar
    fun conta() {
        Servico.mudou(); Ligados.conta(); guarda(); val x = aqui ?: return; if (tocando) Escutas.agora(x)
        if (Casa.servidor && !x.deAmigo) { val c = json("id" to x.id, "s" to Relogio.seg, "toca" to tocando, "ap" to "app-android"); vida.launch { runCatching { Casa.pede("/agora", c) } } }
    }
    fun guarda() { if (Casa.demo || Amigos.junto != null) return; guardado.edit().putString("fila", json("l" to fila.map { it.id }, "i" to i, "s" to if (longe == null) Relogio.seg else ultimo, "de" to de).toString()).apply() }
    fun lembra() {
        if (fila.isNotEmpty() || Casa.demo) return; val o = runCatching { JSONObject(guardado.getString("fila", "") ?: "") }.getOrNull() ?: return; val ids = o.textos("l"); val l = Acervo.m(ids); if (l.isEmpty()) return
        val quer = ids.getOrNull(o.optInt("i")) ?: ""; fila = l; i = max(0, l.indexOfFirst { it.id == quer }); de = o.texto("de"); val s = o.numero("s"); ultimo = s; Relogio.seg = s; Relogio.dur = aqui?.s ?: 0.0
    }
    /** Só pra ver as telas sem som, com a biblioteca inventada. */
    fun finge(l: List<Musica>, n: Int, semRede: Boolean = false) { tunel = semRede; fila = l; i = n; tocando = true; de = "Your mix"; Relogio.seg = 74.0; Relogio.dur = aqui?.s ?: 200.0 }
}

/** Dorme depois de um tempo, ou no fim da música (ou do capítulo). */
object Sono {
    var ate by mutableStateOf<Long?>(null); private set
    var noFim by mutableStateOf(false); private set
    private var espera: Job? = null
    val ligado get() = ate != null || noFim
    fun poe(min: Int) { tira(); ate = System.currentTimeMillis() + min * 60_000L; espera = vida.launch { delay(min * 60_000L); ate = null; if (Livros.ligado) Livros.adormece() else Tocador.adormece() } }
    fun fim() { tira(); if (Livros.ligado) Livros.dormeNoFim(true) else noFim = true }
    fun tira() { espera?.cancel(); espera = null; ate = null; noFim = false; if (Livros.ligado) Livros.dormeNoFim(false) }
}
