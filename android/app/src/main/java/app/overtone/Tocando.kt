package app.overtone

import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.zIndex
import androidx.compose.foundation.interaction.collectIsDraggedAsState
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

/** Uma barra que engorda quando o dedo encosta. Só avisa o valor no fim, ou o tempo todo com `direto`. */
@Composable fun Barra(v: Double, nome: String, m: Modifier = Modifier, direto: Boolean = false, muda: (Double) -> Unit) {
    var dedo by remember { mutableStateOf<Double?>(null) }; val va by rememberUpdatedState(v); val f by rememberUpdatedState(muda); val h by animateDpAsState(if (dedo == null) 6.dp else 11.dp, spring(stiffness = 500f), label = "barra")
    Box(m.fillMaxWidth().height(26.dp).semantics { contentDescription = nome; progressBarRangeInfo = ProgressBarRangeInfo(v.toFloat().coerceIn(0f, 1f), 0f..1f); setProgress { f(it.toDouble()); true } }.pointerInput(Unit) {
        var ini = 0.0; var anda = 0f
        detectHorizontalDragGestures({ ini = va; anda = 0f; dedo = va }, { dedo?.let { f(it) }; dedo = null }, { dedo = null }) { c, d -> c.consume(); anda += d; val n = (ini + anda / size.width).coerceIn(0.0, 1.0); dedo = n; if (direto) f(n) }
    }.drawBehind { val a = h.toPx(); val y = (size.height - a) / 2; val r = CornerRadius(a / 2); val k = (dedo ?: v).coerceIn(0.0, 1.0).toFloat(); val p = Path().apply { addRoundRect(RoundRect(0f, y, size.width, y + a, r)) }; clipPath(p) { drawRect(Color.White.copy(alpha = 0.26f)); drawRect(Color.White.copy(alpha = if (dedo == null) 0.88f else 1f), Offset(0f, y), Size(size.width * k, a)) } })
}
/** Um arrasto de cima a baixo que só começa onde pode. */
fun Modifier.arrastaAlto(vararg k: Any?, pode: (Offset, Boolean, Float) -> Boolean, anda: (Float) -> Unit, solta: (Float?, Float) -> Unit) = pointerInput(*k) {
    awaitEachGesture {
        val d = awaitFirstDown(requireUnconsumed = false); var y = 0f; var ok = false
        val c = awaitVerticalTouchSlopOrCancellation(d.id) { x, o -> val p = x.position - d.position; if (abs(p.y) > abs(p.x) && pode(d.position, o > 0, size.height.toFloat())) { ok = true; y = o; x.consume() } }
        if (c != null && ok) { val vel = androidx.compose.ui.input.pointer.util.VelocityTracker(); anda(y); val foi = verticalDrag(c.id) { x -> y += x.position.y - x.previousPosition.y; vel.addPosition(x.uptimeMillis, x.position); x.consume(); anda(y) }; solta(if (foi) y else null, vel.calculateVelocity().y) }
    }
}

@Composable fun Tocando() {
    val x = Tocador.atual ?: Musica.sumida(""); val tom = rememberTom(x.c); val d = LocalDensity.current; val aqui = rememberCoroutineScope(); val mao = LocalHapticFeedback.current
    var modo by remember { mutableStateOf(if (Demo.modo in listOf("letra", "fila", "tunel")) Demo.modo.replace("tunel", "fila") else "capa") }; val puxa = remember { Animatable(0f) }; val baixa = remember { Animatable(0f) }; var sobe by remember { mutableStateOf(false) }
    val a by animateColorAsState(tom.alto, tween(500), label = "cor"); val f by animateColorAsState(tom.fundo, tween(500), label = "cor"); val b by animateColorAsState(tom.baixo, tween(500), label = "cor")
    val dp = { v: Int -> with(d) { v.dp.toPx() } }; val passou by remember { derivedStateOf { puxa.value >= dp(190) } }
    // puxar pra baixo, de qualquer lugar, fecha a tela; pra cima, na capa, manda pro PC. Na letra e na fila, o meio é da rolagem
    val arrasta = Modifier.arrastaAlto(modo, pode = { p, desce, H -> sobe = !desce; if (desce) modo == "capa" || p.y < dp(150) || p.y > H - dp(270) else modo == "capa" && Tocador.longe == null && Ligados.pc != null },
        anda = { y -> aqui.launch { if (!sobe) baixa.snapTo(max(0f, y)) else { val era = puxa.value >= dp(190); puxa.snapTo(max(0f, -y)); if (era != passou) mao.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.GestureThresholdActivate) } } },
        solta = { y, v -> if (!sobe && y != null && (y > dp(110) || y > dp(20) && v > dp(700))) Caminho.aberto = false else { val foi = sobe && y != null && passou; aqui.launch { baixa.animateTo(0f, spring(1f, 300f)) }; aqui.launch { puxa.animateTo(0f, spring(1f, 300f)) }; if (foi) Ligados.pc?.let { pc -> vida.launch { Ligados.joga(pc) } } } })
    BoxWithConstraints(Modifier.fillMaxSize().graphicsLayer { translationY = baixa.value; if (baixa.value > 0) { shape = RoundedCornerShape(38.dp); clip = true } }.drawBehind { drawRect(Brush.verticalGradient(listOf(a, f, b))) }.then(if (maxLargura()) Modifier else arrasta)) {
        val W = maxWidth; val H = maxHeight
        if (W > H) Deitado(x) else {
            val alto = minOf(W * 1.3f, H * 0.6f); val vai = min(1f, puxa.value / dp(190))
            if (modo == "capa") {
                AnimatedContent(x.c, Modifier.graphicsLayer { translationY = -puxa.value }, { fadeIn(tween(450)) togetherWith fadeOut(tween(450)) }, label = "capa") { c -> CapaAlta(c, W, alto, 0.64f) }
                Box(Modifier.fillMaxWidth().height(100.dp).background(Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.4f), Color.Transparent))))
                if (puxa.value > 0) Column(Modifier.fillMaxWidth().graphicsLayer { alpha = min(1f, vai * 1.6f); translationY = with(d) { alto.toPx() } - puxa.value + dp(26) }, Arrangement.spacedBy(5.dp), Alignment.CenterHorizontally) { Txt(if (vai >= 1) tr("Let go to play on the PC", "Solte pra tocar no PC") else tr("Pull up to send it to the PC", "Puxe pra mandar pro PC"), 22, 700); Txt(tr("Continues at ${relogio(Relogio.seg)}", "Continua em ${relogio(Relogio.seg)}"), 16, cor = Color.White.copy(alpha = 0.75f)) }
            }
            Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(horizontal = margem + 2.dp).padding(bottom = 14.dp).graphicsLayer { alpha = max(0f, 1 - 1.3f * vai) }) {
                Puxador()
                when (modo) {
                    "capa" -> { Spacer(Modifier.weight(1f)); VersoAgora(x) { modo = "letra" }; Spacer(Modifier.height(16.dp)); Nome(x, true) }
                    "letra" -> { Nome(x, false); VistaLetra(x, Modifier.weight(1f)) }
                    else -> { Nome(x, false); VistaFila(Modifier.weight(1f)) }
                }
                Controles(x, modo) { modo = if (modo == it) "capa" else it }
            }
        }
    }
    if (Caminho.onde) OndeTocar()
}
@Composable private fun maxLargura() = LocalConfiguration.current.let { it.screenWidthDp > it.screenHeightDp }
@Composable fun Puxador() = Box(Modifier.fillMaxWidth().toque(1f, tr("Close", "Fechar")) { Caminho.aberto = false }.padding(top = 6.dp, bottom = 14.dp), Alignment.Center) { Box(Modifier.size(40.dp, 5.dp).background(Color.White.copy(alpha = 0.5f), CircleShape)) }

@Composable private fun rememberLetra(x: Musica): Pair<Letra?, Boolean> { var l by remember(x.id) { mutableStateOf<Pair<Letra?, Boolean>>(null to false) }; LaunchedEffect(x.id) { l = Acervo.letra(x) to true }; return l }
/** O segundo de agora, conferido muitas vezes por segundo: a letra não pode chegar atrasada. */
@Composable private fun rememberSegundo(): State<Double> { val s = remember { mutableDoubleStateOf(Relogio.seg) }; LaunchedEffect(Unit) { while (true) { s.doubleValue = if (Casa.demo || Tocador.longe != null) Relogio.seg else Tocador.segundo; delay(66) } }; return s }
/** O verso que está sendo cantado, uma linha só. Tocar nele abre a letra. */
@Composable private fun VersoAgora(x: Musica, abre: () -> Unit) { val l = rememberLetra(x).first; val s = rememberSegundo(); val v by remember(l) { derivedStateOf { if (l?.temTempo == true) l.versos.lastOrNull { it.em <= s.value + 0.15 }?.t ?: "" else "" } }
    AnimatedContent(v, Modifier.fillMaxWidth().height(24.dp).then(if (v.isEmpty()) Modifier else Modifier.toque(0.99f, faz = abre)), { fadeIn(tween(300)) togetherWith fadeOut(tween(300)) }, label = "verso") { Txt(it, 16, 600, Color.White.copy(alpha = 0.92f), Modifier.fillMaxWidth()) } }

/** De lado a tela é só da música: as barras do sistema saem e voltam com um arrasto da beirada. */
@Composable private fun SemBarras() { val v = LocalView.current; DisposableEffect(v) {
    val j = generateSequence(v.context) { (it as? android.content.ContextWrapper)?.baseContext }.filterIsInstance<android.app.Activity>().firstOrNull()?.window
    val c = j?.let { androidx.core.view.WindowCompat.getInsetsController(it, v) }; val t = androidx.core.view.WindowInsetsCompat.Type.systemBars()
    c?.systemBarsBehavior = androidx.core.view.WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE; c?.hide(t); onDispose { c?.show(t) } } }
/** O celular de lado: a capa inteira na altura da tela e a letra grande. */
@Composable private fun Deitado(x: Musica) = Row(Modifier.fillMaxSize()) {
    SemBarras()
    val d = max(1.0, Relogio.dur)
    AnimatedContent(x.c, Modifier.fillMaxHeight().aspectRatio(1f).pointerInput(x.id) { detectTapGestures(onDoubleTap = { Acervo.favorita(x) }) }, { fadeIn(tween(450)) togetherWith fadeOut(tween(450)) }, label = "capa") { CapaCheia(it, Modifier.fillMaxSize(), 1080) }
    Column(Modifier.weight(1f).padding(start = 34.dp, end = 24.dp, top = 12.dp, bottom = 12.dp)) {
        VistaLetra(x, Modifier.weight(1f), true)
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) { BotaoIc(if (Tocador.anda) "pause-fill" else "play-fill", if (Tocador.anda) tr("Pause", "Pausar") else tr("Play", "Tocar"), 28.dp) { Tocador.alterna() }; Barra(Relogio.seg / d, tr("Position", "Posição"), Modifier.weight(1f)) { Tocador.busca(it * d) }; Txt("-" + relogio(d - Relogio.seg), 13.5, 500, Color.White.copy(alpha = 0.7f)); BotaoIc("skip-forward-fill", tr("Next", "Próxima"), 24.dp) { Tocador.proxima() } }
    }
}

@Composable private fun Nome(x: Musica, grande: Boolean) {
    val a = Acervo; val fav = x.id in a.favoritas; val vale = x.t.isNotEmpty()
    val menu = { Menus.abre(buildList {
        val de = Tocador.de; val r = if (Tocador.longe != null || de.isEmpty()) null else a.mixes.firstOrNull { it.t == de }?.let { Rota("mix", it.k) } ?: a.playlists.firstOrNull { it.n == de }?.let { Rota("lista", it.id) } ?: if (de == tr("Favorite songs", "Favoritas")) Rota("favoritas") else null
        if (r != null) add(ItemMenu("playlist", tr("Go to $de", "Ir pra $de")) { Caminho.vai(r.o, r.q) }); a.album(x)?.let { o -> add(ItemMenu("disc", tr("Go to ${o.t}", "Ir pra ${o.t}")) { Caminho.vai("album", o.k) }) }
        for (n in x.ps) if (n in a.porArtista) add(ItemMenu("microphone-stage", tr("Go to $n", "Ir pra $n")) { Caminho.vai("artista", n) })
    }.ifEmpty { menuMusica(x, noPlayer = true) }, x.t, x.a, x.c) }
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        if (!grande) Capa(x.c, 66.dp, 8.dp, Modifier.padding(end = 8.dp))
        Column(Modifier.weight(1f).toque(0.985f, vale = vale, faz = menu), Arrangement.spacedBy(if (grande) 2.dp else 1.dp)) { Txt(x.t.ifEmpty { " " }, if (grande) 23 else 18, 650); Txt(x.a, if (grande) 17 else 15.5, cor = Color.White.copy(alpha = 0.66f)) }
        if (!x.deAmigo) BotaoIc(if (fav) "heart-fill" else "heart", if (fav) tr("Remove from favorites", "Tirar das favoritas") else tr("Favorite", "Favoritar"), 26.dp, vale = vale) { a.favorita(x) }
        Box(Modifier.size(40.dp, 44.dp).toque(nome = tr("More", "Mais"), vale = vale) { Menus.abre(menuMusica(x, noPlayer = true), x.t, x.a, x.c) }, Alignment.CenterEnd) { Ic("dots-three", 26.dp) }
    }
}
@Composable private fun Controles(x: Musica, modo: String, muda: (String) -> Unit) = Column {
    val t = Tocador; val d = max(1.0, Relogio.dur); val mao = LocalHapticFeedback.current; val cor = Color.White.copy(alpha = 0.6f)
    Barra(Relogio.seg / d, tr("Position", "Posição"), Modifier.padding(top = 12.dp)) { t.busca(it * d) }
    Row(Modifier.fillMaxWidth().height(26.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) { Txt(relogio(Relogio.seg), 12.5, 500, cor, Modifier.width(64.dp)); if (x.at) Txt("Dolby Atmos", 11.5, 600, Color.White.copy(alpha = 0.75f)) else Selo(false, x.bi, 10.5.dp, cor = Color.White.copy(alpha = 0.85f)); Box(Modifier.width(64.dp), Alignment.CenterEnd) { Txt("-" + relogio(d - Relogio.seg), 12.5, 500, cor) } }
    Row(Modifier.fillMaxWidth().padding(vertical = 10.dp), Arrangement.SpaceEvenly, Alignment.CenterVertically) {
        BotaoIc("skip-back-fill", tr("Back", "Voltar"), 36.dp, 72.dp) { t.volta() }
        Box(Modifier.size(84.dp, 80.dp).toque(0.85f, if (t.anda) tr("Pause", "Pausar") else tr("Play", "Tocar")) { t.alterna(); mao.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.ContextClick) }, Alignment.Center) { if (t.esperando && t.longe == null) Girando(lado = 40.dp, cor = Color.White) else Ic(if (t.anda) "pause-fill" else "play-fill", 58.dp) }
        BotaoIc("skip-forward-fill", tr("Next", "Próxima"), 36.dp, 72.dp) { t.proxima() }
    }
    Row(Modifier.fillMaxWidth().padding(top = 8.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
        BotaoPe("quotes", tr("Lyrics", "Letra"), modo == "letra") { muda("letra") }
        val l = t.longe; val c = Color.White.copy(alpha = if (l == null) 0.78f else 1f)
        Row(Modifier.weight(1f, false).height(44.dp).toque(nome = tr("Where to play", "Onde tocar")) { Caminho.onde = true }.padding(horizontal = 10.dp), Arrangement.spacedBy(7.dp), Alignment.CenterVertically) { Ic(if (l == null) (if (Foco.fone) "headphones" else "devices") else l.icone, 24.dp, c); if (l != null) Txt(tr("Playing on ${l.titulo}", "Tocando em ${l.titulo}"), 13, 550, c) else if (Foco.fone && Foco.saida.isNotEmpty()) Txt(Foco.saida, 13, 500, c) }
        Box { BotaoPe("queue", tr("Queue", "Fila"), modo == "fila") { muda("fila") }; if (modo != "fila" && (t.misturado || t.repetindo > 0)) Box(Modifier.align(Alignment.TopEnd).offset(5.dp, (-3).dp).background(Color(0xFF5A5A60), CircleShape).padding(4.dp)) { Ic(if (t.repetindo == 2) "repeat-once" else if (t.repetindo == 1) "repeat" else "shuffle", 11.dp) } }
    }
}
@Composable fun BotaoPe(ic: String, nome: String, on: Boolean, faz: () -> Unit) = Box(Modifier.size(42.dp).toque(nome = nome, faz = faz).background(if (on) Color.White.copy(alpha = 0.82f) else Color.Transparent, CircleShape).semantics { selected = on }, Alignment.Center) { Ic(ic, 24.dp, if (on) Color.Black.copy(alpha = 0.75f) else Color.White.copy(alpha = 0.75f)) }

@Composable private fun VistaFila(m: Modifier) = Column(m) {
    val t = Tocador; val n0 = t.lugar + 1; val l = remember(t.mostra, n0) { t.mostra.drop(n0) }; val j = Amigos.junto
    if (j != null) Row(Modifier.padding(vertical = 14.dp).fillMaxWidth().height(50.dp).background(Color.White.copy(alpha = 0.09f), RoundedCornerShape(12.dp)).padding(horizontal = 14.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Ic("headphones", 20.dp); Txt(tr("Listening with ${Amigos.chama(j)}", "Ouvindo com ${Amigos.chama(j)}"), 15, 550, m = Modifier.weight(1f)); Pilula(tr("Leave", "Sair")) { Amigos.sai() } }
    else Row(Modifier.padding(vertical = 14.dp), Arrangement.spacedBy(10.dp)) {
        Opcao("shuffle", tr("Shuffle", "Misturar"), t.misturado) { t.alternaMistura() }; Opcao(if (t.repetindo == 2) "repeat-once" else "repeat", tr("Repeat", "Repetir"), t.repetindo > 0) { t.poeRepete((t.repetindo + 1) % 3) }
        Opcao("infinity", tr("Similar", "Parecidas"), t.infinito) { t.infinito = !t.infinito; Recado.diz(if (t.infinito) tr("When the queue ends, similar songs go on", "Quando a fila acaba, seguem músicas parecidas") else tr("Stops when the queue ends", "Para quando a fila acaba")) }; Opcao("intersect", tr("Blend", "Emendar"), t.transicao) { t.transicao = !t.transicao; Recado.diz(if (t.transicao) tr("Songs blend into each other", "Uma música entra na outra") else tr("Songs play one after the other", "Uma música depois da outra")) }
    }
    Txt(tr("Continue playing", "A seguir"), 20, 700); if (t.tunel) Txt(tr("No signal. Going on with the ones on this phone.", "Sem sinal. Seguindo com as que estão no celular."), 14.5, 500, Color.White.copy(alpha = 0.78f), linhas = 2) else if (t.de.isNotEmpty() && t.longe == null) Txt(tr("From ${t.de}", "De ${t.de}"), 13, cor = Color.White.copy(alpha = 0.6f)); Spacer(Modifier.height(6.dp))
    if (l.isEmpty()) Box(Modifier.fillMaxSize(), Alignment.Center) { Txt(tr("Nothing next", "Nada a seguir"), 16, cor = Color.White.copy(alpha = 0.6f)) } else {
        val e = rememberLazyListState(); val tam by rememberUpdatedState(l.size); val ini by rememberUpdatedState(n0); val a = remember { Arruma(e, { 0 }, { tam }) { de, pra -> t.move(ini + de, ini + pra) } }
        LazyColumn(Modifier.fillMaxSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(Brush.verticalGradient(0.9f to Color.Black, 1f to Color.Transparent), blendMode = BlendMode.DstIn) }, e, PaddingValues(bottom = 24.dp)) {
            // a mesma música pode estar duas vezes na fila: a chave é ela e quantas vezes já veio
            val vez = HashMap<String, Int>(); val ks = l.map { x -> val k = vez[x.id] ?: 0; vez[x.id] = k + 1; x.id + k }
            items(l.size, { ks[it] }) { i -> val x = l[i]; val aqui = Baixados.aqui(x.id); val some = t.tunel && !aqui
                Row(Modifier.zIndex(if (a.quem == i) 1f else 0f).graphicsLayer { translationY = if (a.quem == i) a.anda else 0f }.fillMaxWidth().height(58.dp), verticalAlignment = Alignment.CenterVertically) {
                    Row(Modifier.weight(1f).toque(0.985f, vale = !some, segura = { Menus.abre((if (j == null) listOf(ItemMenu("minus-circle", tr("Remove from queue", "Tirar da fila"), true) { t.tira(n0 + i) }, ItemMenu.RISCO) else emptyList()) + menuMusica(x), x.t, x.a, x.c) }) { t.vai(n0 + i) }.alpha(if (some) 0.38f else 1f), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Capa(x.c, 48.dp, 7.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) { Txt(x.t, 15.5, 550); Txt(if (some) tr("Comes back with the signal", "Volta quando tiver sinal") else x.a, 13, cor = Color.White.copy(alpha = 0.6f)) }; if (t.tunel && aqui) Ic("arrow-line-down", 16.dp, Color.White.copy(alpha = 0.7f)) }
                    if (j == null) Box(Modifier.pegador(a, i).size(42.dp, 48.dp), Alignment.CenterEnd) { Ic("list", 19.dp, t3) }
                }
            }
        }
    }
}
@Composable private fun RowScope.Opcao(ic: String, t: String, on: Boolean, faz: () -> Unit) = Column(Modifier.weight(1f).height(50.dp).toque(faz = faz).background(Color.White.copy(alpha = if (on) 0.3f else 0.09f), RoundedCornerShape(12.dp)).semantics { selected = on }, Arrangement.spacedBy(3.dp, Alignment.CenterVertically), Alignment.CenterHorizontally) { val c = Color.White.copy(alpha = if (on) 1f else 0.62f); Ic(ic, 19.dp, c); Txt(t, 11, 550, c) }

@Composable private fun VistaLetra(x: Musica, m: Modifier, deitado: Boolean = false) = Box(m.fillMaxWidth()) {
    val (l, buscou) = rememberLetra(x); var pron by rememberEscolha("pronuncia", "")
    if (l != null && l.versos.isNotEmpty()) Corre(l, pron == "1", deitado) else if (buscou && deitado) Column(Modifier.align(Alignment.CenterStart), Arrangement.spacedBy(6.dp)) { Txt(x.t, 34, 700, linhas = 3); Txt(x.a, 20, cor = Color.White.copy(alpha = 0.7f)) } else if (buscou) Txt(tr("No lyrics for this one", "Sem letra pra essa"), 18, 500, Color.White.copy(alpha = 0.6f), Modifier.align(Alignment.Center)) else Girando(Modifier.align(Alignment.Center), cor = Color.White)
    if (l?.pronuncia == true) Box(Modifier.align(Alignment.BottomEnd).padding(bottom = 10.dp).size(40.dp).toque(nome = tr("Pronunciation", "Pronúncia")) { pron = if (pron == "1") "" else "1" }.background(Color.White.copy(alpha = if (pron == "1") 0.85f else 0.18f), CircleShape), Alignment.Center) { Text("あ", color = if (pron == "1") Color.Black else Color.White, fontSize = 17.sp) }
}
@Composable private fun Corre(l: Letra, pron: Boolean, deitado: Boolean) = BoxWithConstraints(Modifier.fillMaxSize()) {
    val s = rememberSegundo(); val n by remember(l) { derivedStateOf { if (l.temTempo) l.versos.indexOfLast { it.em <= s.value + 0.15 } else -1 } }; val e = rememberLazyListState(max(0, n), 0); var solto by remember { mutableStateOf(false) }; val alvo = with(LocalDensity.current) { (maxHeight * 0.3f).roundToPx() }; val topo = maxHeight * 0.3f
    val mexe by e.interactionSource.collectIsDraggedAsState(); LaunchedEffect(mexe) { if (mexe) solto = true else if (solto) { delay(3500); solto = false } }
    LaunchedEffect(n, solto) { if (n >= 0 && !solto) { val v = e.layoutInfo.visibleItemsInfo.firstOrNull { it.index == n + 1 }; if (v != null) e.animateScrollBy((v.offset - alvo).toFloat(), spring(1f, 90f)) else e.scrollToItem(n + 1, -alvo) } }
    // de lado os versos só vão apagando com a distância: sem camada à parte nem desfoque, que ali pesavam demais
    LazyColumn(if (deitado) Modifier.fillMaxSize() else Modifier.fillMaxSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(Brush.verticalGradient(0f to Color.Transparent, 0.09f to Color.Black, 0.84f to Color.Black, 1f to Color.Transparent), blendMode = BlendMode.DstIn) }, e, verticalArrangement = Arrangement.spacedBy(24.dp)) {
        item { Spacer(Modifier.height(if (l.temTempo) topo * 0.5f else 20.dp)) }
        items(l.versos.size) { i -> val v = l.versos[i]; val on = i == n; val longe = if (l.temTempo) abs(i - n) else 0; val c by animateFloatAsState(if (on) 1f else 0.96f, tween(350), label = "verso"); val b by animateFloatAsState(if (on || solto || longe == 0) 0f else min(5f, 0.8f + longe * 0.9f), tween(350), label = "verso")
            Column(Modifier.fillMaxWidth().graphicsLayer { scaleX = c; scaleY = c; transformOrigin = TransformOrigin(0f, 0.5f) }.then(if (b > 0.05f && !deitado) Modifier.blur(b.dp, BlurredEdgeTreatment.Unbounded) else Modifier).then(if (l.temTempo) Modifier.pointerInput(v) { detectTapGestures { solto = false; Tocador.busca(v.em) } } else Modifier), Arrangement.spacedBy(3.dp)) {
                val st = estilo(29, 700).copy(lineHeight = 35.sp)
                // palavra por palavra, quando a letra diz o tempo de cada uma
                if (on && v.palavras.isNotEmpty()) Text(buildAnnotatedString { for ((q, t) in v.palavras) withStyle(SpanStyle(Color.White.copy(alpha = if (s.value + 0.1 >= q) 1f else 0.42f))) { append(t) } }, style = st)
                else Text(v.t.ifEmpty { "♪" }, style = st, color = Color.White.copy(alpha = if (on || longe == 0) 1f else if (deitado && !solto) max(0.1f, 0.56f - 0.16f * longe) else 0.42f))
                if (pron && v.pronuncia.isNotEmpty()) Txt(v.pronuncia, 17, 500, Color.White.copy(alpha = if (on) 0.75f else 0.36f), linhas = 4)
            } }
        item { Spacer(Modifier.height(180.dp)) }
    }
}

/** Este celular, o PC, e o que mais o Android achar. */
@Composable fun OndeTocar() { val t = Tocador; val fecha = { Caminho.onde = false }
    Folha(fecha) { Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(top = 4.dp, bottom = 20.dp), Arrangement.spacedBy(6.dp)) {
        val on = Color.White; Txt(tr("Where to play", "Onde tocar"), 20, 650, m = Modifier.padding(bottom = 8.dp)); val d = t.longe
        @Composable fun linha(i: String, n: String, s: String, ja: Boolean, seta: Boolean = false, faz: () -> Unit) = Row(Modifier.fillMaxWidth().toque(0.98f, faz = faz).padding(vertical = 8.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Box(Modifier.size(46.dp).background(if (ja) on else chapa, CircleShape), Alignment.Center) { Ic(i, 22.dp, if (ja) Color.Black else on) }; Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) { Txt(n, 17, if (ja) 650 else 550); Txt(s, 13.5, cor = t2) }; if (ja && t.anda) Pulso(true); if (seta) Ic("caret-right", 13.dp, t3) }
        linha("device-mobile", tr("This phone", "Este celular"), if (d == null) (if (Foco.fone) Foco.saida else if (t.tocando) tr("Playing now", "Tocando agora") else tr("Paused", "Pausado")) else tr("Available", "Disponível"), d == null) { if (d != null) { vida.launch { Ligados.trazPraCa(d) }; fecha() } }
        for (o in Ligados.outros.filter { it.vivo || it.id in Acervo.porId }) { val ja = o.ap == d?.ap; val x = Acervo.porId[o.id]?.t ?: ""
            linha(o.icone, o.titulo, if (ja) (if (o.toca) tr("Playing now", "Tocando agora") else tr("Paused", "Pausado")) else if (o.vivo) o.saida.ifEmpty { tr("Available", "Disponível") } else tr("Continue here: $x", "Continuar aqui: $x"), ja) { if (!ja) { vida.launch { if (o.vivo) Ligados.leva(o) else Ligados.trazPraCa(o) }; fecha() } } }
        if (d != null) Row(Modifier.padding(vertical = 8.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Ic("speaker-none", 18.dp, t2); Barra(d.vol, tr("Volume on ${d.titulo}", "Volume no ${d.titulo}"), Modifier.weight(1f), true) { t.volumeLonge(it, d) }; Ic("speaker-high", 18.dp, t2) }
        if (Ligados.outros.isEmpty() && Casa.servidor) Txt(tr("Open Overtone on your PC and it shows up here.", "Abra o Overtone no PC pra ele aparecer aqui."), 14, cor = t2, linhas = 2, m = Modifier.padding(vertical = 6.dp))
        linha("speaker-high", tr("Speakers and headphones", "Caixas e fones"), tr("Bluetooth and other outputs", "Bluetooth e outras saídas"), false, true) { fecha(); saidas() }
    } } }
/** O seletor de saída do próprio Android, ou os ajustes de Bluetooth em quem não tem. */
private fun saidas() {
    if (android.os.Build.VERSION.SDK_INT >= 34 && runCatching { android.media.MediaRouter2.getInstance(ctx).showSystemOutputSwitcher() }.getOrDefault(false)) return
    val i = if (android.os.Build.VERSION.SDK_INT in 29..30) android.content.Intent("com.android.settings.panel.action.MEDIA_OUTPUT").putExtra("com.android.settings.panel.extra.PACKAGE_NAME", ctx.packageName) else null
    for (x in listOfNotNull(i, android.content.Intent(android.provider.Settings.ACTION_BLUETOOTH_SETTINGS))) if (runCatching { ctx.startActivity(x.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)) }.isSuccess) return
}
