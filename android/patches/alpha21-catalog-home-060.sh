#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"
HOME="$MODULE/src/main/res/layout/fragment_launcher.xml"
PROPERTIES="$MODULE/gradle.properties"

for file in "$JAVA" "$HOME" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Alpha 21 input is missing: $file" >&2; exit 1; }
done

python3 - "$JAVA" "$HOME" "$PROPERTIES" <<'PY'
from pathlib import Path
import re
import sys

catalog_path, home_path, properties_path = map(Path, sys.argv[1:4])
catalog = catalog_path.read_text(encoding="utf-8")
home = home_path.read_text(encoding="utf-8")
properties = properties_path.read_text(encoding="utf-8")

def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return source.replace(old, new, 1)

def replace_function(source: str, signature: str, next_signature: str, body: str, label: str) -> str:
    start = source.find(signature)
    if start < 0:
        raise SystemExit(f"Could not locate {label} start.")
    end = source.find(next_signature, start + len(signature))
    if end < 0:
        raise SystemExit(f"Could not locate {label} end.")
    return source[:start] + body.rstrip() + "\n\n    " + source[end:]

# The previous release only showed approved public items. Add a true account-owned
# view so a user's pending/rejected submissions remain visible after publishing.
catalog = replace_once(
    catalog,
    '    private var query = ""\n',
    '''    private var query = ""
    private var showMine = false
    private lateinit var catalogModeButton: Button
    private lateinit var mineModeButton: Button
    private lateinit var emptyState: LinearLayout
    private lateinit var emptyTitle: TextView
    private lateinit var emptyDescription: TextView
    private lateinit var emptyAction: Button
''',
    "catalog view state"
)
catalog = replace_once(
    catalog,
    'Category("layouts", "Управление", "⌘")',
    'Category("layouts", "Раскладки", "⌘")',
    "layout category label"
)
# Alpha 15 changed this hint while removing CurseForge; Dropbox is supported by the API too.
source_hint_old = 'hint = "HTTPS-ссылка на Modrinth / GitHub / MediaFire"'
source_hint_new = 'hint = "HTTPS-ссылка на Modrinth / GitHub / MediaFire / Dropbox"'
if source_hint_old in catalog:
    catalog = catalog.replace(source_hint_old, source_hint_new, 1)
catalog = replace_once(
    catalog,
    '        val statusRow = LinearLayout(this).apply {\n',
    '''        val modeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(3), dp(12), dp(7))
        }
        catalogModeButton = makeButton("Каталог", true) { setCatalogMode(false) }
        mineModeButton = makeButton("Мои публикации", true) { setCatalogMode(true) }
        modeRow.addView(catalogModeButton, LinearLayout.LayoutParams(0, dp(40), 1f).apply {
            marginEnd = dp(6)
        })
        modeRow.addView(mineModeButton, LinearLayout.LayoutParams(0, dp(40), 1f).apply {
            marginStart = dp(6)
        })
        root.addView(modeRow, LinearLayout.LayoutParams(-1, dp(50)))
        updateModeButtons()

        val statusRow = LinearLayout(this).apply {
''',
    "catalog mode tabs"
)
catalog = replace_once(
    catalog,
    '        grid = RecyclerView(this).apply {',
    '''        emptyState = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(24), dp(20), dp(24), dp(20))
            background = gradient(0xFF17162D.toInt(), 0xFF211D3C.toInt(), 20)
        }
        emptyState.addView(text("☾", 48f, 0xFFB7A1FF.toInt(), true).apply {
            gravity = Gravity.CENTER
            setShadowLayer(dp(18).toFloat(), 0f, 0f, 0x887D54FF.toInt())
        }, LinearLayout.LayoutParams(-1, dp(64)))
        emptyTitle = text("Библиотека Moon", 19f, 0xFFF4F0FF.toInt(), true).apply {
            gravity = Gravity.CENTER
            setPadding(0, dp(5), 0, dp(5))
        }
        emptyState.addView(emptyTitle, LinearLayout.LayoutParams(-1, -2))
        emptyDescription = text("", 12f, 0xFFB9B3CF.toInt(), false).apply {
            gravity = Gravity.CENTER
            maxLines = 4
            setPadding(0, dp(3), 0, dp(14))
        }
        emptyState.addView(emptyDescription, LinearLayout.LayoutParams(-1, -2))
        emptyAction = makeButton("＋  Опубликовать материал", false) { startPublish() }
        emptyState.addView(emptyAction, LinearLayout.LayoutParams(dp(230), dp(44)))
        root.addView(emptyState, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(dp(12), dp(5), dp(12), dp(8))
        })

        grid = RecyclerView(this).apply {
            visibility = View.GONE
''',
    "catalog empty state"
)


# Replace the public-only loader with a cache-separated, authenticated own-list
# request. The API already implements mine=1 and returns each item's moderation state.
load_body = '''    private fun setCatalogMode(mine: Boolean) {
        if (mine && MoonAccountSession.token(this).isNullOrBlank()) {
            Toast.makeText(this, "Войди в Moon Account, чтобы посмотреть свои публикации.", Toast.LENGTH_LONG).show()
            startActivity(Intent(this, MoonAccountActivity::class.java)
                .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
            return
        }
        showMine = mine
        updateModeButtons()
        loadCatalog()
    }

    private fun updateModeButtons() {
        val active = 0xFF7259C7.toInt()
        val activeEnd = 0xFFAA95FF.toInt()
        val inactive = 0xFF211E38.toInt()
        val inactiveEnd = 0xFF34304E.toInt()
        catalogModeButton.background = gradient(
            if (!showMine) active else inactive,
            if (!showMine) activeEnd else inactiveEnd, 13
        )
        mineModeButton.background = gradient(
            if (showMine) active else inactive,
            if (showMine) activeEnd else inactiveEnd, 13
        )
        catalogModeButton.setTextColor(if (!showMine) 0xFFFFFFFF.toInt() else 0xFFD4CDEB.toInt())
        mineModeButton.setTextColor(if (showMine) 0xFFFFFFFF.toInt() else 0xFFD4CDEB.toInt())
    }

    private fun openMySubmissions() {
        showMine = true
        query = ""
        search.setText("")
        main.removeCallbacks(searchRunnable)
        updateModeButtons()
        loadCatalog()
    }

    private fun loadCatalog() {
        val requestId = requestSequence.incrementAndGet()
        val requestedCategory = selectedCategory
        val requestedQuery = query
        val requestedMine = showMine
        val requestedToken = MoonAccountSession.token(this)
        if (requestedMine && requestedToken.isNullOrBlank()) {
            setCatalogMode(false)
            return
        }
        val cacheKey = (if (requestedMine) "mine|" else "public|") +
            requestedCategory + "|" + requestedQuery
        val cached = synchronized(cacheLock) {
            catalogCache[cacheKey]?.takeIf {
                System.currentTimeMillis() - it.savedAt <= CACHE_TTL_MS
            }
        }
        setLoading(true)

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
                    (if (requestedMine) "&mine=1" else "") +
                    (if (requestedCategory.isNotEmpty()) "&type=" + enc(requestedCategory) else "") +
                    (if (requestedQuery.isNotEmpty()) "&q=" + enc(requestedQuery) else "")
                val activeConnection = URL(url).openConnection() as HttpURLConnection
                connection = activeConnection
                activeConnection.requestMethod = "GET"
                activeConnection.connectTimeout = 10_000
                activeConnection.readTimeout = 15_000
                activeConnection.setRequestProperty("Accept", "application/json")
                activeConnection.setRequestProperty("Cache-Control", "no-store")
                if (!requestedToken.isNullOrBlank()) {
                    activeConnection.setRequestProperty("Authorization", "Bearer " + requestedToken)
                }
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
                    "Прямая загрузка файлов пока отключена. Можно отправить ссылку на Modrinth, GitHub, MediaFire или Dropbox."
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
                        emptyTitle.text = "Не удалось открыть Moon Catalog"
                        emptyDescription.text = "Проверь подключение к интернету и попробуй обновить список."
                        emptyAction.text = "↻  Повторить загрузку"
                        emptyAction.setOnClickListener { loadCatalog() }
                        emptyState.visibility = View.VISIBLE
                        grid.visibility = View.GONE
                        uploadNotice.visibility = View.VISIBLE
                        uploadNotice.text = "Сервер каталога не ответил. Нажми «Повторить загрузку»."
                    }
                }
            } finally {
                connection?.disconnect()
            }
        }
    }

'''
catalog = replace_function(
    catalog,
    '    private fun loadCatalog() {',
    '    private fun applyCatalogSnapshot',
    load_body,
    "catalog loader"
)

apply_body = '''    private fun applyCatalogSnapshot(snapshot: CatalogSnapshot, refreshing: Boolean = false) {
        uploadEnabled = snapshot.uploadEnabled
        items.clear()
        items.addAll(snapshot.items)
        adapter.submit(snapshot.items)

        val isEmpty = snapshot.items.isEmpty()
        emptyState.visibility = if (isEmpty) View.VISIBLE else View.GONE
        grid.visibility = if (isEmpty) View.GONE else View.VISIBLE
        if (isEmpty) {
            when {
                query.isNotBlank() -> {
                    emptyTitle.text = "Ничего не найдено"
                    emptyDescription.text = "По запросу «$query» материалов нет. Попробуй другое название, версию или категорию."
                }
                showMine -> {
                    emptyTitle.text = "Твоих публикаций пока нет"
                    emptyDescription.text = "Отправь ссылку или файл. Все твои материалы будут отображаться здесь со статусом проверки до одобрения."
                }
                else -> {
                    emptyTitle.text = "Каталог Moon ждёт первые материалы"
                    emptyDescription.text = "Опубликованные материалы появятся здесь после проверки. Ты уже можешь отправить ссылку на проект или загрузить файл, если хранилище подключено."
                }
            }
            emptyAction.text = if (showMine) "＋  Добавить материал" else "＋  Опубликовать материал"
            emptyAction.setOnClickListener { startPublish() }
        }

        status.text = when {
            snapshot.items.isEmpty() && query.isNotBlank() -> "Поиск завершён · ничего не найдено"
            snapshot.items.isEmpty() && showMine -> "Мои публикации · пока пусто"
            snapshot.items.isEmpty() -> "Публичная библиотека · пока пусто"
            refreshing -> snapshot.items.size.toString() + " материалов · обновляем…"
            showMine -> snapshot.items.size.toString() + " твоих публикаций"
            else -> snapshot.items.size.toString() + " материалов в библиотеке Moon"
        }

        uploadNotice.visibility = if (uploadEnabled) View.GONE else View.VISIBLE
        uploadNotice.text = if (uploadEnabled) "" else snapshot.uploadMessage
        val canPublish = uploadEnabled || snapshot.linkPublishEnabled
        publishButton.isEnabled = canPublish
        publishButton.alpha = if (canPublish) 1f else 0.48f
        emptyAction.isEnabled = canPublish
        emptyAction.alpha = if (canPublish) 1f else 0.55f
        if (!uploadEnabled && snapshot.linkPublishEnabled) {
            uploadNotice.text = snapshot.uploadMessage + " Ссылки можно отправлять уже сейчас."
        }
        linkPublishEnabled = snapshot.linkPublishEnabled
    }

'''
catalog = replace_function(
    catalog,
    '    private fun applyCatalogSnapshot',
    '    private var linkPublishEnabled = true',
    apply_body,
    "catalog snapshot renderer"
)

catalog = replace_once(
    catalog,
    '''        when {
            uploadEnabled -> chooseUploadFile.launch(arrayOf("*/*"))
            linkPublishEnabled -> preparePublishLink()
            else -> Toast.makeText(this, "Публикация пока недоступна.", Toast.LENGTH_LONG).show()
        }''',
    '''        when {
            uploadEnabled && linkPublishEnabled -> AlertDialog.Builder(this)
                .setTitle("Добавить материал")
                .setItems(arrayOf("Загрузить файл", "Добавить ссылку на проект")) { _, which ->
                    if (which == 0) chooseUploadFile.launch(arrayOf("*/*"))
                    else preparePublishLink()
                }.show()
            uploadEnabled -> chooseUploadFile.launch(arrayOf("*/*"))
            linkPublishEnabled -> preparePublishLink()
            else -> Toast.makeText(this, "Публикация пока недоступна.", Toast.LENGTH_LONG).show()
        }''',
    "publish source chooser"
)
def replace_in_function(source: str, function_start: str, function_end: str,
                        old: str, new: str, label: str) -> str:
    start = source.find(function_start)
    if start < 0:
        raise SystemExit(f"Could not locate {label} function start.")
    end = source.find(function_end, start + len(function_start))
    if end < 0:
        raise SystemExit(f"Could not locate {label} function end.")
    segment = source[start:end]
    count = segment.count(old)
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return source[:start] + segment.replace(old, new, 1) + source[end:]

catalog = replace_in_function(
    catalog,
    '    private fun publishExternalLink(',
    '    private fun preparePublish(uri: Uri)',
    '                    loadCatalog()\n                }\n            } catch (error: Exception) {',
    '                    openMySubmissions()\n                }\n            } catch (error: Exception) {',
    "external-link publish success transition"
)
catalog = replace_in_function(
    catalog,
    '    private fun publishFile(',
    '    private fun downloadItem(',
    '                    loadCatalog()\n                }\n            } catch (error: Exception) {',
    '                    openMySubmissions()\n                }\n            } catch (error: Exception) {',
    "file publish success transition"
)

# Pending and rejected submissions are visible in "My publications" but never
# expose a download action until they have been approved.
catalog = replace_once(
    catalog,
    '''                val meta = listOf(
                    item.optString("minecraft_versions").ifBlank { "Версии не указаны" },
                    sourceTitle(item.optString("source_launcher")),
                    fileSize(item.optLong("file_size")),
                    "Загрузок: " + item.optInt("downloads")
                ).filter { it.isNotBlank() }.joinToString("  ·  ")
                card.addView(text(meta, 10f, 0xFF8F89AA.toInt(), false)
                    .apply { setPadding(0, dp(11), 0, dp(11)) })
                val download = makeButton(if (item.optBoolean("external_link")) "↗  Открыть источник" else "↓  Скачать материал", false, onDownload)
                card.addView(download, LinearLayout.LayoutParams(-1, dp(42)))''',
    '''                val sizeLabel = if (item.optBoolean("external_link")) "Внешняя ссылка"
                    else fileSize(item.optLong("file_size"))
                val meta = listOf(
                    item.optString("minecraft_versions").ifBlank { "Версии не указаны" },
                    sourceTitle(item.optString("source_launcher")),
                    sizeLabel,
                    "Загрузок: " + item.optInt("downloads")
                ).filter { it.isNotBlank() }.joinToString("  ·  ")
                card.addView(text(meta, 10f, 0xFF8F89AA.toInt(), false)
                    .apply { setPadding(0, dp(11), 0, dp(11)) })

                when (item.optString("status", "approved")) {
                    "pending" -> card.addView(text(
                        "◷  На проверке у модератора Moon", 12f, 0xFFFFD18B.toInt(), true
                    ).apply { setPadding(0, dp(4), 0, dp(5)) })
                    "rejected" -> card.addView(text(
                        "Материал отклонён модерацией", 12f, 0xFFFF9EAE.toInt(), true
                    ).apply { setPadding(0, dp(4), 0, dp(5)) })
                    "approved" -> {
                        val download = makeButton(
                            if (item.optBoolean("external_link")) "↗  Открыть источник"
                            else "↓  Скачать материал", false, onDownload
                        )
                        card.addView(download, LinearLayout.LayoutParams(-1, dp(42)))
                    }
                }''',
    "moderation-aware catalog card"
)

catalog_path.write_text(catalog, encoding="utf-8")

# Rebalance the right side of the home screen: bring playtime statistics down
# to the banner, enlarge the wide banner and remove the awkward empty gap.
def xml_tag(source: str, view_id: str) -> tuple[int, int, str]:
    pattern = re.compile(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/' +
        re.escape(view_id) + r'")[^>]*>',
        re.DOTALL
    )
    matches = list(pattern.finditer(source))
    if len(matches) != 1:
        raise SystemExit(f"Expected exactly one home view {view_id}; found {len(matches)}.")
    match = matches[0]
    return match.start(), match.end(), match.group(0)

def change_attr(tag: str, prefix: str, name: str, value: str, label: str) -> str:
    pattern = re.compile(r'\s+' + re.escape(prefix) + ':' + re.escape(name) + r'="[^"]*"')
    updated, count = pattern.subn('\n                    ' + prefix + ':' + name + '="' + value + '"', tag, count=1)
    if count != 1:
        raise SystemExit(f"Could not safely update {label}.")
    return updated

start, end, tag = xml_tag(home, "moon_play_stats")
tag = change_attr(tag, "app", "layout_constraintVertical_bias", "1.0", "StatsCard vertical alignment")
home = home[:start] + tag + home[end:]

start, end, tag = xml_tag(home, "moon_home_brand")
tag = change_attr(tag, "android", "layout_height", "@dimen/_100sdp", "Moon banner height")
home = home[:start] + tag + home[end:]
home_path.write_text(home, encoding="utf-8")

def set_property(source: str, key: str, value: str) -> str:
    pattern = re.compile(rf'(?m)^{re.escape(key)}=.*$')
    updated, count = pattern.subn(f"{key}={value}", source)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key} in gradle.properties; found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1072")
properties = set_property(properties, "launcher_version_name", "0.6.0")
properties_path.write_text(properties, encoding="utf-8")

print("Moon Catalog 0.6.0: public catalog + authenticated personal submissions + moderation states.")
print("Moon home: compact stats/banner spacing and larger wide Moon artwork.")
print("Version set to 0.6.0 (build 1072).")
PY

echo "Moon Launcher 0.6.0 patch applied."
