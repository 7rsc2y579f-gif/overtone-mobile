package app.overtone

import org.json.JSONArray
import org.json.JSONObject

class Musica(val id: String, val t: String, val ti: String, val a: String, val p: String, val ps: List<String>, val al: String, val n: Int, val s: Double, val c: String, val g: String, val y: Int, val d: Double, val f: String, val at: Boolean, val bi: Int, val gan: Double, val k: String) {
    override fun equals(other: Any?) = other is Musica && other.id == id
    override fun hashCode() = id.hashCode()
    companion object {
        /** Uma música que saiu da pasta, mas ainda está numa fila. */
        fun sumida(id: String) = Musica(id, "", "", "", "", emptyList(), "", 0, 0.0, "", "", 0, 0.0, "", false, 0, 0.0, "")
        fun le(o: JSONObject) = Musica(o.texto("id"), o.texto("t"), o.texto("ti"), o.texto("a"), o.texto("p"), o.textos("ps"), o.texto("al"), o.optInt("n"), o.numero("s"), o.texto("c"), o.texto("g"), o.optInt("y"), o.numero("d"), o.texto("f"), o.optBoolean("at"), o.optInt("bi"), o.numero("gan"), o.texto("k"))
    }
}
data class Album(val k: String, val t: String, val a: String, val y: Int, val c: String, val d: Double, val l: List<String>)
data class Artista(val n: String, val c: String, val l: List<String>, val pa: List<String>, val so: Boolean)
data class Grupo(val k: String, val t: String, val s: String, val cor: List<String>, val c: String, val l: List<String>, val tipo: String) {
    companion object { fun le(o: JSONObject) = Grupo(o.texto("k"), o.texto("t"), o.texto("s"), o.textos("cor"), o.texto("c"), o.textos("l"), o.texto("tipo")) }
}
data class Playlist(val id: String, val n: String, val l: List<String>) {
    fun json(): JSONObject = JSONObject().put("id", id).put("n", n).put("l", JSONArray(l))
    companion object { fun le(o: JSONObject) = Playlist(o.texto("id"), o.texto("n"), o.textos("l")) }
}
data class Achado(val l: List<String>, val ar: List<String>, val al: List<String>)
/** Uma frase entendida: as músicas escolhidas e cada pedido, com o que não deu pra entender. */
data class Pedidos(val l: List<String>, val p: List<Um>) { data class Um(val txt: String, val n: String, val tem: Int, val nao: String) }

class Verso(val em: Double, val t: String, val palavras: List<Pair<Double, String>>, val pronuncia: String = "")
class Letra(val versos: List<Verso>) {
    val temTempo = versos.any { it.em > 0 }
    val pronuncia = versos.any { it.pronuncia.isNotEmpty() }
    companion object {
        fun le(l: JSONArray?): Letra = Letra((0 until (l?.length() ?: 0)).mapNotNull { i ->
            val x = l!!.optJSONArray(i) ?: return@mapNotNull null; val t = if (x.isNull(1)) "" else x.optString(1)
            Verso(x.optDouble(0, -1.0), t, x.optJSONArray(2)?.listas()?.filter { it.length() > 1 }?.map { it.optDouble(0, 0.0) to it.optString(1) } ?: emptyList(), Pronuncia.le(t))
        })
        private val marca = Regex("\\[(\\d+):(\\d+(?:[.:]\\d+)?)]")
        /** O formato .lrc: "[01:23.45] a linha". */
        fun lrc(s: String): Letra {
            val v = s.lines().flatMap { x -> val m = marca.findAll(x).toList(); val t = x.replace(marca, "").trim(); m.map { Verso(it.groupValues[1].toDouble() * 60 + it.groupValues[2].replace(':', '.').toDouble(), t, emptyList(), Pronuncia.le(t)) } }.sortedBy { it.em }
            return Letra(v.ifEmpty { s.lines().map { Verso(-1.0, it.trim(), emptyList(), Pronuncia.le(it)) } })
        }
    }
}
/** Como se lê uma linha em coreano, ou em japonês só com kana. O Android não sabe ler kanji: aí é melhor não inventar. */
object Pronuncia {
    fun le(t: String): String {
        if (android.os.Build.VERSION.SDK_INT < 29 || t.all { it.code < 0x3040 }) return ""
        val ko = t.any { it.code in 0xAC00..0xD7AF }; val kana = t.any { it.code in 0x3040..0x30FF }; val kanji = t.any { it.code in 0x4E00..0x9FFF }
        if (!ko && (!kana || kanji)) return ""
        return runCatching { android.icu.text.Transliterator.getInstance("Any-Latin; NFD; [:Nonspacing Mark:] Remove; NFC").transliterate(t) }.getOrDefault("")
    }
}

/** Pra onde dá pra ir dentro de uma aba: o tipo da página e o que ela mostra. */
data class Rota(val o: String, val q: String = "")

class Falha(val texto: String) : Exception(texto)

// JSON, sem surpresa com nulos
fun JSONObject.texto(k: String): String = if (isNull(k)) "" else optString(k)
fun JSONObject.numero(k: String): Double = optDouble(k, 0.0).let { if (it.isNaN()) 0.0 else it }
fun JSONObject.textos(k: String): List<String> = optJSONArray(k)?.textos() ?: emptyList()
fun JSONObject.objetos(k: String): List<JSONObject> = optJSONArray(k)?.objetos() ?: emptyList()
fun JSONArray.textos(): List<String> = (0 until length()).mapNotNull { if (isNull(it)) null else optString(it) }
fun JSONArray.objetos(): List<JSONObject> = (0 until length()).mapNotNull { optJSONObject(it) }
fun JSONArray.listas(): List<JSONArray> = (0 until length()).mapNotNull { optJSONArray(it) }
fun json(vararg p: Pair<String, Any?>): JSONObject = JSONObject().also { o -> for ((k, v) in p) o.put(k, when (v) { null -> JSONObject.NULL; is Collection<*> -> JSONArray(v); is Map<*, *> -> JSONObject(v); else -> v }) }
