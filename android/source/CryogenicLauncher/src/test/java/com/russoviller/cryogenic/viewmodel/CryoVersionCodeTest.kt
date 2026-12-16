package com.russoviller.cryogenic.viewmodel

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CryoVersionCodeTest {
    @Test
    fun order() {
        val p1 = cryoVersionCode("r1.8.3 - Part 1")!!
        val p2 = cryoVersionCode("r1.8.3 - Part 2")!!
        val hf = cryoVersionCode("r1.8.3 - Part 2 HF")!!
        val p3 = cryoVersionCode("r1.8.3 - Part 3")!!
        val next = cryoVersionCode("r1.8.4")!!
        assertTrue(p1 < p2 && p2 < hf && hf < p3 && p3 < next)
        assertEquals(hf, cryoVersionCode("CryogenicLauncher-r1.8.3-Part-2-HF-arm64-v8a.apk"))
        assertEquals(p2, cryoVersionCode("CryogenicLauncher-r1.8.3-Part-2-arm64-v8a-IS.apk"))
        assertEquals(cryoVersionCode("r1.8.3 - Part 3"), cryoVersionCode("r1.8.3-hf-part3")!! - 1)
    }
}
