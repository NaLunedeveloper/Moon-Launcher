package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.game.download.assets.favorites.FavoriteEntry
import com.russoviller.cryogenic.game.download.assets.favorites.FavoriteProject
import com.russoviller.cryogenic.game.download.assets.platform.Platform
import com.russoviller.cryogenic.game.download.assets.platform.PlatformClasses
import com.russoviller.cryogenic.ui.screens.content.download.assets.favorites.FavoriteProjectLayout
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w900dp-h400dp-land-xxhdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class FavPreviewRender {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun cards() {
        rule.mainClock.autoAdvance = false
        fun e(p: Platform, c: PlatformClasses, t: String, inv: Boolean = false) = FavoriteEntry(
            p, FavoriteProject(t, null, t, "A very long description of this favorite project that should wrap into two lines and then ellipsize nicely.", listOf("RussoViller"), c, 0L), null, inv
        )
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                Box(Modifier.fillMaxSize().background(Brush.linearGradient(listOf(Color(0xFF6EA8D8), Color(0xFF3F7A3A), Color(0xFF8B6A3F))))) {
                    Row(Modifier.padding(12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        FavoriteProjectLayout(e(Platform.CURSEFORGE, PlatformClasses.MOD_PACK, "Cryogenic Pack"), {}, {}, Modifier.width(240.dp))
                        FavoriteProjectLayout(e(Platform.MODRINTH, PlatformClasses.SHADERS, "Villermentary"), {}, {}, Modifier.width(240.dp))
                        FavoriteProjectLayout(e(Platform.CURSEFORGE, PlatformClasses.MOD, "Gone Mod", true), {}, {}, Modifier.width(240.dp))
                    }
                }
            }
        }
        repeat(6) { rule.mainClock.advanceTimeBy(200L); rule.waitForIdle() }
        System.getProperty("cryo.previewDir")?.let { File(it).apply { mkdirs() } }?.let { d ->
            val bmp = rule.onRoot().captureToImage().asAndroidBitmap()
            File(d, "fav_cards.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }
}
