package com.russoviller.cryogenic.ui.preview

import android.app.Application
import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.game.download.assets.platform.Platform
import com.russoviller.cryogenic.game.download.assets.platform.PlatformClasses
import com.russoviller.cryogenic.game.download.assets.platform.PlatformVersion
import com.russoviller.cryogenic.game.download.assets.platform.modrinth.models.ModrinthSingleProject
import com.russoviller.cryogenic.game.download.assets.platform.modrinth.models.ModrinthVersion
import com.russoviller.cryogenic.ui.screens.content.download.assets.download.ProjectInfo
import com.russoviller.cryogenic.ui.screens.content.download.assets.download.VersionsCapsule
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.AssetsVersionItemLayout
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.DownloadAssetsState
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.initAll
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Tela de detalhes de mod (redesenho r1.8.4), com dados reais do Modrinth salvos em arquivo. */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34], application = Application::class, qualifiers = "w915dp-h412dp-land-xxhdpi", shadows = [ShadowMMKV::class], instrumentedPackages = ["com.tencent.mmkv"])
class R185DownloadDetail {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun detail() {
        val dir = System.getProperty("cryo.previewDir") ?: return
        val src = File(dir, "mr").takeIf { File(it, "project.json").isFile } ?: return
        val json = Json { ignoreUnknownKeys = true; isLenient = true; coerceInputValues = true }
        val project = json.decodeFromString(ModrinthSingleProject.serializer(), File(src, "project.json").readText())
        val raw = json.decodeFromString(kotlinx.serialization.builtins.ArraySerializer(ModrinthVersion.serializer()), File(src, "versions.json").readText())
        val versions = runBlocking { raw.toList<PlatformVersion>().initAll("P7dR8mSH") }
        //agrupa como o mapWithVersions, sem a ordenação (ela precisa da lista de versões do MC)
        val grouped = LinkedHashMap<Pair<String, com.russoviller.cryogenic.game.download.assets.platform.PlatformDisplayLabel?>, MutableList<PlatformVersion>>()
        versions.forEach { v ->
            val labels = v.platformLoaders().ifEmpty { listOf(null) }
            v.platformGameVersion().forEach { gv -> labels.forEach { l -> grouped.getOrPut(gv to l) { mutableListOf() } += v } }
        }
        val groups = grouped.entries.sortedByDescending { it.key.first }.mapIndexed { i, (k, list) ->
            com.russoviller.cryogenic.ui.screens.content.download.assets.elements.VersionInfoMap(k.first, k.second, list, isAdapt = i == 1)
        }
        rule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                Box(Modifier.fillMaxSize().background(Color(0xFF5A6B85))) {
                    Row(Modifier.fillMaxSize()) {
                        if (!File(dir, "r185_noproject").exists()) ProjectInfo(
                            modifier = Modifier.weight(3.5f).fillMaxHeight().padding(start = 12.dp, top = 12.dp, bottom = 12.dp),
                            projectResult = DownloadAssetsState.Success(project to null),
                            platform = Platform.MODRINTH,
                            projectId = "P7dR8mSH",
                            classes = PlatformClasses.MOD
                        )
                        Column(Modifier.weight(6.5f).fillMaxHeight()) {
                            VersionsCapsule(groups.size, "", {}, true, {})
                            LazyColumn(Modifier.fillMaxWidth().weight(1f).padding(horizontal = 12.dp, vertical = 6.dp)) {
                                itemsIndexed(groups) { i, g ->
                                    AssetsVersionItemLayout(
                                        modifier = Modifier.fillMaxWidth().padding(vertical = 5.dp),
                                        infoMap = g,
                                        defaultExpanded = i == 0
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        rule.mainClock.advanceTimeBy(1500L)
        rule.waitForIdle()
        File(dir, "download_detail.png").outputStream().use {
            rule.onRoot().captureToImage().asAndroidBitmap().compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }
}
