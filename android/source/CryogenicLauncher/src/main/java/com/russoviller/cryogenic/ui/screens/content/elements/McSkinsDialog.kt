package com.russoviller.cryogenic.ui.screens.content.elements

import android.annotation.SuppressLint
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Base64
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.path.createOkHttpClientBuilder
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.cryoBackground
import com.russoviller.cryogenic.ui.components.cryoChamferShape
import com.russoviller.cryogenic.ui.components.cryoGlass
import com.russoviller.cryogenic.ui.components.cryoGradient
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import java.util.concurrent.TimeUnit

/** Sites de skins abertos no navegador do Guarda-roupa. */
private enum class SkinSite(val label: String, val url: String) {
    NAMEMC("NameMC", "https://namemc.com/minecraft-skins"),
    SKINDEX("Skindex", "https://www.minecraftskins.com/"),
    //site de skins do NovaSkin (a página inicial abre o editor)
    NOVASKIN("NovaSkin", "https://minecraft.novaskin.me/skins")
}

/** Skin baixada, esperando a pessoa escolher Wide/Slim. */
internal class PendingSkin(val bytes: ByteArray, val detectedSlim: Boolean, val face: ImageBitmap)

/**
 * Baixar arquivos de skin dos sites: PNG direto, data:/blob: (sites que geram a imagem na
 * página) e validação de que o arquivo é mesmo uma skin do Minecraft.
 */
internal object SkinWebFetcher {
    const val MAX_BYTES = 2 * 1024 * 1024

    private val client: OkHttpClient by lazy {
        createOkHttpClientBuilder { it.callTimeout(30, TimeUnit.SECONDS) }.build()
    }

    /** Endereço que pode ser um arquivo de skin (imagem PNG ou textura da Mojang). */
    fun looksLikeSkinUrl(url: String): Boolean {
        val uri = runCatching { Uri.parse(url) }.getOrNull() ?: return false
        if (url.startsWith("data:image/png", ignoreCase = true)) return true
        val host = uri.host?.lowercase().orEmpty()
        val path = uri.path?.lowercase().orEmpty()
        return path.endsWith(".png") || host == "textures.minecraft.net"
    }

    fun decodeDataUrl(url: String): ByteArray? {
        val comma = url.indexOf(',')
        if (comma < 0 || !url.substring(0, comma).contains(";base64", ignoreCase = true)) return null
        return runCatching { Base64.decode(url.substring(comma + 1), Base64.DEFAULT) }.getOrNull()
            ?.takeIf { it.size in 1..MAX_BYTES }
    }

    /** Baixa com os cookies e o User-Agent do navegador (sites com Cloudflare/login). */
    fun download(url: String, userAgent: String?, referer: String?): ByteArray? {
        if (!url.startsWith("https://", true) && !url.startsWith("http://", true)) return null
        val builder = Request.Builder().url(url)
        userAgent?.takeIf { it.isNotBlank() }?.let { builder.header("User-Agent", it) }
        referer?.takeIf { it.startsWith("http") }?.let { builder.header("Referer", it) }
        CookieManager.getInstance().getCookie(url)?.let { builder.header("Cookie", it) }
        return client.newCall(builder.build()).execute().use { response ->
            if (!response.isSuccessful) return null
            val body = response.body ?: return null
            if (body.contentLength() > MAX_BYTES) return null
            val bytes = body.byteStream().use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buf = ByteArray(16 * 1024)
                while (true) {
                    val n = input.read(buf)
                    if (n < 0) break
                    out.write(buf, 0, n)
                    if (out.size() > MAX_BYTES) return null
                }
                out.toByteArray()
            }
            bytes
        }
    }

    /** Confere se é uma skin (PNG 64×64, 64×32 ou HD múltiplo de 64) e prepara a escolha. */
    fun toPending(bytes: ByteArray): PendingSkin? {
        val isPng = bytes.size > 8 && bytes[0] == 0x89.toByte() && bytes[1] == 'P'.code.toByte() &&
            bytes[2] == 'N'.code.toByte() && bytes[3] == 'G'.code.toByte()
        if (!isPng) return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val w = bounds.outWidth
        val h = bounds.outHeight
        if (w < 64 || w > 1024 || w % 64 != 0 || (h != w && h * 2 != w)) return null
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        return PendingSkin(bytes, detectSlim(bitmap), faceOf(bitmap))
    }

    /** No modelo slim o braço tem 3 px: a coluna 54-55 da frente do braço direito fica transparente. */
    private fun detectSlim(bitmap: Bitmap): Boolean {
        if (bitmap.height != bitmap.width) return false
        val scale = bitmap.width / 64
        return runCatching {
            (20 until 32).all { y ->
                android.graphics.Color.alpha(bitmap.getPixel(54 * scale, y * scale)) == 0 &&
                    android.graphics.Color.alpha(bitmap.getPixel(55 * scale + scale - 1, y * scale)) == 0
            }
        }.getOrDefault(false)
    }

    private fun faceOf(bitmap: Bitmap): ImageBitmap {
        val scale = bitmap.width / 64
        val out = Bitmap.createBitmap(8, 8, Bitmap.Config.ARGB_8888)
        val canvas = android.graphics.Canvas(out)
        val dst = android.graphics.Rect(0, 0, 8, 8)
        canvas.drawBitmap(bitmap, android.graphics.Rect(8 * scale, 8 * scale, 16 * scale, 16 * scale), dst, null)
        canvas.drawBitmap(bitmap, android.graphics.Rect(40 * scale, 8 * scale, 48 * scale, 16 * scale), dst, null)
        return out.asImageBitmap()
    }
}

/** Ponte JS: recebe a imagem de links blob: (criados pela página) em Base64. */
private class SkinBlobBridge(private val onBytes: (ByteArray?) -> Unit) {
    @JavascriptInterface
    fun onBlob(dataUrl: String?) {
        onBytes(dataUrl?.let { SkinWebFetcher.decodeDataUrl(it) })
    }
}

/**
 * Sites de skins dentro do launcher: a pessoa navega normalmente e, ao tocar em Download,
 * o PNG é interceptado, validado e vai direto para o Guarda-roupa (escolhendo Wide/Slim).
 */
@SuppressLint("SetJavaScriptEnabled", "JavascriptInterface")
@Composable
fun McSkinsDialog(
    onDismiss: () -> Unit,
    onPick: (ByteArray, Boolean) -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val currentOnPick by rememberUpdatedState(onPick)

    var site by remember { mutableStateOf(SkinSite.NAMEMC) }
    var webView by remember { mutableStateOf<WebView?>(null) }
    var progress by remember { mutableIntStateOf(0) }
    var pageHost by remember { mutableStateOf("") }
    var canGoBack by remember { mutableStateOf(false) }
    var pending by remember { mutableStateOf<PendingSkin?>(null) }
    var fetching by remember { mutableStateOf(false) }

    val notSkin = stringResource(R.string.cryo_skinweb_not_skin)
    val failed = stringResource(R.string.cryo_skinweb_failed)
    val added = stringResource(R.string.cryo_skinweb_added)

    fun handleBytes(bytes: ByteArray?, silentIfNotSkin: Boolean = false): Boolean {
        val skin = bytes?.let { SkinWebFetcher.toPending(it) }
        if (skin != null) {
            pending = skin
            return true
        }
        if (!silentIfNotSkin) com.russoviller.cryogenic.utils.CryoToast.makeText(context, if (bytes == null) failed else notSkin, Toast.LENGTH_SHORT).show()
        return false
    }

    /** Baixa um endereço; com [navigateIfNotSkin] o navegador abre a página se não for skin. */
    fun fetchUrl(url: String, navigateIfNotSkin: Boolean = false) {
        val view = webView ?: return
        if (fetching) return
        val ua = view.settings.userAgentString
        val referer = view.url
        if (url.startsWith("data:", true)) {
            handleBytes(SkinWebFetcher.decodeDataUrl(url))
            return
        }
        if (url.startsWith("blob:", true)) {
            //o blob só existe dentro da página: lê com JS e devolve em Base64
            val js = "(function(){fetch(${org.json.JSONObject.quote(url)}).then(function(r){return r.blob();})" +
                ".then(function(b){var f=new FileReader();f.onloadend=function(){CryoSkinBridge.onBlob(f.result);};f.readAsDataURL(b);})" +
                ".catch(function(){CryoSkinBridge.onBlob(null);});})();"
            view.evaluateJavascript(js, null)
            return
        }
        fetching = true
        scope.launch {
            val bytes = withContext(Dispatchers.IO) { runCatching { SkinWebFetcher.download(url, ua, referer) }.getOrNull() }
            fetching = false
            val ok = handleBytes(bytes, silentIfNotSkin = navigateIfNotSkin)
            if (!ok && navigateIfNotSkin) webView?.loadUrl(url)
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            webView?.apply {
                stopLoading()
                setDownloadListener(null)
                removeJavascriptInterface("CryoSkinBridge")
                destroy()
            }
            webView = null
        }
    }

    Dialog(
        onDismissRequest = {
            //voltar: primeiro volta as páginas, depois fecha
            val view = webView
            if (pending != null) pending = null
            else if (view != null && view.canGoBack()) view.goBack()
            else onDismiss()
        },
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Column(
            modifier = Modifier
                .padding(10.dp)
                .fillMaxSize()
                .cryoGlass(shape = RoundedCornerShape(22.dp), cornerRadius = 22.dp, opaque = true)
                .padding(10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            //barra: navegação, título e fechar
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                RoundIconButton(R.drawable.ic_arrow_back, enabled = canGoBack) { webView?.goBack() }
                RoundIconButton(R.drawable.ic_refresh) { webView?.reload() }
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = stringResource(R.string.cryo_skinweb_title),
                        style = MaterialTheme.typography.titleMedium.copy(
                            fontWeight = FontWeight.Black,
                            brush = Brush.horizontalGradient(listOf(Color.White, CryoGlassColors.Ice))
                        ),
                        maxLines = 1
                    )
                    Text(
                        text = pageHost.ifEmpty { site.label },
                        style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace),
                        color = CryoGlassColors.Frost.copy(alpha = 0.7f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                RoundIconButton(R.drawable.ic_close) { onDismiss() }
            }
            //atalhos dos sites
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                SkinSite.entries.forEach { option ->
                    val selected = option == site
                    Text(
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .then(
                                if (selected) Modifier.cryoBackground(cryoGradient())
                                else Modifier
                                    .background(Color.White.copy(alpha = 0.05f))
                                    .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.4f), RoundedCornerShape(50))
                            )
                            .clickable {
                                site = option
                                webView?.loadUrl(option.url)
                            }
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                        text = option.label,
                        style = MaterialTheme.typography.labelMedium,
                        fontWeight = FontWeight.Bold,
                        color = if (selected) CryoGlassColors.Deep else CryoGlassColors.Frost,
                        maxLines = 1
                    )
                }
            }
            Text(
                text = stringResource(R.string.cryo_skinweb_hint),
                style = MaterialTheme.typography.labelSmall,
                color = CryoGlassColors.Ice.copy(alpha = 0.85f)
            )
            if (progress in 1..99 || fetching) {
                LinearProgressIndicator(
                    progress = { if (fetching) 1f else progress / 100f },
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(2.dp),
                    color = CryoGlassColors.Ice,
                    trackColor = Color.Transparent
                )
            }
            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.35f), RoundedCornerShape(14.dp))
            ) {
                AndroidView(
                    modifier = Modifier.fillMaxSize(),
                    factory = { ctx ->
                        WebView(ctx).apply {
                            settings.javaScriptEnabled = true
                            settings.domStorageEnabled = true
                            settings.useWideViewPort = true
                            settings.loadWithOverviewMode = true
                            settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                            settings.setSupportMultipleWindows(false)
                            settings.javaScriptCanOpenWindowsAutomatically = false
                            settings.allowFileAccess = false
                            settings.allowContentAccess = false
                            CookieManager.getInstance().setAcceptCookie(true)
                            CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)
                            addJavascriptInterface(SkinBlobBridge { bytes ->
                                post { handleBytes(bytes) }
                            }, "CryoSkinBridge")
                            webChromeClient = object : WebChromeClient() {
                                override fun onProgressChanged(view: WebView?, newProgress: Int) {
                                    progress = newProgress
                                }
                            }
                            webViewClient = object : WebViewClient() {
                                override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
                                    val url = request.url.toString()
                                    if (!url.startsWith("http", true) && !url.startsWith("data:", true) && !url.startsWith("blob:", true)) {
                                        return true //intent:, market: etc. ficam bloqueados
                                    }
                                    //link para o PNG da skin: baixa; se não for skin, abre a página
                                    if (request.isForMainFrame && SkinWebFetcher.looksLikeSkinUrl(url)) {
                                        fetchUrl(url, navigateIfNotSkin = url.startsWith("http", true))
                                        return true
                                    }
                                    return false
                                }

                                override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) {
                                    canGoBack = view.canGoBack()
                                    pageHost = url?.let { runCatching { Uri.parse(it).host }.getOrNull() }.orEmpty()
                                }

                                override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail?): Boolean {
                                    //processo da página morreu: sem true o Android fecha o launcher
                                    runCatching { (view.parent as? android.view.ViewGroup)?.removeView(view); view.destroy() }
                                    if (webView === view) webView = null
                                    return true
                                }
                            }
                            setDownloadListener { url, _, _, _, _ ->
                                fetchUrl(url)
                            }
                            loadUrl(site.url)
                            webView = this
                        }
                    }
                )
            }
        }

        pending?.let { skin ->
            SkinModelPicker(
                skin = skin,
                onPick = { slim ->
                    currentOnPick(skin.bytes, slim)
                    pending = null
                    com.russoviller.cryogenic.utils.CryoToast.makeText(context, added, Toast.LENGTH_SHORT).show()
                },
                onCancel = { pending = null }
            )
        }
    }
}

@Composable
private fun RoundIconButton(icon: Int, enabled: Boolean = true, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .size(36.dp)
            .clip(CircleShape)
            .background(Color.White.copy(alpha = 0.06f))
            .border(1.dp, CryoGlassColors.Ice.copy(alpha = if (enabled) 0.5f else 0.2f), CircleShape)
            .clickable(enabled = enabled, onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            modifier = Modifier.size(18.dp),
            painter = painterResource(icon),
            contentDescription = null,
            tint = CryoGlassColors.Ice.copy(alpha = if (enabled) 1f else 0.4f)
        )
    }
}

/** Escolha Wide/Slim da skin baixada (o modelo detectado vem marcado). */
@Composable
private fun SkinModelPicker(
    skin: PendingSkin,
    onPick: (slim: Boolean) -> Unit,
    onCancel: () -> Unit
) {
    Dialog(onDismissRequest = onCancel) {
        Column(
            modifier = Modifier
                .width(320.dp)
                .cryoGlass(shape = RoundedCornerShape(20.dp), cornerRadius = 20.dp, opaque = true)
                .padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(
                text = stringResource(R.string.cryo_skinweb_pick_title),
                style = MaterialTheme.typography.titleMedium,
                fontWeight = FontWeight.Black,
                color = Color.White
            )
            Image(
                modifier = Modifier
                    .size(72.dp)
                    .clip(RoundedCornerShape(10.dp))
                    .border(1.5.dp, CryoGlassColors.Ice, RoundedCornerShape(10.dp)),
                bitmap = skin.face,
                contentDescription = null,
                filterQuality = FilterQuality.None
            )
            Text(
                text = stringResource(R.string.cryo_skinweb_pick_text),
                style = MaterialTheme.typography.bodySmall,
                color = CryoGlassColors.Frost
            )
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                ModelOption(
                    modifier = Modifier.weight(1f),
                    text = stringResource(R.string.cryo_skinweb_wide),
                    detected = !skin.detectedSlim,
                    onClick = { onPick(false) }
                )
                ModelOption(
                    modifier = Modifier.weight(1f),
                    text = stringResource(R.string.cryo_skinweb_slim),
                    detected = skin.detectedSlim,
                    onClick = { onPick(true) }
                )
            }
            Text(
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onCancel)
                    .padding(horizontal = 12.dp, vertical = 6.dp),
                text = stringResource(R.string.generic_cancel),
                style = MaterialTheme.typography.labelLarge,
                color = CryoGlassColors.Frost.copy(alpha = 0.8f)
            )
        }
    }
}

@Composable
private fun ModelOption(modifier: Modifier, text: String, detected: Boolean, onClick: () -> Unit) {
    val shape = RoundedCornerShape(14.dp)
    Column(
        modifier = modifier
            .clip(shape)
            .then(
                if (detected) Modifier.cryoBackground(cryoGradient())
                else Modifier
                    .background(Color.White.copy(alpha = 0.05f))
                    .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.5f), shape)
            )
            .clickable(onClick = onClick)
            .padding(vertical = 10.dp, horizontal = 8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        Text(
            text = text,
            style = MaterialTheme.typography.labelLarge,
            fontWeight = FontWeight.Black,
            color = if (detected) CryoGlassColors.Deep else Color.White,
            maxLines = 1
        )
        if (detected) {
            Text(
                text = stringResource(R.string.cryo_skinweb_detected).uppercase(),
                style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 1.sp),
                fontWeight = FontWeight.Bold,
                color = CryoGlassColors.Deep.copy(alpha = 0.8f)
            )
        }
    }
}
