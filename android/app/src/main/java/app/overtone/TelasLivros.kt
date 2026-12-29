package app.overtone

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

/** A capa de um livro, em pé. Sem capa, o nome dele faz as vezes. */
@Composable fun CapaLivro(c: String, t: String, larga: Dp, raio: Dp = 7.dp, m: Modifier = Modifier) {
    val i = if (c.isEmpty()) null else rememberCapa(c, if (larga > 130.dp) listOf(240, 720) else listOf(240)); val f = RoundedCornerShape(raio); val h = remember(t) { t.toByteArray().fold(7u) { a, b -> a * 31u + b.toUByte() } % 360u }.toFloat()
    Box(m.size(larga, larga * 1.5f).clip(f).background(Brush.verticalGradient(listOf(Color.hsv(h, 0.35f, 0.42f), Color.hsv(h, 0.45f, 0.22f)))).border(0.5.dp, Color.White.copy(alpha = 0.1f), f)) {
        if (i != null) Image(i, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop, filterQuality = FilterQuality.High)
        else { val tam = with(LocalDensity.current) { (larga * 0.13f).toSp() }; Text(t, Modifier.padding(larga * 0.1f), Color.White.copy(alpha = 0.92f), fontSize = tam, fontWeight = androidx.compose.ui.text.font.FontWeight.SemiBold, fontFamily = androidx.compose.ui.text.font.FontFamily.Serif, lineHeight = tam * 1.2f, maxLines = 5, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis) }
    }
}
@Composable fun CapaLivro(l: LivroMeu, larga: Dp, raio: Dp = 7.dp, m: Modifier = Modifier) = CapaLivro(l.arte, l.t, larga, raio, m)
/** "2 h 10 min", "18 min". */
fun horas(s: Double): String { val m = max(1, (s / 60).toInt()); return if (m < 60) "$m min" else tr("${m / 60} hr ${m % 60} min", "${m / 60} h ${m % 60} min") }
fun menuLivro(m: LivroMeu, noLivro: Boolean = false) = listOfNotNull(if (m.gr.isEmpty()) null else ItemMenu("arrow-line-down", tr("Free up space, keep the book", "Liberar espaço, o livro fica")) { Livros.esvazia(m.id) }, ItemMenu("trash", tr("Remove book", "Tirar o livro"), true) { if (noLivro) Caminho.volta(); Livros.apaga(m.id) })
/** Quem escolhe o arquivo é o próprio Android. */
@Composable fun rememberAbreLivro(): () -> Unit { val l = androidx.activity.compose.rememberLauncherForActivityResult(androidx.activity.result.contract.ActivityResultContracts.OpenDocument()) { u -> if (u != null) Livros.le(u) }; return { runCatching { l.launch(arrayOf("application/epub+zip", "application/pdf", "text/plain")) } } }
@Composable private fun rememberTres() = ((minOf(LocalConfiguration.current.screenWidthDp, LocalConfiguration.current.screenHeightDp).dp - margem * 2 - 26.dp) / 3)

@Composable fun PaginaLivros() {
    val e = Livros; val l = e.l; val resto = l.drop(1); val casa = Servidor.fora; val fora = e.prontos.filter { p -> l.none { it.id == p.id } }; val abre = rememberAbreLivro(); val aqui = rememberCoroutineScope(); val w = rememberTres()
    LaunchedEffect(Unit) { e.buscaProntos(); Servidor.busca() }
    Pagina("Audiobooks", l.firstOrNull()?.arte ?: "", if (l.firstOrNull()?.capa == true) null else Tom(), botoes = { BotaoIc("plus", tr("Add a book", "Pôr um livro")) { abre() } }, puxa = { e.buscaProntos(); Servidor.busca() }) {
        e.lendo?.let { n -> item("lendo") { Row(Modifier.padding(horizontal = margem).fillMaxWidth().height(48.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Girando(); Txt(if (n.second > 0) tr("Reading page ${n.first} of ${n.second}", "Lendo a página ${n.first} de ${n.second}") else tr("Opening the book", "Abrindo o livro"), 15, m = Modifier.weight(1f)); Box(Modifier.height(44.dp).toque { e.deixaDeLer() }, Alignment.Center) { Txt(tr("Cancel", "Cancelar"), 15, 600) } } } }
        if (l.isEmpty() && fora.isEmpty() && casa.isEmpty()) { if (e.lendo == null) item("vazio") { Vazio("headphones", tr("Turn a book into an audiobook", "Transforme um livro em audiobook"), tr("Open a PDF, EPUB or TXT and a narrator reads it for you, with your own free Google key.", "Abra um PDF, EPUB ou TXT e um narrador lê pra você, com a sua própria chave grátis do Google."), Modifier.padding(top = 60.dp), tr("Open a book", "Abrir um livro"), abre) } }
        else {
            l.firstOrNull()?.let { m -> item("agora") { Agora(m) } }
            if (resto.isNotEmpty()) { item("t1") { Cabeca(tr("On your shelf", "Na sua estante"), Modifier.padding(top = 30.dp, bottom = 14.dp)) }; tres(resto, { "m" + it.id }) { m, mo -> Rotulo(mo.toque(0.97f, segura = { Menus.abre(menuLivro(m), m.t, m.a) }) { Caminho.vai("livro", m.id) }, m.t, if (m.ouvidas == 0) m.a else tr("${horas(m.falta)} left", "faltam ${horas(m.falta)}")) { CapaLivro(m, w) } } }
            if (fora.isNotEmpty()) { item("t2") { Cabeca(tr("Already recorded", "Já gravados"), Modifier.padding(top = 30.dp, bottom = 14.dp)) }; tres(fora, { "p" + it.id }) { p, mo -> Rotulo(mo.toque(0.97f) { aqui.launch { e.pega(p)?.let { Caminho.vai("livro", it) } } }, p.t, p.a) { CapaLivro(p.arte, p.t, w) } } }
            if (casa.isNotEmpty()) { item("t3") { Cabeca(tr("On your server", "No seu servidor"), Modifier.padding(top = 30.dp, bottom = 14.dp), Rota("livrosServidor")) }; tres(casa.take(6), { "s" + it.id }) { x, mo -> LivroDaCasa(x, w, mo) }
                if (casa.size > 6) item("todos") { Box(Modifier.padding(horizontal = margem).padding(top = 14.dp).fillMaxWidth().height(46.dp).toque(0.98f) { Caminho.vai("livrosServidor") }.background(chapa, RoundedCornerShape(12.dp)), Alignment.Center) { Txt(tr("See all ${casa.size}", "Ver os ${casa.size}"), 15, 600) } } }
        }
    }
}
@Composable private fun Rotulo(m: Modifier, t: String, s: String, c: @Composable () -> Unit) = Column(m, Arrangement.spacedBy(2.dp)) { c(); Spacer(Modifier.height(5.dp)); Txt(t, 14, 550); Txt(s, 12.5, cor = t2) }
/** Um livro do servidor: um toque traz o arquivo e abre pra conferir. Outro toque desiste. */
@Composable private fun LivroDaCasa(x: LivroCasa, w: Dp, m: Modifier) { val s = Servidor; val vem = s.indo == x.id
    Rotulo(m.toque(0.97f, "${x.t}, ${x.a}") { if (vem) s.cancela() else s.abre(x) }, x.t, if (vem) tr("Opening", "Abrindo") else x.a.ifEmpty { Espaco.peso(x.tam) }) { Box { CapaLivro(x.arte, x.t, w); if (vem) Box(Modifier.matchParentSize().background(Color.Black.copy(alpha = 0.6f), RoundedCornerShape(7.dp)), Alignment.Center) { if (s.feito > 0 && s.feito < 1) Anel(s.feito, 36.dp, 3.dp) else Girando(cor = Color.White) } } } }
/** Todos os livros do servidor, com busca. */
@Composable fun PaginaServidor() {
    var q by rememberSaveable { mutableStateOf("") }; val s = Servidor; val k = Servidor.liso(q); val l = s.fora.filter { k.isEmpty() || k in Servidor.liso(it.t + it.a) }; val w = rememberTres()
    LaunchedEffect(Unit) { s.busca() }; DisposableEffect(Unit) { onDispose { if (s.indo != null && Livros.novo == null && Livros.lendo == null) s.cancela() } }
    Pagina(tr("On your server", "No seu servidor"), capaDeAgora(), puxa = { s.busca() }) {
        item("busca") { Campo(q, { q = it }, tr("Title or author", "Título ou autor"), Modifier.padding(horizontal = margem).padding(bottom = 14.dp), "magnifying-glass", limpa = true) }
        if (s.l.isEmpty()) item { if (!s.pronta && s.erro.isEmpty()) Girando(Modifier.fillMaxWidth().padding(top = 120.dp)) else if (s.erro.isNotEmpty()) Vazio("wifi-high", tr("The server didn't answer", "O servidor não respondeu"), s.erro) else Vazio("book-open", tr("No books on the server", "Nenhum livro no servidor")) }
        else if (l.isEmpty()) item { Vazio("magnifying-glass", if (q.isEmpty()) tr("They're all on your shelf", "Todos já estão na sua estante") else tr("Nothing for “$q”", "Nada com “$q”")) }
        else { item("dica") { Txt(tr("Tap a book to choose the voices and start listening.", "Toque num livro pra escolher as vozes e começar a ouvir."), 14, cor = t2, linhas = 2, m = Modifier.padding(horizontal = margem).padding(bottom = 14.dp)) }; tres(l, { it.id }) { x, m -> LivroDaCasa(x, w, m) } }
    }
}
@Composable private fun BotaoOuve(m: LivroMeu, cheio: Boolean) { val e = Livros; val anda = e.ligado && e.quer && e.id == m.id
    Row((if (cheio) Modifier.fillMaxWidth().height(50.dp) else Modifier.height(38.dp)).toque(0.97f) { if (anda) e.pausa(true) else e.continua(m.id) }.background(Color.White, CircleShape).padding(horizontal = 16.dp), Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) { Ic(if (anda) "pause-fill" else "play-fill", if (cheio) 16.dp else 14.dp, Color.Black); Txt(if (anda) tr("Pause", "Pausar") else if (m.ouvidas > 0) tr("Continue", "Continuar") else tr("Listen", "Ouvir"), if (cheio) 17 else 15, 600, Color.Black) } }
/** O livro que está sendo ouvido, no alto da estante. */
@Composable private fun Agora(m: LivroMeu) = Row(Modifier.padding(horizontal = margem).padding(top = 8.dp), Arrangement.spacedBy(18.dp), Alignment.CenterVertically) {
    CapaLivro(m, 124.dp, 9.dp, Modifier.toque(0.98f, m.t, { Menus.abre(menuLivro(m), m.t, m.a) }) { Caminho.vai("livro", m.id) }.shadow(14.dp, RoundedCornerShape(9.dp)))
    Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) { Txt(m.t, 21, 680, linhas = 3); if (m.a.isNotEmpty()) Txt(m.a, 15, cor = t2); if (m.ouvidas > 0) { Txt(m.nomeCap, 13.5, cor = t2, m = Modifier.padding(top = 6.dp)); Fio(m.feito, Modifier.padding(vertical = 5.dp)) }; Row(Modifier.padding(top = 6.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { BotaoOuve(m, false); Txt(horas(m.falta), 13.5, cor = t2) } }
}

/** Escolher uma voz, ouvindo cada uma antes. */
@Composable private fun ColumnScope.ListaVozes(t: String, v: String, modelo: Int, volta: () -> Unit, faz: (String) -> Unit) {
    DisposableEffect(Unit) { onDispose { Livros.paraProva() } }; androidx.activity.compose.BackHandler { volta() }
    TopoFolha(t, tr("Back", "Voltar"), volta)
    LazyColumn(Modifier.weight(1f, false), contentPadding = PaddingValues(horizontal = margem, vertical = 8.dp)) {
        items(Nomes.vozes) { (k, _) -> Row(Modifier.fillMaxWidth().height(48.dp), verticalAlignment = Alignment.CenterVertically) { Row(Modifier.weight(1f).fillMaxHeight().toque(0.985f) { faz(k) }.semantics { selected = v == k }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Box(Modifier.size(17.dp)) { if (v == k) Ic("check", 17.dp) }; Txt(Nomes.voz(k), 16.5, if (v == k) 600 else 400) }; BotaoIc(if (Livros.provando == k) "pause-fill" else "play-fill", tr("Hear this voice", "Ouvir essa voz"), 16.dp) { Livros.prova(k, modelo) } } }
        item { Txt(tr("The first time you hear a voice uses one of the day's free requests. After that it is saved.", "A primeira vez que você ouve uma voz gasta um dos pedidos grátis do dia. Depois ela fica guardada."), 13, cor = t2, linhas = 4, m = Modifier.padding(vertical = 12.dp)) }
    }
}
@Composable private fun ColumnScope.ListaJeitos(v: Int, modelo: Int, volta: () -> Unit, faz: (Int) -> Unit) {
    DisposableEffect(Unit) { onDispose { Livros.paraProva() } }; androidx.activity.compose.BackHandler { volta() }
    TopoFolha(tr("Narration", "Narração"), tr("Back", "Voltar"), volta)
    LazyColumn(Modifier.weight(1f, false), contentPadding = PaddingValues(horizontal = margem, vertical = 8.dp)) {
        items(Nomes.jeitos.size) { i -> val x = Nomes.jeitos[i]; val k = "jeito$i"; Row(Modifier.fillMaxWidth().heightIn(min = 60.dp), verticalAlignment = Alignment.CenterVertically) { Row(Modifier.weight(1f).toque(0.985f) { faz(i) }.semantics { selected = v == i }.padding(vertical = 8.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Box(Modifier.size(17.dp)) { if (v == i) Ic("check", 17.dp) }; Column { Txt(x.nome, 16.5, if (v == i) 600 else 450); Txt(x.diz, 13.5, cor = t2, linhas = 2) } }; BotaoIc(if (Livros.provando == k) "pause-fill" else "play-fill", tr("Hear this style", "Ouvir esse jeito"), 16.dp) { Livros.prova(k, modelo) } } }
        item { Txt(tr("The first time you hear a style uses one of the day's free requests. After that it is saved.", "A primeira vez que você ouve um jeito gasta um dos pedidos grátis do dia. Depois ele fica guardado."), 13, cor = t2, linhas = 4, m = Modifier.padding(vertical = 12.dp)) }
    }
}
@Composable private fun Vozes(tom: Int, mulher: Boolean, poeMulher: (Boolean) -> Unit, narra: String, fala: String, modelo: Int, abre: (String) -> Unit, poeModelo: (Int) -> Unit) = Bloco(tr("Voices", "Vozes")) {
    LinhaVal(tr("Narration", "Narração"), Nomes.jeitos.getOrElse(tom) { Nomes.jeitos[0] }.nome) { abre("jeito") }; LinhaVal(tr("Narrator", "Narrador"), Nomes.voz(narra)) { abre("narra") }; LinhaVal(tr("Characters", "Personagens"), Nomes.voz(fala)) { abre("fala") }
    LinhaChave(tr("Woman's voice for female characters", "Voz de mulher pras personagens"), tr("Works out who is speaking. The narrator plays the men.", "Percebe sozinho quem fala. O narrador faz os homens."), mulher) { poeMulher(it) }
    LinhaVal(tr("Model", "Modelo"), Nomes.modelos.getOrElse(modelo) { "" }) { Menus.abre(Nomes.modelos.mapIndexed { i, n -> ItemMenu("", n, marcado = i == modelo) { poeModelo(i) } }, tr("Model", "Modelo")) }
}
/** Antes de entrar na estante, a pessoa confere o que vai ser lido. */
@Composable fun Confere(v: LivroAberto) {
    var t by remember { mutableStateOf(v.t) }; var a by remember { mutableStateOf(v.a) }; val u = Livros.l.firstOrNull(); var narra by remember { mutableStateOf(u?.narra?.ifEmpty { null } ?: "Achird") }; var fala by remember { mutableStateOf(u?.fala?.ifEmpty { null } ?: "Algenib") }; var modelo by remember { mutableIntStateOf(0) }; var tom by remember { mutableIntStateOf(u?.tom ?: 0) }; var mulher by remember { mutableStateOf(Livros.prefereMulher) }; var qual by remember { mutableStateOf("") }; var indo by remember { mutableStateOf(false) }; val aqui = rememberCoroutineScope()
    Folha({ if (!indo) Livros.deixaDeLer() }) { if (qual == "jeito") ListaJeitos(tom, modelo, { qual = "" }) { tom = it; narra = Nomes.jeitos[it].narra; fala = Nomes.jeitos[it].fala } else if (qual.isNotEmpty()) ListaVozes(if (qual == "narra") tr("Narrator", "Narrador") else tr("Characters", "Personagens"), if (qual == "narra") narra else fala, modelo, { qual = "" }) { if (qual == "narra") narra = it else fala = it } else {
        TopoFolha(tr("New audiobook", "Novo audiobook"), tr("Cancel", "Cancelar"), { Livros.deixaDeLer() }, if (indo) "…" else tr("Add", "Pôr"), !indo && t.isNotBlank() && v.caps.any { it.le }) { indo = true; aqui.launch { val i = Livros.cria(t.trim(), a.trim(), narra, fala, modelo, tom, mulher); indo = false; if (i != null) { Caminho.aba = Aba.BIBLIOTECA; Caminho.vai("livro", i) } } }
        LazyColumn(Modifier.weight(1f, false), contentPadding = PaddingValues(bottom = 24.dp)) {
            item { Bloco("", tr("About ${horas(v.horas * 3600)} of audio.", "Mais ou menos ${horas(v.horas * 3600)} de áudio.")) { Spacer(Modifier.height(10.dp)); Campo(t, { t = it }, tr("Title", "Título")); Spacer(Modifier.height(10.dp)); Campo(a, { a = it }, tr("Author", "Autor")); Spacer(Modifier.height(10.dp)) } }
            item { Vozes(tom, mulher, { mulher = it }, narra, fala, modelo, { qual = it }) { modelo = it } }
            item { Bloco(tr("What gets read", "O que vai ser lido")) { v.caps.forEachIndexed { i, c -> LinhaChave(c.t.ifEmpty { tr("Beginning", "Começo") }, c.comeco, c.le) { Livros.escolheCap(i, it) } } } }
        }
    } }
}

@Composable fun PaginaLivro(id: String) {
    val e = Livros; val m = e.meta(id); if (m == null) { Sumiu(); return }; var vozes by remember { mutableStateOf(false) }; val agora = m.cap; var dura by remember { mutableStateOf(emptyList<Double>()) }; LaunchedEffect(id) { dura = e.duracoes(id) }
    @Composable fun linha(t: String, s: String, on: Boolean, segura: (() -> Unit)? = null, f: () -> Unit) = Row(Modifier.fillMaxWidth().heightIn(min = 50.dp).toque(0.985f, segura = segura, faz = f).padding(horizontal = margem, vertical = 6.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { if (on) Pulso(e.ligado && e.quer && e.id == id); Txt(t, 16, if (on) 650 else 450, linhas = 2, m = Modifier.weight(1f)); if (s.isNotEmpty()) Txt(s, 13.5, cor = t2) }
    Pagina("", m.arte, if (m.capa) null else Tom(), botoes = { if (!m.pronto) BotaoIc("user", tr("Voices", "Vozes"), 20.dp) { vozes = true }; BotaoIc("dots-three", tr("More", "Mais")) { Menus.abre(menuLivro(m, true), m.t, m.a) } }) {
        item("alto") { Column(Modifier.fillMaxWidth().padding(horizontal = margem), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
            CapaLivro(m, 156.dp, 10.dp, Modifier.padding(top = 8.dp, bottom = 12.dp).shadow(20.dp, RoundedCornerShape(10.dp))); Txt(m.t, 23, 700, linhas = 3, meio = true); if (m.a.isNotEmpty()) Txt(m.a, 16, cor = t2)
            if (m.ouvidas > 0) { Fio(m.feito, Modifier.padding(top = 10.dp).width(156.dp)); Txt(tr("${horas(m.falta)} left", "Faltam ${horas(m.falta)}"), 13.5, cor = t2) } else Txt(horas(m.falta), 13.5, cor = t2); Spacer(Modifier.height(8.dp)); BotaoOuve(m, true)
        } }
        if (!m.pronto) item("frente") { val vai = m.adianta; val n = m.gr.size
            Row(Modifier.padding(horizontal = margem).padding(top = 22.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(if (vai) tr("Recording ahead", "Gravando na frente") else tr("Record ahead", "Gravar na frente"), 16, 550); Txt(if (n >= m.ntr) tr("The whole book is on this phone", "O livro inteiro está neste celular") else if (vai) tr("$n of ${m.ntr} parts. Keep the app open.", "$n de ${m.ntr} partes. Deixe o app aberto.") else tr("$n of ${m.ntr} parts saved", "$n de ${m.ntr} partes guardadas"), 13.5, cor = t2, linhas = 2) }
                if (vai) Girando(); if (n < m.ntr) Box(Modifier.background(Color.White.copy(alpha = 0.14f), CircleShape)) { BotaoIc(if (vai) "x" else "download-simple", if (vai) tr("Stop", "Parar") else tr("Record ahead", "Gravar na frente"), 20.dp) { if (!e.temChave) Caminho.chaveVoz = true else e.adianta(id, !vai) } } else Box(Modifier.size(44.dp), Alignment.Center) { Ic("check", 20.dp) } } }
        if (e.aviso.isNotEmpty() && (e.id == id || m.adianta)) item("aviso") { Aviso(Modifier.padding(horizontal = margem).padding(top = 10.dp)) }
        if (m.marcas.isNotEmpty()) { item("tm") { Cabeca(tr("Bookmarks", "Marcadores"), Modifier.padding(top = 26.dp)) }; items(m.marcas.size, { "mc$it" }) { i -> val v = m.marcas[i]; linha(v.t.ifEmpty { m.t }, "", false, { Menus.abre(listOf(ItemMenu("trash", tr("Remove", "Tirar"), true) { e.tiraMarca(id, i) }), v.t) }) { e.toca(id, v.fr, if (m.pronto) v.seg else null) }; Traco(margem) } }
        item("tc") { Cabeca(tr("Chapters", "Capítulos"), Modifier.padding(top = 26.dp)) }; items(m.caps.size, { "c$it" }) { k -> val c = m.caps[k]; if (k > 0) Traco(margem); linha(c.first.ifEmpty { m.t }, dura.getOrNull(k)?.let { horas(it) } ?: "", k == agora && m.ouvidas > 0) { e.toca(id, c.second) } }
    }
    if (vozes) { var qual by remember { mutableStateOf("") }; Folha({ vozes = false }) { if (qual == "jeito") ListaJeitos(m.tom, m.modelo, { qual = "" }) { e.jeito(id, it) } else if (qual.isNotEmpty()) ListaVozes(if (qual == "narra") tr("Narrator", "Narrador") else tr("Characters", "Personagens"), if (qual == "narra") m.narra else m.fala, m.modelo, { qual = "" }) { if (qual == "narra") e.escolhe(id, narra = it) else e.escolhe(id, fala = it) } else Column(Modifier.padding(bottom = 20.dp)) { Vozes(m.tom, m.mulher, { e.mulher(id, it) }, m.narra, m.fala, m.modelo, { qual = it }) { e.escolhe(id, modelo = it) }; Txt(tr("What is already recorded keeps its voice. If the model runs out of free requests, another one takes over.", "O que já foi gravado continua com a voz que tinha. Se acabarem os pedidos grátis do modelo, outro assume."), 13, cor = t2, linhas = 4, m = Modifier.padding(horizontal = margem + 4.dp).padding(top = 10.dp)) } } }
}
@Composable private fun Aviso(m: Modifier) = Row(m.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) { Txt(Nomes.recado(Livros.aviso), 14, cor = Color(0xFFFFC9A8), linhas = 3, m = Modifier.weight(1f)); Box(Modifier.height(40.dp).toque { Livros.tentaJa() }, Alignment.Center) { Txt(tr("Try now", "Tentar já"), 14, 600) } }

/** A tela de ouvir. */
@Composable fun TocaLivro() {
    val e = Livros; val m = e.atual ?: return; var texto by remember { mutableStateOf(Demo.modo == "ouvetexto") }; var sons by remember { mutableStateOf(Demo.modo == "elementos") }; var caps by remember { mutableStateOf(false) }; val tom = if (m.capa) rememberTom(m.arte) else Tom(); val baixa = remember { Animatable(0f) }; val aqui = rememberCoroutineScope(); val d = LocalDensity.current.density
    val a by animateColorAsState(tom.alto, tween(500), label = "cor"); val f by animateColorAsState(tom.fundo, tween(500), label = "cor"); val b by animateColorAsState(tom.baixo, tween(500), label = "cor")
    Column(Modifier.fillMaxSize().graphicsLayer { translationY = baixa.value; if (baixa.value > 0) { shape = RoundedCornerShape(38.dp); clip = true } }.drawBehind { drawRect(Brush.verticalGradient(listOf(a, f, b))) }
        .arrastaAlto(texto, pode = { p, desce, H -> desce && (!texto || p.y < 150 * d || p.y > H - 270 * d) }, anda = { y -> aqui.launch { baixa.snapTo(max(0f, y)) } }, solta = { y, v -> if (y != null && (y > 110 * d || y > 20 * d && v > 700 * d)) Caminho.aberto = false else aqui.launch { baixa.animateTo(0f, spring(1f, 300f)) } })
        .statusBarsPadding().navigationBarsPadding().padding(horizontal = margem + 2.dp).padding(bottom = 14.dp)) {
        Puxador()
        if (texto) { NomeLivro(m, false); Spacer(Modifier.height(6.dp)); TextoAndando(m, Modifier.weight(1f)) } else {
            BoxWithConstraints(Modifier.weight(1f).fillMaxWidth(), Alignment.Center) { CapaLivro(m, minOf(maxWidth * 0.74f, (maxHeight - 24.dp) / 1.5f).coerceAtLeast(60.dp), 12.dp, Modifier.shadow(26.dp, RoundedCornerShape(12.dp))) }
            if (!m.pronto) Box(Modifier.fillMaxWidth().height(46.dp).toque(0.99f) { texto = true }) { Txt(if (e.espera) tr("Recording this part", "Gravando esse trecho") else m.trecho, 16, cor = Color.White.copy(alpha = 0.72f), linhas = 2) }
            Spacer(Modifier.height(12.dp)); NomeLivro(m, true)
        }
        if (e.aviso.isNotEmpty()) Aviso(Modifier.padding(top = 8.dp))
        val (s, dur) = e.tempo; val v = max(50, m.vel) / 100.0; val cor = Color.White.copy(alpha = 0.6f)
        Barra(s / max(1.0, dur), tr("Place in the chapter", "Lugar no capítulo"), Modifier.padding(top = 10.dp)) { e.buscaNoCapitulo(it * dur) }
        Row(Modifier.fillMaxWidth().height(24.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) { Txt(relogio(s / v), 12.5, 500, cor); Txt(tr("${horas(m.falta)} left in the book", "faltam ${horas(m.falta)} do livro"), 12.5, 500, cor); Txt("-" + relogio(max(0.0, dur - s) / v), 12.5, 500, cor) }
        Row(Modifier.fillMaxWidth().padding(vertical = 10.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            BotaoIc("skip-back-fill", tr("Previous chapter", "Capítulo anterior"), 24.dp, 52.dp) { e.capitulo(-1) }; Salto(-15)
            Box(Modifier.size(78.dp).toque(0.85f, if (e.quer) tr("Pause", "Pausar") else tr("Play", "Tocar")) { e.alterna() }, Alignment.Center) { if (e.espera && e.quer) Girando(lado = 40.dp, cor = Color.White) else Ic(if (e.quer) "pause-fill" else "play-fill", 56.dp) }
            Salto(30); BotaoIc("skip-forward-fill", tr("Next chapter", "Próximo capítulo"), 24.dp, 52.dp) { e.capitulo(1) }
        }
        Row(Modifier.fillMaxWidth().padding(top = 8.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            if (!m.pronto) BotaoPe("quotes", tr("Text", "Texto"), texto) { texto = !texto }
            Box(Modifier.size(52.dp, 42.dp).toque(nome = tr("Speed", "Velocidade")) { Menus.abre(listOf(80, 100, 110, 125, 150, 175).map { x -> ItemMenu("", vel(x), marcado = m.vel == x) { e.velocidade(x) } }, tr("Speed", "Velocidade")) }, Alignment.Center) { Txt(vel(m.vel), 16, 600, Color.White.copy(alpha = 0.8f)) }
            if (!m.pronto) BotaoPe("sliders-horizontal", tr("Scene sounds", "Sons da cena"), false) { sons = true }
            BotaoPe("moon", tr("Sleep timer", "Parar sozinho"), Sono.ligado) { Menus.abre(menuSono(), tr("Sleep timer", "Parar sozinho")) }
            BotaoPe("list-bullets", tr("Chapters", "Capítulos"), false) { caps = true }
        }
    }
    if (sons) FolhaElementos { sons = false }
    if (caps) Folha({ caps = false }) { var dura by remember { mutableStateOf(emptyList<Double>()) }; LaunchedEffect(m.id) { dura = e.duracoes(m.id) }
        Txt(tr("Chapters", "Capítulos"), 20, 650, m = Modifier.padding(horizontal = margem + 4.dp).padding(bottom = 8.dp))
        LazyColumn(Modifier.weight(1f, false), rememberLazyListState(max(0, m.marcas.size + m.cap - 3)), PaddingValues(horizontal = margem + 4.dp, vertical = 4.dp)) {
            items(m.marcas.size) { i -> val v = m.marcas[i]; Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).toque(0.985f, segura = { e.tiraMarca(m.id, i) }) { e.toca(m.id, v.fr, if (m.pronto) v.seg else null); caps = false }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Ic("push-pin", 16.dp, t2); Txt(v.t.ifEmpty { m.t }, 15.5, linhas = 2) } }
            items(m.caps.size) { k -> Row(Modifier.fillMaxWidth().heightIn(min = 48.dp).toque(0.985f) { e.toca(m.id, m.caps[k].second); caps = false }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Txt(m.caps[k].first.ifEmpty { m.t }, 16, if (k == m.cap) 700 else 400, linhas = 2, m = Modifier.weight(1f)); dura.getOrNull(k)?.let { Txt(horas(it), 13.5, cor = t2) } } }
        } }
}
private fun vel(v: Int) = (if (v % 100 == 0) "${v / 100}" else "%.2f".format(java.util.Locale.US, v / 100.0).trimEnd('0')).let { if (Lingua.en) it else it.replace('.', ',') } + "×"
@Composable private fun NomeLivro(m: LivroMeu, grande: Boolean) = Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
    if (!grande) CapaLivro(m, 44.dp, 5.dp)
    Column(Modifier.weight(1f).toque(0.985f) { Caminho.aba = Aba.BIBLIOTECA; Caminho.vai("livro", m.id) }, Arrangement.spacedBy(2.dp)) { Txt(m.nomeCap, if (grande) 22 else 18, 650); Txt(m.t, if (grande) 16.5 else 15, cor = Color.White.copy(alpha = 0.66f)) }
    BotaoIc("push-pin", tr("Bookmark this sentence", "Marcar essa frase"), 24.dp, cor = Color.White.copy(alpha = if (m.marcas.any { it.fr == m.fr }) 1f else 0.7f)) { Livros.marca() }
}
/** Voltar 15, avançar 30. */
@Composable private fun Salto(s: Int) = Box(Modifier.size(56.dp).toque(nome = if (s < 0) tr("Back ${-s} seconds", "Voltar ${-s} segundos") else tr("Forward $s seconds", "Avançar $s segundos")) { Livros.pula(s.toDouble()) }, Alignment.Center) { Ic("arrow-clockwise", 38.dp, m = Modifier.graphicsLayer { scaleX = if (s < 0) -1f else 1f }); Txt("${abs(s)}", 11.5, 700, m = Modifier.offset(y = 1.dp)) }
/** O texto do capítulo andando com a voz. Tocar numa frase leva a leitura pra ela. */
@Composable private fun TextoAndando(m: LivroMeu, mo: Modifier) = BoxWithConstraints(mo.fillMaxWidth()) {
    var l by remember(m.id, m.cap) { mutableStateOf(emptyList<FraseL>()) }; LaunchedEffect(m.id, m.cap) { l = Livros.texto(m.id, m.cap) }; val e = rememberLazyListState(); var solto by remember { mutableStateOf(false) }; val alvo = with(LocalDensity.current) { (maxHeight * 0.3f).roundToPx() }; val n = l.indexOfFirst { it.i == m.fr }; var veio by remember { mutableStateOf(false) }
    val mexe by e.interactionSource.collectIsDraggedAsState(); LaunchedEffect(mexe) { if (mexe) solto = true else if (solto) { delay(6000); solto = false } }
    LaunchedEffect(n, solto) { if (n >= 0 && !solto) { val v = e.layoutInfo.visibleItemsInfo.firstOrNull { it.index == n }; if (v != null && veio) e.animateScrollBy((v.offset - alvo).toFloat(), tween(500)) else e.scrollToItem(n, -alvo); veio = true } }
    LazyColumn(Modifier.fillMaxSize().graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(Brush.verticalGradient(0f to Color.Transparent, 0.08f to Color.Black, 0.9f to Color.Black, 1f to Color.Transparent), blendMode = BlendMode.DstIn) }, e, PaddingValues(vertical = 90.dp)) {
        items(l.size, { l[it].i }) { i -> val f = l[i]; val on = f.i == m.fr; Text(f.t, Modifier.fillMaxWidth().padding(top = if (i > 0 && l[i - 1].p != f.p) 18.dp else 6.dp).pointerInput(f.i) { detectTapGestures { solto = false; Livros.toca(m.id, f.i) } }, Color.White.copy(alpha = if (on) 1f else 0.42f), style = estilo(if (f.p == 0) 23 else 20, if (f.p == 0) 700 else 550).copy(lineHeight = if (f.p == 0) 30.sp else 29.sp)) }
    }
}

/** Os sons da cena. Em cima, o que tem agora; o resto fica guardado embaixo. */
@Composable private fun FolhaElementos(fecha: () -> Unit) = Folha(fecha) {
    val e = Livros; val c = e.cena; val lugar = c?.lugar?.takeIf { it.isNotEmpty() && it != "nenhum" }; val agora = e.elementos.filter { it.k == "eco" && lugar != null || it.k == c?.fundo || it.k == "sons" && c?.sons == true }; var todos by remember { mutableStateOf(false) }
    @Composable fun linha(x: Elemento) = Column(Modifier.padding(bottom = 8.dp)) { val n = Nomes.elemento(x.k); Row(Modifier.fillMaxWidth().height(44.dp), verticalAlignment = Alignment.CenterVertically) { Txt(n, 16, 500, m = Modifier.weight(1f)); Chave(x.liga, vale = e.som) { e.elemento(x.k, on = it) } }; Barra(x.v, n, Modifier.alpha(if (x.liga) 1f else 0.35f), true) { if (e.som) e.elemento(x.k, true, it) } }
    Column(Modifier.weight(1f, false).verticalScroll(rememberScrollState()).padding(horizontal = margem + 4.dp).padding(bottom = 20.dp)) {
        Row(Modifier.padding(bottom = 14.dp), verticalAlignment = Alignment.CenterVertically) { Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(tr("Scene sounds", "Sons da cena"), 21, 700); Txt(if (lugar == null) tr("The story sets the scene, you set the volume", "A história monta a cena, você ajusta") else tr("Now: ${Nomes.lugar(lugar)}", "Agora: ${Nomes.lugar(lugar)}"), 14, cor = t2) }; Chave(e.som) { e.ligaSom(it) } }
        Column(Modifier.alpha(if (e.som) 1f else 0.35f)) { agora.forEach { linha(it) }; if (agora.isEmpty()) Txt(tr("This scene is only the voice.", "Essa cena é só a voz."), 15, cor = t2, m = Modifier.padding(vertical = 12.dp))
            Row(Modifier.fillMaxWidth().height(48.dp).toque(0.99f) { todos = !todos }, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) { Txt(tr("Other sounds", "Outros sons"), 15, 600, t2); Ic("caret-down", 13.dp, t2, Modifier.graphicsLayer { rotationZ = if (todos) 180f else 0f }) }
            AnimatedVisibility(todos) { Column { e.elementos.filter { it !in agora }.forEach { linha(it) }; Box(Modifier.height(48.dp).toque { e.elementosNormais() }, Alignment.CenterStart) { Txt(tr("Back to normal", "Voltar ao normal"), 15, 600) } } } }
    }
}
@Composable fun FolhaChave() { var t by remember { mutableStateOf("") }; val fecha = { Caminho.chaveVoz = false }; val guarda = { if (t.isNotBlank()) { Livros.poeChave(t); fecha(); Recado.diz(tr("Key saved on this phone", "Chave guardada neste celular")) } }
    Folha(fecha) { Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(top = 6.dp, bottom = 24.dp), Arrangement.spacedBy(14.dp)) {
        Txt(tr("Your Google key", "A sua chave do Google"), 22, 700); Txt(tr("The narrator is Google's Gemini, free for a while each day. Create a key in AI Studio with your account and paste it here. It stays only on this phone, and only the book's text goes to Google.", "O narrador é o Gemini do Google, grátis por um tanto todo dia. Crie uma chave no AI Studio com a sua conta e cole aqui. Ela fica só neste celular, e só o texto do livro vai pro Google."), 15.5, cor = t2, linhas = 9)
        Row(Modifier.height(40.dp).toque { abreLink("https://aistudio.google.com/apikey") }, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) { Txt(tr("Create a key", "Criar uma chave"), 16, 600); Ic("arrow-square-out", 17.dp) }
        Campo(t, { t = it }, tr("Key", "Chave"), segredo = true, pronto = guarda); Largo("", tr("Save", "Guardar"), Modifier.fillMaxWidth(), true, 52.dp, t.isNotBlank(), guarda)
    } } }

@Composable fun LivroTocado(m: LivroMeu) { val e = Livros
    Row(Modifier.fillMaxWidth().arrastaAlto(Unit, pode = { _, desce, _ -> !desce }, anda = {}, solta = { y, _ -> if (y != null) Caminho.aberto = true }).padding(start = margem, end = margem - 11.dp, top = 5.dp, bottom = 5.dp), Arrangement.spacedBy(4.dp), Alignment.CenterVertically) {
        Row(Modifier.weight(1f).toque(0.985f) { Caminho.aberto = true }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Box(Modifier.width(40.dp), Alignment.Center) { CapaLivro(m, 28.dp, 4.dp) }; Column(Modifier.weight(1f), Arrangement.spacedBy(1.dp)) { Txt(m.nomeCap, 15, 600); Txt(m.t, 13, cor = Color.White.copy(alpha = 0.62f)) } }
        BotaoIc(if (e.quer) "pause-fill" else "play-fill", if (e.quer) tr("Pause", "Pausar") else tr("Play", "Tocar"), 25.dp) { e.alterna() }; BotaoIc("x", tr("Close the book", "Fechar o livro"), 20.dp) { e.desliga() }
    } }
/** Uma linha discreta no Início, só quando tem livro no meio. */
@Composable fun SegueLivro(m: LivroMeu) = Row(Modifier.padding(horizontal = margem), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
    Row(Modifier.weight(1f).toque(0.985f) { Caminho.aba = Aba.BIBLIOTECA; Caminho.pilhas[Aba.BIBLIOTECA] = listOf(Rota("livros", ""), Rota("livro", m.id)) }, Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { CapaLivro(m, 40.dp, 5.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(m.t, 16, 550); Txt("${m.nomeCap}, " + tr("${horas(m.falta)} left", "faltam ${horas(m.falta)}"), 13.5, cor = t2) } }
    Box(Modifier.background(Color.White.copy(alpha = 0.14f), CircleShape)) { BotaoIc("play-fill", tr("Continue listening", "Continuar ouvindo"), 18.dp) { Livros.continua(m.id) } }
}
