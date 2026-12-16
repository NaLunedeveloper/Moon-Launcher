package com.russoviller.cryogenic.game.launch

import com.russoviller.cryogenic.game.version.installed.GraphicsApi
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class GraphicsBackendRuleTest {
    @get:Rule val tmp = TemporaryFolder()

    @Test
    fun versions() {
        assertTrue(GraphicsBackendRule.defaultMeansVulkan("26.4"))
        assertTrue(GraphicsBackendRule.defaultMeansVulkan("26.4-pre-2"))
        assertTrue(GraphicsBackendRule.defaultMeansVulkan("26.4.1"))
        assertTrue(GraphicsBackendRule.defaultMeansVulkan("27.1"))
        assertFalse(GraphicsBackendRule.defaultMeansVulkan("26.3"))
        assertFalse(GraphicsBackendRule.defaultMeansVulkan("1.21.11"))
        assertFalse(GraphicsBackendRule.defaultMeansVulkan(null))
    }

    @Test
    fun optionValue() {
        val gl = GraphicsApi.DEFAULT_OPENGL
        assertEquals("\"opengl\"", GraphicsBackendRule.optionValue(gl, "26.4", null))
        assertEquals("\"opengl\"", GraphicsBackendRule.optionValue(gl, "26.4", "\"default\""))
        assertNull(GraphicsBackendRule.optionValue(gl, "26.4", "\"vulkan\""))
        assertNull(GraphicsBackendRule.optionValue(gl, "26.3", "\"default\""))
        assertNull(GraphicsBackendRule.optionValue(GraphicsApi.DEFAULT, "26.4", "\"default\""))
        assertEquals("\"vulkan\"", GraphicsBackendRule.optionValue(GraphicsApi.VULKAN, "26.4", "\"opengl\""))
    }

    @Test
    fun forcedArgsOnlyWhileTheDatafixWillRun() {
        val gl = GraphicsApi.DEFAULT_OPENGL
        val f = tmp.newFile("options.txt")
        f.writeText("version:4790\npreferredGraphicsBackend:\"opengl\"")
        assertEquals(listOf("--graphicsBackend", "opengl"), GraphicsBackendRule.forcedArgs(gl, "26.4", f))
        f.writeText("preferredGraphicsBackend:\"opengl\"")
        assertEquals(listOf("--graphicsBackend", "opengl"), GraphicsBackendRule.forcedArgs(gl, "26.4", f))
        f.writeText("version:5136\npreferredGraphicsBackend:\"opengl\"")
        assertTrue(GraphicsBackendRule.forcedArgs(gl, "26.4", f).isEmpty())
        assertTrue(GraphicsBackendRule.forcedArgs(gl, "26.3", tmp.newFile("x.txt")).isEmpty())
        assertTrue(GraphicsBackendRule.forcedArgs(GraphicsApi.VULKAN, "26.4", f).isEmpty())
    }
}
