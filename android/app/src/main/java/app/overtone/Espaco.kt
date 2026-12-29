package app.overtone

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Quanto as capas podem ocupar neste celular. Passou do limite, saem as que faz mais tempo que não aparecem. */
object Espaco {
    val opcoes = listOf(100, 250, 500, 1000, 2000, 0)
    var limite: Int get() = guardado.getInt("mbCapas", 500); set(v) { guardado.edit().putInt("mbCapas", v).apply(); confere(true) }
    fun nome(n: Int) = if (n == 0) tr("No limit", "Sem limite") else if (n < 1000) "$n MB" else "${n / 1000} GB"
    fun peso(n: Long): String = android.text.format.Formatter.formatShortFileSize(ctx, n)
    data class Medidas(val musicas: Long = 0, val livros: Long = 0, val capas: Long = 0, val livre: Long = 0) { val total get() = musicas + livros + capas }
    suspend fun medidas(): Medidas = if (Casa.demo) Medidas(1_840_000_000, 412_000_000, 131_000_000, 21_400_000_000) else withContext(Dispatchers.IO) { Medidas(Pasta.tamanho(Pasta.musicas), Pasta.tamanho(Pasta.livros), Pasta.tamanho(Pasta.capas), Pasta.dados.usableSpace) }
    /** Marca que a capa apareceu. Uma vez por dia basta. */
    fun usou(f: File) { val ja = System.currentTimeMillis(); if (ja - f.lastModified() > 86400_000) f.setLastModified(ja) }
    private var espera: Job? = null
    private var visto = 0L
    fun confere(ja: Boolean = false) {
        val teto = limite * 1_000_000L; if (Casa.demo || teto == 0L || !ja && (espera != null || System.currentTimeMillis() - visto < 60_000)) return; espera?.cancel()
        espera = vida.launch {
            if (!ja) delay(4000)
            // as capas do que está baixado ficam por último: sem sinal, são elas que aparecem
            val minhas = Baixados.tem.keys.mapNotNull { Acervo.porId[it]?.c?.replace(':', '-') }.toSet()
            withContext(Dispatchers.IO) { arruma(teto, minhas) }; visto = System.currentTimeMillis(); espera = null
        }
    }
    private class Um(val f: File, val n: Long, val d: Long, val guarda: Boolean)
    private fun arruma(teto: Long, minhas: Set<String>) {
        val l = Pasta.capas.listFiles()?.filter { it.length() > 0 }?.map { Um(it, it.length(), it.lastModified(), !it.name.endsWith("-${Capas.lado}.jpg") && it.name.substringBeforeLast('-') in minhas) } ?: return
        var soma = l.sumOf { it.n }; if (soma <= teto) return
        for (x in l.sortedWith(compareBy({ it.guarda }, { it.d }))) { if (soma <= teto * 9 / 10) break; if (x.f.delete()) soma -= x.n }
    }
}

/** Um segredo guardado com a chave do próprio aparelho (Android Keystore). Não vai pro backup nem pra outro celular. */
object Chaves {
    private val cofre by lazy { ctx.getSharedPreferences("chaves", Context.MODE_PRIVATE) }
    private fun chave(): SecretKey {
        val k = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }; (k.getKey("overtone", null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply { init(KeyGenParameterSpec.Builder("overtone", KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build()) }.generateKey()
    }
    fun le(k: String): String? { val b = cofre.getString(k, null) ?: return null; return runCatching { val x = Base64.decode(b, Base64.NO_WRAP); val c = Cipher.getInstance("AES/GCM/NoPadding"); c.init(Cipher.DECRYPT_MODE, chave(), GCMParameterSpec(128, x, 0, 12)); String(c.doFinal(x, 12, x.size - 12)) }.getOrNull() }
    fun poe(k: String, v: String?) {
        if (v.isNullOrEmpty()) { cofre.edit().remove(k).apply(); return }
        runCatching { val c = Cipher.getInstance("AES/GCM/NoPadding"); c.init(Cipher.ENCRYPT_MODE, chave()); cofre.edit().putString(k, Base64.encodeToString(c.iv + c.doFinal(v.toByteArray()), Base64.NO_WRAP)).apply() }.onFailure { Recado.diz(tr("This phone refused to keep the key safely.", "Este celular não deixou guardar a chave com segurança.")) }
    }
}
