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

/** Um grupo de linhas sobre uma chapa, com nome em cima e explicação embaixo. */
@Composable fun Bloco(t: String, pe: String = "", ruimPe: Boolean = false, c: @Composable ColumnScope.() -> Unit) = Column(Modifier.padding(horizontal = margem).padding(top = 18.dp)) {
    if (t.isNotEmpty()) Txt(t, 15, 600, Color.White.copy(alpha = 0.85f), Modifier.padding(start = 4.dp, bottom = 8.dp).semantics { heading() }); Column(Modifier.fillMaxWidth().background(chapa, RoundedCornerShape(16.dp)).padding(horizontal = 16.dp, vertical = 4.dp), content = c)
    if (pe.isNotEmpty()) Txt(pe, 13, cor = if (ruimPe) ruim else t2, linhas = 6, m = Modifier.padding(horizontal = 4.dp).padding(top = 8.dp))
}
@Composable fun LinhaVal(t: String, v: String = "", ic: String = "", perigo: Boolean = false, faz: (() -> Unit)? = null) = Row(Modifier.fillMaxWidth().then(if (faz != null) Modifier.toque(0.99f, faz = faz) else Modifier).heightIn(min = 50.dp).padding(vertical = 4.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
    if (ic.isNotEmpty()) Box(Modifier.size(32.dp).background(Color.White.copy(alpha = 0.14f), RoundedCornerShape(9.dp)), Alignment.Center) { Ic(ic, 19.dp) }
    Txt(t, 16, cor = if (perigo) ruim else Color.White, linhas = 2, m = Modifier.weight(1f)); if (v.isNotEmpty()) Txt(v, 15, cor = t2, m = Modifier.widthIn(max = 190.dp)); if (faz != null && !perigo) Ic("caret-right", 13.dp, t3)
}
@Composable fun LinhaChave(t: String, s: String, v: Boolean, faz: (Boolean) -> Unit) = Row(Modifier.fillMaxWidth().toque(0.995f) { faz(!v) }.heightIn(min = 52.dp).padding(vertical = 5.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(t, 16, linhas = 2); if (s.isNotEmpty()) Txt(s, 13, cor = t2) }; Chave(v) { faz(it) } }
private fun <T> escolhe(t: String, l: List<Pair<T, String>>, v: T, faz: (T) -> Unit) = Menus.abre(l.map { (k, n) -> ItemMenu("", n, marcado = k == v) { faz(k) } }, t)
@Composable private fun Folheia(t: String, c: @Composable ColumnScope.() -> Unit) = Pagina(t) { item { Column(content = c) } }
@Composable private fun rememberMedidas(vararg k: Any?): Espaco.Medidas { var m by remember { mutableStateOf(Espaco.Medidas()) }; LaunchedEffect(*k) { m = Espaco.medidas(); delay(1200); m = Espaco.medidas() }; return m }

@Composable fun Ajustes() { val g = Amigos; val m = rememberMedidas(Unit)
    Folheia(tr("Settings", "Ajustes")) {
        CartaoPerfil(); CartaoVersao()
        Bloco("") { LinhaVal(tr("Sound", "Som"), Qualidade.de("qWifi", Qualidade.ORIGINAL).nome, "speaker-high") { Caminho.vai("ajuste", "som") }; LinhaVal(tr("Covers", "Capas"), Espaco.nome(Espaco.limite), "vinyl-record") { Caminho.vai("ajuste", "capas") }; if (Livros.ha) LinhaVal("Audiobooks", if (Livros.temChave) "" else tr("Add key", "Pôr a chave"), "book-open") { Caminho.vai("ajuste", "livros") } }
        Bloco("") { LinhaVal(tr("Friends", "Amigos"), if (g.l.isEmpty()) "" else "${g.l.size}", "users") { Caminho.vai("amigos") }; if (!Casa.local) LinhaVal(tr("Your month", "Seu mês"), "", "headphones") { Caminho.vai("mes") }; LinhaVal(tr("Resting songs", "Músicas descansando"), Habito.dormindo.size.let { if (it == 0) "" else "$it" }, "moon-stars") { Caminho.vai("descanso") } }
        Bloco("") { LinhaVal(tr("Storage and offline", "Espaço e sem sinal"), if (m.total > 0) Espaco.peso(m.total) else "", "cloud-arrow-down") { Caminho.vai("ajuste", "espaco") }; LinhaVal(if (Casa.local) tr("Your music", "Suas músicas") else tr("Server", "Servidor"), "", if (Casa.local) "device-mobile" else "plugs-connected") { Caminho.vai("ajuste", "servidor") }; LinhaVal(tr("Language and more", "Idioma e mais"), "", "gear-six") { Caminho.vai("ajuste", "geral") } }
    } }
/** A foto e o nome, iguais aos do PC. */
@Composable private fun CartaoPerfil() { val p = Perfil; var nome by remember(p.nome) { mutableStateOf(p.nome) }; val aqui = rememberCoroutineScope(); val foco = LocalFocusManager.current
    val pega = androidx.activity.compose.rememberLauncherForActivityResult(androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia()) { u -> if (u != null) aqui.launch { val i = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) { leFoto(u) }; if (i != null) p.poeFoto(i) else Recado.diz(tr("I couldn't open this photo", "Não consegui abrir essa foto")) } }
    val abre = { pega.launch(androidx.activity.result.PickVisualMediaRequest(androidx.activity.result.contract.ActivityResultContracts.PickVisualMedia.ImageOnly)) }; val poe by rememberUpdatedState { p.poeNome(nome) }; DisposableEffect(Unit) { onDispose { poe() } }
    Row(Modifier.padding(horizontal = margem).padding(top = 6.dp).fillMaxWidth().background(chapa, RoundedCornerShape(16.dp)).padding(16.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
        Box(Modifier.toque(nome = tr("Your photo", "Sua foto")) { if (p.foto == null) abre() else Menus.abre(listOf(ItemMenu("camera", tr("Change photo", "Trocar a foto")) { abre() }, ItemMenu("trash", tr("Remove photo", "Tirar a foto"), true) { p.poeFoto(null) }), p.nome) }) { Rosto(72.dp); Box(Modifier.align(Alignment.BottomEnd).offset(3.dp, 3.dp).size(26.dp).background(Color.White, CircleShape), Alignment.Center) { Ic("camera", 14.dp, Color.Black.copy(alpha = 0.85f)) } }
        Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) { androidx.compose.foundation.text.BasicTextField(nome, { nome = it.take(24) }, Modifier.fillMaxWidth().padding(vertical = 4.dp), textStyle = estilo(21, 650), singleLine = true, cursorBrush = SolidColor(Color.White), keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(imeAction = androidx.compose.ui.text.input.ImeAction.Done), keyboardActions = androidx.compose.foundation.text.KeyboardActions { foco.clearFocus(); p.poeNome(nome) }) { d -> Box { if (nome.isEmpty()) Txt(tr("Your name", "Seu nome"), 21, 650, Color.White.copy(alpha = 0.4f)); d() } }
            Txt(if (Casa.local) tr("What friends see", "O que os amigos veem") else tr("Also on your PC and for friends", "Também no PC e pros amigos"), 13, cor = t2, linhas = 2) }
    } }
/** A foto escolhida, já virada pro lado certo e sem passar do tamanho que cabe na memória. */
private fun leFoto(u: android.net.Uri): android.graphics.Bitmap? = runCatching {
    if (android.os.Build.VERSION.SDK_INT >= 28) android.graphics.ImageDecoder.decodeBitmap(android.graphics.ImageDecoder.createSource(ctx.contentResolver, u)) { d, i, _ -> d.allocator = android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE; d.setTargetSampleSize(max(1, min(i.size.width, i.size.height) / 960)) }
    else ctx.contentResolver.openInputStream(u)?.use { android.graphics.BitmapFactory.decodeStream(it, null, android.graphics.BitmapFactory.Options().apply { inSampleSize = 2 }) }
}.getOrNull()

@Composable fun PaginaAjuste(q: String) = when (q) { "som" -> AjusteSom(); "livros" -> AjusteLivros(); "capas" -> AjusteCapas(); "espaco" -> AjusteEspaco(); "servidor" -> AjusteServidor(); else -> AjusteGeral() }
@Composable private fun AjusteSom() { val ops = Qualidade.entries.map { it to it.nome }; val t = Tocador; val tique = LocalHapticFeedback.current
    @Composable fun q(n: String, k: String, p: Qualidade) { var v by remember { mutableStateOf(Qualidade.de(k, p)) }; LinhaVal(n, v.nome) { escolhe(n, ops, v) { v = it; Qualidade.poe(k, it) } } }
    Folheia(tr("Sound", "Som")) {
        if (!Casa.local) Bloco(tr("Quality", "Qualidade"), tr("AAC uses much less data than the original.", "O AAC gasta bem menos dados que o original.")) { q(tr("On Wi-Fi", "No Wi-Fi"), "qWifi", Qualidade.ORIGINAL); q(tr("On mobile data", "Nos dados móveis"), "qCelular", Qualidade.ALTA); q("Downloads", "qBaixar", Qualidade.ORIGINAL) }
        Bloco(tr("Playback", "Reprodução"), tr("Blend songs fades each one into the next over 6 seconds.", "Emendar faz uma entrar enquanto a outra sai, por 6 segundos.")) { LinhaVal(tr("Equalizer", "Equalizador"), if (Equaliza.liga) tr("On", "Ligado") else tr("Off", "Desligado")) { Caminho.vai("eq") }; LinhaChave(tr("Even volume", "Volume parelho"), "", t.parelho) { t.parelho = it }; LinhaChave(tr("Blend songs", "Emendar as músicas"), "", t.transicao) { t.transicao = it } }
        Bloco("", tr("Skip a favorite 3 times out of 4 and it stays out of shuffle for a few weeks. You can still play it.", "Pule uma favorita 3 de 4 vezes e ela fica fora do aleatório por umas semanas. Dá pra tocar ela mesmo assim.")) { LinhaChave(tr("Rest songs I keep skipping", "Descansar as que eu sempre pulo"), "", Habito.ligado) { Habito.ligado = it } }
    } }
@Composable private fun AjusteLivros() { val e = Livros; Folheia("Audiobooks") { Bloco("", tr("Each request records about 5 minutes. While a book plays, the next part is recorded even with the screen off. To record ahead without listening, keep the app open.", "Cada pedido grava uns 5 minutos. Com um livro tocando, o próximo trecho grava até com a tela apagada. Pra gravar na frente sem ouvir, deixe o app aberto.")) { if (e.temChave) { LinhaVal(tr("Google key", "Chave do Google"), tr("Saved", "Guardada")); LinhaVal(tr("Free requests left today", "Pedidos grátis que sobram hoje"), "${e.sobra}"); LinhaVal(tr("Remove key", "Tirar a chave"), perigo = true) { e.poeChave(null) } } else LinhaVal(tr("Add your Google key", "Pôr a sua chave do Google")) { Caminho.chaveVoz = true } } } }
@Composable private fun AjusteCapas() { var mb by remember { mutableIntStateOf(Espaco.limite) }; var v by remember { mutableIntStateOf(0) }; val m = rememberMedidas(mb, v)
    Folheia(tr("Covers", "Capas")) {
        Bloco(tr("Space for covers", "Espaço das capas"), tr("Past the limit, the ones you haven't seen for the longest time leave first. They come back when you open them again.", "Passou do limite, saem primeiro as que faz mais tempo que você não vê. Elas voltam quando você abrir de novo.")) { LinhaVal(tr("Limit", "Limite"), Espaco.nome(mb)) { escolhe(tr("Limit", "Limite"), Espaco.opcoes.map { it to Espaco.nome(it) }, mb) { mb = it; Espaco.limite = it } }; LinhaVal(tr("In use", "Em uso"), Espaco.peso(m.capas)); if (mb > 0) Fio(min(1.0, m.capas / (mb * 1e6)), Modifier.padding(top = 2.dp, bottom = 14.dp), 6.dp) }
        Bloco("") { LinhaVal(tr("Clear covers", "Limpar as capas"), perigo = true) { Pergunta.faz(tr("Clear ${Espaco.peso(m.capas)} of covers?", "Limpar ${Espaco.peso(m.capas)} de capas?"), tr("They come back as you use the app.", "Elas voltam conforme você usa o app."), tr("Clear covers", "Limpar as capas")) { Capas.limpa(); v++ } } }
    } }
@Composable private fun AjusteEspaco() { val b = Baixados; val p = Prontas; val m = rememberMedidas(b.tem.size); val partes = listOf(Triple(tr("Songs", "Músicas"), m.musicas, 0.95f), Triple("Audiobooks", m.livros, 0.62f), Triple(tr("Covers", "Capas"), m.capas, 0.38f))
    Folheia(tr("Storage and offline", "Espaço e sem sinal")) {
        Bloco("") { Column(Modifier.padding(vertical = 12.dp), Arrangement.spacedBy(14.dp)) { Row(verticalAlignment = Alignment.Bottom) { Txt(Espaco.peso(m.total), 26, 700, m = Modifier.weight(1f)); Txt(tr("${Espaco.peso(m.livre)} free on the phone", "${Espaco.peso(m.livre)} livres no celular"), 13.5, cor = t2, m = Modifier.padding(bottom = 4.dp)) }
            Row(Modifier.fillMaxWidth().height(12.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.08f)), Arrangement.spacedBy(2.dp)) { for ((_, n, a) in partes) if (n > 0) Box(Modifier.weight(max(0.012f, n.toFloat() / max(1L, m.total))).fillMaxHeight().background(Color.White.copy(alpha = a), RoundedCornerShape(2.dp))) }
            for ((t, n, a) in partes) Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) { Box(Modifier.size(9.dp).background(Color.White.copy(alpha = a), CircleShape)); Txt(t, 15, m = Modifier.weight(1f)); Txt(Espaco.peso(n), 15, cor = t2) } } }
        if (!Casa.local) { Bloco(tr("Offline", "Sem sinal"), tr("Your favorites and most played songs download on their own, only on Wi-Fi. When your taste changes, they change too. What you downloaded yourself never leaves.", "Suas favoritas e as mais tocadas baixam sozinhas, só no Wi-Fi. Quando o seu gosto muda, elas mudam junto. O que você baixou nunca sai.")) { LinhaChave(tr("Always ready without signal", "Sempre prontas sem sinal"), "", p.ligada) { p.ligada = it }; if (p.ligada) { LinhaVal(tr("Up to", "Até"), Espaco.nome(p.limite)) { escolhe(tr("Up to", "Até"), Prontas.opcoes.map { it to Espaco.nome(it) }, p.limite) { p.limite = it } }; LinhaVal(tr("On this phone now", "Neste celular agora"), "${p.minhas.count { it in b.tem }}") } }
            Bloco("") { LinhaVal(tr("Downloaded songs", "Músicas baixadas"), "${b.tem.size}") { Caminho.vai("baixadas") }; if (b.tem.isNotEmpty()) LinhaVal(tr("Remove all downloaded songs", "Tirar todas as baixadas"), perigo = true) { Pergunta.faz(tr("Remove ${b.tem.size} songs from this phone?", "Tirar ${b.tem.size} músicas deste celular?"), tr("They stay on your server.", "Elas continuam no seu servidor."), tr("Remove", "Tirar")) { p.ligada = false; b.tira(b.tem.keys.toList()) } } } }
    } }
@Composable private fun AjusteGeral() { val aqui = rememberCoroutineScope(); val ls = listOf("" to tr("Same as the phone", "O do celular"), "en" to "English", "pt" to "Português"); var lb by remember { mutableStateOf(false) }; val e = Escutas
    Folheia(tr("Language and more", "Idioma e mais")) {
        Bloco("") { LinhaVal(tr("Language", "Idioma"), ls.first { it.first == Lingua.escolha }.second) { escolhe(tr("Language", "Idioma"), ls, Lingua.escolha) { Lingua.escolha = it; Livros.lingua(); vida.launch { Acervo.trocaLingua() } } } }
        if (Casa.local) { var fora by remember { mutableStateOf(Locais.procuraLetra) }; Bloco("", tr("Only the song's name, artist, album and length go out.", "Só o nome da música, o artista, o álbum e a duração saem daqui.")) { LinhaChave(tr("Look for lyrics online", "Procurar letras na internet"), "", fora) { fora = it; Locais.procuraLetra = it } } }
        Bloco(tr("What you listen to", "O que você ouve"), e.aviso.ifEmpty { tr("Each song counts at half of it, or at 4 minutes. Without signal it waits here and goes later.", "Cada música conta na metade, ou aos 4 minutos. Sem sinal, ela espera aqui e vai depois.") }, e.aviso.isNotEmpty()) { if (e.ligado) { LinhaVal("ListenBrainz", e.nome); if (e.espera.isNotEmpty()) LinhaVal(tr("Waiting to be sent", "Esperando pra mandar"), "${e.espera.size}"); LinhaVal(tr("Sign out", "Sair"), perigo = true) { e.sai() } } else LinhaVal(tr("Connect ListenBrainz", "Conectar o ListenBrainz")) { lb = true } }
        Bloco("", tr("New versions come from your friends' PCs. It switches when nothing is playing and the app is off the screen.", "As versões novas vêm do PC dos seus amigos. A troca é feita sem nada tocando e com o app fora da tela.")) { LinhaChave(tr("Update by itself", "Atualizar sozinho"), "", Atualiza.sozinho) { Atualiza.sozinho = it } }
        Bloco("") { LinhaVal(tr("Licenses", "Licenças")) { Caminho.vai("licencas") } }
    }
    if (lb) { var c by remember { mutableStateOf("") }; var erro by remember { mutableStateOf("") }; var indo by remember { mutableStateOf(false) }; val entra = { if (!indo && c.isNotBlank()) { indo = true; erro = ""; aqui.launch { val r = e.entra(c.trim()); if (r != null) erro = r else { lb = false; Recado.diz(tr("ListenBrainz connected", "ListenBrainz conectado")) }; indo = false; c = "" } } }
        Folha({ lb = false }) { Column(Modifier.padding(horizontal = 24.dp).padding(top = 6.dp, bottom = 24.dp), Arrangement.spacedBy(14.dp)) { Txt(tr("Connect ListenBrainz", "Conectar o ListenBrainz"), 22, 700); Txt(tr("Open your account's settings there, copy the user token and paste it here. It stays only on this phone.", "Abra os ajustes da sua conta lá, copie o user token e cole aqui. Ele fica só neste celular."), 15.5, cor = t2, linhas = 5); Row(Modifier.height(40.dp).toque { abreLink("https://listenbrainz.org/settings/") }, Arrangement.spacedBy(6.dp), Alignment.CenterVertically) { Txt(tr("Open the page", "Abrir a página"), 16, 600); Ic("arrow-square-out", 17.dp) }
            Campo(c, { c = it }, tr("Code", "Código"), segredo = true, pronto = { entra() }); if (erro.isNotEmpty()) Txt(erro, 14, cor = ruim, linhas = 3); Largo("", if (indo) tr("Connecting", "Conectando") else tr("Connect", "Conectar"), Modifier.fillMaxWidth(), true, 52.dp, !indo && c.isNotBlank()) { entra() } } } } }
@Composable private fun AjusteServidor() { val a = Acervo; var ms by remember { mutableStateOf<Int?>(null) }; var vez by remember { mutableIntStateOf(0) }
    LaunchedEffect(vez) { if (Casa.demo) { ms = 18; return@LaunchedEffect }; if (Casa.local) return@LaunchedEffect; ms = null; val t = System.nanoTime(); val foi = try { Casa.pede("/perfil?desde=999999999", espera = 8); true } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { false }; ms = if (foi) ((System.nanoTime() - t) / 1_000_000).toInt() else -1 }
    val n = java.text.NumberFormat.getIntegerInstance(java.util.Locale.forLanguageTag(if (Lingua.en) "en" else "pt-BR"))
    Folheia(if (Casa.local) tr("Your music", "Suas músicas") else tr("Server", "Servidor")) {
        Bloco("", if ((ms ?: 0) < 0) tr("If the server is at home, check that Tailscale is on.", "Se o servidor fica em casa, veja se o Tailscale está ligado.") else "") {
            if (!Casa.local) { Row(Modifier.fillMaxWidth().height(50.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Box(Modifier.size(9.dp).background(ms.let { if (it == null) t3 else if (it < 0) ruim else Color(0xFF46B866) }, CircleShape)); Txt(ms.let { if (it == null) tr("Checking", "Conferindo") else if (it < 0) tr("Didn't answer", "Não respondeu") else tr("Connected", "Conectado") }, 16, m = Modifier.weight(1f)); ms?.takeIf { it >= 0 }?.let { Txt("$it ms", 15, cor = t2) } }; LinhaVal(tr("Address", "Endereço"), if (Casa.demo) "demo" else Casa.endereco.removePrefix("https://")) }
            LinhaVal(tr("Songs", "Músicas"), n.format(a.musicas.size)); LinhaVal(tr("Albums", "Álbuns"), n.format(a.albuns.size)) }
        Bloco("") { if (!Casa.local) LinhaVal(tr("Check again", "Conferir de novo")) { vez++ } else LinhaVal(tr("Look for new songs", "Procurar músicas novas")) { vida.launch { a.abre(); Recado.diz(tr("Up to date", "Tudo em dia")) } }
            LinhaVal(if (Casa.local) tr("Use a server", "Usar um servidor") else tr("Change server", "Trocar de servidor"), perigo = true) { Pergunta.faz(if (Casa.local) tr("Use a server?", "Usar um servidor?") else tr("Change server?", "Trocar de servidor?"), if (Casa.local) tr("The songs on this phone stay where they are.", "As músicas deste celular ficam onde estão.") else tr("The songs you downloaded leave this phone.", "As músicas baixadas saem deste celular."), tr("Continue", "Continuar")) { sai() } } }
    } }
/** Volta pra tela de entrada, sem deixar nada da casa de antes. */
private fun sai() { Tocador.pausaAqui(); Tocador.limpa(); Ligados.para(); Prontas.ligada = false; Baixados.tira(Baixados.tem.keys.toList()); Capas.limpa(); Habito.esquece(); Perfil.esquece(); Servidor.esquece(); Acervo.esquece(); Casa.endereco = ""; Casa.local = false; Livros.casa(); Caminho.pilhas.clear(); Caminho.aba = Aba.INICIO }

@Composable fun PaginaEq() { val e = Equaliza; Folheia(tr("Equalizer", "Equalizador")) { Column(Modifier.padding(horizontal = margem).padding(top = 6.dp), Arrangement.spacedBy(18.dp)) {
    Row(verticalAlignment = Alignment.CenterVertically) { Txt(tr("Equalizer", "Equalizador"), 17, 600, m = Modifier.weight(1f)); Chave(e.liga) { e.liga = it } }
    Column(Modifier.alpha(if (e.liga) 1f else 0.5f), Arrangement.spacedBy(18.dp)) { val g = e.g; val muda = { v: List<Double> -> e.g = v; if (!e.liga) e.liga = true }
        Canvas(Modifier.fillMaxWidth().height(56.dp)) { val l = e.bandas(g); val y = { d: Double -> (size.height / 2 - d / 11 * size.height / 2).toFloat() }; val p = Path(); var x = 0f; while (x <= size.width) { val h = y(e.soma(l, 20 * 1000.0.pow((x / size.width).toDouble()))); if (x == 0f) p.moveTo(x, h) else p.lineTo(x, h); x += 6 }
            drawLine(Color.White.copy(alpha = 0.16f), Offset(0f, y(0.0)), Offset(size.width, y(0.0)), 1.dp.toPx()); val f = Path().apply { addPath(p); lineTo(size.width, y(0.0)); lineTo(0f, y(0.0)); close() }; drawPath(f, Color.White.copy(alpha = 0.1f)); drawPath(p, Color.White, style = androidx.compose.ui.graphics.drawscope.Stroke(2.5.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round)) }
        Row { for (k in 0 until 5) ColunaEq(g[k], Equaliza.hz[k], Modifier.weight(1f)) { v -> muda(e.g.toMutableList().also { it[k] = v }) } }
        e.prontos.chunked(3).forEach { r -> Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { for ((n, v0) in r) { val v = v0.map { it.toDouble() }; val on = g == v; Box(Modifier.weight(1f).height(42.dp).toque(0.97f) { muda(v) }.background(Color.White.copy(alpha = if (on) 0.92f else 0.12f), RoundedCornerShape(11.dp)), Alignment.Center) { Txt(n, 13.5, 600, if (on) Color.Black.copy(alpha = 0.85f) else Color.White) } }; repeat(3 - r.size) { Spacer(Modifier.weight(1f)) } } }
    }
    Txt(tr("Off, the sound isn't touched.", "Desligado, o som não é tocado."), 13.5, cor = t2, linhas = 3)
} } }
/** Uma faixa em pé, de -10 a +10. */
@Composable private fun ColunaEq(v: Double, nome: String, m: Modifier, muda: (Double) -> Unit) = Column(m, Arrangement.spacedBy(8.dp), Alignment.CenterHorizontally) { val va by rememberUpdatedState(v); val f by rememberUpdatedState(muda); val mao = LocalHapticFeedback.current
    Txt(if (v == 0.0) "0" else (if (v > 0) "+" else "−") + abs(v).let { if (it % 1 == 0.0) "${it.toInt()}" else "$it" }, 13, 600)
    Box(Modifier.fillMaxWidth().height(142.dp).semantics { contentDescription = "$nome Hz"; stateDescription = "$v dB" }.pointerInput(Unit) { detectTapGestures(onDoubleTap = { f(0.0) }) }.pointerInput(Unit) { var ini = 0.0; var anda = 0f; detectVerticalDragGestures({ ini = va; anda = 0f }) { c, d -> c.consume(); anda += d; val k = (round((ini - anda / size.height * 20) * 2) / 2).coerceIn(-10.0, 10.0); if (k != va) { if (k == 0.0) mao.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.SegmentTick); f(k) } } }
        .drawBehind { val w = 5.dp.toPx(); val x = size.width / 2; val y = (size.height * (1 - (v + 10) / 20)).toFloat(); val z = size.height / 2; val r = CornerRadius(w / 2); drawRoundRect(Color.White.copy(alpha = 0.16f), Offset(x - w / 2, 0f), Size(w, size.height), r); drawRect(Color.White.copy(alpha = 0.3f), Offset(x - 7.5.dp.toPx(), z), Size(15.dp.toPx(), 1.dp.toPx())); drawRoundRect(Color.White.copy(alpha = 0.85f), Offset(x - w / 2, min(y, z)), Size(w, abs(z - y)), r); drawCircle(Color.White, 12.dp.toPx(), Offset(x, y)) })
    Txt(nome, 13, cor = t2)
}
