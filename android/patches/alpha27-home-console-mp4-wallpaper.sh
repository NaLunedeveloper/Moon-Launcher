#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"
ACTIVITY_LAYOUT="$RES/layout/activity_launcher.xml"
TOP_LAYOUT="$RES/layout/activity_launcher.xml"
HOME_CONTROLLER="$JAVA/ui/view/MoonHomeUiController.kt"
VIDEO_VIEW="$JAVA/ui/view/MoonVideoWallpaperView.kt"
SETTINGS_LAYOUT="$RES/layout/settings_fragment_experimental.xml"
SETTINGS="$JAVA/ui/fragment/settings/ExperimentalSettingsFragment.kt"
LAUNCHER="$MODULE/src/main/java/net/kdt/pojavlaunch/LauncherActivity.java"
PROPERTIES="$MODULE/gradle.properties"

for file in "$ACTIVITY_LAYOUT" "$HOME_CONTROLLER" "$SETTINGS_LAYOUT" "$SETTINGS" "$LAUNCHER" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Alpha 27 source is missing: $file" >&2; exit 1; }
done

mkdir -p "$(dirname "$VIDEO_VIEW")"

# ---------------------------------------------------------------------------
# 1) Restore the original two-column home composition and remove the Moon hero.
#    Landscape: player left, compact statistics upper-right, play dock below.
#    Portrait: player, statistics and play dock remain stacked responsively.
# ---------------------------------------------------------------------------
cat > "$HOME_CONTROLLER" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.content.res.Configuration
import android.view.View
import androidx.constraintlayout.widget.ConstraintLayout
import androidx.constraintlayout.widget.ConstraintSet
import com.movtery.zalithlauncher.R
import java.util.WeakHashMap

object MoonHomeUiController {
    private val baselineLayouts = WeakHashMap<ConstraintLayout, ConstraintSet>()

    @JvmStatic
    fun refresh(root: View) {
        val prefs = root.context.getSharedPreferences("moon_home_ui", Context.MODE_PRIVATE)
        val player = root.findViewById<View>(R.id.moon_player_panel) ?: return
        val stats = root.findViewById<View>(R.id.moon_play_stats) ?: return
        val brand = root.findViewById<View>(R.id.moon_home_brand) ?: return
        val dock = root.findViewById<View>(R.id.moon_play_dock) ?: return
        val parent = player.parent as? ConstraintLayout ?: return

        player.visibility = if (prefs.getBoolean("show_player", true)) View.VISIBLE else View.GONE
        stats.visibility = if (prefs.getBoolean("show_stats", true)) View.VISIBLE else View.GONE

        val baseline = synchronized(baselineLayouts) {
            baselineLayouts[parent] ?: ConstraintSet().also {
                it.clone(parent)
                baselineLayouts[parent] = it
            }
        }
        val config = root.resources.configuration
        val stackPortrait = config.orientation == Configuration.ORIENTATION_PORTRAIT ||
            config.screenWidthDp < 640
        val constraints = ConstraintSet().apply { clone(baseline) }

        fun dp(value: Int): Int =
            (value * root.resources.displayMetrics.density + 0.5f).toInt()

        if (stackPortrait) {
            val availableHeight = config.screenHeightDp
            val playerHeight = when {
                availableHeight < 650 -> dp(168)
                availableHeight < 760 -> dp(188)
                else -> dp(205)
            }

            constraints.clear(R.id.moon_player_panel)
            constraints.constrainWidth(R.id.moon_player_panel, 0)
            constraints.constrainHeight(R.id.moon_player_panel, playerHeight)
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.START,
                ConstraintSet.PARENT_ID, ConstraintSet.START, dp(8)
            )
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.END,
                ConstraintSet.PARENT_ID, ConstraintSet.END, dp(8)
            )
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.TOP,
                ConstraintSet.PARENT_ID, ConstraintSet.TOP, dp(7)
            )
            constraints.connect(
                R.id.moon_player_panel, ConstraintSet.BOTTOM,
                R.id.moon_play_stats, ConstraintSet.TOP, dp(6)
            )

            constraints.clear(R.id.moon_play_stats)
            constraints.constrainWidth(R.id.moon_play_stats, 0)
            constraints.constrainHeight(R.id.moon_play_stats, ConstraintSet.WRAP_CONTENT)
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.START,
                ConstraintSet.PARENT_ID, ConstraintSet.START, dp(8)
            )
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.END,
                ConstraintSet.PARENT_ID, ConstraintSet.END, dp(8)
            )
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.TOP,
                R.id.moon_player_panel, ConstraintSet.BOTTOM, dp(6)
            )
            constraints.connect(
                R.id.moon_play_stats, ConstraintSet.BOTTOM,
                R.id.moon_play_dock, ConstraintSet.TOP, dp(7)
            )
            constraints.setVerticalBias(R.id.moon_play_stats, 0f)
        } else {
            // In landscape the stats card returns to the compact upper-right
            // position from the original home screen; no empty banner row remains.
            constraints.clear(R.id.moon_play_stats, ConstraintSet.BOTTOM)
            constraints.constrainHeight(R.id.moon_play_stats, ConstraintSet.WRAP_CONTENT)
            constraints.setVerticalBias(R.id.moon_play_stats, 0f)
        }

        // The large Moon wordmark/banner is deliberately removed from the home UI.
        brand.visibility = View.GONE
        brand.isClickable = false
        brand.isFocusable = false
        brand.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO

        player.elevation = dp(10).toFloat()
        stats.elevation = dp(10).toFloat()
        dock.elevation = dp(12).toFloat()

        constraints.applyTo(parent)
        parent.requestLayout()
    }
}
KOTLIN

# ---------------------------------------------------------------------------
# 2) Put the existing server-authorized Console control at the right edge,
#    directly before Settings. Keep the website and catalog controls on the left.
# ---------------------------------------------------------------------------
python3 - "$TOP_LAYOUT" <<'PY'
from pathlib import Path
import re, sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

def update_tag(source: str, view_id: str, attr: str, value: str) -> str:
    pattern = re.compile(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/' +
        re.escape(view_id) + r'")[^>]*>',
        re.DOTALL
    )
    matches = list(pattern.finditer(source))
    if len(matches) != 1:
        raise SystemExit(f"Expected one {view_id} view; found {len(matches)}")
    tag = matches[0].group(0)
    attr_pattern = re.compile(r'\s+app:' + re.escape(attr) + r'="[^"]*"')
    tag2, count = attr_pattern.subn(
        '\n            app:' + attr + '="' + value + '"', tag, count=1
    )
    if count != 1:
        raise SystemExit(f"Could not update {view_id} {attr}")
    return source[:matches[0].start()] + tag2 + source[matches[0].end():]

text = update_tag(text, "moon_console_button", "layout_constraintEnd_toStartOf", "@id/setting_button")
text = update_tag(text, "moon_top_catalog_group", "layout_constraintEnd_toStartOf", "@id/moon_console_button")

if 'android:id="@+id/moon_console_button"' not in text:
    raise SystemExit("The protected Console shortcut was not found.")
path.write_text(text, encoding="utf-8")
print("Console is now positioned at the right of the toolbar, before Settings.")
PY

# ---------------------------------------------------------------------------
# 3) Add a silent, looping MP4 wallpaper surface, independent of the existing
#    animated stars/nebula overlay. The selected SAF URI is persisted across
#    restarts with a read grant; no video is bundled into the APK.
# ---------------------------------------------------------------------------
cat > "$VIDEO_VIEW" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.graphics.SurfaceTexture
import android.media.MediaPlayer
import android.net.Uri
import android.util.AttributeSet
import android.view.Surface
import android.view.TextureView
import java.lang.ref.WeakReference
import java.util.concurrent.CopyOnWriteArrayList

/**
 * Optional user-selected silent MP4 background for the launcher home screen.
 * The video loops continuously and sits below the Moon particle overlay.
 */
class MoonVideoWallpaperView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : TextureView(context, attrs, defStyleAttr), TextureView.SurfaceTextureListener {

    private var mediaPlayer: MediaPlayer? = null
    private var mediaSurface: Surface? = null
    private var activeUri: String? = null
    private var prepared = false

    init {
        isOpaque = false
        isClickable = false
        isFocusable = false
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        surfaceTextureListener = this
        instances.add(WeakReference(this))
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        instances.removeAll { it.get() == null || it.get() === this }
        instances.add(WeakReference(this))
        refreshVideo()
    }

    override fun onDetachedFromWindow() {
        releasePlayer()
        instances.removeAll { it.get() == null || it.get() === this }
        super.onDetachedFromWindow()
    }

    override fun onWindowVisibilityChanged(visibility: Int) {
        super.onWindowVisibilityChanged(visibility)
        if (visibility == VISIBLE) {
            refreshVideo()
        } else {
            pausePlayer()
        }
    }

    override fun onSurfaceTextureAvailable(surfaceTexture: SurfaceTexture, width: Int, height: Int) {
        refreshVideo()
    }

    override fun onSurfaceTextureSizeChanged(surfaceTexture: SurfaceTexture, width: Int, height: Int) = Unit

    override fun onSurfaceTextureDestroyed(surfaceTexture: SurfaceTexture): Boolean {
        releasePlayer()
        return true
    }

    override fun onSurfaceTextureUpdated(surfaceTexture: SurfaceTexture) = Unit

    private fun refreshVideo() {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val uriString = if (prefs.getBoolean(KEY_USE_VIDEO, false)) {
            prefs.getString(KEY_VIDEO_URI, null)
        } else null

        if (uriString.isNullOrBlank()) {
            activeUri = null
            releasePlayer()
            return
        }

        if (!isAvailable) return
        if (activeUri == uriString && mediaPlayer != null) {
            resumePlayerIfVisible()
            return
        }

        releasePlayer()
        activeUri = uriString
        val texture = surfaceTexture ?: return
        val player = MediaPlayer()
        mediaPlayer = player
        prepared = false

        try {
            val surface = Surface(texture)
            mediaSurface = surface
            player.setSurface(surface)
            player.setDataSource(context, Uri.parse(uriString))
            player.isLooping = true
            player.setVolume(0f, 0f)
            player.setOnPreparedListener { ready ->
                if (mediaPlayer !== ready) return@setOnPreparedListener
                prepared = true
                ready.isLooping = true
                ready.setVolume(0f, 0f)
                ready.setVideoScalingMode(MediaPlayer.VIDEO_SCALING_MODE_SCALE_TO_FIT_WITH_CROPPING)
                resumePlayerIfVisible()
            }
            player.setOnErrorListener { failed, _, _ ->
                if (mediaPlayer === failed) {
                    releasePlayer()
                    activeUri = null
                }
                true
            }
            player.prepareAsync()
        } catch (_: Exception) {
            releasePlayer()
            activeUri = null
        }
    }

    private fun resumePlayerIfVisible() {
        val player = mediaPlayer ?: return
        if (!prepared || windowVisibility != VISIBLE || !isShown) return
        try {
            if (!player.isPlaying) player.start()
        } catch (_: IllegalStateException) {
            releasePlayer()
        }
    }

    private fun pausePlayer() {
        val player = mediaPlayer ?: return
        try {
            if (prepared && player.isPlaying) player.pause()
        } catch (_: IllegalStateException) {
            releasePlayer()
        }
    }

    private fun releasePlayer() {
        prepared = false
        try {
            mediaPlayer?.setOnPreparedListener(null)
            mediaPlayer?.setOnErrorListener(null)
            mediaPlayer?.release()
        } catch (_: Exception) {
            // A media session can finish while the Activity is rotating.
        }
        mediaPlayer = null
        try {
            mediaSurface?.release()
        } catch (_: Exception) {
            // Surface may already have been detached by TextureView.
        }
        mediaSurface = null
    }

    companion object {
        private const val PREFS = "moon_live_wallpaper"
        private const val KEY_USE_VIDEO = "use_video"
        private const val KEY_VIDEO_URI = "video_uri"
        private val instances = CopyOnWriteArrayList<WeakReference<MoonVideoWallpaperView>>()

        @JvmStatic
        fun refreshAll() {
            instances.removeAll { ref ->
                val view = ref.get()
                if (view == null) true
                else {
                    view.post { view.refreshVideo() }
                    false
                }
            }
        }
    }
}
KOTLIN

# Add the TextureView between the regular background image and Moon particle overlay.
python3 - "$ACTIVITY_LAYOUT" <<'PY'
from pathlib import Path
import re, sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
if 'android:id="@+id/moon_video_wallpaper"' not in text:
    pattern = re.compile(
        r'(<com\.movtery\.zalithlauncher\.ui\.view\.MoonLiveWallpaperView\b[^>]*>)',
        re.DOTALL
    )
    match = pattern.search(text)
    if not match:
        raise SystemExit("Cannot find the existing Moon particle wallpaper view.")
    video = '''<com.movtery.zalithlauncher.ui.view.MoonVideoWallpaperView
        android:id="@+id/moon_video_wallpaper"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:clickable="false"
        android:focusable="false" />

    '''
    text = text[:match.start()] + video + text[match.start():]
path.write_text(text, encoding="utf-8")
print("Optional user MP4 wallpaper layer installed below the Moon particle overlay.")
PY

# Add MP4 picker and reset controls to the existing Moon Live Wallpaper settings.
python3 - "$SETTINGS_LAYOUT" "$SETTINGS" <<'PY'
from pathlib import Path
import sys

layout_path, settings_path = map(Path, sys.argv[1:3])
layout = layout_path.read_text(encoding="utf-8")

if 'android:id="@+id/moonWallpaperVideoButton"' not in layout:
    marker = '''            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:layout_marginBottom="@dimen/_8sdp"
                android:text="Режимы: лунная пыль, туманность, северное сияние и метеоры. Эффекты накладываются поверх выбранных обоев."'''
    block = '''            <LinearLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:gravity="center_vertical"
                android:orientation="horizontal"
                android:paddingHorizontal="@dimen/_12sdp"
                android:paddingTop="@dimen/_8sdp">
                <com.movtery.zalithlauncher.ui.view.AnimButton
                    android:id="@+id/moonWallpaperVideoButton"
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_weight="1"
                    android:text="ВЫБРАТЬ MP4"
                    android:textAllCaps="false" />
                <com.movtery.zalithlauncher.ui.view.AnimButton
                    android:id="@+id/moonWallpaperVideoResetButton"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_marginStart="@dimen/_8sdp"
                    android:text="СБРОСИТЬ"
                    android:textAllCaps="false" />
            </LinearLayout>
            <TextView
                android:id="@+id/moonWallpaperVideoLabel"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:layout_marginVertical="@dimen/_6sdp"
                android:text="Видео не выбрано"
                android:textColor="@color/black_or_white"
                android:textSize="@dimen/_11ssp" />

''' + marker
    if layout.count(marker) != 1:
        raise SystemExit("Cannot locate Moon wallpaper settings footer.")
    layout = layout.replace(marker, block, 1)
    layout_path.write_text(layout, encoding="utf-8")

settings = settings_path.read_text(encoding="utf-8")
imports = [
    "import android.content.Intent",
    "import android.widget.Toast",
    "import androidx.activity.result.contract.ActivityResultContracts",
    "import com.movtery.zalithlauncher.ui.view.MoonVideoWallpaperView"
]
anchor = "import android.os.Bundle\n"
for item in imports:
    if item not in settings:
        if anchor not in settings:
            raise SystemExit("Cannot locate ExperimentalSettingsFragment imports.")
        settings = settings.replace(anchor, anchor + item + "\n", 1)

property_marker = "    private lateinit var binding: SettingsFragmentExperimentalBinding\n"
if "private val pickMoonWallpaperVideo" not in settings:
    property_code = '''
    private val pickMoonWallpaperVideo =
        registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            val fragmentContext = context
            if (uri == null || fragmentContext == null) return@registerForActivityResult
            val resolver = fragmentContext.contentResolver
            val mimeType = resolver.getType(uri)
            if (mimeType != null && !mimeType.equals("video/mp4", ignoreCase = true)) {
                Toast.makeText(fragmentContext, "Выбери файл MP4", Toast.LENGTH_LONG).show()
                return@registerForActivityResult
            }
            try {
                resolver.takePersistableUriPermission(
                    uri, Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            } catch (_: SecurityException) {
                Toast.makeText(fragmentContext, "Не удалось сохранить доступ к видео", Toast.LENGTH_LONG).show()
                return@registerForActivityResult
            }
            fragmentContext.getSharedPreferences("moon_live_wallpaper", android.content.Context.MODE_PRIVATE)
                .edit()
                .putString("video_uri", uri.toString())
                .putBoolean("use_video", true)
                .apply()
            if (this@ExperimentalSettingsFragment::binding.isInitialized) {
                binding.moonWallpaperVideoLabel.text = "MP4 выбран · видео воспроизводится без звука"
            }
            MoonVideoWallpaperView.refreshAll()
            Toast.makeText(fragmentContext, "Живые обои Moon обновлены", Toast.LENGTH_SHORT).show()
        }
'''
    if settings.count(property_marker) != 1:
        raise SystemExit("Cannot locate ExperimentalSettingsFragment binding field.")
    settings = settings.replace(property_marker, property_marker + property_code, 1)

listener_marker = "        val context = requireContext()\n"
if "binding.moonWallpaperVideoButton.setOnClickListener" not in settings:
    listeners = '''
        val moonVideoWallpaperPrefs = context.getSharedPreferences("moon_live_wallpaper", android.content.Context.MODE_PRIVATE)
        val savedVideoUri = moonVideoWallpaperPrefs.getString("video_uri", null)
        binding.moonWallpaperVideoLabel.text = if (
            moonVideoWallpaperPrefs.getBoolean("use_video", false) && !savedVideoUri.isNullOrBlank()
        ) "MP4 выбран · видео воспроизводится без звука" else "Видео не выбрано"

        binding.moonWallpaperVideoButton.setOnClickListener {
            pickMoonWallpaperVideo.launch(arrayOf("video/mp4"))
        }
        binding.moonWallpaperVideoResetButton.setOnClickListener {
            moonVideoWallpaperPrefs.edit()
                .remove("video_uri")
                .putBoolean("use_video", false)
                .apply()
            binding.moonWallpaperVideoLabel.text = "Видео не выбрано"
            MoonVideoWallpaperView.refreshAll()
        }
'''
    if settings.count(listener_marker) != 1:
        raise SystemExit("Cannot locate ExperimentalSettingsFragment onViewCreated context.")
    settings = settings.replace(listener_marker, listener_marker + listeners, 1)

settings_path.write_text(settings, encoding="utf-8")
print("MP4 selection, persistent file permission, loop playback and reset controls added.")
PY

# Bump version for the next feature release.
python3 - "$PROPERTIES" <<'PY'
from pathlib import Path
import re, sys
p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")
for key, value in (("launcher_version_code", "1078"), ("launcher_version_name", "0.6.6")):
    text, count = re.subn(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", text)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key}; found {count}.")
p.write_text(text, encoding="utf-8")
PY

# Focused invariants: don't silently ship a cosmetic-only or nonfunctional MP4 picker.
grep -q 'brand.visibility = View.GONE' "$HOME_CONTROLLER"
grep -q 'constraints.clear(R.id.moon_play_stats, ConstraintSet.BOTTOM)' "$HOME_CONTROLLER"
grep -q 'moon_console_button' "$TOP_LAYOUT"
grep -q 'layout_constraintEnd_toStartOf="@id/setting_button"' "$TOP_LAYOUT"
grep -q 'class MoonVideoWallpaperView' "$VIDEO_VIEW"
grep -q 'player.isLooping = true' "$VIDEO_VIEW"
grep -q 'player.setVolume(0f, 0f)' "$VIDEO_VIEW"
grep -q 'moon_video_wallpaper' "$ACTIVITY_LAYOUT"
grep -q 'moonWallpaperVideoButton' "$SETTINGS_LAYOUT"
grep -q 'pickMoonWallpaperVideo.launch(arrayOf("video/mp4"))' "$SETTINGS"
grep -q 'takePersistableUriPermission' "$SETTINGS"
grep -Fxq 'launcher_version_code=1078' "$PROPERTIES"
grep -Fxq 'launcher_version_name=0.6.6' "$PROPERTIES"

echo "Alpha 27: home hero/banner removed; two-column landscape home and responsive portrait stack restored."
echo "Alpha 27: protected Console shortcut placed at the right edge beside Settings."
echo "Alpha 27: user MP4 wallpaper picker, persistent URI access, silent looping and reset implemented."
echo "Moon Launcher 0.6.6 (build 1078) configured."
