#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java"

mkdir -p "$JAVA/com/movtery/zalithlauncher/account" "$JAVA/com/movtery/zalithlauncher/ui/activity"

cat > "$JAVA/com/movtery/zalithlauncher/account/MoonAccountSession.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.account

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import okhttp3.Call
import okhttp3.Callback
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONObject
import java.io.IOException
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** Stores a short-lived Moon Account token encrypted with Android Keystore. */
object MoonAccountSession {
    const val BASE_URL = "https://moon-launcher.pages.dev"
    private const val PREFS = "moon_account_secure"
    private const val TOKEN_DATA = "token_data"
    private const val TOKEN_IV = "token_iv"
    private const val USERNAME = "username"
    private const val KEY_ALIAS = "MoonLauncherAccountTokenV1"
    private val client = OkHttpClient.Builder()
        .connectTimeout(12, java.util.concurrent.TimeUnit.SECONDS)
        .readTimeout(15, java.util.concurrent.TimeUnit.SECONDS)
        .callTimeout(20, java.util.concurrent.TimeUnit.SECONDS)
        .build()
    private val main = Handler(Looper.getMainLooper())

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    @Synchronized
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(KEY_ALIAS, null)
        if (existing is SecretKey) return existing as SecretKey
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build()
        )
        return generator.generateKey()
    }

    @Synchronized
    fun save(context: Context, token: String, username: String) {
        if (token.isBlank() || token.length > 10000) {
            clear(context)
            return
        }
        try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, key())
            val encrypted = cipher.doFinal(token.toByteArray(StandardCharsets.UTF_8))
            prefs(context).edit()
                .putString(TOKEN_IV, Base64.encodeToString(cipher.iv, Base64.NO_WRAP))
                .putString(TOKEN_DATA, Base64.encodeToString(encrypted, Base64.NO_WRAP))
                .putString(USERNAME, username.take(32))
                .apply()
        } catch (_: Exception) {
            clear(context)
        }
    }

    @Synchronized
    fun token(context: Context): String? {
        val stored = prefs(context)
        val data = stored.getString(TOKEN_DATA, null) ?: return null
        val iv = stored.getString(TOKEN_IV, null) ?: return null
        return try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE,
                key(),
                GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP))
            )
            String(cipher.doFinal(Base64.decode(data, Base64.NO_WRAP)), StandardCharsets.UTF_8)
                .takeIf { it.isNotBlank() }
        } catch (_: Exception) {
            clear(context)
            null
        }
    }

    fun clear(context: Context) {
        prefs(context).edit()
            .remove(TOKEN_DATA)
            .remove(TOKEN_IV)
            .remove(USERNAME)
            .apply()
    }

    fun fetchProfile(context: Context, callback: (JSONObject?) -> Unit) {
        val accessToken = token(context)
        if (accessToken.isNullOrBlank()) {
            main.post { callback(null) }
            return
        }
        val request = Request.Builder()
            .url(BASE_URL + "/api/auth/me")
            .header("Authorization", "Bearer " + accessToken)
            .header("Accept", "application/json")
            .get()
            .build()
        client.newCall(request).enqueue(object : Callback {
            override fun onFailure(call: Call, error: IOException) {
                main.post { callback(null) }
            }

            override fun onResponse(call: Call, response: Response) {
                val user = response.use {
                    val body = it.body?.string().orEmpty()
                    if (!it.isSuccessful) null
                    else runCatching {
                        val json = JSONObject(body)
                        if (json.optBoolean("authenticated")) json.optJSONObject("user") else null
                    }.getOrNull()
                }
                main.post { callback(user) }
            }
        })
    }


    fun linkMinecraftProfile(
        context: Context,
        gameAccessToken: String,
        callback: (JSONObject?, String?) -> Unit
    ) {
        val accountToken = token(context)
        if (accountToken.isNullOrBlank()) {
            main.post { callback(null, "Сначала войди в Moon Account на этой странице.") }
            return
        }
        if (gameAccessToken.isBlank() || gameAccessToken == "0") {
            main.post { callback(null, "Не найден действующий токен Microsoft/Minecraft. Повтори вход в игре.") }
            return
        }

        val payload = JSONObject().put("minecraft_access_token", gameAccessToken)
        val request = Request.Builder()
            .url(BASE_URL + "/api/auth/link-minecraft")
            .header("Authorization", "Bearer " + accountToken)
            .header("Accept", "application/json")
            .post(payload.toString().toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()

        client.newCall(request).enqueue(object : Callback {
            override fun onFailure(call: Call, error: IOException) {
                main.post { callback(null, error.message ?: "Не удалось связаться с сервером Moon Launcher.") }
            }

            override fun onResponse(call: Call, response: Response) {
                val result = response.use {
                    val body = it.body?.string().orEmpty()
                    val json = runCatching { JSONObject(body) }.getOrElse { JSONObject() }
                    if (it.isSuccessful && json.optBoolean("ok")) {
                        Pair(json.optJSONObject("user"), json.optString("message").ifBlank { "Minecraft-профиль привязан и проверен." })
                    } else {
                        Pair(null, json.optString("message").ifBlank { "Сервер не подтвердил Minecraft-профиль (HTTP " + it.code + ")." })
                    }
                }
                main.post { callback(result.first, result.second) }
            }
        })
    }

    fun linkOfflineMinecraftProfile(
        context: Context,
        username: String,
        callback: (JSONObject?, String?) -> Unit
    ) {
        val accountToken = token(context)
        if (accountToken.isNullOrBlank()) {
            main.post { callback(null, "Сначала войди в Moon Account.") }
            return
        }
        val payload = JSONObject().put("username", username)
        val request = Request.Builder()
            .url(BASE_URL + "/api/auth/link-offline-minecraft")
            .header("Authorization", "Bearer " + accountToken)
            .header("Accept", "application/json")
            .post(payload.toString().toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()

        client.newCall(request).enqueue(object : Callback {
            override fun onFailure(call: Call, error: IOException) {
                main.post { callback(null, error.message ?: "Не удалось связаться с сервером Moon Launcher.") }
            }

            override fun onResponse(call: Call, response: Response) {
                val result = response.use {
                    val body = it.body?.string().orEmpty()
                    val json = runCatching { JSONObject(body) }.getOrElse { JSONObject() }
                    if (it.isSuccessful && json.optBoolean("ok")) {
                        Pair(json.optJSONObject("user"), json.optString("message").ifBlank { "Офлайн-профиль сохранён." })
                    } else {
                        Pair(null, json.optString("message").ifBlank { "Сервер не сохранил офлайн-профиль (HTTP " + it.code + ")." })
                    }
                }
                main.post { callback(result.first, result.second) }
            }
        })
    }
    fun refreshAdminAccess(context: Context, callback: (Boolean) -> Unit) {
        fetchProfile(context) { user ->
            val admin = user?.optJSONObject("permissions")?.optBoolean("admin_console", false) == true
            val name = user?.optString("username").orEmpty()
            if (user == null) clear(context)
            else prefs(context).edit().putString(USERNAME, name.take(32)).apply()
            callback(admin)
        }
    }

    fun logout(context: Context) {
        val accessToken = token(context)
        clear(context)
        if (accessToken.isNullOrBlank()) return
        val request = Request.Builder()
            .url(BASE_URL + "/api/auth/logout")
            .header("Authorization", "Bearer " + accessToken)
            .post("{}".toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()
        client.newCall(request).enqueue(object : Callback {
            override fun onFailure(call: Call, error: IOException) = Unit
            override fun onResponse(call: Call, response: Response) { response.close() }
        })
    }
}
KOTLIN

cat > "$JAVA/com/movtery/zalithlauncher/ui/activity/MoonAccountActivity.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.activity

import android.annotation.SuppressLint
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.webkit.JavascriptInterface
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import com.movtery.zalithlauncher.BuildConfig
import com.movtery.zalithlauncher.account.MoonAccountSession
import com.movtery.zalithlauncher.feature.accounts.AccountUtils
import com.movtery.zalithlauncher.feature.accounts.AccountsManager
import net.kdt.pojavlaunch.authenticator.listener.DoneListener
import net.kdt.pojavlaunch.authenticator.listener.ErrorListener
import org.json.JSONObject

class MoonAccountActivity : AppCompatActivity() {
    companion object {
        const val EXTRA_PAGE = "moon_page"
        const val PAGE_ACCOUNT = "account"
        const val PAGE_ADMIN = "admin"
        private const val BASE = MoonAccountSession.BASE_URL
    }

    private lateinit var webView: WebView
    private lateinit var tabs: LinearLayout
    private lateinit var consoleView: LinearLayout
    private lateinit var consoleText: TextView
    private lateinit var commandInput: EditText
    private lateinit var pageStatus: TextView
    private var adminMode = false
    private var requestedPage = PAGE_ACCOUNT
    private var currentPath = "/account/"
    private var pendingTab: String? = null
    private lateinit var accountActions: LinearLayout
    private lateinit var linkMinecraftStatus: TextView
    private lateinit var linkMinecraftButton: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedPage = intent.getStringExtra(EXTRA_PAGE) ?: PAGE_ACCOUNT
        buildLayout()
        if (requestedPage == PAGE_ADMIN) {
            pageStatus.text = "Проверяем права администратора…"
            webView.visibility = View.GONE
            MoonAccountSession.refreshAdminAccess(this) { allowed ->
                if (isFinishing || isDestroyed) return@refreshAdminAccess
                if (allowed) {
                    adminMode = true
                    buildAdminTabs()
                    pageStatus.visibility = View.GONE
                    showWeb("/admin/")
                } else {
                    tabs.visibility = View.GONE
                    showWeb("/account/")
                    Toast.makeText(this, "Вход в Moon Account необходим. Админ-доступ не подтверждён.", Toast.LENGTH_LONG).show()
                }
            }
        } else {
            showWeb("/account/")
        }
    }

    private fun buildLayout() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.rgb(10, 9, 24))
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(10), dp(12), dp(10))
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(Color.rgb(36, 27, 73), Color.rgb(19, 25, 55))
            ).apply { cornerRadius = dp(12).toFloat() }
        }
        header.addView(makeButton("‹ Назад") { finish() },
            LinearLayout.LayoutParams(dp(86), dp(44)))
        val title = TextView(this).apply {
            text = if (requestedPage == PAGE_ADMIN) "MOON  /  ADMIN" else "MOON  /  ACCOUNT"
            setTextColor(Color.rgb(244, 240, 255))
            textSize = 17f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        header.addView(title, LinearLayout.LayoutParams(0, dp(44), 1f))
        root.addView(header, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(58)
        ).apply { setMargins(dp(10), dp(10), dp(10), dp(6)) })

        tabs = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            visibility = View.GONE
            setPadding(dp(6), dp(2), dp(6), dp(6))
        }
        root.addView(tabs, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(54)
        ))

        pageStatus = TextView(this).apply {
            text = "Подключаемся к Moon Launcher…"
            setTextColor(Color.rgb(196, 181, 253))
            textSize = 14f
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(8), dp(14), dp(8))
        }
        root.addView(pageStatus, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
        ))

        webView = WebView(this)
        configureWebView()
        root.addView(webView, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f
        ))

        accountActions = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(3), dp(12), dp(8))
            visibility = if (requestedPage == PAGE_ACCOUNT) View.VISIBLE else View.GONE
        }
        linkMinecraftStatus = TextView(this).apply {
            text = "Выбери игровой профиль в разделе аккаунтов: Microsoft будет проверен, офлайн-профиль сохранится без проверки Microsoft."
            setTextColor(Color.rgb(196, 181, 253))
            textSize = 12f
            setPadding(dp(4), dp(2), dp(4), dp(4))
        }
        accountActions.addView(linkMinecraftStatus)
        linkMinecraftButton = makeButton("Привязать текущий игровой профиль") {
            linkCurrentMinecraftProfile()
        }
        accountActions.addView(linkMinecraftButton, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(46)
        ))
        root.addView(accountActions, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
        ))

        consoleView = buildConsole()
        consoleView.visibility = View.GONE
        root.addView(consoleView, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f
        ))
        setContentView(root)
    }

    private fun buildAdminTabs() {
        tabs.removeAllViews()
        tabs.visibility = View.VISIBLE
        tabs.addView(makeButton("Панель") { showWeb("/admin/") },
            LinearLayout.LayoutParams(0, dp(42), 1f).apply { setMargins(dp(3), 0, dp(3), 0) })
        tabs.addView(makeButton("Консоль") { showConsole() },
            LinearLayout.LayoutParams(0, dp(42), 1f).apply { setMargins(dp(3), 0, dp(3), 0) })
        tabs.addView(makeButton("Аккаунт") { showWeb("/account/") },
            LinearLayout.LayoutParams(0, dp(42), 1f).apply { setMargins(dp(3), 0, dp(3), 0) })
        appendOutput("Moon Admin Console готова. Введи /help для списка команд.")
    }

    private fun buildConsole(): LinearLayout {
        val panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(10), dp(12), dp(12))
        }
        panel.addView(TextView(this).apply {
            text = "MOON ADMIN CONSOLE"
            setTextColor(Color.rgb(196, 181, 253))
            textSize = 13f
            typeface = Typeface.MONOSPACE
        })
        val scroll = ScrollView(this).apply {
            background = rounded(Color.rgb(8, 12, 24), Color.rgb(89, 73, 145))
            isFillViewport = true
        }
        consoleText = TextView(this).apply {
            text = "Права администратора подтверждены сервером.\n"
            setTextColor(Color.rgb(175, 245, 202))
            textSize = 13f
            typeface = Typeface.MONOSPACE
            setPadding(dp(12), dp(12), dp(12), dp(12))
            setTextIsSelectable(true)
        }
        scroll.addView(consoleText)
        panel.addView(scroll, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f
        ).apply { topMargin = dp(8); bottomMargin = dp(8) })

        val inputRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        commandInput = EditText(this).apply {
            hint = "/help"
            setHintTextColor(Color.LTGRAY)
            setTextColor(Color.WHITE)
            textSize = 14f
            setSingleLine(true)
            imeOptions = EditorInfo.IME_ACTION_DONE
            background = rounded(Color.rgb(31, 26, 54), Color.rgb(111, 92, 175))
            setPadding(dp(12), dp(4), dp(12), dp(4))
        }
        inputRow.addView(commandInput, LinearLayout.LayoutParams(0, dp(48), 1f))
        inputRow.addView(makeButton("Выполнить") { executeCommand() },
            LinearLayout.LayoutParams(dp(112), dp(48)).apply { marginStart = dp(8) })
        commandInput.setOnEditorActionListener { _, actionId, _ ->
            if (actionId == EditorInfo.IME_ACTION_DONE) {
                executeCommand()
                true
            } else false
        }
        panel.addView(inputRow)
        return panel
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun configureWebView() {
        webView.settings.javaScriptEnabled = true
        webView.settings.domStorageEnabled = true
        webView.settings.databaseEnabled = true
        webView.settings.allowFileAccess = false
        webView.settings.allowContentAccess = false
        webView.settings.javaScriptCanOpenWindowsAutomatically = false
        webView.settings.setSupportMultipleWindows(false)
        webView.settings.setSupportZoom(false)
        webView.settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
        webView.addJavascriptInterface(MoonBridge(), "MoonLauncherBridge")
        webView.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                val uri = request?.url ?: return false
                if (uri.scheme == "https" && uri.host == Uri.parse(BASE).host) return false
                if (uri.scheme == "https") runCatching {
                    startActivity(Intent(Intent.ACTION_VIEW, uri))
                }
                return true
            }

            override fun onPageFinished(view: WebView?, url: String?) {
                super.onPageFinished(view, url)
                pageStatus.visibility = View.GONE
                bootstrapPage()
                if (currentPath == "/admin/" && pendingTab != null) {
                    val tab = JSONObject.quote(pendingTab)
                    webView.evaluateJavascript(
                        "document.querySelector('[data-tab=' + " + tab + " + ']')?.click();",
                        null
                    )
                    pendingTab = null
                }
            }
        }
    }

    private fun bootstrapPage() {
        val savedToken = MoonAccountSession.token(this).orEmpty()
        val literal = JSONObject.quote(savedToken)
        val script = """
            (function() {
              const stored = $literal;
              const existing = sessionStorage.getItem('moonAccessToken') || '';
              if (stored && existing !== stored && !window.__moonTokenBootstrapped) {
                window.__moonTokenBootstrapped = true;
                sessionStorage.setItem('moonAccessToken', stored);
                window.location.reload();
                return;
              }
              if (window.__moonAccountBridgeInstalled) return;
              window.__moonAccountBridgeInstalled = true;
              const key = 'moonAccessToken';
              const report = function() {
                const access = sessionStorage.getItem(key) || '';
                if (!access) {
                  MoonLauncherBridge.updateAccount('', '');
                  return;
                }
                fetch('/api/auth/me', {
                  headers: { Authorization: 'Bearer ' + access },
                  credentials: 'same-origin'
                }).then(r => r.json()).then(data => {
                  if (data && data.authenticated && data.user) {
                    MoonLauncherBridge.updateAccount(access, String(data.user.username || ''));
                  } else {
                    MoonLauncherBridge.updateAccount('', '');
                  }
                }).catch(() => {});
              };
              const originalSet = Storage.prototype.setItem;
              Storage.prototype.setItem = function(k, v) {
                originalSet.call(this, k, v);
                if (k === key) report();
              };
              const originalRemove = Storage.prototype.removeItem;
              Storage.prototype.removeItem = function(k) {
                originalRemove.call(this, k);
                if (k === key) report();
              };
              report();
            })();
        """.trimIndent()
        webView.evaluateJavascript(script, null)
    }

    private inner class MoonBridge {
        @JavascriptInterface
        fun updateAccount(token: String, username: String) {
            if (token.isBlank()) MoonAccountSession.clear(this@MoonAccountActivity)
            else MoonAccountSession.save(this@MoonAccountActivity, token, username)
        }
    }


    private fun linkCurrentMinecraftProfile() {
        if (MoonAccountSession.token(this).isNullOrBlank()) {
            linkMinecraftStatus.text = "Сначала войди или зарегистрируй Moon Account на странице выше."
            return
        }

        val selected = AccountsManager.currentAccount
        if (selected == null) {
            linkMinecraftStatus.text = "Сначала добавь игровой профиль в разделе «Аккаунты» лаунчера. Можно выбрать локальный офлайн-профиль."
            return
        }

        // A Zalith Local account is an offline profile. Save its username separately;
        // it must never be treated as proof of Minecraft ownership.
        if (AccountUtils.isNoLoginRequired(selected)) {
            val offlineName = selected.username.orEmpty().trim()
            if (!offlineName.matches(Regex("^[A-Za-z0-9_]{3,16}$"))) {
                linkMinecraftStatus.text = "Имя офлайн-профиля должно содержать 3–16 латинских букв, цифр или знаков подчёркивания."
                return
            }
            linkMinecraftButton.isEnabled = false
            linkMinecraftStatus.text = "Сохраняем офлайн-профиль $offlineName…"
            MoonAccountSession.linkOfflineMinecraftProfile(this, offlineName) { user, message ->
                linkMinecraftButton.isEnabled = true
                linkMinecraftStatus.text = message ?: "Офлайн-профиль не удалось сохранить."
                if (user != null && currentPath == "/account/" && webView.visibility == View.VISIBLE) {
                    webView.reload()
                }
            }
            return
        }

        if (!AccountUtils.isMicrosoftAccount(selected)) {
            linkMinecraftStatus.text = "Этот профиль использует сторонний сервер авторизации. Сейчас можно привязать локальный офлайн-профиль или Microsoft Minecraft."
            return
        }

        linkMinecraftButton.isEnabled = false
        linkMinecraftStatus.text = "Обновляем Microsoft/Minecraft-сеанс…"
        AccountsManager.performLogin(
            this,
            selected,
            DoneListener { account ->
                val gameToken = account.accessToken.orEmpty()
                if (gameToken.isBlank() || gameToken == "0") {
                    runOnUiThread {
                        linkMinecraftButton.isEnabled = true
                        linkMinecraftStatus.text = "Microsoft не выдал действующий Minecraft-токен. Повтори вход."
                    }
                    return@DoneListener
                }
                MoonAccountSession.linkMinecraftProfile(this, gameToken) { user, message ->
                    linkMinecraftButton.isEnabled = true
                    linkMinecraftStatus.text = message ?: "Не удалось привязать Minecraft-профиль."
                    if (user != null) {
                        val role = user.optString("role")
                        if (role == "owner" || user.optBoolean("creator_badge")) {
                            linkMinecraftStatus.text = (message ?: "Профиль подтверждён.") +
                                "\nРоль создателя NaLune подтверждена сервером."
                        }
                        if (currentPath == "/account/" && webView.visibility == View.VISIBLE) {
                            webView.reload()
                        }
                    }
                }
            },
            ErrorListener { error ->
                runOnUiThread {
                    linkMinecraftButton.isEnabled = true
                    linkMinecraftStatus.text = error.message ?: "Не удалось обновить Microsoft-сеанс."
                }
            }
        )
    }
    private fun showWeb(path: String) {
        currentPath = path
        accountActions.visibility = if (path == "/account/") View.VISIBLE else View.GONE
        consoleView.visibility = View.GONE
        webView.visibility = View.VISIBLE
        pageStatus.visibility = View.VISIBLE
        pageStatus.text = "Открываем Moon Launcher…"
        webView.loadUrl(BASE + path)
    }

    private fun showConsole() {
        if (!adminMode) {
            Toast.makeText(this, "Нет прав администратора", Toast.LENGTH_SHORT).show()
            return
        }
        webView.visibility = View.GONE
        consoleView.visibility = View.VISIBLE
    }

    private fun openPanelTab(tabId: String?) {
        if (!adminMode) return
        pendingTab = tabId
        if (currentPath != "/admin/" || webView.visibility != View.VISIBLE) {
            showWeb("/admin/")
        } else if (tabId != null) {
            val tab = JSONObject.quote(tabId)
            webView.evaluateJavascript(
                        "document.querySelector('[data-tab=' + " + tab + " + ']')?.click();",
                null
            )
        }
    }

    private fun executeCommand() {
        val command = commandInput.text.toString().trim()
        commandInput.setText("")
        if (command.isEmpty()) return
        appendOutput("moon@admin:~$ " + command)
        val normalized = if (command.startsWith("/")) command else "/" + command
        when (normalized.substringBefore(" ").lowercase()) {
            "/help" -> appendOutput(
                "Команды:\n" +
                "/help — список команд\n" +
                "/status — проверить Moon Account и роль\n" +
                "/refresh — повторно проверить права администратора\n" +
                "/version — версия лаунчера\n" +
                "/device — Android и ABI устройства\n" +
                "/panel — открыть панель публикаций\n" +
                "/news — форма публикации новости\n" +
                "/catalog — форма добавления материала\n" +
                "/release — форма публикации APK\n" +
                "/versions — управление версиями Minecraft\n" +
                "/account — профиль Moon Account\n" +
                "/clear — очистить вывод\n" +
                "/logout — завершить сеанс Moon Account"
            )
            "/status" -> MoonAccountSession.fetchProfile(this) { user ->
                if (user == null) appendOutput("Ошибка: сессия не подтверждена сервером.")
                else {
                    val permissions = user.optJSONObject("permissions")
                    appendOutput(
                        "Аккаунт: " + user.optString("username") + "\n" +
                        "Роль: " + user.optString("role_label", user.optString("role")) + "\n" +
                        "Minecraft: " + user.optString("minecraft_username", "не привязан") + "\n" +
                        "Админ-консоль: " + if (permissions?.optBoolean("admin_console") == true) "разрешена" else "запрещена"
                    )
                }
            }
            "/refresh" -> MoonAccountSession.refreshAdminAccess(this) { allowed ->
                appendOutput(if (allowed) "Сервер подтвердил права администратора." else "Сервер не подтвердил права. Консоль закрыта.")
                if (!allowed) {
                    adminMode = false
                    tabs.visibility = View.GONE
                    showWeb("/account/")
                }
            }
            "/version" -> appendOutput("Moon Launcher " + BuildConfig.VERSION_NAME + " · " + BuildConfig.APPLICATION_ID)
            "/device" -> appendOutput(
                "Android " + Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")\nABI: " + Build.SUPPORTED_ABIS.joinToString()
            )
            "/panel" -> openPanelTab(null)
            "/news" -> openPanelTab("newsForm")
            "/catalog" -> openPanelTab("catalogForm")
            "/release" -> openPanelTab("releaseForm")
            "/versions" -> openPanelTab("versionsForm")
            "/account" -> showWeb("/account/")
            "/clear" -> consoleText.text = ""
            "/logout" -> {
                MoonAccountSession.logout(this)
                adminMode = false
                tabs.visibility = View.GONE
                appendOutput("Сеанс завершён.")
                showWeb("/account/")
            }
            else -> appendOutput("Неизвестная команда. Введи /help.")
        }
    }

    private fun appendOutput(message: String) {
        if (!::consoleText.isInitialized) return
        consoleText.append("\n" + message + "\n")
    }

    private fun makeButton(label: String, action: () -> Unit): Button =
        Button(this).apply {
            text = label
            isAllCaps = false
            textSize = 13f
            setTextColor(Color.WHITE)
            background = rounded(Color.rgb(75, 58, 135), Color.rgb(144, 120, 230))
            setOnClickListener { action() }
        }

    private fun rounded(fill: Int, stroke: Int): GradientDrawable =
        GradientDrawable().apply {
            setColor(fill)
            cornerRadius = dp(10).toFloat()
            setStroke(dp(1), stroke)
        }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density + 0.5f).toInt()

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (::webView.isInitialized && webView.visibility == View.VISIBLE && webView.canGoBack()) {
            webView.goBack()
        } else {
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        if (::webView.isInitialized) {
            webView.removeJavascriptInterface("MoonLauncherBridge")
            webView.stopLoading()
            webView.destroy()
        }
        super.onDestroy()
    }
}
KOTLIN

python3 - "$MODULE/src/main/java/com/movtery/zalithlauncher/ui/fragment/AccountFragment.kt" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
imports = [
    "import android.content.Intent",
    "import android.graphics.drawable.GradientDrawable",
    "import android.widget.LinearLayout",
    "import android.widget.TextView",
    "import androidx.constraintlayout.widget.ConstraintLayout",
    "import com.movtery.zalithlauncher.account.MoonAccountSession",
    "import com.movtery.zalithlauncher.ui.activity.MoonAccountActivity",
]
anchor = "import android.annotation.SuppressLint\n"
if not all(line in text for line in imports):
    if anchor not in text:
        raise SystemExit("Could not locate AccountFragment import block.")
    text = text.replace(anchor, anchor + "\n".join(line for line in imports if line not in text) + "\n", 1)

field_anchor = "    private lateinit var mProgressDialog: AlertDialog\n"
if "private var moonAdminRow" not in text:
    if field_anchor not in text:
        raise SystemExit("Could not locate AccountFragment fields.")
    text = text.replace(field_anchor, field_anchor + "    private var moonAdminRow: View? = null\n\n", 1)

insert_anchor = "        setupMoonAccountEntry()\n        refreshMoonAdminVisibility()\n        ensureMoonAuthServer()\n        reloadAccounts()\n        refreshOtherServer()\n"
methods = '''
        setupMoonAccountEntry()
        refreshMoonAdminVisibility()
        reloadAccounts()
        refreshOtherServer()
'''
if "setupMoonAccountEntry()" not in text:
    if text.count(insert_anchor) != 1:
        raise SystemExit("Could not locate AccountFragment initialization point.")
    text = text.replace(insert_anchor, methods, 1)

helper = '''
    private fun setupMoonAccountEntry() {
        val context = requireContext()
        val density = resources.displayMetrics.density
        fun dp(value: Int) = (value * density + 0.5f).toInt()

        val card = LinearLayout(context).apply {
            id = View.generateViewId()
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(6), dp(10), dp(6))
            background = GradientDrawable().apply {
                setColor(Color.rgb(25, 20, 48))
                cornerRadius = dp(12).toFloat()
                setStroke(dp(1), Color.rgb(105, 83, 171))
            }
        }

        fun addEntry(title: String, subtitle: String, action: () -> Unit): View {
            val row = LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                isClickable = true
                isFocusable = true
                setBackgroundResource(android.R.drawable.list_selector_background)
                setPadding(dp(8), dp(8), dp(8), dp(8))
            }
            row.addView(TextView(context).apply {
                text = title
                textSize = 14f
                setTextColor(Color.rgb(245, 241, 255))
                typeface = Typeface.DEFAULT_BOLD
            })
            row.addView(TextView(context).apply {
                text = subtitle
                textSize = 11f
                setTextColor(Color.rgb(185, 176, 215))
                setPadding(0, dp(2), 0, 0)
            })
            row.setOnClickListener { action() }
            card.addView(row)
            return row
        }

        addEntry("Moon Account", "Вход и регистрация по логину и паролю") {
            startActivity(Intent(context, MoonAccountActivity::class.java).putExtra(
                MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT
            ))
        }
        moonAdminRow = addEntry("Консоль администратора", "Управление проектом Moon Launcher") {
            startActivity(Intent(context, MoonAccountActivity::class.java).putExtra(
                MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ADMIN
            ))
        }.apply { visibility = View.GONE }

        val menu = binding.accountMenu
        if (menu.findViewById<View>(card.id) != null) return
        val cardParams = ConstraintLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT
        ).apply {
            topToBottom = binding.accountTypeLayout.id
            startToStart = ConstraintLayout.LayoutParams.PARENT_ID
            endToEnd = ConstraintLayout.LayoutParams.PARENT_ID
            topMargin = dp(8)
            marginStart = dp(12)
            marginEnd = dp(8)
        }
        menu.addView(card, cardParams)

        val recyclerParams = binding.accountsRecycler.layoutParams as ConstraintLayout.LayoutParams
        recyclerParams.topToBottom = card.id
        binding.accountsRecycler.layoutParams = recyclerParams
    }

    private fun refreshMoonAdminVisibility() {
        val row = moonAdminRow ?: return
        if (!isAdded) {
            row.visibility = View.GONE
            return
        }
        MoonAccountSession.refreshAdminAccess(requireContext()) { allowed ->
            if (isAdded && view != null) {
                row.visibility = if (allowed) View.VISIBLE else View.GONE
            }
        }
    }

    override fun onResume() {
        super.onResume()
        refreshMoonAdminVisibility()
    }

'''
if "private fun setupMoonAccountEntry()" not in text:
    const_marker = "    /** Adds Moon's Yggdrasil endpoint to the built-in external-account providers. */
    private fun ensureMoonAuthServer() {
        runCatching {
            val config = if (mOtherServerConfigFile.exists()) {
                Tools.GLOBAL_GSON.fromJson(
                    Tools.read(mOtherServerConfigFile.absolutePath),
                    Servers::class.java
                ) ?: Servers()
            } else {
                Servers()
            }
            val servers = config.server ?: ArrayList()
            val moonBase = "https://moon-launcher.pages.dev/api/yggdrasil"
            if (servers.none { it.baseUrl?.trimEnd('/') == moonBase }) {
                val moon = Server().apply {
                    serverName = "Moon Account"
                    baseUrl = moonBase
                    register = "https://moon-launcher.pages.dev/account/"
                }
                servers.add(0, moon)
                config.server = servers
                Tools.write(
                    mOtherServerConfigFile.absolutePath,
                    Tools.GLOBAL_GSON.toJson(config, Servers::class.java)
                )
            }
        }.onFailure { error ->
            Logging.e("Moon Account", "Could not register Moon Yggdrasil provider.", error)
        }
    }

    private fun reloadRecyclerView() {\n"
    if text.count(const_marker) != 1:
        raise SystemExit("Could not locate AccountFragment method insertion point.")
    text = text.replace(const_marker, helper + const_marker, 1)

path.write_text(text, encoding="utf-8")
print("Moon Account entry moved to the Account section.")
PY

python3 - "$MODULE/src/main/AndroidManifest.xml" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
marker = '''        <activity
            android:name="com.movtery.zalithlauncher.ui.activity.SplashActivity"'''
entry = '''        <activity
            android:name="com.movtery.zalithlauncher.ui.activity.MoonAccountActivity"
            android:exported="false"
            android:configChanges="keyboardHidden|orientation|screenSize|smallestScreenSize|screenLayout" />
'''
if "com.movtery.zalithlauncher.ui.activity.MoonAccountActivity" not in text:
    if text.count(marker) != 1:
        raise SystemExit("Could not locate SplashActivity insertion point in AndroidManifest.xml.")
    text = text.replace(marker, entry + marker, 1)
path.write_text(text, encoding="utf-8")
print("Moon Account activity registered in AndroidManifest.xml.")
PY

echo "Moon Account and protected Android admin console sources installed."
