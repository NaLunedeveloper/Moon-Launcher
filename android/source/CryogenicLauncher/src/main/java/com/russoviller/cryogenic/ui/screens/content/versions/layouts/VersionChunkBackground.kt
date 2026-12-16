/*
 * Zalith Launcher 2
 * Copyright (C) 2025-2026 MovTery <movtery228@qq.com> and contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
 * See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/gpl-3.0.txt>.
 */

package com.russoviller.cryogenic.ui.screens.content.versions.layouts

import com.russoviller.cryogenic.ui.components.cryoBackground

import com.russoviller.cryogenic.ui.components.cryoTacticalBackdrop
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.draw.drawBehind
import com.russoviller.cryogenic.ui.components.cryoGradient
import com.russoviller.cryogenic.ui.components.cryoGlass
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.draw.clip
import androidx.compose.ui.Alignment
import androidx.compose.material3.Text
import androidx.compose.material3.Icon
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.border
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.ui.components.BackgroundCard
import androidx.compose.runtime.CompositionLocalProvider
import com.russoviller.cryogenic.ui.components.LocalCryoUltra
import com.russoviller.cryogenic.ui.components.UltraIconTile
import com.russoviller.cryogenic.ui.components.ultraInset
import com.russoviller.cryogenic.ui.components.ultraPanel
import com.russoviller.cryogenic.ui.components.ultraShape

@Composable
fun VersionChunkBackground(
    modifier: Modifier = Modifier,
    paddingValues: PaddingValues = PaddingValues(horizontal = 8.dp, vertical = 4.dp),
    shape: Shape = MaterialTheme.shapes.extraLarge,
    content: @Composable ColumnScope.() -> Unit
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .ultraPanel(shape = ultraShape(24.dp, 8.dp))
            .padding(paddingValues)
    ) {
        CompositionLocalProvider(
            LocalCryoUltra provides true,
            androidx.compose.material3.LocalContentColor provides CryoGlassColors.Frost
        ) {
            content()
        }
    }
}

enum class CryoVersionPage(
    val iconRes: Int,
    val titleRes: Int,
    val descRes: Int,
    val folder: String,
    val tipsRes: List<Int>
) {
    Mods(
        com.russoviller.cryogenic.R.drawable.ic_extension_outlined,
        com.russoviller.cryogenic.R.string.cryo_page_mods_title,
        com.russoviller.cryogenic.R.string.cryo_page_mods_desc,
        "mods",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_mods_tip1, com.russoviller.cryogenic.R.string.cryo_page_mods_tip2)
    ),
    Saves(
        com.russoviller.cryogenic.R.drawable.ic_public,
        com.russoviller.cryogenic.R.string.cryo_page_saves_title,
        com.russoviller.cryogenic.R.string.cryo_page_saves_desc,
        "saves",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_saves_tip1, com.russoviller.cryogenic.R.string.cryo_page_saves_tip2)
    ),
    ResourcePacks(
        com.russoviller.cryogenic.R.drawable.ic_format_paint_outlined,
        com.russoviller.cryogenic.R.string.cryo_page_resource_title,
        com.russoviller.cryogenic.R.string.cryo_page_resource_desc,
        "resourcepacks",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_resource_tip1, com.russoviller.cryogenic.R.string.cryo_page_resource_tip2)
    ),
    Shaders(
        com.russoviller.cryogenic.R.drawable.ic_lightbulb,
        com.russoviller.cryogenic.R.string.cryo_page_shaders_title,
        com.russoviller.cryogenic.R.string.cryo_page_shaders_desc,
        "shaderpacks",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_shaders_tip1, com.russoviller.cryogenic.R.string.cryo_page_shaders_tip2)
    ),
    Screenshots(
        com.russoviller.cryogenic.R.drawable.ic_photo_library_outlined,
        com.russoviller.cryogenic.R.string.cryo_page_screens_title,
        com.russoviller.cryogenic.R.string.cryo_page_screens_desc,
        "screenshots",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_screens_tip1, com.russoviller.cryogenic.R.string.cryo_page_screens_tip2)
    ),
    ModifyVersion(
        com.russoviller.cryogenic.R.drawable.ic_edit_filled,
        com.russoviller.cryogenic.R.string.cryo_page_modify_title,
        com.russoviller.cryogenic.R.string.cryo_page_modify_desc,
        "versions",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_modify_tip1, com.russoviller.cryogenic.R.string.cryo_page_modify_tip2)
    ),
    Servers(
        com.russoviller.cryogenic.R.drawable.ic_dns_outlined,
        com.russoviller.cryogenic.R.string.cryo_page_servers_title,
        com.russoviller.cryogenic.R.string.cryo_page_servers_desc,
        "servers.dat",
        listOf(com.russoviller.cryogenic.R.string.cryo_page_servers_tip1, com.russoviller.cryogenic.R.string.cryo_page_servers_tip2)
    )
}

@Composable
fun CryoVersionChunk(
    page: CryoVersionPage,
    modifier: Modifier = Modifier,
    paddingValues: PaddingValues = PaddingValues(horizontal = 8.dp, vertical = 4.dp),
    content: @Composable ColumnScope.() -> Unit
) {
    CompositionLocalProvider(LocalCryoUltra provides true) {
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        CryoVersionInfoPanel(
            page = page,
            modifier = Modifier
                .width(210.dp)
                .fillMaxHeight()
        )
        VersionChunkBackground(
            modifier = Modifier
                .weight(1f)
                .fillMaxHeight(),
            paddingValues = paddingValues,
            shape = RoundedCornerShape(20.dp),
            content = content
        )
    }
    }
}

@Composable
fun CryoVersionInfoPanel(
    page: CryoVersionPage,
    modifier: Modifier = Modifier
) {
    CryoTacticalInfoPanel(
        iconRes = page.iconRes,
        title = stringResource(page.titleRes),
        description = stringResource(page.descRes),
        folder = page.folder,
        tips = page.tipsRes.map { stringResource(it) },
        modifier = modifier
    )
}

@Composable
fun CryoTacticalInfoPanel(
    iconRes: Int,
    title: String,
    description: String,
    folder: String,
    tips: List<String>,
    modifier: Modifier = Modifier,
    extra: String? = null,
    actions: @Composable ColumnScope.() -> Unit = {}
) {
    Column(
        modifier = modifier
            .ultraPanel(shape = ultraShape(24.dp, 8.dp))
            .verticalScroll(rememberScrollState())
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        //ícone grande e título
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            UltraIconTile(icon = iconRes, size = 52.dp)
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = "CRYO // " + folder.uppercase(),
                    style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 1.5.sp, fontSize = 9.sp),
                    color = CryoGlassColors.Ice,
                    maxLines = 1
                )
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleLarge.copy(
                        brush = Brush.horizontalGradient(listOf(Color.White, CryoGlassColors.Ice))
                    ),
                    fontWeight = FontWeight.Black,
                    maxLines = 1
                )
            }
        }
        Text(
            text = description,
            style = MaterialTheme.typography.labelMedium,
            color = CryoGlassColors.Frost.copy(alpha = 0.82f)
        )
        //pasta
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .ultraInset(shape = RoundedCornerShape(12.dp))
                .padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Icon(
                modifier = Modifier.size(16.dp),
                painter = painterResource(com.russoviller.cryogenic.R.drawable.ic_folder_outlined),
                contentDescription = null,
                tint = CryoGlassColors.Ice
            )
            Text(
                modifier = Modifier.weight(1f),
                text = "/" + folder,
                style = MaterialTheme.typography.labelMedium.copy(fontFamily = FontFamily.Monospace),
                fontWeight = FontWeight.Bold,
                color = Color.White,
                maxLines = 1
            )
            Box(
                modifier = Modifier
                    .size(8.dp)
                    .clip(androidx.compose.foundation.shape.CircleShape)
                    .background(CryoGlassColors.Aurora)
            )
        }
        extra?.let {
            Text(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .cryoBackground(cryoGradient())
                    .padding(horizontal = 12.dp, vertical = 8.dp),
                text = it,
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.Black,
                color = CryoGlassColors.Deep,
                maxLines = 2
            )
        }
        if (tips.isNotEmpty()) {
            Text(
                text = stringResource(com.russoviller.cryogenic.R.string.cryo_tips).uppercase(),
                style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 2.sp),
                color = CryoGlassColors.Ice
            )
        }
        tips.forEachIndexed { index, tip ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .ultraInset(shape = ultraShape(12.dp, 4.dp))
                    .padding(10.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(22.dp)
                        .clip(RoundedCornerShape(7.dp))
                        .cryoBackground(cryoGradient()),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        text = "${index + 1}",
                        style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace),
                        fontWeight = FontWeight.Black,
                        color = CryoGlassColors.Deep
                    )
                }
                Text(
                    modifier = Modifier.weight(1f),
                    text = tip,
                    style = MaterialTheme.typography.labelSmall,
                    color = CryoGlassColors.Frost.copy(alpha = 0.9f)
                )
            }
        }
        actions()
    }
}
