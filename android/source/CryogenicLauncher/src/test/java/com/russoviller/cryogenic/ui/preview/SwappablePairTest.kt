package com.russoviller.cryogenic.ui.preview

import android.app.Application
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.Text
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.ui.components.SwappablePair
import org.junit.Assert.assertTrue
import org.junit.Assert.assertFalse
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, qualifiers = "w800dp-h400dp-land-xhdpi")
class SwappablePairTest {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun dragSwapsAndTapDoesNot() {
        var swapped by mutableStateOf(false)
        rule.setContent {
            SwappablePair(
                modifier = Modifier.fillMaxWidth().height(180.dp).testTag("pair"),
                swapped = swapped,
                onSwap = { swapped = it },
                weightFirst = 1.2f,
                weightSecond = 0.95f,
                first = { m -> Box(m.background(Color.Red).testTag("a")) { Text("A") } },
                second = { m -> Box(m.background(Color.Blue).testTag("b")) { Text("B") } }
            )
        }
        //toque rápido: nada muda
        rule.onNodeWithTag("a").performTouchInput { down(center); up() }
        rule.waitForIdle()
        assertFalse(swapped)
        //segurar 0,5 s e arrastar o cartão A para a direita
        rule.onNodeWithTag("pair").performTouchInput {
            down(Offset(100f, 100f))
            advanceEventTime(500)
            moveBy(Offset(0f, 0f))
            repeat(20) { moveBy(Offset(60f, 0f)); advanceEventTime(16) }
            up()
        }
        rule.mainClock.advanceTimeBy(1500)
        rule.waitForIdle()
        assertTrue(swapped)
    }
}
