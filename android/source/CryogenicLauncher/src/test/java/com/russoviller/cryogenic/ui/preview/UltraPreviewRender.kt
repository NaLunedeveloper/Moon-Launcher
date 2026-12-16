package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.addons.modloader.ModLoader
import com.russoviller.cryogenic.game.version.installed.SettingState
import com.russoviller.cryogenic.game.version.installed.Version
import com.russoviller.cryogenic.game.version.installed.VersionConfig
import com.russoviller.cryogenic.game.version.installed.VersionInfo
import com.russoviller.cryogenic.game.version.installed.VersionType
import com.russoviller.cryogenic.ui.components.CryoItemSurface
import com.russoviller.cryogenic.ui.components.LocalCryoUltra
import com.russoviller.cryogenic.ui.components.UltraActionCard
import com.russoviller.cryogenic.ui.components.UltraHeader
import com.russoviller.cryogenic.ui.components.UltraSegmented
import com.russoviller.cryogenic.ui.components.UltraStat
import com.russoviller.cryogenic.ui.components.ultraPanel
import com.russoviller.cryogenic.ui.screens.content.elements.VersionGridCard
import com.russoviller.cryogenic.ui.screens.content.elements.VersionItemLayout
import com.russoviller.cryogenic.ui.screens.content.versions.layouts.CryoTacticalInfoPanel
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.nio.file.Files

@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w1000dp-h460dp-land-xhdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class UltraPreviewRender {
    @get:Rule
    val rule = createComposeRule()

    private val home: File = Files.createTempDirectory("ultra").toFile()

    private fun version(name: String, mc: String, loader: ModLoader?, icon: Int?): Version {
        val path = File(home, "versions/$name").apply { mkdirs() }
        if (icon != null) {
            val f = File(path, com.russoviller.cryogenic.BuildKeys.LAUNCHER_IDENTIFIER + "/VersionIcon.png")
            f.parentFile!!.mkdirs()
            val bmp = Bitmap.createBitmap(128, 128, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            c.drawColor(icon)
            val p = Paint().apply { color = 0xFFFFFFFF.toInt() }
            c.drawCircle(64f, 64f, 30f, p)
            f.outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
        val info = VersionInfo(mc, VersionInfo.QuickPlay(false, false, false), loader?.let { listOf(VersionInfo.LoaderInfo(it, "0.20.1")) } ?: emptyList())
        return Version(name, home.absolutePath, VersionConfig(path), info, true, if (loader == null) VersionType.VANILLA else VersionType.MODLOADERS)
    }

    private fun save(name: String) {
        System.getProperty("cryo.previewDir")?.let { File(it).apply { mkdirs() } }?.let { d ->
            val bmp = rule.onRoot().captureToImage().asAndroidBitmap()
            File(d, name).outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }

    private val wall = Brush.linearGradient(listOf(Color(0xFFB7E08A), Color(0xFF6F9F4A), Color(0xFFF2E6B0)))

    @Test
    fun versions() {
        rule.mainClock.autoAdvance = false
        val a = version("26.3 RUSSO SURVIVAL TÉCNICO", "26.3", ModLoader.FABRIC, 0xFFE58AC9.toInt())
        val b = version("26.1.2 VANILLA+", "26.1.2", ModLoader.FABRIC, 0xFF6FB7E8.toInt())
        val c = version("1.21.11 PVP", "1.21.11", null, null)
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                CompositionLocalProvider(LocalCryoUltra provides true) {
                    Box(Modifier.fillMaxSize().background(wall)) {
                        Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            VersionItemLayout(version = a, selected = true, submitError = {}, modifier = Modifier.fillMaxWidth())
                            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                VersionGridCard(version = a, selected = true, submitError = {}, modifier = Modifier.width(220.dp))
                                VersionGridCard(version = b, selected = false, submitError = {}, modifier = Modifier.width(220.dp))
                                VersionGridCard(version = c, selected = false, submitError = {}, modifier = Modifier.width(220.dp))
                            }
                        }
                    }
                }
            }
        }
        repeat(8) { rule.mainClock.advanceTimeBy(250L); rule.waitForIdle() }
        save("ultra_versions.png")
    }

    @Test
    fun kitLiquid() {
        com.russoviller.cryogenic.setting.AllSettings.cryoInterface2.save(true)
        try { kitBody("ultra_kit_liquid.png") } finally { com.russoviller.cryogenic.setting.AllSettings.cryoInterface2.save(false) }
    }

    @Test
    fun kit() = kitBody("ultra_kit.png")

    private fun kitBody(file: String) {
        rule.mainClock.autoAdvance = false
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                CompositionLocalProvider(LocalCryoUltra provides true) {
                    Row(Modifier.fillMaxSize().background(wall).padding(12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        CryoTacticalInfoPanel(
                            iconRes = R.drawable.ic_extension_outlined,
                            title = "Mods",
                            description = "Todos os mods instalados nesta versão. Ative, desative, atualize ou apague cada um.",
                            folder = "mods",
                            tips = listOf("Use Importar para adicionar arquivos .jar", "Puxe para baixo para atualizar"),
                            modifier = Modifier.width(220.dp).fillMaxHeight()
                        )
                        Column(Modifier.weight(1f).ultraPanel().padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            UltraHeader(icon = R.drawable.ic_settings_filled, kicker = "VERSION // MANAGE", title = "Gerenciamento")
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                UltraActionCard(R.drawable.ic_edit_outlined, "Renomear versão", Modifier.weight(1f), subtitle = "Trocar o nome da pasta da versão") {}
                                UltraActionCard(R.drawable.ic_delete_outlined, "Excluir versão", Modifier.weight(1f), subtitle = "Remove a versão e os arquivos dela", danger = true) {}
                            }
                            UltraSegmented(
                                modifier = Modifier.width(330.dp),
                                options = SettingState.entries,
                                selected = SettingState.ENABLE,
                                label = { it.name },
                                onSelect = {},
                                dotColor = { Color.Green }
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                UltraStat("39", "Mods", R.drawable.ic_extension_outlined, Modifier.weight(1f))
                                UltraStat("4", "Mundos", R.drawable.ic_public, Modifier.weight(1f))
                            }
                            CryoItemSurface(modifier = Modifier.fillMaxWidth()) {
                                Text("BatteryHUD Mobile  •  FABRIC", modifier = Modifier.padding(16.dp), color = Color.White)
                            }
                        }
                    }
                }
            }
        }
        repeat(8) { rule.mainClock.advanceTimeBy(250L); rule.waitForIdle() }
        save(file)
    }
}
