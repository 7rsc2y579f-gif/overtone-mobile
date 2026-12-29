package app.overtone

import android.annotation.SuppressLint
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebView
import android.webkit.WebViewClient
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.util.concurrent.ConcurrentHashMap

/** As regras que juntam os artistas, montam os álbuns e sorteiam os mixes são as mesmas do app do PC: rodam aqui dentro, sem rede. */
@SuppressLint("SetJavaScriptEnabled", "StaticFieldLeak")
object Cerebro {
    private val vez = Mutex()
    private var w: WebView? = null
    private var lingua = ""
    private var carregado: String? = null
    private var n = 0
    private val entra = ConcurrentHashMap<Int, String>()
    private val sai = ConcurrentHashMap<Int, CompletableDeferred<String>>()

    private object Ponte {
        @JavascriptInterface fun pega(n: Int): String = entra.remove(n) ?: ""
        @JavascriptInterface fun deu(n: Int, s: String?) { sai.remove(n)?.complete(s ?: "null") }
        @JavascriptInterface fun caiu(n: Int, s: String?) { sai.remove(n)?.completeExceptionally(Falha(s ?: "cerebro")) }
    }
    private suspend fun pronto(): WebView {
        val l = if (Lingua.en) "en" else "pt"
        w?.let { if (lingua == l) return it; it.destroy(); w = null }
        val regra = withContext(Dispatchers.IO) { ctx.assets.open("cerebro-$l.js").bufferedReader().readText() }
        val v = WebView(ctx); v.settings.javaScriptEnabled = true; v.settings.blockNetworkLoads = true; v.settings.allowFileAccess = false; v.settings.allowContentAccess = false
        v.setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_IMPORTANT, false)
        val abriu = CompletableDeferred<Unit>()
        v.webViewClient = object : WebViewClient() {
            override fun onPageFinished(x: WebView?, u: String?) { abriu.complete(Unit) }
            override fun onRenderProcessGone(x: WebView?, d: RenderProcessGoneDetail?): Boolean { if (w === x) w = null; x?.destroy(); abriu.completeExceptionally(Falha("cerebro")); sai.keys.toList().forEach { sai.remove(it)?.completeExceptionally(Falha("cerebro")) }; return true }
        }
        v.addJavascriptInterface(Ponte, "ov"); v.loadDataWithBaseURL(null, "<!doctype html><title>.</title>", "text/html", "utf-8", null); abriu.await()
        // (página sem endereço não pode guardar nada, e só tocar no localStorage já derrubava as regras inteiras)
        val leu = CompletableDeferred<String>(); v.evaluateJavascript("Object.defineProperty(globalThis,'localStorage',{value:{},writable:true,configurable:true});\n$regra\n;typeof cerebro") { leu.complete(it ?: "") }
        leu.await().let { if (it != "\"object\"") { v.destroy(); throw Falha("cerebro: $it") } }
        w = v; lingua = l; carregado?.let { roda(v, "carrega", it) }; return v
    }
    private suspend fun roda(v: WebView, f: String, x: String): String {
        val i = ++n; val d = CompletableDeferred<String>(); entra[i] = x; sai[i] = d
        v.evaluateJavascript("try{ov.deu($i,cerebro.$f(ov.pega($i)))}catch(e){ov.caiu($i,'$f: '+(e&&e.stack||e))}", null); return d.await()
    }
    suspend fun cru(f: String, x: String): String = withContext(Dispatchers.Main) { vez.withLock {
        if (f == "carrega") carregado = null
        val r = roda(pronto(), f, x); if (f == "carrega") carregado = x; r
    } }
    suspend fun lista(f: String, x: Any): JSONArray = JSONTokener(cru(f, solto(x))).nextValue() as? JSONArray ?: JSONArray()
    suspend fun objeto(f: String, x: Any): JSONObject? = JSONTokener(cru(f, solto(x))).nextValue() as? JSONObject
    private fun solto(x: Any): String = when (x) { is String -> JSONObject.quote(x); is Collection<*> -> JSONArray(x).toString(); else -> x.toString() }
}
