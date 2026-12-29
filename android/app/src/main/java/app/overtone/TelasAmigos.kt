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

/** "agora", "há 2 h", "ontem". */
fun haQuanto(em: Double): String { if (em <= 0) return ""; val ms = (em * 1000).toLong(); val ja = System.currentTimeMillis(); if (ja - ms < 60_000) return tr("just now", "agora mesmo")
    val c = android.content.res.Configuration(ctx.resources.configuration).apply { setLocale(java.util.Locale.forLanguageTag(if (Lingua.en) "en" else "pt-BR")) }; val m = (ja - ms) / 60_000
    val (n, u) = if (m < 60) m to android.icu.text.RelativeDateTimeFormatter.RelativeUnit.MINUTES else if (m < 1440) m / 60 to android.icu.text.RelativeDateTimeFormatter.RelativeUnit.HOURS else if (m < 43200) m / 1440 to android.icu.text.RelativeDateTimeFormatter.RelativeUnit.DAYS else m / 43200 to android.icu.text.RelativeDateTimeFormatter.RelativeUnit.MONTHS
    return android.icu.text.RelativeDateTimeFormatter.getInstance(android.icu.util.ULocale.forLocale(c.locales[0]), null, android.icu.text.RelativeDateTimeFormatter.Style.SHORT, android.icu.text.DisplayContext.CAPITALIZATION_NONE).format(n.toDouble(), android.icu.text.RelativeDateTimeFormatter.Direction.LAST, u) }
private fun nomes(l: List<String>) = l.joinToString(", ") { Amigos.chama(it) }

@Composable fun PaginaAmigos() {
    val g = Amigos; val aqui = rememberCoroutineScope(); var recebi by remember { mutableStateOf(false) }; var convite by remember { mutableStateOf("") }; var fazendo by remember { mutableStateOf(false) }; var manda by remember { mutableStateOf<Amigo?>(null) }
    LaunchedEffect(Unit) { g.liga(); g.renova() }; LaunchedEffect(Caminho.convite) { if (Caminho.convite.isNotEmpty()) recebi = true }
    Pagina(tr("Friends", "Amigos"), puxa = { g.acorda(); delay(900); g.renova() }, vao = 14.dp) {
        if (!g.ligado) { if (g.erro.isNotEmpty()) item { Vazio("users", g.erro, m = Modifier.padding(top = 60.dp)); Largo("arrow-clockwise", tr("Try again", "Tentar de novo"), Modifier.padding(horizontal = margem)) { aqui.launch { g.liga() } } } else item { Girando(Modifier.fillMaxWidth().padding(top = 160.dp)) }; return@Pagina }
        if (g.l.isEmpty()) item("comeco") { Comeco() } else { items(g.l, { it.id }) { a -> CartaoAmigo(a) { manda = a } }; if (g.com.isNotEmpty()) item("com") { Row(Modifier.padding(horizontal = margem).fillMaxWidth().background(chapa, RoundedCornerShape(14.dp)).padding(horizontal = 16.dp, vertical = 12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Ic("headphones", 20.dp); Txt(tr("${nomes(g.com)} listening with you", "${nomes(g.com)} ouvindo com você"), 15, 550, linhas = 2, m = Modifier.weight(1f)); Pilula(tr("End", "Encerrar")) { g.encerra() } } } }
        items(g.espera, { "e$it" }) { i -> Row(Modifier.padding(horizontal = margem).fillMaxWidth().background(chapa, RoundedCornerShape(16.dp)).padding(16.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Ic("link-simple", 22.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) { Txt(tr("Waiting for your friend", "Esperando o seu amigo"), 16, 600); Txt(tr("You connect when you both have Overtone open.", "Vocês se ligam quando os dois abrirem o Overtone."), 13.5, cor = t2, linhas = 2) }; Pilula(tr("Cancel", "Cancelar")) { g.largaEspera(i) } } }
        item("convida") { Row(Modifier.padding(horizontal = margem), Arrangement.spacedBy(12.dp)) { Largo("link-simple", if (fazendo) tr("Creating", "Criando") else tr("Invite", "Convidar"), Modifier.weight(1f), g.l.isEmpty(), vale = !fazendo) { fazendo = true; aqui.launch { g.convite()?.let { convite = it }; fazendo = false } }; Largo("users", tr("I got an invite", "Recebi um convite"), Modifier.weight(1f)) { recebi = true } } }
        if (g.ganhei.isNotEmpty()) { item("g") { Cabeca(tr("Sent to you", "Mandaram pra você"), Modifier.padding(top = 14.dp)) }; items(g.ganhei, { "g" + it.id }) { LinhaDada(it, false) } }
        if (g.listas.isNotEmpty()) { item("l") { Cabeca(tr("Made together", "Feitas a dois"), Modifier.padding(top = 14.dp)) }; items(g.listas, { "l" + it.id }) { x -> Uma(x.l.map { it.m }, x.n, tr("With ${nomes(x.com)}", "Com ${nomes(x.com)}") + ", " + nMusicas(x.l.size)) { Caminho.vai("listaJunto", x.id) } } }
        if (g.dei.isNotEmpty()) { item("d") { Cabeca(tr("Sent by you", "Você mandou"), Modifier.padding(top = 14.dp)) }; items(g.dei, { "d" + it.id }) { LinhaDada(it, true) } }
        if (g.l.isNotEmpty()) item("regras") { Bloco(tr("What they can do", "O que eles podem"), tr("To hide a song or an artist, press and hold it.", "Pra esconder uma música ou um artista, segure o dedo nele.")) {
            LinhaChave(tr("See what I'm playing", "Ver o que estou ouvindo"), "", g.mostra) { g.poeMostra(it) }; LinhaChave(tr("Listen along with me", "Ouvir junto comigo"), "", g.empresta) { g.poeEmpresta(it) }; LinhaChave(tr("Browse my library", "Abrir minha biblioteca"), "", g.estante) { g.poeEstante(it) }
            if (g.esconde.isNotEmpty()) LinhaVal(tr("Hidden from friends", "Escondido dos amigos"), "${g.esconde.size}") { Caminho.vai("escondidas") }
        } }
    }
    if (convite.isNotEmpty()) Convida(convite) { convite = "" }; if (recebi) Recebe { recebi = false; Caminho.convite = "" }; manda?.let { a -> MandaPlaylist(a) { manda = null } }
}
@Composable private fun Comeco() = Column(Modifier.padding(horizontal = margem).padding(top = 18.dp, bottom = 12.dp), Arrangement.spacedBy(20.dp)) {
    Txt(tr("Listen together with a friend", "Ouça junto com um amigo"), 26, 700, linhas = 2, aperta = -0.5f)
    for ((i, t, s) in listOf(Triple("headphones", tr("Same song, same second", "A mesma música, no mesmo segundo"), tr("Either of you can pause, skip or add to the queue.", "Qualquer um pausa, pula ou põe na fila.")), Triple("playlist", tr("Playlists for two", "Playlists a dois"), tr("Each one adds their own songs, and both can play them.", "Cada um põe as suas, e os dois ouvem tudo.")), Triple("link-simple", tr("Straight from one to the other", "Direto de um pro outro"), tr("Encrypted, with no account and no company in the middle.", "Cifrado, sem conta e sem empresa no meio."))))
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) { Box(Modifier.size(44.dp).background(chapa, CircleShape), Alignment.Center) { Ic(i, 22.dp) }; Column(Modifier.padding(top = 2.dp), Arrangement.spacedBy(3.dp)) { Txt(t, 16.5, 600, linhas = 2); Txt(s, 14.5, cor = t2, linhas = 3) } }
}
/** Um amigo: o que ele ouve agora e o que dá pra fazer. */
@Composable private fun CartaoAmigo(a: Amigo, manda: () -> Unit) { val g = Amigos; val aqui = rememberCoroutineScope(); val x = a.agora
    Column(Modifier.padding(horizontal = margem).fillMaxWidth().background(chapa, RoundedCornerShape(16.dp)).padding(16.dp), Arrangement.spacedBy(14.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
            if (x != null) Capa(x.c, 58.dp, 9.dp) else Inicial(a.nome, 58.dp)
            Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(7.dp), verticalAlignment = Alignment.CenterVertically) { Txt(a.nome, 17, 650, m = Modifier.weight(1f, false)); if (a.vivo) Box(Modifier.size(7.dp).background(Color(0xFF7DDC9A), CircleShape)) }
                if (x != null) { Txt(x.t, 14.5, 500, Color.White.copy(alpha = 0.9f)); Txt(if (x.toca) x.a else tr("Paused", "Pausado") + ", " + x.a, 13, cor = t2) } else Txt(if (a.vivo) tr("Nothing playing", "Nada tocando") else if (a.visto > 0) tr("Last seen ${haQuanto(a.visto)}", "Visto ${haQuanto(a.visto)}") else tr("Hasn't connected yet", "Ainda não se conectou"), 14, cor = t2)
            }
            BotaoIc("dots-three", tr("More", "Mais"), 24.dp) { Menus.abre(listOf(ItemMenu("export", tr("Send a playlist", "Mandar uma playlist"), faz = manda), ItemMenu("playlist", tr("New playlist for two", "Playlist nova a dois")) { Pergunta.escreve(tr("New playlist with ${a.nome}", "Playlist nova com ${a.nome}"), tr("Create", "Criar")) { n -> vida.launch { g.novaLista(n, a.id, emptyList())?.let { Caminho.vai("listaJunto", it) } } } }, ItemMenu.RISCO,
                ItemMenu("user", tr("End friendship", "Desfazer a amizade"), true) { Pergunta.faz(tr("End your friendship with ${a.nome}?", "Desfazer a amizade com ${a.nome}?"), tr("The playlists you sent each other disappear from both devices.", "As playlists que um mandou pro outro somem dos dois aparelhos."), tr("End friendship", "Desfazer a amizade")) { g.desfaz(a.id) } }), a.nome) }
        }
        if (x != null && x.d > 0) { var s by remember(x) { mutableDoubleStateOf(x.seg) }; LaunchedEffect(x) { while (true) { s = x.seg; delay(1000) } }; Fio(min(1.0, s / x.d)) }
        val com = g.junto == a.id
        if (!com && !a.vivo) Txt(tr("Overtone is closed on their device. Listening along and the library come back when they open it.", "O Overtone está fechado no aparelho dele. Ouvir junto e a biblioteca voltam quando ele abrir."), 13.5, cor = t2, linhas = 3)
        else {
            if (com || a.junto || a.estante) Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (com) Largo("x", tr("Leave", "Sair"), Modifier.weight(1f), alto = 42.dp) { g.sai() } else if (a.junto) Largo("headphones", if (g.entrando == a.id) tr("Joining", "Entrando") else tr("Listen along", "Ouvir junto"), Modifier.weight(1f), x != null, 42.dp, g.entrando == null) { aqui.launch { g.entra(a) } }
                if (a.estante) Largo("vinyl-record", tr("Library", "Biblioteca"), Modifier.weight(1f), alto = 42.dp, vale = a.vivo) { Caminho.vai("estante", a.id) }
            }
            if (!com && (!a.junto || !a.estante)) Txt(if (a.junto) tr("${a.nome} keeps the library private.", "${a.nome} deixa a biblioteca fechada.") else if (a.estante) tr("${a.nome} turned listening along off.", "${a.nome} desligou o ouvir junto.") else tr("${a.nome} turned listening along and the library off.", "${a.nome} desligou o ouvir junto e a biblioteca."), 13.5, cor = t2, linhas = 3)
        }
    } }
@Composable private fun LinhaDada(d: Dada, minha: Boolean) { val g = Amigos; val q = g.guardando[d.id]
    Uma(d.l, d.n, if (q != null) tr("Keeping ${q.first} of ${q.second}", "Guardando ${q.first} de ${q.second}") else if (minha) tr("To ${g.chama(d.quem)}", "Pra ${g.chama(d.quem)}") + (if (d.chegou) "" else tr(", waiting for them to connect", ", esperando se conectar")) else tr("From ${g.chama(d.quem)}, ${haQuanto(d.em)}", "De ${g.chama(d.quem)}, ${haQuanto(d.em)}"), !minha && d.nova) { Caminho.vai("dada", d.id) } }
@Composable private fun Uma(l: List<Musica>, t: String, s: String, novo: Boolean = false, faz: () -> Unit) = Row(Modifier.fillMaxWidth().toque(0.985f, faz = faz).padding(horizontal = margem), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Mosaico(l, 56.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(t, 16.5, 550); Txt(s, 13.5, cor = t2) }; if (novo) Box(Modifier.size(8.dp).background(Color.White, CircleShape)); Ic("caret-right", 13.dp, t3) }

/** O convite pronto pra mandar. */
@Composable private fun Convida(v: String, fecha: () -> Unit) { val n = remember { Amigos.l.size }; LaunchedEffect(Amigos.l.size) { if (Amigos.l.size != n) fecha() }; var copiou by remember { mutableStateOf(false) }
    val t = tr("Join me on Overtone. Copy this message, open Friends in Overtone and choose \"I got an invite\":\n$v", "Vem ouvir comigo no Overtone. Copie esta mensagem, abra Amigos no Overtone e escolha \"Recebi um convite\":\n$v")
    Folha(fecha) { Column(Modifier.padding(horizontal = 24.dp).padding(top = 6.dp, bottom = 24.dp), Arrangement.spacedBy(12.dp)) { Txt(tr("Your invite is ready", "O convite está pronto"), 22, 700); Txt(tr("Send it to one person. It works once, for one day. You connect when you both have Overtone open.", "Mande pra uma pessoa. Ele vale uma vez, por um dia. Vocês se ligam quando os dois estiverem com o Overtone aberto."), 15, cor = t2, linhas = 4); Spacer(Modifier.height(8.dp))
        Largo("export", tr("Send invite", "Mandar o convite"), Modifier.fillMaxWidth(), true, 50.dp) { enviaTexto(t) }; Largo(if (copiou) "check" else "link-simple", if (copiou) tr("Copied", "Copiado") else tr("Copy", "Copiar"), Modifier.fillMaxWidth(), alto = 50.dp) { copia(t); copiou = true } } } }
/** Copia sem mostrar o conteúdo na prévia do Android 13. */
fun copia(t: String) { val c = android.content.ClipData.newPlainText("Overtone", t); if (android.os.Build.VERSION.SDK_INT >= 33) c.description.extras = android.os.PersistableBundle().apply { putBoolean(android.content.ClipDescription.EXTRA_IS_SENSITIVE, true) }; ctx.getSystemService(android.content.ClipboardManager::class.java).setPrimaryClip(c) }
@Composable private fun Recebe(fecha: () -> Unit) { var t by remember { mutableStateOf(Caminho.convite) }; var erro by remember { mutableStateOf("") }; var indo by remember { mutableStateOf(false) }; val aqui = rememberCoroutineScope()
    val entra = { if (!indo && t.isNotBlank()) { indo = true; erro = ""; aqui.launch { Amigos.liga(); try { Amigos.aceita(t); fecha() } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { erro = Casa.motivo(e) }; indo = false } } }
    Folha(fecha) { Column(Modifier.padding(horizontal = 24.dp).padding(top = 6.dp, bottom = 24.dp), Arrangement.spacedBy(12.dp)) { Txt(tr("Paste the invite", "Cole o convite"), 22, 700); Txt(tr("The whole message works too. If your friend is away, the invite waits for them.", "Pode ser a mensagem inteira. Se o seu amigo não estiver com o app aberto, o convite espera por ele."), 15, cor = t2, linhas = 3)
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) { Campo(t, { t = it }, "overtone:", Modifier.weight(1f), pronto = { entra() }); Pilula(tr("Paste", "Colar")) { ctx.getSystemService(android.content.ClipboardManager::class.java).primaryClip?.getItemAt(0)?.coerceToText(ctx)?.toString()?.let { t = it; entra() } } }
        if (erro.isNotEmpty()) Txt(erro, 14, cor = ruim, linhas = 4); Spacer(Modifier.height(8.dp)); Largo("", if (indo) tr("Connecting", "Conectando") else tr("Become friends", "Virar amigo"), Modifier.fillMaxWidth(), true, 50.dp, !indo && t.isNotBlank()) { entra() } } } }
val ruim = Color(0xFFFF9B8A)
/** Escolher uma playlist minha, ou as favoritas, e mandar pra alguém. */
@Composable fun MandaPlaylist(a: Amigo, fecha: () -> Unit) { var quem by remember { mutableStateOf<Pair<String, List<Musica>>?>(null) }; var msg by remember { mutableStateOf("") }; var pode by remember { mutableStateOf(true) }; val ac = Acervo; val q = quem
    Folha(fecha) { TopoFolha(tr("Send a playlist", "Mandar uma playlist"), if (q == null) tr("Cancel", "Cancelar") else tr("Back", "Voltar"), { if (q == null) fecha() else quem = null })
        if (q != null) Column(Modifier.padding(horizontal = 24.dp).padding(top = 12.dp, bottom = 24.dp), Arrangement.spacedBy(16.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) { Mosaico(q.second, 72.dp); Column(verticalArrangement = Arrangement.spacedBy(3.dp)) { Txt(q.first, 18, 650, linhas = 2); Txt(quanto(q.second), 14, cor = t2) } }; Campo(msg, { msg = it.take(300) }, tr("Say something (optional)", "Escreva algo (se quiser)"))
            Row(verticalAlignment = Alignment.CenterVertically) { Txt(tr("They can keep it on their device", "Pode guardar no aparelho dele"), 16, m = Modifier.weight(1f), linhas = 2); Chave(pode) { pode = it } }
            Txt(if (pode) tr("The songs stay locked inside their Overtone. They never become loose files.", "As músicas ficam trancadas no Overtone dele. Nunca viram arquivos soltos.") else tr("It plays only while your device is on.", "Só toca enquanto o seu aparelho estiver ligado."), 13.5, cor = t2, linhas = 3)
            Largo("export", tr("Send to ${a.nome}", "Mandar pra ${a.nome}"), Modifier.fillMaxWidth(), true, 50.dp) { Amigos.da(q.second, q.first, msg.trim(), a.id, pode); fecha() }
        } else { val l = remember { (if (ac.favoritas.isEmpty()) emptyList() else listOf(tr("Favorite songs", "Favoritas") to ac.m(ac.ordemFav.reversed()))) + ac.playlists.map { it.n to ac.m(it.l) }.filter { it.second.isNotEmpty() } }
            if (l.isEmpty()) Vazio("playlist", tr("No playlists yet", "Nenhuma playlist ainda")) else LazyColumn(Modifier.weight(1f, false), contentPadding = PaddingValues(horizontal = margem, vertical = 8.dp)) { items(l) { (n, m) -> Row(Modifier.fillMaxWidth().toque(0.985f) { quem = n to m }.padding(vertical = 6.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Mosaico(m, 52.dp); Column(verticalArrangement = Arrangement.spacedBy(2.dp)) { Txt(n, 16.5, 500); Txt(quanto(m), 13, cor = t2) } } } } }
    } }
@Composable private fun AltoLista(l: List<Musica>, t: String, s: String, c: @Composable ColumnScope.() -> Unit) = Column(Modifier.fillMaxWidth().padding(horizontal = margem).padding(top = 12.dp, bottom = 18.dp), Arrangement.spacedBy(16.dp), Alignment.CenterHorizontally) { Box(Modifier.shadow(22.dp, RoundedCornerShape(12.dp))) { Mosaico(l, 200.dp, 12.dp) }; Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) { Txt(t, 22, 700, linhas = 2, meio = true); Txt(s, 15, cor = Color.White.copy(alpha = 0.75f)) }; c() }
/** Uma playlist feita a dois. */
@Composable fun PaginaListaJunto(id: String) { val g = Amigos; val x = g.listas.firstOrNull { it.id == id }; if (x == null) { Sumiu(); return }; val l = x.l.map { it.m }; var escolhe by remember { mutableStateOf(false) }
    Pagina("", l.firstOrNull()?.c ?: "", botoes = { BotaoIc("dots-three", tr("More", "Mais")) { Menus.abre(listOf(ItemMenu("trash", tr("Remove from this phone", "Tirar deste celular"), true) { Pergunta.faz(tr("Remove ${x.n}?", "Tirar ${x.n}?"), tr("Your friend keeps their copy.", "O seu amigo continua com a dele."), tr("Remove", "Tirar")) { Caminho.volta(); g.apaga(x) } }), x.n) } }) {
        item("alto") { AltoLista(l, x.n, listOf(tr("With ${nomes(x.com)}", "Com ${nomes(x.com)}"), if (l.isEmpty()) "" else quanto(l)).filter { it.isNotEmpty() }.joinToString(" · ")) { Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { Largo("play-fill", tr("Play", "Tocar"), Modifier.weight(1f), true, vale = l.isNotEmpty()) { Tocador.toca(l, de = x.n) }; Largo("plus", tr("Add songs", "Pôr músicas"), Modifier.weight(1f)) { escolhe = true } } } }
        if (l.isEmpty()) item { Txt(tr("Add the first ones. Your friend sees them right away.", "Ponha as primeiras. O seu amigo vê na hora."), 15, cor = t2, linhas = 3, meio = true, m = Modifier.fillMaxWidth().padding(30.dp)) }
        items(x.l.size, { x.l[it].id }) { i -> val o = x.l[i]; Column(Modifier.padding(horizontal = margem)) { if (i > 0) Traco(); Linha(o.m, sub = o.m.a + " · " + g.chama(o.quem), tira = if (o.quem == g.meuId) ({ g.tira(o.id, x.id) }) else null) { Tocador.toca(l, i, x.n) } } }
    }
    if (escolhe) EscolheMusicas({ escolhe = false }) { g.poe(it, x) } }
/** Procurar e marcar várias músicas de uma vez. */
@Composable fun EscolheMusicas(fecha: () -> Unit, pronto: (List<Musica>) -> Unit) { var q by remember { mutableStateOf("") }; var m by remember { mutableStateOf(emptyList<Musica>()) }; val a = Acervo; val l = rememberConta(q, ini = emptyList<Musica>()) { if (q.isEmpty()) (a.m(a.recentes) + a.m(a.ordemFav.reversed())).distinctBy { it.id } else arrumaMusicas(q, "q").take(200) }
    Folha(fecha) { TopoFolha(if (m.isEmpty()) tr("Add songs", "Pôr músicas") else tr("${m.size} selected", "${m.size} escolhidas"), tr("Cancel", "Cancelar"), fecha, tr("Add", "Pôr"), m.isNotEmpty()) { pronto(m); fecha() }
        Campo(q, { q = it }, tr("Find a song", "Achar uma música"), Modifier.padding(horizontal = margem, vertical = 8.dp), "magnifying-glass", acao = androidx.compose.ui.text.input.ImeAction.Search, limpa = true)
        LazyColumn(Modifier.fillMaxHeight(0.82f), contentPadding = PaddingValues(horizontal = margem, vertical = 4.dp)) { items(l, { it.id }) { x -> val on = m.any { it.id == x.id }; Row(Modifier.fillMaxWidth().toque(0.985f) { m = if (on) m.filter { it.id != x.id } else m + x }.padding(vertical = 5.dp).semantics { selected = on }, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Capa(x.c, 46.dp, 6.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(x.t, 16, 500); Txt(x.a, 13.5, cor = t2) }; Ic(if (on) "check-circle" else "plus-circle", 22.dp, if (on) Color.White else t3) } } }
    } }
/** Uma playlist que um mandou pro outro. */
@Composable fun PaginaDada(id: String) { val g = Amigos; val minha = g.dei.any { it.id == id }; val d = (g.ganhei + g.dei).firstOrNull { it.id == id }; if (d == null) { Sumiu(); return }; val q = g.guardando[d.id]; val tudo = d.tem >= d.l.count { it.deAmigo }; LaunchedEffect(id) { if (!minha) g.viu(d) }
    val tira = { Pergunta.faz(if (minha) tr("Take ${d.n} back?", "Pegar ${d.n} de volta?") else tr("Remove ${d.n}?", "Tirar ${d.n}?"), if (minha) tr("It disappears from your friend's device.", "Ela some do aparelho do seu amigo.") else tr("It leaves this phone.", "Ela sai deste celular."), if (minha) tr("Take it back", "Pegar de volta") else tr("Remove", "Tirar")) { Caminho.volta(); if (minha) g.recolhe(d) else g.dispensa(d) } }
    Pagina("", d.l.firstOrNull()?.c ?: "", botoes = { BotaoIc("dots-three", tr("More", "Mais")) { Menus.abre(listOf(ItemMenu("trash", if (minha) tr("Take it back", "Pegar de volta") else tr("Remove", "Tirar daqui"), true, faz = tira)), d.n) } }) {
        item("alto") { AltoLista(d.l, d.n, (if (minha) tr("To ${g.chama(d.quem)}", "Pra ${g.chama(d.quem)}") else tr("From ${g.chama(d.quem)}", "De ${g.chama(d.quem)}")) + " · " + quanto(d.l)) {
            if (d.msg.isNotEmpty()) Txt("“${d.msg}”", 16, 500, linhas = 6, meio = true)
            if (!minha && d.pede) { Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { Largo("check", tr("Accept", "Aceitar"), Modifier.weight(1f), true) { g.responde(d, true) }; Largo("x", tr("No, thanks", "Não quero"), Modifier.weight(1f)) { g.responde(d, false); Caminho.volta() } }; Txt(tr("Accepting keeps the songs on this phone.", "Aceitar guarda as músicas neste celular."), 13, cor = t2) }
            else Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { Largo("play-fill", tr("Play", "Tocar"), Modifier.weight(1f), true) { Tocador.toca(d.l, de = d.n) }; if (!minha && d.pode) Largo(if (tudo) "check" else "arrow-down", if (q != null) tr("${q.first} of ${q.second}", "${q.first} de ${q.second}") else if (tudo) tr("On this phone", "Neste celular") else tr("Keep", "Guardar"), Modifier.weight(1f), vale = !tudo && q == null) { g.guardaAqui(d) } }
            if (!minha && !d.pode) Txt(tr("Listen only: it plays while your friend is online.", "Só pra ouvir: toca enquanto o seu amigo estiver ligado."), 13, cor = t2, linhas = 2, meio = true)
        } }
        linhas(d.l) { Tocador.toca(d.l, it, d.n) }
    } }
/** A biblioteca de um amigo, quando ele deixa. */
@Composable fun PaginaEstante(id: String) { val n = Amigos.chama(id); var l by remember { mutableStateOf<List<Musica>?>(null) }; var erro by remember { mutableStateOf("") }; var q by rememberSaveable { mutableStateOf("") }; val b = liso(q); val v = (l ?: emptyList()).filter { b.isEmpty() || b in liso(it.t + " " + it.a + " " + it.al) }
    LaunchedEffect(id) { if (l == null) try { l = Amigos.estanteDe(id).sortedWith(compareBy({ liso(it.a) }, { liso(it.al) }, { it.n }, { liso(it.t) })) } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Exception) { erro = Casa.motivo(e) } }
    Pagina(tr("$n's library", "Biblioteca de $n")) { if (erro.isNotEmpty()) item { Vazio("users", erro, m = Modifier.padding(top = 60.dp)) } else if (l == null) item { Girando(Modifier.fillMaxWidth().padding(top = 150.dp)) } else { item("alto") { Column(Modifier.padding(horizontal = margem).padding(bottom = 8.dp), Arrangement.spacedBy(12.dp)) { Campo(q, { q = it }, tr("Find in it", "Achar nela"), ic = "magnifying-glass", limpa = true); Dupla(vale = v.isNotEmpty(), toca = { Tocador.toca(v, de = n) }) { Tocador.mistura(v, n) }; Txt(quanto(v), 14, cor = t2) } }; linhas(v) { Tocador.toca(v, it, n) } } } }
/** O que os amigos não veem. */
@Composable fun PaginaEscondidas() { val g = Amigos; val l = g.esconde.sorted(); Pagina(tr("Hidden from friends", "Escondido dos amigos")) { if (l.isEmpty()) item { Vazio("eye-slash", tr("Nothing hidden", "Nada escondido"), m = Modifier.padding(top = 60.dp)) }; items(l, { it }) { k -> val ar = k.startsWith("a:"); val x = Acervo.porId[k]; val nome = if (ar) k.drop(2) else x?.t ?: tr("A song that left your library", "Uma música que saiu da biblioteca")
    Row(Modifier.fillMaxWidth().padding(horizontal = margem, vertical = 6.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) { Capa(if (ar) Acervo.porArtista[nome]?.c ?: "" else x?.c ?: "", 46.dp, if (ar) 23.dp else 6.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(nome, 16.5, 500); Txt(if (ar) tr("Artist", "Artista") else x?.a ?: "", 13.5, cor = t2) }; Pilula(tr("Show", "Mostrar")) { g.poeEsconde(k, false) } } } } }
