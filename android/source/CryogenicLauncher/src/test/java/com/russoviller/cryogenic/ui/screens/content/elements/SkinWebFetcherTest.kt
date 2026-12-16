package com.russoviller.cryogenic.ui.screens.content.elements

import android.app.Application
import android.graphics.Bitmap
import android.util.Base64
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.ByteArrayOutputStream

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class)
class SkinWebFetcherTest {
    private fun png(w: Int, h: Int, slim: Boolean = false): ByteArray {
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        bmp.eraseColor(0xFF336699.toInt())
        if (slim && w == h) {
            val s = w / 64
            for (y in 20 * s until 32 * s) for (x in 54 * s until 56 * s) bmp.setPixel(x, y, 0)
        }
        return ByteArrayOutputStream().also { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    }

    @Test
    fun acceptsSkins() {
        assertNotNull(SkinWebFetcher.toPending(png(64, 64)))
        assertNotNull(SkinWebFetcher.toPending(png(64, 32)))
        assertNotNull(SkinWebFetcher.toPending(png(128, 128)))
        assertFalse(SkinWebFetcher.toPending(png(64, 64))!!.detectedSlim)
        assertTrue(SkinWebFetcher.toPending(png(64, 64, slim = true))!!.detectedSlim)
        assertTrue(SkinWebFetcher.toPending(png(128, 128, slim = true))!!.detectedSlim)
    }

    @Test
    fun rejectsNonSkins() {
        assertNull(SkinWebFetcher.toPending(png(300, 200)))
        assertNull(SkinWebFetcher.toPending(png(64, 48)))
        assertNull(SkinWebFetcher.toPending("<html>".toByteArray()))
    }

    @Test
    fun dataUrlsAndLinks() {
        val bytes = png(64, 64)
        val url = "data:image/png;base64," + Base64.encodeToString(bytes, Base64.NO_WRAP)
        assertEquals(bytes.toList(), SkinWebFetcher.decodeDataUrl(url)!!.toList())
        assertNull(SkinWebFetcher.decodeDataUrl("data:image/png,abc"))
        assertTrue(SkinWebFetcher.looksLikeSkinUrl("https://s.namemc.com/i/abc.png"))
        assertTrue(SkinWebFetcher.looksLikeSkinUrl("https://textures.minecraft.net/texture/abc"))
        assertTrue(SkinWebFetcher.looksLikeSkinUrl(url))
        assertFalse(SkinWebFetcher.looksLikeSkinUrl("https://namemc.com/skin/abc"))
    }
}
