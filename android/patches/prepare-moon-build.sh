#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE="$ROOT/android/source"
MODULE="$SOURCE/ZalithLauncher"
BUILD_FILE="$MODULE/build.gradle.kts"

if [[ ! -f "$SOURCE/gradlew" || ! -f "$BUILD_FILE" ]]; then
  echo "Zalith Launcher 1 source is missing. Run the Android build workflow to fetch it." >&2
  exit 1
fi

python3 - "$BUILD_FILE" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

def replace_once(old: str, new: str, label: str) -> None:
    global text
    count = text.count(old)
    if count == 0:
        if new in text:
            return
        raise SystemExit(f"Could not safely locate {label} in {path}.")
    if count != 1:
        raise SystemExit(f"Expected exactly one {label}; found {count}.")
    text = text.replace(old, new, 1)

replace_once(
    'val nameId = "com.movtery.zalithlauncher"',
    'val nameId = "com.movtery.zalithlauncher"\nval appId = "com.nalune.moonlauncher"',
    "Zalith namespace"
)
replace_once(
    'val storageProviderId = "$nameId.storage_provider"',
    'val storageProviderId = "$appId.storage_provider"',
    "storage provider authority"
)
replace_once(
    "applicationId = nameId",
    "applicationId = appId",
    "application ID"
)
replace_once(
    'val jreList = listOf("jre-8", "jre-17", "jre-21")',
    'val jreList = listOf("jre-8", "jre-17", "jre-21", "jre-25")',
    "JRE asset filtering"
)

path.write_text(text, encoding="utf-8")
PY

cat > "$MODULE/gradle.properties" <<'EOF'
launcher_name=MoonLauncher
launcher_app_name=Moon Launcher
launcher_version_code=1050
launcher_version_name=0.5.0-alpha1
EOF

python3 - "$MODULE/src/main/res/values/colors.xml" "$MODULE/src/main/res/values-night/colors_night.xml" <<'PY'
from pathlib import Path
import re
import sys

palette = {
    "black_or_white": "#F4F0FF",
    "background_app": "#0B0A19",
    "background_app_error": "#2A101D",
    "background_overlay": "#B81A1934",
    "background_status_bar": "#090815",
    "background_menu_top": "#17142B",
    "background_menu_top_error": "#7A243D",
    "background_menu_element": "#393064",
    "background_ripple_effect": "#7765B6",
    "button_background": "#19172D",
    "button_background_selected": "#30294F",
    "dialog_background": "#171529",
    "menu_bar": "#211D3B",
    "menu_bar_text": "#F0EBFF",
    "menu_overlay": "#D9100E20",
    "menu_progress": "#9B83FF",
    "background_item": "#D91A1830",
    "background_item_selected": "#E12E2858",
    "background_item_disabled": "#D9472535",
    "background_sponsor_intermediate": "#CC7E5D2F",
    "background_sponsor_advanced": "#CC9A3D56",
    "edit_box_fill": "#261F3F",
    "edit_box_fill_selected": "#382D5B",
    "mod_category_fill": "#805D5A86",
    "text_background_fill": "#B324223A",
    "settings_category": "#A18AFF",
    "favorite_color": "#FF7A9C",
    "icon_color": "#EAE5FF",
    "primary_text": "#F3F0FF",
}

for filename in sys.argv[1:]:
    path = Path(filename)
    content = path.read_text(encoding="utf-8")
    for name, value in palette.items():
        pattern = rf'(<color name="{re.escape(name)}">)[^<]*(</color>)'
        content = re.sub(pattern, rf'\g<1>{value}\g<2>', content, count=1)
    path.write_text(content, encoding="utf-8")

print("Moon cosmic color palette applied.")
PY


cat > "$MODULE/src/main/res/drawable/moon_home_panel.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="14dp" />
    <gradient android:angle="0" android:startColor="#30265D" android:centerColor="#211D45" android:endColor="#15172F" />
    <stroke android:width="1dp" android:color="#806F64D8" />
</shape>
EOF

cat > "$MODULE/src/main/res/drawable/moon_play_button.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#88FFFFFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="12dp" />
            <gradient android:angle="0" android:startColor="#8B5CF6" android:centerColor="#695FE8" android:endColor="#3569D8" />
            <stroke android:width="1dp" android:color="#BBAEFFFF" />
        </shape>
    </item>
</ripple>
EOF

python3 - "$MODULE/src/main/res/layout/fragment_launcher.xml" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

header_anchor = '''                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/about_button"'''
header = '''                <LinearLayout
                    android:id="@+id/moon_home_brand"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginStart="@dimen/_12sdp"
                    android:layout_marginTop="@dimen/_12sdp"
                    android:layout_marginEnd="@dimen/_8sdp"
                    android:background="@drawable/moon_home_panel"
                    android:gravity="center_vertical"
                    android:orientation="horizontal"
                    android:paddingHorizontal="@dimen/_12sdp"
                    android:paddingVertical="@dimen/_12sdp">

                    <TextView
                        android:layout_width="@dimen/_42sdp"
                        android:layout_height="wrap_content"
                        android:gravity="center"
                        android:text="☾"
                        android:textColor="#C4B5FD"
                        android:textSize="@dimen/_34sdp" />

                    <LinearLayout
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_weight="1"
                        android:orientation="vertical">

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:letterSpacing="0.08"
                            android:text="MOON LAUNCHER"
                            android:textColor="#F4F0FF"
                            android:textSize="@dimen/_15sdp"
                            android:textStyle="bold" />

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:layout_marginTop="3dp"
                            android:letterSpacing="0.03"
                            android:text="ТВОЙ МИР. ТВОИ ПРАВИЛА."
                            android:textColor="#C4B5FD"
                            android:textSize="@dimen/_9sdp" />

                    </LinearLayout>
                </LinearLayout>

''' + header_anchor

if 'android:id="@+id/moon_home_brand"' not in text:
    if text.count(header_anchor) != 1:
        raise SystemExit("Could not safely locate the home menu insertion point.")
    text = text.replace(header_anchor, header, 1)

version_anchor = '''                    android:id="@+id/version"
                    android:layout_width="0dp"'''
version_replacement = '''                    android:id="@+id/version"
                    android:background="@drawable/moon_home_panel"
                    android:paddingHorizontal="@dimen/_6sdp"
                    android:layout_width="0dp"'''
if 'android:id="@+id/version"\n                    android:background="@drawable/moon_home_panel"' not in text:
    if text.count(version_anchor) != 1:
        raise SystemExit("Could not safely locate the selected-version card.")
    text = text.replace(version_anchor, version_replacement, 1)

play_anchor = '''                    android:id="@+id/play_button"
                    android:layout_width="0dp"'''
play_replacement = '''                    android:id="@+id/play_button"
                    android:background="@drawable/moon_play_button"
                    android:textColor="#FFFFFF"
                    android:textStyle="bold"
                    android:layout_width="0dp"'''
if 'android:id="@+id/play_button"\n                    android:background="@drawable/moon_play_button"' not in text:
    if text.count(play_anchor) != 1:
        raise SystemExit("Could not safely locate the play button.")
    text = text.replace(play_anchor, play_replacement, 1)

path.write_text(text, encoding="utf-8")
print("Moon Launcher home branding, version card and play button applied.")
PY


ICON_DIR="$MODULE/src/main/res/drawable-nodpi"
mkdir -p "$ICON_DIR"
curl --fail --location --silent --show-error --retry 3 --max-time 60 \
  "https://moon-launcher.pages.dev/assets/moon-logo.webp" \
  -o "$ICON_DIR/moon_logo.webp"

python3 - "$ICON_DIR/moon_logo.webp" "$MODULE/src/main/res/mipmap-anydpi-v26/ic_launcher.xml" "$MODULE/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml" "$MODULE/src/main/res/drawable/ic_launcher_background.xml" <<'PY'
from pathlib import Path
import sys

icon = Path(sys.argv[1])
data = icon.read_bytes()
if len(data) < 16 or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
    raise SystemExit("The website icon URL did not return a valid WebP image.")
if len(data) > 2_000_000:
    raise SystemExit("The website icon is unexpectedly large; refusing to package it.")
print(f"Verified official Moon website icon: {len(data)} bytes")

for filename in sys.argv[2:4]:
    path = Path(filename)
    content = path.read_text(encoding="utf-8")
    old = '@mipmap/ic_launcher_foreground'
    new = '@drawable/moon_logo'
    if old in content:
        content = content.replace(old, new)
    elif new not in content:
        raise SystemExit(f"Could not safely update adaptive icon: {path}")
    path.write_text(content, encoding="utf-8")

background = Path(sys.argv[4])
background.write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient
        android:angle="45"
        android:startColor="#080916"
        android:centerColor="#21164B"
        android:endColor="#080916"
        android:type="linear" />
    <size android:height="3dp" />
</shape>
""", encoding="utf-8")
PY

grep -Fq 'applicationId = appId' "$BUILD_FILE"
grep -Fq 'launcher_app_name=Moon Launcher' "$MODULE/gradle.properties"
echo "Moon Launcher identity and dark cosmic palette prepared on Zalith Launcher 1."


# Merge renderer implementations from the pinned Zalith Launcher 2 native packages
# while keeping Zalith Launcher 1 as Moon Launcher's Android launcher base.
cat > "$MODULE/src/main/java/com/movtery/zalithlauncher/renderer/renderers/KopperZinkRenderer.kt" <<'EOF'
package com.movtery.zalithlauncher.renderer.renderers

import com.movtery.zalithlauncher.renderer.RendererInterface

class KopperZinkRenderer : RendererInterface {
    override fun getRendererId(): String = "opengles3_desktopgl_zink_kopper"
    override fun getUniqueIdentifier(): String = "0fa435e2-46df-45c9-906c-b29606aaef00"
    override fun getRendererName(): String = "Kopper Zink"
    override fun getRendererEnv(): Lazy<Map<String, String>> = lazy { mapOf("LIBGL_ES" to "3") }
    override fun getDlopenLibrary(): Lazy<List<String>> = lazy { emptyList() }
    override fun getRendererLibrary(): String = "libglxshim.so"
    override fun getRendererEGL(): String = "libEGL_mesa.so"
}
EOF

cat > "$MODULE/src/main/java/com/movtery/zalithlauncher/renderer/renderers/NGGL4ESRenderer.kt" <<'EOF'
package com.movtery.zalithlauncher.renderer.renderers

import com.movtery.zalithlauncher.renderer.RendererInterface

class NGGL4ESRenderer : RendererInterface {
    override fun getRendererId(): String = "opengles3"
    override fun getUniqueIdentifier(): String = "e7b90ed6-e518-4d4e-93dc-5c7133cd5b31"
    override fun getRendererName(): String = "Krypton Wrapper"
    override fun getRendererEnv(): Lazy<Map<String, String>> = lazy {
        mapOf(
            "LIBGL_USE_MC_COLOR" to "1",
            "LIBGL_GL" to "31",
            "LIBGL_ES" to "3",
            "LIBGL_NORMALIZE" to "1",
            "LIBGL_NOERROR" to "1"
        )
    }
    override fun getDlopenLibrary(): Lazy<List<String>> = lazy { emptyList() }
    override fun getRendererLibrary(): String = "libng_gl4es.so"
}
EOF

cat > "$MODULE/src/main/java/com/movtery/zalithlauncher/renderer/renderers/MobileGluesRenderer.kt" <<'EOF'
package com.movtery.zalithlauncher.renderer.renderers

import com.movtery.zalithlauncher.renderer.RendererInterface
import com.movtery.zalithlauncher.utils.path.PathManager
import java.io.File

class MobileGluesRenderer : RendererInterface {
    override fun getRendererId(): String = "opengles3_mobileglues"
    override fun getUniqueIdentifier(): String = "acaf8100-bbaf-4d68-b30d-38bf42fcd640"
    override fun getRendererName(): String = "MobileGlues"
    override fun getRendererEnv(): Lazy<Map<String, String>> = lazy {
        val configDirectory = File(PathManager.DIR_FILE, "mobileglues").apply { mkdirs() }
        mapOf(
            "LIBGL_ES" to "3",
            "LIBGL_EGL" to "libmobileglues.so",
            "MG_DIR_PATH" to configDirectory.absolutePath
        )
    }
    override fun getDlopenLibrary(): Lazy<List<String>> = lazy { emptyList() }
    override fun getRendererLibrary(): String = "libmobileglues.so"
    override fun getRendererEGL(): String = "libmobileglues.so"
}
EOF

cat > "$MODULE/src/main/java/com/movtery/zalithlauncher/renderer/renderers/VGPURenderer.kt" <<'EOF'
package com.movtery.zalithlauncher.renderer.renderers

import com.movtery.zalithlauncher.renderer.RendererInterface

/**
 * Legacy FCL VGPU backend. Upstream lists support through Minecraft 1.16.5 only.
 */
class VGPURenderer : RendererInterface {
    override fun getRendererId(): String = "opengles2"
    override fun getUniqueIdentifier(): String = "0fb718e4-64e3-83d4-a974-8204ea1d9f9f"
    override fun getRendererName(): String = "VGPU (до 1.16.5)"
    override fun getRendererEnv(): Lazy<Map<String, String>> = lazy { emptyMap() }
    override fun getDlopenLibrary(): Lazy<List<String>> = lazy { emptyList() }
    override fun getRendererLibrary(): String = "libvgpu.so"
    override fun getRendererEGL(): String = "libEGL.so"
}
EOF

python3 - "$MODULE/src/main/java/com/movtery/zalithlauncher/renderer/Renderers.kt" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

anchor = "import com.movtery.zalithlauncher.renderer.renderers.GL4ESRenderer\n"
extra = (
    "import com.movtery.zalithlauncher.renderer.renderers.KopperZinkRenderer\n"
    "import com.movtery.zalithlauncher.renderer.renderers.MobileGluesRenderer\n"
    "import com.movtery.zalithlauncher.renderer.renderers.NGGL4ESRenderer\n"
    "import com.movtery.zalithlauncher.renderer.renderers.VGPURenderer\n"
)
if anchor not in text:
    if not all(line in text for line in extra.splitlines()):
        raise SystemExit("Could not locate renderer import insertion point.")
else:
    text = text.replace(anchor, anchor + extra, 1)

old_list = """        addRenderers(
            GL4ESRenderer(),
            VulkanZinkRenderer(),
            VirGLRenderer(),
            FreedrenoRenderer(),
            PanfrostRenderer()
        )"""
new_list = """        addRenderers(
            NGGL4ESRenderer(),
            GL4ESRenderer(),
            VGPURenderer(),
            KopperZinkRenderer(),
            MobileGluesRenderer(),
            VirGLRenderer(),
            FreedrenoRenderer(),
            PanfrostRenderer()
        )"""
if old_list in text:
    text = text.replace(old_list, new_list, 1)
elif new_list not in text:
    raise SystemExit("Could not safely replace the built-in renderer list.")

old_check = 'if (renderer.getRendererId().contains("vulkan") && !deviceHasVulkan) return@forEach'
new_check = 'if ((renderer.getRendererId().contains("vulkan") || renderer.getRendererId().contains("zink_kopper")) && !deviceHasVulkan) return@forEach'
if old_check in text:
    text = text.replace(old_check, new_check, 1)
elif new_check not in text:
    raise SystemExit("Could not locate Vulkan compatibility check.")

path.write_text(text, encoding="utf-8")
PY

python3 - "$MODULE/src/main/java/net/kdt/pojavlaunch/utils/JREUtils.java" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
old = '        if (!rendererId.startsWith("opengles")) {\n            envMap.put("MESA_LOADER_DRIVER_OVERRIDE", "zink");'
new = '        if (!rendererId.startsWith("opengles") || rendererId.contains("zink_kopper")) {\n            envMap.put("MESA_LOADER_DRIVER_OVERRIDE", "zink");\n            envMap.put("MESA_GL_VERSION_OVERRIDE", "4.6");\n            envMap.put("MESA_GLSL_VERSION_OVERRIDE", "460");'
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not safely enable Mesa setup for Kopper Zink.")
path.write_text(text, encoding="utf-8")
PY

python3 - "$MODULE/src/main/java/com/movtery/zalithlauncher/plugins/renderer/RendererPluginManager.kt" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

if "import org.json.JSONArray" not in text:
    anchor = "import net.kdt.pojavlaunch.utils.ZipUtils\n"
    if anchor not in text:
        raise SystemExit("Could not locate renderer plugin imports.")
    text = text.replace(anchor, anchor + "import org.json.JSONArray\nimport org.json.JSONObject\n", 1)

old_prefix = """        if (info.flags and ApplicationInfo.FLAG_SYSTEM == 0) {
            val metaData = info.metaData ?: return
            if (
                metaData.getBoolean("fclPlugin", false) ||"""
new_prefix = """        if (info.flags and ApplicationInfo.FLAG_SYSTEM == 0) {
            val metaData = info.metaData ?: return
            if (metaData.containsKey("fclPlugin_V2")) {
                parseV2Plugin(context, info, metaData)
                return
            }
            if (
                metaData.getBoolean("fclPlugin", false) ||"""
if old_prefix in text:
    text = text.replace(old_prefix, new_prefix, 1)
elif new_prefix not in text:
    raise SystemExit("Could not safely insert the FCL renderer V2 plugin check.")

helper = r'''
    /**
     * FCL / Zalith Renderer Plugin V2 support.
     * Paths prefixed with **| refer to native libraries inside the plugin APK.
     */
    private fun parseV2Plugin(
        context: Context,
        info: ApplicationInfo,
        metaData: android.os.Bundle
    ) {
        val configResource = runCatching { metaData.getInt("fclPlugin_V2", 0) }.getOrDefault(0)
        if (configResource == 0) return

        val configText = runCatching {
            context.packageManager.getResourcesForApplication(info).getString(configResource)
        }.getOrElse { error ->
            Logging.e("RendererPlugin", "Failed to read V2 renderer config from ${info.packageName}", error)
            return
        }
        val config = runCatching { JSONObject(configText) }.getOrElse { error ->
            Logging.e("RendererPlugin", "Invalid V2 renderer config from ${info.packageName}", error)
            return
        }

        val nativeDirectory = info.nativeLibraryDir
        val rendererId = config.optString("rendererId").takeIf { it.isNotBlank() } ?: return
        val displayName = config.optString("displayName").takeIf { it.isNotBlank() } ?: info.packageName

        fun pluginPath(value: String): String =
            if (value.startsWith("**|")) "/${value.removePrefix("**|")}" else value

        fun envPath(key: String, value: String): String {
            if (!value.startsWith("**|")) return value
            val library = value.removePrefix("**|")
            return if (key == "LIB_MESA_NAME" || key == "MESA_LIBRARY" || key == "DLOPEN") {
                library
            } else {
                "$nativeDirectory/$library"
            }
        }

        val environment = mutableMapOf<String, String>()
        val dlopen = mutableListOf<String>()

        fun addDlopen(raw: String) {
            raw.split(',').map { it.trim().removePrefix("**|") }
                .filter { it.isNotEmpty() }
                .forEach { dlopen.add(it) }
        }

        val entries = config.optJSONArray("env") ?: JSONArray()
        for (index in 0 until entries.length()) {
            val entry = entries.optJSONObject(index) ?: continue
            val type = entry.optString("type")
            val key = entry.optString("key")
            if (key.isBlank()) continue

            when (type) {
                "NormalEnv" -> {
                    val value = envPath(key, entry.optString("value"))
                    if (key == "DLOPEN") addDlopen(value)
                    else environment[key] = value
                }
                "SelectableEnv" -> {
                    val enabled = entry.isNull("check") || entry.optBoolean("check", true)
                    val value = entry.optJSONObject("items")?.optString("defaultValue").orEmpty()
                    if (enabled && value.isNotEmpty()) environment[key] = envPath(key, value)
                }
                "CustomizableEnv" -> {
                    val value = entry.optString("defaultValue", "")
                    if (value.isNotEmpty() && value != "null") environment[key] = envPath(key, value)
                }
                "ToggleableEnv" -> {
                    if (entry.optBoolean("toggle", true)) {
                        environment[key] = envPath(key, entry.optString("value"))
                    }
                }
            }
        }

        val extraDlopen = config.optJSONArray("dlopenLibPaths") ?: JSONArray()
        for (index in 0 until extraDlopen.length()) {
            addDlopen(extraDlopen.optString(index))
        }

        val finalRendererId = environment.remove("POJAV_RENDERER") ?: rendererId
        val label = runCatching {
            context.packageManager.getApplicationLabel(info).toString()
        }.getOrDefault(info.packageName)
        val plugin = ApkRendererPlugin(
            finalRendererId,
            "$displayName (${context.getString(R.string.setting_renderer_from_plugins, label)})",
            info.packageName,
            pluginPath(config.optString("rendererGLPath")),
            pluginPath(config.optString("rendererEGLPath")).progressEglName(nativeDirectory),
            nativeDirectory,
            environment,
            dlopen.distinct(),
            info.packageName
        )
        rendererPluginList.removeAll { it.uniqueIdentifier == plugin.uniqueIdentifier }
        apkRendererPluginList.removeAll { it.uniqueIdentifier == plugin.uniqueIdentifier }
        rendererPluginList.add(plugin)
        apkRendererPluginList.add(plugin)
    }

'''
anchor = "    private fun String.progressEglName(libPath: String): String =\n"
if helper.strip() not in text:
    if anchor not in text:
        raise SystemExit("Could not locate V2 renderer helper insertion point.")
    text = text.replace(anchor, helper + anchor, 1)

path.write_text(text, encoding="utf-8")
print("Renderer union and FCL/Zalith V2 plugin support applied.")
PY

cat > "$MODULE/src/main/res/raw/moon_renderer_sources.txt" <<'EOF'
Moon Launcher renderer components
Base launcher: Zalith Launcher 1.
Additional built-in implementations are adapted from Zalith Launcher 2:
- NG-GL4ES / Krypton Wrapper
- Kopper Zink
- MobileGlues
Original Zalith Launcher 1 implementations retained:
- GL4ES
- VGPU (legacy FCL backend; Minecraft up to 1.16.5)
- VirGL
- Freedreno
- Panfrost
Renderer plugins: FCL/Zalith V1 and FCL Renderer Plugin V2 metadata format.
Compatibility layers and Vulkan GPU drivers are not listed as standalone renderers.
See the project repository's android/RENDERER_SOURCES.md for source and license references.
EOF

python3 - "$MODULE/gradle.properties" <<'PY'
from pathlib import Path
import sys
path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
text = text.replace("launcher_version_code=1020", "launcher_version_code=1041")
text = text.replace("launcher_version_name=0.2.0-alpha1", "launcher_version_name=0.4.0-alpha2")
path.write_text(text, encoding="utf-8")
PY

grep -Fq 'applicationId = appId' "$BUILD_FILE"
grep -Fq 'launcher_app_name=Moon Launcher' "$MODULE/gradle.properties"
echo "Moon Launcher renderer superset prepared on Zalith Launcher 1."
bash android/patches/alpha4-design.sh
bash android/patches/add-moon-account.sh

