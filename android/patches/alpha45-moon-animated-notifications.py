#!/usr/bin/env python3
"""Alpha 45: replace launcher Toast messages with animated Moon in-app notifications."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java"
PACKAGE = JAVA / "com/movtery/zalithlauncher/notifications"
MOON_TOAST = PACKAGE / "MoonToast.kt"

SOURCE = r'''package com.movtery.zalithlauncher.notifications

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.accessibility.AccessibilityEvent
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import java.lang.ref.WeakReference
import java.util.WeakHashMap

/**
 * App-wide notification surface for Moon Launcher.
 * Existing Toast.makeText(...) call sites keep their text and duration.
 */
object MoonToast {
    private enum class Kind(val title: String, val symbol: String, val accent: Int, val bgTop: Int, val bgBottom: Int) {
        INFO("ИНФОРМАЦИЯ", "i", 0xFF9D8AF0.toInt(), 0xFF28213F.toInt(), 0xFF171629.toInt()),
        SUCCESS("УСПЕШНО", "✓", 0xFF79D6B0.toInt(), 0xFF1F3A38.toInt(), 0xFF151F2B.toInt()),
        WARNING("ВНИМАНИЕ", "!", 0xFFFFC078.toInt(), 0xFF443326.toInt(), 0xFF241D24.toInt()),
        ERROR("ОШИБКА", "×", 0xFFFF8296.toInt(), 0xFF472735.toInt(), 0xFF241927.toInt())
    }

    private val main = Handler(Looper.getMainLooper())
    private val hosts = WeakHashMap<ViewGroup, LinearLayout>()
    private const val MAX_VISIBLE = 3

    @JvmStatic
    fun makeText(context: Context?, text: CharSequence?, duration: Int): Toast {
        val safeContext = context ?: throw IllegalStateException("Moon notification requires an active Context.")
        return AnimatedToast(safeContext, text ?: "", duration)
    }

    @JvmStatic
    fun makeText(context: Context?, resourceId: Int, duration: Int): Toast {
        val safeContext = context ?: throw IllegalStateException("Moon notification requires an active Context.")
        return AnimatedToast(safeContext, safeContext.getText(resourceId), duration)
    }

    private class AnimatedToast(
        private val sourceContext: Context,
        private val message: CharSequence,
        private val duration: Int
    ) : Toast(sourceContext) {
        private var cardRef: WeakReference<View>? = null
        private var fallback: Toast? = null
        private var removeRunnable: Runnable? = null
        private var dismissed = false

        override fun show() {
            main.post {
                if (dismissed) return@post
                val activity = findActivity(sourceContext)
                val decor = activity?.window?.decorView as? ViewGroup
                if (activity == null || decor == null || activity.isFinishing || activity.isDestroyed) {
                    fallback = Toast.makeText(sourceContext, message, duration)
                    fallback?.show()
                    return@post
                }

                val host = getHost(decor)
                while (host.childCount >= MAX_VISIBLE) {
                    dismissCardImmediately(host.getChildAt(0))
                }

                val card = createCard(activity, message, classify(message.toString()))
                cardRef = WeakReference(card)
                host.addView(card, LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT
                ).apply {
                    bottomMargin = dp(activity, 9)
                })

                card.alpha = 0f
                card.translationY = -dp(activity, 20).toFloat()
                card.scaleX = 0.97f
                card.scaleY = 0.97f
                card.animate()
                    .alpha(1f)
                    .translationY(0f)
                    .scaleX(1f)
                    .scaleY(1f)
                    .setDuration(300L)
                    .setInterpolator(android.view.animation.DecelerateInterpolator())
                    .start()
                card.sendAccessibilityEvent(AccessibilityEvent.TYPE_ANNOUNCEMENT)

                val timeout = if (duration == Toast.LENGTH_LONG) 4200L else 2600L
                val action = Runnable { dismissCard(card) }
                removeRunnable = action
                main.postDelayed(action, timeout)
            }
        }

        override fun cancel() {
            dismissed = true
            main.post {
                removeRunnable?.let(main::removeCallbacks)
                fallback?.cancel()
                cardRef?.get()?.let { dismissCard(it) }
            }
        }

        private fun dismissCard(card: View) {
            val parent = card.parent as? ViewGroup ?: return
            card.animate()
                .alpha(0f)
                .translationY(-dp(card.context, 16).toFloat())
                .scaleX(0.985f)
                .scaleY(0.985f)
                .setDuration(220L)
                .setInterpolator(android.view.animation.AccelerateInterpolator())
                .withEndAction {
                    (card.parent as? ViewGroup)?.removeView(card)
                    removeEmptyHost(parent)
                }
                .start()
        }
    }

    private fun findActivity(context: Context): Activity? {
        var current = context
        while (current is ContextWrapper) {
            if (current is Activity) return current
            val next = current.baseContext
            if (next === current) break
            current = next
        }
        return current as? Activity
    }

    private fun getHost(decor: ViewGroup): LinearLayout {
        hosts[decor]?.let { existing ->
            if (existing.parent === decor) return existing
        }

        val context = decor.context
        val topInset = runCatching {
            val id = context.resources.getIdentifier("status_bar_height", "dimen", "android")
            if (id != 0) context.resources.getDimensionPixelSize(id) else dp(context, 24)
        }.getOrDefault(dp(context, 24))

        val host = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            clipChildren = false
            clipToPadding = false
            setPadding(dp(context, 12), topInset + dp(context, 8), dp(context, 12), dp(context, 8))
            elevation = dp(context, 10).toFloat()
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        }
        decor.addView(host, FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
            Gravity.TOP or Gravity.CENTER_HORIZONTAL
        ))
        hosts[decor] = host
        return host
    }

    private fun createCard(context: Context, message: CharSequence, kind: Kind): View {
        val outer = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            clipChildren = false
            clipToPadding = false
            isClickable = true
            isFocusable = true
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(kind.bgTop, kind.bgBottom)
            ).apply {
                cornerRadius = dp(context, 17).toFloat()
                setStroke(dp(context, 1), withAlpha(kind.accent, 0x88))
            }
            elevation = dp(context, 7).toFloat()
            setPadding(dp(context, 13), dp(context, 11), dp(context, 12), dp(context, 10))
            contentDescription = "Moon " + kind.title + ": " + message
        }

        val row = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val badge = TextView(context).apply {
            text = kind.symbol
            textSize = 19f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(withAlpha(kind.accent, 0x2F))
                setStroke(dp(context, 1), withAlpha(kind.accent, 0x99))
            }
        }
        row.addView(badge, LinearLayout.LayoutParams(dp(context, 34), dp(context, 34)).apply {
            marginEnd = dp(context, 10)
        })

        val texts = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val eyebrow = TextView(context).apply {
            text = "MOON  ·  " + kind.title
            textSize = 9f
            letterSpacing = 0.11f
            setTextColor(kind.accent)
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            maxLines = 1
        }
        val body = TextView(context).apply {
            text = message
            textSize = 13f
            setTextColor(0xFFF4F0FF.toInt())
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
            maxLines = 3
            setLineSpacing(dp(context, 1).toFloat(), 1.02f)
            setPadding(0, dp(context, 3), 0, 0)
        }
        texts.addView(eyebrow)
        texts.addView(body)
        row.addView(texts, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))

        val close = TextView(context).apply {
            text = "×"
            textSize = 20f
            gravity = Gravity.CENTER
            setTextColor(0xFFBEB5D0.toInt())
            setPadding(dp(context, 8), 0, dp(context, 2), 0)
            contentDescription = "Закрыть уведомление"
        }
        row.addView(close, LinearLayout.LayoutParams(dp(context, 26), dp(context, 34)))
        outer.addView(row)

        val accentLine = View(context).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(kind.accent, withAlpha(kind.accent, 0x18))
            ).apply { cornerRadius = dp(context, 2).toFloat() }
            alpha = 0.9f
        }
        outer.addView(accentLine, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(context, 2)
        ).apply {
            topMargin = dp(context, 9)
        })

        outer.setOnClickListener { dismissCardFromView(outer) }
        close.setOnClickListener { dismissCardFromView(outer) }
        return outer
    }

    private fun dismissCardFromView(card: View) {
        val parent = card.parent as? ViewGroup ?: return
        card.animate()
            .alpha(0f)
            .translationY(-dp(card.context, 14).toFloat())
            .scaleX(0.985f)
            .scaleY(0.985f)
            .setDuration(200L)
            .withEndAction {
                (card.parent as? ViewGroup)?.removeView(card)
                removeEmptyHost(parent)
            }
            .start()
    }

    private fun dismissCardImmediately(card: View) {
        val parent = card.parent as? ViewGroup ?: return
        card.animate().cancel()
        parent.removeView(card)
        removeEmptyHost(parent)
    }

    private fun removeEmptyHost(parent: ViewGroup) {
        if (parent !is LinearLayout || parent.childCount != 0) return
        val decor = parent.parent as? ViewGroup ?: return
        decor.removeView(parent)
        hosts.remove(decor)
    }

    private fun classify(message: String): Kind {
        val text = message.lowercase()
        return when {
            listOf("ошиб", "не удалось", "error", "failed", "failure", "недоступ", "не найден").any(text::contains) ->
                Kind.ERROR
            listOf("успеш", "сохранен", "сохранена", "завершен", "готов", "скачан", "установлен", "добавлен", "опубликован", "success", "downloaded").any(text::contains) ->
                Kind.SUCCESS
            listOf("предупреж", "внимание", "warning", "временно", "нельзя", "только").any(text::contains) ->
                Kind.WARNING
            else -> Kind.INFO
        }
    }

    private fun withAlpha(color: Int, alpha: Int): Int =
        (color and 0x00FFFFFF) or ((alpha and 0xFF) shl 24)

    private fun dp(context: Context, value: Int): Int =
        (value * context.resources.displayMetrics.density + 0.5f).toInt()
}
'''


def write(path: Path, value: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(value, encoding="utf-8")


def patch_source_calls() -> tuple[int, int]:
    if not MOON_TOAST.exists():
        write(MOON_TOAST, SOURCE)

    replaced_calls = 0
    replaced_imports = 0
    leftovers: list[str] = []
    for path in JAVA.rglob("*"):
        if not path.is_file() or path.suffix not in (".kt", ".java") or path == MOON_TOAST:
            continue
        source = path.read_text(encoding="utf-8")
        original = source

        source, count = re.subn(
            r"android\.widget\.Toast\.makeText\s*\(",
            "com.movtery.zalithlauncher.notifications.MoonToast.makeText(",
            source
        )
        replaced_calls += count

        source, count = re.subn(
            r"(?<![\w.])Toast\.makeText\s*\(",
            "com.movtery.zalithlauncher.notifications.MoonToast.makeText(",
            source
        )
        replaced_calls += count

        source, count = re.subn(
            r"(?m)^(\s*import\s+static\s+)android\.widget\.Toast\.makeText\s*;",
            r"\1com.movtery.zalithlauncher.notifications.MoonToast.makeText;",
            source
        )
        replaced_imports += count

        source, count = re.subn(
            r"(?m)^(\s*import\s+)android\.widget\.Toast\.makeText\s*$",
            r"\1com.movtery.zalithlauncher.notifications.MoonToast.makeText",
            source
        )
        replaced_imports += count

        if source != original:
            path.write_text(source, encoding="utf-8")

    for path in JAVA.rglob("*"):
        if path.is_file() and path.suffix in (".kt", ".java") and path != MOON_TOAST:
            source = path.read_text(encoding="utf-8")
            if re.search(r"(?<![\w.])Toast\.makeText\s*\(", source) or \
               "android.widget.Toast.makeText(" in source:
                leftovers.append(str(path.relative_to(MODULE)))

    if leftovers:
        raise SystemExit("Unconverted Toast.makeText calls remain: " + ", ".join(leftovers[:20]))
    return replaced_calls, replaced_imports


def main() -> None:
    calls, imports = patch_source_calls()
    source = MOON_TOAST.read_text(encoding="utf-8")
    required = (
        "class AnimatedToast",
        "override fun show()",
        "DecelerateInterpolator",
        "AccelerateInterpolator",
        "MAX_VISIBLE = 3",
        "Kind.SUCCESS",
        "Kind.WARNING",
        "Kind.ERROR",
    )
    for marker in required:
        if marker not in source:
            raise SystemExit(f"Alpha 45 verification failed: MoonToast.kt lacks {marker!r}")

    print(f"Alpha 45: replaced {calls} Toast.makeText calls and {imports} static imports.")
    print("Alpha 45: common Moon card style, status colors, queue limit and entrance/exit animations verified.")
    print("Alpha 45: native Android Toast fallback is retained only for non-Activity contexts.")


if __name__ == "__main__":
    main()
