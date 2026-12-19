#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"
LAYOUT="$MODULE/src/main/res/layout/settings_fragment_launcher.xml"
SETTINGS="$JAVA/ui/fragment/settings/LauncherSettingsFragment.kt"

mkdir -p "$JAVA/feature/catalog"
cat > "$JAVA/feature/catalog/MoonCryoImporter.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.feature.catalog

import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import com.movtery.zalithlauncher.event.single.MainBackgroundChangeEvent
import com.movtery.zalithlauncher.feature.background.BackgroundManager
import com.movtery.zalithlauncher.feature.background.BackgroundType
import com.movtery.zalithlauncher.utils.path.PathManager
import org.greenrobot.eventbus.EventBus
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.EnumMap
import java.util.zip.ZipInputStream

/** Safe limited reader for Cryogenic .cryo (CRYOPRE1 + ZIP). */
object MoonCryoImporter {
    private const val MAGIC = "CRYOPRE1"
    private const val MAX_THEME = 256 * 1024L
    private const val MAX_ENTRY = 24L * 1024 * 1024
    private const val MAX_TOTAL = 96L * 1024 * 1024

    fun import(context: Context, uri: Uri): String {
        val privateDir = File(context.filesDir, "moon-presets/imports/" + System.currentTimeMillis())
        val backgroundDir = PathManager.DIR_BACKGROUND
        if (!privateDir.mkdirs() && !privateDir.isDirectory) error("Не удалось создать папку пресетов.")
        if (!backgroundDir.exists() && !backgroundDir.mkdirs()) error("Не удалось подготовить фон лаунчера.")

        var themeBytes: ByteArray? = null
        val files = LinkedHashMap<String, ByteArray>()
        var total = 0L
        val source = BufferedInputStream(context.contentResolver.openInputStream(uri) ?: error("Не удалось открыть файл."))
        source.use { input ->
            val header = ByteArray(8)
            var offset = 0
            while (offset < header.size) {
                val count = input.read(header, offset, header.size - offset)
                if (count < 0) break
                offset += count
            }
            if (offset != 8 || String(header, Charsets.US_ASCII) != MAGIC) error("Это не Cryogenic preset (.cryo).")
            ZipInputStream(input).use { zip ->
                var entry = zip.nextEntry
                while (entry != null) {
                    when (entry.name) {
                        "theme.json" -> {
                            if (themeBytes != null) error("В архиве несколько theme.json.")
                            themeBytes = readLimited(zip, MAX_THEME)
                            total += themeBytes!!.size
                        }
                        "background01.file", "hero_wallpaper.file", "portrait_wallpaper.file", "fm_wallpaper.file" -> {
                            if (!files.containsKey(entry.name)) {
                                val bytes = readLimited(zip, MAX_ENTRY)
                                total += bytes.size
                                files[entry.name] = bytes
                            }
                        }
                        else -> {
                            // Bound decompression of unknown entries too, to prevent ZIP bombs.
                            val ignored = readLimited(zip, 4L * 1024 * 1024)
                            total += ignored.size
                        }
                    }
                    if (total > MAX_TOTAL) error("Файл пресета слишком большой.")
                    zip.closeEntry()
                    entry = zip.nextEntry
                }
            }
        }

        val themeText = themeBytes?.toString(Charsets.UTF_8) ?: error("В пресете отсутствует theme.json.")
        val theme = runCatching { JSONObject(themeText) }.getOrElse { error("Повреждён theme.json.") }
        privateDir.resolve("theme.json").writeText(themeText)

        val props = BackgroundManager.properties
        val mapped = EnumMap<BackgroundType, String>(BackgroundType::class.java)
        BackgroundType.values().forEach { type -> mapped[type] = props.getProperty(type.name, BackgroundManager.NULL) }

        var importedImages = 0
        val slots = listOf(
            "background01.file" to BackgroundType.MAIN_MENU,
            "hero_wallpaper.file" to BackgroundType.CUSTOM_CONTROLS,
            "portrait_wallpaper.file" to BackgroundType.IN_GAME
        )
        slots.forEachIndexed { index, pair ->
            val bytes = files[pair.first] ?: return@forEachIndexed
            val file = File(backgroundDir, "moon_cryo_" + System.currentTimeMillis() + "_" + index + ".img")
            file.writeBytes(bytes)
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            if (bounds.outWidth > 0 && bounds.outHeight > 0) {
                mapped[pair.second] = file.name
                importedImages++
            } else file.delete()
        }

        files["fm_wallpaper.file"]?.let { privateDir.resolve("fm_wallpaper.file").writeBytes(it) }
        BackgroundManager.saveProperties(mapped)
        EventBus.getDefault().post(MainBackgroundChangeEvent())

        return "Cryogenic-пресет «" + theme.optString("name", "Без названия") +
            "» импортирован. Фонов перенесено: " + importedImages +
            ". Остальные параметры сохранены; эффекты Cryogenic, которых нет в Zalith 1, не применялись."
    }

    private fun readLimited(zip: ZipInputStream, limit: Long): ByteArray {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(8192)
        var count = 0L
        while (true) {
            val read = zip.read(buffer)
            if (read < 0) break
            count += read
            if (count > limit) error("Элемент архива превышает ограничение размера.")
            out.write(buffer, 0, read)
        }
        return out.toByteArray()
    }
}
KOTLIN

python3 - "$LAYOUT" "$SETTINGS" <<'PY'
from pathlib import Path
import sys
layout_path, settings_path = map(Path, sys.argv[1:3])
layout = layout_path.read_text(encoding="utf-8")
if 'android:id="@+id/moonImportPresetLayout"' not in layout:
    marker = '''            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonPreloadLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:id="@+id/moonPreload_title"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Подготовить Minecraft в фоне"
                    android:textColor="@color/black_or_white" />
                <TextView
                    android:id="@+id/moonPreload_summary"
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_below="@+id/moonPreload_title"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Проверка файлов, загрузка недостающих ресурсов и библиотек." />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
        </androidx.appcompat.widget.LinearLayoutCompat>

    </androidx.appcompat.widget.LinearLayoutCompat>'''
    row = '''            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonImportPresetLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:id="@+id/moonImportPreset_title"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Импорт пресета Cryogenic"
                    android:textColor="@color/black_or_white" />
                <TextView
                    android:id="@+id/moonImportPreset_summary"
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_below="@+id/moonImportPreset_title"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Выбрать файл .cryo и перенести поддерживаемые фоны." />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
        </androidx.appcompat.widget.LinearLayoutCompat>

    </androidx.appcompat.widget.LinearLayoutCompat>'''
    if marker not in layout: raise SystemExit("Cannot locate Moon category section in layout.")
    layout = layout.replace(marker, row, 1)
layout_path.write_text(layout, encoding="utf-8")

settings = settings_path.read_text(encoding="utf-8")
imports = [
    "import android.net.Uri",
    "import android.widget.Toast",
    "import androidx.activity.result.ActivityResultLauncher",
    "import androidx.activity.result.contract.ActivityResultContracts",
    "import com.movtery.zalithlauncher.feature.catalog.MoonCryoImporter",
    "import com.movtery.zalithlauncher.feature.version.VersionsManager",
    "import net.kdt.pojavlaunch.tasks.AsyncMinecraftDownloader",
    "import net.kdt.pojavlaunch.tasks.MinecraftDownloader",
    "import com.movtery.zalithlauncher.task.Task",
    "import com.movtery.zalithlauncher.task.TaskExecutors"
]
anchor = "import android.os.Bundle\n"
if not all(line in settings for line in imports):
    if anchor not in settings: raise SystemExit("Cannot locate Android imports in LauncherSettingsFragment.")
    settings = settings.replace(anchor, anchor + "\n".join(line for line in imports if line not in settings) + "\n", 1)

field = "    private var moonCryoPicker: ActivityResultLauncher<Array<String>>? = null\n"
if "private var moonCryoPicker" not in settings:
    marker = "    private var parentFragment: FragmentWithAnim? = null\n"
    if marker not in settings: raise SystemExit("Cannot locate launcher settings fields.")
    settings = settings.replace(marker, marker + field, 1)

on_create = '''
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        moonCryoPicker = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
            uri?.let {
                val appContext = requireContext().applicationContext
                Task.runTask { MoonCryoImporter.import(appContext, it) }
                    .ended(TaskExecutors.getAndroidUI()) { message ->
                        Toast.makeText(appContext, message, Toast.LENGTH_LONG).show()
                    }
                    .onThrowable { error ->
                        Toast.makeText(appContext, "Импорт не выполнен: " + (error.message ?: "ошибка"), Toast.LENGTH_LONG).show()
                    }
                    .execute()
            }
        }
    }

'''
if "override fun onCreate(savedInstanceState: Bundle?)" not in settings:
    marker = "    override fun onCreateView(\n"
    if marker not in settings: raise SystemExit("Cannot locate onCreateView.")
    settings = settings.replace(marker, on_create + marker, 1)

call = '''
        BaseSettingsWrapper(context, binding.moonImportPresetLayout) {
            moonCryoPicker?.launch(arrayOf("*/*"))
        }

        BaseSettingsWrapper(context, binding.moonPreloadLayout) {
            val current = VersionsManager.getCurrentVersion()
            if (current == null) {
                Toast.makeText(context, "Сначала выбери установленную версию Minecraft.", Toast.LENGTH_LONG).show()
            } else {
                val versionName = current.getVersionName()
                Toast.makeText(context, "Подготовка Minecraft " + versionName + " выполняется в фоне.", Toast.LENGTH_LONG).show()
                MinecraftDownloader().start(
                    AsyncMinecraftDownloader.getListedVersion(versionName),
                    versionName,
                    object : AsyncMinecraftDownloader.DoneListener {
                        override fun onDownloadDone() {
                            TaskExecutors.runInUIThread {
                                Toast.makeText(context, "Minecraft " + versionName + " готов к запуску.", Toast.LENGTH_LONG).show()
                            }
                        }
                        override fun onDownloadFailed(throwable: Throwable) {
                            TaskExecutors.runInUIThread {
                                Toast.makeText(context, "Подготовка не завершена: " + (throwable.message ?: "ошибка загрузки"), Toast.LENGTH_LONG).show()
                            }
                        }
                    }
                )
            }
        }
'''
if "binding.moonImportPresetLayout" not in settings:
    marker = "        setupNotificationRequestPreference(notificationPermissionRequest)\n"
    if marker not in settings: raise SystemExit("Cannot locate launcher settings initialization point.")
    settings = settings.replace(marker, marker + call, 1)

settings_path.write_text(settings, encoding="utf-8")
print("Cryogenic preset picker and safe .cryo import action installed.")
PY
echo "Moon Cryogenic preset importer installed."
