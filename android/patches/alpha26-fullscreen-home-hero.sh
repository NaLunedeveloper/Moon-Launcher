#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
CONTROLLER="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/view/MoonHomeUiController.kt"
PROPERTIES="$MODULE/gradle.properties"

for file in "$RES/layout/fragment_launcher.xml" "$CONTROLLER" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Alpha 26 home source is missing: $file" >&2; exit 1; }
done

cat > "$CONTROLLER" <<'EOF'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.content.res.Configuration
import android.view.View
import android.widget.ImageView
import androidx.constraintlayout.widget.ConstraintLayout
import androidx.constraintlayout.widget.ConstraintSet
import com.movtery.zalithlauncher.R
import java.util.WeakHashMap

/**
 * Keeps the home screen responsive while using the supplied Moon hero artwork
 * as a true edge-to-edge background instead of a short banner.
 *
 * The hero is deliberately kept behind the interactive cards. In portrait mode
 * the player and statistics stack above the launch dock; in landscape the
 * original two-column layout is restored from the cached baseline constraints.
 */
object MoonHomeUiController {
    private val baselineLayouts = WeakHashMap<ConstraintLayout, ConstraintSet>()

    @JvmStatic
    fun refresh(root: View) {
        val prefs = root.context.getSharedPreferences("moon_home_ui", Context.MODE_PRIVATE)
        val player = root.findViewById<View>(R.id.moon_player_panel) ?: return
        val stats = root.findViewById<View>(R.id.moon_play_stats) ?: return
        val brand = root.findViewById<ImageView>(R.id.moon_home_brand) ?: return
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
            constraints.constrainHeight(
                R.id.moon_play_stats, ConstraintSet.WRAP_CONTENT
            )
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
        }

        // Full-parent background: all four edges are pinned to the home content.
        // This replaces the old 88dp banner and also works after device rotation.
        constraints.clear(R.id.moon_home_brand)
        constraints.constrainWidth(R.id.moon_home_brand, 0)
        constraints.constrainHeight(R.id.moon_home_brand, 0)
        constraints.connect(
            R.id.moon_home_brand, ConstraintSet.START,
            ConstraintSet.PARENT_ID, ConstraintSet.START, 0
        )
        constraints.connect(
            R.id.moon_home_brand, ConstraintSet.END,
            ConstraintSet.PARENT_ID, ConstraintSet.END, 0
        )
        constraints.connect(
            R.id.moon_home_brand, ConstraintSet.TOP,
            ConstraintSet.PARENT_ID, ConstraintSet.TOP, 0
        )
        constraints.connect(
            R.id.moon_home_brand, ConstraintSet.BOTTOM,
            ConstraintSet.PARENT_ID, ConstraintSet.BOTTOM, 0
        )

        brand.scaleType = ImageView.ScaleType.CENTER_CROP
        brand.alpha = 0.92f
        brand.isClickable = false
        brand.isFocusable = false
        brand.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO

        // Keep all controls clearly above the artwork on every orientation.
        player.elevation = dp(10).toFloat()
        stats.elevation = dp(10).toFloat()
        dock.elevation = dp(12).toFloat()
        brand.elevation = 0f

        constraints.applyTo(parent)
        parent.requestLayout()
    }
}
EOF

python3 - "$PROPERTIES" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
content = path.read_text(encoding="utf-8")
for key, value in (
    ("launcher_version_code", "1077"),
    ("launcher_version_name", "0.6.5"),
):
    pattern = re.compile(rf"(?m)^{re.escape(key)}=.*$")
    content, count = pattern.subn(f"{key}={value}", content)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key}; found {count}.")
path.write_text(content, encoding="utf-8")
PY

grep -q 'moon_home_brand' "$CONTROLLER"
grep -q 'ImageView.ScaleType.CENTER_CROP' "$CONTROLLER"
grep -q 'moon_play_dock, ConstraintSet.TOP' "$CONTROLLER"
grep -q 'parent.requestLayout()' "$CONTROLLER"
grep -Fxq 'launcher_version_code=1077' "$PROPERTIES"
grep -Fxq 'launcher_version_name=0.6.5' "$PROPERTIES"

echo "Alpha 26: Moon hero image now fills the entire home stage behind the UI."
echo "Alpha 26: player, statistics and launch dock stay above the artwork."
echo "Moon Launcher 0.6.5 (build 1077) configured."
