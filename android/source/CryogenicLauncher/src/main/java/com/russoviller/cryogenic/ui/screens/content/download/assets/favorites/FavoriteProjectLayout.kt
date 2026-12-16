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
 *
 * Modified by RussoViller for Cryogenic Launcher (unofficial modified version):
 * "frost crystal" favorite card, original Cryogenic design.
 */

package com.russoviller.cryogenic.ui.screens.content.download.assets.favorites

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.download.assets.favorites.FavoriteEntry
import com.russoviller.cryogenic.game.download.assets.platform.Platform
import com.russoviller.cryogenic.game.download.assets.platform.PlatformClasses
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.CryoTag
import com.russoviller.cryogenic.ui.components.CryoTagFont
import com.russoviller.cryogenic.ui.components.cryoGlass
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.AssetsIcon
import com.russoviller.cryogenic.utils.animation.getAnimateTween
import com.russoviller.cryogenic.utils.formatNumberByLocale
import kotlinx.coroutines.launch

/** Cor do favorito no Cryogenic (mesma da pílula de favoritar). */
internal val FavoriteHeart = Color(0xFFFF6B9A)

private val CardShape = RoundedCornerShape(20.dp)

/** Ícone de cada categoria (os mesmos do menu de downloads). */
internal fun PlatformClasses.categoryIcon(): Int = when (this) {
    PlatformClasses.MOD -> R.drawable.ic_extension_outlined
    PlatformClasses.MOD_PACK -> R.drawable.ic_package_2_outlined
    PlatformClasses.RESOURCE_PACK -> R.drawable.ic_format_paint_outlined
    PlatformClasses.SAVES -> R.drawable.ic_public
    PlatformClasses.SHADERS -> R.drawable.ic_lightbulb
}

internal fun PlatformClasses.categoryText(): Int = when (this) {
    PlatformClasses.MOD -> R.string.download_category_mod
    PlatformClasses.MOD_PACK -> R.string.download_category_modpack
    PlatformClasses.RESOURCE_PACK -> R.string.download_category_resource_pack
    PlatformClasses.SAVES -> R.string.download_category_saves
    PlatformClasses.SHADERS -> R.string.download_category_shaders
}

/**
 * Cartão de favorito do Cryogenic: cristal vertical com faixa congelada no topo, ícone
 * "encaixado" na faixa, coração redondo para desfavoritar e etiquetas de gelo.
 * Projeto indisponível: cartão apagado, sem abrir, mas ainda dá para desfavoritar.
 */
@Composable
fun FavoriteProjectLayout(
    entry: FavoriteEntry,
    onClick: () -> Unit,
    onUnfavorite: () -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val project = entry.project
    val remote = entry.remote
    val invalid = entry.invalid

    val title = remote?.platformTitle() ?: project.title
    val description = remote?.platformSummary() ?: project.description
    val author = (remote?.platformAuthors() ?: project.authors).joinToString(", ")
    val iconUrl = remote?.platformIconUrl() ?: project.iconUrl
    val downloads = remote?.platformDownloadCount()
    val modloaders = remote?.platformModLoaders().orEmpty()

    val ice = CryoGlassColors.Ice
    val aurora = CryoGlassColors.Aurora
    val frost = CryoGlassColors.Frost

    val scale = remember { Animatable(initialValue = 0.92f) }
    LaunchedEffect(Unit) {
        scale.animateTo(targetValue = 1f, animationSpec = getAnimateTween())
    }

    Box(
        modifier = modifier
            .graphicsLayer { scaleY = scale.value; scaleX = scale.value }
            .clip(CardShape)
            .cryoGlass(shape = CardShape, cornerRadius = 20.dp)
            .clickable(enabled = !invalid, onClick = onClick)
    ) {
        Column(modifier = Modifier.alpha(if (invalid) 0.5f else 1f)) {
          Box(modifier = Modifier.fillMaxWidth()) {
            //faixa congelada: degradê do tema + linhas diagonais de geada
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(64.dp)
                    .background(
                        Brush.linearGradient(
                            listOf(ice.copy(alpha = 0.42f), aurora.copy(alpha = 0.30f), Color.Transparent)
                        )
                    )
                    .drawBehind {
                        val step = 14.dp.toPx()
                        val line = ice.copy(alpha = 0.10f)
                        var x = -size.height
                        while (x < size.width) {
                            drawLine(line, Offset(x, size.height), Offset(x + size.height, 0f), 1.dp.toPx())
                            x += step
                        }
                    }
            ) {
                CryoTag(
                    modifier = Modifier
                        .align(Alignment.TopStart)
                        .padding(start = 10.dp, top = 8.dp),
                    text = stringResource(project.classes.categoryText()).uppercase(),
                    icon = painterResource(project.classes.categoryIcon()),
                    accent = ice
                )
                PlatformBadge(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(end = 10.dp, top = 8.dp),
                    platform = entry.platform
                )
            }

            //ícone encaixado na faixa + coração
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 12.dp, end = 12.dp, top = 38.dp),
                verticalAlignment = Alignment.Bottom
            ) {
                Box(
                    modifier = Modifier
                        .size(74.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(CryoGlassColors.Deep)
                        .border(1.5.dp, Brush.linearGradient(listOf(ice, aurora)), RoundedCornerShape(18.dp)),
                    contentAlignment = Alignment.Center
                ) {
                    AssetsIcon(
                        modifier = Modifier.clip(RoundedCornerShape(15.dp)),
                        size = 68.dp,
                        iconUrl = iconUrl
                    )
                }
                Spacer(Modifier.weight(1f))
                HeartButton(onClick = onUnfavorite)
            }
          }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 12.dp, end = 12.dp, top = 6.dp),
                verticalArrangement = Arrangement.spacedBy(3.dp)
            ) {
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                    color = frost,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = author.takeIf { it.isNotBlank() }
                        ?.let { stringResource(R.string.download_assets_result_authors, it) } ?: " ",
                    style = MaterialTheme.typography.labelSmall,
                    color = ice.copy(alpha = 0.85f),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    modifier = Modifier.padding(top = 2.dp),
                    text = description,
                    style = MaterialTheme.typography.bodySmall,
                    color = frost.copy(alpha = 0.72f),
                    minLines = 2,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }

            //rodapé: divisória de gelo + downloads + loaders
            Box(
                modifier = Modifier
                    .padding(start = 12.dp, end = 12.dp, top = 8.dp, bottom = 8.dp)
                    .fillMaxWidth()
                    .height(1.dp)
                    .background(Brush.horizontalGradient(listOf(ice.copy(alpha = 0.55f), Color.Transparent)))
            )
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 12.dp, end = 12.dp, bottom = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    modifier = Modifier.size(14.dp),
                    painter = painterResource(R.drawable.ic_download_2_outlined),
                    contentDescription = null,
                    tint = ice
                )
                Text(
                    text = downloads?.let { formatNumberByLocale(context, it) } ?: "—",
                    style = TextStyle(fontFamily = CryoTagFont, fontWeight = FontWeight.Bold, fontSize = 11.sp),
                    color = frost
                )
                Spacer(Modifier.width(2.dp))
                Row(
                    modifier = Modifier.weight(1f),
                    horizontalArrangement = Arrangement.spacedBy(4.dp, Alignment.End)
                ) {
                    if (!invalid) modloaders.take(2).forEach { loader ->
                        CryoTag(text = loader.getDisplayName(), accent = frost, muted = true, fontSize = 9.sp)
                    }
                    if (!invalid && modloaders.size > 2) {
                        CryoTag(text = "+${modloaders.size - 2}", accent = frost, muted = true, fontSize = 9.sp)
                    }
                }
            }
        }

        if (invalid) {
            UnavailableIdentifier(modifier = Modifier.align(Alignment.BottomEnd).padding(end = 10.dp, bottom = 8.dp))
        }
    }
}

@Composable
private fun PlatformBadge(platform: Platform, modifier: Modifier = Modifier) {
    val short = when (platform) {
        Platform.CURSEFORGE -> "CF"
        Platform.MODRINTH -> "MR"
    }
    val tint = when (platform) {
        Platform.CURSEFORGE -> Color(0xFFFF8A4C)
        Platform.MODRINTH -> Color(0xFF3DDC84)
    }
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(6.dp))
            .background(CryoGlassColors.Deep.copy(alpha = 0.75f))
            .border(1.dp, tint.copy(alpha = 0.8f), RoundedCornerShape(6.dp))
            .padding(horizontal = 6.dp, vertical = 2.dp)
    ) {
        Text(
            text = short,
            style = TextStyle(fontFamily = CryoTagFont, fontWeight = FontWeight.Black, fontSize = 10.sp, letterSpacing = 1.sp),
            color = tint
        )
    }
}

/** Coração redondo: toque desfavorita (com um "encolher" de resposta). */
@Composable
private fun HeartButton(onClick: () -> Unit) {
    val press = remember { Animatable(1f) }
    androidx.compose.runtime.rememberCoroutineScope().let { scope ->
        Box(
            modifier = Modifier
                .size(38.dp)
                .graphicsLayer { scaleX = press.value; scaleY = press.value }
                .clip(CircleShape)
                .background(Brush.linearGradient(listOf(FavoriteHeart, Color(0xFFB57BFF))))
                .border(1.5.dp, Color.White.copy(alpha = 0.35f), CircleShape)
                .clickable {
                    scope.launch {
                        press.animateTo(0.8f, tween(90))
                        press.animateTo(1f, spring(dampingRatio = 0.45f))
                    }
                    onClick()
                },
            contentAlignment = Alignment.Center
        ) {
            Icon(
                modifier = Modifier.size(20.dp),
                painter = painterResource(R.drawable.ic_favorite_filled),
                contentDescription = null,
                tint = Color.White
            )
        }
    }
}

/**
 * Selo de indisponível, mostrado sobre o cartão quando o projeto remoto não existe mais.
 */
@Composable
private fun UnavailableIdentifier(
    modifier: Modifier = Modifier
) {
    val text = stringResource(R.string.favorites_item_unavailable)
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(50))
            .background(MaterialTheme.colorScheme.errorContainer)
            .padding(horizontal = 10.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Icon(
            modifier = Modifier.size(14.dp),
            painter = painterResource(R.drawable.ic_block_outlined),
            contentDescription = text,
            tint = MaterialTheme.colorScheme.onErrorContainer
        )
        Text(
            text = text.uppercase(),
            style = TextStyle(fontFamily = CryoTagFont, fontWeight = FontWeight.Bold, fontSize = 11.sp),
            color = MaterialTheme.colorScheme.onErrorContainer
        )
    }
}
