package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.MutableState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import com.russoviller.cryogenic.setting.enums.CryoLiquidWave
import com.russoviller.cryogenic.ui.components.CryoInterface2
import com.russoviller.cryogenic.ui.components.Interface2Morph
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w800dp-h360dp-land-mdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class R181WavePreview {
    @get:Rule
    val rule = createComposeRule()

    private fun render(style: CryoLiquidWave, name: String) {
        val w = 800; val h = 360
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = android.graphics.Canvas(bmp)
        c.drawColor(android.graphics.Color.rgb(120, 40, 40))
        val paint = android.graphics.Paint().apply { color = android.graphics.Color.rgb(200, 90, 60) }
        for (i in 0 until 8) c.drawRect(i * 100f + 10, 40f, i * 100f + 80, 320f, paint)
        val o = CryoInterface2
        o.morphSnapshot = bmp.asImageBitmap()
        o.morphSize = Size(w.toFloat(), h.toFloat())
        o.morphStyle = style
        o.morphPoints = listOf(Offset(w * 0.17f, h * 0.22f), Offset(w * 0.83f, h * 0.30f), Offset(w * 0.50f, h * 0.86f))
        o.morphPointsReach = 0.5f * w
        o.morphOrigin = Offset(w * 0.7f, h * 0.5f)
        o.morphMaxDim = w.toFloat()
        o.morphReach = 1.0f
        val f = CryoInterface2::class.java.getDeclaredField("morphing\$delegate").apply { isAccessible = true }
        @Suppress("UNCHECKED_CAST")
        (f.get(o) as MutableState<Boolean>).value = true
        rule.mainClock.autoAdvance = false
        rule.setContent {
            Box(Modifier.fillMaxSize().background(Color(0xFF1E4C8A))) {
                Interface2Morph(Modifier.fillMaxSize())
            }
        }
        rule.mainClock.advanceTimeBy(560)
        System.getProperty("cryo.previewDir")?.let { File(it).apply { mkdirs() } }?.let { d ->
            val img = rule.onRoot().captureToImage().asAndroidBitmap()
            File(d, "wave_$name.png").outputStream().use { img.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }

    @Test fun random() = render(CryoLiquidWave.RANDOM, "random")
    @Test fun top() = render(CryoLiquidWave.TOP_DOWN, "top")
    @Test fun bottom() = render(CryoLiquidWave.BOTTOM_UP, "bottom")
    @Test fun left() = render(CryoLiquidWave.LEFT_RIGHT, "left")
    @Test fun three() = render(CryoLiquidWave.THREE_POINTS, "three")
}
