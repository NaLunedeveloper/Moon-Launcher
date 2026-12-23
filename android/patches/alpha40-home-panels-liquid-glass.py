#!/usr/bin/env python3
"""Alpha 40: add responsive home information cards and expanding Liquid Glass notifications."""
from __future__ import annotations

from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java"
MAIN_MENU = JAVA / "net/kdt/pojavlaunch/fragments/MainMenuFragment.java"
HOME_PANELS = JAVA / "com/movtery/zalithlauncher/ui/view/MoonHomePanels.kt"
LOCAL_NOTIFICATIONS = JAVA / "com/movtery/zalithlauncher/notifications/MoonLocalNotifications.kt"
GLASS_NOTIFICATIONS = JAVA / "com/movtery/zalithlauncher/notifications/MoonGlassNotification.kt"


def once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count != 1:
        raise ValueError(f"{label}: expected exactly one match, found {count}")
    return source.replace(old, new, 1)


def main() -> None:
    for file in (MAIN_MENU, LOCAL_NOTIFICATIONS):
        if not file.is_file():
            raise FileNotFoundError(f"Alpha 40 source missing: {file}")

    # The home cards reuse the launcher's existing About and control-layout screens.
    menu = MAIN_MENU.read_text(encoding="utf-8")
    menu = once(
        menu,
        "        binding.shareLogsButton.setOnClickListener(v -> ZHTools.shareLogs(requireActivity()));\n",
        "        binding.shareLogsButton.setOnClickListener(v -> ZHTools.shareLogs(requireActivity()));\n"
        "        com.movtery.zalithlauncher.ui.view.MoonHomePanels.attach(this, binding.getRoot());\n",
        "attach Moon home cards"
    )
    MAIN_MENU.write_text(menu, encoding="utf-8")

    home_panels_source = r'''package com.movtery.zalithlauncher.ui.view

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView
import androidx.appcompat.app.AlertDialog
import androidx.constraintlayout.widget.ConstraintLayout
import androidx.constraintlayout.widget.ConstraintSet
import androidx.fragment.app.Fragment
import com.movtery.zalithlauncher.BuildConfig
import com.movtery.zalithlauncher.R
import com.movtery.zalithlauncher.ui.fragment.AboutFragment
import com.movtery.zalithlauncher.ui.fragment.ControlButtonFragment
import com.movtery.zalithlauncher.utils.ZHTools
import com.movtery.zalithlauncher.utils.path.PathManager
import java.io.File
import java.io.RandomAccessFile

/**
 * Compact home shortcuts placed between playtime statistics and the play dock.
 * Portrait screens keep the existing stacked home layout; the cards appear in
 * the wide landscape space shown in the Moon home mock-up.
 */
object MoonHomePanels {
    private const val PANEL_TAG = "moon_home_panels"

    private data class Card(
        val view: LinearLayout,
        val title: TextView,
        val summary: TextView
    )

    @JvmStatic
    fun attach(fragment: Fragment, root: View) {
        root.post {
            if (!fragment.isAdded || fragment.view !== root) return@post
            val stats = root.findViewById<View>(R.id.moon_play_stats) ?: return@post
            val dock = root.findViewById<View>(R.id.moon_play_dock) ?: return@post
            val parent = stats.parent as? ConstraintLayout ?: return@post
            if (parent.findViewWithTag<View>(PANEL_TAG) != null) return@post

            val context = root.context
            val density = context.resources.displayMetrics.density
            fun dp(value: Int): Int = (value * density + 0.5f).toInt()

            val panel = LinearLayout(context).apply {
                id = View.generateViewId()
                tag = PANEL_TAG
                orientation = LinearLayout.VERTICAL
                clipChildren = false
                clipToPadding = false
                elevation = dp(10).toFloat()
                importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
            }

            val project = createCard(context, "◉", "О ПРОЕКТЕ", "Moon Launcher",
                "Minecraft Java Launcher · " + BuildConfig.VERSION_NAME, 0xFFB7A2FF.toInt())
            val layouts = createCard(context, "⌘", "РАСКЛАДКИ", "Управление раскладками",
                "Импорт · редактор · выбор профиля", 0xFFFFB56F.toInt())
            val logs = createCard(context, "≋", "ЛОГИ · ПОСЛЕДНЯЯ ОШИБКА", "Журнал запуска",
                "Проверяем последний журнал…", 0xFF79D9A5.toInt())

            fun addCard(card: Card, weight: Float, bottom: Int) {
                val params = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT, 0, weight
                )
                params.bottomMargin = dp(bottom)
                panel.addView(card.view, params)
            }
            addCard(project, 0.92f, 6)
            addCard(layouts, 0.86f, 6)
            addCard(logs, 1.22f, 0)

            project.view.setOnClickListener {
                if (fragment.isAdded) {
                    ZHTools.swapFragmentWithAnim(
                        fragment, AboutFragment::class.java, AboutFragment.TAG, null
                    )
                }
            }
            layouts.view.setOnClickListener {
                if (fragment.isAdded) {
                    ZHTools.swapFragmentWithAnim(
                        fragment, ControlButtonFragment::class.java, ControlButtonFragment.TAG, null
                    )
                }
            }
            logs.view.setOnClickListener {
                if (fragment.isAdded) showLogs(fragment)
            }

            parent.addView(panel, ConstraintLayout.LayoutParams(0, 0))
            ConstraintSet().apply {
                clone(parent)
                clear(panel.id)
                constrainWidth(panel.id, 0)
                constrainHeight(panel.id, 0)
                connect(panel.id, ConstraintSet.START, stats.id, ConstraintSet.START)
                connect(panel.id, ConstraintSet.END, stats.id, ConstraintSet.END)
                connect(panel.id, ConstraintSet.TOP, stats.id, ConstraintSet.BOTTOM, dp(7))
                connect(panel.id, ConstraintSet.BOTTOM, dock.id, ConstraintSet.TOP, dp(7))
                applyTo(parent)
            }

            fun updateVisibility() {
                val config = root.resources.configuration
                val wideLandscape = config.orientation == Configuration.ORIENTATION_LANDSCAPE &&
                    config.screenWidthDp >= 640
                panel.visibility = if (wideLandscape) View.VISIBLE else View.GONE
            }
            root.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> updateVisibility() }
            updateVisibility()
            parent.requestLayout()

            Thread({
                val preview = runCatching { readLatestError() }.getOrNull()
                root.post {
                    if (root.isAttachedToWindow) {
                        logs.summary.text = preview?.replace('\n', ' ')?.take(150)
                            ?: "Ошибок в последнем журнале не найдено"
                    }
                }
            }, "MoonHomeLogPreview").apply {
                isDaemon = true
                start()
            }
        }
    }

    private fun createCard(
        context: Context,
        iconText: String,
        eyebrow: String,
        heading: String,
        detail: String,
        accent: Int
    ): Card {
        val density = context.resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density + 0.5f).toInt()

        val card = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(7), dp(12), dp(7))
            isClickable = true
            isFocusable = true
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(Color.argb(226, 37, 33, 59), Color.argb(218, 18, 22, 42))
            ).apply {
                cornerRadius = dp(17).toFloat()
                setStroke(dp(1), Color.argb(105, Color.red(accent), Color.green(accent), Color.blue(accent)))
            }
        }

        val icon = TextView(context).apply {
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

        val texts = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val eyebrowView = TextView(context).apply {
            text = eyebrow
            textSize = 8f
            letterSpacing = 0.10f
            setTextColor(Color.argb(220, Color.red(accent), Color.green(accent), Color.blue(accent)))
            setTypeface(typeface, Typeface.BOLD)
            maxLines = 1
        }
        val titleView = TextView(context).apply {
            text = heading
            textSize = 13f
            setTextColor(Color.WHITE)
            setTypeface(typeface, Typeface.BOLD)
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        val summaryView = TextView(context).apply {
            text = detail
            textSize = 9f
            setTextColor(0xFFC7C1D8.toInt())
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        texts.addView(eyebrowView)
        texts.addView(titleView)
        texts.addView(summaryView)
        card.addView(texts, LinearLayout.LayoutParams(0, -2, 1f))
        return Card(card, titleView, summaryView)
    }

    private fun readLatestError(): String? {
        val directory = File(PathManager.DIR_LAUNCHER_LOG)
        val latest = directory.listFiles { file ->
            file.isFile && file.name.startsWith("log") && file.name.endsWith(".txt")
        }?.maxByOrNull { it.lastModified() } ?: return null

        return RandomAccessFile(latest, "r").use { log ->
            val count = minOf(log.length(), 65536L).toInt()
            if (count <= 0) return@use null
            log.seek(log.length() - count)
            val bytes = ByteArray(count)
            log.readFully(bytes)
            val lines = String(bytes, Charsets.UTF_8).split('\n')
            val errorIndex = lines.indexOfLast {
                it.contains("(ERROR)") || it.contains("FATAL EXCEPTION")
            }
            if (errorIndex < 0) null
            else lines.drop(errorIndex).take(7).joinToString("\n").trim()
                .takeIf { it.isNotBlank() }?.take(1200)
        }
    }

    private fun showLogs(fragment: Fragment) {
        val activity = fragment.activity ?: return
        val error = runCatching { readLatestError() }.getOrNull()
        val message = error ?: "В последнем журнале Moon Launcher ошибок ERROR не найдено."
        AlertDialog.Builder(activity)
            .setTitle("Последняя ошибка")
            .setMessage(message)
            .setNeutralButton("Скопировать") { _, _ ->
                val clipboard = activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("Moon Launcher log", message))
            }
            .setPositiveButton("Поделиться журналом") { _, _ ->
                ZHTools.shareLogs(activity)
            }
            .setNegativeButton("Закрыть", null)
            .show()
    }
}
'''
    HOME_PANELS.parent.mkdir(parents=True, exist_ok=True)
    HOME_PANELS.write_text(home_panels_source, encoding="utf-8")

    glass_source = r'''package com.movtery.zalithlauncher.notifications

import android.app.Activity
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.animation.ValueAnimator

/**
 * Foreground-only expanding notification. The translucent gradient, fine
 * highlight stroke and capsule-to-card animation create a lightweight
 * Liquid Glass look without a new native dependency or a permanent overlay.
 */
object MoonGlassNotification {
    private const val VIEW_TAG = "moon_glass_notification"
    private val mainHandler = Handler(Looper.getMainLooper())

    @JvmStatic
    fun show(activity: Activity, title: String, message: String) {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { show(activity, title, message) }
            return
        }
        if (activity.isFinishing || activity.isDestroyed) return
        val decor = activity.window.decorView as? FrameLayout ?: return
        decor.findViewWithTag<View>(VIEW_TAG)?.let { old ->
            (old.parent as? ViewGroup)?.removeView(old)
        }

        val density = activity.resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density + 0.5f).toInt()

        val icon = TextView(activity).apply {
            text = "☾"
            gravity = Gravity.CENTER
            textSize = 22f
            setTextColor(0xFFE6DBFF.toInt())
        }
        val titleView = TextView(activity).apply {
            text = title
            textSize = 12f
            setTextColor(Color.WHITE)
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        val messageView = TextView(activity).apply {
            text = message
            textSize = 10f
            setTextColor(0xFFD8D3E8.toInt())
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        val body = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            alpha = 0f
            addView(titleView)
            addView(messageView)
        }
        val close = TextView(activity).apply {
            text = "×"
            textSize = 21f
            gravity = Gravity.CENTER
            setTextColor(0xFFBFB5D5.toInt())
            alpha = 0f
        }
        val card = LinearLayout(activity).apply {
            tag = VIEW_TAG
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(7), dp(10), dp(7))
            alpha = 0f
            translationY = -dp(65).toFloat()
            elevation = dp(16).toFloat()
            clipToOutline = true
            background = glassBackground(dp(26))
            addView(icon, LinearLayout.LayoutParams(dp(38), dp(38)))
            addView(body, LinearLayout.LayoutParams(0, -1, 1f).apply {
                marginStart = dp(9)
            })
            addView(close, LinearLayout.LayoutParams(dp(26), -1).apply {
                marginStart = dp(4)
            })
        }

        val screenWidth = activity.resources.displayMetrics.widthPixels
        val targetWidth = (screenWidth - dp(28)).coerceAtMost(dp(520)).coerceAtLeast(dp(190))
        val startWidth = dp(58)
        val startHeight = dp(52)
        val targetHeight = dp(76)
        val params = FrameLayout.LayoutParams(startWidth, startHeight, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply {
            topMargin = dp(12)
        }
        decor.addView(card, params)

        val dismiss = Runnable {
            if (card.parent != null) {
                card.animate().cancel()
                card.animate()
                    .alpha(0f)
                    .translationY(-dp(24).toFloat())
                    .setDuration(220)
                    .withEndAction { (card.parent as? ViewGroup)?.removeView(card) }
                    .start()
            }
        }
        card.setOnClickListener {
            mainHandler.removeCallbacks(dismiss)
            dismiss.run()
        }
        close.setOnClickListener {
            mainHandler.removeCallbacks(dismiss)
            dismiss.run()
        }

        ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 460
            interpolator = OvershootInterpolator(0.58f)
            addUpdateListener { animator ->
                val progress = (animator.animatedValue as Float).coerceIn(0f, 1f)
                params.width = startWidth + ((targetWidth - startWidth) * progress).toInt()
                params.height = startHeight + ((targetHeight - startHeight) * progress).toInt()
                card.layoutParams = params
                card.background = glassBackground(dp((26f - 6f * progress).toInt()))
                card.alpha = progress
                card.translationY = -dp(65).toFloat() * (1f - progress)
                body.alpha = ((progress - 0.13f) / 0.55f).coerceIn(0f, 1f)
                close.alpha = body.alpha
                icon.translationX = ((1f - progress) * dp(4)).toFloat()
            }
            start()
        }

        mainHandler.postDelayed(dismiss, 3400)
    }

    private fun glassBackground(radius: Int): GradientDrawable {
        return GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(0xF02D2945.toInt(), 0xED151A31.toInt())
        ).apply {
            cornerRadius = radius.toFloat()
            setStroke(1, 0xA6E5DCFF.toInt())
        }
    }
}
'''
    GLASS_NOTIFICATIONS.parent.mkdir(parents=True, exist_ok=True)
    GLASS_NOTIFICATIONS.write_text(glass_source, encoding="utf-8")

    notifications = LOCAL_NOTIFICATIONS.read_text(encoding="utf-8")
    notifications = once(
        notifications,
        "import android.Manifest\n",
        "import android.app.Activity\n"
        "import android.Manifest\n",
        "foreground activity import"
    )
    notifications = once(
        notifications,
        "        val app = context.applicationContext\n",
        "        val foregroundActivity = context as? Activity\n"
        "        if (foregroundActivity != null && !foregroundActivity.isFinishing &&\n"
        "            !foregroundActivity.isDestroyed && foregroundActivity.hasWindowFocus()\n"
        "        ) {\n"
        "            MoonGlassNotification.show(foregroundActivity, title, message)\n"
        "            return\n"
        "        }\n"
        "        val app = context.applicationContext\n",
        "show Liquid Glass overlay while the app is in foreground"
    )
    LOCAL_NOTIFICATIONS.write_text(notifications, encoding="utf-8")

    # Structural checks fail the workflow early if any integration point moves upstream.
    menu_check = MAIN_MENU.read_text(encoding="utf-8")
    notifications_check = LOCAL_NOTIFICATIONS.read_text(encoding="utf-8")
    if "MoonHomePanels.attach(this, binding.getRoot())" not in menu_check:
        raise AssertionError("Moon home panels are not attached.")
    if "MoonGlassNotification.show(foregroundActivity, title, message)" not in notifications_check:
        raise AssertionError("Foreground notification overlay is not connected.")
    if "MoonLocalNotifications" not in notifications_check:
        raise AssertionError("Local Android notification fallback was removed.")
    if "PathManager.DIR_LAUNCHER_LOG" not in home_panels_source or "(ERROR)" not in home_panels_source:
        raise AssertionError("Last ERROR log preview is not implemented.")

    print("Alpha 40: added About, Controls Layouts and last ERROR cards to the wide Moon home.")
    print("Alpha 40: log preview reads the newest local launcher log and opens copy/share actions.")
    print("Alpha 40: foreground notifications expand from a capsule into a Liquid Glass card.")
    print("Alpha 40: Android tray notifications remain available when the app is not focused.")
    

if __name__ == "__main__":
    main()
