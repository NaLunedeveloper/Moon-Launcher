#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"
VIEW="$JAVA/ui/view/MoonLiveWallpaperView.kt"
LAYOUT="$MODULE/src/main/res/layout/settings_fragment_experimental.xml"
SETTINGS="$JAVA/ui/fragment/settings/ExperimentalSettingsFragment.kt"
HOME="$MODULE/src/main/res/layout/fragment_launcher.xml"

python3 - "$VIEW" "$LAYOUT" "$SETTINGS" "$HOME" <<'PY'
from pathlib import Path
import sys

view_path, layout_path, settings_path, home_path = map(Path, sys.argv[1:5])
JAVA = view_path.parents[2]
MODULE = JAVA.parents[5]
view = view_path.read_text(encoding="utf-8")

def once(source, old, new, label):
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}")
    return source.replace(old, new, 1)

# Three independent quality controls are persisted with the existing wallpaper settings.
if "KEY_SHOW_STARS" not in view:
    view = once(
        view,
        "    private var intensity = 68\n    private var lastFrameTime = 0L",
        "    private var intensity = 68\n    private var showStars = true\n    private var showGlow = true\n    private var showMotion = true\n    private var lastFrameTime = 0L",
        "wallpaper quality state"
    )
    view = once(
        view,
        '        intensity = prefs.getInt(KEY_INTENSITY, 68).coerceIn(0, 100)\n',
        '        intensity = prefs.getInt(KEY_INTENSITY, 68).coerceIn(0, 100)\n        showStars = prefs.getBoolean(KEY_SHOW_STARS, true)\n        showGlow = prefs.getBoolean(KEY_SHOW_GLOW, true)\n        showMotion = prefs.getBoolean(KEY_SHOW_MOTION, true)\n',
        "wallpaper preference loading"
    )
    view = once(
        view,
        '        glowPaint.shader = glowA\n        glowPaint.alpha = (alphaScale * 180f).toInt()\n        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), glowPaint)\n        glowPaint.shader = glowB\n        glowPaint.alpha = (alphaScale * 145f).toInt()\n        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), glowPaint)\n        glowPaint.shader = null\n\n        drawStars(canvas, time, alphaScale)\n        when (style) {\n            0 -> drawMoonDust(canvas, time, alphaScale)\n            1 -> drawNebula(canvas, time, alphaScale)\n            2 -> drawAurora(canvas, time, alphaScale)\n            3 -> drawMeteors(canvas, time, alphaScale)\n        }',
        '        if (showGlow) {\n            glowPaint.shader = glowA\n            glowPaint.alpha = (alphaScale * 180f).toInt()\n            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), glowPaint)\n            glowPaint.shader = glowB\n            glowPaint.alpha = (alphaScale * 145f).toInt()\n            canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), glowPaint)\n            glowPaint.shader = null\n        }\n\n        if (showStars) drawStars(canvas, time, alphaScale)\n        if (showMotion) when (style) {\n            0 -> drawMoonDust(canvas, time, alphaScale)\n            1 -> drawNebula(canvas, time, alphaScale)\n            2 -> drawAurora(canvas, time, alphaScale)\n            3 -> drawMeteors(canvas, time, alphaScale)\n        }',
        "wallpaper draw controls"
    )
    view = once(
        view,
        '        private const val KEY_INTENSITY = "intensity"\n',
        '        private const val KEY_INTENSITY = "intensity"\n        private const val KEY_SHOW_STARS = "show_stars"\n        private const val KEY_SHOW_GLOW = "show_glow"\n        private const val KEY_SHOW_MOTION = "show_motion"\n',
        "wallpaper preference keys"
    )
    view_path.write_text(view, encoding="utf-8")

layout = layout_path.read_text(encoding="utf-8")
if 'android:id="@+id/moonWallpaperStars"' not in layout:
    marker = '''            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:layout_marginBottom="@dimen/_8sdp"
                android:text="Режимы: лунная пыль, туманность, северное сияние и метеоры. Эффекты накладываются поверх выбранных обоев."'''
    block = '''            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_centerVertical="true"
                    android:layout_toStartOf="@+id/moonWallpaperStars"
                    android:text="Звёздное небо"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonWallpaperStars"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_centerVertical="true"
                    android:layout_toStartOf="@+id/moonWallpaperGlow"
                    android:text="Мягкое свечение"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonWallpaperGlow"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_centerVertical="true"
                    android:layout_toStartOf="@+id/moonWallpaperMotion"
                    android:text="Движение и частицы"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonWallpaperMotion"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

''' + marker
    layout = once(layout, marker, block, "Moon wallpaper advanced switches")
    layout_path.write_text(layout, encoding="utf-8")

settings = settings_path.read_text(encoding="utf-8")
if "moonWallpaperStars.setOnCheckedChangeListener" not in settings:
    marker = "        MoonLiveWallpaperView.refreshAll()\n"
    block = '''        binding.moonWallpaperStars.isChecked = moonWallpaperPrefs.getBoolean("show_stars", true)
        binding.moonWallpaperStars.setOnCheckedChangeListener { _, checked ->
            moonWallpaperPrefs.edit().putBoolean("show_stars", checked).apply()
            MoonLiveWallpaperView.refreshAll()
        }
        binding.moonWallpaperGlow.isChecked = moonWallpaperPrefs.getBoolean("show_glow", true)
        binding.moonWallpaperGlow.setOnCheckedChangeListener { _, checked ->
            moonWallpaperPrefs.edit().putBoolean("show_glow", checked).apply()
            MoonLiveWallpaperView.refreshAll()
        }
        binding.moonWallpaperMotion.isChecked = moonWallpaperPrefs.getBoolean("show_motion", true)
        binding.moonWallpaperMotion.setOnCheckedChangeListener { _, checked ->
            moonWallpaperPrefs.edit().putBoolean("show_motion", checked).apply()
            MoonLiveWallpaperView.refreshAll()
        }
'''
    # Insert after the initial existing refresh call, which follows intensity setup.
    pos = settings.rfind(marker)
    if pos < 0:
        raise SystemExit("Cannot locate final Moon wallpaper settings refresh.")
    settings = settings[:pos] + block + settings[pos:]
    settings_path.write_text(settings, encoding="utf-8")

# Add persistent home-screen visibility controls to the same Moon settings section.
if 'android:id="@+id/moonShowPlayerPanel"' not in layout:
    summary = '''            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:layout_marginBottom="@dimen/_8sdp"
                android:text="Режимы: лунная пыль, туманность, северное сияние и метеоры. Эффекты накладываются поверх выбранных обоев."'''
    ui_controls = '''            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:layout_marginTop="@dimen/_8sdp"
                android:text="MOON UI"
                android:textColor="@color/settings_category"
                android:textStyle="bold" />

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_centerVertical="true"
                    android:layout_toStartOf="@+id/moonShowPlayerPanel"
                    android:text="Показывать 3D-персонажа"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonShowPlayerPanel"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_centerVertical="true"
                    android:layout_toStartOf="@+id/moonShowStatsCard"
                    android:text="Показывать статистику игры"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonShowStatsCard"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

''' + summary
    layout = once(layout, summary, ui_controls, "Moon UI visibility controls")
    layout_path.write_text(layout, encoding="utf-8")

if "moonShowPlayerPanel.setOnCheckedChangeListener" not in settings:
    ui_listeners = '''
        val moonUiPrefs = context.getSharedPreferences("moon_home_ui", Context.MODE_PRIVATE)
        binding.moonShowPlayerPanel.isChecked = moonUiPrefs.getBoolean("show_player", true)
        binding.moonShowPlayerPanel.setOnCheckedChangeListener { _, checked ->
            moonUiPrefs.edit().putBoolean("show_player", checked).apply()
        }
        binding.moonShowStatsCard.isChecked = moonUiPrefs.getBoolean("show_stats", true)
        binding.moonShowStatsCard.setOnCheckedChangeListener { _, checked ->
            moonUiPrefs.edit().putBoolean("show_stats", checked).apply()
        }
'''
    marker = "        MoonLiveWallpaperView.refreshAll()\n"
    pos = settings.rfind(marker)
    if pos < 0:
        raise SystemExit("Cannot locate final wallpaper refresh for Moon UI controls.")
    settings = settings[:pos] + ui_listeners + settings[pos:]
    settings_path.write_text(settings, encoding="utf-8")

controller = JAVA / "ui/view/MoonHomeUiController.kt"
controller.write_text('''package com.movtery.zalithlauncher.ui.view

import android.view.View
import com.movtery.zalithlauncher.R

object MoonHomeUiController {
    @JvmStatic
    fun refresh(root: View) {
        val prefs = root.context.getSharedPreferences("moon_home_ui", android.content.Context.MODE_PRIVATE)
        root.findViewById<View>(R.id.moon_player_panel)?.visibility =
            if (prefs.getBoolean("show_player", true)) View.VISIBLE else View.GONE
        root.findViewById<View>(R.id.moon_play_stats)?.visibility =
            if (prefs.getBoolean("show_stats", true)) View.VISIBLE else View.GONE
    }
}
''', encoding="utf-8")

menu_path = JAVA.parents[2] / "net/kdt/pojavlaunch/fragments/MainMenuFragment.java"
menu = menu_path.read_text(encoding="utf-8")
controller_import = "import com.movtery.zalithlauncher.ui.view.MoonHomeUiController;\n"
if controller_import not in menu:
    anchor_import = "import com.movtery.zalithlauncher.ui.subassembly.account.MoonPlayStats;\n"
    menu = once(menu, anchor_import, anchor_import + controller_import, "Moon home UI controller import")
menu = menu.replace(
    "MoonPlayStats.refresh(binding.getRoot());",
    "MoonPlayStats.refresh(binding.getRoot());\n        MoonHomeUiController.refresh(binding.getRoot());"
)
menu_path.write_text(menu, encoding="utf-8")

# Load the home layout before applying the frosted-glass treatment.
home = home_path.read_text(encoding="utf-8")

# Apply a frosted-glass treatment to the player and statistics surfaces.
res = MODULE / "src/main/res"
glass_drawable = res / "drawable/moon_glass_panel.xml"
glass_drawable.write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="90" android:startColor="#A83A4262" android:centerColor="#A8222945" android:endColor="#B51B2440" />
    <corners android:radius="22dp" />
    <stroke android:width="1dp" android:color="#99D8D0FF" />
</shape>
""", encoding="utf-8")
home = home.replace('android:background="@drawable/moon_player_panel"', 'android:background="@drawable/moon_glass_panel"')
home = home.replace('android:background="@drawable/moon_stats_panel"', 'android:background="@drawable/moon_glass_panel"')
home = home.replace('android:paddingHorizontal="@dimen/_12sdp"', 'android:paddingHorizontal="@dimen/_14sdp"', 1)
home = home.replace('android:paddingVertical="@dimen/_11sdp"', 'android:paddingVertical="@dimen/_13sdp"', 1)

# Enlarge the player column and the primary home elements while preserving landscape constraints.
if 'app:layout_constraintGuide_percent="0.34"' in home:
    home = once(home, 'app:layout_constraintGuide_percent="0.34"', 'app:layout_constraintGuide_percent="0.37"', "player column width")
# Improve the stats card's visual weight without changing its placement or behavior.
home = home.replace('android:paddingHorizontal="@dimen/_9sdp"', 'android:paddingHorizontal="@dimen/_12sdp"', 1)
home = home.replace('android:paddingVertical="@dimen/_9sdp"', 'android:paddingVertical="@dimen/_11sdp"', 1)
home = home.replace('android:textSize="@dimen/_12ssp"\n                        android:textStyle="bold" />', 'android:textSize="@dimen/_14ssp"\n                        android:textStyle="bold" />', 1)
home = once(home, 'android:textSize="@dimen/_25ssp"', 'android:textSize="@dimen/_30ssp"', "Moon wordmark size")
home = once(home, 'android:textSize="@dimen/_58ssp"', 'android:textSize="@dimen/_64ssp"', "Moon crescent size")
home = home.replace('android:layout_height="@dimen/_46sdp"\n                    android:layout_marginBottom="@dimen/_94sdp"', 'android:layout_height="@dimen/_50sdp"\\n                    android:layout_marginBottom="@dimen/_88sdp"', 1)
home_path.write_text(home, encoding="utf-8")
print("Alpha 10 Moon UI evolution patch applied.")
PY
