package app.overtone

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Bundle
import androidx.media3.common.C
import androidx.media3.common.ForwardingSimpleBasePlayer
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.common.util.BitmapLoader
import androidx.media3.session.CacheBitmapLoader
import androidx.media3.session.CommandButton
import androidx.media3.session.MediaController
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import androidx.media3.session.SessionCommand
import androidx.media3.session.SessionResult
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import com.google.common.util.concurrent.SettableFuture
import kotlinx.coroutines.launch

/** O tocador do jeito que o Android vê (notificação, tela de bloqueio, fones, relógio): os botões passam pelas regras do app. */
class Visto(p: Player) : ForwardingSimpleBasePlayer(p) {
    override fun getState(): State { val s = super.getState(); return s.buildUpon().setAvailableCommands(s.availableCommands.buildUpon().addAll(Player.COMMAND_PLAY_PAUSE, Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM, Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM).removeAll(Player.COMMAND_SEEK_BACK, Player.COMMAND_SEEK_FORWARD, Player.COMMAND_SET_SHUFFLE_MODE, Player.COMMAND_SET_REPEAT_MODE).build()).build() }
    override fun handleSetPlayWhenReady(v: Boolean): ListenableFuture<*> { if (v) Tocador.tocaAqui() else Tocador.pausaAqui(); return Futures.immediateVoidFuture() }
    override fun handleStop(): ListenableFuture<*> { Tocador.pausaAqui(); return Futures.immediateVoidFuture() }
    override fun handleSeek(i: Int, ms: Long, o: Int): ListenableFuture<*> {
        when (o) { Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM -> Tocador.proxima(); Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM -> Tocador.volta(); else -> Tocador.busca(if (ms == C.TIME_UNSET) 0.0 else ms / 1000.0) }
        return Futures.immediateVoidFuture()
    }
}
/** O livro, visto pelo Android: um pedaço de cada vez, com voltar 15 e avançar 30. */
class LivroVisto(p: Player) : ForwardingSimpleBasePlayer(p) {
    override fun getState(): State { val s = super.getState(); return s.buildUpon().setAvailableCommands(s.availableCommands.buildUpon().addAll(Player.COMMAND_PLAY_PAUSE, Player.COMMAND_SEEK_BACK, Player.COMMAND_SEEK_FORWARD, Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_TO_PREVIOUS).removeAll(Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM, Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM, Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM).build()).build() }
    override fun handleSetPlayWhenReady(v: Boolean): ListenableFuture<*> { Livros.pausa(!v); return Futures.immediateVoidFuture() }
    override fun handleStop(): ListenableFuture<*> { Livros.pausa(true); return Futures.immediateVoidFuture() }
    override fun handleSeek(i: Int, ms: Long, o: Int): ListenableFuture<*> { when (o) { Player.COMMAND_SEEK_TO_NEXT, Player.COMMAND_SEEK_FORWARD -> Livros.pula(30.0); Player.COMMAND_SEEK_TO_PREVIOUS, Player.COMMAND_SEEK_BACK -> Livros.pula(-15.0) }; return Futures.immediateVoidFuture() }
}

/** As capas da notificação saem do mesmo lugar que as do app. */
private object Arte : BitmapLoader {
    override fun supportsMimeType(t: String) = t.startsWith("image/")
    override fun decodeBitmap(b: ByteArray): ListenableFuture<Bitmap> = BitmapFactory.decodeByteArray(b, 0, b.size)?.let { Futures.immediateFuture(it) } ?: Futures.immediateFailedFuture(Falha("capa"))
    override fun loadBitmap(u: Uri): ListenableFuture<Bitmap> {
        val r = SettableFuture.create<Bitmap>(); val c = u.lastPathSegment ?: ""
        vida.launch { val i = Capas.pega(c, 720) ?: Capas.pega(c, 240); if (i != null) r.set(i) else r.setException(Falha("capa")) }; return r
    }
}

class Servico : MediaSessionService() {
    override fun onCreate() {
        super.onCreate()
        // o Android pode acordar só o serviço, sem a tela: um fone que aperta tocar, por exemplo
        (application as App).liga()
        val abre = PendingIntent.getActivity(this, 0, Intent(this, Tela::class.java).putExtra("toca", true), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        sessao = MediaSession.Builder(this, quem()).setSessionActivity(abre).setBitmapLoader(CacheBitmapLoader(Arte)).setCallback(object : MediaSession.Callback {
            override fun onConnect(s: MediaSession, c: MediaSession.ControllerInfo) = MediaSession.ConnectionResult.AcceptedResultBuilder(s).setAvailableSessionCommands(MediaSession.ConnectionResult.DEFAULT_SESSION_COMMANDS.buildUpon().add(GOSTO).build()).build()
            override fun onCustomCommand(s: MediaSession, c: MediaSession.ControllerInfo, o: SessionCommand, x: Bundle): ListenableFuture<SessionResult> { if (o == GOSTO) Tocador.fila.getOrNull(Tocador.i)?.let { if (!it.deAmigo) Acervo.favorita(it) }; mudou(); return Futures.immediateFuture(SessionResult(SessionResult.RESULT_SUCCESS)) }
        }).build(); botoes = null; mudou()
    }
    override fun onGetSession(c: MediaSession.ControllerInfo): MediaSession? = sessao
    /** Tirou o app da lista: se nada toca, o serviço vai junto. */
    override fun onTaskRemoved(i: Intent?) { if (!Tocador.tocando && !(Livros.ligado && Livros.quer)) stopSelf() }
    override fun onDestroy() { sessao?.release(); sessao = null; mao?.let { MediaController.releaseFuture(it) }; mao = null; super.onDestroy() }

    companion object {
        private val GOSTO = SessionCommand("overtone.gosto", Bundle.EMPTY)
        private var sessao: MediaSession? = null
        private var mao: ListenableFuture<MediaController>? = null
        private var botoes: String? = null
        private fun quem(): Player = Livros.visto ?: Tocador.visto
        /** O serviço sobe quando algo vai tocar. */
        fun precisa() { if (mao == null && !Casa.demo) mao = MediaController.Builder(ctx, SessionToken(ctx, ComponentName(ctx, Servico::class.java))).buildAsync() }
        /** Outro tocador assumiu. */
        fun troca() { sessao?.let { val p = quem(); if (it.player !== p) it.player = p }; mudou() }
        /** O coração da notificação, ou os pulos do livro. */
        fun mudou() {
            val s = sessao ?: return; val x = Tocador.fila.getOrNull(Tocador.i); val livro = Livros.ligado; val sim = x != null && x.id in Acervo.favoritas; val k = if (livro) "l" else "${x?.deAmigo != false}$sim${Lingua.en}"; if (k == botoes) return; botoes = k
            s.setMediaButtonPreferences(if (livro) listOf(CommandButton.Builder(CommandButton.ICON_SKIP_BACK_15).setPlayerCommand(Player.COMMAND_SEEK_BACK).setDisplayName(tr("Back 15 seconds", "Voltar 15 segundos")).setSlots(CommandButton.SLOT_BACK).build(), CommandButton.Builder(CommandButton.ICON_SKIP_FORWARD_30).setPlayerCommand(Player.COMMAND_SEEK_FORWARD).setDisplayName(tr("Forward 30 seconds", "Avançar 30 segundos")).setSlots(CommandButton.SLOT_FORWARD).build())
            else if (x == null || x.deAmigo) emptyList() else listOf(CommandButton.Builder(if (sim) CommandButton.ICON_HEART_FILLED else CommandButton.ICON_HEART_UNFILLED).setSessionCommand(GOSTO).setDisplayName(tr("Favorite", "Favorita")).build()))
        }
    }
}
