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

/** Os três botões: misturar, tocar, baixar. */
@Composable fun Trio(l: List<Musica>, de: String, tinta: Color, m: Modifier = Modifier) {
    val b = Baixados; val ids = remember(l) { l.map { it.id } }; val tem = b.todas(ids); val vai = b.andando(ids); val vale = l.isNotEmpty()
    Row(m, Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
        Redondo("shuffle", tr("Shuffle", "Misturar"), vale) { Tocador.mistura(l, de) }
        Row(Modifier.size(162.dp, 48.dp).toque(0.96f, vale = vale) { Tocador.toca(l, 0, de) }.background(Color.White, CircleShape), Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) { Ic("play-fill", 16.dp, tinta); Txt(tr("Play", "Tocar"), 17, 600, tinta) }
        if (Casa.local) Redondo("queue", tr("Play next", "Tocar a seguir"), vale) { Tocador.seguida(l) }
        else Redondo(if (tem) "check" else if (vai) "x" else "arrow-down", if (tem) tr("Downloaded", "Baixado") else if (vai) tr("Stop download", "Parar de baixar") else tr("Download", "Baixar"), vale) { if (vai) b.para(ids) else if (!tem) b.baixa(l) }
    }
}
@Composable fun Redondo(ic: String, nome: String, vale: Boolean = true, faz: () -> Unit) = Box(Modifier.background(Color.White.copy(alpha = 0.14f), CircleShape)) { BotaoIc(ic, nome, 21.dp, 48.dp, vale = vale, faz = faz) }

/** O alto da página: a capa inteira até as bordas, ou num quadrado quando ela pede. */
@Composable private fun Alto(c: String, quadrada: Boolean, foto: ImageBitmap? = null, baixo: @Composable () -> Unit) {
    if (quadrada) Column(Modifier.fillMaxWidth().padding(top = rememberAlto() + 56.dp), Arrangement.spacedBy(20.dp), Alignment.CenterHorizontally) { Capa(c, 240.dp, 10.dp, Modifier.shadow(22.dp, RoundedCornerShape(10.dp)), true); baixo() }
    else { val w = LocalConfiguration.current.screenWidthDp.dp; val h = w / 1.18f
        Box(Modifier.fillMaxWidth()) {
            val m = Modifier.size(w, h + 60.dp).graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithContent { drawContent(); drawRect(Brush.verticalGradient(0.6f to Color.Black, 0.98f to Color.Transparent), blendMode = BlendMode.DstIn) }
            if (foto != null) Image(foto, null, m, contentScale = ContentScale.Crop, alignment = Alignment.TopCenter) else CapaCheia(c, m, 1080)
            Box(Modifier.fillMaxWidth().height(110.dp).background(Brush.verticalGradient(listOf(Color.Black.copy(alpha = 0.3f), Color.Transparent))))
            Box(Modifier.fillMaxWidth().padding(top = h - 8.dp), Alignment.TopCenter) { baixo() }
        } }
}
fun enviaTexto(t: String) { ctx.startActivity(android.content.Intent.createChooser(android.content.Intent(android.content.Intent.ACTION_SEND).setType("text/plain").putExtra(android.content.Intent.EXTRA_TEXT, t), null).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)) }
/** Enviar e o menu, no alto de uma página. */
@Composable private fun Topo(l: List<Musica>, nome: String, fixo: String, texto: String, sub: String = "", c: String = "") { BotaoIc("export", tr("Share", "Enviar"), 20.dp) { enviaTexto(texto) }; BotaoIc("dots-three", tr("More", "Mais"), 22.dp) { Menus.abre(menuLista(l, nome, fixo), nome, sub, c) } }

@Composable fun PaginaAlbum(o: Album) {
    val a = Acervo; val l = remember(o, a.musicas) { a.m(o.l) }; val g = l.firstOrNull()?.let { a.nomeGenero[it.g] } ?: ""; val tom = rememberTom(o.c); val mais = remember(o, a.albuns) { a.albuns.filter { it.a == o.a && it.k != o.k }.sortedByDescending { it.y }.take(14) }
    Pagina(o.t, o.c, sobre = true, botoes = { Topo(l, o.t, "al:" + o.k, "${o.t} – ${o.a}", o.a, o.c) }) {
        item { Alto(o.c, tom.quadrada) { Column(Modifier.padding(horizontal = 24.dp), Arrangement.spacedBy(5.dp), Alignment.CenterHorizontally) {
            Txt(o.t, 22, 700, linhas = 3, meio = true); Box(Modifier.toque(vale = o.a in a.porArtista) { Caminho.vai("artista", o.a) }) { Txt(o.a, 17) }
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) { val s = listOf(g, if (o.y > 0) "${o.y}" else "").filter { it.isNotEmpty() }.joinToString(" · "); val cor = Color.White.copy(alpha = 0.7f); Txt(s, 12.5, 500, cor); l.firstOrNull()?.takeIf { it.at || it.bi > 0 }?.let { if (s.isNotEmpty()) Txt("·", 12.5, 500, cor); Selo(it.at, it.bi, 9.5.dp, false, cor) } }
            Trio(l, o.t, tom.fundo, Modifier.padding(top = 14.dp)); Spacer(Modifier.height(18.dp))
        } } }
        linhas(l, n = true, sub = { if (it.a == o.a) "" else it.a }) { Tocador.toca(l, it, o.t) }
        item { Txt(quanto(l), 13, cor = t2, m = Modifier.padding(horizontal = margem, vertical = 14.dp)) }
        if (mais.isNotEmpty()) { item { Cabeca(tr("More by ${o.a}", "Mais de ${o.a}"), Modifier.padding(top = 16.dp, bottom = 14.dp), Rota("artista", o.a)) }; item { Fita { items(mais, { it.k }) { CartaoAlbum(it) } } } }
    }
}
@Composable fun PaginaGrupo(o: Grupo) {
    val l = remember(o, Acervo.musicas) { Acervo.m(o.l) }; val tom = rememberTom(o.c)
    Pagina("", o.c, botoes = { Topo(l, o.t, "mx:" + o.k, o.t, o.s, o.c) }) {
        item { Column(Modifier.fillMaxWidth().padding(top = 4.dp, bottom = 22.dp), Arrangement.spacedBy(5.dp), Alignment.CenterHorizontally) { Capa(o.c, 240.dp, 10.dp, Modifier.padding(bottom = 15.dp).shadow(22.dp, RoundedCornerShape(10.dp)), true); Txt(o.t, 22, 700, meio = true); Txt(quanto(l), 15, cor = Color.White.copy(alpha = 0.75f)); Trio(l, o.t, tom.fundo, Modifier.padding(top = 14.dp)) } }
        linhas(l) { Tocador.toca(l, it, o.t) }
    }
}
@Composable fun PaginaLista(titulo: String, sub: String, l: List<Musica>, coracao: Boolean = false, ic: String = "") = Pagina(if (l.isEmpty()) titulo else "", l.firstOrNull()?.c ?: "", if (coracao) Tom(0.94f, 0.5f, 0.27f) else null) {
    if (l.isEmpty()) item { Vazio(if (coracao) "heart" else "music-notes-simple", if (coracao) tr("Songs you give a heart show up here", "As que você der um coração aparecem aqui") else tr("Nothing here yet", "Nada aqui ainda"), m = Modifier.padding(top = 80.dp)) } else {
        item { Column(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 22.dp), Arrangement.spacedBy(16.dp), Alignment.CenterHorizontally) {
            if (coracao || ic.isNotEmpty()) Box(Modifier.size(200.dp).then(if (coracao) Modifier.shadow(22.dp, RoundedCornerShape(12.dp)).background(degradeCoracao, RoundedCornerShape(12.dp)) else Modifier.background(chapa, RoundedCornerShape(12.dp))), Alignment.Center) { Ic(if (coracao) "heart-fill" else ic, 76.dp) }
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) { Txt(titulo, 22, 700, meio = true); Txt(listOf(quanto(l), if (coracao) "" else sub).filter { it.isNotEmpty() }.joinToString(" · "), 15, cor = Color.White.copy(alpha = 0.75f)) }; Trio(l, titulo, Color.Black)
        } }
        items(l.size, { "$it" + l[it].id }, { "linha" }) { i -> Column(Modifier.padding(horizontal = margem)) { if (i > 0) Traco(); Linha(l[i], gosto = !coracao) { Tocador.toca(l, i, titulo) } } }
    }
}
@Composable fun PaginaPlaylist(p: Playlist) {
    val a = Acervo; val l = remember(p, a.musicas) { a.m(p.l) }; var arruma by remember { mutableStateOf(false) }; val e = rememberLazyListState()
    // as que estão na playlist mas não na biblioteca de agora continuam nela: arrumar a lista não pode apagar elas
    val grava by rememberUpdatedState { n: List<Musica> -> val ja = l.map { it.id }.toSet(); a.arruma(p, n.map { it.id } + p.l.filter { it !in ja }) }; val lista by rememberUpdatedState(l)
    val m = remember { Arruma(e, { 1 }, { lista.size }) { de, pra -> grava(lista.toMutableList().also { it.add(pra, it.removeAt(de)) }) } }
    Pagina("", l.firstOrNull()?.c ?: "", estado = e, botoes = {
        if (arruma) BotaoIc("check", tr("Done", "Pronto"), 20.dp) { arruma = false } else BotaoIc("dots-three", tr("More", "Mais"), 22.dp) { Menus.abre(buildList {
            if (l.isNotEmpty()) add(ItemMenu("list", tr("Edit", "Arrumar")) { arruma = true }); add(ItemMenu("pencil-simple", tr("Rename", "Mudar o nome")) { Pergunta.escreve(tr("Rename", "Mudar o nome"), tr("Save", "Salvar"), p.n) { a.muda(p, it) } })
            if (l.isNotEmpty()) addAll(menuLista(l, p.n, "pl:" + p.id))
            val outras = a.playlists.filter { it.id != p.id && it.l.isNotEmpty() }.take(20); if (outras.isNotEmpty() && l.isNotEmpty()) add(ItemMenu("intersect", tr("Mix with another", "Misturar com outra"), sub = outras.map { o -> ItemMenu("playlist", o.n) { Tocador.junta(l, a.m(o.l), "${p.n} + ${o.n}") } }))
            add(ItemMenu.RISCO); add(ItemMenu("trash", tr("Delete playlist", "Apagar playlist"), true) { Pergunta.faz(tr("Delete ${p.n}?", "Apagar ${p.n}?"), tr("The songs stay in your library.", "As músicas continuam na biblioteca."), tr("Delete", "Apagar")) { Caminho.volta(); a.apaga(p) } })
        }, p.n, quanto(l), l.firstOrNull()?.c ?: "") }
    }) {
        item("alto") { Column(Modifier.fillMaxWidth().padding(top = 4.dp, bottom = 22.dp), Arrangement.spacedBy(16.dp), Alignment.CenterHorizontally) { Mosaico(l, 200.dp, 12.dp); Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) { Txt(p.n, 22, 700, linhas = 2, meio = true); if (l.isNotEmpty()) Txt(quanto(l), 15, cor = Color.White.copy(alpha = 0.75f)) }; if (l.isEmpty()) Txt(tr("Press and hold a song to add it here.", "Segure uma música pra pôr ela aqui."), 15, cor = t2) else Trio(l, p.n, Color.Black) } }
        if (!arruma) linhas(l, tira = { i -> grava(l.filterIndexed { j, _ -> j != i }) }) { Tocador.toca(l, it, p.n) }
        else items(l.size, { l[it].id + l.subList(0, it).count { y -> y.id == l[it].id } }) { i -> LinhaArruma(l[i], Modifier.padding(horizontal = margem).zIndex(if (m.quem == i) 1f else 0f).graphicsLayer { translationY = if (m.quem == i) m.anda else 0f }, Modifier.pegador(m, i)) { grava(l.filterIndexed { j, _ -> j != i }) } }
    }
}
/** Uma linha com o botão de tirar e o pegador de arrastar. */
@Composable private fun LinhaArruma(x: Musica, m: Modifier, pega: Modifier, tira: () -> Unit) = Row(m.fillMaxWidth().height(58.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { BotaoIc("minus-circle", tr("Remove", "Tirar"), 22.dp, 36.dp, Color(0xFFFF8E80), faz = tira); Capa(x.c, 44.dp, 6.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(x.t, 16, 500); Txt(x.a, 13.5, cor = t2) }; Box(pega.size(44.dp), Alignment.Center) { Ic("list", 20.dp, t2) } }

@Composable fun PaginaGenero(o: Grupo) {
    val a = Acervo; val l = remember(o, a.musicas) { a.m(o.l) }; val top = remember(l, a.vezes) { l.sortedByDescending { a.vezes[it.id] ?: 0 } }; val ar = remember(l) { l.groupBy { it.p }.entries.sortedByDescending { it.value.size }.take(16).mapNotNull { a.porArtista[it.key] } }; val al = remember(l) { albunsEm(o, 60) }
    Pagina(o.t, o.c, vao = 0.dp) {
        item { Dupla(Modifier.padding(horizontal = margem), l.isNotEmpty(), { Tocador.toca(top, 0, o.t) }) { Tocador.mistura(l, o.t) } }
        item { Cabeca(tr("Top songs", "Mais tocadas"), Modifier.padding(top = 24.dp, bottom = 8.dp)) }; item { Colunas(top, o.t) }
        if (ar.isNotEmpty()) { item { Cabeca(tr("Artists", "Artistas"), Modifier.padding(top = 28.dp, bottom = 14.dp)) }; item { Fita(16.dp) { items(ar, { it.n }) { x -> Cartao(x.c, x.n, "", 112.dp, true) { Caminho.vai("artista", x.n) } } } } }
        if (al.isNotEmpty()) { item { Cabeca(tr("Albums", "Álbuns"), Modifier.padding(top = 28.dp, bottom = 14.dp)) }; grade(al) }
    }
}
@Composable fun PaginaArtista(o: Artista) {
    val a = Acervo; val l = remember(o, a.musicas, a.vezes) { musicasDe(o) }; val al = remember(o, a.albuns) { a.albuns.filter { it.a == o.n }.sortedByDescending { it.y } }; val feat = remember(o) { if (o.so) emptyList() else a.m(o.pa) }; val tom = rememberTom(o.c)
    var foto by remember(o.n) { mutableStateOf<ImageBitmap?>(null) }; LaunchedEffect(o.n) { foto = Capas.foto(o.n)?.asImageBitmap() }; var tudo by rememberSaveable { mutableStateOf(false) }
    Pagina(o.n, o.c, sobre = true, botoes = { Topo(l, o.n, "ar:" + o.n, o.n, "", o.c) }) {
        item { Alto(o.c, false, foto) { Column(Modifier.padding(horizontal = 24.dp), Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally) { Txt(o.n, 28, 720, linhas = 2, meio = true)
            Row(horizontalArrangement = Arrangement.spacedBy(22.dp), verticalAlignment = Alignment.CenterVertically) { Redondo("broadcast", tr("Artist station", "Rádio do artista")) { Tocador.estacao(l, o.n) }; Box(Modifier.size(58.dp).toque(nome = tr("Play", "Tocar")) { Tocador.toca(l, 0, o.n) }.background(Color.White, CircleShape), Alignment.Center) { Ic("play-fill", 23.dp, tom.fundo, Modifier.offset(x = 1.5.dp)) }; Redondo("shuffle", tr("Shuffle", "Misturar")) { Tocador.mistura(l, o.n) } } } } }
        item { Cabeca(tr("Top songs", "Mais tocadas"), Modifier.padding(top = 30.dp, bottom = 6.dp)) }
        val n = if (tudo) l else l.take(5); linhas(n, sub = { x -> listOf(x.al, if (x.y > 0) "${x.y}" else "").filter { it.isNotEmpty() }.joinToString(" · ") }) { Tocador.toca(l, it, o.n) }
        if (l.size > 5 && !tudo) item { Box(Modifier.fillMaxWidth().toque(0.985f) { tudo = true }.padding(horizontal = margem, vertical = 12.dp)) { Txt(tr("See all ${l.size}", "Ver todas as ${l.size}"), 15, 550, Color.White.copy(alpha = 0.75f)) } }
        if (al.isNotEmpty()) { item { Cabeca(tr("Albums", "Álbuns"), Modifier.padding(top = 20.dp, bottom = 14.dp)) }; item { Fita { items(al, { it.k }) { CartaoAlbum(it) } } } }
        if (feat.isNotEmpty()) { item { Cabeca(tr("Appears on", "Participa em"), Modifier.padding(top = 26.dp, bottom = 8.dp)) }; item { Colunas(feat, o.n) } }
    }
}
@Composable fun PaginaVersoes(x: Musica) { val l = remember(x) { Acervo.versoes(x) }; Pagina(tr("Other versions", "Outras versões"), x.c) { item { Column(Modifier.padding(horizontal = margem).padding(bottom = 14.dp), Arrangement.spacedBy(3.dp)) { Txt(x.ti.ifEmpty { x.t }, 24, 700, linhas = 2); Txt(x.a, 16, cor = t2) } }; linhas(l, sub = { y -> listOf(y.al, if (y.y > 0) "${y.y}" else "", relogio(y.s)).filter { it.isNotEmpty() }.joinToString(" · ") }) { Tocador.toca(l, it, x.t) } } }
@Composable fun PaginaDescanso() { val l = Acervo.m(Habito.dormindo)
    Pagina(tr("Resting songs", "Músicas descansando")) {
        if (l.isEmpty()) item { Vazio("moon-stars", tr("No songs resting", "Nenhuma descansando"), tr("When you keep skipping a favorite, it leaves shuffle for a few weeks and shows up here.", "Quando você vive pulando uma favorita, ela sai do aleatório por umas semanas e aparece aqui."), Modifier.padding(top = 60.dp)) }
        else { item { Txt(tr("They stay out of shuffle and mixes until the day below. You can still play them.", "Elas ficam fora do aleatório e dos mixes até o dia que aparece embaixo. Dá pra tocar mesmo assim."), 14.5, cor = t2, linhas = 5, m = Modifier.padding(horizontal = margem).padding(bottom = 14.dp)) }
            items(l, { it.id }) { x -> Row(Modifier.padding(horizontal = margem).fillMaxWidth().height(60.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Capa(x.c, 48.dp, 6.dp); val d = java.time.Instant.ofEpochSecond(Habito.ate(x.id).toLong()).atZone(java.time.ZoneId.systemDefault()).format(java.time.format.DateTimeFormatter.ofPattern(if (Lingua.en) "MMMM d" else "d 'de' MMMM", if (Lingua.en) java.util.Locale.ENGLISH else java.util.Locale.forLanguageTag("pt-BR"))); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(x.t, 16, 500); Txt(tr("Back on $d", "Volta em $d"), 13.5, cor = t2) }; Pilula(tr("Wake", "Acordar")) { Habito.acorda(x.id) } } } }
    } }

/** Em que playlist pôr. */
@Composable fun PoeEmPlaylist(l: List<Musica>) { val fecha = { Caminho.poeEm = null }
    Folha(fecha) { TopoFolha(tr("Add to playlist", "Pôr numa playlist"), tr("Cancel", "Cancelar"), fecha)
        LazyColumn(Modifier.heightIn(max = 520.dp), contentPadding = PaddingValues(vertical = 8.dp)) {
            item { LinhaPl({ Box(Modifier.size(52.dp).background(chapa, RoundedCornerShape(8.dp)), Alignment.Center) { Ic("plus", 22.dp) } }, tr("New playlist", "Nova playlist"), seta = false) { fecha(); novaPlaylist(l, false) } }
            items(Acervo.playlists, { it.id }) { p -> val m = Acervo.m(p.l); LinhaPl({ Mosaico(m, 52.dp) }, p.n, nMusicas(p.l.size), seta = false) { Acervo.poe(l.map { it.id }, p); fecha() } }
        }
    } }

/** Quem fez a música, pelo MusicBrainz. Só pergunta quando a pessoa abre. */
@Composable fun Creditos(x: Musica) { var l by remember { mutableStateOf<List<Pair<String, List<String>>>?>(null) }; LaunchedEffect(x.id) { l = buscaCreditos(x) }
    Folha({ Caminho.creditos = null }) { Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(24.dp), Arrangement.spacedBy(22.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) { Capa(x.c, 68.dp); Column(verticalArrangement = Arrangement.spacedBy(3.dp)) { Txt(x.t, 18, 650, linhas = 2); Txt(x.a, 16, cor = t2) } }
        @Composable fun bloco(t: String, n: List<String>) = Column(verticalArrangement = Arrangement.spacedBy(4.dp)) { Txt(t, 13, 600, t2); n.forEach { Txt(it, 17, linhas = 2) } }
        bloco(tr("Performed by", "Quem canta e toca"), x.ps.ifEmpty { listOf(x.a) }); val v = l
        if (v == null) Girando(Modifier.fillMaxWidth()) else { v.forEach { bloco(it.first, it.second) }; if (v.isEmpty()) Txt(tr("I didn't find who wrote or produced this one.", "Não achei quem escreveu ou produziu essa."), 15, cor = t2, linhas = 2) }
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) { Txt(tr("Audio", "Som"), 13, 600, t2); if (x.at || x.bi > 0) Selo(x.at, x.bi, 13.dp) else Txt(x.f, 16); if (!x.at && x.bi > 0) Txt(x.f, 14, cor = t2) }
        Txt(tr("Credits: MusicBrainz", "Créditos: MusicBrainz"), 12, cor = t3)
    } } }
private suspend fun buscaCreditos(x: Musica): List<Pair<String, List<String>>> {
    if (Casa.demo) return emptyList(); val s = { t: String -> t.replace('\\', ' ').replace('"', ' ') }
    suspend fun pega(c: String): org.json.JSONObject? = Casa.bytes("https://musicbrainz.org/ws/2/$c&fmt=json")?.let { runCatching { org.json.JSONObject(String(it)) }.getOrNull() }
    val id = pega("recording?query=" + Casa.cod("recording:\"${s(x.t)}\" AND artist:\"${s(x.p)}\"") + "&limit=5")?.objetos("recordings")?.firstOrNull { it.optInt("score") >= 85 }?.texto("id") ?: return emptyList()
    delay(1100); val o = pega("recording/$id?inc=artist-rels+work-rels+work-level-rels") ?: return emptyList()
    val nomes = mapOf("composer" to tr("Composed by", "Composição"), "lyricist" to tr("Lyrics by", "Letra"), "writer" to tr("Written by", "Escrita por"), "producer" to tr("Produced by", "Produção"), "mix" to tr("Mixed by", "Mixagem"), "mastering" to tr("Mastered by", "Masterização"), "engineer" to tr("Engineered by", "Engenharia de som"), "arranger" to tr("Arranged by", "Arranjo"))
    val m = HashMap<String, LinkedHashSet<String>>(); fun le(l: List<org.json.JSONObject>) { for (e in l) { e.optJSONObject("work")?.let { le(it.objetos("relations")) }; val t = e.texto("type"); val n = e.optJSONObject("artist")?.texto("name") ?: ""; if (n.isNotEmpty() && t in nomes) m.getOrPut(t) { LinkedHashSet() }.add(n) } }
    le(o.objetos("relations")); return listOf("writer", "composer", "lyricist", "arranger", "producer", "engineer", "mix", "mastering").mapNotNull { k -> m[k]?.let { nomes[k]!! to it.toList() } }
}
@Composable fun Licencas() { val t = rememberConta(Unit, ini = "") { ctx.assets.open("Licencas.txt").bufferedReader().readText() }; val l = remember(t) { t.split("\n\n") }; Pagina(tr("Licenses", "Licenças")) { items(l.size) { Txt(l[it], 13, cor = t2, linhas = 9999, m = Modifier.padding(horizontal = margem).padding(bottom = 12.dp)) } } }
