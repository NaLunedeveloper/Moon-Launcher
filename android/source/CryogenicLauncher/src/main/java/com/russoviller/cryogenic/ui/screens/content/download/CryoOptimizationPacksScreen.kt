package com.russoviller.cryogenic.ui.screens.content.download

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import android.widget.Toast
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.cmod.CmodManager
import com.russoviller.cryogenic.cmod.CmodModpackEntry
import com.russoviller.cryogenic.cmod.api.CryoModpack
import com.russoviller.cryogenic.game.download.assets.platform.Platform
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.CryoIconOrb
import com.russoviller.cryogenic.ui.components.CryoSectionHeader
import com.russoviller.cryogenic.ui.components.CryoTag
import com.russoviller.cryogenic.ui.components.cryoTile
import com.russoviller.cryogenic.ui.components.lazyScrollWithBar
import com.russoviller.cryogenic.ui.screens.NestedNavKey
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Aba "Otimização": o modpack oficial (ZALITH OPTIMIZED) e os modpacks que os CryoMods ativos
 * oferecem (API 3, CryoModApi.addModpack). CurseForge/Modrinth abrem a página do modpack no
 * Launcher; links diretos são baixados e instalados pelo importador de modpacks.
 */
@Composable
fun CryoOptimizationPacksScreen(
    onOpenProject: (Platform, String) -> Unit,
    onImportFile: (Uri) -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val packs = CmodManager.modpacks
    var downloading by remember { mutableStateOf<String?>(null) }
    var progress by remember { mutableStateOf(-1f) }
    var job by remember { mutableStateOf<Job?>(null) }

    fun open(entry: CmodModpackEntry) {
        val p = entry.pack
        when (p.platform) {
            CryoModpack.CURSEFORGE -> onOpenProject(Platform.CURSEFORGE, p.target.trim())
            CryoModpack.MODRINTH -> onOpenProject(Platform.MODRINTH, p.target.trim())
            CryoModpack.URL -> {
                if (job?.isActive == true) return
                val title = p.title?.toString()?.takeIf { it.isNotBlank() } ?: p.id
                downloading = title
                progress = -1f
                job = scope.launch {
                    runCatching {
                        val file = downloadPack(context, p.target.trim()) { progress = it }
                        downloading = null
                        onImportFile(Uri.fromFile(file))
                    }.onFailure { t ->
                        downloading = null
                        if (t !is CancellationException) {
                            com.russoviller.cryogenic.utils.CryoToast.makeText(context, context.getString(R.string.cryo_optim_download_failed, t.message ?: t.javaClass.simpleName), Toast.LENGTH_LONG).show()
                        }
                    }
                }
            }
        }
    }

    val listState = rememberLazyListState()
    LazyColumn(
        modifier = Modifier.fillMaxSize().lazyScrollWithBar(listState),
        state = listState,
        contentPadding = PaddingValues(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        item { CryoSectionHeader(stringResource(R.string.cryo_optim_official)) }
        item {
            PackCard(
                bitmap = null,
                iconRes = R.drawable.ic_bolt,
                title = "ZALITH OPTIMIZED",
                description = stringResource(R.string.cryo_optim_zalith_desc),
                tags = listOf("CurseForge", "RussoViller"),
                enabled = Platform.CURSEFORGE.isEnabled,
                onClick = { onOpenProject(Platform.CURSEFORGE, NestedNavKey.DownloadModPack.OPTIMIZATION_MODPACK_ID) }
            )
        }
        item { CryoSectionHeader(stringResource(R.string.cryo_optim_mods_section)) }
        if (packs.isEmpty()) {
            item {
                Text(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 8.dp),
                    text = stringResource(R.string.cryo_optim_mods_empty),
                    style = MaterialTheme.typography.bodySmall,
                    color = CryoGlassColors.Frost.copy(alpha = 0.8f)
                )
            }
        } else {
            items(packs.toList(), key = { it.modId + "/" + it.pack.id }) { entry ->
                val p = entry.pack
                val platformName = when (p.platform) {
                    CryoModpack.CURSEFORGE -> "CurseForge"
                    CryoModpack.MODRINTH -> "Modrinth"
                    else -> stringResource(R.string.cryo_optim_direct_link)
                }
                PackCard(
                    bitmap = p.icon ?: entry.modIcon,
                    iconRes = R.drawable.ic_extension_outlined,
                    title = p.title?.toString()?.takeIf { it.isNotBlank() } ?: p.id,
                    description = p.description?.toString().orEmpty(),
                    tags = listOfNotNull(
                        platformName,
                        p.minecraftVersion?.takeIf { it.isNotBlank() }?.take(24),
                        p.loader?.takeIf { it.isNotBlank() }?.take(24),
                        stringResource(R.string.cryo_optim_by, entry.modName)
                    ),
                    enabled = when (p.platform) {
                        CryoModpack.CURSEFORGE -> Platform.CURSEFORGE.isEnabled
                        CryoModpack.MODRINTH -> Platform.MODRINTH.isEnabled
                        else -> true
                    },
                    onClick = { open(entry) }
                )
            }
        }
    }

    downloading?.let { name ->
        AlertDialog(
            onDismissRequest = {},
            title = { Text(stringResource(R.string.cryo_optim_downloading, name)) },
            text = {
                if (progress < 0f) LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                else LinearProgressIndicator(progress = { progress }, modifier = Modifier.fillMaxWidth())
            },
            confirmButton = {},
            dismissButton = {
                androidx.compose.material3.TextButton(onClick = { job?.cancel(); downloading = null }) {
                    Text(stringResource(R.string.generic_cancel))
                }
            }
        )
    }
}

@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun PackCard(
    bitmap: Bitmap?,
    iconRes: Int,
    title: String,
    description: String,
    tags: List<String>,
    enabled: Boolean,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .cryoTile()
            .clickable(enabled = enabled, onClick = onClick)
            .heightIn(min = 72.dp)
            .padding(10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (bitmap != null) {
            val img = remember(bitmap) { bitmap.asImageBitmap() }
            Image(
                bitmap = img,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.size(48.dp).clip(RoundedCornerShape(14.dp)).background(CryoGlassColors.Navy)
            )
        } else {
            CryoIconOrb(iconRes, size = 48)
        }
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Black,
                color = Color.White,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            if (description.isNotBlank()) Text(
                text = description,
                style = MaterialTheme.typography.labelSmall,
                color = CryoGlassColors.Frost.copy(alpha = 0.78f),
                maxLines = 3,
                overflow = TextOverflow.Ellipsis
            )
            FlowRow(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                tags.forEach { CryoTag(text = it, muted = true) }
            }
        }
        Box(
            modifier = Modifier.size(30.dp).clip(CircleShape).background(CryoGlassColors.Ice.copy(alpha = 0.14f)),
            contentAlignment = Alignment.Center
        ) {
            Text(text = "›", style = MaterialTheme.typography.titleMedium, color = CryoGlassColors.Ice, fontWeight = FontWeight.Black)
        }
    }
}

/** Baixa o arquivo do modpack (link https direto) para o cache. */
private suspend fun downloadPack(context: Context, link: String, onProgress: (Float) -> Unit): File = withContext(Dispatchers.IO) {
    require(link.startsWith("https://", ignoreCase = true)) { "https only" }
    val dir = File(context.cacheDir, "cmod_modpacks").apply { mkdirs() }
    var url = URL(link)
    var conn: HttpURLConnection
    var redirects = 0
    while (true) {
        conn = (url.openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = false
            connectTimeout = 20000
            readTimeout = 30000
            setRequestProperty("User-Agent", "CryogenicLauncher")
        }
        val code = conn.responseCode
        if (code in 300..399) {
            val loc = conn.getHeaderField("Location") ?: throw IllegalStateException("HTTP $code")
            conn.disconnect()
            url = URL(url, loc)
            if (!url.protocol.equals("https", true)) throw IllegalStateException("redirect to http")
            if (++redirects > 8) throw IllegalStateException("too many redirects")
            continue
        }
        if (code !in 200..299) throw IllegalStateException("HTTP $code")
        break
    }
    val rawName = url.path.substringAfterLast('/').let { runCatching { java.net.URLDecoder.decode(it, "UTF-8") }.getOrDefault(it) }
    var name = rawName.replace(Regex("[^A-Za-z0-9._ -]"), "_").trim().ifEmpty { "modpack" }
    if (!name.endsWith(".mrpack", true) && !name.endsWith(".zip", true)) name += ".zip"
    val out = File(dir, name)
    val total = conn.contentLengthLong
    try {
        conn.inputStream.use { input ->
            out.outputStream().use { output ->
                val buf = ByteArray(64 * 1024)
                var done = 0L
                var shown = -1f
                while (true) {
                    ensureActive()
                    val n = input.read(buf)
                    if (n < 0) break
                    output.write(buf, 0, n)
                    done += n
                    if (done > 4L * 1024 * 1024 * 1024) throw IllegalStateException("file too big")
                    val p = if (total > 0) (done.toFloat() / total).coerceIn(0f, 1f) else -1f
                    if (p >= 0f && p - shown >= 0.01f) {
                        shown = p
                        withContext(Dispatchers.Main) { onProgress(p) }
                    }
                }
            }
        }
    } catch (t: Throwable) {
        out.delete()
        throw t
    } finally {
        conn.disconnect()
    }
    out
}
