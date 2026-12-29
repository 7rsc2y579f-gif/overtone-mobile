package app.overtone

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Shader
import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/** O que a capa diz: a cor do fundo da página, e se ela aguenta ocupar a tela inteira. */
data class Tom(val h: Float = 0.67f, val s: Float = 0.15f, val b: Float = 0.12f, val quadrada: Boolean = false) {
    /** A cor da página, a de cima (mais clara) e a de baixo, que é a da barra. */
    val fundo get() = cor(s, b)
    val alto get() = cor(s * 0.92f, min(0.46f, b * 1.5f))
    val baixo get() = cor(s, b * 0.52f)
    private fun cor(s: Float, b: Float) = Color.hsv(h.coerceIn(0f, 0.9999f) * 360f, s.coerceIn(0f, 1f), b.coerceIn(0f, 1f))
}

object Capas {
    /** A largura da tela: a capa da página cheia vem exatamente nesse tamanho. */
    val lado: Int by lazy { min(1440, ctx.resources.displayMetrics.let { min(it.widthPixels, it.heightPixels) }) }
    private val memoria = object : LruCache<String, Bitmap>((min(160L shl 20, Runtime.getRuntime().maxMemory() / 4)).toInt()) { override fun sizeOf(k: String, v: Bitmap) = v.allocationByteCount }
    private val tons = HashMap<String, Tom>()
    private val indo = HashMap<String, Deferred<Bitmap?>>()
    fun ja(c: String, q: Int): Bitmap? = memoria.get("$c/$q")
    fun arquivo(c: String, q: Int) = File(Pasta.capas, "${c.replace(':', '-').replace('/', '-')}-$q.jpg")

    /** Chamado sempre na linha da tela. */
    suspend fun pega(c: String, q: Int): Bitmap? {
        if (c.isEmpty()) return null; val k = "$c/$q"; memoria.get(k)?.let { return it }
        val t = indo[k] ?: vida.async { val i = runCatching { withContext(Dispatchers.IO) { traz(c, q) } }.getOrNull(); if (i != null) memoria.put(k, i); indo.remove(k); Espaco.confere(); i }.also { if (!it.isCompleted) indo[k] = it }
        return t.await()
    }
    private fun abre(b: ByteArray?): Bitmap? = b?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
    private fun abre(f: File): Bitmap? = if (f.length() > 0) BitmapFactory.decodeFile(f.path) else null
    private suspend fun traz(c: String, q: Int): Bitmap? {
        if (c.startsWith("demo:") || Casa.demo && !c.contains(':')) return Inventada.capa(c, q)
        if (c.startsWith("tel:")) return Locais.capa(c, q)
        if (c.startsWith("lv:")) return abre(File(Pasta.livros, "capas/${c.drop(3)}_${if (q <= 240) 240 else 720}.jpg"))
        if (c.startsWith("am:")) { if (q == lado || Amigos.porta.isEmpty()) return null; val (n, b) = Casa.manda(okhttp3.Request.Builder().url("${Amigos.porta}/c/${c.drop(3)}/$q").build()); return if (n == 200) abre(b) else null }
        val arq = arquivo(c, q); abre(arq)?.let { Espaco.usou(arq); return it }
        if (c.startsWith("dz:")) { val n = if (q == 720) 800 else q; val b = Casa.bytes("https://cdn-images.dzcdn.net/images/cover/${c.drop(3)}/${n}x$n-000000-85-0-0.jpg"); return abre(b)?.also { Pasta.grava(arq, b!!) } }
        if (c.startsWith("sv:")) {
            val i = abre(Casa.fora("/capas/" + Casa.cod(c.drop(3)))) ?: return null; val k = min(1f, q * 1.5f / max(1, i.height))
            val p = if (k < 1f) Bitmap.createScaledBitmap(i, max(1, (i.width * k).toInt()), max(1, (i.height * k).toInt()), true) else i
            Pasta.grava(arq, ByteArrayOutputStream().also { p.compress(Bitmap.CompressFormat.JPEG, 88, it) }.toByteArray()); return p
        }
        if (c.startsWith("lvs:")) { val b = Casa.pede("/livros/capa?id=" + Casa.cod(c.drop(4))); return abre(b)?.also { Pasta.grava(arq, b) } }
        if (!Casa.servidor) return null
        if (q == lado) return grande(c, arq)
        val b = Casa.pede("/capa/$c/$q"); return abre(b)?.also { Pasta.grava(arq, b) }
    }
    /** A capa na largura da tela: do servidor, se a de lá for grande o bastante; senão, a mesma na Apple ou na Deezer. */
    private suspend fun grande(c: String, arq: File): Bitmap? {
        val nao = File(arq.path + ".nao")
        runCatching { Casa.pede("/capa/$c/$lado") }.getOrNull()?.let { b -> abre(b)?.let { if (it.width >= lado - 1) { Pasta.grava(arq, b); return it } } }
        if (System.currentTimeMillis() - nao.lastModified() < 30 * 86400_000L || !Rede.tem) return null
        val x = withContext(Dispatchers.Main) { Acervo.comCapa(c) } ?: return null; val aqui = withContext(Dispatchers.Main) { pega(c, 240) } ?: return null
        val b = Alta.capa(aqui, x); val i = abre(b); if (i == null) { if (Rede.tem) runCatching { nao.writeBytes(ByteArray(0)); nao.setLastModified(System.currentTimeMillis()) }; return null }
        Pasta.grava(arq, b!!); return i
    }
    /** A foto do artista, pelo endereço que o servidor achou. Sem servidor, pela Deezer. */
    suspend fun foto(nome: String): Bitmap? {
        if (Casa.demo || nome.isEmpty()) return null; val k = "foto/$nome"; memoria.get(k)?.let { return it }
        val i = withContext(Dispatchers.IO) { runCatching {
            val arq = File(Pasta.capas, "foto-${Integer.toHexString(nome.hashCode())}.jpg"); abre(arq)?.let { Espaco.usou(arq); return@runCatching it }
            val u = if (Casa.servidor) Casa.json("/foto?a=" + Casa.cod(nome), espera = 30).texto("u")
            else Casa.bytes("https://api.deezer.com/search/artist?limit=3&q=" + Casa.cod(nome))?.let { b -> JSONObject(String(b)).objetos("data").firstOrNull { it.texto("name").equals(nome, true) }?.texto("picture_big") }?.takeIf { !it.contains("/artist//") } ?: ""
            val b = Casa.bytes(u) ?: return@runCatching null; abre(b)?.also { Pasta.grava(arq, b) }
        }.getOrNull() }
        if (i != null) memoria.put(k, i); return i
    }
    suspend fun tom(c: String): Tom { tons[c]?.let { return it }; val i = pega(c, 240) ?: return Tom(); val t = withContext(Dispatchers.Default) { olha(i) }; tons[c] = t; return t }
    fun tomJa(c: String) = tons[c] ?: Tom()
    fun limpa() { memoria.evictAll(); Pasta.capas.listFiles()?.forEach { it.delete() } }

    fun olha(i: Bitmap): Tom {
        val n = 32; val m = Bitmap.createBitmap(n, n, Bitmap.Config.ARGB_8888)
        // (em dois passos, pra cada ponto ser a média do pedaço dele)
        val e = Bitmap.createScaledBitmap(i, 96, 96, true); Canvas(m).drawBitmap(e, null, Rect(0, 0, n, n), Paint(Paint.FILTER_BITMAP_FLAG)); val p = IntArray(n * n); m.getPixels(p, 0, n, 0, 0, n, n)
        val peso = DoubleArray(12); val sh = DoubleArray(12); val ss = DoubleArray(12); val sb = DoubleArray(12); val v = FloatArray(3)
        for (c in p) { android.graphics.Color.colorToHSV(c, v); val h = v[0] / 360.0; val w = 0.03 + v[1] * v[2]; val k = min(11, (h * 12).toInt()); peso[k] += w; sh[k] += h * w; ss[k] += v[1] * w; sb[k] += v[2] * w }
        val k = peso.indices.maxBy { peso[it] }; val w = max(peso[k], 0.0001)
        // a borda: lisa ou muito clara, a capa fica melhor inteira, num quadrado
        val luz = { x: Int, y: Int -> val c = p[y * n + x]; (0.3 * (c shr 16 and 255) + 0.59 * (c shr 8 and 255) + 0.11 * (c and 255)) / 255 }
        val borda = (0 until n).flatMap { listOf(luz(it, 0), luz(it, n - 1), luz(0, it), luz(n - 1, it)) }; val med = borda.average(); val dv = sqrt(borda.sumOf { (it - med) * (it - med) } / borda.size)
        return Tom((sh[k] / w).toFloat(), min(0.72, ss[k] / w * 0.95).toFloat(), (sb[k] / w * 0.42).coerceIn(0.15, 0.3).toFloat(), dv < 0.05 || med > 0.8)
    }
}

/** Só aceita uma imagem de fora se for a mesma que já está aqui. */
object Alta {
    /** O nome sem o que vem entre parênteses ou colchetes. */
    fun limpa(s: String): String { var n = 0; val r = StringBuilder(); for (c in s) { if (c == '(' || c == '[') n++ else if (c == ')' || c == ']') n = max(0, n - 1) else if (n == 0) r.append(c) }; return r.toString().trim().ifEmpty { s } }
    /** A imagem resumida em 16 por 16, pelo quadrado do meio. */
    private fun mini(i: Bitmap): IntArray? {
        val q = min(i.width, i.height); if (q < 32) return null
        var m = Bitmap.createBitmap(i, (i.width - q) / 2, (i.height - q) / 2, q, q); for (t in listOf(128, 64, 32, 16)) m = Bitmap.createScaledBitmap(m, t, t, true)
        return IntArray(256).also { m.getPixels(it, 0, 16, 0, 0, 16, 16) }
    }
    private fun dif(a: IntArray, b: IntArray): Double { var s = 0L; for (k in a.indices) for (d in intArrayOf(16, 8, 0)) s += abs((a[k] shr d and 255) - (b[k] shr d and 255)); return s / (a.size * 3.0) }
    /** Procura a mesma capa na Apple e na Deezer, já no tamanho pedido. */
    suspend fun capa(aqui: Bitmap, x: Musica): ByteArray? {
        val re = mini(aqui) ?: return null; val q = Casa.cod("${x.p} ${limpa(x.ti.ifEmpty { x.t })}"); val l = Capas.lado
        suspend fun lista(u: String, k: String) = Casa.bytes(u)?.let { runCatching { JSONObject(String(it)).objetos(k) }.getOrNull() } ?: emptyList()
        suspend fun tenta(us: List<String>, de: String, pra: String, gr: String): ByteArray? {
            for (u in us.distinct()) { if (!u.contains(de)) continue
                val m = Casa.bytes(u.replace(de, pra))?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }?.let(::mini) ?: continue; if (dif(re, m) > 6) continue
                val g = Casa.bytes(u.replace(de, gr)) ?: continue; val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }; BitmapFactory.decodeByteArray(g, 0, g.size, o); if (min(o.outWidth, o.outHeight) > 720) return g }
            return null
        }
        tenta(lista("https://itunes.apple.com/search?term=$q&entity=song&limit=8&country=us", "results").map { it.texto("artworkUrl100") }, "100x100bb", "200x200bb", "${l}x${l}bb")?.let { return it }
        return tenta(lista("https://api.deezer.com/search?q=$q&limit=8", "data").mapNotNull { it.optJSONObject("album")?.texto("cover_medium") }, "250x250-000000-80", "250x250-000000-80", "${l}x$l-000000-90")
    }
}

/** De que tamanhos uma capa precisa, do que chega primeiro pro que a tela merece. */
fun passos(d: Dp) = if (d > 240.dp) listOf(240, 720, Capas.lado) else if (d > 80.dp) listOf(240, 720) else listOf(240)

/** A imagem de uma capa, melhorando conforme chega. */
@Composable fun rememberCapa(c: String, q: List<Int>): ImageBitmap? {
    var v by remember(c, q) { mutableStateOf(q.reversed().firstNotNullOfOrNull { Capas.ja(c, it) }?.asImageBitmap()) }
    LaunchedEffect(c, q) { for (n in q) Capas.pega(c, n)?.let { v = it.asImageBitmap() } }
    return v
}
/** Uma capa quadrada. Enquanto não chega, fica o desenho da nota. */
@Composable fun Capa(c: String, lado: Dp? = null, raio: Dp = 8.dp, m: Modifier = Modifier, grande: Boolean = false, nada: String = "music-notes-simple") {
    val i = rememberCapa(c, passos(lado ?: if (grande) 200.dp else 100.dp)); val f = RoundedCornerShape(raio)
    Box(m.then(if (lado != null) Modifier.size(lado) else Modifier.aspectRatio(1f)).clip(f).background(Color.White.copy(alpha = 0.07f)).border(0.5.dp, Color.White.copy(alpha = 0.08f), f), Alignment.Center) {
        if (i != null) Image(i, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) else Ic(nada, (lado ?: 60.dp) * 0.3f, t3)
    }
}

/** Capas inventadas, só pra ver o app sem servidor. */
object Inventada {
    fun capa(c: String, q: Int): Bitmap {
        var n = c.toByteArray().fold(1469598103934665603L) { a, b -> (a xor (b.toLong() and 255)) * 1099511628211L }; fun r(): Float { n = n * 6364136223846793005L + 1442695040888963407L; return (n ushr 40).toFloat() / (1 shl 24) }
        val i = Bitmap.createBitmap(q, q, Bitmap.Config.ARGB_8888); val g = Canvas(i); val h = r(); val cor = { d: Float, s: Float, b: Float, a: Int -> android.graphics.Color.HSVToColor(a, floatArrayOf((h + d) % 1f * 360, s, b)) }; val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.shader = LinearGradient(0f, 0f, q * r(), q.toFloat(), cor(0f, 0.7f, 0.85f, 255), cor(0.12f, 0.8f, 0.28f, 255), Shader.TileMode.CLAMP); g.drawRect(0f, 0f, q.toFloat(), q.toFloat(), p); p.shader = null
        repeat(4) { val t = q * (0.2f + r() * 0.6f); p.color = cor(r() * 0.3f, 0.6f, 0.95f, 89); val x = r() * q; val y = r() * q; if (java.lang.Long.remainderUnsigned(n, 3) == 0L) g.drawRect(x - t / 2, y - t / 2, x + t / 2, y + t / 2, p) else g.drawCircle(x, y, t / 2, p) }
        return i
    }
}
