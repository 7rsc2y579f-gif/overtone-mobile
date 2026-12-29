package app.overtone

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.core.content.IntentCompat
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/** A versão nova do app: vem do PC de um amigo, ou do servidor da pessoa, e só entra com a assinatura certa. */
object Atualiza {
    enum class Passo { NADA, TEM, VEM, PRONTA, ENTRA }
    var passo by mutableStateOf(Passo.NADA); private set
    var versao by mutableStateOf(""); private set
    /** De quem vem: o nome do amigo, ou vazio quando é do servidor. */
    var quem by mutableStateOf(""); private set
    var quanto by mutableIntStateOf(0); private set
    var erro by mutableStateOf(""); private set
    private var so by mutableStateOf<Boolean?>(null)
    /** Trocar sozinho, com o app fora da tela e nada tocando. */
    var sozinho: Boolean
        get() = so ?: guardado.getBoolean("atualizaSo", true).also { so = it }
        set(v) { so = v; guardado.edit().putBoolean("atualizaSo", v).apply() }
    private var deOnde = ""
    private var querendo = false
    /** O sistema pediu um toque: sozinho não dá, então fica pro botão. */
    private var pedeToque = ""
    private var naFrente = false
    private var espera: Job? = null
    private val arq get() = File(Pasta.dados, "nova.apk")
    val minha: String by lazy { runCatching { ctx.packageManager.getPackageInfo(ctx.packageName, 0).versionName }.getOrNull() ?: "0.0.0" }
    val pode get() = ctx.packageManager.canRequestPackageInstalls()

    private fun tres(v: String): Int? { val p = v.split("."); if (p.size != 3) return null; val n = p.map { it.toIntOrNull()?.takeIf { x -> x in 0..999 } ?: return null }; return n[0] * 1_000_000 + n[1] * 1000 + n[2] }
    private fun maior(a: String, b: String) = (tres(a) ?: -1) > (tres(b) ?: 0)

    /** O que já tinha baixado continua valendo; o que já entrou é apagado. */
    suspend fun abre() { if (Casa.demo) return
        val v = withContext(Dispatchers.IO) { if (arq.exists()) runCatching { ctx.packageManager.getPackageArchiveInfo(arq.path, 0)?.takeIf { it.packageName == ctx.packageName }?.versionName }.getOrNull() else null }
        if (v != null && maior(v, minha)) { versao = v; quem = guardado.getString("novaDe", "") ?: ""; passo = Passo.PRONTA } else withContext(Dispatchers.IO) { arq.delete() }
        android.util.Log.i("overtone", "versão $minha, guardada ${v ?: "nenhuma"}"); vida.launch { noServidor() }
    }
    suspend fun noServidor() { if (!Casa.servidor) return; try { val v = Casa.json("/app?so=android", espera = 10).texto("v"); if (v.isNotEmpty()) soube(v, "", "") } catch (e: CancellationException) { throw e } catch (_: Exception) {} }

    /** Alguém tem uma versão pra entregar. */
    fun soube(v: String, id: String, nome: String) {
        if (!maior(v, minha) || passo == Passo.VEM || passo == Passo.ENTRA) return
        if (passo == Passo.PRONTA && !maior(v, versao)) return
        versao = v; deOnde = id; quem = nome; erro = ""; passo = Passo.TEM; if (semConta()) baixa()
    }
    /** Só baixa sem perguntar onde os dados não são contados. */
    private fun semConta() = runCatching { !ctx.getSystemService(ConnectivityManager::class.java).isActiveNetworkMetered }.getOrDefault(false)

    fun baixa(depois: Boolean = false) { if (passo != Passo.TEM) return; passo = Passo.VEM; quanto = 0; erro = ""; val id = deOnde
        vida.launch {
            val parte = File(Pasta.dados, "nova.parte")
            try {
                val o = withContext(Dispatchers.IO) {
                    val r = if (id.isEmpty()) { val p = File(ctx.cacheDir, "nova.ov"); try { doServidor(p); Nucleo.amigos(json("o" to "app_confere", "de" to p.path, "pra" to parte.path).toString()) } finally { p.delete() } } else Nucleo.amigos(json("o" to "app_pega", "id" to id, "pra" to parte.path).toString())
                    org.json.JSONObject(r)
                }
                if (o.texto("erro").isNotEmpty() || !maior(o.texto("v"), minha)) throw Falha(tr("The new version didn't arrive whole. I'll try again later.", "A versão nova não chegou inteira. Tento de novo depois."))
                withContext(Dispatchers.IO) { arq.delete(); if (!parte.renameTo(arq)) throw Falha(tr("There's no space for the new version.", "Não tem espaço pra versão nova.")) }
                versao = o.texto("v"); guardado.edit().putString("novaDe", quem).apply(); passo = Passo.PRONTA; if (depois) instala() else if (!naFrente) aguarda()
            } catch (e: CancellationException) { throw e } catch (e: Exception) { parte.delete(); passo = Passo.TEM; erro = (e as? Falha)?.message ?: tr("The connection dropped. Try again.", "A conexão caiu. Tente de novo.") }
        }
    }
    private fun doServidor(p: File) = Casa.rede.newCall(okhttp3.Request.Builder().url(Casa.url("/app/baixa?so=android")).build()).execute().use { r ->
        val c = r.body; if (!r.isSuccessful || c == null) throw Falha(tr("The server didn't send the new version.", "O servidor não mandou a versão nova.")); val n = c.contentLength()
        p.outputStream().use { s -> c.byteStream().use { e -> val b = ByteArray(1 shl 16); var q = 0L; while (true) { val x = e.read(b); if (x < 0) break; s.write(b, 0, x); q += x; if (q > 300L shl 20) throw Falha("grande"); if (n > 0) andou((q * 100 / n).toInt()) } } }
    }
    fun andou(q: Int) { if (q != quanto) naTela { quanto = q } }

    /** O botão: baixa se falta, pede a licença se falta, e troca. */
    fun toca() { when (passo) { Passo.TEM -> baixa(true); Passo.PRONTA -> instala(); else -> {} } }
    private fun instala() {
        if (Casa.demo) return
        if (!pode) { querendo = true; runCatching { ctx.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${ctx.packageName}")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }.onFailure { querendo = false; erro = tr("Allow Overtone to install apps in the phone's settings.", "Libere o Overtone pra instalar apps nos ajustes do celular.") }; return }
        troca(true)
    }
    private fun troca(toque: Boolean) { if (passo != Passo.PRONTA) return; passo = Passo.ENTRA; erro = ""; guardado.edit().putBoolean("trocou", toque).commit()
        vida.launch {
            try { withContext(Dispatchers.IO) {
                val i = ctx.packageManager.packageInstaller; i.mySessions.forEach { runCatching { i.abandonSession(it.sessionId) } }
                val p = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply { setAppPackageName(ctx.packageName); setSize(arq.length()); if (Build.VERSION.SDK_INT >= 31) setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED) }
                val n = i.createSession(p); i.openSession(n).use { s -> s.openWrite("overtone", 0, arq.length()).use { o -> arq.inputStream().use { it.copyTo(o, 1 shl 16) }; s.fsync(o) }; s.commit(volta(n, toque)) }
            } } catch (e: CancellationException) { throw e } catch (e: Exception) { android.util.Log.w("overtone", e); falhou(tr("The phone didn't accept the new version.", "O celular não aceitou a versão nova.")) }
        }
    }
    private fun volta(n: Int, toque: Boolean): IntentSender = PendingIntent.getBroadcast(ctx, n, Intent(ctx, Trocou::class.java).setAction("app.overtone.TROCA").putExtra("toque", toque), PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0).intentSender
    private fun falhou(m: String) { passo = Passo.PRONTA; erro = m }
    fun respondeu(i: Intent) {
        when (i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> { val p = IntentCompat.getParcelableExtra(i, Intent.EXTRA_INTENT, Intent::class.java)
                if (i.getBooleanExtra("toque", false) && naFrente && p != null) { passo = Passo.PRONTA; runCatching { ctx.startActivity(p.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } }
                else { pedeToque = versao; passo = Passo.PRONTA; ctx.packageManager.packageInstaller.let { s -> runCatching { s.abandonSession(i.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)) } } } }
            PackageInstaller.STATUS_SUCCESS -> {}
            PackageInstaller.STATUS_FAILURE_ABORTED -> passo = Passo.PRONTA
            PackageInstaller.STATUS_FAILURE_STORAGE -> falhou(tr("There's no space for the new version.", "Não tem espaço pra versão nova."))
            else -> falhou(tr("The phone didn't accept the new version.", "O celular não aceitou a versão nova."))
        }
    }

    fun veio() { naFrente = true; espera?.cancel(); espera = null; if (querendo) { querendo = false; if (pode) instala() } }
    fun saiu() { naFrente = false; aguarda() }
    /** Fora da tela e quieto por alguns minutos, o app se troca sem ninguém ver. */
    private fun aguarda() { if (Casa.demo || espera?.isActive == true) return
        espera = vida.launch { var quieto = 0; while (!naFrente) { delay(30_000); quieto = if (parado()) quieto + 1 else 0; if (quieto >= 4 && passo == Passo.PRONTA && sozinho && pedeToque != versao && Build.VERSION.SDK_INT >= 31 && pode) { troca(false); return@launch } } } }
    private fun parado() = !Tocador.tocando && !(Livros.ligado && Livros.quer) && Baixados.indo.isEmpty() && Amigos.junto == null && Amigos.com.isEmpty() && Livros.l.none { it.gravando }

    fun finge(p: Passo) { versao = "2.2.0"; quem = "Rafa"; quanto = 62; passo = p }
}

/** O sistema conta aqui como foi a troca, e avisa quando a versão nova já é esta. */
class Trocou : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action != Intent.ACTION_MY_PACKAGE_REPLACED) { naTela { Atualiza.respondeu(i) }; return }
        File(Pasta.dados, "nova.apk").delete(); android.util.Log.i("overtone", "versão ${Atualiza.minha}")
        if (!guardado.getBoolean("trocou", false)) return; guardado.edit().putBoolean("trocou", false).apply()
        // quem tocou no botão estava com o app aberto: um toque aqui volta pra ele
        val n = c.getSystemService(NotificationManager::class.java); n.createNotificationChannel(NotificationChannel("versao", tr("New version", "Versão nova"), NotificationManager.IMPORTANCE_DEFAULT))
        runCatching { n.notify(43, Notification.Builder(c, "versao").setSmallIcon(R.drawable.ic_download_simple).setContentTitle(tr("Overtone is up to date", "Overtone atualizado")).setContentText(tr("Tap to open it again", "Toque pra abrir de novo")).setAutoCancel(true).setContentIntent(PendingIntent.getActivity(c, 0, Intent(c, Tela::class.java), PendingIntent.FLAG_IMMUTABLE)).build()) }
    }
}

/** Nos Ajustes, só quando tem versão nova. */
@Composable fun CartaoVersao() { val u = Atualiza; if (u.passo == Atualiza.Passo.NADA) return; val p = u.passo; val vem = p == Atualiza.Passo.VEM
    Column(Modifier.padding(horizontal = margem).padding(top = 18.dp).fillMaxWidth().background(chapa, RoundedCornerShape(16.dp)).padding(16.dp), Arrangement.spacedBy(14.dp)) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            Box(Modifier.size(44.dp).background(Color.White.copy(alpha = 0.14f), RoundedCornerShape(12.dp)), Alignment.Center) { Ic("download-simple", 23.dp) }
            Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) { Txt(tr("New version", "Versão nova"), 17, 650); Txt(if (u.quem.isEmpty()) tr("${u.versao}, from your server", "${u.versao}, do seu servidor") else tr("${u.versao}, from ${u.quem}'s PC", "${u.versao}, do PC de ${u.quem}"), 14, cor = t2) }
            if (vem) Txt("${u.quanto}%", 15, 600, t2)
        }
        if (vem) Fio(u.quanto / 100.0, alto = 4.dp) else Largo("", when (p) { Atualiza.Passo.TEM -> tr("Download and update", "Baixar e atualizar"); Atualiza.Passo.ENTRA -> tr("Updating", "Atualizando"); else -> tr("Update now", "Atualizar agora") }, Modifier.fillMaxWidth(), true, 48.dp, p != Atualiza.Passo.ENTRA) { u.toca() }
        val pe = u.erro.ifEmpty { if (p == Atualiza.Passo.ENTRA) tr("The app closes for a moment and comes back new.", "O app fecha um instante e volta novo.") else if (!u.pode) tr("Android will ask you to let Overtone install apps. It's only this once.", "O Android vai pedir pra liberar o Overtone pra instalar apps. É só desta vez.") else "" }
        if (pe.isNotEmpty()) Txt(pe, 13.5, cor = if (u.erro.isNotEmpty()) ruim else t2, linhas = 3)
    }
}
