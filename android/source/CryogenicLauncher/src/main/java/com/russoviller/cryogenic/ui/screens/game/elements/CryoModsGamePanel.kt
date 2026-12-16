package com.russoviller.cryogenic.ui.screens.game.elements

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.cmod.CmodGameHost
import com.russoviller.cryogenic.ui.components.CryoChipButton
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.CryoSectionHeader
import com.russoviller.cryogenic.ui.components.CryoTag
import com.russoviller.cryogenic.ui.components.CryoToggleTile
import com.russoviller.cryogenic.ui.components.cryoTile
import com.russoviller.cryogenic.ui.components.lazyScrollWithBar

/**
 * Painel "CryoMods" do Cryo-Mode (botão ao lado da marca CRYOGENIC): os mods com parte no jogo,
 * com os widgets flutuantes (liga/desliga), as ações que o mod oferece (abrem janelas, rodam
 * macros...), as janelas abertas, mostrar/esconder tudo do mod e reiniciar o mod.
 */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun CryoModsGamePanel(modifier: Modifier = Modifier, closeScreen: () -> Unit) {
    //relê quando um mod muda algo (widget, janela, ação)
    @Suppress("UNUSED_VARIABLE") val version = CmodGameHost.panelVersion.intValue
    val mods = CmodGameHost.panelMods()
    val listState = rememberLazyListState()
    LazyColumn(
        modifier = modifier.lazyScrollWithBar(listState),
        state = listState,
        contentPadding = PaddingValues(8.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        if (mods.isEmpty()) {
            item {
                Box(modifier = Modifier.fillMaxWidth().padding(24.dp), contentAlignment = Alignment.Center) {
                    Text(
                        text = stringResource(R.string.cryo_gmods_empty),
                        style = MaterialTheme.typography.bodySmall,
                        color = CryoGlassColors.Frost.copy(alpha = 0.85f)
                    )
                }
            }
        }
        items(mods, key = { it.id }) { mod ->
            Column(
                modifier = Modifier.fillMaxWidth().cryoTile(active = mod.error == null && !mod.hidden).padding(10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    ModIcon(mod.icon)
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = mod.name,
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.Black,
                            color = Color.White,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        if (mod.version.isNotBlank()) Text(
                            text = "v" + mod.version,
                            style = MaterialTheme.typography.labelSmall,
                            color = CryoGlassColors.Frost.copy(alpha = 0.7f)
                        )
                    }
                    CryoChipButton(
                        text = stringResource(R.string.cryo_gmods_restart),
                        iconRes = R.drawable.ic_refresh,
                        onClick = { CmodGameHost.restart(mod.id) }
                    )
                }
                if (mod.error != null) {
                    Text(
                        text = stringResource(R.string.cryo_gmods_failed, mod.error),
                        style = MaterialTheme.typography.labelSmall,
                        color = Color(0xFFFF8A8A),
                        maxLines = 4,
                        overflow = TextOverflow.Ellipsis
                    )
                    return@Column
                }
                CryoToggleTile(
                    modifier = Modifier.fillMaxWidth(),
                    iconRes = if (mod.hidden) R.drawable.ic_visibility_off_outlined else R.drawable.ic_visibility_outlined,
                    title = stringResource(R.string.cryo_gmods_show),
                    checked = !mod.hidden,
                    onCheckedChange = { CmodGameHost.setModHidden(mod.id, !it) }
                )
                if (mod.widgets.isNotEmpty()) {
                    CryoSectionHeader(stringResource(R.string.cryo_gmods_widgets))
                    mod.widgets.forEach { w ->
                        CryoToggleTile(
                            modifier = Modifier.fillMaxWidth(),
                            iconRes = R.drawable.ic_dashboard_filled,
                            title = w.title,
                            checked = w.visible,
                            onCheckedChange = { CmodGameHost.setWidgetVisible(mod.id, w.id, it) }
                        )
                    }
                }
                if (mod.menu.isNotEmpty()) {
                    CryoSectionHeader(stringResource(R.string.cryo_gmods_actions))
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        mod.menu.forEach { item ->
                            ActionPill(item.title, item.icon) {
                                closeScreen()
                                CmodGameHost.runMenuItem(mod.id, item.id)
                            }
                        }
                    }
                }
                if (mod.windows.isNotEmpty()) {
                    CryoSectionHeader(stringResource(R.string.cryo_gmods_windows))
                    mod.windows.forEach { win ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp)
                        ) {
                            CryoTag(text = win.title.ifBlank { win.id }, modifier = Modifier.weight(1f), marquee = true)
                            CryoChipButton(text = stringResource(R.string.cryo_gmods_focus), onClick = {
                                closeScreen()
                                CmodGameHost.focusWindow(mod.id, win.id)
                            })
                            CryoChipButton(text = stringResource(R.string.cryo_gmods_close), onClick = { CmodGameHost.closeWindow(mod.id, win.id) })
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ModIcon(bitmap: Bitmap?) {
    if (bitmap != null) {
        val img = remember(bitmap) { bitmap.asImageBitmap() }
        Image(
            bitmap = img,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier.size(40.dp).clip(CircleShape).border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.6f), CircleShape)
        )
    } else {
        Box(
            modifier = Modifier.size(40.dp).clip(CircleShape).background(CryoGlassColors.Ice.copy(alpha = 0.16f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(modifier = Modifier.size(22.dp), painter = painterResource(R.drawable.ic_extension_outlined), contentDescription = null, tint = CryoGlassColors.Ice)
        }
    }
}

@Composable
private fun ActionPill(title: String, icon: Bitmap?, onClick: () -> Unit) {
    Row(
        modifier = Modifier
            .clip(CircleShape)
            .background(CryoGlassColors.Ice.copy(alpha = 0.12f))
            .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.55f), CircleShape)
            .clickable(onClick = onClick)
            .padding(start = if (icon != null) 4.dp else 14.dp, end = 14.dp, top = 4.dp, bottom = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        if (icon != null) {
            val img = remember(icon) { icon.asImageBitmap() }
            Image(bitmap = img, contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.size(26.dp).clip(CircleShape))
        }
        Text(text = title, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, color = Color.White, maxLines = 1)
    }
}
