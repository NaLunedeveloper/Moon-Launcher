#!/usr/bin/env python3
"""Alpha 41: Moon vector home icons and the synthetic GPU benchmark screen."""
from __future__ import annotations

import shutil
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java"
HOME = JAVA / "com/movtery/zalithlauncher/ui/view/MoonHomePanels.kt"
VIDEO = JAVA / "com/movtery/zalithlauncher/ui/fragment/settings/VideoSettingsFragment.kt"
RENDERERS = JAVA / "com/movtery/zalithlauncher/renderer/Renderers.kt"
BENCHMARK_SOURCE = ROOT / "android/patches/alpha41/MoonRendererBenchmarkDialog.kt"
BENCHMARK_TARGET = JAVA / "com/movtery/zalithlauncher/ui/dialog/MoonRendererBenchmarkDialog.kt"
ICON_SOURCE = ROOT / "android/assets/moon-home"
ICON_TARGET = MODULE / "src/main/res/drawable-nodpi"


def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return source.replace(old, new, 1)


def main() -> None:
    for path in (HOME, VIDEO, RENDERERS, BENCHMARK_SOURCE):
        if not path.is_file():
            raise FileNotFoundError(f"Alpha 41 input missing: {path}")

    ICON_TARGET.mkdir(parents=True, exist_ok=True)
    for name in (
        "moon_home_layouts.xml",
        "moon_home_logs.xml",
        "moon_home_benchmark.xml",
    ):
        source = ICON_SOURCE / name
        if not source.is_file():
            raise FileNotFoundError(f"Moon icon asset missing: {source}")
        shutil.copy2(source, ICON_TARGET / name)

    BENCHMARK_TARGET.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(BENCHMARK_SOURCE, BENCHMARK_TARGET)

    home = HOME.read_text(encoding="utf-8")
    home = replace_once(
        home,
        'createCard(context, "◉", "О ПРОЕКТЕ",',
        'createCard(context, "moon_catalog_moon", "О ПРОЕКТЕ",',
        "project icon"
    )
    home = replace_once(
        home,
        'createCard(context, "⌘", "РАСКЛАДКИ",',
        'createCard(context, "moon_home_layouts", "РАСКЛАДКИ",',
        "layouts icon"
    )
    home = replace_once(
        home,
        'createCard(context, "≋", "ЛОГИ · ПОСЛЕДНЯЯ ОШИБКА",',
        'createCard(context, "moon_home_logs", "ЛОГИ · ПОСЛЕДНЯЯ ОШИБКА",',
        "logs icon"
    )
    home = replace_once(
        home,
        "import android.widget.LinearLayout\n",
        "import android.widget.FrameLayout\nimport android.widget.ImageView\nimport android.widget.LinearLayout\n",
        "home icon imports"
    )
    home = replace_once(
        home,
        "        iconText: String,\n",
        "        iconName: String,\n",
        "home card icon parameter"
    )
    old_icon = '''        val icon = TextView(context).apply {
            text = iconText
            gravity = Gravity.CENTER
            textSize = 19f
            setTextColor(accent)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.argb(34, Color.red(accent), Color.green(accent), Color.blue(accent)))
                setStroke(dp(1), Color.argb(90, Color.red(accent), Color.green(accent), Color.blue(accent)))
            }
        }
        card.addView(icon, LinearLayout.LayoutParams(dp(38), dp(38)).apply {
            marginEnd = dp(11)
        })
'''
    new_icon = '''        val iconFrame = FrameLayout(context).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.argb(35, Color.red(accent), Color.green(accent), Color.blue(accent)))
                setStroke(dp(1), Color.argb(105, Color.red(accent), Color.green(accent), Color.blue(accent)))
            }
        }
        val iconId = context.resources.getIdentifier(iconName, "drawable", context.packageName)
        val icon = ImageView(context).apply {
            if (iconId != 0) setImageResource(iconId)
            scaleType = ImageView.ScaleType.FIT_CENTER
            setPadding(dp(5), dp(5), dp(5), dp(5))
            contentDescription = eyebrow
        }
        iconFrame.addView(icon, FrameLayout.LayoutParams(dp(34), dp(34), Gravity.CENTER))
        card.addView(iconFrame, LinearLayout.LayoutParams(dp(42), dp(42)).apply {
            marginEnd = dp(11)
        })
'''
    home = replace_once(home, old_icon, new_icon, "replace glyph icons with Moon vector icons")
    HOME.write_text(home, encoding="utf-8")

    renderer_source = RENDERERS.read_text(encoding="utf-8")
    getter = """    /** Returns every renderer registered in the launcher, including plugin renderers. */
    fun getAllRenderers(): List<RendererInterface> = renderers.toList()

"""
    registry_anchor = """    /**
     * 加入一些渲染器
     */
"""
    renderer_source = replace_once(
        renderer_source,
        registry_anchor,
        getter + registry_anchor,
        "expose complete renderer registry"
    )
    RENDERERS.write_text(renderer_source, encoding="utf-8")

    video = VIDEO.read_text(encoding="utf-8")
    video = replace_once(
        video,
        "import com.movtery.zalithlauncher.ui.dialog.LocalRendererPluginDialog\n",
        "import com.movtery.zalithlauncher.ui.dialog.LocalRendererPluginDialog\n"
        "import com.movtery.zalithlauncher.ui.dialog.MoonRendererBenchmarkDialog\n",
        "benchmark dialog import"
    )

    anchor = '        binding.rendererDownload.setOnClickListener { ZHTools.openLink(context, UrlManager.URL_FCL_RENDERER_PLUGIN) }\n'
    benchmark_action = '''        val density = context.resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density + 0.5f).toInt()
        val benchmarkAction = android.widget.LinearLayout(context).apply {
            orientation = android.widget.LinearLayout.HORIZONTAL
            gravity = android.view.Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(10), dp(12), dp(10))
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(0xFF302054.toInt(), 0xFF191B35.toInt())
            ).apply {
                cornerRadius = dp(16).toFloat()
                setStroke(dp(1), 0x886E55B4.toInt())
            }
            isClickable = true
            isFocusable = true
            val icon = android.widget.ImageView(context).apply {
                val id = context.resources.getIdentifier("moon_home_benchmark", "drawable", context.packageName)
                if (id != 0) setImageResource(id)
                scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
                setPadding(dp(3), dp(3), dp(3), dp(3))
            }
            addView(icon, android.widget.LinearLayout.LayoutParams(dp(48), dp(48)))
            val labels = android.widget.LinearLayout(context).apply {
                orientation = android.widget.LinearLayout.VERTICAL
                setPadding(dp(11), 0, 0, 0)
                addView(android.widget.TextView(context).apply {
                    text = "Тест производительности GPU"
                    textSize = 13f
                    setTextColor(0xFFF6F0FF.toInt())
                    setTypeface(typeface, android.graphics.Typeface.BOLD)
                    includeFontPadding = false
                })
                addView(android.widget.TextView(context).apply {
                    text = "15 секунд · FPS · стабильность · индекс"
                    textSize = 10f
                    setTextColor(0xFFB9B0D1.toInt())
                    includeFontPadding = false
                    setPadding(0, dp(4), 0, 0)
                })
            }
            addView(labels, android.widget.LinearLayout.LayoutParams(0, -2, 1f))
            addView(android.widget.TextView(context).apply {
                text = "›"
                textSize = 27f
                setTextColor(0xFFD8C5FF.toInt())
                gravity = android.view.Gravity.CENTER
            }, android.widget.LinearLayout.LayoutParams(dp(24), -1))
            setOnClickListener {
                MoonRendererBenchmarkDialog.show(
                    context,
                    Renderers.getAllRenderers(),
                    AllSettings.renderer.getValue()
                )
            }
        }
        binding.videoCategory.addView(
            benchmarkAction,
            2,
            android.widget.LinearLayout.LayoutParams(
                android.widget.LinearLayout.LayoutParams.MATCH_PARENT,
                android.widget.LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                leftMargin = dp(10)
                rightMargin = dp(10)
                topMargin = dp(6)
                bottomMargin = dp(8)
            }
        )
'''
    video = replace_once(video, anchor, anchor + benchmark_action, "renderer benchmark entry point")
    VIDEO.write_text(video, encoding="utf-8")

    home_check = HOME.read_text(encoding="utf-8")
    video_check = VIDEO.read_text(encoding="utf-8")
    renderer_check = RENDERERS.read_text(encoding="utf-8")
    if "fun getAllRenderers(): List<RendererInterface> = renderers.toList()" not in renderer_check:
        raise AssertionError("Complete renderer registry accessor is missing.")
    for marker in (
        'createCard(context, "moon_catalog_moon", "О ПРОЕКТЕ"',
        'createCard(context, "moon_home_layouts", "РАСКЛАДКИ"',
        'createCard(context, "moon_home_logs", "ЛОГИ · ПОСЛЕДНЯЯ ОШИБКА"',
        'ImageView.ScaleType.FIT_CENTER',
    ):
        if marker not in home_check:
            raise AssertionError(f"Moon home vector icon integration missing: {marker}")
    for marker in (
        "MoonRendererBenchmarkDialog.show(",
        "binding.videoCategory.addView(",
        "Renderers.getAllRenderers()",
    ):
        if marker not in video_check:
            raise AssertionError(f"GPU benchmark entry point missing: {marker}")
    if not BENCHMARK_TARGET.is_file():
        raise AssertionError("Moon GPU benchmark dialog source was not installed.")

    print("Alpha 41: Moon vector icons are installed on the About, Layouts and Logs cards.")
    print("Alpha 41: synthetic GPU benchmark entry point is connected to Video settings.")
    print("Alpha 41: benchmark source and icon resources are present.")


if __name__ == "__main__":
    main()
