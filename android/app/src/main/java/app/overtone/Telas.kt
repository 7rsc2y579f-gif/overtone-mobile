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

// Início, Novo, Rádio, Biblioteca e Busca: as cinco abas.

/** Os álbuns pelo dia em que chegaram na pasta. */
fun novidades(n: Int) = Acervo.albuns.sortedWith(compareByDescending<Album> { it.d }.thenBy { it.t }).take(n)
/** Os álbuns do que tocou há pouco, sem repetir. */
fun albunsDeAgora(n: Int) = Acervo.m(Acervo.recentes).distinctBy { it.k }.mapNotNull { Acervo.album(it) }.take(n)
fun musicasDe(a: Artista) = Acervo.m(a.l).sortedWith(compareByDescending<Musica> { Acervo.vezes[it.id] ?: 0 }.thenByDescending { it.y })
fun generosFortes(n: Int) = Acervo.generos.filter { it.k != "outros" }.sortedByDescending { g -> g.l.sumOf { Acervo.vezes[it] ?: 0 } }.take(n)
fun albunsEm(g: Grupo, n: Int): List<Album> { val c = HashMap<String, Int>(); for (x in Acervo.m(g.l)) if (x.k.isNotEmpty()) c[x.k] = (c[x.k] ?: 0) + 1 + (Acervo.vezes[x.id] ?: 0); return c.entries.sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenBy { it.key }).take(n).mapNotNull { Acervo.porAlbum[it.key] } }
/** O mix que combina com a hora, e como chamar. */
fun daHora(): Pair<String, Grupo>? {
    val h = java.time.LocalTime.now().hour
    val (k, t) = if (h < 5) "noite" to tr("For the small hours", "Pra madrugada") else if (h < 12) "estrada" to tr("To start the day", "Pra começar o dia") else if (h < 18) "foco" to tr("For this afternoon", "Pra essa tarde") else "calma" to tr("For tonight", "Pra essa noite")
    return Acervo.mixes.firstOrNull { it.k == "c-$k" }?.let { t to it }
}

/** O que aparece enquanto a biblioteca não chegou. */
@Composable fun Espera() {
    val aqui = rememberCoroutineScope()
    when (Acervo.estado) {
        Acervo.Estado.FALHOU -> Column(Modifier.fillMaxWidth().padding(top = 60.dp), horizontalAlignment = Alignment.CenterHorizontally) { Vazio("wifi-high", tr("I couldn't open your library", "Não consegui abrir sua biblioteca"), Acervo.porque); Pilula(tr("Try again", "Tentar de novo"), true) { aqui.launch { Acervo.abre() } }; Box(Modifier.padding(top = 10.dp).height(44.dp).toque { Caminho.vai("ajustes") }.padding(horizontal = 16.dp), Alignment.Center) { Txt(tr("Settings", "Ajustes"), 16, cor = t2) } }
        Acervo.Estado.PRONTO -> Vazio("music-notes-simple", tr("Your music folder is empty", "Sua pasta de músicas está vazia"), m = Modifier.padding(top = 60.dp))
        else -> Column(Modifier.fillMaxWidth().padding(top = 200.dp), Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally) { Girando(); Txt(tr("Opening your library", "Abrindo sua biblioteca"), 15, cor = t2) }
    }
}
/** Uma aba: a lista ocupa tudo e puxar pra baixo confere se chegou algo. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable private fun Puxa(m: Modifier = Modifier, c: @Composable BoxScope.() -> Unit) { val aqui = rememberCoroutineScope(); var indo by remember { mutableStateOf(false) }; androidx.compose.material3.pulltorefresh.PullToRefreshBox(indo, { aqui.launch { indo = true; Acervo.abre(); delay(300); indo = false } }, m, content = c) }
@Composable fun rememberAlto() = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()

@Composable fun Inicio() {
    val a = Acervo; val x = Tocador.atual ?: a.recentes.firstOrNull()?.let { a.porId[it] } ?: a.musicas.firstOrNull(); val alto = rememberAlto(); val larga = LocalConfiguration.current.screenWidthDp.dp
    Box(Modifier.fillMaxSize().naCor(x?.c ?: "")) {
        Puxa(Modifier.fillMaxSize()) {
            if (a.musicas.isEmpty() || x == null) LazyColumn(Modifier.fillMaxSize()) { item { Box(Modifier.padding(top = alto)) { Espera() } } } else {
                val rec = remember(a.recentes, x) { a.m(a.recentes).filter { it.id != x.id }.take(20) }; val hora = remember(a.mixes) { daHora() }; val al = remember(a.recentes, a.albuns) { albunsDeAgora(16) }; val fortes = remember(a.generos, a.vezes) { generosFortes(4).map { it to albunsEm(it, 14) } }
                LazyColumn(Modifier.fillMaxSize(), rememberLazyListState(), PaddingValues(bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
                    item("abre") { Abre(x, larga) }
                    val m = Livros.l.firstOrNull(); if (!Livros.ligado && m != null && m.ouvidas > 0 && m.feito < 1) item("livro") { SegueLivro(m) }
                    if (rec.isNotEmpty()) { item { Cabeca(tr("Recently played", "Tocadas há pouco"), r = Rota("recentes")) }; item { Cartoes(rec, tr("Recently played", "Tocadas há pouco")) } }
                    if (hora != null) { item { Cabeca(hora.first, Modifier.padding(top = 14.dp), Rota("mix", hora.second.k)) }; item { Cartoes(remember(hora) { a.m(hora.second.l).take(20) }, hora.second.t) } }
                    item { Cabeca(tr("Top picks for you", "Escolhas pra você"), Modifier.padding(top = 14.dp)) }
                    item { Fita { if (a.favoritas.isNotEmpty()) item { CartaoCoracao() }; items(a.mixes.filter { it.tipo != "clima" }, { it.k }) { CartaoMix(it) } } }
                    if (al.isNotEmpty()) { item { Cabeca(tr("Back to these albums", "Voltar pra esses álbuns"), Modifier.padding(top = 14.dp)) }; item { Fita { items(al, { it.k }) { CartaoAlbum(it) } } } }
                    val cl = a.mixes.filter { it.tipo == "clima" }; if (cl.isNotEmpty()) { item { Cabeca(tr("For every moment", "Pra cada hora"), Modifier.padding(top = 14.dp)) }; item { Fita { items(cl, { it.k }) { o -> Duotom(o.c, o.t, o.cor, Modifier.width(168.dp), 104.dp, 18.0) { Caminho.vai("mix", o.k) } } } } }
                    for ((g, l) in fortes) if (l.isNotEmpty()) { item("g" + g.k) { Cabeca(tr("More ${g.t}", "Mais ${g.t}"), Modifier.padding(top = 14.dp), Rota("genero", g.k)) }; item("gl" + g.k) { Fita { items(l, { it.k }) { CartaoAlbum(it) } } } }
                    val ar = a.maisOuvidos.mapNotNull { a.porArtista[it] }; if (ar.isNotEmpty()) { item { Cabeca(tr("Your artists", "Seus artistas"), Modifier.padding(top = 14.dp), Rota("artistas")) }; item { Fita(16.dp) { items(ar, { it.n }) { o -> Cartao(o.c, o.n, "", 104.dp, true) { Caminho.vai("artista", o.n) } } } } }
                }
            }
        }
        Box(Modifier.align(Alignment.TopEnd).padding(top = alto, end = margem - 6.dp).size(44.dp).toque(nome = tr("Settings", "Ajustes")) { Caminho.vai("ajustes") }, Alignment.Center) { Rosto(32.dp); if (Atualiza.passo == Atualiza.Passo.TEM || Atualiza.passo == Atualiza.Passo.PRONTA) Box(Modifier.align(Alignment.TopEnd).padding(5.dp).size(11.dp).background(Color(0xFF46B866), androidx.compose.foundation.shape.CircleShape).border(1.5.dp, Color.Black.copy(alpha = 0.55f), androidx.compose.foundation.shape.CircleShape)) }
    }
}
@Composable private fun Cartoes(l: List<Musica>, de: String) = Fita { items(l.size, { l[it].id + it }) { i -> val x = l[i]; Cartao(x.c, x.t, x.a, segura = { Menus.abre(menuMusica(x), x.t, x.a, x.c) }) { Tocador.toca(l, i, de) } } }
/** O alto do Início: a capa de borda a borda e o que está tocando, ou o que tocou por último. */
@Composable private fun Abre(x: Musica, larga: Dp) {
    val minha = Tocador.atual == x; val anda = minha && Tocador.anda
    Box(Modifier.size(larga, larga * 0.98f)) {
        CapaAlta(x.c, larga, larga * 0.98f, 0.55f); Box(Modifier.fillMaxWidth().height(120.dp).background(Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.42f), Color.Transparent))))
        Row(Modifier.align(Alignment.BottomStart).fillMaxWidth().padding(horizontal = margem).padding(bottom = 14.dp), Arrangement.spacedBy(14.dp), Alignment.Bottom) {
            val s = Shadow(Color.Black.copy(alpha = 0.35f), Offset.Zero, 20f)
            Column(Modifier.weight(1f).toque(0.985f) { if (minha) Caminho.aberto = true else Caminho.vai("artista", x.p) }, Arrangement.spacedBy(4.dp)) { Text(x.a, style = estilo(27, 700).copy(letterSpacing = (-0.6).sp, shadow = s, lineHeight = 31.sp), maxLines = 2, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis); Text(x.t, style = estilo(15.5, cor = Color.White.copy(alpha = 0.8f)).copy(shadow = s), maxLines = 1, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis) }
            Box(Modifier.size(52.dp).toque(nome = if (anda) tr("Pause", "Pausar") else tr("Play", "Tocar")) { if (minha) Tocador.alterna() else { val l = Acervo.m(Acervo.recentes); Tocador.toca(l.ifEmpty { listOf(x) }, 0, tr("Recently played", "Tocadas há pouco")) } }.background(Color.White, CircleShape), Alignment.Center) { Ic(if (anda) "pause-fill" else "play-fill", 21.dp, Color.Black.copy(alpha = 0.88f)) }
        }
    }
}
@Composable private fun Quadro(t: String, s: String, m: Modifier) = Column(m.padding(12.dp), Arrangement.spacedBy(2.dp)) { Txt(t, 15.5, 650); Txt(s, 12.5, cor = Color.White.copy(alpha = 0.75f)) }
@Composable private fun CartaoCoracao() = Box(Modifier.size(156.dp, 196.dp).toque(0.97f) { Caminho.vai("favoritas") }.clip(RoundedCornerShape(12.dp)).background(degradeCoracao)) { Ic("heart-fill", 50.dp, Color.White.copy(alpha = 0.92f), Modifier.align(Alignment.Center).offset(y = (-18).dp)); Quadro(tr("Favorite songs", "Favoritas"), quanto(Acervo.m(Acervo.ordemFav)), Modifier.align(Alignment.BottomStart)) }
@Composable private fun CartaoMix(o: Grupo) { val fim = hex(o.cor.lastOrNull() ?: "#30343b")
    Box(Modifier.size(156.dp, 196.dp).toque(0.97f, segura = { Menus.abre(menuLista(Acervo.m(o.l), o.t, "mx:" + o.k), o.t, o.s, o.c) }) { Caminho.vai("mix", o.k) }.clip(RoundedCornerShape(12.dp))) { CapaCheia(o.c, Modifier.fillMaxSize()); Box(Modifier.fillMaxSize().background(Brush.verticalGradient(0.4f to fim.copy(alpha = 0f), 0.8f to fim.copy(alpha = 0.9f), 1f to fim))); Quadro(o.t, o.s, Modifier.align(Alignment.BottomStart)) } }

@Composable fun Novo() {
    val a = Acervo; val l = remember(a.albuns) { novidades(24) }
    Box(Modifier.fillMaxSize().naCor(l.firstOrNull()?.c ?: "").statusBarsPadding()) { Puxa(Modifier.fillMaxSize()) {
        LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            item { Titulo(tr("New", "Novo")) { BotaoIc("shopping-bag", tr("Buy later", "Comprar depois"), 25.dp) { Caminho.vai("comprar") } } }
            if (a.musicas.isEmpty()) item { Espera() } else {
                item { Quadros(l.take(9)) }
                if (l.size > 9) item { Largo("", tr("See everything that arrived", "Ver tudo que chegou"), Modifier.padding(horizontal = margem)) { Caminho.vai("adicionadas") } }
                a.mixes.firstOrNull { it.k == "nunca" }?.let { n -> item { Cabeca(tr("Never played", "Nunca tocaram"), Modifier.padding(top = 14.dp), Rota("mix", "nunca")) }; item { Colunas(remember(n) { a.m(n.l) }, n.t) } }
                if (a.epocas.isNotEmpty()) { item { Cabeca(tr("By decade", "Por época"), Modifier.padding(top = 14.dp)) }; item { Fita { items(a.epocas, { it.k }) { o -> Duotom(o.c, o.t, o.cor, Modifier.width(150.dp), 104.dp, 20.0) { Caminho.vai("epoca", o.k) } } } } }
            }
        }
    } }
}
/** O que chegou, num mosaico de capas: a mais nova grande, as outras em volta. */
@Composable private fun Quadros(l: List<Album>) = BoxWithConstraints(Modifier.padding(horizontal = margem).fillMaxWidth()) {
    val v = 8.dp; val p = (maxWidth - v * 2) / 3; val g = p * 2 + v
    Box(Modifier.fillMaxWidth().height(if (l.size > 6) p * 4 + v * 3 else if (l.size > 3) p * 3 + v * 2 else g)) { l.forEachIndexed { i, o ->
        val x = if (i == 0) 0.dp else if (i < 3) g + v else (p + v) * (i % 3); val y = if (i == 0) 0.dp else if (i < 3) (p + v) * (i - 1) else g + v + (p + v) * (i / 3 - 1); val r = if (i == 0) 14.dp else 10.dp
        Box(Modifier.offset(x, y).size(if (i == 0) g else p).toque(0.97f, "${o.t}, ${o.a}", { Menus.abre(menuLista(Acervo.m(o.l), o.t, "al:" + o.k), o.t, o.a, o.c) }) { Caminho.vai("album", o.k) }) {
            Capa(o.c, if (i == 0) g else p, r, grande = i == 0)
            if (i == 0) Box(Modifier.fillMaxSize().clip(RoundedCornerShape(r)).background(Brush.verticalGradient(0.5f to Color.Transparent, 1f to Color.Black.copy(alpha = 0.7f))), Alignment.BottomStart) { Column(Modifier.padding(13.dp), Arrangement.spacedBy(1.dp)) { Txt(o.t, 18, 650); Txt(o.a, 13.5, cor = Color.White.copy(alpha = 0.8f)) } }
        }
    } }
}
/** Músicas em colunas de quatro, deslizando pro lado. */
@Composable fun Colunas(l: List<Musica>, de: String) { val larga = LocalConfiguration.current.screenWidthDp.dp - margem * 2 - 24.dp
    Fita(16.dp) { items((min(l.size, 24) + 3) / 4) { k -> Column(Modifier.width(larga)) { for (i in k * 4 until min(min(l.size, 24), k * 4 + 4)) { if (i > k * 4) Traco(); Linha(l[i]) { Tocador.toca(l, i, de) } } } } } }

// ---- o rádio
/** Em que ponto do dial a pessoa parou. */
object Sintonia {
    class Ponto(val k: String, val t: String, val l: List<Musica>, val x: Musica)
    var pontos by mutableStateOf(listOf<Ponto>()); private set
    var n by mutableIntStateOf(0)
    var fora by mutableStateOf(false)
    var novas by mutableStateOf(listOf<ItemZ>()); private set
    var erro by mutableStateOf(""); private set
    private var feita = -1
    fun titulo(g: String) = tr("$g radio", "Rádio $g")
    /** O nome da rádio que toca, se for uma do dial. */
    fun nome(de: String): String? = de.takeIf { d -> d.isNotEmpty() && pontos.any { titulo(it.t) == d } }
    fun monta() {
        val a = Acervo; val v = a.musicas.size * 31 + a.recentes.size + (if (Lingua.en) 1 shl 28 else 0); if (v == feita && pontos.isNotEmpty() || a.musicas.isEmpty()) return; feita = v; val era = pontos.getOrNull(n)?.k ?: ""
        val p = ArrayList<Ponto>(); val r = a.m(a.recentes); r.firstOrNull()?.let { p += Ponto("minha", tr("Mine", "Minha"), r, it) }
        for (g in generosFortes(24)) { val l = a.m(g.l).sortedByDescending { peso(it) }; if (l.size >= 6) p += Ponto(g.k, g.t, l, l.firstOrNull { y -> p.none { it.x.c == y.c } } ?: l.first()) }
        pontos = p; n = p.indexOfFirst { it.k == era }.takeIf { it >= 0 } ?: if (p.size > 1) 1 else 0
    }
    private fun peso(x: Musica) = (Acervo.vezes[x.id] ?: 0) * 4 + if (x.id in Acervo.favoritas) 6 else 0
    fun toca(p: Ponto) { val nome = titulo(p.t); vida.launch {
        if (p.k == "minha") { val l = Acervo.parecidas(p.l.take(12).map { it.id }, 40); Tocador.toca(l.ifEmpty { p.l.shuffled() }, 0, nome); return@launch }
        // metade do que ela mais ouve nesse gênero, metade sorteada: é rádio, não é a lista de sempre
        val f = p.l.take(30).shuffled().take(14); val resto = p.l.drop(30).shuffled().take(26); Tocador.toca(Acervo.espalha((listOf(p.x) + (f + resto).shuffled()).distinct()), 0, nome)
    } }
    suspend fun descobre(outra: Boolean = false) {
        if (Casa.demo) { novas = Quero.inventados(8); return }; if (!Casa.servidor) return; erro = ""
        repeat(12) {
            try { val o = Casa.json("/descobre" + if (outra) "?outra=1" else ""); val l = o.objetos("l").mapNotNull(ItemZ::de); if (l.isNotEmpty()) novas = l; if (!o.optBoolean("andando") || l.isNotEmpty() && !outra) return } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { erro = Casa.motivo(e); return }
            delay(3000)
        }
    }
}
@Composable fun Radio() {
    val s = Sintonia; val p = s.pontos.getOrNull(s.n); LaunchedEffect(Acervo.musicas.size, Acervo.generos) { s.monta() }
    Column(Modifier.fillMaxSize().naCor(if (s.fora) s.novas.firstOrNull()?.capa ?: p?.x?.c ?: "" else p?.x?.c ?: "").statusBarsPadding()) {
        Titulo(tr("Radio", "Rádio")); if (Casa.servidor || Casa.demo) DuasLargas(tr("From your library", "Do seu acervo"), tr("Discover", "Descobertas"), s.fora) { s.fora = it }
        if (s.fora) Descobertas() else if (Acervo.musicas.isEmpty()) Espera() else if (p != null) Dial(s, p)
    }
}
@Composable private fun DuasLargas(a: String, b: String, v: Boolean, faz: (Boolean) -> Unit) = Row(Modifier.padding(horizontal = margem).padding(top = 8.dp).fillMaxWidth().background(Color.White.copy(alpha = 0.13f), CircleShape).padding(3.dp)) { for ((t, q) in listOf(a to false, b to true)) { val on = v == q; val f by animateFloatAsState(if (on) 0.92f else 0f, label = "duas"); Box(Modifier.weight(1f).height(34.dp).toque(1f) { faz(q) }.background(Color.White.copy(alpha = f), CircleShape).semantics { selected = on }, Alignment.Center) { Txt(t, 14.5, 600, if (on) Color.Black.copy(alpha = 0.85f) else Color.White.copy(alpha = 0.75f)) } } }
@Composable private fun ColumnScope.Dial(s: Sintonia, p: Sintonia.Ponto) = BoxWithConstraints(Modifier.fillMaxWidth().weight(1f)) {
    val lado = minOf(maxWidth * 0.66f, maxHeight * 0.48f); val dedo = remember { Animatable(0f) }; val aqui = rememberCoroutineScope(); val passo = with(LocalDensity.current) { 150.dp.toPx() }; val mao = LocalHapticFeedback.current; val toca = Tocador.de == Sintonia.titulo(p.t); val ladoPx = with(LocalDensity.current) { lado.toPx() }
    val tique = { mao.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.SegmentTick) }
    val puxa = Modifier.pointerInput(passo) {
        var d = 0f; val solta = { aqui.launch { dedo.animateTo(0f, spring(0.85f, 260f)) }; Unit }
        detectHorizontalDragGestures({ d = dedo.value }, solta, solta) { c, x -> c.consume(); d += x
            // cada estação que passa pela agulha dá um toque no dedo
            while (d < -passo / 2 && s.n < s.pontos.size - 1) { s.n++; d += passo; tique() }
            while (d > passo / 2 && s.n > 0) { s.n--; d -= passo; tique() }
            val v = if (s.n == 0 && d > 0 || s.n == s.pontos.size - 1 && d < 0) d * 0.3f else d; aqui.launch { dedo.snapTo(v) } }
    }
    Column(Modifier.fillMaxSize().then(puxa), horizontalAlignment = Alignment.CenterHorizontally) {
        Spacer(Modifier.weight(1f))
        Box(Modifier.fillMaxWidth().height(lado).semantics { contentDescription = Sintonia.titulo(p.t); role = Role.Button }.pointerInput(p.k, toca) { detectTapGestures { if (toca) Tocador.alterna() else s.toca(p) } }, Alignment.Center) {
            for (j in max(0, s.n - 2)..min(s.pontos.size - 1, s.n + 2)) key(s.pontos[j].k) { val q = s.pontos[j]
                Box(Modifier.zIndex(2f - abs(j - s.n)).graphicsLayer { val d = j - s.n + dedo.value / passo; val f = min(1f, abs(d)); translationX = d * ladoPx * 0.9f; val e = 1 - 0.32f * f; scaleX = e; scaleY = e; shadowElevation = 40f * (1 - f); shape = RoundedCornerShape(14.dp); clip = true }.drawWithContent { drawContent(); val f = min(1f, abs(j - s.n + dedo.value / passo)); drawRect(Color.Black.copy(alpha = 0.5f * f)) }) { Capa(q.x.c, lado, 14.dp, grande = true)
                    if (j == s.n && !(toca && Tocador.anda)) Box(Modifier.align(Alignment.Center).size(74.dp).graphicsLayer { alpha = max(0f, 1 - abs(dedo.value / passo) * 2) }.background(Color.Black.copy(alpha = 0.42f), CircleShape), Alignment.Center) { Ic("play-fill", 30.dp) } } }
        }
        Column(Modifier.padding(horizontal = 24.dp).padding(top = 26.dp), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) { Txt(p.t, if (p.t.length > 14) 26 else 32, 700, aperta = -0.9f, meio = true); val x = if (toca) Tocador.atual ?: p.x else p.x; Txt("${x.t}, ${x.a}", 15.5, cor = Color.White.copy(alpha = 0.75f), meio = true) }
        Spacer(Modifier.weight(0.8f))
        Canvas(Modifier.fillMaxWidth().height(70.dp)) {
            val m = size.width / 2; val y = size.height / 2; val w = 2.dp.toPx()
            for (j in -24..24) { val x = m + j * 15.dp.toPx() + dedo.value; val g = j % 10 == 0; val v = max(0f, 1 - (abs(x - m) / (size.width * 0.52f)).pow(2)); val h = (if (g) 30 else 18).dp.toPx(); drawRoundRect(Color.White.copy(alpha = (if (g) 0.85f else 0.36f) * v), Offset(x - w / 2, y - h / 2), Size(w, h), CornerRadius(w / 2)) }
            drawRoundRect(Color.White, Offset(m - w, 1.dp.toPx()), Size(w * 2, size.height - 2.dp.toPx()), CornerRadius(w))
        }
        Row(Modifier.fillMaxWidth().padding(horizontal = margem).padding(top = 2.dp)) { for ((j, l) in listOf(s.n - 1 to Alignment.CenterStart, s.n + 1 to Alignment.CenterEnd)) { val q = s.pontos.getOrNull(j); Box(Modifier.weight(1f).height(40.dp).then(if (q == null) Modifier else Modifier.toque { tique(); s.n = j; aqui.launch { dedo.snapTo(if (l == Alignment.CenterStart) -passo else passo); dedo.animateTo(0f, spring(1f, 220f)) } }), l) { if (q != null) Txt(q.t, 15, 600, Color.White.copy(alpha = 0.7f)) } } }
        Spacer(Modifier.height(14.dp))
    }
}
/** Músicas que a pessoa não tem, de gente parecida com quem ela ouve: um trecho e, se gostar, vai pro Comprar depois. */
@Composable private fun Descobertas() {
    val s = Sintonia; val aqui = rememberCoroutineScope(); var indo by remember { mutableStateOf(false) }; LaunchedEffect(Unit) { if (s.novas.isEmpty()) s.descobre() }; DisposableEffect(Unit) { onDispose { Quero.cala() } }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(start = margem, end = margem, top = 14.dp, bottom = 24.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        if (s.novas.isEmpty()) item { if (s.erro.isEmpty()) Column(Modifier.padding(top = 90.dp), Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally) { Girando(); Txt(tr("Looking for songs like yours", "Procurando músicas parecidas com as suas"), 15, cor = t2) } else Vazio("radio", tr("Nothing here right now", "Nada por aqui agora"), s.erro) }
        items(s.novas, { it.id }) { LinhaZ(it) }
        if (s.novas.isNotEmpty()) item { Box(Modifier.padding(vertical = 24.dp)) { if (indo) Girando() else Pilula(tr("Bring others", "Trazer outras")) { aqui.launch { indo = true; s.descobre(true); indo = false } } } }
    }
}

// ---- a biblioteca
/** Uma escolha que fica guardada. */
@Composable fun rememberEscolha(k: String, ini: String): MutableState<String> { val e = remember(k) { mutableStateOf(guardado.getString(k, ini) ?: ini) }; return remember(k) { object : MutableState<String> { override var value: String get() = e.value; set(v) { e.value = v; guardado.edit().putString(k, v).apply() }; override fun component1() = value; override fun component2(): (String) -> Unit = { value = it } } } }
fun menuOrdem(l: List<Pair<String, String>>, v: String, faz: (String) -> Unit) = Menus.abre(l.map { (k, t) -> ItemMenu("", t, marcado = k == v) { faz(k) } }, tr("Sort by", "Ordenar por"))
val ordensAlbuns get() = listOf("t" to tr("Title", "Nome"), "a" to tr("Artist", "Artista"), "d" to tr("Recently added", "Chegaram há pouco"), "y" to tr("Year", "Ano"))
fun arrumaAlbuns(q: String, o: String): List<Album> { val b = liso(q); val l = Acervo.albuns.filter { b.isEmpty() || b in liso(it.t + " " + it.a) }; return when (o) { "a" -> l.sortedBy { it.y }.porNome { it.a }; "d" -> l.sortedByDescending { it.d }; "y" -> l.sortedByDescending { it.y }; else -> l.porNome { it.t } } }
val ordensMusicas get() = listOf("t" to tr("Title", "Nome"), "a" to tr("Artist", "Artista"), "d" to tr("Recently added", "Chegaram há pouco"), "q" to tr("Most played", "Mais tocadas"))
fun arrumaMusicas(q: String, o: String): List<Musica> { val b = liso(q); val l = Acervo.musicas.filter { b.isEmpty() || b in liso(it.t + " " + it.a + " " + it.al) }; return when (o) { "a" -> l.porNome { it.p + "\u0001" + it.t }; "d" -> l.sortedByDescending { it.d }; "q" -> l.sortedByDescending { Acervo.vezes[it.id] ?: 0 }; else -> l.porNome { it.t } } }
/** Faz a conta fora da tela e guarda o resultado enquanto nada muda. */
@Composable fun <T> rememberConta(vararg k: Any?, ini: T, f: () -> T): T { var v by remember { mutableStateOf(ini) }; LaunchedEffect(*k) { v = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Default) { f() } }; return v }

fun novaPlaylist(l: List<Musica> = emptyList(), abre: Boolean = true) = Pergunta.escreve(tr("New playlist", "Nova playlist"), tr("Create", "Criar")) { n -> vida.launch { val i = Acervo.fazPlaylist(n, l.map { it.id }); if (i != null) { if (abre) Caminho.vai("lista", i) else Recado.diz(tr("Added to $n", "Entrou em $n")) } } }

@Composable fun Biblioteca() {
    val a = Acervo; var parte by rememberEscolha("parteBib", "albuns"); var oAl by rememberEscolha("ordemAl", "d"); var oMu by rememberEscolha("ordemMu", "t")
    val mus = rememberConta(a.musicas, oMu, parte, ini = emptyList<Musica>()) { if (parte == "musicas") arrumaMusicas("", oMu) else emptyList() }; val alb = rememberConta(a.albuns, oAl, ini = emptyList<Album>()) { arrumaAlbuns("", oAl) }; val art = rememberConta(a.artistas, ini = emptyList<Artista>()) { a.artistas.porNome { it.n } }
    Column(Modifier.fillMaxSize().naCor(capaDeAgora()).statusBarsPadding()) {
        Titulo(tr("Library", "Biblioteca")) {
            if (parte == "albuns" || parte == "musicas") BotaoIc("sliders-horizontal", tr("Sort by", "Ordenar por"), 25.dp) { if (parte == "albuns") menuOrdem(ordensAlbuns, oAl) { oAl = it } else menuOrdem(ordensMusicas, oMu) { oMu = it } }
            BotaoIc("dots-three", tr("More", "Mais"), 25.dp) { Menus.abre(buildList { add(ItemMenu("plus", tr("New playlist", "Nova playlist")) { novaPlaylist() }); if (!Casa.local) { add(ItemMenu.RISCO); add(ItemMenu("headphones", tr("Your month", "Seu mês")) { Caminho.vai("mes") }); add(ItemMenu("shopping-bag", tr("Buy later", "Comprar depois")) { Caminho.vai("comprar") }); add(ItemMenu("broom", tr("Clean up", "Faxina")) { Caminho.vai("faxina") }) } }) }
        }
        Row(Modifier.padding(horizontal = margem).padding(top = 8.dp), Arrangement.spacedBy(10.dp)) { Porta("users", tr("Friends", "Amigos"), Amigos.novas, "amigos"); Porta("book-open", "Audiobooks", 0, "livros"); if (!Casa.local) Porta("arrow-line-down", tr("Downloaded", "Baixadas"), 0, "baixadas") }
        Row(Modifier.padding(top = 12.dp, bottom = 10.dp).horizontalScroll(rememberScrollState()).padding(horizontal = margem), Arrangement.spacedBy(6.dp)) { for ((k, t) in listOf("albuns" to tr("Albums", "Álbuns"), "artistas" to tr("Artists", "Artistas"), "playlists" to "Playlists", "musicas" to tr("Songs", "Músicas"))) Ficha(t, k == parte) { parte = k } }
        Puxa(Modifier.weight(1f).fillMaxWidth()) { key(parte) { LazyColumn(Modifier.fillMaxSize(), rememberLazyListState(), PaddingValues(top = 6.dp, bottom = 24.dp)) {
            if (a.musicas.isEmpty()) item { Espera() } else when (parte) {
                "albuns" -> { val f = a.fixados.mapNotNull(::fixo); if (f.isNotEmpty()) { item("f") { Cabeca(tr("Pinned", "Fixadas"), Modifier.padding(bottom = 10.dp)) }; item("fl") { Box(Modifier.padding(bottom = 20.dp)) { Fita { items(f, { it.id }) { CartaoFixo(it) } } } } }; grade(alb) }
                "artistas" -> tres(art, { it.n }, 14.dp) { o, m -> Column(m.toque(0.96f, segura = { Menus.abre(menuLista(a.m(o.l), o.n, "ar:" + o.n), o.n, "", o.c, true) }) { Caminho.vai("artista", o.n) }, Arrangement.spacedBy(7.dp), Alignment.CenterHorizontally) { Capa(o.c, raio = 80.dp, grande = true); Txt(o.n, 14, 550, meio = true) } }
                "playlists" -> listaPlaylists()
                else -> { item("d") { Dupla(Modifier.padding(horizontal = margem).padding(bottom = 8.dp), mus.isNotEmpty(), { Tocador.toca(mus, 0, tr("Songs", "Músicas")) }) { Tocador.mistura(mus, tr("Songs", "Músicas")) } }; linhas(mus) { Tocador.toca(mus, it, tr("Songs", "Músicas")) } }
            }
        } } }
    }
}
@Composable private fun RowScope.Porta(ic: String, t: String, n: Int, r: String) = Column(Modifier.weight(1f).toque(0.97f) { Caminho.vai(r) }.background(chapa, RoundedCornerShape(12.dp)).padding(horizontal = 12.dp, vertical = 11.dp), Arrangement.spacedBy(8.dp)) {
    Row(Modifier.fillMaxWidth().height(21.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) { Ic(ic, 21.dp); if (n > 0) Box(Modifier.heightIn(min = 20.dp).widthIn(min = 20.dp).background(Color.White, CircleShape).padding(horizontal = 6.dp), Alignment.Center) { Txt("$n", 12, 700, Color.Black.copy(alpha = 0.85f)) } }; Txt(t, 14, 600)
}
/** Uma coisa fixada: "al:", "ar:", "mx:", "pl:", "m:" e a chave. */
class Fixo(val id: String, val c: String, val t: String, val r: Rota?, val x: Musica?)
fun fixo(q: String): Fixo? { val a = Acervo; val k = q.substringAfter(':'); return when (q.substringBefore(':')) {
    "al" -> a.porAlbum[k]?.let { Fixo(q, it.c, it.t, Rota("album", k), null) }
    "ar" -> a.porArtista[k]?.let { Fixo(q, it.c, it.n, Rota("artista", k), null) }
    "mx" -> a.mixes.firstOrNull { it.k == k }?.let { Fixo(q, it.c, it.t, Rota("mix", k), null) }
    "pl" -> a.playlists.firstOrNull { it.id == k }?.let { Fixo(q, a.m(it.l).firstOrNull()?.c ?: "", it.n, Rota("lista", k), null) }
    "m" -> a.porId[k]?.let { Fixo(q, it.c, it.t, null, it) }
    else -> null
} }
@Composable private fun CartaoFixo(f: Fixo) = Column(Modifier.width(92.dp).toque(0.96f, segura = { Menus.abre(listOf(menuFixa(f.id)), f.t, "", f.c) }) { if (f.r != null) Caminho.vai(f.r.o, f.r.q) else if (f.x != null) Tocador.toca(listOf(f.x), 0, f.x.t) }, Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) { Capa(f.c, 92.dp, 9.dp); Txt(f.t, 12.5, 500, meio = true) }

/** Três por linha, dentro de uma lista que rola. */
fun <T> LazyListScope.tres(l: List<T>, k: (T) -> String, vao: Dp = 13.dp, n: Int = 3, c: @Composable (T, Modifier) -> Unit) = items((l.size + n - 1) / n, { "g" + k(l[it * n]) }, { "grade" }) { i -> Row(Modifier.padding(horizontal = margem).padding(bottom = 18.dp).fillMaxWidth(), Arrangement.spacedBy(vao)) { for (j in 0 until n) { val o = l.getOrNull(i * n + j); if (o == null) Spacer(Modifier.weight(1f)) else c(o, Modifier.weight(1f)) } } }
fun LazyListScope.grade(l: List<Album>) = tres(l, { it.k }) { o, m -> Column(m.toque(0.97f, segura = { Menus.abre(menuLista(Acervo.m(o.l), o.t, "al:" + o.k), o.t, o.a, o.c) }) { Caminho.vai("album", o.k) }, Arrangement.spacedBy(2.dp)) { Capa(o.c, raio = 9.dp, m = Modifier.padding(bottom = 5.dp), grande = true); Txt(o.t, 14, 550); Txt(o.a, 12.5, cor = t2) } }
fun LazyListScope.gradeGeneros() { val l = Acervo.generos; items((l.size + 1) / 2, { "gen$it" }) { i -> Row(Modifier.padding(horizontal = margem).padding(bottom = 12.dp), Arrangement.spacedBy(12.dp)) { for (j in 0..1) { val g = l.getOrNull(i * 2 + j); if (g == null) Spacer(Modifier.weight(1f)) else Duotom(g.c, g.t, g.cor, Modifier.weight(1f)) { Caminho.vai("genero", g.k) } } } } }
fun LazyListScope.listaPlaylists() {
    item("nova") { LinhaPl({ Box(Modifier.size(56.dp).background(Color.White.copy(alpha = 0.14f), RoundedCornerShape(9.dp)), Alignment.Center) { Ic("plus", 22.dp) } }, tr("New playlist", "Nova playlist")) { novaPlaylist() } }
    item("fav") { LinhaPl({ Box(Modifier.size(56.dp).background(coracao, RoundedCornerShape(9.dp)), Alignment.Center) { Ic("heart-fill", 24.dp) } }, tr("Favorite songs", "Favoritas")) { Caminho.vai("favoritas") } }
    items(Acervo.playlists, { "pl" + it.id }) { p -> val l = Acervo.m(p.l); LinhaPl({ Mosaico(l, 56.dp) }, p.n, if (l.isEmpty()) nMusicas(0) else quanto(l), { Menus.abre(menuLista(l, p.n, "pl:" + p.id), p.n, quanto(l), l.firstOrNull()?.c ?: "") }) { Caminho.vai("lista", p.id) } }
}
@Composable fun LinhaPl(i: @Composable () -> Unit, t: String, s: String = "", segura: (() -> Unit)? = null, seta: Boolean = true, faz: () -> Unit) = Row(Modifier.fillMaxWidth().toque(0.985f, segura = segura, faz = faz).padding(horizontal = margem, vertical = 7.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { i(); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(t, 17, 500); if (s.isNotEmpty()) Txt(s, 13, cor = t2) }; if (seta) Ic("caret-right", 13.dp, t3) }

// ---- tudo de um tipo
@Composable private fun Achar(q: String, dica: String, f: (String) -> Unit) = Campo(q, f, dica, Modifier.padding(horizontal = margem).padding(bottom = 12.dp), "magnifying-glass", limpa = true, acao = androidx.compose.ui.text.input.ImeAction.Search)
@Composable fun TodosAlbuns() { var q by rememberSaveable { mutableStateOf("") }; var o by rememberEscolha("ordemAl", "d"); val l = rememberConta(q, o, Acervo.albuns, ini = emptyList<Album>()) { arrumaAlbuns(q, o) }
    Pagina(tr("Albums", "Álbuns"), botoes = { BotaoIc("sort-ascending", tr("Sort by", "Ordenar por"), 21.dp) { menuOrdem(ordensAlbuns, o) { o = it } } }) { item { Achar(q, tr("Find in albums", "Achar nos álbuns")) { q = it } }; grade(l) } }
@Composable fun TodasMusicas() { var q by rememberSaveable { mutableStateOf("") }; var o by rememberEscolha("ordemMu", "t"); val l = rememberConta(q, o, Acervo.musicas, ini = emptyList<Musica>()) { arrumaMusicas(q, o) }; val n = tr("Songs", "Músicas")
    Pagina(n, botoes = { BotaoIc("sort-ascending", tr("Sort by", "Ordenar por"), 21.dp) { menuOrdem(ordensMusicas, o) { o = it } } }) { item { Achar(q, tr("Find in songs", "Achar nas músicas")) { q = it } }; item { Dupla(Modifier.padding(horizontal = margem).padding(bottom = 10.dp), l.isNotEmpty(), { Tocador.toca(l, 0, n) }) { Tocador.mistura(l, n) } }; linhas(l) { Tocador.toca(l, it, n) } } }
@Composable fun TodosArtistas() { var q by rememberSaveable { mutableStateOf("") }; val l = rememberConta(q, Acervo.artistas, ini = emptyList<Artista>()) { val b = liso(q); Acervo.artistas.filter { b.isEmpty() || b in liso(it.n) }.porNome { it.n } }
    Pagina(tr("Artists", "Artistas")) { item { Achar(q, tr("Find in artists", "Achar nos artistas")) { q = it } }; items(l.size, { l[it].n }) { i -> val o = l[i]; if (i > 0) Traco(80.dp); LinhaPl({ Capa(o.c, 46.dp, 23.dp) }, o.n) { Caminho.vai("artista", o.n) } } } }
@Composable fun TodosGeneros() = Pagina(tr("Genres", "Gêneros")) { gradeGeneros() }
@Composable fun TodasPlaylists() = Pagina("Playlists") { listaPlaylists() }
@Composable fun GradeAlbuns(t: String, l: List<Album>) = Pagina(t, l.firstOrNull()?.c ?: "") { grade(l) }
@Composable fun Baixadas() {
    val b = Baixados; val l = rememberConta(b.tem.size, Acervo.musicas, ini = emptyList<Musica>()) { Acervo.m(b.tem.keys.toList()).sortedWith(compareBy({ it.p }, { it.al }, { it.n })) }
    if (b.tem.isEmpty() && b.indo.isEmpty()) Pagina(tr("Downloaded", "Baixadas")) { item { Vazio("download-simple", tr("Nothing downloaded yet", "Nada baixado ainda"), tr("Press and hold a song or album to keep it on this phone.", "Segure uma música ou um álbum pra guardar neste celular."), Modifier.padding(top = 80.dp)) } }
    else PaginaLista(tr("Downloaded", "Baixadas"), rememberConta(b.tem.size, ini = "") { if (Casa.demo) "" else Espaco.peso(Pasta.tamanho(Pasta.musicas)) }, l, ic = "download-simple")
}

// ---- a busca
/** Procura um nome, ou entende um pedido inteiro: "3 do Queen, 5 indies e algumas das que mais ouço". */
@Composable fun Busca() {
    val a = Acervo; var q by rememberSaveable { mutableStateOf(Demo.pedido) }; var r by remember { mutableStateOf<Achado?>(null) }; var p by remember { mutableStateOf<Pedidos?>(null) }; var sal by rememberSaveable { mutableIntStateOf(0) }; var tira by remember { mutableStateOf(listOf<String>()) }; val vazia = q.isBlank(); val foco = LocalFocusManager.current; val seu = tr("Your request", "O seu pedido")
    var doElo by remember { mutableStateOf<Pair<String, List<String>>?>(null) }; LaunchedEffect(Caminho.elo) { if (Caminho.elo.isNotEmpty()) { q = Caminho.elo; Caminho.elo = "" } }
    LaunchedEffect(q, sal, tira, a.musicas.size) { if (q.isBlank()) { p = null; r = null; return@LaunchedEffect }
        val u = Elo.link(q); if (u != null) { if (a.musicas.isEmpty()) return@LaunchedEffect
            try { val (t, ar) = Elo.qual(u); if (t.isEmpty()) throw java.io.IOException(); val l = Elo.daqui(t, ar); val n = "$t $ar".trim(); if (l.isEmpty()) Recado.diz(tr("$t isn't in your library yet.", "$t ainda não está na sua biblioteca.")) else doElo = n to l; q = n }
            catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { Recado.diz(tr("I couldn't find out which song that link is.", "Não consegui descobrir que música é essa do link.")) }; return@LaunchedEffect }
        doElo?.let { if (it.first == q) { p = null; r = Achado(it.second, emptyList(), emptyList()); return@LaunchedEffect } }; delay(110); val n = a.frase(q, sal, tira); if (n != null && n.p.isNotEmpty()) p = n else { val v = a.busca(q); p = null; r = v } }
    Column(Modifier.fillMaxSize().naCor(capaDeAgora()).statusBarsPadding().imePadding()) {
        Titulo(tr("Search", "Buscar")) { p?.let { o -> BotaoIc("dots-three", tr("More", "Mais"), 26.dp) { Menus.abre(listOf(ItemMenu("playlist", tr("Add to playlist", "Pôr numa playlist")) { Caminho.poeEm = a.m(o.l) }, ItemMenu("list", tr("Play last", "Tocar por último")) { Tocador.noFim(a.m(o.l)) })) } } }
        val e = rememberLazyListState(); LaunchedEffect(q, sal) { e.scrollToItem(0) }; LaunchedEffect(e.isScrollInProgress) { if (e.isScrollInProgress) foco.clearFocus() }
        LazyColumn(Modifier.weight(1f).fillMaxWidth().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(Brush.verticalGradient(0.93f to Color.Black, 1f to Color.Transparent), blendMode = BlendMode.DstIn) }, e, PaddingValues(top = 10.dp, bottom = 20.dp)) {
            val o = p; val v = r
            if (a.musicas.isEmpty()) item { Espera() } else if (vazia) gradeGeneros() else if (o != null) {
                val l = a.m(o.l); val n = o.p.size
                item("n") { Row(Modifier.padding(horizontal = margem).fillMaxWidth().height(40.dp), verticalAlignment = Alignment.CenterVertically) { Txt((if (n == 1) tr("1 request", "1 pedido") else tr("$n requests", "$n pedidos")) + ", " + quanto(l), 14.5, 600, Color.White.copy(alpha = 0.72f), Modifier.weight(1f)); Row(Modifier.height(36.dp).toque { sal++ }, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) { Ic("arrow-clockwise", 15.dp, Color.White.copy(alpha = 0.85f)); Txt(tr("Others", "Outras"), 14, 600, Color.White.copy(alpha = 0.85f)) } } }
                linhas(l) { Tocador.toca(l, it, seu) }
            } else if (v != null) {
                val ar = v.ar.mapNotNull { a.porArtista[it] }; val al = v.al.mapNotNull { a.porAlbum[it] }; val l = a.m(v.l); val n = if (al.isEmpty()) 80 else 6; val de = tr("Search", "Busca")
                if (ar.isEmpty() && al.isEmpty() && l.isEmpty()) item { Vazio("magnifying-glass", tr("Nothing for \u201C$q\u201D", "Nada com \u201C$q\u201D"), m = Modifier.padding(top = 60.dp)) }
                if (ar.isNotEmpty()) item("ar") { Fita(16.dp) { items(ar, { it.n }) { x -> Cartao(x.c, x.n, "", 88.dp, true) { Caminho.vai("artista", x.n) } } } }
                if (l.isNotEmpty()) { item("m") { Cabeca(tr("Songs", "Músicas"), Modifier.padding(top = 20.dp, bottom = 8.dp)) }; linhas(l.take(n), "a") { Tocador.toca(l, it, de) } }
                if (al.isNotEmpty()) { item("al") { Cabeca(tr("Albums", "Álbuns"), Modifier.padding(top = 20.dp, bottom = 12.dp)) }; item("all") { Fita { items(al, { it.k }) { CartaoAlbum(it) } } }; if (l.size > 6) { item("e") { Spacer(Modifier.height(12.dp)) }; linhas(l.drop(6), "b") { Tocador.toca(l, it + 6, de) } } }
            }
        }
        val o = p; if (o != null && !vazia) Row(Modifier.padding(top = 10.dp).horizontalScroll(rememberScrollState()).padding(horizontal = margem), Arrangement.spacedBy(8.dp)) { for (x in o.p) Row(Modifier.height(36.dp).toque(vale = o.p.size > 1) { tira = tira + x.txt }.alpha(if (x.tem == 0) 0.5f else 1f).background(Color.White.copy(alpha = 0.14f), CircleShape).padding(horizontal = 14.dp), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) { Txt(if (x.nao.isEmpty()) x.n else tr("Didn't find ${x.nao}", "Não achei ${x.nao}"), 14.5, 600); if (o.p.size > 1) Ic("x", 11.dp, t2) } }
        Row(Modifier.padding(horizontal = margem, vertical = 12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            Campo(q, { q = it; tira = emptyList(); sal = 0 }, tr("A name, or a whole request", "Um nome, ou um pedido inteiro"), Modifier.weight(1f), limpa = true, acao = androidx.compose.ui.text.input.ImeAction.Search)
            if (o != null && !vazia) Box(Modifier.size(46.dp).toque(nome = tr("Play", "Tocar"), vale = o.l.isNotEmpty()) { foco.clearFocus(); Tocador.toca(a.m(o.l), 0, seu) }.background(Color.White, CircleShape), Alignment.Center) { Ic("play-fill", 21.dp, Color.Black.copy(alpha = 0.88f)) }
        }
    }
}
