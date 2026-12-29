package app.overtone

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

enum class Aba { INICIO, NOVO, RADIO, BIBLIOTECA, BUSCA }
val LocalAba = compositionLocalOf { Aba.INICIO }

/** Onde a pessoa está, e o que está aberto por cima. */
object Caminho {
    var aba by mutableStateOf(Aba.INICIO)
    /** A tela de tocar. */
    var aberto by mutableStateOf(false)
    val pilhas = mutableStateMapOf<Aba, List<Rota>>()
    var creditos by mutableStateOf<Musica?>(null)
    var poeEm by mutableStateOf<List<Musica>?>(null)
    var onde by mutableStateOf(false)
    var chaveVoz by mutableStateOf(false)
    var cartao by mutableStateOf<Musica?>(null)
    /** Um convite de amigo que chegou por link. */
    var convite by mutableStateOf("")
    /** Um link de música que veio de outro app, pra busca achar. */
    var elo by mutableStateOf("")
    /** O modo em que a tela de tocar abre: capa, letra ou fila. */
    var modo by mutableStateOf("capa")
    fun pilha(a: Aba) = pilhas[a] ?: emptyList()
    fun vai(o: String, q: String = "") { aberto = false; val r = Rota(o, q); val p = pilha(aba); if (p.lastOrNull() != r) pilhas[aba] = p + r }
    fun volta(): Boolean { val p = pilha(aba); if (p.isEmpty()) return false; pilhas[aba] = p.dropLast(1); return true }
}

/** A cor de cada aba. Quem manda é a página que está aberta nela; a barra de baixo acompanha. */
object Cores { val tom = mutableStateMapOf<Aba, Tom>(); fun poe(a: Aba, t: Tom) { if (tom[a] != t) tom[a] = t } }

/** A cor de uma capa, assim que se sabe. */
@Composable fun rememberTom(c: String): Tom { var t by remember(c) { mutableStateOf(Capas.tomJa(c)) }; LaunchedEffect(c) { if (c.isNotEmpty()) t = Capas.tom(c) }; return t }
fun degrade(a: Color, f: Color, b: Color) = Brush.verticalGradient(0f to a, 0.55f to f, 1f to b)
/** A página inteira na cor de uma capa, do alto até a barra. */
@Composable fun Modifier.naCor(c: String, fixo: Tom? = null): Modifier {
    val aba = LocalAba.current; val t = fixo ?: rememberTom(c); LaunchedEffect(t, aba) { Cores.poe(aba, t) }
    val a by animateColorAsState(t.alto, tween(500), label = "cor"); val f by animateColorAsState(t.fundo, tween(500), label = "cor"); val b by animateColorAsState(t.baixo, tween(500), label = "cor")
    return drawBehind { drawRect(degrade(a, f, b)) }
}
/** A capa da música que está tocando, ou da última que tocou. */
fun capaDeAgora() = Tocador.atual?.c ?: Acervo.recentes.firstOrNull()?.let { Acervo.porId[it]?.c } ?: ""

// ---- o menu, igual em todo lugar: sobe de baixo, com a capa do que foi segurado
class ItemMenu(val ic: String, val t: String, val perigo: Boolean = false, val sub: List<ItemMenu>? = null, val marcado: Boolean = false, val faz: () -> Unit = {}) { companion object { val RISCO = ItemMenu("-", "") } }
object Menus {
    class Aberto(val c: String, val t: String, val s: String, val l: List<ItemMenu>, val redondo: Boolean)
    var aberto by mutableStateOf<Aberto?>(null)
    fun abre(l: List<ItemMenu>, t: String = "", s: String = "", c: String = "", redondo: Boolean = false) { aberto = Aberto(c, t, s, l, redondo) }
}
@Composable fun MostraMenu() {
    val m = Menus.aberto ?: return; var dentro by remember(m) { mutableStateOf<ItemMenu?>(null) }; val e = rememberModalBottomSheetState(true); val aqui = rememberCoroutineScope()
    Folha({ Menus.aberto = null }, e) {
        if (m.t.isNotEmpty()) Row(Modifier.padding(horizontal = 22.dp).padding(bottom = 12.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            if (m.c.isNotEmpty()) Capa(m.c, 52.dp, if (m.redondo) 26.dp else 7.dp)
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) { Txt(m.t, 17, 650, linhas = 2); if (m.s.isNotEmpty()) Txt(m.s, 14, cor = t2) }
        }
        val l = dentro?.sub ?: m.l
        Column(Modifier.verticalScroll(rememberScrollState()).padding(bottom = 10.dp)) {
            dentro?.let { d -> Row(Modifier.fillMaxWidth().toque(0.99f) { dentro = null }.padding(horizontal = 22.dp).height(50.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) { Ic("caret-left", 20.dp, t2); Txt(d.t, 16, 650) } }
            l.forEachIndexed { n, i ->
                if (i === ItemMenu.RISCO) { if (n > 0 && n < l.size - 1 && l[n - 1] !== ItemMenu.RISCO) Traco(22.dp) }
                else Row(Modifier.fillMaxWidth().toque(0.99f) { if (i.sub != null) dentro = i else aqui.launch { e.hide(); Menus.aberto = null; i.faz() } }.padding(horizontal = 22.dp).heightIn(min = 50.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
                    val cor = if (i.perigo) Color(0xFFFF8E80) else Color.White
                    if (i.ic.isNotEmpty()) Ic(i.ic, 21.dp, cor.copy(alpha = 0.9f)); Txt(i.t, 16, 500, cor, Modifier.weight(1f), 2); if (i.marcado) Ic("check", 18.dp); if (i.sub != null) Ic("caret-right", 15.dp, t3)
                }
            }
        }
    }
}

/** Uma folha que sobe de baixo, na cor da página de trás. */
@Composable fun Folha(fecha: () -> Unit, estado: SheetState = rememberModalBottomSheetState(true), c: @Composable ColumnScope.() -> Unit) {
    val x = Tocador.atual?.c ?: ""; val t = if (x.isEmpty()) Cores.tom[Caminho.aba] ?: Tom() else rememberTom(x)
    ModalBottomSheet(fecha, Modifier.statusBarsPadding(), sheetState = estado, containerColor = t.fundo, contentColor = Color.White, scrimColor = Color.Black.copy(alpha = 0.55f), shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp), dragHandle = null, contentWindowInsets = { WindowInsets(0) }) {
        Column(Modifier.background(Brush.verticalGradient(listOf(t.fundo, t.baixo))).navigationBarsPadding().imePadding()) {
            Box(Modifier.fillMaxWidth().height(26.dp), Alignment.Center) { Box(Modifier.size(38.dp, 4.5.dp).background(Color.White.copy(alpha = 0.3f), CircleShape)) }
            c()
        }
    }
}
/** O alto de uma folha com começo e fim: cancelar, o nome e a ação. */
@Composable fun TopoFolha(t: String, nao: String, fecha: () -> Unit, sim: String = "", vale: Boolean = true, faz: () -> Unit = {}) = Row(Modifier.fillMaxWidth().height(46.dp).padding(horizontal = margem), verticalAlignment = Alignment.CenterVertically) {
    Box(Modifier.weight(1f)) { Box(Modifier.height(44.dp).toque(faz = fecha), Alignment.CenterStart) { Txt(nao, 16, cor = t2) } }
    Txt(t, 16.5, 650); Box(Modifier.weight(1f), Alignment.CenterEnd) { if (sim.isNotEmpty()) Box(Modifier.height(44.dp).toque(vale = vale, faz = faz), Alignment.CenterEnd) { Txt(sim, 16, 650, Color.White.copy(alpha = if (vale) 1f else 0.35f)) } }
}

/** Uma pergunta antes de fazer. Com `texto`, a pessoa escreve a resposta. */
object Pergunta {
    class Uma(val t: String, val s: String, val sim: String, val perigo: Boolean, val texto: String?, val faz: (String) -> Unit)
    var aberta by mutableStateOf<Uma?>(null)
    fun faz(t: String, s: String, sim: String, perigo: Boolean = true, f: () -> Unit) { aberta = Uma(t, s, sim, perigo, null) { f() } }
    fun escreve(t: String, sim: String, ja: String = "", f: (String) -> Unit) { aberta = Uma(t, "", sim, false, ja, f) }
}
@Composable fun MostraPergunta() {
    val p = Pergunta.aberta ?: return; var v by remember(p) { mutableStateOf(p.texto ?: "") }; val cor = (Cores.tom[Caminho.aba] ?: Tom()).fundo
    fun sim() { val n = v.trim(); if (p.texto == null || n.isNotEmpty()) { Pergunta.aberta = null; p.faz(n) } }
    AlertDialog({ Pergunta.aberta = null }, containerColor = cor, shape = RoundedCornerShape(22.dp), title = { Txt(p.t, 19, 680, linhas = 4) },
        text = if (p.s.isEmpty() && p.texto == null) null else ({ Column { if (p.s.isNotEmpty()) Txt(p.s, 15, cor = Color.White.copy(alpha = 0.72f), linhas = 10); if (p.texto != null) Campo(v, { v = it }, tr("Name", "Nome"), foca = true, pronto = ::sim) } }),
        confirmButton = { Box(Modifier.height(44.dp).toque(faz = ::sim).padding(horizontal = 12.dp), Alignment.Center) { Txt(p.sim, 15.5, 650, if (p.perigo) Color(0xFFFF8E80) else Color.White) } },
        dismissButton = { Box(Modifier.height(44.dp).toque { Pergunta.aberta = null }.padding(horizontal = 12.dp), Alignment.Center) { Txt(tr("Cancel", "Cancelar"), 15.5, 500, t2) } })
}
