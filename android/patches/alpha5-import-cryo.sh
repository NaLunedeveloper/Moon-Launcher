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
import android.net.Uri
import net.kdt.pojavlaunch.customcontrols.MoonLayoutImporter
import com.movtery.zalithlauncher.utils.path.PathManager
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Imports Cryogenic Launcher control layouts: Cryogenic's current control
 * format is the Zalith 2 JSON layout format (info + layers + normalButtons).
 * Only supported key/button actions are converted; unsupported widgets are
 * left out by MoonLayoutImporter rather than executed.
 */
object MoonCryoImporter {
    private const val MAX_BYTES = 4 * 1024 * 1024

    fun import(context: Context, uri: Uri): String {
        val raw = context.contentResolver.openInputStream(uri)?.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            var total = 0
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                total += count
                require(total <= MAX_BYTES) { "Файл раскладки больше 4 МБ." }
                output.write(buffer, 0, count)
            }
            String(output.toByteArray(), Charsets.UTF_8)
        } ?: error("Не удалось открыть JSON-файл.")

        val root = runCatching { JSONObject(raw) }
            .getOrElse { error("Файл не является корректным JSON.") }
        require(MoonLayoutImporter.isZl2(root)) {
            "Это не раскладка Cryogenic/Zalith 2. Выбери JSON с полем layers."
        }

        val converted = MoonLayoutImporter.fromZl2(context, root)
        val info = root.optJSONObject("info")
        val name = info?.optJSONObject("name")?.optString("default")
            ?.takeIf { it.isNotBlank() } ?: "Cryogenic layout"
        val safeName = name.replace(Regex("[^A-Za-z0-9_-]+"), "_").take(40).ifBlank { "Cryogenic" }
        val directory = File(PathManager.DIR_CTRLMAP_PATH)
        if (!directory.exists() && !directory.mkdirs()) error("Не удалось создать папку раскладок.")
        val destination = File(directory, "moon_import_${safeName}_${System.currentTimeMillis()}.json")
        converted.save(destination.absolutePath)

        return "Раскладка «${name}» импортирована. Совместимые кнопки перенесены в Moon/Zalith 1; джойстики, текстовые поля и неподдерживаемые события могут быть пропущены."
    }
}
KOTLIN

python3 - "$LAYOUT" "$SETTINGS" <<'PY'
from pathlib import Path
import sys
layout_path, settings_path = map(Path, sys.argv[1:3])
layout = layout_path.read_text(encoding="utf-8")
hub_tail = '''                    android:text="Аккаунт Moon, пользовательские сборки, ресурс-паки, раскладки и пресеты." />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>'''
rows = '''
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
                    android:text="Импорт раскладки Cryogenic / ZL2"
                    android:textColor="@color/black_or_white" />
                <TextView
                    android:id="@+id/moonImportPreset_summary"
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_below="@+id/moonImportPreset_title"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Выбрать JSON-раскладку Cryogenic или Zalith 2 и перенести совместимые кнопки." />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
'''
if "moonHubLayout" not in layout:
    raise SystemExit("Cannot find Moon Settings hub row in layout.")
if "moonPreloadLayout" not in layout or "moonImportPresetLayout" not in layout:
    if hub_tail not in layout:
        raise SystemExit("Cannot locate exact end of Moon Settings hub row.")
    layout = layout.replace(hub_tail, hub_tail + rows, 1)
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
            moonCryoPicker?.launch(arrayOf("application/json", "text/json"))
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
