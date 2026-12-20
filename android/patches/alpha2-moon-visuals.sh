#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
M="$ROOT/android/source/ZalithLauncher"
J="$M/src/main/java/com/movtery/zalithlauncher"
mkdir -p "$J/ui/view"

cat > "$J/ui/view/MoonLiveBackdropView.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.graphics.*
import android.os.SystemClock
import android.util.AttributeSet
import android.view.View
import kotlin.math.sin

/** Animated nebula, aurora, stars and occasional comets for the Moon home screen. */
class MoonLiveBackdropView @JvmOverloads constructor(c: Context, a: AttributeSet? = null) : View(c, a) {
    private val prefs = c.getSharedPreferences("moon_visuals", Context.MODE_PRIVATE)
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND }
    private val stars = List(84) { i -> floatArrayOf(((i * 73) % 997) / 997f, ((i * 193 + 17) % 991) / 991f, 0.6f + (i % 4) * .35f, i * .71f) }
    private val start = SystemClock.uptimeMillis()
    private var lastRead = 0L
    private var enabled = true
    private var intensity = 72
    private fun readPrefs() { enabled = prefs.getBoolean("live_wallpaper_enabled", true); intensity = prefs.getInt("live_wallpaper_intensity",72).coerceIn(0,100); lastRead=SystemClock.uptimeMillis() }
    override fun onAttachedToWindow() { super.onAttachedToWindow(); readPrefs(); if (enabled) postInvalidateOnAnimation() }
    override fun onDraw(c: Canvas) {
        super.onDraw(c)
        val now=SystemClock.uptimeMillis()
        if(now-lastRead>1000) readPrefs()
        c.drawColor(0xFF080817.toInt())
        if(!enabled || intensity==0 || width==0 || height==0) return
        val w=width.toFloat(); val h=height.toFloat(); val t=(now-start)/1000f; val k=intensity/100f
        nebula(c,w*(.25f+.06f*sin(t*.12f)),h*.3f,w*.72f,0x665D3BCB,k)
        nebula(c,w*(.78f+.05f*sin(t*.09f+2)),h*.7f,w*.63f,0x553A78D9,k)
        nebula(c,w*.52f,h*(.48f+.04f*sin(t*.14f)),w*.45f,0x443F2A92,k)
        repeat(3) { n ->
            val y=h*(.26f+n*.13f); val path=Path().apply { moveTo(-w*.1f,y); cubicTo(w*.22f,y-h*(.12f+.025f*sin(t*.25f+n)),w*.58f,y+h*.13f*sin(t*.2f+n),w*1.1f,y-h*.04f) }
            line.color=((k*(36-n*8)).toInt().coerceIn(0,45) shl 24) or if(n==1) 0x006BCBFF else 0x00A58BFF
            line.strokeWidth=(7-n*1.5f).coerceAtLeast(2f); c.drawPath(path,line)
        }
        stars.forEach { s -> val a=(.25f+.7f*(.5f+.5f*sin(t*(.7f+s[2])+s[3])))*k; p.color=(a*210).toInt().coerceIn(0,210).shl(24) or 0x00DDD9FF; c.drawCircle(s[0]*w,s[1]*h,s[2],p) }
        val comet=(t%21f)/21f
        if(comet<.14f) { val x=comet/.14f*w*1.2f-w*.1f; val y=h*(.1f+comet*.4f); p.shader=LinearGradient(x-w*.12f,y-h*.08f,x,y,intArrayOf(0x001EBAFF,0xBBDDEEFF.toInt()),null,Shader.TileMode.CLAMP); p.strokeWidth=2.4f; c.drawLine(x-w*.12f,y-h*.08f,x,y,p); p.shader=null }
        postInvalidateDelayed(33)
    }
    private fun nebula(c:Canvas,x:Float,y:Float,r:Float,color:Int,k:Float) {
        val col=(color and 0x00FFFFFF) or ((((color ushr 24)*k).toInt()) shl 24)
        p.shader=RadialGradient(x,y,r,intArrayOf(col,col and 0x55FFFFFF,0x00000000),floatArrayOf(0f,.46f,1f),Shader.TileMode.CLAMP)
        c.drawCircle(x,y,r,p); p.shader=null
    }
}
KOTLIN

python3 - "$M/src/main/res/layout/fragment_launcher.xml" "$M/src/main/res/layout/fragment_about_info_page.xml" "$M/src/main/res/layout/settings_fragment_experimental.xml" "$J/ui/fragment/settings/ExperimentalSettingsFragment.kt" "$J/ui/view/MoonSkinPreviewView.kt" <<'PY'
from pathlib import Path
import re,sys
home,about,el,ef,skin=map(Path,sys.argv[1:])
s=home.read_text()
if "MoonLiveBackdropView" not in s:
    anchor='    android:id="@+id/fragment_menu_main"'
    i=s.index(">",s.index(anchor))+1
    s=s[:i]+'''
    <com.movtery.zalithlauncher.ui.view.MoonLiveBackdropView
        android:id="@+id/moon_live_backdrop"
        android:layout_width="0dp"
        android:layout_height="0dp"
        android:importantForAccessibility="no"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toTopOf="parent" />
'''+s[i:]
home.write_text(s)

s=about.read_text()
if 'android:text="MOON LAUNCHER"' not in s:
    pattern=r'                <ImageView\\n                    android:id="@\\+id/title".*?                />'
    repl='''                <TextView
                    android:id="@+id/title"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_34sdp"
                    android:layout_marginTop="@dimen/_12sdp"
                    android:gravity="center"
                    android:text="MOON LAUNCHER"
                    android:letterSpacing="0.13"
                    android:textColor="#D8CCFF"
                    android:textSize="@dimen/_22ssp"
                    android:textStyle="bold"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintTop_toTopOf="parent" />'''
    s,n=re.subn(pattern,repl,s,count=1,flags=re.S)
    if n!=1: raise SystemExit("About logo ImageView not found")
about.write_text(s)

s=el.read_text()
if "moonWallpaperEnabled" not in s:
    marker='''        </androidx.appcompat.widget.LinearLayoutCompat>

        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/support_category"'''
    rows='''
            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonWallpaperLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:id="@+id/moonWallpaperTitle"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_toStartOf="@+id/moonWallpaperEnabled"
                    android:text="Живые обои Moon"
                    android:textColor="@color/black_or_white" />
                <TextView
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_below="@id/moonWallpaperTitle"
                    android:layout_alignParentStart="true"
                    android:layout_toStartOf="@+id/moonWallpaperEnabled"
                    android:text="Туманность, северное сияние, звёзды и кометы." />
                <Switch
                    android:id="@+id/moonWallpaperEnabled"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonWallpaperIntensityLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:id="@+id/moonWallpaperIntensityTitle"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:text="Интенсивность эффектов"
                    android:textColor="@color/black_or_white" />
                <SeekBar
                    android:id="@+id/moonWallpaperIntensity"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_below="@id/moonWallpaperIntensityTitle"
                    android:max="100" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonSkinAutoRotateLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_toStartOf="@+id/moonSkinAutoRotate"
                    android:text="Автоповорот персонажа"
                    android:textColor="@color/black_or_white" />
                <Switch
                    android:id="@+id/moonSkinAutoRotate"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
'''
    if s.count(marker)!=1: raise SystemExit("Experimental category anchor missing")
    el.write_text(s.replace(marker,rows+"\n"+marker,1))

s=ef.read_text()
if "moonWallpaperEnabled.setOnCheckedChangeListener" not in s:
    s=s.replace("import android.os.Bundle\n","import android.os.Bundle\nimport android.widget.SeekBar\n",1)
    anchor='''        SeekBarSettingsWrapper(
            context,
            AllSettings.tcVibrateDuration,
            binding.tcVibrateDurationLayout,
            binding.tcVibrateDurationTitle,
            binding.tcVibrateDurationSummary,
            binding.tcVibrateDurationValue,
            binding.tcVibrateDuration,
            "ms"
        )'''
    wiring=anchor+'''

        val moonVisuals = context.getSharedPreferences("moon_visuals", android.content.Context.MODE_PRIVATE)
        binding.moonWallpaperEnabled.isChecked = moonVisuals.getBoolean("live_wallpaper_enabled", true)
        binding.moonWallpaperEnabled.setOnCheckedChangeListener { _, checked ->
            moonVisuals.edit().putBoolean("live_wallpaper_enabled", checked).apply()
        }
        binding.moonWallpaperIntensity.progress = moonVisuals.getInt("live_wallpaper_intensity", 72)
        binding.moonWallpaperIntensity.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(seekBar: SeekBar?, progress: Int, fromUser: Boolean) {
                if (fromUser) moonVisuals.edit().putInt("live_wallpaper_intensity", progress).apply()
            }
            override fun onStartTrackingTouch(seekBar: SeekBar?) {}
            override fun onStopTrackingTouch(seekBar: SeekBar?) {}
        })
        binding.moonSkinAutoRotate.isChecked = moonVisuals.getBoolean("skin_auto_rotate", false)
        binding.moonSkinAutoRotate.setOnCheckedChangeListener { _, checked ->
            moonVisuals.edit().putBoolean("skin_auto_rotate", checked).apply()
        }'''
    if s.count(anchor)!=1: raise SystemExit("Experimental fragment controls anchor missing")
    ef.write_text(s.replace(anchor,wiring,1))

s=skin.read_text()
if "override fun onTouchEvent(event: MotionEvent)" not in s:
    s=s.replace("import android.graphics.Canvas\n","import android.graphics.Canvas\nimport android.graphics.Camera\n",1)
    s=s.replace("import android.view.View\n","import android.view.View\nimport android.view.MotionEvent\n",1)
    s=s.replace("    private var skinBitmap: Bitmap? = null\n",'''    private var skinBitmap: Bitmap? = null
    private var rotationY = -18f
    private var lastTouchX = 0f
    private val camera = Camera()
    private val cameraMatrix = Matrix()
    private val visualPrefs by lazy { context.getSharedPreferences("moon_visuals", Context.MODE_PRIVATE) }
''',1)
    s=s.replace("        val depth = unit * 1.55f","""        val canvasSave = canvas.save()
        camera.save()
        camera.rotateY(rotationY)
        camera.getMatrix(cameraMatrix)
        camera.restore()
        cameraMatrix.preTranslate(-width / 2f, -height / 2f)
        cameraMatrix.postTranslate(width / 2f, height / 2f)
        canvas.concat(cameraMatrix)

        val depth = unit * 1.55f""",1)
    end='''            Rect(40, 0, 48, 8), startX + unit * 4f - pad, headY - pad,
            unit * 8f + pad * 2f, unit * 8f + pad * 2f, depth + pad, depthY)
    }

    private fun drawCube'''
    repl='''            Rect(40, 0, 48, 8), startX + unit * 4f - pad, headY - pad,
            unit * 8f + pad * 2f, unit * 8f + pad * 2f, depth + pad, depthY)

        canvas.restoreToCount(canvasSave)
        if (visualPrefs.getBoolean("skin_auto_rotate", false) && isAttachedToWindow) {
            rotationY = (rotationY + 0.55f) % 360f
            postInvalidateDelayed(33L)
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> { lastTouchX = event.x; return true }
            MotionEvent.ACTION_MOVE -> { rotationY = (rotationY + (event.x-lastTouchX)*0.85f)%360f; lastTouchX=event.x; invalidate(); return true }
            MotionEvent.ACTION_UP -> { performClick(); return true }
            MotionEvent.ACTION_CANCEL -> return true
        }
        return true
    }
    override fun performClick(): Boolean { super.performClick(); return true }

    private fun drawCube'''
    if end not in s: raise SystemExit("Skin preview draw-end anchor missing")
    s=s.replace(end,repl,1)
    skin.write_text(s)
PY

grep -q 'MoonLiveBackdropView' "$M/src/main/res/layout/fragment_launcher.xml"
grep -q 'MOON LAUNCHER' "$M/src/main/res/layout/fragment_about_info_page.xml"
grep -q 'moonWallpaperEnabled' "$M/src/main/res/layout/settings_fragment_experimental.xml"
grep -q 'onTouchEvent(event: MotionEvent)' "$J/ui/view/MoonSkinPreviewView.kt"
echo "Moon live visuals, rotatable skin and About rebrand integrated."
