#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"

mkdir -p "$JAVA/ui/activity"

cat > "$JAVA/ui/activity/MoonCatalogActivity.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.activity

import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
import android.widget.Button
import android.widget.EditText
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AlertDialog
import androidx.core.widget.addTextChangedListener
import androidx.appcompat.app.AppCompatActivity
import androidx.recyclerview.widget.GridLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.movtery.zalithlauncher.account.MoonAccountSession
import org.json.JSONObject
import java.io.DataOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * Fully native Moon community library. Catalog data comes from the Moon API,
 * while cards, search, categories, downloads and publishing controls are Android views.
 * No WebView or embedded website is used on this screen.
 */
class MoonCatalogActivity : AppCompatActivity() {
    companion object {
        private const val BASE = "https://moon-launcher.pages.dev"
        private const val PREFS = "moon_catalog_ui"
        private const val PREF_CATEGORY = "last_category"
        private const val CACHE_TTL_MS = 45_000L
    }

    private data class Category(val id: String, val title: String, val icon: String)
    private data class CatalogSnapshot(
        val items: List<JSONObject>,
        val uploadEnabled: Boolean,
        val linkPublishEnabled: Boolean,
        val uploadMessage: String,
        val savedAt: Long
    )

    private val categories = listOf(
        Category("", "Все", "✦"),
        Category("mods", "Моды", "◇"),
        Category("modpacks", "Модпаки", "▦"),
        Category("resource-packs", "Ресурсы", "▧"),
        Category("shaders", "Шейдеры", "◉"),
        Category("builds", "Сборки", "▣"),
        Category("layouts", "Управление", "⌘"),
        Category("skins", "Скины", "◈"),
        Category("customization", "Темы", "✧")
    )

    private val io = Executors.newFixedThreadPool(2)
    private val requestSequence = AtomicInteger(0)
    private val cacheLock = Any()
    private val catalogCache = LinkedHashMap<String, CatalogSnapshot>()
    private val main = Handler(Looper.getMainLooper())
    private var selectedCategory = ""
    private var query = ""
    private var uploadEnabled = false
    private val items = ArrayList<JSONObject>()
    private lateinit var adapter: CatalogAdapter
    private lateinit var status: TextView
    private lateinit var uploadNotice: TextView
    private lateinit var search: EditText
    private lateinit var publishButton: Button
    private lateinit var refreshButton: Button
    private lateinit var progress: ProgressBar
    private lateinit var grid: RecyclerView
    private val searchRunnable = Runnable { loadCatalog() }

    private val chooseUploadFile = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) preparePublish(uri)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        selectedCategory = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getString(PREF_CATEGORY, "").orEmpty()
        buildInterface()
        loadCatalog()
    }

    private fun buildInterface() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xFF090916.toInt())
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(18), dp(12), dp(18), dp(12))
            background = gradient(0xFF211A45.toInt(), 0xFF11182F.toInt(), 18)
        }
        header.addView(text("☾", 28f, 0xFFB9A5FF.toInt(), true).apply {
            gravity = Gravity.CENTER
        }, LinearLayout.LayoutParams(dp(42), dp(46)))
        val brand = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        brand.addView(text("MOON CATALOG", 17f, 0xFFF4F0FF.toInt(), true))
        brand.addView(text("COMMUNITY LIBRARY", 9f, 0xFFAA9CCF.toInt(), true))
        header.addView(brand, LinearLayout.LayoutParams(0, -2, 1f))
        header.addView(makeButton("Аккаунт", true) {
            startActivity(Intent(this, MoonAccountActivity::class.java)
                .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
        }, LinearLayout.LayoutParams(dp(94), dp(40)))
        header.addView(makeButton("Назад", true) { finish() },
            LinearLayout.LayoutParams(dp(82), dp(40)).apply { marginStart = dp(8) })
        root.addView(header, LinearLayout.LayoutParams(-1, dp(68)).apply {
            setMargins(dp(12), dp(12), dp(12), dp(10))
        })

        val hero = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(15), dp(18), dp(16))
            background = gradient(0xFF29204F.toInt(), 0xFF151B38.toInt(), 18)
        }
        hero.addView(text("ТВОЯ СЛЕДУЮЩАЯ СБОРКА НАЧИНАЕТСЯ ЗДЕСЬ", 10f, 0xFFB9A5FF.toInt(), true))
        hero.addView(text("Открой новые возможности Minecraft", 21f, 0xFFF4F0FF.toInt(), true).apply {
            setPadding(0, dp(5), 0, dp(4))
        })
        hero.addView(text(
            "Моды, модпаки, шейдеры, ресурспаки, готовые сборки и пресеты сообщества Moon.",
            12f, 0xFFB9B5CC.toInt(), false
        ))
        root.addView(hero, LinearLayout.LayoutParams(-1, -2).apply {
            setMargins(dp(12), 0, dp(12), dp(12))
        })

        search = EditText(this).apply {
            hint = "Поиск по названию, описанию или версии…"
            setHintTextColor(0xFF817B9B.toInt())
            setTextColor(0xFFF4F0FF.toInt())
            textSize = 14f
            setSingleLine(true)
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            setPadding(dp(15), 0, dp(15), 0)
            background = gradient(0xFF17162A.toInt(), 0xFF282443.toInt(), 14)
        }
        root.addView(search, LinearLayout.LayoutParams(-1, dp(48)).apply {
            setMargins(dp(12), 0, dp(12), dp(10))
        })
        search.addTextChangedListener(object : android.text.TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                query = s?.toString()?.trim().orEmpty()
                main.removeCallbacks(searchRunnable)
                main.postDelayed(searchRunnable, 320)
            }
            override fun afterTextChanged(s: android.text.Editable?) = Unit
        })
        search.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_SEARCH) {
                main.removeCallbacks(searchRunnable)
                loadCatalog()
                true
            } else false
        }

        val categoryScroll = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            clipToPadding = false
            setPadding(dp(12), 0, dp(12), 0)
        }
        val categoryRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        categories.forEach { category ->
            val chip = makeButton(category.icon + "  " + category.title, category.id == selectedCategory) {
                selectedCategory = category.id
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putString(PREF_CATEGORY, selectedCategory).apply()
                updateCategoryButtons(categoryRow)
                loadCatalog()
            }
            chip.tag = category.id
            categoryRow.addView(chip, LinearLayout.LayoutParams(-2, dp(38)).apply {
                marginEnd = dp(7)
            })
        }
        categoryScroll.addView(categoryRow)
        root.addView(categoryScroll, LinearLayout.LayoutParams(-1, dp(48)))

        uploadNotice = text("", 11f, 0xFFFFD49A.toInt(), false).apply {
            setPadding(dp(12), dp(8), dp(12), dp(8))
            visibility = View.GONE
            background = gradient(0xFF302316.toInt(), 0xFF251B20.toInt(), 10)
        }
        root.addView(uploadNotice, LinearLayout.LayoutParams(-1, -2).apply {
            setMargins(dp(12), dp(3), dp(12), dp(4))
        })

        val statusRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(8), dp(14), dp(4))
        }
        status = text("Загрузка каталога…", 12f, 0xFFB6B1C9.toInt(), false)
        statusRow.addView(status, LinearLayout.LayoutParams(0, -2, 1f))
        progress = ProgressBar(this).apply {
            isIndeterminate = true
            indeterminateTintList = android.content.res.ColorStateList.valueOf(0xFF9B83FF.toInt())
            visibility = View.GONE
        }
        statusRow.addView(progress, LinearLayout.LayoutParams(dp(22), dp(22)))
        refreshButton = makeButton("↻", true) { loadCatalog() }
        statusRow.addView(refreshButton, LinearLayout.LayoutParams(dp(44), dp(36)).apply {
            marginStart = dp(8)
        })
        root.addView(statusRow, LinearLayout.LayoutParams(-1, dp(48)))

        grid = RecyclerView(this).apply {
            clipToPadding = false
            setPadding(dp(12), dp(6), dp(12), dp(12))
            layoutManager = GridLayoutManager(this@MoonCatalogActivity,
                if (resources.configuration.screenWidthDp >= 720) 2 else 1)
            itemAnimator = null
            setHasFixedSize(true)
            setItemViewCacheSize(8)
        }
        adapter = CatalogAdapter { item -> downloadItem(item) }
        grid.adapter = adapter
        root.addView(grid, LinearLayout.LayoutParams(-1, 0, 1f))

        val bottom = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(8), dp(12), dp(8))
            background = gradient(0xFF121222.toInt(), 0xFF17152B.toInt(), 14)
        }
        bottom.addView(text("MOON COMMUNITY  ·  НОВЫЕ МАТЕРИАЛЫ ПРОХОДЯТ ПРОВЕРКУ", 9f,
            0xFF8F89AA.toInt(), true), LinearLayout.LayoutParams(0, -2, 1f))
        publishButton = makeButton("＋  Опубликовать", false) { startPublish() }
        bottom.addView(publishButton, LinearLayout.LayoutParams(dp(150), dp(42)))
        root.addView(bottom, LinearLayout.LayoutParams(-1, dp(60)))

        setContentView(root)
    }

    private fun updateCategoryButtons(row: LinearLayout) {
        for (index in 0 until row.childCount) {
            val child = row.getChildAt(index) as? Button ?: continue
            val id = child.tag as? String ?: ""
            child.background = gradient(
                if (id == selectedCategory) 0xFF6653B9.toInt() else 0xFF1B1A30.toInt(),
                if (id == selectedCategory) 0xFFAA97FF.toInt() else 0xFF34304E.toInt(),
                18
            )
            child.setTextColor(if (id == selectedCategory) 0xFFFFFFFF.toInt() else 0xFFCEC8E4.toInt())
        }
    }

    private fun loadCatalog() {
        val requestId = requestSequence.incrementAndGet()
        val requestedCategory = selectedCategory
        val requestedQuery = query
        val cacheKey = requestedCategory + "|" + requestedQuery
        val cached = synchronized(cacheLock) {
            catalogCache[cacheKey]?.takeIf {
                System.currentTimeMillis() - it.savedAt <= CACHE_TTL_MS
            }
        }
        setLoading(true)

        // Show a recent result immediately while the network refresh runs.
        if (cached != null) {
            main.post {
                if (requestId != requestSequence.get() || isFinishing || isDestroyed) return@post
                applyCatalogSnapshot(cached, refreshing = true)
            }
        }

        io.execute {
            if (requestId != requestSequence.get()) return@execute
            var connection: HttpURLConnection? = null
            try {
                val url = BASE + "/api/catalog?limit=60" +
                    (if (requestedCategory.isNotEmpty()) "&type=" + enc(requestedCategory) else "") +
                    (if (requestedQuery.isNotEmpty()) "&q=" + enc(requestedQuery) else "")
                val activeConnection = URL(url).openConnection() as HttpURLConnection
                connection = activeConnection
                activeConnection.requestMethod = "GET"
                activeConnection.connectTimeout = 10_000
                activeConnection.readTimeout = 15_000
                activeConnection.setRequestProperty("Accept", "application/json")
                activeConnection.setRequestProperty("Cache-Control", "no-store")
                val code = activeConnection.responseCode
                val body = (if (code in 200..299) activeConnection.inputStream else activeConnection.errorStream)
                    ?.bufferedReader()?.use { it.readText() }.orEmpty()
                val data = JSONObject(body)
                if (code !in 200..299 || (data.has("ok") && !data.optBoolean("ok"))) {
                    val message = data.optString("message").ifBlank { data.optString("error") }
                    throw IllegalStateException(message.ifBlank { "Каталог временно недоступен." })
                }

                val result = ArrayList<JSONObject>()
                val array = data.optJSONArray("items") ?: org.json.JSONArray()
                for (i in 0 until array.length()) array.optJSONObject(i)?.let(result::add)
                val canUpload = data.optBoolean("upload_enabled", data.optBoolean("storage_available", false))
                val canPublishLink = data.optBoolean("link_publish_enabled", true)
                val uploadMessage = data.optString("upload_message").ifBlank {
                    "Прямая загрузка файлов пока отключена. Но можно отправлять ссылки на проекты Modrinth, CurseForge, GitHub, MediaFire и Dropbox — они появятся в каталоге после проверки модератором."
                }
                val snapshot = CatalogSnapshot(result, canUpload, canPublishLink, uploadMessage, System.currentTimeMillis())

                synchronized(cacheLock) {
                    catalogCache[cacheKey] = snapshot
                    while (catalogCache.size > 12) {
                        val iterator = catalogCache.entries.iterator()
                        if (iterator.hasNext()) {
                            iterator.next()
                            iterator.remove()
                        } else break
                    }
                }

                main.post {
                    if (requestId != requestSequence.get() || isFinishing || isDestroyed) return@post
                    applyCatalogSnapshot(snapshot)
                    setLoading(false)
                }
            } catch (error: Exception) {
                main.post {
                    if (requestId != requestSequence.get() || isFinishing || isDestroyed) return@post
                    setLoading(false)
                    if (cached != null) {
                        applyCatalogSnapshot(cached)
                        status.text = "Показан сохранённый список · сервер временно недоступен"
                    } else {
                        status.text = error.message ?: "Не удалось загрузить каталог."
                        uploadNotice.visibility = View.VISIBLE
                        uploadNotice.text = "Не удалось связаться с каталогом Moon. Проверь подключение и нажми обновить."
                    }
                }
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun applyCatalogSnapshot(snapshot: CatalogSnapshot, refreshing: Boolean = false) {
        uploadEnabled = snapshot.uploadEnabled
        items.clear()
        items.addAll(snapshot.items)
        adapter.submit(snapshot.items)
        status.text = when {
            snapshot.items.isEmpty() -> if (query.isNotBlank()) "По запросу «$query» ничего не найдено. Попробуй другое название, версию или категорию." else "Пока нет одобренных материалов. Опубликуй ссылку — после проверки она появится здесь."
            refreshing -> snapshot.items.size.toString() + " материалов · обновляем…"
            else -> snapshot.items.size.toString() + " материалов в библиотеке Moon"
        }
        uploadNotice.visibility = if (uploadEnabled) View.GONE else View.VISIBLE
        uploadNotice.text = if (uploadEnabled) "" else snapshot.uploadMessage
        val canPublish = uploadEnabled || snapshot.linkPublishEnabled
        publishButton.isEnabled = canPublish
        publishButton.alpha = if (canPublish) 1f else 0.48f
        if (!uploadEnabled && snapshot.linkPublishEnabled) {
            uploadNotice.text = snapshot.uploadMessage + " Ссылки можно публиковать уже сейчас."
        }
        linkPublishEnabled = snapshot.linkPublishEnabled
    }

    private var linkPublishEnabled = true

    private fun startPublish() {
        if (MoonAccountSession.token(this).isNullOrBlank()) {
            Toast.makeText(this, "Сначала войди в Moon Account.", Toast.LENGTH_LONG).show()
            startActivity(Intent(this, MoonAccountActivity::class.java)
                .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
            return
        }
        when {
            uploadEnabled -> chooseUploadFile.launch(arrayOf("*/*"))
            linkPublishEnabled -> preparePublishLink()
            else -> Toast.makeText(this, "Публикация пока недоступна.", Toast.LENGTH_LONG).show()
        }
    }

    private fun preparePublishLink() {
        val form = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(12), dp(18), 0)
        }
        val title = EditText(this).apply {
            hint = "Название материала"
            setSingleLine(true)
        }
        val sourceUrl = EditText(this).apply {
            hint = "HTTPS-ссылка на Modrinth / CurseForge / GitHub"
            setSingleLine(true)
            inputType = android.text.InputType.TYPE_CLASS_TEXT or android.text.InputType.TYPE_TEXT_VARIATION_URI
        }
        val description = EditText(this).apply {
            hint = "Краткое описание"
            minLines = 2
            maxLines = 4
        }
        val category = android.widget.Spinner(this).apply {
            adapter = android.widget.ArrayAdapter(this@MoonCatalogActivity,
                android.R.layout.simple_spinner_dropdown_item,
                categories.drop(1).map { it.title })
        }
        form.addView(title)
        form.addView(sourceUrl)
        form.addView(description)
        form.addView(category)
        AlertDialog.Builder(this)
            .setTitle("Добавить ссылку в Moon Catalog")
            .setMessage("Ссылка появится в общем каталоге после проверки администратором Moon.")
            .setView(form)
            .setNegativeButton("Отмена", null)
            .setPositiveButton("Отправить на проверку") { _, _ ->
                publishExternalLink(
                    title.text.toString().trim(),
                    sourceUrl.text.toString().trim(),
                    description.text.toString().trim(),
                    categories.drop(1).getOrNull(category.selectedItemPosition)?.id ?: "other"
                )
            }.show()
    }

    private fun publishExternalLink(title: String, sourceUrl: String, description: String, category: String) {
        if (title.length < 3 || sourceUrl.isBlank()) {
            Toast.makeText(this, "Укажи название и ссылку.", Toast.LENGTH_SHORT).show()
            return
        }
        val token = MoonAccountSession.token(this) ?: run {
            Toast.makeText(this, "Войди в Moon Account.", Toast.LENGTH_SHORT).show()
            return
        }
        setLoading(true)
        io.execute {
            var connection: HttpURLConnection? = null
            try {
                val activeConnection = URL(BASE + "/api/catalog").openConnection() as HttpURLConnection
                connection = activeConnection
                activeConnection.requestMethod = "POST"
                activeConnection.connectTimeout = 12_000
                activeConnection.readTimeout = 20_000
                activeConnection.doOutput = true
                activeConnection.setRequestProperty("Authorization", "Bearer " + token)
                activeConnection.setRequestProperty("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8")
                activeConnection.setRequestProperty("Accept", "application/json")
                val fields = listOf(
                    "title" to title,
                    "type" to category,
                    "description" to description,
                    "source_launcher" to "moon",
                    "download_url" to sourceUrl
                )
                val body = fields.joinToString("&") { enc(it.first) + "=" + enc(it.second) }
                activeConnection.outputStream.use { it.write(body.toByteArray(Charsets.UTF_8)) }
                val code = activeConnection.responseCode
                val response = (if (code in 200..299) activeConnection.inputStream else activeConnection.errorStream)
                    ?.bufferedReader()?.use { it.readText() }.orEmpty()
                val json = JSONObject(response)
                if (code !in 200..299 || !json.optBoolean("ok")) {
                    throw IllegalStateException(json.optString("message").ifBlank {
                        json.optString("error").ifBlank { "Ссылка не принята каталогом." }
                    })
                }
                main.post {
                    setLoading(false)
                    Toast.makeText(this, json.optString("message", "Ссылка отправлена на проверку."), Toast.LENGTH_LONG).show()
                    loadCatalog()
                }
            } catch (error: Exception) {
                main.post {
                    setLoading(false)
                    Toast.makeText(this, error.message ?: "Не удалось опубликовать ссылку.", Toast.LENGTH_LONG).show()
                }
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun preparePublish(uri: Uri) {
        if (!uploadEnabled) return
        val name = fileName(uri)
        val form = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(12), dp(18), 0)
        }
        val title = EditText(this).apply {
            hint = "Название материала"
            setText(name.substringBeforeLast('.', name))
            setSingleLine(true)
        }
        val description = EditText(this).apply {
            hint = "Краткое описание"
            minLines = 2
            maxLines = 4
        }
        val category = android.widget.Spinner(this).apply {
            adapter = android.widget.ArrayAdapter(this@MoonCatalogActivity,
                android.R.layout.simple_spinner_dropdown_item,
                categories.drop(1).map { it.title })
        }
        form.addView(title)
        form.addView(description)
        form.addView(category)
        AlertDialog.Builder(this)
            .setTitle("Публикация в Moon Catalog")
            .setView(form)
            .setNegativeButton("Отмена", null)
            .setPositiveButton("Отправить на проверку") { _, _ ->
                publishFile(uri, title.text.toString().trim(), description.text.toString().trim(),
                    categories.drop(1).getOrNull(category.selectedItemPosition)?.id ?: "other")
            }.show()
    }

    private fun publishFile(uri: Uri, title: String, description: String, category: String) {
        if (title.isBlank()) {
            Toast.makeText(this, "Укажи название материала.", Toast.LENGTH_SHORT).show()
            return
        }
        val token = MoonAccountSession.token(this) ?: run {
            Toast.makeText(this, "Войди в Moon Account.", Toast.LENGTH_SHORT).show()
            return
        }
        setLoading(true)
        io.execute {
            try {
                val boundary = "MoonCatalog" + System.currentTimeMillis()
                val connection = URL(BASE + "/api/catalog").openConnection() as HttpURLConnection
                connection.requestMethod = "POST"
                connection.connectTimeout = 15_000
                connection.readTimeout = 60_000
                connection.doOutput = true
                connection.setRequestProperty("Authorization", "Bearer " + token)
                connection.setRequestProperty("Content-Type", "multipart/form-data; boundary=" + boundary)
                connection.setRequestProperty("Accept", "application/json")
                val output = DataOutputStream(connection.outputStream)
                fun field(key: String, value: String) {
                    output.writeBytes("--" + boundary + "\r\n")
                    output.writeBytes("Content-Disposition: form-data; name=\"" + key + "\"\r\n\r\n")
                    output.write(value.toByteArray(Charsets.UTF_8))
                    output.writeBytes("\r\n")
                }
                field("title", title)
                field("description", description)
                field("category", category)
                field("source_launcher", "moon")
                field("minecraft_versions", "")
                output.writeBytes("--" + boundary + "\r\n")
                output.writeBytes("Content-Disposition: form-data; name=\"file\"; filename=\"" +
                    nameSafe(fileName(uri)) + "\"\r\n")
                output.writeBytes("Content-Type: application/octet-stream\r\n\r\n")
                contentResolver.openInputStream(uri).use { input ->
                    if (input == null) throw IllegalStateException("Не удалось открыть выбранный файл.")
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                    }
                }
                output.writeBytes("\r\n--" + boundary + "--\r\n")
                output.flush()
                output.close()
                val code = connection.responseCode
                val response = (if (code in 200..299) connection.inputStream else connection.errorStream)
                    ?.bufferedReader()?.use { it.readText() }.orEmpty()
                connection.disconnect()
                val json = JSONObject(response)
                if (code !in 200..299 || (json.has("ok") && !json.optBoolean("ok"))) {
                    val message = json.optString("message").ifBlank { json.optString("error") }
                    throw IllegalStateException(message.ifBlank { "Публикация не принята сервером." })
                }
                main.post {
                    setLoading(false)
                    Toast.makeText(this, json.optString("message", "Материал отправлен на проверку."),
                        Toast.LENGTH_LONG).show()
                    loadCatalog()
                }
            } catch (error: Exception) {
                main.post {
                    setLoading(false)
                    Toast.makeText(this, error.message ?: "Не удалось опубликовать файл.", Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    private fun downloadItem(item: JSONObject) {
        val id = item.optString("id")
        if (id.isBlank()) return
        val downloadUri = Uri.parse(BASE + "/api/catalog/" + enc(id) + "/download")
        if (item.optBoolean("external_link")) {
            try {
                startActivity(Intent(Intent.ACTION_VIEW, downloadUri))
            } catch (error: Exception) {
                Toast.makeText(this, error.message ?: "Не удалось открыть источник.", Toast.LENGTH_LONG).show()
            }
            return
        }
        val filename = nameSafe(item.optString("file_name", item.optString("title", "moon-item.zip")))
        try {
            val request = DownloadManager.Request(downloadUri)
                .setTitle(item.optString("title", filename))
                .setDescription("Moon Catalog · загрузка материала")
                .setMimeType(item.optString("mime_type", "application/octet-stream"))
                .setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                .setAllowedOverMetered(true)
                .setAllowedOverRoaming(false)
                .setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, "Moon Catalog/" + filename)
            val manager = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            manager.enqueue(request)
            Toast.makeText(this, "Загрузка добавлена в очередь.", Toast.LENGTH_SHORT).show()
        } catch (error: Exception) {
            Toast.makeText(this, error.message ?: "Не удалось начать загрузку.", Toast.LENGTH_LONG).show()
        }
    }

    private fun setLoading(loading: Boolean) {
        progress.visibility = if (loading) View.VISIBLE else View.GONE
        refreshButton.isEnabled = !loading
    }

    private fun fileName(uri: Uri): String {
        var result = "moon-upload.zip"
        contentResolver.query(uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME),
            null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME)
                if (index >= 0) result = cursor.getString(index) ?: result
            }
        }
        return result
    }

    private fun nameSafe(value: String): String =
        value.replace(Regex("[^A-Za-z0-9._ -]"), "_").take(96).ifBlank { "moon-item.zip" }

    private fun enc(value: String): String = URLEncoder.encode(value, "UTF-8")

    private fun text(value: String, size: Float, color: Int, bold: Boolean): TextView =
        TextView(this).apply {
            text = value
            textSize = size
            setTextColor(color)
            if (bold) typeface = android.graphics.Typeface.DEFAULT_BOLD
        }

    private fun makeButton(label: String, secondary: Boolean, action: () -> Unit): Button =
        Button(this).apply {
            text = label
            isAllCaps = false
            textSize = 11f
            setTextColor(if (secondary) 0xFFE7E0FF.toInt() else 0xFFFFFFFF.toInt())
            background = gradient(
                if (secondary) 0xFF25213F.toInt() else 0xFF7259C7.toInt(),
                if (secondary) 0xFF454064.toInt() else 0xFFAA95FF.toInt(),
                12
            )
            setOnClickListener { action() }
        }

    private fun gradient(start: Int, end: Int, radius: Int): android.graphics.drawable.GradientDrawable =
        android.graphics.drawable.GradientDrawable(
            android.graphics.drawable.GradientDrawable.Orientation.LEFT_RIGHT,
            intArrayOf(start, end)
        ).apply {
            cornerRadius = dp(radius).toFloat()
            setStroke(dp(1), if (start == end) 0xFF36314F.toInt() else 0x665D50A4)
        }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density + 0.5f).toInt()

    private inner class CatalogAdapter(
        private val onDownload: (JSONObject) -> Unit
    ) : RecyclerView.Adapter<CatalogAdapter.Holder>() {
        private val data = ArrayList<JSONObject>()

        fun submit(values: List<JSONObject>) {
            data.clear()
            data.addAll(values)
            notifyDataSetChanged()
        }

        override fun onCreateViewHolder(parent: ViewGroup, viewType: Int): Holder {
            val card = LinearLayout(this@MoonCatalogActivity).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(15), dp(14), dp(15), dp(14))
                background = gradient(0xFF17162C.toInt(), 0xFF211D3A.toInt(), 16)
            }
            return Holder(card)
        }

        override fun onBindViewHolder(holder: Holder, position: Int) {
            val item = data[position]
            val category = item.optString("category")
            holder.bind(item, categoryTitle(category)) { onDownload(item) }
        }

        override fun getItemCount(): Int = data.size

        inner class Holder(private val card: LinearLayout) : RecyclerView.ViewHolder(card) {
            fun bind(item: JSONObject, category: String, onDownload: () -> Unit) {
                card.removeAllViews()
                val top = LinearLayout(this@MoonCatalogActivity).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                }
                val icon = TextView(this@MoonCatalogActivity).apply {
                    text = categoryIcon(item.optString("category"))
                    textSize = 22f
                    gravity = Gravity.CENTER
                    setTextColor(0xFFBBA8FF.toInt())
                    background = gradient(0xFF2D2451.toInt(), 0xFF1A2547.toInt(), 12)
                }
                top.addView(icon, LinearLayout.LayoutParams(dp(48), dp(48)))
                val categoryView = TextView(this@MoonCatalogActivity).apply {
                    text = category.uppercase()
                    textSize = 10f
                    setTextColor(0xFFB9A5FF.toInt())
                    typeface = android.graphics.Typeface.DEFAULT_BOLD
                    setPadding(dp(10), 0, 0, 0)
                }
                top.addView(categoryView)
                card.addView(top)
                card.addView(text(item.optString("title", "Без названия"), 17f, 0xFFF4F0FF.toInt(), true)
                    .apply { setPadding(0, dp(11), 0, dp(5)) })
                card.addView(text(item.optString("description", "Без описания"),
                    12f, 0xFFB7B2C8.toInt(), false).apply { maxLines = 3 })
                val meta = listOf(
                    item.optString("minecraft_versions").ifBlank { "Версии не указаны" },
                    sourceTitle(item.optString("source_launcher")),
                    fileSize(item.optLong("file_size")),
                    "Загрузок: " + item.optInt("downloads")
                ).filter { it.isNotBlank() }.joinToString("  ·  ")
                card.addView(text(meta, 10f, 0xFF8F89AA.toInt(), false)
                    .apply { setPadding(0, dp(11), 0, dp(11)) })
                val download = makeButton(if (item.optBoolean("external_link")) "↗  Открыть источник" else "↓  Скачать материал", false, onDownload)
                card.addView(download, LinearLayout.LayoutParams(-1, dp(42)))
            }
        }
    }

    private fun categoryTitle(id: String): String = categories.firstOrNull { it.id == id }?.title ?: "Материал"
    private fun categoryIcon(id: String): String = categories.firstOrNull { it.id == id }?.icon ?: "✦"
    private fun sourceTitle(id: String): String = when (id.lowercase()) {
        "zalith2" -> "Zalith 2"
        "fcl" -> "FCL"
        "moon" -> "Moon"
        "other" -> "Другой источник"
        else -> id
    }
    private fun fileSize(size: Long): String = when {
        size <= 0 -> "Размер неизвестен"
        size < 1024 * 1024 -> (size / 1024).toString() + " КБ"
        else -> String.format(java.util.Locale.US, "%.1f МБ", size / 1024.0 / 1024.0)
    }

    override fun onDestroy() {
        main.removeCallbacks(searchRunnable)
        requestSequence.incrementAndGet()
        io.shutdownNow()
        super.onDestroy()
    }
}
KOTLIN

cat > "$JAVA/ui/activity/MoonSettingsActivity.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.activity

import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView

/** Native Moon appearance and launcher preferences. */
class MoonSettingsActivity : AppCompatActivity() {
    companion object {
        private const val PREFS = "moon_live_wallpaper"
        private const val ENABLED = "enabled"
        private const val STYLE = "style"
        private const val INTENSITY = "intensity"
    }

    private val names = listOf("Лунная пыль", "Туманность", "Северное сияние", "Метеоры")
    private val prefs by lazy { getSharedPreferences(PREFS, MODE_PRIVATE) }
    private lateinit var intensityLabel: TextView
    private lateinit var styleButtons: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        buildUi()
    }

    private fun buildUi() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(12), dp(14), dp(12))
            setBackgroundColor(0xFF090916.toInt())
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(10), dp(14), dp(10))
            background = surface(0xFF211A45.toInt(), 0xFF11182F.toInt())
        }
        header.addView(label("☾", 26f, 0xFFB9A5FF.toInt(), true), LinearLayout.LayoutParams(dp(42), -2))
        header.addView(label("MOON SETTINGS", 17f, 0xFFF4F0FF.toInt(), true),
            LinearLayout.LayoutParams(0, -2, 1f))
        header.addView(action("Назад", true) { finish() }, LinearLayout.LayoutParams(dp(84), dp(42)))
        root.addView(header, LinearLayout.LayoutParams(-1, dp(62)))

        val scroll = android.widget.ScrollView(this).apply { isFillViewport = true }
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, dp(12), 0, dp(12))
        }
        body.addView(sectionTitle("ВНЕШНИЙ ВИД"))
        val effectsCard = card()
        val effectsRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val effectCopy = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        effectCopy.addView(label("Живые космические эффекты", 15f, 0xFFF4F0FF.toInt(), true))
        effectCopy.addView(label("Анимация фона Moon Launcher", 11f, 0xFFAAA4C2.toInt(), false))
        effectsRow.addView(effectCopy, LinearLayout.LayoutParams(0, -2, 1f))
        val enabled = Switch(this).apply {
            isChecked = prefs.getBoolean(ENABLED, true)
            buttonTintList = android.content.res.ColorStateList.valueOf(0xFF9B83FF.toInt())
            setOnCheckedChangeListener { _, checked ->
                prefs.edit().putBoolean(ENABLED, checked).apply()
                MoonLiveWallpaperView.refreshAll()
            }
        }
        effectsRow.addView(enabled)
        effectsCard.addView(effectsRow)
        body.addView(effectsCard)

        body.addView(sectionTitle("СТИЛЬ АНИМАЦИИ"))
        val styleCard = card()
        styleButtons = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        renderStyleButtons()
        styleCard.addView(styleButtons)
        body.addView(styleCard)

        body.addView(sectionTitle("ИНТЕНСИВНОСТЬ"))
        val intensityCard = card()
        val current = prefs.getInt(INTENSITY, 68).coerceIn(0, 100)
        intensityLabel = label("Интенсивность: " + current + "%", 13f, 0xFFDDD7F2.toInt(), true)
        intensityCard.addView(intensityLabel)
        val seek = SeekBar(this).apply {
            max = 100
            progress = current
            progressTintList = android.content.res.ColorStateList.valueOf(0xFF9B83FF.toInt())
            thumbTintList = android.content.res.ColorStateList.valueOf(0xFFCEC0FF.toInt())
            setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(bar: SeekBar?, value: Int, fromUser: Boolean) {
                    intensityLabel.text = "Интенсивность: " + value + "%"
                    if (fromUser) {
                        prefs.edit().putInt(INTENSITY, value).apply()
                        MoonLiveWallpaperView.refreshAll()
                    }
                }
                override fun onStartTrackingTouch(bar: SeekBar?) = Unit
                override fun onStopTrackingTouch(bar: SeekBar?) = Unit
            })
        }
        intensityCard.addView(seek)
        body.addView(intensityCard)

        body.addView(sectionTitle("СЕРВИСЫ MOON"))
        val services = card()
        services.addView(label("Moon Catalog", 15f, 0xFFF4F0FF.toInt(), true))
        services.addView(label("Нативная библиотека модов, сборок, шейдеров и пресетов сообщества.", 11f,
            0xFFAAA4C2.toInt(), false).apply { setPadding(0, dp(4), 0, dp(10)) })
        services.addView(action("Открыть Moon Catalog  →", false) {
            startActivity(Intent(this, MoonCatalogActivity::class.java))
        }, LinearLayout.LayoutParams(-1, dp(44)))
        services.addView(action("Открыть Moon Account  →", true) {
            startActivity(Intent(this, MoonAccountActivity::class.java)
                .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
        }, LinearLayout.LayoutParams(-1, dp(44)).apply { topMargin = dp(8) })
        body.addView(services)

        body.addView(label("MOON LAUNCHER  ·  СОБСТВЕННЫЙ ИНТЕРФЕЙС", 10f, 0xFF77718F.toInt(), true)
            .apply { gravity = Gravity.CENTER; setPadding(0, dp(18), 0, dp(12)) })
        scroll.addView(body)
        root.addView(scroll, LinearLayout.LayoutParams(-1, 0, 1f))
        setContentView(root)
    }

    private fun renderStyleButtons() {
        styleButtons.removeAllViews()
        names.forEachIndexed { index, name ->
            val selected = prefs.getInt(STYLE, 0) == index
            styleButtons.addView(action((if (selected) "●  " else "○  ") + name, selected) {
                prefs.edit().putInt(STYLE, index).apply()
                renderStyleButtons()
                MoonLiveWallpaperView.refreshAll()
            }, LinearLayout.LayoutParams(-1, dp(44)).apply {
                if (index > 0) topMargin = dp(7)
            })
        }
    }

    private fun sectionTitle(value: String) = label(value, 10f, 0xFF9F8BD9.toInt(), true)
        .apply { setPadding(dp(4), dp(15), 0, dp(8)) }

    private fun card() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(15), dp(14), dp(15), dp(14))
        background = surface(0xFF17162C.toInt(), 0xFF211D3A.toInt())
    }

    private fun label(value: String, size: Float, color: Int, bold: Boolean) =
        TextView(this).apply {
            text = value
            textSize = size
            setTextColor(color)
            if (bold) typeface = android.graphics.Typeface.DEFAULT_BOLD
        }

    private fun action(value: String, selected: Boolean, onClick: () -> Unit) =
        Button(this).apply {
            text = value
            isAllCaps = false
            textSize = 12f
            setTextColor(if (selected) Color.WHITE else 0xFFD9D3EB.toInt())
            background = surface(
                if (selected) 0xFF6653B9.toInt() else 0xFF201E35.toInt(),
                if (selected) 0xFFAA95FF.toInt() else 0xFF39334F.toInt()
            )
            setOnClickListener { onClick() }
        }

    private fun surface(start: Int, end: Int) = GradientDrawable(
        GradientDrawable.Orientation.LEFT_RIGHT, intArrayOf(start, end)
    ).apply {
        cornerRadius = dp(15).toFloat()
        setStroke(dp(1), 0x553F3A63)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density + 0.5f).toInt()
}
KOTLIN

python3 - "$MODULE/src/main/AndroidManifest.xml" "$MODULE/src/main/java/net/kdt/pojavlaunch/fragments/MainMenuFragment.java" "$JAVA/ui/fragment/settings/ExperimentalSettingsFragment.kt" <<'PY'
from pathlib import Path
import sys

manifest, menu, settings = map(Path, sys.argv[1:4])

text = manifest.read_text(encoding="utf-8")
marker = '''        <activity
            android:name="com.movtery.zalithlauncher.ui.activity.SplashActivity"'''
entries = '''        <activity
            android:name="com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity"
            android:exported="false" />
        <activity
            android:name="com.movtery.zalithlauncher.ui.activity.MoonSettingsActivity"
            android:exported="false" />
'''
if "com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity" not in text:
    if text.count(marker) != 1:
        raise SystemExit("Cannot locate activity manifest insertion point.")
    text = text.replace(marker, entries + marker, 1)
manifest.write_text(text, encoding="utf-8")

text = menu.read_text(encoding="utf-8")
if "import android.content.Intent;" not in text:
    text = text.replace("import android.os.Bundle;\n", "import android.content.Intent;\nimport android.os.Bundle;\n", 1)
if "import com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity;" not in text:
    anchor = "import com.movtery.zalithlauncher.ui.fragment.AboutFragment;\n"
    if anchor not in text:
        raise SystemExit("Cannot locate MainMenuFragment imports.")
    text = text.replace(anchor, "import com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity;\n" + anchor, 1)
needle = "        binding.shareLogsButton.setOnClickListener(v -> ZHTools.shareLogs(requireActivity()));\n"
addition = needle + '''        View moonCatalogButton = binding.getRoot().findViewById(R.id.moon_catalog_button);
        if (moonCatalogButton != null) {
            moonCatalogButton.setOnClickListener(v ->
                    startActivity(new Intent(requireActivity(), MoonCatalogActivity.class)));
        }
'''
if "moon_catalog_button" not in text:
    if text.count(needle) != 1:
        raise SystemExit("Cannot locate MainMenuFragment actions.")
    text = text.replace(needle, addition, 1)
menu.write_text(text, encoding="utf-8")

text = settings.read_text(encoding="utf-8")
if "import com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity" not in text:
    anchor = "import com.movtery.zalithlauncher.ui.activity.MoonAccountActivity\n"
    if anchor not in text:
        raise SystemExit("Cannot locate MoonAccountActivity import in ExperimentalSettingsFragment.")
    text = text.replace(anchor, anchor +
        "import com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity\n" +
        "import com.movtery.zalithlauncher.ui.activity.MoonSettingsActivity\n", 1)

old_settings = '''Intent(context, MoonAccountActivity::class.java)
                    .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_MOON_SETTINGS)'''
new_settings = '''Intent(context, MoonSettingsActivity::class.java)'''
old_catalog = '''Intent(context, MoonAccountActivity::class.java)
                    .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_CATALOG)'''
new_catalog = '''Intent(context, MoonCatalogActivity::class.java)'''
if old_settings in text:
    text = text.replace(old_settings, new_settings, 1)
elif new_settings not in text:
    raise SystemExit("Cannot find Moon Settings WebView launch block.")
if old_catalog in text:
    text = text.replace(old_catalog, new_catalog, 1)
elif new_catalog not in text:
    raise SystemExit("Cannot find Moon Catalog WebView launch block.")
settings.write_text(text, encoding="utf-8")

print("Native Moon Catalog and Settings activities registered and connected.")
PY

echo "Native Moon services installed."
