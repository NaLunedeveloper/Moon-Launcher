package com.russoviller.cryogenic.game.launch

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class ShaderCompatFixTest {
    @get:Rule val tmp = TemporaryFolder()

    private val sample = """
        layout(location = 0) out vec4 coeff[OIT_COEFF_ATTACHMENT_COUNT];
        void addTransmittance(float t) {
            float coefficients[OIT_COEFF_COUNT];
            for (int attachmentIndex = 0; attachmentIndex < OIT_COEFF_ATTACHMENT_COUNT; attachmentIndex++) {
                for (int i = 0; i < 4; i++) {
                    coeff[attachmentIndex][i] = coefficients[attachmentIndex * 4 + i];
                }
            }
        }
    """.trimIndent()

    /** Minecraft 26.4: saída "bins", contagem OIT_TRANSMITTANCE_TARGET_COUNT e corpo com ternário. */
    private val sample264 = """
        layout(location = 0) out vec4 bins[OIT_TRANSMITTANCE_TARGET_COUNT];
        void addTransmittance(float transmittance, float deviceDepth) {
            int depthBinIndex = 3;
            for (int attachmentIndex = 0; attachmentIndex < OIT_TRANSMITTANCE_TARGET_COUNT; attachmentIndex++) {
                for (int i = 0; i < 4; i++) {
                    int outputDepthBinIndex = attachmentIndex * 4 + i;
                    bins[attachmentIndex][i] = outputDepthBinIndex > depthBinIndex
                    ? 1.0
                    : (outputDepthBinIndex == depthBinIndex ? 0.5 : 0.0);
                }
            }
        }
    """.trimIndent()

    @Test
    fun patchUnrollsLoop() {
        val out = ShaderCompatFix.patch(sample)
        assertNotNull(out)
        assertFalse(out!!.contains("coeff[attachmentIndex]"))
        assertTrue(out.contains("#if OIT_COEFF_ATTACHMENT_COUNT > 1"))
        assertTrue(out.contains("const int attachmentIndex = 1;"))
        assertTrue(out.contains("cryoOitTarget[i] = coefficients[attachmentIndex * 4 + i];"))
        assertTrue(out.contains("coeff[1] = cryoOitTarget;"))
        assertTrue(out.contains("float coefficients[OIT_COEFF_COUNT];"))
        assertNull(ShaderCompatFix.patch("void main() {}"))
    }

    @Test
    fun patchUnrolls264() {
        val out = ShaderCompatFix.patch(sample264)
        assertNotNull(out)
        assertFalse(out!!.contains("bins[attachmentIndex]"))
        assertTrue(out.contains("#if OIT_TRANSMITTANCE_TARGET_COUNT > 7"))
        assertTrue(out.contains("bins[2] = cryoOitTarget;"))
        assertTrue(out.contains("cryoOitTarget[i] = outputDepthBinIndex > depthBinIndex"))
        //o resto da função continua igual
        assertTrue(out.trimEnd().endsWith("}"))
        assertTrue(out.contains("layout(location = 0) out vec4 bins[OIT_TRANSMITTANCE_TARGET_COUNT];"))
    }

    @Test
    fun realShader() {
        val dir = System.getProperty("cryo.previewDir") ?: return
        for (name in listOf("263", "264")) {
            val input = File(dir, "oit_in_$name.glsl").takeIf { it.isFile } ?: continue
            val out = ShaderCompatFix.patch(input.readText())
            assertNotNull(name, out)
            File(dir, "oit_out_$name.glsl").writeText(out!!)
        }
    }

    @Test
    fun optionsList() {
        val f = tmp.newFile("options.txt")
        f.writeText("version:4556\nresourcePacks:[\"vanilla\",\"fabric\"]\nincompatibleResourcePacks:[\"file/CryogenicShaderFix\"]\nlang:pt_br")
        ShaderCompatFix.enableInOptions(f)
        val lines = f.readLines()
        assertEquals("resourcePacks:[\"vanilla\",\"fabric\",\"file/CryogenicShaderFix\"]", lines[1])
        assertEquals("incompatibleResourcePacks:[]", lines[2])
        assertEquals("lang:pt_br", lines[3])
        val before = f.readText()
        ShaderCompatFix.enableInOptions(f)
        assertEquals(before, f.readText())

        val empty = File(tmp.root, "none.txt")
        ShaderCompatFix.enableInOptions(empty)
        assertEquals("resourcePacks:[\"vanilla\",\"file/CryogenicShaderFix\"]", empty.readText())
    }
}
