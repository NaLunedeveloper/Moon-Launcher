package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Tela de crash em pé: antes fechava o Launcher (rolagem dentro de rolagem). */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w392dp-h850dp-port-xxhdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class R184CrashPortrait {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun crashScreenPortrait() {
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                com.russoviller.cryogenic.ui.screens.main.ErrorScreen(
                    crashType = com.russoviller.cryogenic.ui.activities.CrashType.GAME_CRASH,
                    canUpload = true,
                    body = { androidx.compose.material3.Text("Exit code: 1") }
                )
            }
        }
        rule.mainClock.autoAdvance = false
        rule.mainClock.advanceTimeBy(800L)
        rule.waitForIdle()
        val dir = System.getProperty("cryo.previewDir") ?: return
        File(dir).mkdirs()
        File(dir, "crash_portrait.png").outputStream().use {
            rule.onRoot().captureToImage().asAndroidBitmap().compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }
}
