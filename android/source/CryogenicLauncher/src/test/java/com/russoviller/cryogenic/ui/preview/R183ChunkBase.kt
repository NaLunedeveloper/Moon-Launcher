package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.onLast
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.game.seedmap.SeedNative
import com.russoviller.cryogenic.game.seedmap.SeedVersions
import com.russoviller.cryogenic.ui.screens.content.chunks.SeedMapContent
import com.russoviller.cryogenic.ui.screens.content.chunks.WorldEntry
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w880dp-h400dp-land-xxhdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class R183ChunkBase {
    @get:Rule val rule = createComposeRule()
    @get:Rule val tmp = TemporaryFolder()

    private fun shot(name: String) {
        repeat(90) { rule.mainClock.advanceTimeBy(300); Thread.sleep(300); rule.waitForIdle() }
        val dir = File("/home/claude/build/prev183").apply { mkdirs() }
        File(dir, name).outputStream().use {
            rule.onRoot().captureToImage().asAndroidBitmap().compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }

    @Test
    fun dims() {
        assumeTrue(SeedNative.available)
        val world = WorldEntry(tmp.newFolder("w"), "Mundo de teste", "1.21.1", null, seed = 3055141959546L)
        rule.mainClock.autoAdvance = false
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                Box(Modifier.fillMaxSize().background(Color(0xFF1A1030)).padding(8.dp)) {
                    SeedMapContent(world, 3055141959546L, SeedVersions.of("1.21.1"), onBack = {})
                }
            }
        }
        rule.onNode(androidx.compose.ui.test.hasText("Slime chunks")).performScrollTo().performClick()
        shot("cb_overworld_slime.png")
        rule.onNode(androidx.compose.ui.test.hasText("Nether")).performScrollTo().performClick()
        shot("cb_nether.png")
        rule.onNode(androidx.compose.ui.test.hasText("End")).performScrollTo().performClick()
        shot("cb_end.png")
    }

    @Test fun netherTiles() = tiles(-1, com.russoviller.cryogenic.game.seedmap.SeedStructure.Bastion, "cb_tiles_nether.png", 1f / 16f)
    @Test fun endTiles() = tiles(1, com.russoviller.cryogenic.game.seedmap.SeedStructure.EndCity, "cb_tiles_end.png", 1f / 24f)

    @Test fun caveTiles() = tiles(0, com.russoviller.cryogenic.game.seedmap.SeedStructure.Village, "cb_tiles_caves.png", 1f / 16f, "26.3", 0, setOf(174, 175, 183, 187))

    private fun tiles(dim: Int, st: com.russoviller.cryogenic.game.seedmap.SeedStructure, file: String, s: Float, version: String = "1.21.1", caveY: Int? = null, caves: Set<Int> = emptySet()) {
        assumeTrue(SeedNative.available)
        val mc = SeedVersions.of(version).mc
        val tiles = com.russoviller.cryogenic.ui.screens.content.chunks.SeedMapTiles(
            com.russoviller.cryogenic.ui.screens.content.chunks.NativeSeedSource(mc, 3055141959546L, dim, false, caveY), caves
        )
        val w = 900; val h = 500
        val left = -w / 2f / s; val top = -h / 2f / s
        val img = androidx.compose.ui.graphics.ImageBitmap(w, h)
        var markers = emptyList<com.russoviller.cryogenic.ui.screens.content.chunks.SeedMarker>()
        fun drawAll() {
            val scope = androidx.compose.ui.graphics.drawscope.CanvasDrawScope()
            scope.draw(androidx.compose.ui.unit.Density(1f), androidx.compose.ui.unit.LayoutDirection.Ltr, androidx.compose.ui.graphics.Canvas(img), androidx.compose.ui.geometry.Size(w.toFloat(), h.toFloat())) {
                tiles.draw(this, left, top, s)
                markers = tiles.structuresIn(listOf(st), left, top, left + w / s, top + h / s, s)
                for (m in markers) {
                    val c = androidx.compose.ui.geometry.Offset((m.x - left) * s, (m.z - top) * s)
                    drawCircle(Color.Black, 7f, c)
                    drawCircle(Color(com.russoviller.cryogenic.ui.screens.content.chunks.markerColor(m)), 5.5f, c)
                }
            }
        }
        val t0 = System.currentTimeMillis()
        drawAll()
        while (System.currentTimeMillis() - t0 < 120_000) {
            Thread.sleep(300); drawAll()
            if (!tiles.isBusy()) { Thread.sleep(300); drawAll(); if (!tiles.isBusy()) break }
        }
        tiles.dispose()
        println("CRYO " + file + " variants=" + markers.groupingBy { it.variant }.eachCount())
        val dir = File("/home/claude/build/prev183").apply { mkdirs() }
        File(dir, file).outputStream().use { img.asAndroidBitmap().compress(Bitmap.CompressFormat.PNG, 100, it) }
        org.junit.Assert.assertTrue(markers.isNotEmpty())
    }
}
