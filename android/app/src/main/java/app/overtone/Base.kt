package app.overtone

import android.content.Context
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.util.Locale

/** O que o app inteiro alcança: o contexto e as escolhas guardadas. */
lateinit var ctx: Context
val guardado: SharedPreferences by lazy { ctx.getSharedPreferences("overtone", Context.MODE_PRIVATE) }
private val mao = Handler(Looper.getMainLooper())
fun naTela(f: () -> Unit) { if (Looper.myLooper() == Looper.getMainLooper()) f() else mao.post(f) }

/** O app fala inglês ou português. Sem escolha, segue o celular. */
object Lingua {
    private var e by mutableStateOf<String?>(null)
    var escolha: String
        get() = e ?: (guardado.getString("lingua", "") ?: "").also { e = it }
        set(v) { e = v; guardado.edit().putString("lingua", v).apply() }
    val en: Boolean get() = when (escolha) { "en" -> true; "pt" -> false; else -> Locale.getDefault().language != "pt" }
}
fun tr(en: String, pt: String) = if (Lingua.en) en else pt

/** A Geist é uma fonte só, com o peso variando de 100 a 900. */
private val pesos = HashMap<Int, FontFamily>()
fun geist(p: Int): FontFamily = synchronized(pesos) { pesos.getOrPut(p) { FontFamily(Font(R.font.geist, FontWeight(p), variationSettings = FontVariation.Settings(FontVariation.weight(p)))) } }
fun estilo(tam: Number, peso: Int = 400, cor: Color = Color.White) = TextStyle(color = cor, fontSize = tam.toFloat().sp, fontFamily = geist(peso), fontWeight = FontWeight(peso))

val t2 = Color.White.copy(alpha = 0.58f)
val t3 = Color.White.copy(alpha = 0.36f)
val risco = Color.White.copy(alpha = 0.12f)
val chapa = Color.White.copy(alpha = 0.1f)
val coracao = Color(0xFF8A3B56)
val degradeCoracao = Brush.linearGradient(listOf(Color(0xFFC2466F), Color(0xFF6B2342)))
fun hex(s: String) = Color(0xFF000000 or (s.trimStart('#').toLongOrNull(16) ?: 0x888888))
/** A margem dos dois lados, a mesma em toda tela. */
val margem = 20.dp

@Composable fun Txt(t: String, tam: Number, peso: Int = 400, cor: Color = Color.White, m: Modifier = Modifier, linhas: Int = 1, meio: Boolean = false, aperta: Float = 0f, alto: TextUnit = TextUnit.Unspecified) =
    Text(t, m, style = estilo(tam, peso, cor).copy(letterSpacing = aperta.sp, lineHeight = alto), maxLines = linhas, overflow = TextOverflow.Ellipsis, textAlign = if (meio) TextAlign.Center else null)

/** Um ícone Phosphor. */
@Composable fun Ic(nome: String, tam: Dp = 22.dp, cor: Color = Color.White, m: Modifier = Modifier) { ICONES[nome]?.let { Icon(painterResource(it), null, m.size(tam), cor) } }

/** Encolhe um pouco enquanto o dedo está em cima. */
fun Modifier.toque(escala: Float = 0.92f, nome: String? = null, segura: (() -> Unit)? = null, vale: Boolean = true, faz: () -> Unit): Modifier = composed {
    val i = remember { MutableInteractionSource() }
    val p by i.collectIsPressedAsState()
    val e by animateFloatAsState(if (p) escala else 1f, spring(stiffness = 600f), label = "toque")
    val o by animateFloatAsState(if (p) 0.7f else 1f, spring(stiffness = 600f), label = "toque")
    val b = graphicsLayer { scaleX = e; scaleY = e; alpha = o }.then(if (nome != null) Modifier.semantics { contentDescription = nome } else Modifier)
    if (segura == null) b.clickable(i, null, enabled = vale, role = Role.Button, onClick = faz) else b.combinedClickable(i, null, enabled = vale, role = Role.Button, onLongClick = segura, onClick = faz)
}

/** Um botão só de ícone, com área de toque confortável e nome pra quem usa o TalkBack. */
@Composable fun BotaoIc(ic: String, nome: String, tam: Dp = 22.dp, area: Dp = 44.dp, cor: Color = Color.White, vale: Boolean = true, faz: () -> Unit) =
    Box(Modifier.size(area).toque(nome = nome, vale = vale, faz = faz), Alignment.Center) { Ic(ic, tam, if (vale) cor else cor.copy(alpha = cor.alpha * 0.35f)) }

@Composable private fun Desenho(nome: String, alto: Dp, largo: Float, cor: Color) { ICONES[nome]?.let { Icon(painterResource(it), null, Modifier.size(alto * largo, alto), cor) } }

/** "Dolby Atmos" e "Lossless", do jeito que cada um aparece. */
@Composable fun Selo(atmos: Boolean, bits: Int, alto: Dp = 11.dp, fundo: Boolean = true, cor: Color = Color.White) {
    if (atmos) Box(Modifier.semantics { contentDescription = "Dolby Atmos" }) { Desenho("selo-atmos", alto, 1182f / 184f, cor) }
    else if (bits > 0) Row(
        Modifier.semantics { contentDescription = "Lossless" }.then(if (fundo) Modifier.background(Color.White.copy(alpha = 0.12f), RoundedCornerShape(5.dp)).padding(horizontal = 8.dp, vertical = 4.dp) else Modifier),
        Arrangement.spacedBy(alto * 0.45f), Alignment.CenterVertically
    ) { Desenho("selo-ondas", alto * 0.95f, 298f / 165f, cor); Desenho("selo-lossless", alto * 0.86f, 706f / 145f, cor) }
}

fun relogio(s: Double): String {
    val t = if (s.isFinite()) maxOf(0, s.toInt()) else 0; val h = t / 3600; val m = t / 60 % 60; val g = "%02d".format(t % 60)
    return if (h > 0) "$h:${"%02d".format(m)}:$g" else "$m:$g"
}
fun quanto(n: Int, seg: Double): String {
    val m = maxOf(1, (seg / 60).toInt())
    val t = if (m < 60) "$m min" else tr("${m / 60} hr ${m % 60} min", "${m / 60} h ${m % 60} min")
    return (if (n == 1) tr("1 song", "1 música") else tr("$n songs", "$n músicas")) + ", " + t
}
fun quanto(l: List<Musica>) = quanto(l.size, l.sumOf { it.s })
private val ordenador = java.text.Collator.getInstance()
/** A ordem de quem lê: sem ligar pra maiúscula nem acento. */
fun <T> List<T>.porNome(f: (T) -> String): List<T> = map { ordenador.getCollationKey(f(it)) to it }.sortedWith { a, b -> a.first.compareTo(b.first) }.map { it.second }
/** O texto só com o que importa pra achar. */
fun liso(t: String) = java.text.Normalizer.normalize(t, java.text.Normalizer.Form.NFD).replace(Regex("\\p{M}+"), "").lowercase()

/** Um recado curto que some sozinho. */
object Recado {
    var texto by mutableStateOf(""); private set
    var botao by mutableStateOf(""); private set
    private var faz: (() -> Unit)? = null
    private val some = Runnable { texto = ""; faz = null }
    fun diz(t: String, b: String = "", f: (() -> Unit)? = null) = naTela { botao = b; faz = f; texto = t; mao.removeCallbacks(some); mao.postDelayed(some, if (f == null) 2600L else 8000L) }
    fun toca() { val f = faz; mao.removeCallbacks(some); some.run(); f?.invoke() }
}
@Composable fun MostraRecado(m: Modifier = Modifier) {
    val t = Recado.texto; var ultimo by remember { mutableStateOf("" to "") }
    if (t.isNotEmpty()) ultimo = t to Recado.botao
    AnimatedVisibility(t.isNotEmpty(), m, enter = slideInVertically { -it } + fadeIn(), exit = slideOutVertically { -it } + fadeOut()) {
        val (x, b) = ultimo
        Row(Modifier.padding(horizontal = 30.dp).background(Color(0xF2303038), RoundedCornerShape(22.dp)).padding(horizontal = 18.dp, vertical = if (b.isEmpty()) 11.dp else 7.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            Txt(x, 14, 500, linhas = 4, meio = b.isEmpty(), m = Modifier.weight(1f, false))
            if (b.isNotEmpty()) Box(Modifier.heightIn(min = 30.dp).toque { Recado.toca() }, Alignment.Center) { Txt(b, 14, 700) }
        }
    }
}
