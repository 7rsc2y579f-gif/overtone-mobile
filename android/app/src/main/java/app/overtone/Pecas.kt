package app.overtone

import android.graphics.BitmapFactory
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.text.input.*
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

/** Os três risquinhos de quem está tocando. */
@Composable fun Pulso(anda: Boolean, cor: Color = Color.White) {
    var s by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(anda) { if (anda) while (true) { withFrameNanos { s = (it / 1_000_000L % 1_000_000L) / 1000f }; delay(40) } }
    Canvas(Modifier.size(18.dp, 16.dp)) { for (i in 0..2) { val h = (if (anda) 5 + 9 * abs(sin(s * (2.6f + i * 0.7f) + i)) else 4f).dp.toPx(); val w = 3.dp.toPx(); drawRoundRect(cor, Offset(size.width / 2 - w / 2 + (i - 1) * 5.5.dp.toPx(), (size.height - h) / 2), Size(w, h), CornerRadius(w / 2)) } }
}
/** Se a música está neste celular, ou quanto já veio. */
@Composable private fun Chegou(id: String) {
    if (id in Baixados.tem) Ic("arrow-down", 12.dp, t3) else Baixados.indo[id]?.let { p -> Anel(p, 13.dp, 2.dp) }
}
@Composable fun Anel(p: Double, lado: Dp, traco: Dp) = Canvas(Modifier.size(lado)) { drawArc(Color.White, -90f, 360f * max(0.06, p).toFloat(), false, style = androidx.compose.ui.graphics.drawscope.Stroke(traco.toPx())) }
@Composable fun Traco(recuo: Dp = 60.dp) = Box(Modifier.padding(start = recuo).fillMaxWidth().height(0.5.dp).background(risco))

/** Uma música numa lista. Com `n`, mostra o número em vez da capa. */
@Composable fun Linha(x: Musica, n: Int? = null, sub: String? = null, lado: Dp = 48.dp, gosto: Boolean = true, tira: (() -> Unit)? = null, toca: () -> Unit) {
    val agora by remember(x.id) { derivedStateOf { Tocador.atual == x } }; val fav by remember(x.id) { derivedStateOf { x.id in Acervo.favoritas } }
    val menu = { Menus.abre(menuMusica(x, tira), x.t, x.a, x.c) }
    Row(Modifier.fillMaxWidth().heightIn(min = if (n == null) lado + 10.dp else 50.dp), verticalAlignment = Alignment.CenterVertically) {
        Row(Modifier.weight(1f).toque(0.985f, segura = menu, faz = toca), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            if (n != null) Box(Modifier.width(26.dp), Alignment.Center) { if (agora) Pulso(Tocador.anda) else Txt("$n", 16, cor = t2) }
            else Box(Modifier.size(lado)) { Capa(x.c, lado, 6.dp); if (agora) Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.5f), RoundedCornerShape(6.dp)), Alignment.Center) { Pulso(Tocador.anda) } }
            Column(Modifier.weight(1f).padding(vertical = 5.dp), Arrangement.spacedBy(2.dp)) { Txt(x.t, 16, 500); val s = sub ?: x.a; if (s.isNotEmpty()) Txt(s, 13.5, cor = t2) }
            if (gosto && fav) Ic("heart-fill", 11.dp, t3)
            Chegou(x.id)
        }
        Box(Modifier.size(40.dp, 44.dp).toque(nome = tr("More", "Mais"), faz = menu), Alignment.CenterEnd) { Ic("dots-three", 22.dp, t2) }
    }
}
/** As linhas de uma lista de músicas, com o risco entre elas. */
fun LazyListScope.linhas(l: List<Musica>, chave: String = "", n: Boolean = false, sub: ((Musica) -> String)? = null, tira: ((Int) -> Unit)? = null, toca: (Int) -> Unit) = items(l.size, { chave + it + l[it].id }, { "linha" }) { i -> Column(Modifier.padding(horizontal = margem)) { if (i > 0) Traco(if (n) 38.dp else 60.dp); Linha(l[i], if (n) (if (l[i].n > 0) l[i].n % 100 else i + 1) else null, sub?.invoke(l[i]) ?: if (n) "" else null, tira = tira?.let { { it(i) } }) { toca(i) } } }

// ---- os menus
/** O que dá pra fazer com uma música que é do amigo: ela não está na biblioteca, então nada de coração, fixar ou playlist. */
private fun menuDoAmigo(x: Musica, noPlayer: Boolean) = buildList {
    add(ItemMenu("download-simple", tr("Keep a copy", "Guardar uma cópia")) { Amigos.pega(listOf(x), x.donoAmigo) })
    if (!noPlayer) { add(ItemMenu("queue", tr("Play next", "Tocar a seguir")) { Tocador.seguida(listOf(x)) }); add(ItemMenu("list", tr("Play last", "Tocar por último")) { Tocador.noFim(listOf(x)) }) } else add(ItemMenu("moon", tr("Sleep timer", "Parar sozinho"), sub = menuSono()))
}
/** Mandar pra um amigo, pôr na playlist de vocês, ou esconder da estante. */
private fun menuPraAmigo(x: Musica): ItemMenu? {
    val e = Amigos; if (e.l.isEmpty()) return null; val k = "a:" + x.a; val so = x.id in e.esconde; val todas = k in e.esconde
    return ItemMenu("users", tr("Friends", "Amigos"), sub = buildList {
        for (o in e.l) add(ItemMenu("export", tr("Send to ${o.nome}", "Mandar pra ${o.nome}")) { e.da(listOf(x), x.t, "", o.id, true) })
        if (e.listas.isNotEmpty()) { add(ItemMenu.RISCO); for (o in e.listas) add(ItemMenu("playlist", tr("Put in ${o.n}", "Pôr em ${o.n}")) { e.poe(listOf(x), o) }) }
        add(ItemMenu.RISCO)
        if (!todas) add(ItemMenu(if (so) "eye" else "eye-slash", if (so) tr("Show this song to friends", "Mostrar essa música") else tr("Hide this song", "Esconder essa música")) { e.poeEsconde(x.id, !so) })
        add(ItemMenu(if (todas) "eye" else "eye-slash", if (todas) tr("Show ${x.a} to friends", "Mostrar ${x.a}") else tr("Hide ${x.a}", "Esconder ${x.a}")) { e.poeEsconde(k, !todas) })
    })
}
fun menuFixa(q: String, nome: String = tr("Pin", "Fixar")) = if (q in Acervo.fixados) ItemMenu("push-pin-slash", tr("Unpin", "Desafixar")) { Acervo.fixa(q) } else ItemMenu("push-pin", nome) { Acervo.fixa(q) }
fun menuMusica(x: Musica, tira: (() -> Unit)? = null, noPlayer: Boolean = false): List<ItemMenu> {
    if (x.deAmigo) return menuDoAmigo(x, noPlayer); val a = Acervo; val t = Tocador; val fav = x.id in a.favoritas
    return buildList {
        add(ItemMenu(if (fav) "heart-fill" else "heart", if (fav) tr("Remove from favorites", "Tirar das favoritas") else tr("Favorite", "Favoritar")) { a.favorita(x) })
        if (!Casa.local) add(if (x.id in Baixados.tem) ItemMenu("trash", tr("Remove download", "Tirar do celular")) { Baixados.tira(listOf(x.id)) } else ItemMenu("download-simple", tr("Download", "Baixar")) { Baixados.baixa(listOf(x)) })
        add(ItemMenu("playlist", tr("Add to playlist", "Pôr numa playlist")) { Caminho.poeEm = listOf(x) })
        if (tira != null) add(ItemMenu("minus-circle", tr("Remove from playlist", "Tirar da playlist"), true, faz = tira))
        add(menuFixa("m:" + x.id, tr("Pin song", "Fixar música"))); add(ItemMenu("export", tr("Share", "Enviar")) { Caminho.cartao = x }); menuPraAmigo(x)?.let(::add)
        add(ItemMenu.RISCO)
        if (!noPlayer) { add(ItemMenu("queue", tr("Play next", "Tocar a seguir")) { t.seguida(listOf(x)) }); add(ItemMenu("list", tr("Play last", "Tocar por último")) { t.noFim(listOf(x)) }) }
        add(ItemMenu("broadcast", tr("Create station", "Fazer uma rádio")) { t.estacao(listOf(x), x.t) }); add(ItemMenu.RISCO)
        a.album(x)?.let { o -> add(ItemMenu("disc", tr("Go to album", "Ir pro álbum")) { Caminho.vai("album", o.k) }) }
        for (n in x.ps.take(4)) if (n in a.porArtista) add(ItemMenu("microphone-stage", if (x.ps.size == 1) tr("Go to artist", "Ir pro artista") else n) { Caminho.vai("artista", n) })
        if (a.versoes(x).size > 1) add(ItemMenu("swap", tr("Other versions", "Outras versões")) { Caminho.vai("versoes", x.id) })
        if (noPlayer && t.longe == null) { val s = Relogio.seg
            if (Habito.comeco(x.id) > 0) add(ItemMenu("arrow-counter-clockwise", tr("Start from the beginning", "Começar do início")) { Habito.comeca(x, 0.0) })
            else if (s in 5.0..120.0) add(ItemMenu("skip-forward", tr("Always start at ${relogio(s)}", "Começar sempre em ${relogio(s)}")) { Habito.comeca(x, s) }) }
        add(if (Habito.descansa(x.id)) ItemMenu("shuffle", tr("Back to shuffle", "Voltar pro aleatório")) { Habito.acorda(x.id) } else ItemMenu("moon-stars", tr("Rest from shuffle", "Descansar do aleatório")) { Habito.descansar(x) })
        if (noPlayer) add(ItemMenu("moon", tr("Sleep timer", "Parar sozinho"), sub = menuSono()))
        add(ItemMenu("info", tr("View credits", "Ver créditos")) { Caminho.creditos = x })
    }
}
fun menuLista(l: List<Musica>, nome: String, fixo: String): List<ItemMenu> { val ids = l.map { it.id }; return buildList {
    if (!Casa.local) add(if (Baixados.todas(ids)) ItemMenu("trash", tr("Remove download", "Tirar do celular"), true) { Baixados.tira(ids) } else ItemMenu("download-simple", tr("Download", "Baixar")) { Baixados.baixa(l) })
    if (fixo.isNotEmpty()) add(menuFixa(fixo)); add(ItemMenu("playlist", tr("Add to playlist", "Pôr numa playlist")) { Caminho.poeEm = l }); add(ItemMenu.RISCO)
    add(ItemMenu("queue", tr("Play next", "Tocar a seguir")) { Tocador.seguida(l) }); add(ItemMenu("list", tr("Play last", "Tocar por último")) { Tocador.noFim(l) }); add(ItemMenu("broadcast", tr("Create station", "Fazer uma rádio")) { Tocador.estacao(l, nome) })
} }
/** Daqui a quanto tempo o som para. */
fun menuSono(): List<ItemMenu> = buildList {
    if (Sono.ligado || Livros.sonoCap != null) { add(ItemMenu("x", Sono.ate?.let { tr("Turn off, ${max(1, (it - System.currentTimeMillis()) / 60000)} min left", "Desligar, faltam ${max(1, (it - System.currentTimeMillis()) / 60000)} min") } ?: tr("Turn off", "Desligar"), true) { Sono.tira() }); add(ItemMenu.RISCO) }
    for (m in listOf(5, 10, 15, 30, 45, 60)) add(ItemMenu("clock", tr("In $m minutes", "Em $m minutos")) { Sono.poe(m); Recado.diz(tr("Stops in $m minutes", "Para em $m minutos")) })
    add(ItemMenu("moon", if (Livros.ligado) tr("When this chapter ends", "No fim do capítulo") else tr("When this song ends", "No fim da música")) { Sono.fim(); Recado.diz(if (Livros.ligado) tr("Stops when the chapter ends", "Para no fim do capítulo") else tr("Stops when the song ends", "Para no fim da música")) })
}

// ---- os cartões
/** Um cartão com capa, nome e uma linha embaixo. */
@Composable fun Cartao(c: String, t: String, s: String, lado: Dp = 114.dp, redondo: Boolean = false, segura: (() -> Unit)? = null, faz: () -> Unit) =
    Column(Modifier.width(lado).toque(0.97f, segura = segura, faz = faz), Arrangement.spacedBy(3.dp), if (redondo) Alignment.CenterHorizontally else Alignment.Start) {
        Capa(c, lado, if (redondo) lado / 2 else 9.dp, Modifier.padding(bottom = 4.dp)); Txt(t, 14.5, 500, meio = redondo); if (s.isNotEmpty()) Txt(s, 13, cor = t2, meio = redondo)
    }
@Composable fun CartaoAlbum(o: Album, lado: Dp = 114.dp) = Cartao(o.c, o.t, o.a, lado, segura = { Menus.abre(menuLista(Acervo.m(o.l), o.t, "al:" + o.k), o.t, o.a, o.c) }) { Caminho.vai("album", o.k) }
/** O título de uma parte da página, com ou sem seta pra ver tudo. */
@Composable fun Cabeca(t: String, m: Modifier = Modifier, r: Rota? = null) = Row(m.padding(horizontal = margem).fillMaxWidth().then(if (r != null) Modifier.toque(0.98f) { Caminho.vai(r.o, r.q) } else Modifier).semantics { heading() }, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) { Txt(t, 20, 650); if (r != null) Ic("caret-right", 15.dp, t2) }
@Composable fun Fita(vao: Dp = 13.dp, c: LazyListScope.() -> Unit) { val e = rememberLazyListState(); LazyRow(state = e, contentPadding = PaddingValues(horizontal = margem), horizontalArrangement = Arrangement.spacedBy(vao), content = c) }

/** A capa preenchendo o espaço que tiver, cortando o que sobra. */
@Composable fun CapaCheia(c: String, m: Modifier = Modifier, lado: Int = 720, filtro: ColorFilter? = null) {
    val i = rememberCapa(c, passos((lado / 3).dp)); Box(m.background(Color(0xFF1F1F1F))) { if (i != null) Image(i, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop, filterQuality = FilterQuality.High, colorFilter = filtro) }
}
private fun Modifier.mascara(b: Brush) = graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(b, blendMode = BlendMode.DstIn) }
/** A capa de borda a borda no alto da tela. Ela aparece inteira; embaixo dela continua um reflexo borrado, que some na cor da página. */
@Composable fun CapaAlta(c: String, larga: Dp, alto: Dp, some: Float = 0.62f, m: Modifier = Modifier) = Box(m.size(larga, alto).mascara(Brush.verticalGradient(0f to Color.Black, some to Color.Black, 1f to Color.Transparent)).clipToBounds()) {
    CapaCheia(c, Modifier.requiredSize(larga).align(Alignment.TopCenter).offset(y = larga - 1.dp).graphicsLayer { scaleY = -1f }.blur(18.dp), 240)
    CapaCheia(c, Modifier.requiredSize(larga).align(Alignment.TopCenter).blur(18.dp), 240)
    CapaCheia(c, Modifier.requiredSize(larga).align(Alignment.TopCenter).mascara(Brush.verticalGradient(0.86f to Color.Black, 1f to Color.Transparent)), 3 * 360)
}
private val cinza = ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f); val k = 1.25f; val d = 128 * (1 - k); timesAssign(ColorMatrix(floatArrayOf(k, 0f, 0f, 0f, d, 0f, k, 0f, 0f, d, 0f, 0f, k, 0f, d, 0f, 0f, 0f, 1f, 0f))) })
/** Uma capa em duas cores, como nos gêneros. */
@Composable fun Duotom(c: String, t: String, cor: List<String>, m: Modifier = Modifier, alto: Dp = 104.dp, letra: Double = 16.0, faz: () -> Unit) {
    val a = hex(cor.firstOrNull() ?: "#8a8f98"); val b = hex(cor.lastOrNull() ?: "#30343b")
    Box(m.height(alto).toque(0.97f, faz = faz).clip(RoundedCornerShape(11.dp))) {
        CapaCheia(c, Modifier.fillMaxSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(b, blendMode = BlendMode.Screen); drawRect(a, blendMode = BlendMode.Multiply) }, filtro = cinza)
        Text(t, Modifier.align(Alignment.BottomStart).padding(12.dp), style = estilo(letra, 650).copy(shadow = Shadow(Color.Black.copy(alpha = 0.45f), Offset(0f, 2f), 12f)), maxLines = 2)
    }
}
/** Quatro capas num quadrado só, ou uma quando não há quatro diferentes. */
@Composable fun Mosaico(l: List<Musica>, lado: Dp, raio: Dp = 8.dp) {
    val q = remember(l) { l.asSequence().map { it.c }.filter { it.isNotEmpty() }.distinct().take(4).toList() }
    if (q.size < 4) Capa(q.firstOrNull() ?: "", lado, raio, nada = "playlist") else Column(Modifier.size(lado).clip(RoundedCornerShape(raio))) { for (i in 0..1) Row { for (j in 0..1) Capa(q[i * 2 + j], lado / 2, 0.dp) } }
}
fun nMusicas(n: Int) = if (n == 1) tr("1 song", "1 música") else tr("$n songs", "$n músicas")

// ---- botões e campos
/** Um botão largo, da largura da página ou dividido com outro. */
@Composable fun Largo(ic: String, t: String, m: Modifier = Modifier, cheio: Boolean = false, alto: Dp = 46.dp, vale: Boolean = true, faz: () -> Unit) { val cor = if (cheio) Color.Black.copy(alpha = 0.88f) else Color.White
    Row(m.fillMaxWidth().height(alto).toque(0.97f, vale = vale, faz = faz).alpha(if (vale) 1f else 0.45f).background(if (cheio) Color.White else chapa, RoundedCornerShape(12.dp)).padding(horizontal = 12.dp), Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) { if (ic.isNotEmpty()) Ic(ic, 17.dp, cor); Txt(t, 15.5, 600, cor) } }
/** Tocar e misturar, lado a lado. */
@Composable fun Dupla(m: Modifier = Modifier, vale: Boolean = true, toca: () -> Unit, mistura: () -> Unit) = Row(m, Arrangement.spacedBy(12.dp)) { Largo("play-fill", tr("Play", "Tocar"), Modifier.weight(1f), vale = vale, faz = toca); Largo("shuffle", tr("Shuffle", "Misturar"), Modifier.weight(1f), vale = vale, faz = mistura) }
@Composable fun Ficha(t: String, on: Boolean, faz: () -> Unit) = Box(Modifier.height(36.dp).toque(faz = faz).background(if (on) Color.White.copy(alpha = 0.94f) else chapa, CircleShape).padding(horizontal = 15.dp), Alignment.Center) { Txt(t, 14.5, 600, if (on) Color.Black.copy(alpha = 0.88f) else Color.White) }
@Composable fun Pilula(t: String, forte: Boolean = false, faz: () -> Unit) = Box(Modifier.height(36.dp).toque(faz = faz).background(if (forte) Color.White else Color.White.copy(alpha = 0.15f), CircleShape).padding(horizontal = 15.dp), Alignment.Center) { Txt(t, 14.5, 600, if (forte) Color.Black.copy(alpha = 0.88f) else Color.White) }
/** Duas escolhas numa faixa só. */
@Composable fun Duas(a: String, b: String, v: Boolean, faz: (Boolean) -> Unit) = Row(Modifier.height(34.dp).background(Color.White.copy(alpha = 0.13f), CircleShape).padding(3.dp)) { for ((t, q) in listOf(a to false, b to true)) Box(Modifier.fillMaxHeight().toque { faz(q) }.background(if (v == q) Color.White.copy(alpha = 0.92f) else Color.Transparent, CircleShape).padding(horizontal = 14.dp), Alignment.Center) { Txt(t, 14.5, 600, if (v == q) Color.Black.copy(alpha = 0.88f) else Color.White) } }
@Composable fun Girando(m: Modifier = Modifier, lado: Dp = 26.dp, cor: Color = Color.White.copy(alpha = 0.7f)) = Box(m, Alignment.Center) { CircularProgressIndicator(Modifier.size(lado), cor, 2.5.dp, Color.Transparent) }
/** Um fio de progresso. */
@Composable fun Fio(v: Double, m: Modifier = Modifier, alto: Dp = 3.dp) = Box(m.fillMaxWidth().height(alto).drawBehind { val r = CornerRadius(size.height / 2); drawRoundRect(Color.White.copy(alpha = 0.18f), cornerRadius = r); drawRoundRect(Color.White.copy(alpha = 0.85f), size = Size(size.width * v.coerceIn(0.0, 1.0).toFloat(), size.height), cornerRadius = r) })
@Composable fun Chave(v: Boolean, m: Modifier = Modifier, vale: Boolean = true, faz: (Boolean) -> Unit) = Switch(v, faz, m, enabled = vale, colors = SwitchDefaults.colors(Color.White, Color(0xFF46B866), Color.Transparent, uncheckedThumbColor = Color.White, uncheckedTrackColor = Color.White.copy(alpha = 0.18f), uncheckedBorderColor = Color.Transparent))
/** Um botão de correr, de 0 a 1. */
@Composable fun Regua(v: Double, m: Modifier = Modifier, solta: () -> Unit = {}, faz: (Double) -> Unit) {
    val f by rememberUpdatedState(faz); val s by rememberUpdatedState(solta)
    Box(m.fillMaxWidth().height(30.dp).pointerInput(Unit) { detectTapGestures { f((it.x / size.width).toDouble().coerceIn(0.0, 1.0)); s() } }.pointerInput(Unit) { detectHorizontalDragGestures(onDragEnd = { s() }, onDragCancel = { s() }) { c, _ -> c.consume(); f((c.position.x / size.width).toDouble().coerceIn(0.0, 1.0)) } }
        .drawBehind { val h = 5.dp.toPx(); val y = (size.height - h) / 2; val x = size.width * v.toFloat().coerceIn(0f, 1f); val r = CornerRadius(h / 2); drawRoundRect(Color.White.copy(alpha = 0.2f), Offset(0f, y), Size(size.width, h), r); drawRoundRect(Color.White, Offset(0f, y), Size(x, h), r); drawCircle(Color.White, 8.dp.toPx(), Offset(x.coerceIn(8.dp.toPx(), size.width - 8.dp.toPx()), size.height / 2)) }.semantics { progressBarRangeInfo = ProgressBarRangeInfo(v.toFloat(), 0f..1f); setProgress { f(it.toDouble()); s(); true } })
}
@Composable fun Campo(v: String, muda: (String) -> Unit, dica: String, m: Modifier = Modifier, ic: String = "", foca: Boolean = false, tipo: KeyboardType = KeyboardType.Text, acao: ImeAction = ImeAction.Done, segredo: Boolean = false, limpa: Boolean = false, pronto: () -> Unit = {}) {
    val q = remember { FocusRequester() }; val foco = LocalFocusManager.current; if (foca) LaunchedEffect(Unit) { delay(120); runCatching { q.requestFocus() } }
    BasicTextField(v, muda, m.fillMaxWidth().focusRequester(q), textStyle = estilo(16.5), singleLine = true, cursorBrush = SolidColor(Color.White), visualTransformation = if (segredo) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(if (tipo == KeyboardType.Text) KeyboardCapitalization.Sentences else KeyboardCapitalization.None, tipo == KeyboardType.Text, tipo, acao), keyboardActions = KeyboardActions { if (acao == ImeAction.Search) foco.clearFocus(); pronto() }) { dentro ->
        Row(Modifier.heightIn(min = 46.dp).background(Color.White.copy(alpha = 0.13f), RoundedCornerShape(14.dp)).padding(horizontal = 14.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
            if (ic.isNotEmpty()) Ic(ic, 18.dp, t2); Box(Modifier.weight(1f)) { if (v.isEmpty()) Txt(dica, 16.5, cor = Color.White.copy(alpha = 0.45f)); dentro() }; if (limpa && v.isNotEmpty()) BotaoIc("x", tr("Clear", "Limpar"), 16.dp, 34.dp, t2) { muda("") }
        }
    }
}
@Composable fun Vazio(ic: String, t: String, s: String = "", m: Modifier = Modifier, botao: String = "", faz: () -> Unit = {}) = Column(m.fillMaxWidth().padding(40.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) { Ic(ic, 40.dp, t3); Txt(t, 18, 600, linhas = 4, meio = true); if (s.isNotEmpty()) Txt(s, 15, cor = t2, linhas = 8, meio = true); if (botao.isNotEmpty()) Box(Modifier.padding(top = 8.dp)) { Pilula(botao, true, faz) } }

// ---- a página
/** O alto das abas: o nome grande e os botões da página. */
@Composable fun Titulo(t: String, botoes: @Composable RowScope.() -> Unit = {}) = Row(Modifier.fillMaxWidth().padding(start = margem, end = margem - 11.dp, top = 4.dp).height(44.dp), verticalAlignment = Alignment.CenterVertically) { Txt(t, 30, 700, m = Modifier.weight(1f).semantics { heading() }, aperta = -0.7f); botoes() }
/** Uma página que abriu por cima: voltar, o nome no meio e os botões. Com `sobre`, o conteúdo começa atrás do alto da tela e o nome só aparece quando ele sobe. */
@Composable fun Pagina(titulo: String, cor: String? = null, fixo: Tom? = null, sobre: Boolean = false, estado: LazyListState = rememberLazyListState(), botoes: @Composable RowScope.() -> Unit = {}, puxa: (suspend () -> Unit)? = null, pe: (@Composable () -> Unit)? = null, vao: Dp = 0.dp, c: LazyListScope.() -> Unit) {
    val aqui = rememberCoroutineScope(); var indo by remember { mutableStateOf(false) }; val alto = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    Box(Modifier.fillMaxSize().naCor(cor ?: capaDeAgora(), fixo)) {
        val lista = @Composable { LazyColumn(Modifier.fillMaxSize(), estado, PaddingValues(top = if (sobre) 0.dp else 8.dp, bottom = 28.dp), verticalArrangement = Arrangement.spacedBy(vao), content = c) }
        Column(Modifier.fillMaxSize().padding(top = if (sobre) 0.dp else alto + 48.dp)) { Box(Modifier.weight(1f)) { if (puxa != null) PullToRefreshBox(indo, { aqui.launch { indo = true; puxa(); indo = false } }) { lista() } else lista() }; pe?.invoke() }
        val some by remember { derivedStateOf { estado.firstVisibleItemIndex > 0 } }; val f by animateFloatAsState(if (!sobre || some) 1f else 0f, label = "topo"); val t = fixo ?: rememberTom(cor ?: capaDeAgora())
        if (sobre) Box(Modifier.fillMaxWidth().height(alto + 48.dp).alpha(f).background(t.fundo))
        Row(Modifier.padding(top = alto).fillMaxWidth().height(48.dp).padding(horizontal = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(if (sobre) Modifier.background(Color.Black.copy(alpha = 0.28f * (1 - f)), CircleShape) else Modifier) { BotaoIc("caret-left", tr("Back", "Voltar"), 21.dp) { Caminho.volta() } }
            Txt(titulo, 16.5, 650, m = Modifier.weight(1f).alpha(f).padding(horizontal = 8.dp)); botoes()
        }
    }
}
/** Arrastar pra mudar de lugar numa lista: o item segue o dedo e os outros abrem espaço. */
class Arruma(private val e: LazyListState, private val primeiro: () -> Int, private val n: () -> Int, private val move: (Int, Int) -> Unit) {
    var quem by mutableStateOf(-1); private set
    var anda by mutableFloatStateOf(0f); private set
    fun pega(i: Int) { quem = i; anda = 0f }
    fun arrasta(d: Float) {
        anda += d; val v = e.layoutInfo.visibleItemsInfo; val eu = v.firstOrNull { it.index == quem + primeiro() } ?: return; val meio = eu.offset + anda + eu.size / 2
        val o = v.firstOrNull { it.index != eu.index && meio.toInt() in it.offset..(it.offset + it.size) } ?: return; val para = o.index - primeiro(); if (para !in 0 until n()) return
        if (para > quem && meio < o.offset + o.size / 2 || para < quem && meio > o.offset + o.size / 2) return
        anda += eu.offset - (if (para > quem) o.offset + o.size - eu.size else o.offset); move(quem, para); quem = para
    }
    fun solta() { quem = -1; anda = 0f }
}
@Composable fun Modifier.pegador(a: Arruma, i: Int): Modifier { val n by rememberUpdatedState(i); return pointerInput(a) { detectDragGestures({ a.pega(n) }, { a.solta() }, { a.solta() }) { c, d -> c.consume(); a.arrasta(d.y) } } }
