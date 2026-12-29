package app.overtone

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/** Uma faixa do equalizador, com as mesmas contas do PC. */
class Banda(val tipo: Tipo, val f: Double, val q: Double, val g: Double) {
    enum class Tipo { GRAVE, PICO, AGUDO }
    /** b0, b1, b2, a1, a2, já divididos por a0. */
    fun conta(fs: Double): DoubleArray {
        val a = 10.0.pow(g / 40); val w = 2 * PI * min(f, fs * 0.45) / fs; val c = cos(w); val al = sin(w) / (2 * q); val r = 2 * sqrt(a) * al; val x = a + 1; val y = a - 1
        val (n, d) = when (tipo) {
            Tipo.PICO -> doubleArrayOf(1 + al * a, -2 * c, 1 - al * a) to doubleArrayOf(1 + al / a, -2 * c, 1 - al / a)
            Tipo.GRAVE -> doubleArrayOf(a * (x - y * c + r), 2 * a * (y - x * c), a * (x - y * c - r)) to doubleArrayOf(x + y * c + r, -2 * (y + x * c), x + y * c - r)
            Tipo.AGUDO -> doubleArrayOf(a * (x + y * c + r), -2 * a * (y + x * c), a * (x + y * c - r)) to doubleArrayOf(x - y * c + r, 2 * (y - x * c), x - y * c - r)
        }
        return doubleArrayOf(n[0] / d[0], n[1] / d[0], n[2] / d[0], d[1] / d[0], d[2] / d[0])
    }
    fun resp(hz: Double): Double {
        val k = conta(48000.0); val w = 2 * PI * hz / 48000; val nr = k[0] + k[1] * cos(w) + k[2] * cos(2 * w); val ni = k[1] * sin(w) + k[2] * sin(2 * w); val dr = 1 + k[3] * cos(w) + k[4] * cos(2 * w); val di = k[3] * sin(w) + k[4] * sin(2 * w)
        return 10 * log10((nr * nr + ni * ni) / (dr * dr + di * di))
    }
}

/** O equalizador deste celular. Desligado, o som nem passa por aqui. */
object Equaliza {
    val prontos get() = listOf(tr("Flat", "Reto") to listOf(0, 0, 0, 0, 0), tr("More bass", "Mais grave") to listOf(6, 3, 0, 0, 1), tr("More treble", "Mais agudo") to listOf(0, 0, 0, 3, 5), tr("Vocals up front", "Voz na frente") to listOf(-2, 0, 4, 3, 0), "Rock" to listOf(4, 2, -1, 2, 4), "Pop" to listOf(-1, 2, 3, 2, -1), tr("Electronic", "Eletrônica") to listOf(5, 1, -1, 1, 4), tr("Acoustic", "Acústico") to listOf(1, 2, 1, 2, 2), tr("Soft", "Suave") to listOf(2, 1, 0, -1, -3), tr("Low volume", "Volume baixo") to listOf(6, 2, 0, 1, 4)).map { (n, l) -> n to l.map { it.toDouble() } }
    val hz = listOf("60", "230", "910", "3.6k", "12k")
    private var l by mutableStateOf<Boolean?>(null); private var v by mutableStateOf<List<Double>?>(null)
    var liga: Boolean get() = l ?: guardado.getBoolean("eq", false).also { l = it }
        set(x) { if (x == liga) return; l = x; guardado.edit().putBoolean("eq", x).apply(); passa(); Tocador.trocaEq() }
    var g: List<Double> get() = v ?: ((guardado.getString("eqG", "") ?: "").split(';').mapNotNull { it.toDoubleOrNull() }.takeIf { it.size == 5 } ?: List(5) { 0.0 }).also { v = it }
        set(x) { v = x; guardado.edit().putString("eqG", x.joinToString(";")).apply(); passa() }
    fun bandas(g: List<Double>) = listOf(Banda(Banda.Tipo.GRAVE, 60.0, 0.7, g[0]), Banda(Banda.Tipo.PICO, 230.0, 0.9, g[1]), Banda(Banda.Tipo.PICO, 910.0, 0.9, g[2]), Banda(Banda.Tipo.PICO, 3600.0, 0.9, g[3]), Banda(Banda.Tipo.AGUDO, 12000.0, 0.7, g[4]))
    fun soma(l: List<Banda>, hz: Double) = l.sumOf { it.resp(hz) }
    /** O quanto baixa tudo antes, pra que o que subiu não estoure. */
    private fun folga(l: List<Banda>) = max(0.0, (0..60).maxOf { soma(l, 20 * 1000.0.pow(it / 60.0)) })
    class Quer(val l: List<Banda>, val folga: Double)
    @Volatile var quer = Quer(emptyList(), 1.0); private set
    fun passa() { val b = if (liga) bandas(g) else emptyList(); quer = Quer(b, if (b.isEmpty()) 1.0 else 10.0.pow(-folga(b) / 20)) }
}

/** O que roda na linha do som. Só ele mexe no próprio estado. */
class FiltroEq : BaseAudioProcessor() {
    private var viu: Equaliza.Quer? = null
    private var k = emptyList<DoubleArray>()
    private var z = DoubleArray(0)
    private var folga = 1.0
    override fun onConfigure(f: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat { if (f.encoding != C.ENCODING_PCM_16BIT) throw AudioProcessor.UnhandledAudioFormatException(f); return f }
    override fun onFlush() { viu = null; z = DoubleArray(max(1, inputAudioFormat.channelCount) * 10) }
    override fun queueInput(e: ByteBuffer) {
        val tam = e.remaining(); if (tam == 0) return; val s = replaceOutputBuffer(tam); e.order(ByteOrder.nativeOrder())
        val q = Equaliza.quer; if (q !== viu) { if (viu == null) folga = q.folga; viu = q; k = q.l.map { it.conta(inputAudioFormat.sampleRate.toDouble()) } }
        val canais = inputAudioFormat.channelCount; val n = tam / 2 / canais; val passo = (q.folga - folga) / max(1, n)
        for (i in 0 until n) { folga += passo; for (c in 0 until canais) {
            var x = e.short / 32768.0 * folga
            for (m in k.indices) { val a = k[m]; val o = (c * 5 + m) * 2; val y = a[0] * x + z[o]; z[o] = a[1] * x - a[3] * y + z[o + 1]; z[o + 1] = a[2] * x - a[4] * y; x = y }
            s.putShort((x * 32768).coerceIn(-32768.0, 32767.0).toInt().toShort())
        } }
        folga = q.folga; e.position(e.limit()); s.flip()
    }
}
