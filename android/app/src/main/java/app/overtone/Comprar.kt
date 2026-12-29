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

/** Uma música que a pessoa ainda não tem: ouvir um trecho e guardar. */
@Composable fun LinhaZ(x: ItemZ, apagada: Boolean = false, menu: (() -> Unit)? = null) {
    val q = Quero; val toca = q.ouvindo == x.id; val tem = q.tem(x)
    Row(Modifier.fillMaxWidth().height(66.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Row(Modifier.weight(1f).toque(0.985f, segura = menu) { q.ouve(x) }.alpha(if (apagada) 0.55f else 1f), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Capa(x.capa, 52.dp, 7.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(x.t, 16, 550); Txt(x.a, 13.5, cor = Color.White.copy(alpha = 0.62f)) } }
        if (menu != null) BotaoIc("dots-three", tr("More", "Mais"), 22.dp, 40.dp, t2, faz = menu) else BotaoIc(if (tem) "check" else "plus", if (tem) tr("Saved", "Guardada") else tr("Save to buy later", "Guardar pra comprar"), 20.dp, 40.dp, if (tem) t2 else Color.White) { if (!tem) q.guarda(x) }
        Box(Modifier.size(34.dp).toque(nome = if (toca) tr("Stop", "Parar") else tr("Listen to a preview", "Ouvir um trecho")) { q.ouve(x) }.background(Color.White.copy(alpha = if (toca) 0.32f else 0.15f), CircleShape), Alignment.Center) { Ic(if (toca) "pause-fill" else "play-fill", 14.dp) }
    }
}
@Composable fun ComprarDepois() {
    val q = Quero; val aqui = rememberCoroutineScope(); var temLink by remember { mutableStateOf(false) }; var lendo by remember { mutableStateOf(false) }; val cola = remember { ctx.getSystemService(android.content.ClipboardManager::class.java) }
    LaunchedEffect(Unit) { delay(400); temLink = runCatching { cola.primaryClipDescription?.let { it.hasMimeType("text/*") && (android.os.Build.VERSION.SDK_INT < 31 || it.getConfidenceScore(android.view.textclassifier.TextClassifier.TYPE_URL) > 0.5f) } }.getOrNull() == true; q.abre() }; DisposableEffect(Unit) { onDispose { q.cala() } }
    val menu = { x: ItemZ -> Menus.abre(buildList { add(ItemMenu("heart", if (x.id in q.fortes) tr("Some other day", "Outro dia") else tr("Want it badly", "Quero muito")) { q.forte(x) }); x.link.takeIf { it.isNotEmpty() }?.let { l -> add(ItemMenu("arrow-square-out", tr("Open in Apple Music", "Abrir na Apple Music")) { abreLink(l) }) }; add(ItemMenu("check", tr("I bought it", "Já comprei")) { q.feita(x) }); add(ItemMenu.RISCO); add(ItemMenu("trash", tr("Remove", "Tirar da lista"), true) { q.tira(x) }) }, x.t, x.a, x.capa) }
    Pagina(tr("Buy later", "Comprar depois"), puxa = { q.abre() }) {
        if (temLink) item { Row(Modifier.padding(horizontal = margem).padding(bottom = 14.dp).fillMaxWidth().background(Color.White.copy(alpha = 0.14f), RoundedCornerShape(16.dp)).padding(14.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) { Ic("link-simple", 22.dp); Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(tr("Save the copied link?", "Guardar o link copiado?"), 16, 600); Txt(tr("A link you copied a moment ago", "Um link que você copiou agora há pouco"), 13, cor = Color.White.copy(alpha = 0.65f), linhas = 2) }
            if (lendo) Girando() else Pilula(tr("Save", "Guardar"), true) { aqui.launch { lendo = true; val x = runCatching { cola.primaryClip?.getItemAt(0)?.coerceToText(ctx)?.toString()?.let { q.doLink(it) } }.getOrNull(); lendo = false; temLink = false; if (x == null) Recado.diz(tr("That isn't a song link I know.", "Esse não é um link de música que eu conheça.")) else q.guarda(x) } } } }
        val l = q.l.filter { !it.tem && !it.feita }; val feitas = q.l.filter { it.tem || it.feita }; val (f, r) = l.partition { it.id in q.fortes }
        if (!q.pronta) item { Girando(Modifier.fillMaxWidth().padding(top = 120.dp)) } else if (q.l.isEmpty()) item { Vazio("shopping-bag", if (q.erro.isEmpty()) tr("Nothing to buy", "Nada pra comprar") else tr("I couldn't open the list", "Não consegui abrir a lista"), q.erro.ifEmpty { tr("Copy a song link in Apple Music or Deezer and come back here.", "Copie o link de uma música na Apple Music ou na Deezer e volte aqui.") }, Modifier.padding(top = 60.dp)) }
        for ((t, g) in listOf(tr("Want it badly", "Quero muito") to f, (if (f.isEmpty()) "" else tr("Some other day", "Outro dia")) to r, tr("Already bought", "Já compradas") to feitas)) if (g.isNotEmpty()) { if (t.isNotEmpty()) item(t) { Cabeca(t, Modifier.padding(top = 10.dp, bottom = 6.dp)) }; items(g, { it.id }) { x -> Box(Modifier.padding(horizontal = margem)) { LinhaZ(x, g === feitas) { menu(x) } } } }
    }
}
fun abreLink(l: String) { runCatching { ctx.startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, android.net.Uri.parse(l)).addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK)) } }
