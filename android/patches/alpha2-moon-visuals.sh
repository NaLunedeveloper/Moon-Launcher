#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"

mkdir -p "$JAVA/ui/view"

cat > "$JAVA/ui/view/MoonLiveWallpaperView.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.Shader
import android.os.SystemClock
import android.util.AttributeSet
import android.view.View
import java.lang.ref.WeakReference
import java.util.Random
import java.util.concurrent.CopyOnWriteArrayList
import kotlin.math.PI
import kotlin.math.sin

/**
 * Lightweight animated Moon cosmic overlay. It is transparent, so the launcher's
 * existing custom background image remains visible underneath.
 */
class MoonLiveWallpaperView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : View(context, attrs, defStyleAttr) {

    private data class Star(
        val x: Float,
        val y: Float,
        val radius: Float,
        val phase: Float,
        val drift: Float
    )

    private val stars = ArrayList<Star>(72)
    private val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val linePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var glowA: RadialGradient? = null
    private var glowB: RadialGradient? = null
    private var enabled = true
    private var style = 0
    private var intensity = 68
    private var lastFrameTime = 0L

    init {
        isClickable = false
        isFocusable = false
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        setLayerType(LAYER_TYPE_HARDWARE, null)
        val random = Random(0x4D4F4F4EL)
        repeat(72) {
            stars.add(
                Star(
                    random.nextFloat(),
                    random.nextFloat(),
                    0.7f + random.nextFloat() * 1.7f,
                    random.nextFloat() * (PI * 2.0).toFloat(),
                    0.0007f + random.nextFloat() * 0.0016f
                )
            )
        }
        reloadSettings()
    }

    private fun reloadSettings() {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        enabled = prefs.getBoolean(KEY_ENABLED, true)
        style = prefs.getInt(KEY_STYLE, 0).coerceIn(0, 3)
        intensity = prefs.getInt(KEY_INTENSITY, 68).coerceIn(0, 100)
        visibility = if (enabled && intensity > 0) VISIBLE else INVISIBLE
        if (enabled && intensity > 0 && isAttachedToWindow) invalidate()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        instances.add(WeakReference(this))
        reloadSettings()
        if (enabled && intensity > 0) postInvalidateOnAnimation()
    }

    override fun onDetachedFromWindow() {
        instances.removeAll { it.get() == null || it.get() === this }
        super.onDetachedFromWindow()
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        if (w <= 0 || h <= 0) return
        glowA = RadialGradient(
            w * 0.28f, h * 0.34f, w * 0.56f,
            intArrayOf(0x665D3DFF, 0x223A68E8, 0x003A68E8.toInt()),
            floatArrayOf(0f, 0.48f, 1f), Shader.TileMode.CLAMP
        )
        glowB = RadialGradient(
            w * 0.79f, h * 0.68f, w * 0.45f,
            intArrayOf(0x5547B6FF, 0x183D55CE, 0x003D55CE),
            floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP
        )
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (!enabled || intensity <= 0 || width <= 0 || height <= 0) return

        val now = SystemClock.uptimeMillis()
        val time = now / 1000f
        val power = intensity / 100f
        val alphaScale = (0.25f + power * 0.75f).coerceIn(0.25f, 1f)

        glowPaint.shader = glowA
        glowPaint.alpha = (alphaScale * 180f).toInt()
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), glowPaint)
        glowPaint.shader = glowB
        glowPaint.alpha = (alphaScale * 145f).toInt()
        canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), glowPaint)
        glowPaint.shader = null

        drawStars(canvas, time, alphaScale)
        when (style) {
            0 -> drawMoonDust(canvas, time, alphaScale)
            1 -> drawNebula(canvas, time, alphaScale)
            2 -> drawAurora(canvas, time, alphaScale)
            3 -> drawMeteors(canvas, time, alphaScale)
        }

        // Cap animation to ~24 FPS; it pauses automatically when the view is detached.
        if (now - lastFrameTime >= 40L) {
            lastFrameTime = now
            postInvalidateDelayed(40L)
        }
    }

    private fun drawStars(canvas: Canvas, time: Float, alphaScale: Float) {
        stars.forEachIndexed { index, star ->
            val twinkle = (0.35f + 0.65f * ((sin(time * (0.7f + star.drift * 150f) + star.phase) + 1f) / 2f))
            val alpha = (alphaScale * twinkle * if (index % 9 == 0) 220f else 155f).toInt()
            starPaint.color = (alpha shl 24) or (if (index % 7 == 0) 0xC8D6FF else 0xFFFFFF)
            val driftY = (time * star.drift * 0.02f) % 0.08f
            val x = star.x * width
            val y = ((star.y + driftY) % 1f) * height
            canvas.drawCircle(x, y, star.radius * (0.7f + alphaScale * 0.45f), starPaint)
        }
    }

    private fun drawMoonDust(canvas: Canvas, time: Float, alphaScale: Float) {
        val cx = width * (0.73f + 0.035f * sin(time * 0.16f))
        val cy = height * (0.35f + 0.025f * sin(time * 0.21f))
        val radius = minOf(width, height) * 0.105f
        val moonGlow = RadialGradient(
            cx, cy, radius * 2.1f,
            intArrayOf(0x00FFFFFF, 0x225C8DFF, 0x006A50FF),
            floatArrayOf(0.45f, 0.76f, 1f), Shader.TileMode.CLAMP
        )
        glowPaint.shader = moonGlow
        glowPaint.alpha = (alphaScale * 180).toInt()
        canvas.drawCircle(cx, cy, radius * 2.1f, glowPaint)
        glowPaint.shader = null
        dotPaint.color = (alphaScale * 115f).toInt().shl(24) or 0x00D5FF
        canvas.drawCircle(cx, cy, radius, dotPaint)
        linePaint.color = (alphaScale * 130f).toInt().shl(24) or 0x00BFFF
        linePaint.strokeWidth = 1.2f
        canvas.drawCircle(cx, cy, radius * 1.32f, linePaint)
    }

    private fun drawNebula(canvas: Canvas, time: Float, alphaScale: Float) {
        repeat(4) { i ->
            val x = width * (0.18f + i * 0.22f + 0.025f * sin(time * 0.22f + i))
            val y = height * (0.25f + (i % 2) * 0.42f + 0.025f * sin(time * 0.18f + i * 1.7f))
            val radius = minOf(width, height) * (0.12f + i * 0.018f)
            dotPaint.color = (alphaScale * (18 + i * 3)).toInt().shl(24) or
                (if (i % 2 == 0) 0x8B5CFF else 0x3DAFFF)
            canvas.drawCircle(x, y, radius, dotPaint)
        }
    }

    private fun drawAurora(canvas: Canvas, time: Float, alphaScale: Float) {
        val colors = intArrayOf(0x665A73FF, 0x5546D6C8, 0x556C4DFF)
        repeat(3) { band ->
            val path = Path()
            val baseY = height * (0.22f + band * 0.14f)
            path.moveTo(-width * 0.05f, baseY)
            var x = 0f
            while (x <= width * 1.1f) {
                val y = baseY +
                    (height * (0.035f + band * 0.012f)) *
                    sin((x / width * 2.8f * PI).toFloat() + time * (0.45f + band * 0.12f))
                path.lineTo(x, y)
                x += width / 28f
            }
            linePaint.color = (colors[band] and 0x00FFFFFF) or
                ((alphaScale * 105f).toInt().coerceIn(0, 150) shl 24)
            linePaint.strokeWidth = height * (0.018f - band * 0.003f)
            canvas.drawPath(path, linePaint)
            linePaint.color = (colors[band] and 0x00FFFFFF) or
                ((alphaScale * 55f).toInt().coerceIn(0, 90) shl 24)
            linePaint.strokeWidth = height * 0.045f
            canvas.drawPath(path, linePaint)
        }
    }

    private fun drawMeteors(canvas: Canvas, time: Float, alphaScale: Float) {
        repeat(5) { index ->
            val duration = 4.5f + index * 0.8f
            val progress = ((time / duration + index * 0.23f) % 1f)
            val x = width * (progress * 1.28f - 0.14f)
            val y = height * (0.08f + index * 0.17f + progress * 0.28f)
            val length = width * (0.07f + (index % 3) * 0.025f)
            linePaint.color = (alphaScale * (115 - index * 10)).toInt().shl(24) or 0x00D9FF
            linePaint.strokeWidth = 1.4f + (index % 2)
            canvas.drawLine(x, y, x - length, y - length * 0.42f, linePaint)
            dotPaint.color = (alphaScale * 190f).toInt().shl(24) or 0x00F4FF
            canvas.drawCircle(x, y, 1.8f, dotPaint)
        }
    }

    companion object {
        private const val PREFS = "moon_live_wallpaper"
        private const val KEY_ENABLED = "enabled"
        private const val KEY_STYLE = "style"
        private const val KEY_INTENSITY = "intensity"
        private val instances = CopyOnWriteArrayList<WeakReference<MoonLiveWallpaperView>>()

        @JvmStatic
        fun refreshAll() {
            instances.removeAll { ref ->
                val view = ref.get()
                if (view == null) true
                else {
                    view.post { view.reloadSettings(); view.invalidate() }
                    false
                }
            }
        }
    }
}
KOTLIN

# Replace the old rasterized upstream launcher logo with a real Moon wordmark.
python3 - "$MODULE/src/main/res/layout/fragment_about_info_page.xml" <<'PY'
from pathlib import Path
import re, sys
p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")
pattern = r'<ImageView\s+android:id="@\+id/title".*?/>'
replacement = '''<TextView
                    android:id="@+id/title"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_32sdp"
                    android:layout_marginTop="@dimen/_16sdp"
                    android:gravity="center"
                    android:text="MOON LAUNCHER"
                    android:textColor="#E7E1FF"
                    android:textSize="@dimen/_22ssp"
                    android:textStyle="bold"
                    android:letterSpacing="0.12"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintTop_toTopOf="parent" />'''
updated, count = re.subn(pattern, replacement, text, count=1, flags=re.DOTALL)
if count != 1:
    raise SystemExit("Could not replace the About page raster logo.")
p.write_text(updated, encoding="utf-8")
print("About page now displays the Moon Launcher wordmark.")
PY

# Add the animated layer above the user's existing static/custom wallpaper.
python3 - "$MODULE/src/main/res/layout/activity_launcher.xml" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")
if 'android:id="@+id/moon_live_wallpaper"' not in text:
    anchor = '''    <ImageView
        android:id="@+id/background_view"
        android:layout_width="match_parent"
        android:layout_height="match_parent"/>'''
    overlay = anchor + '''

    <com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView
        android:id="@+id/moon_live_wallpaper"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:clickable="false"
        android:focusable="false"
        android:alpha="0.88" />'''
    if text.count(anchor) != 1:
        raise SystemExit("Cannot locate launcher background image view.")
    text = text.replace(anchor, overlay, 1)
p.write_text(text, encoding="utf-8")
print("Transparent animated Moon wallpaper layer installed above custom backgrounds.")
PY

# Make the Moon entries explicit and add live-effect controls to Experimental settings.
python3 - "$MODULE/src/main/res/layout/settings_fragment_experimental.xml" "$JAVA/ui/fragment/settings/ExperimentalSettingsFragment.kt" <<'PY'
from pathlib import Path
import sys

layout_path, settings_path = map(Path, sys.argv[1:3])
layout = layout_path.read_text(encoding="utf-8")

if 'android:id="@+id/moonWallpaperCategory"' not in layout:
    marker = '''        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/support_category"'''
    block = '''        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/moonWallpaperCategory"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="@dimen/_12sdp"
            android:background="@drawable/background_card"
            android:orientation="vertical"
            android:paddingHorizontal="@dimen/_2sdp"
            android:paddingVertical="@dimen/_12sdp">

            <TextView
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:text="MOON LIVE WALLPAPER"
                android:textColor="@color/settings_category" />

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_marginEnd="@dimen/_8sdp"
                    android:layout_toStartOf="@+id/moonWallpaperEnabled"
                    android:text="Живые космические обои"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonWallpaperEnabled"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_centerVertical="true"
                    android:layout_toStartOf="@+id/moonWallpaperStyleButton"
                    android:text="Космический эффект"
                    android:textColor="@color/black_or_white" />
                <com.movtery.zalithlauncher.ui.view.AnimButton
                    android:id="@+id/moonWallpaperStyleButton"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:text="Лунная пыль"
                    android:textAllCaps="false" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:id="@+id/moonWallpaperIntensityLabel"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Интенсивность эффектов"
                    android:textColor="@color/black_or_white" />
                <SeekBar
                    android:id="@+id/moonWallpaperIntensity"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_below="@id/moonWallpaperIntensityLabel"
                    android:max="100" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:layout_marginBottom="@dimen/_8sdp"
                android:text="Режимы: лунная пыль, туманность, северное сияние и метеоры. Эффекты накладываются поверх выбранных обоев."
                android:textSize="@dimen/_11ssp" />

        </androidx.appcompat.widget.LinearLayoutCompat>

        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/support_category"'''
    if layout.count(marker) != 1:
        raise SystemExit("Cannot locate Experimental settings support category.")
    layout = layout.replace(marker, block, 1)
layout_path.write_text(layout, encoding="utf-8")

settings = settings_path.read_text(encoding="utf-8")
imports = [
    "import android.content.Context",
    "import android.widget.SeekBar",
    "import com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView"
]
anchor = "import android.os.Bundle\n"
if not all(line in settings for line in imports):
    if anchor not in settings:
        raise SystemExit("Cannot locate ExperimentalSettingsFragment imports.")
    settings = settings.replace(anchor, anchor + "\n".join(line for line in imports if line not in settings) + "\n", 1)

if "moonWallpaperEnabled.setOnCheckedChangeListener" not in settings:
    anchor = "        val context = requireContext()\n"
    block = '''
        val moonWallpaperPrefs = context.getSharedPreferences("moon_live_wallpaper", Context.MODE_PRIVATE)
        val wallpaperStyles = arrayOf("Лунная пыль", "Туманность", "Северное сияние", "Метеоры")
        var wallpaperStyle = moonWallpaperPrefs.getInt("style", 0).coerceIn(0, wallpaperStyles.lastIndex)

        binding.moonWallpaperEnabled.isChecked = moonWallpaperPrefs.getBoolean("enabled", true)
        binding.moonWallpaperEnabled.setOnCheckedChangeListener { _, checked ->
            moonWallpaperPrefs.edit().putBoolean("enabled", checked).apply()
            MoonLiveWallpaperView.refreshAll()
        }

        fun refreshMoonStyleLabel() {
            binding.moonWallpaperStyleButton.text = wallpaperStyles[wallpaperStyle]
        }
        refreshMoonStyleLabel()
        binding.moonWallpaperStyleButton.setOnClickListener {
            wallpaperStyle = (wallpaperStyle + 1) % wallpaperStyles.size
            moonWallpaperPrefs.edit().putInt("style", wallpaperStyle).apply()
            refreshMoonStyleLabel()
            MoonLiveWallpaperView.refreshAll()
        }

        binding.moonWallpaperIntensity.progress = moonWallpaperPrefs.getInt("intensity", 68).coerceIn(0, 100)
        binding.moonWallpaperIntensity.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(seekBar: SeekBar?, progress: Int, fromUser: Boolean) = Unit
            override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit
            override fun onStopTrackingTouch(seekBar: SeekBar?) {
                moonWallpaperPrefs.edit().putInt("intensity", seekBar?.progress ?: 68).apply()
                MoonLiveWallpaperView.refreshAll()
            }
        })
        MoonLiveWallpaperView.refreshAll()
'''
    if anchor not in settings:
        raise SystemExit("Cannot locate Experimental settings initialization.")
    settings = settings.replace(anchor, anchor + block, 1)
settings_path.write_text(settings, encoding="utf-8")
print("Experimental settings now expose live wallpaper toggle, style and intensity.")
PY

# Add horizontal drag rotation to the account's skin preview.
python3 - "$JAVA/ui/view/MoonSkinPreviewView.kt" "$MODULE/src/main/res/layout/view_account.xml" <<'PY'
from pathlib import Path
import sys

view_path, layout_path = map(Path, sys.argv[1:3])
view = view_path.read_text(encoding="utf-8")
view = view.replace("        depthY: Float\n", "        depthY: Float = 0f\n", 1)
if "private var rotationY" not in view:
    anchor = "import android.graphics.BitmapFactory\n"
    if anchor not in view:
        raise SystemExit("Cannot locate skin preview graphics imports.")
    extra_imports = []
    if "import android.graphics.Camera\n" not in view:
        extra_imports.append("import android.graphics.Camera\n")
    if "import android.graphics.Matrix\n" not in view:
        extra_imports.append("import android.graphics.Matrix\n")
    if "import android.view.MotionEvent\n" not in view:
        extra_imports.append("import android.view.MotionEvent\n")
    view = view.replace(anchor, anchor + "".join(extra_imports), 1)
    anchor = "    private var skinBitmap: Bitmap? = null\n"
    view = view.replace(anchor, anchor + "    private var rotationY = -18f\n    private var lastTouchX = 0f\n    private val camera = Camera()\n    private val rotationMatrix = Matrix()\n", 1)
    anchor = "        if (unit <= 0f) return\n\n"
    transform = '''        if (unit <= 0f) return

        val canvasState = canvas.save()
        val centerX = width / 2f
        val centerY = height / 2f
        camera.save()
        camera.rotateY(rotationY)
        camera.getMatrix(rotationMatrix)
        camera.restore()
        rotationMatrix.preTranslate(-centerX, -centerY)
        rotationMatrix.postTranslate(centerX, centerY)
        canvas.concat(rotationMatrix)

'''
    if anchor not in view:
        raise SystemExit("Cannot locate skin preview draw transform point.")
    view = view.replace(anchor, transform, 1)
    # Restore the canvas after the last outer headwear draw.
    end = '''            unit * 8f + pad * 2f, unit * 8f + pad * 2f, depth + pad, depthY)
    }

    private fun drawCube('''
    if end not in view:
        raise SystemExit("Cannot locate skin preview draw method end.")
    view = view.replace(end, '''            unit * 8f + pad * 2f, depth + pad, depthY)
        canvas.restoreToCount(canvasState)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                lastTouchX = event.x
                parent?.requestDisallowInterceptTouchEvent(true)
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val delta = event.x - lastTouchX
                rotationY = (rotationY + delta * 0.75f) % 360f
                lastTouchX = event.x
                invalidate()
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                performClick()
                return true
            }
        }
        return true
    }

    override fun performClick(): Boolean {
        super.performClick()
        return true
    }

    private fun drawCube(''', 1)
view_path.write_text(view, encoding="utf-8")

layout = layout_path.read_text(encoding="utf-8")
if 'android:id="@+id/skin_rotate_hint"' not in layout:
    anchor = '''    <TextView
        android:id="@+id/account_type"'''
    hint = '''    <TextView
        android:id="@+id/skin_rotate_hint"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_2sdp"
        android:text="Проведи влево или вправо, чтобы повернуть"
        android:textSize="@dimen/_9ssp"
        android:textColor="@color/settings_category"
        app:layout_constraintTop_toBottomOf="@id/skin_preview"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintEnd_toEndOf="parent" />

'''
    if layout.count(anchor) != 1:
        raise SystemExit("Cannot locate account type label.")
    layout = layout.replace(anchor, hint + anchor, 1)
    layout = layout.replace(
        'app:layout_constraintTop_toBottomOf="@id/skin_preview"\n        tools:text="Moon Account" />',
        'app:layout_constraintTop_toBottomOf="@id/skin_rotate_hint"\n        tools:text="Moon Account" />',
        1
    )
layout_path.write_text(layout, encoding="utf-8")
print("Skin preview now rotates with horizontal finger swipes.")
PY

echo "Moon branding, experimental live effects and rotatable skin preview integrated."
