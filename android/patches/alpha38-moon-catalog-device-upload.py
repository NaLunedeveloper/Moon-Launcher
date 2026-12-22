#!/usr/bin/env python3
"""Alpha 38: upload Moon Catalog files from device storage with optional description and screenshot."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
CATALOG = MODULE / "src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"


def once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count != 1:
        raise ValueError(f"{label}: expected exactly one match, found {count}")
    return source.replace(old, new, 1)


def method(source: str, start: str, end: str, transform, label: str) -> str:
    begin = source.find(start)
    if begin < 0:
        raise ValueError(f"{label}: method start not found")
    finish = source.find(end, begin + len(start))
    if finish < 0:
        raise ValueError(f"{label}: method end not found")
    return source[:begin] + transform(source[begin:finish]) + source[finish:]


def main() -> None:
    if not CATALOG.is_file():
        raise FileNotFoundError(f"Moon Catalog source is missing: {CATALOG}")
    source = CATALOG.read_text(encoding="utf-8")

    # The Android document picker is the system file browser and works with
    # internal storage, Downloads, SD cards and supported cloud document providers.
    # Point the native catalog at the active Layero API, not the retired Pages host.
    source = once(
        source,
        'private const val BASE = "https://moon-launcher.pages.dev"',
        'private const val BASE = "https://moon-launcher-website-main.layero.app"',
        "Moon Catalog API host"
    )

    source = once(
        source,
        "import android.widget.HorizontalScrollView\n",
        "import android.widget.HorizontalScrollView\nimport android.graphics.BitmapFactory\n",
        "image preview imports"
    )

    source = once(
        source,
        "    private var uploadEnabled = false\n",
        "    private var uploadEnabled = false\n"
        "    private var pendingScreenshotUri: Uri? = null\n"
        "    private var pendingScreenshotLabel: TextView? = null\n",
        "optional preview state"
    )

    old_picker = """    private val chooseUploadFile = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) preparePublish(uri)
    }
"""
    new_picker = """    private val chooseUploadFile = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            runCatching {
                contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            preparePublish(uri)
        }
    }

    private val chooseScreenshotFile = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        if (uri != null) {
            runCatching {
                contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            pendingScreenshotUri = uri
            pendingScreenshotLabel?.text = "Скриншот: " + fileName(uri)
        }
    }
"""
    source = once(source, old_picker, new_picker, "Android file and screenshot pickers")

    source = method(
        source,
        "    private fun startPublish() {",
        "    private fun preparePublishLink() {",
        lambda body: once(
            body,
            """        when {
            uploadEnabled -> chooseUploadFile.launch(arrayOf("*/*"))
            linkPublishEnabled -> preparePublishLink()
            else -> Toast.makeText(this, "Публикация пока недоступна.", Toast.LENGTH_LONG).show()
        }
""",
            """        when {
            uploadEnabled && linkPublishEnabled -> AlertDialog.Builder(this)
                .setTitle("Что добавить в Moon Catalog?")
                .setItems(arrayOf("Файл из памяти телефона", "Ссылка на проект")) { _, choice ->
                    if (choice == 0) chooseUploadFile.launch(arrayOf("*/*"))
                    else preparePublishLink()
                }
                .setNegativeButton("Отмена", null)
                .show()
            uploadEnabled -> chooseUploadFile.launch(arrayOf("*/*"))
            linkPublishEnabled -> preparePublishLink()
            else -> Toast.makeText(this, "Публикация пока недоступна.", Toast.LENGTH_LONG).show()
        }
""",
            "device file chooser entry"
        ),
        "publish source chooser"
    )

    source = method(
        source,
        "    private fun preparePublishLink() {",
        "    private fun publishExternalLink(",
        lambda body: once(body, 'hint = "Краткое описание"', 'hint = "Описание (необязательно)"',
                         "optional link description"),
        "optional link description"
    )

    def patch_prepare(body: str) -> str:
        body = once(
            body,
            "        val name = fileName(uri)\n",
            "        val name = fileName(uri)\n        pendingScreenshotUri = null\n",
            "reset optional screenshot"
        )
        body = once(
            body,
            'hint = "Краткое описание"',
            'hint = "Описание (необязательно)"',
            "optional file description"
        )
        body = once(
            body,
            """        form.addView(title)
        form.addView(description)
        form.addView(category)
""",
            """        val screenshotButton = makeButton("Добавить скриншот (необязательно)", true) {
            chooseScreenshotFile.launch(arrayOf("image/png", "image/jpeg", "image/webp"))
        }
        val screenshotLabel = text("Скриншот не выбран · необязательно", 10f, 0xFF9189AD.toInt(), false)
        pendingScreenshotLabel = screenshotLabel
        form.addView(title)
        form.addView(description)
        form.addView(category)
        form.addView(screenshotButton, LinearLayout.LayoutParams(-1, dp(40)).apply {
            topMargin = dp(8)
        })
        form.addView(screenshotLabel, LinearLayout.LayoutParams(-1, -2).apply {
            topMargin = dp(6)
        })
""",
            "optional screenshot controls"
        )
        body = once(
            body,
            """                publishFile(uri, title.text.toString().trim(), description.text.toString().trim(),
                    categories.drop(1).getOrNull(category.selectedItemPosition)?.id ?: "other")
""",
            """                publishFile(uri, title.text.toString().trim(), description.text.toString().trim(),
                    categories.drop(1).getOrNull(category.selectedItemPosition)?.id ?: "other",
                    pendingScreenshotUri)
""",
            "pass optional screenshot"
        )
        return body

    source = method(
        source,
        "    private fun preparePublish(uri: Uri) {",
        "    private fun publishFile(",
        patch_prepare,
        "file publication form"
    )

    def patch_publish(body: str) -> str:
        body = once(
            body,
            "private fun publishFile(uri: Uri, title: String, description: String, category: String) {",
            "private fun publishFile(uri: Uri, title: String, description: String, category: String, screenshotUri: Uri?) {",
            "optional screenshot publish parameter"
        )
        body = once(
            body,
            """                contentResolver.openInputStream(uri).use { input ->
                    if (input == null) throw IllegalStateException("Не удалось открыть выбранный файл.")
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                    }
                }
                output.writeBytes("\\r\\n--" + boundary + "--\\r\\n")
""",
            """                contentResolver.openInputStream(uri).use { input ->
                    if (input == null) throw IllegalStateException("Не удалось открыть выбранный файл.")
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                    }
                }
                output.writeBytes("\\r\\n")
                if (screenshotUri != null) {
                    val screenshotName = nameSafe(fileName(screenshotUri))
                    val screenshotExtension = screenshotName.substringAfterLast('.', "").lowercase()
                    val screenshotMime = when (contentResolver.getType(screenshotUri)?.lowercase()) {
                        "image/png" -> "image/png"
                        "image/jpeg", "image/jpg" -> "image/jpeg"
                        "image/webp" -> "image/webp"
                        else -> when (screenshotExtension) {
                            "png" -> "image/png"
                            "jpg", "jpeg" -> "image/jpeg"
                            "webp" -> "image/webp"
                            else -> ""
                        }
                    }
                    if (screenshotMime !in setOf("image/png", "image/jpeg", "image/webp")) {
                        throw IllegalStateException("Скриншот должен быть в формате PNG, JPG или WebP.")
                    }
                    output.writeBytes("--" + boundary + "\\r\\n")
                    output.writeBytes("Content-Disposition: form-data; name=\\\"screenshot\\\"; filename=\\\"" +
                        screenshotName + "\\\"\\r\\n")
                    output.writeBytes("Content-Type: " + screenshotMime + "\\r\\n\\r\\n")
                    contentResolver.openInputStream(screenshotUri).use { input ->
                        if (input == null) throw IllegalStateException("Не удалось открыть скриншот.")
                        val buffer = ByteArray(8192)
                        while (true) {
                            val count = input.read(buffer)
                            if (count < 0) break
                            output.write(buffer, 0, count)
                        }
                    }
                    output.writeBytes("\\r\\n")
                }
                output.writeBytes("--" + boundary + "--\\r\\n")
""",
            "stream optional screenshot into multipart upload"
        )
        return body

    source = method(
        source,
        "    private fun publishFile(",
        "    private fun downloadItem(",
        patch_publish,
        "multipart upload"
    )

    # Preview images are fetched only for entries that have a screenshot URL.
    source = once(
        source,
        '                card.addView(text(item.optString("title", "Без названия"), 17f, 0xFFF4F0FF.toInt(), true)\n                    .apply { setPadding(0, dp(11), 0, dp(5)) })\n',
        '                card.addView(text(item.optString("title", "Без названия"), 17f, 0xFFF4F0FF.toInt(), true)\n'
        '                    .apply { setPadding(0, dp(11), 0, dp(5)) })\n'
        '                addCatalogScreenshot(item, card)\n',
        "catalog screenshot preview call"
    )

    screenshot_helper = r'''    private fun addCatalogScreenshot(item: JSONObject, card: LinearLayout) {
        val path = item.optString("screenshot_url")
        if (path.isBlank() || !path.startsWith("/api/catalog/")) return
        val itemId = item.optString("id")
        val preview = ImageView(this).apply {
            tag = itemId
            scaleType = ImageView.ScaleType.CENTER_CROP
            adjustViewBounds = false
            background = gradient(0xFF201B3A.toInt(), 0xFF15172B.toInt(), 12)
            contentDescription = "Скриншот публикации"
        }
        card.addView(preview, LinearLayout.LayoutParams(-1, dp(156)).apply {
            topMargin = dp(8)
            bottomMargin = dp(4)
        })
        io.execute {
            val bitmap = try {
                val connection = URL(BASE + path).openConnection()
                connection.connectTimeout = 8_000
                connection.readTimeout = 12_000
                val bytes = connection.getInputStream().use { it.readBytes() }
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                var sample = 1
                while ((bounds.outWidth / sample > 1280 || bounds.outHeight / sample > 1280) && sample < 8) {
                    sample *= 2
                }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size,
                    BitmapFactory.Options().apply { inSampleSize = sample })
            } catch (_: Exception) {
                null
            }
            if (bitmap != null) main.post {
                if (preview.tag == itemId) preview.setImageBitmap(bitmap)
            }
        }
    }

'''
    if "    private fun addCatalogScreenshot(item: JSONObject, card: LinearLayout)" not in source:
        source = once(
            source,
            "    private fun downloadItem(item: JSONObject) {",
            screenshot_helper + "    private fun downloadItem(item: JSONObject) {",
            "catalog screenshot loader"
        )

    CATALOG.write_text(source, encoding="utf-8")

    # Fail the build early if any of the intended publishing controls were not inserted.
    checks = (
        'private const val BASE = "https://moon-launcher-website-main.layero.app"',
        "private val chooseScreenshotFile = registerForActivityResult(",
        "Файл из памяти телефона",
        "Описание (необязательно)",
        "Добавить скриншот (необязательно)",
        'name=\\\"screenshot\\\"',
        "private fun addCatalogScreenshot(item: JSONObject, card: LinearLayout)",
        'screenshot_url'
    )
    for token in checks:
        if token not in source:
            raise AssertionError(f"Alpha 38 check failed: {token}")
    if source.count("import android.widget.ImageView") != 1:
        raise AssertionError("ImageView must be imported exactly once.")
    if source.count("import android.graphics.BitmapFactory") != 1:
        raise AssertionError("BitmapFactory must be imported exactly once.")
    if "MAX_SCREENSHOT_BYTES" in source:
        raise AssertionError("Server-only upload limits must not leak into Android source.")

    print("Alpha 38: Android system picker opens files from phone storage.")
    print("Alpha 38: publishing offers local file or external link.")
    print("Alpha 38: description and preview screenshot are optional.")
    print("Alpha 38: optional catalog screenshots are shown on publication cards.")


if __name__ == "__main__":
    main()
