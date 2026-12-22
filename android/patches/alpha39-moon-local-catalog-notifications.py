#!/usr/bin/env python3
"""Alpha 39: make Moon Catalog local-only, accept layout publications only, and add local notifications."""
from __future__ import annotations

from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher"
CATALOG = JAVA / "ui/activity/MoonCatalogActivity.kt"
GAME_INSTALLER = JAVA / "feature/version/install/GameInstaller.kt"
STORE = JAVA / "catalog/MoonLocalCatalogStore.kt"
NOTIFICATIONS = JAVA / "notifications/MoonLocalNotifications.kt"


def once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count != 1:
        raise ValueError(f"{label}: expected exactly one match, found {count}")
    return source.replace(old, new, 1)


def replace_method(source: str, start: str, end: str, replacement: str, label: str) -> str:
    begin = source.find(start)
    if begin < 0:
        raise ValueError(f"{label}: method start not found")
    finish = source.find(end, begin + len(start))
    if finish < 0:
        raise ValueError(f"{label}: method end not found")
    return source[:begin] + replacement.rstrip() + "\n\n    " + source[finish:]


def main() -> None:
    for file in (CATALOG, GAME_INSTALLER):
        if not file.is_file():
            raise FileNotFoundError(f"Alpha 39 source missing: {file}")

    source = CATALOG.read_text(encoding="utf-8")
    source = once(
        source,
        '        private const val BASE = "https://moon-launcher-website-main.layero.app"\n',
        "",
        "remove remote catalog API base URL"
    )

    old_categories = '''    private val categories = listOf(
        Category("", "Все", "✦"),
        Category("mods", "Моды", "◇"),
        Category("modpacks", "Модпаки", "▦"),
        Category("resource-packs", "Ресурсы", "▧"),
        Category("shaders", "Шейдеры", "◉"),
        Category("builds", "Сборки", "▣"),
        Category("layouts", "Раскладки", "⌘"),
        Category("skins", "Скины", "◈"),
        Category("customization", "Темы", "✧")
    )'''
    new_categories = '''    private val categories = listOf(
        Category("", "Все", "✦"),
        Category("layouts", "Раскладки", "⌘")
    )'''
    source = once(source, old_categories, new_categories, "temporary local-only catalog categories")

    source = once(
        source,
        '    private var pendingScreenshotLabel: TextView? = null\n',
        '    private var pendingScreenshotLabel: TextView? = null\n'
        '    private var pendingExportFile: java.io.File? = null\n',
        "local export state"
    )

    source = source.replace("import java.net.HttpURLConnection" + chr(10), "")
    source = source.replace("import java.net.URL" + chr(10), "")
    source = source.replace("import java.io.DataOutputStream" + chr(10), "")
    
    export_launcher = '''    private val createExportFile = registerForActivityResult(
        ActivityResultContracts.CreateDocument("application/octet-stream")
    ) { uri ->
        if (uri != null) {
            val sourceFile = pendingExportFile
            if (sourceFile != null && sourceFile.isFile) {
                io.execute {
                    try {
                        contentResolver.openOutputStream(uri)?.use { output ->
                            sourceFile.inputStream().use { input -> input.copyTo(output) }
                        } ?: throw IllegalStateException("Не удалось сохранить файл.")
                        main.post {
                            Toast.makeText(this, "Раскладка сохранена в выбранную папку.", Toast.LENGTH_LONG).show()
                            com.movtery.zalithlauncher.notifications.MoonLocalNotifications.show(
                                this, "Раскладка сохранена", sourceFile.name
                            )
                        }
                    } catch (error: Exception) {
                        main.post {
                            Toast.makeText(this, error.message ?: "Не удалось экспортировать раскладку.", Toast.LENGTH_LONG).show()
                        }
                    } finally {
                        pendingExportFile = null
                    }
                }
            }
        } else {
            pendingExportFile = null
        }
    }

'''
    if "private val createExportFile = registerForActivityResult(" not in source:
        source = once(
            source,
            "    override fun onCreate(savedInstanceState: Bundle?) {",
            export_launcher + "    override fun onCreate(savedInstanceState: Bundle?) {",
            "local file export launcher"
        )

    source = once(
        source,
        '''        selectedCategory = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getString(PREF_CATEGORY, "").orEmpty()
''',
        '''        selectedCategory = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getString(PREF_CATEGORY, "").orEmpty()
            .let { if (it == "layouts") it else "" }
''',
        "restore a valid local category"
    )

    source = source.replace("COMMUNITY LIBRARY  ·  MOON LAUNCHER", "LOCAL LIBRARY  ·  THIS DEVICE")
    source = source.replace("MOON COMMUNITY  ·  НОВЫЕ МАТЕРИАЛЫ ПРОХОДЯТ ПРОВЕРКУ", "MOON LOCAL  ·  РАСКЛАДКИ ЭТОГО УСТРОЙСТВА")
    source = source.replace("MOON COMMUNITY  ·  ПУБЛИКАЦИИ ПОСЛЕ МОДЕРАЦИИ", "MOON LOCAL  ·  РАСКЛАДКИ ЭТОГО УСТРОЙСТВА")
    source = source.replace(
        "Публикация доступна после входа в Moon Account. Скачивание открыто всем.",
        "Публикация раскладок доступна без аккаунта. Данные хранятся только на устройстве."
    )
    source = source.replace('mineModeButton = makeButton("Мои публикации", true)', 'mineModeButton = makeButton("Мои раскладки", true)')

    local_mode_body = '''    private fun setCatalogMode(mine: Boolean) {
        showMine = mine
        updateModeButtons()
        loadCatalog()
    }

'''
    source = replace_method(
        source,
        "    private fun setCatalogMode(mine: Boolean) {",
        "    private fun updateModeButtons() {",
        local_mode_body,
        "remove Moon Account requirement from local catalog tabs"
    )

    load_body = '''    private fun loadCatalog() {
        val requestId = requestSequence.incrementAndGet()
        setLoading(true)
        io.execute {
            try {
                val stored = com.movtery.zalithlauncher.catalog.MoonLocalCatalogStore.list(this)
                val requestedCategory = selectedCategory
                val requestedQuery = query.trim()
                val filtered = stored.filter { item ->
                    (requestedCategory.isBlank() || item.optString("category") == requestedCategory) &&
                        (requestedQuery.isBlank() ||
                            item.optString("title").contains(requestedQuery, ignoreCase = true) ||
                            item.optString("description").contains(requestedQuery, ignoreCase = true) ||
                            item.optString("file_name").contains(requestedQuery, ignoreCase = true))
                }
                val snapshot = CatalogSnapshot(
                    filtered,
                    true,
                    false,
                    "Сейчас локально доступны только публикации раскладок. Материалы хранятся на этом устройстве.",
                    System.currentTimeMillis()
                )
                main.post {
                    if (requestId != requestSequence.get() || isFinishing || isDestroyed) return@post
                    applyCatalogSnapshot(snapshot)
                    status.text = when {
                        filtered.isEmpty() && requestedQuery.isNotBlank() -> "Поиск по локальной библиотеке завершён"
                        filtered.isEmpty() -> "Локальная библиотека · пока пусто"
                        else -> "\${filtered.size} раскладок сохранено на устройстве"
                    }
                    setLoading(false)
                }
            } catch (error: Exception) {
                main.post {
                    if (requestId != requestSequence.get() || isFinishing || isDestroyed) return@post
                    setLoading(false)
                    status.text = error.message ?: "Не удалось открыть локальный каталог."
                    emptyTitle.text = "Локальный каталог недоступен"
                    emptyDescription.text = "Не удалось прочитать данные, сохранённые на этом устройстве."
                    emptyState.visibility = View.VISIBLE
                    grid.visibility = View.GONE
                }
            }
        }
    }

'''
    source = replace_method(source, "    private fun loadCatalog() {", "    private fun applyCatalogSnapshot", load_body,
                            "replace network catalog loader with local database")

    start_publish = '''    private fun startPublish() {
        if (uploadEnabled) {
            chooseUploadFile.launch(arrayOf("application/json", "application/zip", "*/*"))
        } else {
            Toast.makeText(this, "Публикация временно доступна только для раскладок.", Toast.LENGTH_LONG).show()
        }
    }

'''
    source = replace_method(source, "    private fun startPublish() {", "    private fun preparePublishLink() {",
                            start_publish, "layout-only local publish action")

    link_form = '''    private fun preparePublishLink() {
        Toast.makeText(this, "Публикация ссылок временно отключена. Можно сохранить раскладку с телефона.", Toast.LENGTH_LONG).show()
    }

'''
    source = replace_method(source, "    private fun preparePublishLink() {", "    private fun publishExternalLink(",
                            link_form, "disable remote link publication")

    external_publish = '''    private fun publishExternalLink(title: String, sourceUrl: String, description: String, category: String) {
        Toast.makeText(this, "Публикация ссылок временно отключена. Доступны только локальные раскладки.", Toast.LENGTH_LONG).show()
    }

'''
    source = replace_method(source, "    private fun publishExternalLink(", "    private fun preparePublish(uri: Uri) {",
                            external_publish, "disable remote external-link requests")

    source = source.replace('.setPositiveButton("Отправить на проверку") { _, _ ->',
                            '.setPositiveButton("Сохранить локально") { _, _ ->')
    source = source.replace('.setPositiveButton("Опубликовать") { _, _ ->',
                            '.setPositiveButton("Сохранить локально") { _, _ ->')

    publish_body = '''    private fun publishFile(uri: Uri, title: String, description: String, category: String, screenshotUri: Uri?) {
        if (title.isBlank()) {
            Toast.makeText(this, "Укажи название раскладки.", Toast.LENGTH_SHORT).show()
            return
        }
        if (category != "layouts") {
            Toast.makeText(this, "Сейчас можно сохранять только раскладки.", Toast.LENGTH_LONG).show()
            return
        }

        val originalName = fileName(uri)
        val extension = originalName.substringAfterLast('.', "").lowercase()
        if (extension !in setOf("json", "zip")) {
            Toast.makeText(this, "Для раскладки поддерживаются только файлы JSON и ZIP.", Toast.LENGTH_LONG).show()
            return
        }

        setLoading(true)
        io.execute {
            var storedFile: java.io.File? = null
            var storedScreenshot: java.io.File? = null
            try {
                val id = java.util.UUID.randomUUID().toString().replace("-", "")
                val directory = java.io.File(filesDir, "moon-catalog/layouts")
                if (!directory.exists() && !directory.mkdirs()) {
                    throw IllegalStateException("Не удалось создать локальную папку Moon Catalog.")
                }

                val safeName = nameSafe(originalName)
                val outputFile = java.io.File(directory, "$id-$safeName")
                storedFile = outputFile
                contentResolver.openInputStream(uri).use { input ->
                    if (input == null) throw IllegalStateException("Не удалось открыть выбранный файл.")
                    outputFile.outputStream().use { output -> input.copyTo(output) }
                }
                if (outputFile.length() > 40L * 1024L * 1024L) {
                    throw IllegalStateException("Размер раскладки не должен превышать 40 МБ.")
                }

                if (screenshotUri != null) {
                    val screenshotName = nameSafe(fileName(screenshotUri))
                    val screenshotExtension = screenshotName.substringAfterLast('.', "").lowercase()
                    if (screenshotExtension !in setOf("png", "jpg", "jpeg", "webp")) {
                        throw IllegalStateException("Скриншот должен быть PNG, JPG или WebP.")
                    }
                    val previews = java.io.File(filesDir, "moon-catalog/previews")
                    if (!previews.exists() && !previews.mkdirs()) {
                        throw IllegalStateException("Не удалось создать папку скриншотов.")
                    }
                    val previewFile = java.io.File(previews, "$id-$screenshotName")
                    storedScreenshot = previewFile
                    contentResolver.openInputStream(screenshotUri).use { input ->
                        if (input == null) throw IllegalStateException("Не удалось открыть скриншот.")
                        previewFile.outputStream().use { output -> input.copyTo(output) }
                    }
                    if (previewFile.length() > 4L * 1024L * 1024L) {
                        throw IllegalStateException("Скриншот не должен превышать 4 МБ.")
                    }
                }

                com.movtery.zalithlauncher.catalog.MoonLocalCatalogStore.insert(
                    this,
                    id,
                    title,
                    description,
                    safeName,
                    outputFile.absolutePath,
                    outputFile.length(),
                    storedScreenshot?.absolutePath.orEmpty()
                )

                main.post {
                    setLoading(false)
                    pendingScreenshotUri = null
                    Toast.makeText(this, "Раскладка сохранена в локальном Moon Catalog.", Toast.LENGTH_LONG).show()
                    com.movtery.zalithlauncher.notifications.MoonLocalNotifications.show(
                        this, "Раскладка добавлена в Moon Catalog", title
                    )
                    loadCatalog()
                }
            } catch (error: Exception) {
                storedFile?.delete()
                storedScreenshot?.delete()
                main.post {
                    setLoading(false)
                    Toast.makeText(this, error.message ?: "Не удалось сохранить раскладку.", Toast.LENGTH_LONG).show()
                }
            }
        }
    }

'''
    source = replace_method(source, "    private fun publishFile(", "    private fun downloadItem(",
                            publish_body, "replace remote multipart upload with local file storage")

    screenshot_body = '''    private fun addCatalogScreenshot(item: JSONObject, card: LinearLayout) {
        val path = item.optString("screenshot_path")
        if (path.isBlank()) return
        val imageFile = java.io.File(path)
        if (!imageFile.isFile) return
        val itemId = item.optString("id")
        val preview = ImageView(this).apply {
            tag = itemId
            scaleType = ImageView.ScaleType.CENTER_CROP
            adjustViewBounds = false
            background = gradient(0xFF201B3A.toInt(), 0xFF15172B.toInt(), 12)
            contentDescription = "Локальный скриншот раскладки"
        }
        card.addView(preview, LinearLayout.LayoutParams(-1, dp(156)).apply {
            topMargin = dp(8)
            bottomMargin = dp(4)
        })
        io.execute {
            val bitmap = try {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(imageFile.absolutePath, bounds)
                var sample = 1
                while ((bounds.outWidth / sample > 1280 || bounds.outHeight / sample > 1280) && sample < 8) {
                    sample *= 2
                }
                BitmapFactory.decodeFile(
                    imageFile.absolutePath,
                    BitmapFactory.Options().apply { inSampleSize = sample }
                )
            } catch (_: Exception) {
                null
            }
            if (bitmap != null) main.post {
                if (preview.tag == itemId) preview.setImageBitmap(bitmap)
            }
        }
    }

'''
    source = replace_method(source, "    private fun addCatalogScreenshot(item: JSONObject, card: LinearLayout) {",
                            "    private fun downloadItem(item: JSONObject) {",
                            screenshot_body, "make catalog screenshots local file previews")

    download_body = '''    private fun downloadItem(item: JSONObject) {
        val path = item.optString("local_path")
        val file = java.io.File(path)
        if (!file.isFile) {
            Toast.makeText(this, "Локальный файл не найден. Возможно, он был удалён.", Toast.LENGTH_LONG).show()
            return
        }
        pendingExportFile = file
        createExportFile.launch(file.name)
    }

'''
    source = replace_method(source, "    private fun downloadItem(item: JSONObject) {",
                            "    private fun setLoading(loading: Boolean) {",
                            download_body, "replace remote download with local export")

    source = source.replace(
        "Опубликованные материалы появятся здесь после проверки. Ты уже можешь отправить ссылку на проект или загрузить файл, если хранилище подключено.",
        "Здесь будут раскладки, сохранённые в памяти этого устройства. Выбери JSON или ZIP-файл, чтобы добавить первую раскладку."
    )
    source = source.replace(
        "Публикации появляются здесь сразу после отправки. Добавь ссылку на проект или загрузи файл, когда хранилище будет подключено.",
        "Раскладки сохраняются только на этом устройстве и доступны без интернета."
    )
    source = source.replace(
        "Отправь ссылку или файл. Все твои материалы будут отображаться здесь со статусом проверки до одобрения.",
        "Твои локальные раскладки доступны здесь даже без подключения к интернету."
    )
    source = source.replace(
        "Ссылка появится в общем каталоге после проверки администратором Moon.",
        "Ссылки временно отключены. Сейчас доступны только локальные раскладки."
    )

    if "URL(BASE" in source or "HttpURLConnection" in source or "/api/catalog" in source or "moon-launcher-website-main.layero.app" in source:
        raise AssertionError("A remote Moon Catalog network call or URL remains in MoonCatalogActivity.kt.")
    checks = (
        "MoonLocalCatalogStore.list(this)",
        "MoonLocalCatalogStore.insert(",
        "CreateDocument",
        "Сохранить локально",
        "Раскладки",
        "local_path",
        "screenshot_path",
        "Публикация ссылок временно отключена"
    )
    for token in checks:
        if token not in source:
            raise AssertionError(f"Alpha 39 catalog check failed: {token}")
    CATALOG.write_text(source, encoding="utf-8")

    store_source = r'''package com.movtery.zalithlauncher.catalog

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONObject

/**
 * Private on-device Moon Catalog database. No network or account is required.
 * Files and optional previews are stored under the app's filesDir.
 */
object MoonLocalCatalogStore {
    private const val DATABASE_NAME = "moon_local_catalog.db"
    private const val DATABASE_VERSION = 1

    private class Database(context: Context) : SQLiteOpenHelper(
        context.applicationContext,
        DATABASE_NAME,
        null,
        DATABASE_VERSION
    ) {
        override fun onCreate(db: SQLiteDatabase) {
            db.execSQL(
                """CREATE TABLE catalog_items (
                    id TEXT PRIMARY KEY NOT NULL,
                    title TEXT NOT NULL,
                    description TEXT NOT NULL DEFAULT '',
                    category TEXT NOT NULL DEFAULT 'layouts',
                    file_name TEXT NOT NULL,
                    local_path TEXT NOT NULL,
                    file_size INTEGER NOT NULL DEFAULT 0,
                    screenshot_path TEXT NOT NULL DEFAULT '',
                    downloads INTEGER NOT NULL DEFAULT 0,
                    created_at INTEGER NOT NULL
                )"""
            )
            db.execSQL("CREATE INDEX idx_local_catalog_created ON catalog_items(created_at DESC)")
            db.execSQL("CREATE INDEX idx_local_catalog_category ON catalog_items(category, created_at DESC)")
        }

        override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit
    }

    fun insert(
        context: Context,
        id: String,
        title: String,
        description: String,
        fileName: String,
        localPath: String,
        fileSize: Long,
        screenshotPath: String
    ) {
        val helper = Database(context)
        try {
            val values = ContentValues().apply {
                put("id", id)
                put("title", title.trim().take(80))
                put("description", description.trim().take(1500))
                put("category", "layouts")
                put("file_name", fileName.take(120))
                put("local_path", localPath)
                put("file_size", fileSize)
                put("screenshot_path", screenshotPath)
                put("downloads", 0)
                put("created_at", System.currentTimeMillis())
            }
            val result = helper.writableDatabase.insertOrThrow("catalog_items", null, values)
            if (result < 0) throw IllegalStateException("Не удалось записать раскладку в локальную базу.")
        } finally {
            helper.close()
        }
    }

    fun list(context: Context): List<JSONObject> {
        val helper = Database(context)
        try {
            val result = ArrayList<JSONObject>()
            helper.readableDatabase.query(
                "catalog_items",
                arrayOf("id", "title", "description", "category", "file_name", "local_path",
                    "file_size", "screenshot_path", "downloads", "created_at"),
                null, null, null, null, "created_at DESC"
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    result += JSONObject()
                        .put("id", cursor.getString(0))
                        .put("title", cursor.getString(1))
                        .put("description", cursor.getString(2))
                        .put("category", cursor.getString(3))
                        .put("file_name", cursor.getString(4))
                        .put("local_path", cursor.getString(5))
                        .put("file_size", cursor.getLong(6))
                        .put("screenshot_path", cursor.getString(7))
                        .put("downloads", cursor.getInt(8))
                        .put("created_at", cursor.getLong(9))
                        .put("minecraft_versions", "Локально")
                        .put("source_launcher", "moon")
                        .put("external_link", false)
                }
            }
            return result
        } finally {
            helper.close()
        }
    }
}
'''
    STORE.parent.mkdir(parents=True, exist_ok=True)
    STORE.write_text(store_source, encoding="utf-8")

    notifications_source = r'''package com.movtery.zalithlauncher.notifications

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.movtery.zalithlauncher.R
import net.kdt.pojavlaunch.LauncherActivity
import java.util.concurrent.atomic.AtomicInteger

/**
 * Uses the launcher's existing Android notification permission and default channel.
 * All notification text is local; no push service or server is involved.
 */
object MoonLocalNotifications {
    private val nextId = AtomicInteger(6100)

    @JvmStatic
    fun show(context: Context, title: String, message: String) {
        val app = context.applicationContext
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(app, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return

        val openLauncher = Intent(app, LauncherActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val pendingIntent = PendingIntent.getActivity(
            app,
            nextId.get(),
            openLauncher,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notification = NotificationCompat.Builder(app, net.kdt.pojavlaunch.Tools.NOTIFICATION_CHANNEL_DEFAULT)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(message)
            .setStyle(NotificationCompat.BigTextStyle().bigText(message))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()

        try {
            NotificationManagerCompat.from(app).notify(nextId.getAndIncrement(), notification)
        } catch (_: SecurityException) {
            // Notification permission may have been revoked in Android settings.
        }
    }

    @JvmStatic
    fun versionDownloaded(context: Context, versionName: String, hasLoader: Boolean) {
        if (hasLoader) {
            show(
                context,
                "Файлы версии скачаны",
                "$versionName: файлы загружены. Заверши установку загрузчика в открывшемся окне."
            )
        } else {
            show(
                context,
                "Ваша версия скачалась",
                "Minecraft $versionName готова к запуску."
            )
        }
    }

    @JvmStatic
    fun versionDownloadFailed(context: Context, versionName: String) {
        show(context, "Не удалось скачать версию", "Загрузка Minecraft $versionName завершилась с ошибкой.")
    }
}
'''
    NOTIFICATIONS.parent.mkdir(parents=True, exist_ok=True)
    NOTIFICATIONS.write_text(notifications_source, encoding="utf-8")

    installer = GAME_INSTALLER.read_text(encoding="utf-8")
    installer = once(
        installer,
        "import com.movtery.zalithlauncher.feature.version.VersionsManager\n",
        "import com.movtery.zalithlauncher.feature.version.VersionsManager\n"
        "import com.movtery.zalithlauncher.notifications.MoonLocalNotifications\n",
        "local notifications import"
    )
    installer = once(
        installer,
        '''                    }.ended ended@{ taskPair ->
                        taskPair?.let { pair ->
                            pair.first?.let {
                                pair.second.endTask?.endTask(activity, it)
                            }
                        }
                    }.onThrowable { e ->
                        Tools.showErrorRemote(e)
                    }.execute()
''',
        '''                    }.ended ended@{ taskPair ->
                        taskPair?.let { pair ->
                            pair.first?.let {
                                pair.second.endTask?.endTask(activity, it)
                            }
                        }
                        MoonLocalNotifications.versionDownloaded(activity, customVersionName, taskMap.isNotEmpty())
                    }.onThrowable { e ->
                        Tools.showErrorRemote(e)
                    }.execute()
''',
        "notify only after a successful version download"
    )
    installer = once(
        installer,
        '''                override fun onDownloadFailed(throwable: Throwable) {
                    Tools.showErrorRemote(throwable)
''',
        '''                override fun onDownloadFailed(throwable: Throwable) {
                    MoonLocalNotifications.versionDownloadFailed(activity, customVersionName)
                    Tools.showErrorRemote(throwable)
''',
        "notify failed Minecraft version download"
    )
    GAME_INSTALLER.write_text(installer, encoding="utf-8")

    assert "URL(" not in source
    assert "HttpURLConnection" not in source
    assert "/api/catalog" not in source
    assert STORE.is_file() and NOTIFICATIONS.is_file()
    assert "MoonLocalNotifications.versionDownloaded" in installer
    assert "MoonLocalNotifications.versionDownloadFailed" in installer

    print("Alpha 39: Moon Catalog is backed by a private SQLite database and app-local files.")
    print("Alpha 39: only JSON/ZIP layouts can be saved; links and other categories are disabled.")
    print("Alpha 39: optional preview screenshots are loaded from local storage.")
    print("Alpha 39: exports use Android's Save As picker without server access.")
    print("Alpha 39: Android notifications report local saves and Minecraft version download results.")


if __name__ == "__main__":
    main()
