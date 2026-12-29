package app.overtone

import androidx.compose.ui.zIndex
import androidx.compose.animation.*
import androidx.compose.animation.core.*
import androidx.compose.foundation.*
import androidx.compose.foundation.gestures.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.*
import androidx.compose.ui.graphics.*
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.*
import androidx.compose.ui.platform.*
import androidx.compose.ui.semantics.*
import androidx.compose.ui.text.*
import androidx.compose.ui.unit.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.*

/** A barra colada embaixo: o que está tocando e as cinco abas. */
@Composable fun Pe() {
    val x = Tocador.atual; val t = Cores.tom[Caminho.aba] ?: Tom(); val b by animateColorAsState(t.baixo, tween(500), label = "pe")
    Column(Modifier.fillMaxWidth().drawBehind { drawRect(b) }.navigationBarsPadding()) {
        val m = Livros.atual; if (Livros.ligado && m != null) { Fio(m.feito, alto = 2.dp); LivroTocado(m) } else if (x != null) { Canvas(Modifier.fillMaxWidth().height(2.dp)) { drawRect(Color.White.copy(alpha = 0.14f)); drawRect(Color.White.copy(alpha = 0.85f), size = Size(size.width * (Relogio.seg / max(1.0, Relogio.dur)).coerceIn(0.0, 1.0).toFloat(), size.height)) }; Tocada(x) }
        Row(Modifier.padding(horizontal = 6.dp).padding(top = 5.dp)) { for ((a, i, n) in listOf(Triple(Aba.INICIO, "house", tr("Home", "Início")), Triple(Aba.NOVO, "squares-four", tr("New", "Novo")), Triple(Aba.RADIO, "radio", tr("Radio", "Rádio")), Triple(Aba.BIBLIOTECA, "vinyl-record", tr("Library", "Biblioteca")), Triple(Aba.BUSCA, "magnifying-glass", tr("Search", "Buscar")))) {
            val on = Caminho.aba == a; val c = Color.White.copy(alpha = if (on) 1f else 0.55f)
            Column(Modifier.weight(1f).height(48.dp).toque { if (on) Caminho.pilhas[a] = emptyList() else Caminho.aba = a }.semantics { selected = on }, Arrangement.spacedBy(3.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) { Ic(if (on && i != "magnifying-glass") "$i-fill" else i, 24.dp, c); Txt(n, 10.5, if (on) 600 else 500, c) }
        } }
    }
}
@Composable private fun Tocada(x: Musica) {
    val t = Tocador; val sobe = remember { Animatable(0f) }; val aqui = rememberCoroutineScope(); val d = LocalDensity.current.density
    val menu = { Menus.abre((if (Amigos.junto != null) listOf(ItemMenu("x", tr("Stop listening together", "Parar de ouvir junto"), true) { Amigos.sai() }, ItemMenu.RISCO) else emptyList()) + menuMusica(x, noPlayer = true), x.t, x.a, x.c) }
    // puxar a capa pra cima joga a música pro PC; um puxão curto abre a tela de tocar
    Row(Modifier.fillMaxWidth().arrastaAlto(Unit, pode = { _, desce, _ -> !desce }, anda = { y -> aqui.launch { sobe.snapTo(max(-90 * d, min(0f, y) * 0.8f)) } }, solta = { y, _ -> aqui.launch { sobe.animateTo(0f, spring(1f, 300f)) }; val pc = Ligados.pc; if (y != null && y < -120 * d && pc != null && t.longe == null) vida.launch { Ligados.joga(pc) } else if (y != null && y < -24 * d) Caminho.aberto = true }).padding(start = margem, end = margem - 11.dp, top = 6.dp, bottom = 6.dp), Arrangement.spacedBy(4.dp), Alignment.CenterVertically) {
        Row(Modifier.weight(1f).toque(0.985f, segura = menu) { Caminho.aberto = true }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            Box(Modifier.zIndex(1f).graphicsLayer { translationY = sobe.value }) { Capa(x.c, 40.dp, 6.dp) }
            Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) { Txt(x.t.ifEmpty { " " }, 15, 600); val l = t.longe; val j = Amigos.junto; val c = Color.White.copy(alpha = 0.75f)
                if (l != null || j != null) Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) { Ic(l?.icone ?: "headphones", 12.dp, c); Txt(l?.titulo ?: tr("With ${Amigos.chama(j!!)}", "Com ${Amigos.chama(j!!)}"), 13, 500, c) } else Txt(Sintonia.nome(t.de) ?: x.a, 13, cor = Color.White.copy(alpha = 0.62f)) }
        }
        BotaoIc(if (t.anda) "pause-fill" else "play-fill", if (t.anda) tr("Pause", "Pausar") else tr("Play", "Tocar"), 25.dp) { t.alterna() }; BotaoIc("skip-forward-fill", tr("Next", "Próxima"), 22.dp) { t.proxima() }
    }
}
