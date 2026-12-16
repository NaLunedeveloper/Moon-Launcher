package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.ui.components.XModeButton
import com.russoviller.cryogenic.ui.components.XModeMenu
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w860dp-h400dp-land-xhdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class XModePreviewRender {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun intro() {
        rule.mainClock.autoAdvance = false
        var visible by mutableStateOf(false)
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                Box(Modifier.fillMaxSize().background(Brush.linearGradient(listOf(Color(0xFF5E6B73), Color(0xFF3B3324))))) {
                    fun b(i: Int, l: String) = XModeButton(i, l, onClick = {})
                    XModeMenu(
                        visible = visible,
                        closeScreen = {},
                        topLabel = "FORÇAR SAÍDA",
                        onTopAction = {},
                        leftButtons = listOf(
                            b(R.drawable.ic_dashboard_filled, "Controles"), b(R.drawable.ic_mouse_filled, "Mouse"),
                            b(R.drawable.ic_touch_app_filled, "Gestos"), b(R.drawable.ic_mobile_rotate_filled, "Giroscópio"),
                            b(R.drawable.ic_keyboard_filled, "Teclado"), b(R.drawable.ic_cryo_layers, "Camadas do HUD")
                        ),
                        rightButtons = listOf(
                            b(R.drawable.ic_video_settings, "Resolução"), b(R.drawable.ic_rocket_launch_filled, "Desempenho"),
                            b(R.drawable.ic_cryo_menu, "Menu"), b(R.drawable.ic_terminal_outlined, "Log")
                        ),
                        rightPageButtons = listOf(
                            b(R.drawable.ic_cryo_texture, "Texturas"), b(R.drawable.ic_cryo_shader, "Shaders"),
                            b(R.drawable.ic_public, "ChunkBase"), b(R.drawable.ic_cryo_pip, "Versão Secundária")
                        )
                    )
                }
            }
        }
        rule.mainClock.advanceTimeBy(100L); rule.waitForIdle()
        visible = true
        var t = 0L
        for (stop in listOf(120L, 260L, 400L, 540L, 900L)) {
            rule.mainClock.advanceTimeBy(stop - t); t = stop
            rule.waitForIdle()
            save("xmode_intro_$stop.png")
        }
    }

    private fun save(name: String) {
        System.getProperty("cryo.previewDir")?.let { File(it).apply { mkdirs() } }?.let { d ->
            val bmp = rule.onRoot().captureToImage().asAndroidBitmap()
            File(d, name).outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }
}
