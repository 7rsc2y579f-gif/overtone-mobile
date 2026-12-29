package app.overtone

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject

/** O miolo em Rust, o mesmo do PC: os audiobooks e a ponte dos amigos. */
object Nucleo {
    /** Sem ele (um aparelho muito diferente), a música toca igual; só audiobooks e amigos ficam de fora. */
    var ha = false; private set
    fun abre() { ha = runCatching { System.loadLibrary("nucleo") }.isSuccess; if (ha && !Casa.demo) runCatching { liga(ctx, Pasta.livros.path, Lingua.en) }.onFailure { ha = false } }

    @JvmStatic external fun liga(c: Context, pasta: String, en: Boolean)
    @JvmStatic external fun livros(o: String): String
    @JvmStatic external fun amigosLiga(meu: String, pasta: String): Int
    @JvmStatic external fun amigos(o: String): String
    @JvmStatic external fun dados(n: Long, b: ByteArray, tam: Int, total: Long): Int
    @JvmStatic external fun fim(n: Long, ok: Int)
    @JvmStatic external fun abre(nome: String, pos: Long): Long
    @JvmStatic external fun tam(h: Long): Long
    @JvmStatic external fun le(h: Long, b: ByteArray, de: Int, n: Int): Int
    @JvmStatic external fun fecha(h: Long)

    // o Rust chama estas três, de linhas dele
    @JvmStatic fun livro(s: String) = naTela { Livros.chegou(s) }
    @JvmStatic fun amigo(s: String) = naTela { Amigos.chegou(s) }
    @JvmStatic fun pede(n: Long, tipo: Int, id: String, lado: String) = naTela { Amigos.pediram(n, tipo, id, lado) }

    suspend fun livro(o: JSONObject): Any? = withContext(Dispatchers.IO) { if (!ha) throw Falha(tr("Audiobooks don't run on this phone.", "Os audiobooks não rodam neste celular.")); org.json.JSONTokener(livros(o.toString())).nextValue() }
}
