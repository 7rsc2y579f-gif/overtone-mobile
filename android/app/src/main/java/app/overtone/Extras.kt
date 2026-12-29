package app.overtone

import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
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

// ---- a faxina
private class Feita(val x: Musica, val sai: Boolean)
/** O tamanho aproximado, pelo formato e pela duração. */
private fun mb(x: Musica): Double { val p = x.f.split(' ').filter { it.isNotEmpty() }; val q = p.getOrNull(1)?.replace(',', '.') ?: ""; val s = q.split('/').mapNotNull { it.toDoubleOrNull() }; val k = if (p.firstOrNull() == "ATMOS") 800.0 else if (s.size == 2) s[0] * s[1] * 2 * (if (s[0] > 16) 0.66 else 0.62) else q.toDoubleOrNull()?.takeIf { it > 0 } ?: 320.0; return k * x.s / 8000 }
private fun pesoMb(m: Double) = if (m >= 1000) "%.1f GB".format(java.util.Locale.US, m / 1024).let { if (Lingua.en) it else it.replace('.', ',') } else "${m.roundToInt()} MB"
private fun historia(x: Musica): String { val n = Acervo.vezes[x.id] ?: 0; val d = System.currentTimeMillis() / 86400_000.0 - x.d; val a = (d / 365).toInt(); val m = max(1, (d / 30.4).toInt())
    return (if (n == 0) tr("Never played", "Nunca ouvida") else if (n == 1) tr("Played once", "Ouvida 1 vez") else tr("Played $n times", "Ouvida $n vezes")) + ", " + (if (a > 0) (if (a == 1) tr("here for a year", "aqui há 1 ano") else tr("here for $a years", "aqui há $a anos")) else if (m == 1) tr("here for a month", "aqui há 1 mês") else tr("here for $m months", "aqui há $m meses")) + ", " + pesoMb(mb(x)) }
/** Os pedidos da faxina vão um de cada vez, na ordem: desfazer nunca chega antes do que ele desfaz. */
private var filaFaxina: kotlinx.coroutines.Job? = null
private fun mandaFaxina(k: String, ids: List<String>) { if (Casa.demo || ids.isEmpty()) return; val antes = filaFaxina; filaFaxina = vida.launch { antes?.join(); try { Casa.json("/faxina", json(k to ids)).texto("erro").let { if (it.isNotEmpty()) Recado.diz(it) } } catch (e: Exception) { Recado.diz(Casa.motivo(e)) } } }
/** Uma carta por vez: pra esquerda sai, pra direita fica. O que sai passa 30 dias na lixeira do servidor. */
@Composable fun Faxina() {
    var l by remember { mutableStateOf(emptyList<Musica>()) }; var i by remember { mutableIntStateOf(0) }; var feitas by remember { mutableStateOf(emptyList<Feita>()) }; var estado by remember { mutableIntStateOf(0) }; var erro by remember { mutableStateOf("") }; val dx = remember { Animatable(0f) }; var voando by remember { mutableStateOf(false) }; val aqui = rememberCoroutineScope(); val d = LocalDensity.current.density; val mao = LocalHapticFeedback.current; val T = Tocador
    LaunchedEffect(Unit) {
        val ja: Set<String> = if (Casa.demo) emptySet() else try { val r = Casa.json("/faxina"); if (r.texto("pode") != "sim") { estado = 2; return@LaunchedEffect }; r.textos("f").toSet() } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { erro = Casa.motivo(e); estado = 3; return@LaunchedEffect }
        val a = Acervo; val hoje = System.currentTimeMillis() / 86400_000.0; val pl = a.playlists.flatMap { it.l }.toSet()
        l = a.musicas.mapNotNull { x -> val n = a.vezes[x.id] ?: 0; val dias = hoje - x.d; if (n > 3 || x.id in a.favoritas || x.id in pl || x.id in ja || dias <= 30 && !Casa.demo) null else mb(x) * (1 + min(1500.0, max(0.0, dias)) / 365) / (1 + 3 * n) to x }.sortedByDescending { it.first }.map { it.second }; estado = 1
    }
    DisposableEffect(Unit) { onDispose { if (feitas.any { it.sai }) vida.launch { filaFaxina?.join(); Acervo.abre() } } }
    val decide = { sai: Boolean -> if (!voando && i < l.size) { voando = true; val x = l[i]; mao.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.Confirm); aqui.launch { dx.animateTo((if (sai) -560 else 560) * d, tween(200, easing = FastOutLinearInEasing)); feitas = feitas + Feita(x, sai); if (sai && T.atual?.id == x.id && T.anda) T.alterna(); i++; dx.snapTo(0f); voando = false; mandaFaxina(if (sai) "sai" else "fica", listOf(x.id)) } } }
    val livre = feitas.filter { it.sai }.sumOf { mb(it.x) }; val alto = rememberAlto()
    Box(Modifier.fillMaxSize().naCor(l.getOrNull(i)?.c ?: "")) {
        Row(Modifier.padding(top = alto).fillMaxWidth().height(48.dp).padding(horizontal = 6.dp), verticalAlignment = Alignment.CenterVertically) { BotaoIc("caret-left", tr("Back", "Voltar"), 21.dp) { Caminho.volta() }; Txt(tr("Clean up", "Faxina"), 16.5, 650, m = Modifier.weight(1f).padding(horizontal = 8.dp)); if (feitas.isNotEmpty()) Box(Modifier.height(44.dp).toque(vale = !voando) { val u = feitas.last(); feitas = feitas.dropLast(1); l.indexOfFirst { it.id == u.x.id }.takeIf { it >= 0 }?.let { i = it }; mandaFaxina("volta", listOf(u.x.id)) }.padding(horizontal = 12.dp), Alignment.Center) { Txt(tr("Undo", "Desfazer"), 16, 600) } }
        Box(Modifier.fillMaxSize().padding(top = alto + 48.dp), Alignment.Center) { when {
            estado == 0 -> Girando(); estado == 2 -> Vazio("music-notes-simple", tr("Your music folder is read-only", "A pasta está só pra leitura"), tr("The server can't move songs to the trash yet.", "O servidor ainda não deixa mover músicas pra lixeira.")); estado == 3 -> Vazio("wifi-high", tr("The server didn't answer", "O servidor não respondeu"), erro)
            i < l.size -> { val x = l[i]; BoxWithConstraints(Modifier.fillMaxSize()) { val w = minOf(maxWidth - 72.dp, maxHeight - 236.dp).coerceAtLeast(120.dp); Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
                Txt(if (livre > 0) tr("${pesoMb(livre)} freed", "${pesoMb(livre)} liberados") else tr("${l.size - i} to look at", "${l.size - i} pra ver"), 14.5, cor = t2, m = Modifier.padding(top = 6.dp)); Spacer(Modifier.weight(1f))
                Box(contentAlignment = Alignment.Center) {
                    l.getOrNull(i + 1)?.let { n -> Box(Modifier.graphicsLayer { val k = 0.93f + 0.07f * min(1f, abs(dx.value) / (200 * d)); scaleX = k; scaleY = k; alpha = 0.55f }) { Capa(n.c, w, 14.dp, grande = true) } }
                    key(x.id) { Box(Modifier.pointerInput(x.id) { val vt = androidx.compose.ui.input.pointer.util.VelocityTracker(); detectHorizontalDragGestures({ vt.resetTracking() }, { val v = vt.calculateVelocity().x; val p = dx.value; if (abs(p) > 90 * d || abs(v) > 900 * d && v * p > 0) decide(p < 0) else aqui.launch { dx.animateTo(0f, spring(1f, 320f)) } }, { aqui.launch { dx.animateTo(0f) } }) { c, q -> c.consume(); vt.addPosition(c.uptimeMillis, Offset(dx.value + q, 0f)); if (!voando) aqui.launch { dx.snapTo(dx.value + q) } } }.graphicsLayer { translationX = dx.value; translationY = abs(dx.value) * 0.05f; rotationZ = dx.value / d / 28 }.shadow(22.dp, RoundedCornerShape(14.dp))) {
                        Capa(x.c, w, 14.dp, grande = true); val sai by remember { derivedStateOf { dx.value < 0 } }; Box(Modifier.align(if (sai) Alignment.TopEnd else Alignment.TopStart).padding(16.dp).graphicsLayer { alpha = ((abs(dx.value) / d - 18) / 60).coerceIn(0f, 1f) }.height(38.dp).background(Color.White, CircleShape).padding(horizontal = 16.dp), Alignment.Center) { Txt(if (sai) tr("Goes", "Sai") else tr("Stays", "Fica"), 19, 700, Color.Black) } } }
                }
                Spacer(Modifier.weight(1f)); Column(Modifier.padding(horizontal = margem), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) { Txt(x.t, 22, 680, meio = true); Txt(x.a, 16, cor = Color.White.copy(alpha = 0.75f), meio = true); Txt(historia(x), 13.5, cor = t2, meio = true) }
                val essa = T.atual?.id == x.id; Row(Modifier.padding(vertical = 22.dp), Arrangement.spacedBy(34.dp)) { Bola("trash", tr("Goes", "Sai"), false) { decide(true) }; Bola(if (essa && T.anda) "pause-fill" else "play-fill", tr("Listen", "Ouvir"), true) { if (essa) T.alterna() else T.toca(listOf(x), de = tr("Clean up", "Faxina"), s = min(45.0, x.s * 0.3)) }; Bola("check", tr("Stays", "Fica"), false) { decide(false) } }
            } } }
            else -> { val s = feitas.filter { it.sai }; Column(horizontalAlignment = Alignment.CenterHorizontally) { Vazio("check-circle", if (s.isEmpty()) tr("Nothing left to look at", "Tudo visto") else tr("${pesoMb(livre)} freed", "${pesoMb(livre)} liberados"), if (s.isEmpty()) tr("Songs you rarely play show up here after a month in the library.", "As que quase não tocam aparecem aqui depois de um mês na biblioteca.") else tr("They stay in the server's trash for 30 days.", "Elas ficam 30 dias na lixeira do servidor.")); if (s.isNotEmpty()) Pilula(tr("Bring them all back", "Devolver todas")) { mandaFaxina("volta", s.map { it.x.id }); feitas = feitas.filter { !it.sai } } } }
        } }
    }
}
@Composable private fun Bola(i: String, n: String, p: Boolean, f: () -> Unit) = Box(Modifier.size(62.dp).toque(nome = n, faz = f).background(Color.White.copy(alpha = if (p) 0.08f else 0.16f), CircleShape), Alignment.Center) { Ic(i, 25.dp) }

// ---- o mês
class Mes(val nome: String, val min: Double, val l: List<Musica>, val ar: List<Artista>)
/** 0 é este mês, 1 é o passado: a conta até o começo dele, menos a do mês de agora. */
private suspend fun contaMes(q: Int): Mes {
    val hoje = java.time.LocalDate.now(); val dia = hoje.dayOfMonth; val quando = hoje.minusMonths(q.toLong()); val lo = java.util.Locale.forLanguageTag(if (Lingua.en) "en" else "pt-BR"); val nome = quando.month.getDisplayName(java.time.format.TextStyle.FULL_STANDALONE, lo).replaceFirstChar { it.titlecase(lo) }; val a = Acervo; val n = HashMap<String, Double>(); var min = 0.0
    if (Casa.demo) { a.musicas.take(24).forEachIndexed { i, x -> n[x.id] = 30.0 - i }; min = 1684.0 } else {
        val r = Casa.json("/escutas?dias=${dia + if (q == 0) 0 else quando.lengthOfMonth()}"); val tira = if (q == 0) null else Casa.json("/escutas?dias=$dia").optJSONObject("n")
        r.optJSONObject("n")?.let { o -> for (k in o.keys()) { val d = o.optDouble(k, 0.0) - (tira?.optDouble(k, 0.0) ?: 0.0); if (d > 0) n[k] = d } }; val ym = "%d-%02d".format(java.util.Locale.US, quando.year, quando.monthValue); r.optJSONObject("d")?.let { o -> for (k in o.keys()) if (k.startsWith(ym)) min += o.optDouble(k, 0.0) }
    }
    val l = n.entries.sortedWith(compareByDescending<Map.Entry<String, Double>> { it.value }.thenBy { it.key }).mapNotNull { e -> a.porId[e.key]?.let { it to e.value } }; val de = HashMap<String, Double>(); for ((x, v) in l) de[x.p] = (de[x.p] ?: 0.0) + v; if (min == 0.0) min = l.sumOf { it.first.s * it.second / 60 }
    return Mes(nome, min, l.take(60).map { it.first }, de.entries.sortedWith(compareByDescending<Map.Entry<String, Double>> { it.value }.thenBy { it.key }).mapNotNull { a.porArtista[it.key] })
}
@Composable fun PaginaMes() { var q by rememberSaveable { mutableIntStateOf(if (java.time.LocalDate.now().dayOfMonth < 4 && !Casa.demo) 1 else 0) }; var m by remember { mutableStateOf<Mes?>(null) }; var erro by remember { mutableStateOf("") }; val foto = rememberGraphicsLayer(); val aqui = rememberCoroutineScope()
    LaunchedEffect(q) { m = null; erro = ""; try { m = contaMes(q) } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { erro = Casa.motivo(e) } }; val x = m?.l?.firstOrNull()
    Box { if (x != null) NaChapa(foto, 360, 640, 0f) { CartaoMes(m!!, x) }
    Pagina(tr("Your month", "Seu mês"), x?.c ?: "", botoes = { if (x != null) BotaoIc("export", tr("Share", "Enviar"), 20.dp) { aqui.launch { enviaImagem(foto.toImageBitmap(), m?.nome ?: "") } } }) {
        item("qual") { Row(Modifier.padding(horizontal = margem).padding(top = 4.dp), Arrangement.spacedBy(8.dp)) { Ficha(tr("This month", "Este mês"), q == 0) { q = 0 }; Ficha(tr("Last month", "Mês passado"), q == 1) { q = 1 } } }
        val o = m; if (o == null) { item { if (erro.isEmpty()) Girando(Modifier.fillMaxWidth().padding(top = 150.dp)) else Vazio("wifi-high", tr("The server didn't answer", "O servidor não respondeu"), erro, Modifier.padding(top = 60.dp)) } } else if (x == null) item { Vazio("headphones", tr("Nothing played in ${o.nome}", "Nada ouvido em ${o.nome}"), tr("The songs you play show up here.", "As músicas que você ouvir aparecem aqui."), Modifier.padding(top = 60.dp)) } else {
            item("alto") { Row(Modifier.padding(horizontal = margem).padding(top = 20.dp), Arrangement.spacedBy(18.dp), Alignment.CenterVertically) { Box(Modifier.shadow(16.dp, RoundedCornerShape(10.dp))) { Capa(x.c, 132.dp, 10.dp, grande = true) }; Column(verticalArrangement = Arrangement.spacedBy(5.dp)) { Txt(o.nome, 29, 720); Txt(horas(o.min * 60), 17, 550); o.ar.firstOrNull()?.let { Txt(tr("Mostly with ${it.n}", "Quase sempre com ${it.n}"), 15, cor = t2, linhas = 2) } } } }
            item("trio") { Box(Modifier.fillMaxWidth().padding(top = 20.dp), Alignment.Center) { Trio(o.l, o.nome, Color.Black) } }; item("mais") { Cabeca(tr("Most played", "Mais ouvidas"), Modifier.padding(top = 26.dp, bottom = 6.dp)) }; linhas(o.l.take(10)) { Tocador.toca(o.l, it, o.nome) }
            if (o.ar.size > 1) { item("quem") { Cabeca(tr("Who kept you company", "Quem te acompanhou"), Modifier.padding(top = 24.dp, bottom = 12.dp)) }; item("ar") { Fita(14.dp) { items(o.ar.take(12), { it.n }) { r -> Cartao(r.c, r.n, "", 104.dp, true) { Caminho.vai("artista", r.n) } } } } }
        }
    } } }

// ---- os cartões
/** Desenha numa chapa de tamanho certo (três pontos por medida), mostra ela encolhida e deixa guardada pra enviar. Com k = 0, só guarda. */
@Composable private fun NaChapa(g: androidx.compose.ui.graphics.layer.GraphicsLayer, larga: Int, alta: Int, k: Float, c: @Composable () -> Unit) { val w = larga * 3; val h = alta * 3
    Box(Modifier.layout { m, _ -> val p = m.measure(Constraints.fixed(w, h)); layout((w * k).roundToInt(), (h * k).roundToInt()) { if (k > 0) p.placeWithLayer(0, 0) { scaleX = k; scaleY = k; transformOrigin = TransformOrigin(0f, 0f) } else p.place(0, 0) } }.drawWithContent { g.record(size = IntSize(w, h)) { this@drawWithContent.drawContent() }; if (k > 0) drawLayer(g) }) { CompositionLocalProvider(LocalDensity provides Density(3f, 1f)) { c() } } }
suspend fun enviaImagem(i: ImageBitmap, nome: String) { val u = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) { runCatching { Pasta.mandar.listFiles()?.forEach { it.delete() }; val f = java.io.File(Pasta.mandar, "overtone-${System.currentTimeMillis() / 1000}.png"); val b = i.asAndroidBitmap().let { if (it.config == android.graphics.Bitmap.Config.HARDWARE) it.copy(android.graphics.Bitmap.Config.ARGB_8888, false) else it }; f.outputStream().use { b.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }; androidx.core.content.FileProvider.getUriForFile(ctx, "app.overtone.arquivos", f) }.getOrNull() } ?: return
    val q = android.content.Intent(android.content.Intent.ACTION_SEND).setType("image/png").putExtra(android.content.Intent.EXTRA_STREAM, u).addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION); q.clipData = android.content.ClipData.newRawUri(nome, u); ctx.startActivity(android.content.Intent.createChooser(q, null).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK or android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)) }
@Composable private fun CartaoMes(m: Mes, x: Musica) { val t = rememberTom(x.c); Column(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(t.alto, t.fundo, t.baixo))).padding(32.dp)) { Txt(m.nome, 40, 740); Txt(horas(m.min * 60), 19, 550, Color.White.copy(alpha = 0.75f), Modifier.padding(bottom = 22.dp)); Capa(x.c, 296.dp, 14.dp, grande = true); Column(Modifier.padding(top = 22.dp), Arrangement.spacedBy(9.dp)) { m.l.take(5).forEachIndexed { i, y -> Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) { Txt("${i + 1}", 16, 700, m = Modifier.width(14.dp)); Column { Txt(y.t, 15.5, 600); Txt(y.a, 12.5, cor = Color.White.copy(alpha = 0.7f)) } } } } } }
/** Escolher o verso e o formato, ver como fica, e enviar. */
@Composable fun FazCartao(x: Musica) { var alto by remember { mutableStateOf(true) }; val t = rememberTom(x.c); var vs by remember { mutableStateOf(emptyList<Verso>()) }; var de by remember { mutableStateOf<Int?>(null) }; var q by remember { mutableIntStateOf(1) }; val g = rememberGraphicsLayer(); val aqui = rememberCoroutineScope(); val fecha = { Caminho.cartao = null }; LaunchedEffect(x.id) { vs = Acervo.letra(x)?.versos?.filter { it.t.isNotBlank() } ?: emptyList() }
    Folha(fecha) {
        Row(Modifier.fillMaxWidth().padding(horizontal = margem), Arrangement.SpaceBetween, Alignment.CenterVertically) { Box(Modifier.height(44.dp).toque(faz = fecha), Alignment.Center) { Txt(tr("Close", "Fechar"), 16, cor = t2) }; Duas("Story", "Post", !alto) { alto = !it }; Box(Modifier.height(44.dp).toque { aqui.launch { enviaImagem(g.toImageBitmap(), x.t) } }, Alignment.Center) { Txt(tr("Send", "Enviar"), 16, 650) } }
        val a = if (alto) 640 else 360; val dens = LocalDensity.current; val teto = LocalConfiguration.current.screenHeightDp * 0.5f; val k = with(dens) { minOf((LocalConfiguration.current.screenWidthDp - 40).dp.toPx() / 1080, teto.dp.toPx() / (a * 3)) }
        Box(Modifier.fillMaxWidth().height((teto + 24).dp), Alignment.Center) { Box(Modifier.clip(RoundedCornerShape(18.dp)).border(1.dp, Color.White.copy(alpha = 0.14f), RoundedCornerShape(18.dp))) { NaChapa(g, 360, a, k) {
            Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(t.alto, t.fundo, t.baixo))), Alignment.Center) { val d = de
                if (d != null && d < vs.size) Column(Modifier.fillMaxSize().padding(30.dp)) { Spacer(Modifier.weight(1f)); Column(verticalArrangement = Arrangement.spacedBy(if (alto) 12.dp else 7.dp)) { for (i in d until min(vs.size, d + q)) Text(vs[i].t, style = estilo(if (alto) 31 else 25, 700).copy(lineHeight = if (alto) 37.sp else 30.sp), maxLines = 4, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis) }; Spacer(Modifier.weight(1f)); Row(Modifier.padding(top = 12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Capa(x.c, 50.dp, 7.dp); Column { Txt(x.t, 15.5, 650); Txt(x.a, 13.5, cor = Color.White.copy(alpha = 0.7f)) } } }
                else { val w = if (alto) 300.dp else 232.dp; Column(Modifier.width(w)) { Box(Modifier.shadow(20.dp, RoundedCornerShape(14.dp))) { Capa(x.c, w, 14.dp, grande = true) }; Txt(x.t, if (alto) 25 else 19, 700, linhas = if (alto) 2 else 1, m = Modifier.padding(top = if (alto) 24.dp else 14.dp)); Txt(x.a, if (alto) 17 else 14.5, cor = Color.White.copy(alpha = 0.72f), m = Modifier.padding(top = 2.dp)) } } }
        } } }
        if (vs.isNotEmpty()) { Row(Modifier.fillMaxWidth().height(32.dp).padding(horizontal = margem), Arrangement.SpaceBetween, Alignment.CenterVertically) { Txt(tr("Pick a line", "Escolha um verso"), 15, 600); if (de != null) Txt(tr("No lyrics", "Sem letra"), 14.5, 600, t2, Modifier.toque { de = null }) }
            // o verso tocado começa o trecho; tocar num dos três seguintes estica até ele
            LazyColumn(Modifier.height(190.dp), contentPadding = PaddingValues(horizontal = margem)) { items(vs.size) { i -> val d = de; val on = d != null && i >= d && i < d + q; Box(Modifier.fillMaxWidth().heightIn(min = 40.dp).toque(0.99f) { if (d != null && i > d && i < d + 4 && i >= d + q) q = i - d + 1 else if (d == i && q == 1) de = null else { de = i; q = 1 } }, Alignment.CenterStart) { Txt(vs[i].t, 16.5, if (on) 650 else 450, Color.White.copy(alpha = if (on) 1f else 0.5f), linhas = 3) } } } } else Spacer(Modifier.height(16.dp))
    } }
