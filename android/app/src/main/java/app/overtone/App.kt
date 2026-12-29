package app.overtone

import android.app.Application
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.core.content.IntentCompat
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

class App : Application() {
    override fun onCreate() { super.onCreate(); ctx = this }
    private var ligado = false
    /** Liga tudo uma vez só, seja pela tela ou pelo serviço de som. */
    fun liga(demo: Boolean = false) {
        if (ligado) return; ligado = true; Casa.demo = demo
        Habito.abre(); Baixados.abre(); Escutas.abre(); Perfil.abre()
        Rede.mudou = { Tocador.rede(Rede.tem); if (Rede.tem) { Prontas.roda(); Amigos.acorda(); Ligados.religa() } }; Rede.liga(); Volume.liga(); Foco.liga(); Equaliza.passa(); Tocador.liga(); Nucleo.abre(); Livros.abre()
        if (Casa.pronta) comeca()
    }
    fun comeca() { vida.launch { Acervo.abre(); if (Casa.demo) { Demo.abre(); return@launch }; Tocador.lembra(); Ligados.liga(); Atualiza.abre(); Amigos.comeca(); Prontas.roda(); Perfil.acerta() } }
}

class Tela : ComponentActivity() {
    override fun onCreate(b: Bundle?) {
        super.onCreate(b); enableEdgeToEdge(SystemBarStyle.dark(android.graphics.Color.TRANSPARENT), SystemBarStyle.dark(android.graphics.Color.TRANSPARENT)); if (android.os.Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        Demo.modo = intent.getStringExtra("tela") ?: ""; if (intent.getBooleanExtra("demo", false)) intent.getStringExtra("lingua")?.let { Lingua.escolha = it }; (application as App).liga(intent.getBooleanExtra("demo", false)); if (b == null) recebe(intent)
        volumeControlStream = android.media.AudioManager.STREAM_MUSIC; setContent { Raiz() }
    }
    override fun onNewIntent(i: Intent) { super.onNewIntent(i); setIntent(i); recebe(i) }
    private var foi = false
    override fun onStop() { super.onStop(); Atualiza.saiu(); Amigos.foiPraTras() }
    override fun onStart() { super.onStart(); Atualiza.veio(); if (!foi) { foi = true; return }; if (Casa.demo) return; Amigos.voltou(); if (!Casa.pronta) return; Ligados.religa(); Livros.buscaProntos(); vida.launch { Acervo.voltou(); Perfil.acerta(); Prontas.roda(); Espaco.confere(); Atualiza.noServidor() } }
    private fun recebe(i: Intent) {
        val c = Caminho; if (i.getBooleanExtra("toca", false)) { c.aberto = Tocador.atual != null || Livros.ligado; return }
        if (i.action == Intent.ACTION_SEND && !i.hasExtra(Intent.EXTRA_STREAM)) i.getStringExtra(Intent.EXTRA_TEXT)?.let { t -> if (Elo.link(t) != null) { c.aberto = false; c.aba = Aba.BUSCA; c.elo = t } else Recado.diz(tr("I couldn't find out which song that link is.", "Não consegui descobrir que música é essa do link.")); return }
        val u = if (i.action == Intent.ACTION_SEND) IntentCompat.getParcelableExtra(i, Intent.EXTRA_STREAM, android.net.Uri::class.java) else i.data; u ?: return
        c.aberto = false; c.aba = Aba.BIBLIOTECA; if (u.scheme == "overtone") { c.convite = u.toString(); c.vai("amigos") } else if (u.scheme == "content") { c.vai("livros"); Livros.le(u) }
    }
}

@Composable fun Raiz() = MaterialTheme(darkColorScheme()) { CompositionLocalProvider(androidx.compose.foundation.LocalOverscrollFactory provides rememberPlatformOverscrollFactory(Color.White.copy(alpha = 0.3f))) {
    Box(Modifier.fillMaxSize().background(Color.Black)) { if (Casa.pronta) Abas() else Entrada(); MostraRecado(Modifier.align(Alignment.TopCenter).statusBarsPadding().padding(top = 8.dp)) }
} }
/** As abas e tudo o que abre por cima delas. */
@Composable private fun Abas() { val c = Caminho; val teclado = WindowInsets.ime.getBottom(LocalDensity.current) > 0; val guarda = rememberSaveableStateHolder(); val temNova = Livros.novo
    BackHandler(c.aba != Aba.INICIO || c.pilha(c.aba).isNotEmpty() || c.aberto) { if (c.aberto) c.aberto = false else if (!c.volta()) c.aba = Aba.INICIO }
    Column(Modifier.fillMaxSize().then(if (c.aberto) Modifier.clearAndSetSemantics {} else Modifier)) {
        val aqui = Triple(c.aba, c.pilha(c.aba).size, c.pilha(c.aba).lastOrNull())
        Box(Modifier.weight(1f).then(if (teclado) Modifier.imePadding() else Modifier)) { AnimatedContent(aqui, Modifier.fillMaxSize(), { val vai = targetState.second > initialState.second
            if (targetState.first != initialState.first) fadeIn(tween(130)) togetherWith fadeOut(tween(90)) else if (vai) (slideInHorizontally(spring(1f, 500f)) { it / 5 } + fadeIn(tween(170))) togetherWith fadeOut(tween(120)) else fadeIn(tween(170)) togetherWith (slideOutHorizontally(spring(1f, 500f)) { it / 5 } + fadeOut(tween(140))) }, label = "pagina") { (a, n, r) ->
            CompositionLocalProvider(LocalAba provides a) { val k = "$a/$n/${r?.o}/${r?.q}"; guarda.SaveableStateProvider(k) { if (r != null) Destino(r) else when (a) { Aba.INICIO -> Inicio(); Aba.NOVO -> Novo(); Aba.RADIO -> Radio(); Aba.BIBLIOTECA -> Biblioteca(); Aba.BUSCA -> Busca() } } } } }
        if (!teclado) Pe()
    }
    // a tela de tocar sobe por cima de tudo e desce com o dedo
    AnimatedVisibility(c.aberto, enter = fadeIn(tween(250)), exit = fadeOut(tween(250))) { Box(Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.55f)).pointerInput(Unit) { detectTapGestures { } }) }
    // só a música tocando gira com o celular; num tablet, tudo gira
    val gira = c.aberto && !Livros.ligado; val tela = androidx.compose.ui.platform.LocalContext.current as? android.app.Activity
    LaunchedEffect(gira) { tela?.requestedOrientation = if (tela.resources.configuration.smallestScreenWidthDp >= 600) android.content.pm.ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED else if (gira) android.content.pm.ActivityInfo.SCREEN_ORIENTATION_FULL_USER else android.content.pm.ActivityInfo.SCREEN_ORIENTATION_PORTRAIT }
    AnimatedVisibility(c.aberto, enter = slideInVertically(spring(1f, 260f)) { it }, exit = slideOutVertically(spring(1f, 320f)) { it }) { if (Livros.ligado) TocaLivro() else Tocando() }
    if (c.chaveVoz) FolhaChave(); if (temNova != null) Confere(temNova); c.cartao?.let { FazCartao(it) }; c.creditos?.let { Creditos(it) }; c.poeEm?.let { PoeEmPlaylist(it) }; MostraMenu(); MostraPergunta(); Avisos() }
/** O pedido de mostrar notificações só vem quando o som começa: é nela que ficam os botões. */
@Composable private fun Avisos() { if (android.os.Build.VERSION.SDK_INT < 33 || Casa.demo) return; val p = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { }; val toca = Tocador.tocando || Livros.ligado && Livros.quer; LaunchedEffect(toca) { if (toca && !guardado.getBoolean("pediuAviso", false) && ctx.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) { guardado.edit().putBoolean("pediuAviso", true).apply(); delay(1200); p.launch(android.Manifest.permission.POST_NOTIFICATIONS) } } }

@Composable fun Sumiu() = Pagina("") { item { Vazio("music-notes-simple", tr("This isn't in your library anymore", "Isso não está mais na sua biblioteca"), m = Modifier.padding(top = 80.dp)) } }
@Composable private fun Destino(r: Rota) { val a = Acervo; val q = r.q
    @Composable fun <T> se(x: T?, f: @Composable (T) -> Unit) { if (x != null) f(x) else if (a.estado == Acervo.Estado.LENDO) Pagina("") { item { Girando(Modifier.fillMaxWidth().padding(top = 160.dp)) } } else Sumiu() }
    when (r.o) {
        "album" -> se(a.porAlbum[q]) { PaginaAlbum(it) }; "artista" -> se(a.porArtista[q]) { PaginaArtista(it) }; "mix" -> se(a.mixes.firstOrNull { it.k == q }) { PaginaGrupo(it) }; "epoca" -> se(a.epocas.firstOrNull { it.k == q }) { PaginaGrupo(it) }; "genero" -> se(a.generos.firstOrNull { it.k == q }) { PaginaGenero(it) }; "lista" -> se(a.playlists.firstOrNull { it.id == q }) { PaginaPlaylist(it) }
        "favoritas" -> PaginaLista(tr("Favorite songs", "Favoritas"), tr("Everything you gave a heart", "Tudo que ganhou um coração"), a.m(a.ordemFav.reversed()), true); "recentes" -> PaginaLista(tr("Recently played", "Tocadas há pouco"), "", a.m(a.recentes), ic = "clock-counter-clockwise"); "adicionadas" -> GradeAlbuns(tr("Recently added", "Chegaram há pouco"), remember(a.albuns) { novidades(200) })
        "playlists" -> TodasPlaylists(); "artistas" -> TodosArtistas(); "albuns" -> TodosAlbuns(); "musicas" -> TodasMusicas(); "generos" -> TodosGeneros(); "baixadas" -> Baixadas(); "ajustes" -> Ajustes(); "ajuste" -> PaginaAjuste(q); "comprar" -> ComprarDepois()
        "livros" -> PaginaLivros(); "livro" -> PaginaLivro(q); "livrosServidor" -> PaginaServidor(); "faxina" -> Faxina(); "mes" -> PaginaMes(); "eq" -> PaginaEq(); "amigos" -> PaginaAmigos(); "estante" -> PaginaEstante(q); "listaJunto" -> PaginaListaJunto(q); "dada" -> PaginaDada(q); "escondidas" -> PaginaEscondidas()
        "versoes" -> se(a.porId[q]) { PaginaVersoes(it) }; "descanso" -> PaginaDescanso(); "licencas" -> Licencas(); else -> Sumiu()
    } }

/** A primeira tela: o servidor de casa, ou as músicas que já estão no celular. */
@Composable private fun Entrada() { var t by rememberSaveable { mutableStateOf("") }; var erro by remember { mutableStateOf("") }; var indo by remember { mutableStateOf(false) }; val aqui = rememberCoroutineScope(); val app = ctx as App
    val entra = { if (!indo) { val u = Casa.arruma(t); if (u == null) erro = tr("That doesn't look like an address.", "Isso não parece um endereço.") else { indo = true; erro = ""; aqui.launch { val r = Casa.prova(u); indo = false; if (r != null) erro = r else { Casa.endereco = u; Livros.casa(); app.comeca() } } } } }
    val licenca = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { sim -> if (sim) { Casa.local = true; app.comeca() } else erro = tr("Without this permission I can't see the songs on the phone.", "Sem essa permissão eu não vejo as músicas do celular.") }
    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color(0xFF2B2B3A), Color(0xFF111118), Color(0xFF0B0B10)))).safeDrawingPadding().imePadding(), Alignment.Center) { Column(Modifier.widthIn(max = 480.dp).verticalScroll(rememberScrollState()).padding(horizontal = 28.dp), Arrangement.spacedBy(14.dp)) {
        Txt("Overtone", 38, 700, aperta = -1f); Txt(tr("Type your music server's address. It stays only on this phone.", "Digite o endereço do seu servidor de músicas. Ele fica só neste celular."), 16, cor = t2, linhas = 4); Campo(t, { t = it; erro = "" }, "https://", tipo = androidx.compose.ui.text.input.KeyboardType.Uri, acao = androidx.compose.ui.text.input.ImeAction.Go, pronto = { entra() })
        if (erro.isNotEmpty()) Txt(erro, 14, cor = ruim, linhas = 4); Largo("", if (indo) tr("Connecting", "Conectando") else tr("Connect", "Conectar"), Modifier.fillMaxWidth(), true, 52.dp, !indo && t.isNotBlank()) { entra() }
        Largo("device-mobile", tr("Use the songs on this phone", "Usar as músicas deste celular"), Modifier.fillMaxWidth(), alto = 52.dp, vale = !indo) { if (Locais.pode()) { Casa.local = true; app.comeca() } else licenca.launch(Locais.licenca) }
    } } }

/** O modo de mostrar, com músicas e capas inventadas: é nele que as telas são conferidas. */
object Demo {
    var modo = ""; val pedido get() = if (modo == "frase") "3 songs by Copper Engine, 5 indie and my most played" else ""
    fun abre() { val a = Acervo; val c = Caminho; val m = a.mixes.firstOrNull() ?: return; val l = a.m(m.l); val n = max(0, l.indexOfFirst { if (modo == "lossless") !it.at && it.bi > 0 else it.at }); Tocador.finge(l, n); val b = Aba.BIBLIOTECA; fun la(o: String, q: String = "", aba: Aba = b) { c.aba = aba; c.vai(o, q) }
        when (modo) {
            "amigos", "amigosvazio" -> { Amigos.finge(modo == "amigosvazio"); la("amigos") }; "listajunto" -> { Amigos.finge(); la("listaJunto", "l1") }; "dada" -> { Amigos.finge(); la("dada", "d1") }; "servidor" -> { Livros.finge(false); Servidor.finge(); la("livrosServidor") }; "baixadas" -> { Baixados.finge(l.take(9).map { it.id }); la("baixadas") }
            "ajsom", "ajcapas", "ajservidor", "ajgeral" -> c.vai("ajuste", modo.drop(2)); "ajespaco" -> { Baixados.finge(l.take(9).map { it.id }); c.vai("ajuste", "espaco") }; "descanso" -> { Habito.finge(l.take(4)); c.vai("descanso") }; "novo" -> c.aba = Aba.NOVO; "radio" -> c.aba = Aba.RADIO; "biblioteca" -> c.aba = b; "busca", "frase" -> c.aba = Aba.BUSCA
            "album" -> la("album", a.albuns[2].k); "artista" -> la("artista", a.artistas[1].n); "mix" -> c.vai("mix", m.k); "genero" -> la("genero", a.generos[0].k, Aba.BUSCA); "musicas", "artistas", "albuns", "comprar", "faxina", "mes" -> la(modo); "ajustes", "favoritas" -> c.vai(modo); "eq" -> { Equaliza.g = listOf(5.0, 2.0, -1.0, 1.0, 3.0); Equaliza.liga = true; la("eq") }; "cartao" -> c.cartao = l[n]; "novas" -> { c.aba = Aba.RADIO; Sintonia.fora = true }
            "nova", "novavem", "novatem", "novainicio" -> { Atualiza.finge(if (modo == "novavem") Atualiza.Passo.VEM else if (modo == "novatem") Atualiza.Passo.TEM else Atualiza.Passo.PRONTA); if (modo != "novainicio") c.vai("ajustes") }
            "toca", "lossless", "letra", "fila", "deitado" -> c.aberto = true; "onde" -> { c.aberto = true; c.onde = true }; "menu" -> Menus.abre(menuMusica(l[n]), l[n].t, l[n].a, l[n].c); "tunel" -> { Tocador.finge(l, n, true); Baixados.finge(l.filterIndexed { i, _ -> i % 5 != 1 && i % 5 != 3 }.map { it.id }); c.aberto = true }
            "livros" -> { Livros.finge(false); Servidor.finge(); la("livros") }; "livro" -> { Livros.finge(false); la("livros"); c.vai("livro", "demo") }; "confere" -> { Livros.finge(false); la("livros"); Livros.fingeAberto() }; "ouve", "ouvetexto", "elementos" -> { Livros.finge(true); c.aberto = true }; "barralivro" -> Livros.finge(true)
        } }
}
