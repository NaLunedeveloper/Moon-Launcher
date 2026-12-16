package com.russoviller.cryogenic.hud

import kotlin.math.roundToInt

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.setting.AllSettings
import com.russoviller.cryogenic.ui.screens.content.elements.ImportMultipleFileButton
import com.russoviller.cryogenic.utils.file.shareFile
import com.russoviller.cryogenic.viewmodel.EventViewModel
import java.io.File
import kotlinx.coroutines.launch

/** Cor de destaque de cada esquema (cada um tem o próprio menu). */
val HudScheme.accent: Color
    get() = when (this) {
        HudScheme.CRYOGENIC -> Color(0xFF7FD8FF)
        HudScheme.FCL -> Color(0xFF5BD38A)
        HudScheme.POJARUSH -> Color(0xFFFFA24C)
    }

private val HudScheme.glyph: String
    get() = when (this) {
        HudScheme.CRYOGENIC -> "❄"
        HudScheme.FCL -> "◆"
        HudScheme.POJARUSH -> "▲"
    }

private val Panel: Color get() = com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep.copy(alpha = 0.82f)

@Composable
private fun HudScheme.subtitle(): String = stringResource(
    when (this) {
        HudScheme.CRYOGENIC -> R.string.cryo_hud_scheme_cryogenic_desc
        HudScheme.FCL -> R.string.cryo_hud_scheme_fcl_desc
        HudScheme.POJARUSH -> R.string.cryo_hud_scheme_pojarush_desc
    }
)

@Composable
private fun HudScheme.icon(): Int? = when (this) {
    HudScheme.CRYOGENIC -> R.drawable.img_hud_cryogenic
    HudScheme.FCL -> R.drawable.img_hud_fcl
    HudScheme.POJARUSH -> R.drawable.img_hud_pojarush
}

@Composable
private fun SchemeBadge(scheme: HudScheme, size: androidx.compose.ui.unit.Dp, selected: Boolean) {
    val icon = scheme.icon()
    Box(
        Modifier.size(size).clip(RoundedCornerShape(size / 4)).background(
            if (icon != null) Color.White.copy(alpha = 0.06f) else if (selected) scheme.accent else scheme.accent.copy(alpha = 0.18f)
        ),
        contentAlignment = Alignment.Center
    ) {
        if (icon != null) {
            androidx.compose.foundation.Image(
                painterResource(icon), contentDescription = scheme.title,
                modifier = Modifier.fillMaxSize().padding(2.dp), contentScale = androidx.compose.ui.layout.ContentScale.Fit
            )
        } else {
            Text(scheme.glyph, color = if (selected) Color(0xFF05101C) else scheme.accent, fontWeight = FontWeight.Black, fontSize = (size.value * 0.45f).sp)
        }
    }
}

/** Seletor do esquema de HUD usado no jogo. */
@Composable
fun HudSchemeSelector(selected: HudScheme, onSelect: (HudScheme) -> Unit, modifier: Modifier = Modifier) {
    Row(modifier = modifier, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.widthIn(max = 170.dp).padding(end = 2.dp)) {
            Text(stringResource(R.string.cryo_hud_scheme_title), color = Color.White, fontWeight = FontWeight.Black, fontSize = 15.sp, maxLines = 1)
            Text(stringResource(R.string.cryo_hud_scheme_hint), color = Color(0xFFCFEFFF).copy(alpha = 0.75f), fontSize = 10.sp, maxLines = 2)
        }
        HudScheme.entries.forEach { scheme ->
            val sel = scheme == selected
            val shape = RoundedCornerShape(16.dp)
            Row(
                modifier = Modifier
                    .weight(1f)
                    .clip(shape)
                    .background(com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep.copy(alpha = if (sel) 0.9f else 0.7f))
                    .background(
                        if (sel) Brush.horizontalGradient(listOf(scheme.accent.copy(alpha = 0.30f), scheme.accent.copy(alpha = 0.06f)))
                        else Brush.horizontalGradient(listOf(Color.Transparent, Color.Transparent))
                    )
                    .border(if (sel) 2.dp else 1.dp, scheme.accent.copy(alpha = if (sel) 0.95f else 0.35f), shape)
                    .clickable { onSelect(scheme) }
                    .padding(horizontal = 8.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                SchemeBadge(scheme, 38.dp, sel)
                Column(Modifier.weight(1f)) {
                    Text(scheme.title, color = Color.White, fontWeight = FontWeight.Black, fontSize = 14.sp, maxLines = 1)
                    Text(
                        if (sel) stringResource(R.string.cryo_hud_scheme_active) else scheme.subtitle(),
                        color = if (sel) scheme.accent else Color(0xFFCFEFFF).copy(alpha = 0.8f), fontSize = 10.sp, maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                if (sel) Text("✓", color = scheme.accent, fontWeight = FontWeight.Black, fontSize = 16.sp)
            }
        }
    }
}

/** Miniatura do HUD na proporção da tela deste aparelho. */
@Composable
fun HudPreview(layout: HudLayout, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    val metrics = context.resources.displayMetrics
    val screenW = maxOf(metrics.widthPixels, metrics.heightPixels).toFloat()
    val screenH = minOf(metrics.widthPixels, metrics.heightPixels).toFloat()
    BoxWithConstraints(
        modifier = modifier
            .aspectRatio(screenW / screenH)
            .clip(RoundedCornerShape(14.dp))
            .background(Brush.verticalGradient(listOf(com.russoviller.cryogenic.ui.components.CryoTheme.spec.navy, com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep)))
            .border(1.dp, Color(0x557FD8FF), RoundedCornerShape(14.dp))
    ) {
        val w = constraints.maxWidth
        val h = constraints.maxHeight
        if (w <= 0 || h <= 0) return@BoxWithConstraints
        val scale = w / screenW
        val outer = LocalDensity.current
        val scaled = Density(outer.density * scale, outer.fontScale)
        CompositionLocalProvider(LocalDensity provides scaled) {
            val measurer = rememberTextMeasurer(cacheSize = 64)
            val geo = remember(w, h, scaled.density) { HudGeometry(w, h, scaled.density) }
            Canvas(Modifier.fillMaxSize()) {
                val hidden = layout.layers.filter { !it.visible }.map { it.id }.toSet()
                layout.sticks.forEach { s -> if (s.layer !in hidden) drawHudStick(s, geo.stickRect(s), HudStickVisual(), 1f, geo.density) { HudImages.bitmap(layout.scheme, it) } }
                layout.buttons.forEach { b -> if (b.layer !in hidden) drawHudButton(b, geo.buttonRect(b), false, 1f, geo.density, measurer) { HudImages.bitmap(layout.scheme, it) } }
            }
        }
    }
}

@Composable
private fun ActionPill(
    text: String,
    iconRes: Int,
    accent: Color,
    filled: Boolean,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    danger: Boolean = false,
    onClick: () -> Unit
) {
    val color = if (danger) Color(0xFFFF8A80) else accent
    Row(
        modifier
            .height(40.dp)
            .clip(RoundedCornerShape(13.dp))
            .background(if (filled) color else color.copy(alpha = 0.10f))
            .border(1.dp, color.copy(alpha = if (filled) 1f else 0.5f), RoundedCornerShape(13.dp))
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 10.dp),
        horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(painterResource(iconRes), null, tint = if (filled) Color(0xFF05101C) else color, modifier = Modifier.size(16.dp))
        Spacer(Modifier.width(6.dp))
        Text(text, color = if (filled) Color(0xFF05101C) else color, fontWeight = FontWeight.Bold, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/**
 * Menu de HUDs de cada esquema (Cryogenic, FCL, PojaRush): grade com prévia de todos os HUDs,
 * detalhes, usar no jogo, editar, importar (HUD, Zalith 1/Pojav/Mojo, imagens), compartilhar…
 */
@Composable
fun HudSchemeManager(
    scheme: HudScheme,
    eventViewModel: EventViewModel,
    modifier: Modifier = Modifier,
    onClassicEditor: ((File) -> Unit)? = null
) {
    val context = LocalContext.current
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    val entries by HudStore.entries(scheme).collectAsState()
    val loading by HudStore.isLoading(scheme).collectAsState()
    val activeName = when (scheme) {
        HudScheme.FCL -> AllSettings.hudLayoutFcl.state
        HudScheme.POJARUSH -> AllSettings.hudLayoutPojarush.state
        HudScheme.CRYOGENIC -> AllSettings.controlLayout.state
    }
    var focusedName by remember(scheme) { mutableStateOf<String?>(null) }
    var creating by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf<HudStore.Entry?>(null) }
    var editing by remember { mutableStateOf<HudStore.Entry?>(null) }
    var importMenu by remember { mutableStateOf(false) }
    val accent = scheme.accent
    LaunchedEffect(scheme) { HudStore.refreshNow(scheme) }
    // o ControlManager (HUD Cryogenic) também muda de fora: acompanha a lista dele
    if (scheme == HudScheme.CRYOGENIC) {
        val cryoList by com.russoviller.cryogenic.game.control.ControlManager.dataList.collectAsState()
        LaunchedEffect(cryoList) { HudStore.refreshNow(scheme) }
    }

    val active = entries.firstOrNull { it.file.name == activeName && it.layout != null }
    val focused = entries.firstOrNull { it.file.name == focusedName } ?: active ?: entries.firstOrNull()

    val importHud = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.GetMultipleContents()
    ) { uris -> if (uris.isNotEmpty()) eventViewModel.sendEvent(EventViewModel.Event.ImportControls(uris, scheme)) }
    val importBedrock = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.GetMultipleContents()
    ) { uris -> if (uris.isNotEmpty()) eventViewModel.sendEvent(EventViewModel.Event.ImportControls(uris, HudScheme.POJARUSH, bedrock = true)) }
    val importPojav = androidx.activity.compose.rememberLauncherForActivityResult(
        androidx.activity.result.contract.ActivityResultContracts.GetMultipleContents()
    ) { uris -> if (uris.isNotEmpty()) eventViewModel.sendEvent(EventViewModel.Event.ImportControls(uris, scheme, pojavOnly = true)) }
    // tudo numa coluna só: o scroll fica por conta da tela (nada fica preso por cima)
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(12.dp)) {
        // ------------------------------------------------ cabeçalho
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Panel)
                .border(1.dp, accent.copy(alpha = 0.35f), RoundedCornerShape(22.dp))
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            SchemeBadge(scheme, 34.dp, true)
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text(
                    stringResource(R.string.cryo_hud_list_scheme, scheme.title),
                    color = Color.White, fontWeight = FontWeight.Black, fontSize = 16.sp, maxLines = 1, overflow = TextOverflow.Ellipsis
                )
                Text(stringResource(R.string.cryo_hud_count, entries.size), color = accent, fontSize = 11.sp)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                RoundAction(R.drawable.ic_refresh, stringResource(R.string.generic_refresh), accent) {
                    HudStore.refresh(scheme)
                    if (scheme == HudScheme.CRYOGENIC) com.russoviller.cryogenic.game.control.ControlManager.refresh()
                }
                RoundAction(R.drawable.ic_add_box_outlined, stringResource(R.string.control_manage_create_new), accent) { creating = true }
                //HUDs Bedrock: só no sistema PojaRush
                if (scheme == HudScheme.POJARUSH) {
                    ActionPill(stringResource(R.string.cryo_hud_import_bedrock_short), R.drawable.ic_add, accent, filled = false) { importBedrock.launch("*/*") }
                }
                Box {
                    ActionPill(stringResource(R.string.generic_import), R.drawable.ic_add, accent, filled = true) { importMenu = true }
                    if (importMenu) ImportPopup(
                        scheme = scheme,
                        accent = accent,
                        onDismiss = { importMenu = false },
                        onImport = { importMenu = false; importHud.launch("*/*") },
                        onConvert = { importMenu = false; importPojav.launch("*/*") }
                    )
                }
            }
        }

        // ------------------------------------------------ HUD escolhido
        val e = focused
        if (e != null) {
            val layout = e.layout
            val isActive = e.file.name == active?.file?.name
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Panel)
                    .border(1.dp, accent.copy(alpha = 0.35f), RoundedCornerShape(22.dp))
                    .padding(12.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                Box(Modifier.weight(0.48f)) {
                    if (layout != null) HudPreview(layout, Modifier.fillMaxWidth())
                    else Box(
                        Modifier.fillMaxWidth().height(120.dp).clip(RoundedCornerShape(14.dp)).background(Color(0x33FF5252)),
                        contentAlignment = Alignment.Center
                    ) { Text(e.error ?: stringResource(R.string.cryo_hud_broken), color = MaterialTheme.colorScheme.error, fontSize = 12.sp, textAlign = TextAlign.Center) }
                }
                Column(Modifier.weight(0.52f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        stringResource(if (isActive) R.string.cryo_hud_scheme_active else R.string.cryo_hud_selected),
                        color = accent, fontSize = 10.sp, letterSpacing = 2.sp, fontWeight = FontWeight.Bold
                    )
                    Text(e.name, color = Color.White, fontWeight = FontWeight.Black, fontSize = 19.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    if (PojarushCodec.isBedrock(layout)) BedrockTag(accent)
                    if (layout != null) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            InfoChip(stringResource(R.string.control_manage_create_new_author), layout.author.ifBlank { "—" }, accent, Modifier.weight(1f))
                            InfoChip(stringResource(R.string.control_manage_create_new_version_name), layout.version.ifBlank { "—" }, accent, Modifier.weight(1f))
                        }
                        InfoChip(
                            stringResource(R.string.hude_info),
                            stringResource(R.string.hude_stats, layout.buttons.size, layout.sticks.size, layout.layers.size), accent, Modifier.fillMaxWidth()
                        )
                        val missing = remember(layout) { runCatching { HudImages.missing(scheme, layout) }.getOrDefault(emptyList()) }
                        if (missing.isNotEmpty()) InfoChip(
                            stringResource(R.string.cryo_hud_images_missing_title),
                            stringResource(R.string.cryo_hud_images_missing, missing.size, missing.take(4).joinToString()), Color(0xFFFF8A80), Modifier.fillMaxWidth()
                        )
                        if (layout.description.isNotBlank()) InfoChip(stringResource(R.string.control_manage_info_description), layout.description, accent, Modifier.fillMaxWidth())
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        if (layout != null && !isActive) ActionPill(stringResource(R.string.cryo_hud_use), R.drawable.ic_check, accent, filled = true, modifier = Modifier.weight(1f)) {
                            HudStore.select(scheme, e.file)
                        }
                        if (layout != null) ActionPill(stringResource(R.string.cryo_hud_edit_in, scheme.title), R.drawable.ic_edit_filled, accent,
                            filled = isActive, modifier = Modifier.weight(1f)) { editing = e }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        ActionPill(stringResource(R.string.generic_share), R.drawable.ic_share_filled, accent, filled = false, modifier = Modifier.weight(1f)) {
                            scope.launch(kotlinx.coroutines.Dispatchers.IO) {
                                val f = runCatching { HudStore.shareable(scheme, e, context.cacheDir) }.getOrDefault(e.file)
                                kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Main) { shareFile(context, f) }
                            }
                        }
                        if (layout != null) ActionPill(stringResource(R.string.generic_copy), R.drawable.ic_copy_all_outlined, accent, filled = false, modifier = Modifier.weight(1f)) {
                            HudStore.duplicate(scheme, e)
                        }
                        ActionPill(stringResource(R.string.generic_delete), R.drawable.ic_delete_outlined, accent, filled = false, danger = true, modifier = Modifier.weight(1f)) {
                            deleting = e
                        }
                    }
                }
            }
        }

        // ------------------------------------------------ Bedrock (PojaRush)
        if (scheme == HudScheme.POJARUSH) BedrockDropPanel(accent)

        // ------------------------------------------------ todos os HUDs
        when {
            loading && entries.isEmpty() -> Box(Modifier.fillMaxWidth().height(120.dp), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = accent)
            }
            entries.isEmpty() -> Box(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Panel).padding(24.dp),
                contentAlignment = Alignment.Center
            ) { Text(stringResource(R.string.control_manage_list_empty), color = Color(0xFFCFEFFF), fontSize = 13.sp) }
            else -> BoxWithConstraints(Modifier.fillMaxWidth()) {
                val columns = (maxWidth / 190.dp).toInt().coerceIn(2, 6)
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    entries.chunked(columns).forEach { row ->
                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            row.forEach { item ->
                                HudCard(
                                    entry = item,
                                    accent = accent,
                                    isActive = item.file.name == active?.file?.name,
                                    isFocused = item.file.name == focused?.file?.name,
                                    modifier = Modifier.weight(1f)
                                ) { focusedName = item.file.name }
                            }
                            repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                }
            }
        }
    }

    if (creating) NewHudDialog(scheme, onDismiss = { creating = false }) { name, author, template ->
        scope.launch(kotlinx.coroutines.Dispatchers.IO) {
            val f = runCatching { HudStore.create(scheme, name, author, template) }
                .onFailure { com.russoviller.cryogenic.utils.logging.Logger.warning("HudScreens", "Failed to create HUD", it) }
                .getOrNull()
            kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Main) {
                if (f != null) focusedName = f.name
            }
        }
        creating = false
    }

    deleting?.let { e ->
        Dialog(onDismissRequest = { deleting = null }) {
            DialogBox(accent) {
                Text(stringResource(R.string.generic_delete), color = Color.White, fontWeight = FontWeight.Black, fontSize = 17.sp)
                Text(stringResource(R.string.cryo_hud_delete_confirm, e.name), color = Color(0xFFCFEFFF), fontSize = 13.sp)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                    TextButton(onClick = { deleting = null }) { Text(stringResource(R.string.generic_cancel), color = Color(0xFFCFEFFF)) }
                    TextButton(onClick = { HudStore.delete(scheme, e); deleting = null; focusedName = null }) {
                        Text(stringResource(R.string.generic_delete), color = MaterialTheme.colorScheme.error)
                    }
                }
            }
        }
    }

    editing?.let { e ->
        val layout = e.layout
        if (layout != null) HudEditorDialog(
            initial = layout,
            onSave = { l -> runCatching { HudStore.save(e.file, l) }.isSuccess.also { HudStore.refresh(scheme) } },
            onExit = { editing = null },
            onClassicEditor = if (scheme == HudScheme.CRYOGENIC && onClassicEditor != null) {
                { editing = null; onClassicEditor(e.file) }
            } else null
        )
    }
}

@Composable
private fun HudCard(
    entry: HudStore.Entry,
    accent: Color,
    isActive: Boolean,
    isFocused: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit
) {
    val shape = RoundedCornerShape(16.dp)
    Column(
        modifier.clip(shape)
            .background(Panel)
            .background(if (isFocused) accent.copy(alpha = 0.16f) else Color.Transparent)
            .border(if (isFocused) 2.dp else 1.dp, accent.copy(alpha = if (isFocused) 0.95f else if (isActive) 0.6f else 0.25f), shape)
            .clickable(onClick = onClick)
            .padding(6.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Box {
            if (entry.layout != null) HudPreview(entry.layout, Modifier.fillMaxWidth())
            else Box(
                Modifier.fillMaxWidth().height(70.dp).clip(RoundedCornerShape(12.dp)).background(Color(0x33FF5252)),
                contentAlignment = Alignment.Center
            ) { Text("!", color = MaterialTheme.colorScheme.error, fontWeight = FontWeight.Black, fontSize = 22.sp) }
            if (PojarushCodec.isBedrock(entry.layout)) BedrockTag(accent, Modifier.align(Alignment.TopEnd).padding(4.dp))
            if (isActive) Text(
                stringResource(R.string.cryo_hud_active),
                color = com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep, fontWeight = FontWeight.Black, fontSize = 9.sp,
                modifier = Modifier.align(Alignment.TopStart).padding(4.dp).clip(RoundedCornerShape(6.dp)).background(accent)
                    .padding(horizontal = 6.dp, vertical = 2.dp)
            )
        }
        Text(entry.name, color = Color.White, fontWeight = FontWeight.Black, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(
            if (entry.layout == null) stringResource(R.string.cryo_hud_broken)
            else stringResource(R.string.hude_stats, entry.layout.buttons.size, entry.layout.sticks.size, entry.layout.layers.size),
            color = if (entry.layout == null) MaterialTheme.colorScheme.error else Color(0xFFCFEFFF).copy(alpha = 0.7f),
            fontSize = 10.sp, maxLines = 1, overflow = TextOverflow.Ellipsis
        )
    }
}

/** Menu de importar, no mesmo visual de vidro do launcher. */
@Composable
private fun ImportPopup(
    scheme: HudScheme,
    accent: Color,
    onDismiss: () -> Unit,
    onImport: () -> Unit,
    onConvert: () -> Unit
) {
    val spec = com.russoviller.cryogenic.ui.components.CryoTheme.spec
    androidx.compose.ui.window.Popup(
        alignment = Alignment.TopEnd,
        offset = androidx.compose.ui.unit.IntOffset(0, with(LocalDensity.current) { 46.dp.roundToPx() }),
        onDismissRequest = onDismiss,
        properties = androidx.compose.ui.window.PopupProperties(focusable = true)
    ) {
        Column(
            Modifier
                .widthIn(min = 260.dp, max = 330.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(spec.deep.copy(alpha = 0.96f))
                .background(Brush.verticalGradient(listOf(accent.copy(alpha = 0.16f), Color.Transparent)))
                .border(1.dp, accent.copy(alpha = 0.55f), RoundedCornerShape(20.dp))
                .padding(8.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            @Composable
            fun option(iconRes: Int, title: String, subtitle: String, onClick: () -> Unit) {
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp))
                        .background(Color.White.copy(alpha = 0.05f))
                        .border(1.dp, accent.copy(alpha = 0.25f), RoundedCornerShape(14.dp))
                        .clickable(onClick = onClick)
                        .padding(horizontal = 10.dp, vertical = 9.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Box(
                        Modifier.size(34.dp).clip(RoundedCornerShape(11.dp)).background(accent),
                        contentAlignment = Alignment.Center
                    ) { Icon(painterResource(iconRes), null, tint = spec.deep, modifier = Modifier.size(18.dp)) }
                    Column(Modifier.weight(1f)) {
                        Text(title, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        Text(subtitle, color = spec.frost.copy(alpha = 0.7f), fontSize = 10.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
            option(R.drawable.ic_add, stringResource(R.string.cryo_hud_import_scheme, scheme.title), stringResource(R.string.cryo_hud_import_sub), onImport)
            if (scheme == HudScheme.CRYOGENIC) {
                option(R.drawable.ic_cryo_swap, stringResource(R.string.cryo_hud_convert_pojav), stringResource(R.string.cryo_hud_convert_sub), onConvert)
            }
        }
    }
}

@Composable
private fun RoundAction(iconRes: Int, description: String, tint: Color, onClick: () -> Unit) {
    Box(
        modifier = Modifier.size(36.dp).clip(CircleShape).background(tint.copy(alpha = 0.12f))
            .border(1.dp, tint.copy(alpha = 0.4f), CircleShape).clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(painterResource(iconRes), contentDescription = description, tint = tint, modifier = Modifier.size(17.dp))
    }
}

@Composable
private fun InfoChip(title: String, value: String, accent: Color, modifier: Modifier = Modifier) {
    Column(
        modifier.clip(RoundedCornerShape(12.dp)).background(Color.White.copy(alpha = 0.06f))
            .border(1.dp, accent.copy(alpha = 0.22f), RoundedCornerShape(12.dp)).padding(horizontal = 10.dp, vertical = 7.dp)
    ) {
        Text(title, color = Color(0xFFCFEFFF).copy(alpha = 0.7f), fontSize = 10.sp, maxLines = 1)
        Text(value, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp, maxLines = 5, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun DialogBox(accent: Color, content: @Composable () -> Unit) {
    Column(
        Modifier.widthIn(max = 420.dp).clip(RoundedCornerShape(22.dp)).background(com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep.copy(alpha = 0.94f))
            .border(1.dp, accent.copy(alpha = 0.5f), RoundedCornerShape(22.dp)).padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) { content() }
}

@Composable
private fun NewHudDialog(scheme: HudScheme, onDismiss: () -> Unit, onCreate: (String, String, HudTemplate) -> Unit) {
    var name by remember { mutableStateOf("") }
    var author by remember { mutableStateOf("") }
    var template by remember { mutableStateOf(HudTemplate.STARTER) }
    //Bedrock: modelo do sistema de HUD Bedrock do PojaRush (só no esquema PojaRush)
    val templates = buildList {
        add(HudTemplate.STARTER to R.string.cryo_hud_template_starter)
        if (scheme == HudScheme.POJARUSH) add(HudTemplate.BEDROCK to R.string.cryo_hud_template_bedrock)
        add(HudTemplate.EMPTY to R.string.cryo_hud_template_empty)
    }
    val accent = scheme.accent
    Dialog(onDismissRequest = onDismiss) {
        DialogBox(accent) {
            Text(stringResource(R.string.cryo_hud_new_title, scheme.title), color = Color.White, fontWeight = FontWeight.Black, fontSize = 17.sp)
            OutlinedTextField(
                value = name, onValueChange = { name = it.take(40) }, singleLine = true,
                label = { Text(stringResource(R.string.control_manage_create_new_name)) },
                textStyle = MaterialTheme.typography.bodyMedium.copy(color = Color.White), modifier = Modifier.fillMaxWidth()
            )
            OutlinedTextField(
                value = author, onValueChange = { author = it.take(40) }, singleLine = true,
                label = { Text(stringResource(R.string.control_manage_create_new_author)) },
                textStyle = MaterialTheme.typography.bodyMedium.copy(color = Color.White), modifier = Modifier.fillMaxWidth()
            )
            Text(stringResource(R.string.cryo_hud_template), color = Color(0xFFCFEFFF), fontSize = 12.sp)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                templates.forEach { (v, res) ->
                    val sel = v == template
                    Text(
                        stringResource(res), textAlign = TextAlign.Center,
                        color = if (sel) Color(0xFF05101C) else Color.White, fontWeight = FontWeight.Bold, fontSize = 12.sp,
                        modifier = Modifier.weight(1f).clip(RoundedCornerShape(12.dp)).background(if (sel) accent else Color.White.copy(alpha = 0.08f))
                            .clickable { template = v }.padding(vertical = 10.dp)
                    )
                }
            }
            if (template == HudTemplate.BEDROCK) Text(stringResource(R.string.cryo_hud_template_bedrock_desc), color = Color(0xFFCFEFFF).copy(alpha = 0.75f), fontSize = 11.sp)
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text(stringResource(R.string.generic_cancel), color = Color(0xFFCFEFFF)) }
                TextButton(onClick = {
                    val fallback = if (template == HudTemplate.BEDROCK) "Bedrock ${scheme.title}" else "HUD ${scheme.title}"
                    onCreate(name.trim().ifEmpty { fallback }, author.trim(), template)
                }) {
                    Text(stringResource(R.string.control_manage_create_new), color = accent, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

/**
 * Trocar de HUD dentro do jogo: abas com os três sistemas (Cryogenic, FCL, PojaRush). Escolher um HUD
 * de outro sistema troca o sistema na hora.
 */
@Composable
fun HudPickerDialog(
    scheme: HudScheme,
    current: (HudScheme) -> File?,
    onPick: (HudScheme, File) -> Unit,
    onDismiss: () -> Unit
) {
    var tab by remember { mutableStateOf(scheme) }
    val entries by HudStore.entries(tab).collectAsState()
    val loading by HudStore.isLoading(tab).collectAsState()
    LaunchedEffect(tab) { HudStore.refreshNow(tab) }
    val accent = tab.accent
    val currentFile = remember(tab, scheme) { current(tab) }
    Dialog(onDismissRequest = onDismiss) {
        DialogBox(accent) {
            Text(stringResource(R.string.game_menu_option_replacement_control), color = Color.White, fontWeight = FontWeight.Black, fontSize = 17.sp)
            Text(stringResource(R.string.cryo_hud_picker_hint), color = Color(0xFFCFEFFF).copy(alpha = 0.75f), fontSize = 11.sp)
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                HudScheme.entries.forEach { s ->
                    val sel = s == tab
                    Row(
                        Modifier.weight(1f).clip(RoundedCornerShape(14.dp))
                            .background(if (sel) s.accent.copy(alpha = 0.24f) else Color.White.copy(alpha = 0.06f))
                            .border(if (sel) 2.dp else 1.dp, s.accent.copy(alpha = if (sel) 0.95f else 0.3f), RoundedCornerShape(14.dp))
                            .clickable { tab = s }
                            .padding(horizontal = 6.dp, vertical = 6.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        SchemeBadge(s, 24.dp, sel)
                        Column(Modifier.weight(1f)) {
                            Text(s.title, color = Color.White, fontWeight = FontWeight.Black, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            if (s == scheme) Text(stringResource(R.string.cryo_hud_active), color = s.accent, fontSize = 9.sp, maxLines = 1)
                        }
                    }
                }
            }
            Column(Modifier.heightIn(max = 260.dp).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                val usable = entries.filter { it.layout != null }
                if (usable.isEmpty()) {
                    if (loading) Box(Modifier.fillMaxWidth().height(60.dp), contentAlignment = Alignment.Center) { CircularProgressIndicator(color = accent) }
                    else Text(stringResource(R.string.control_manage_list_empty), color = Color(0xFFCFEFFF), fontSize = 13.sp)
                }
                usable.forEach { e ->
                    val sel = tab == scheme && e.file.name == currentFile?.name
                    Row(
                        Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp))
                            .background(if (sel) accent.copy(alpha = 0.22f) else Color.White.copy(alpha = 0.06f))
                            .border(1.dp, accent.copy(alpha = if (sel) 0.9f else 0.2f), RoundedCornerShape(12.dp))
                            .clickable { onPick(tab, e.file); onDismiss() }
                            .padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        Text(e.name, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp, modifier = Modifier.weight(1f),
                            maxLines = 1, overflow = TextOverflow.Ellipsis)
                        if (PojarushCodec.isBedrock(e.layout)) BedrockTag(accent)
                        if (sel) Text("✓", color = accent, fontWeight = FontWeight.Black)
                    }
                }
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                TextButton(onClick = onDismiss) { Text(stringResource(R.string.generic_close), color = Color(0xFFCFEFFF)) }
            }
        }
    }
}

/** Etiqueta dos HUDs Bedrock do PojaRush. */
@Composable
private fun BedrockTag(accent: Color, modifier: Modifier = Modifier) {
    Text(
        "BEDROCK",
        color = com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep, fontWeight = FontWeight.Black, fontSize = 9.sp, letterSpacing = 1.sp,
        maxLines = 1,
        modifier = modifier.clip(RoundedCornerShape(50)).background(accent).padding(horizontal = 7.dp, vertical = 2.dp)
    )
}

/** Opções dos HUDs Bedrock do PojaRush (só aparece no sistema PojaRush). */
@Composable
private fun BedrockDropPanel(accent: Color) {
    val on = AllSettings.pojarushBedrockDrop.state
    val ms = AllSettings.pojarushBedrockDropMs.state
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Panel)
            .border(1.dp, accent.copy(alpha = 0.35f), RoundedCornerShape(22.dp))
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            BedrockTag(accent)
            Column(Modifier.weight(1f)) {
                Text(stringResource(R.string.cryo_hud_bedrock_drop), color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                Text(stringResource(R.string.cryo_hud_bedrock_drop_desc), color = Color(0xFFCFEFFF).copy(alpha = 0.75f), fontSize = 11.sp)
            }
            androidx.compose.material3.Switch(
                checked = on,
                onCheckedChange = { AllSettings.pojarushBedrockDrop.save(it) },
                colors = androidx.compose.material3.SwitchDefaults.colors(
                    checkedTrackColor = accent,
                    checkedThumbColor = com.russoviller.cryogenic.ui.components.CryoTheme.spec.deep
                )
            )
        }
        if (on) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(stringResource(R.string.cryo_hud_bedrock_drop_interval), color = Color(0xFFCFEFFF), fontSize = 12.sp)
            androidx.compose.material3.Slider(
                value = ms.toFloat(),
                onValueChange = { AllSettings.pojarushBedrockDropMs.save(((it / 50f).roundToInt() * 50).coerceIn(50, 600)) },
                valueRange = 50f..600f,
                steps = 10,
                modifier = Modifier.weight(1f),
                colors = androidx.compose.material3.SliderDefaults.colors(thumbColor = accent, activeTrackColor = accent)
            )
            Text("$ms ms", color = accent, fontWeight = FontWeight.Bold, fontSize = 12.sp)
        }
    }
}
