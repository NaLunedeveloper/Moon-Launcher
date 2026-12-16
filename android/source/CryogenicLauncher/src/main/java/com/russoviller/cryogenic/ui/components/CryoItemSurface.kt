package com.russoviller.cryogenic.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

fun cryoChamferShape(cut: Dp): Shape = RoundedCornerShape(cut)

/** Forma dos itens das listas de conteúdo das versões (Ultra). */
val UltraItemShape: Shape = ultraShape(16.dp, 6.dp)

/**
 * Item das listas de conteúdo (mods, texturas, shaders, mundos, servidores, prints):
 * obsidiana quase opaca (texto sempre legível), barra de cor à esquerda em toda a altura,
 * brilho no topo e borda em degradê.
 */
@Composable
fun CryoItemSurface(
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
    shape: Shape? = null,
    color: Color = Color.Unspecified,
    contentColor: Color = CryoGlassColors.Frost,
    accent: Color = CryoGlassColors.Ice,
    content: @Composable () -> Unit
) {
    val itemShape = shape ?: UltraItemShape
    val deep = CryoGlassColors.Deep
    val navy = CryoGlassColors.Navy
    val aurora = CryoGlassColors.Aurora
    //Liquid Glass: um pouco mais aberto (o vidro do painel aparece), ainda escuro para ler
    val glassK = if (cryoLiquid && !CryoTheme.inGame) 0.72f else 1f
    Box(
        modifier = modifier
            .clip(itemShape)
            .background(
                Brush.horizontalGradient(
                    listOf(
                        accent.copy(alpha = 0.16f).compositeOverSafe(deep.copy(alpha = 0.88f * glassK)),
                        navy.copy(alpha = 0.84f * glassK),
                        deep.copy(alpha = 0.9f * glassK)
                    )
                )
            )
            .drawBehind {
                drawRect(
                    Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.06f), Color.Transparent), endY = size.height * 0.5f)
                )
                val w = 3.dp.toPx()
                drawRoundRect(
                    brush = Brush.verticalGradient(listOf(accent, aurora.copy(alpha = 0.6f))),
                    topLeft = Offset(0f, size.height * 0.12f),
                    size = Size(w, size.height * 0.76f),
                    cornerRadius = CornerRadius(w / 2f)
                )
            }
            .then(
                //Liquid Glass: película e brilho de vidro, com aro claro
                if (cryoLiquid && !CryoTheme.inGame) Modifier.drawBehind {
                    drawRect(
                        Brush.verticalGradient(
                            listOf(Color.White.copy(alpha = 0.12f), Color.White.copy(alpha = 0.03f), Color.Transparent),
                            endY = size.height * 0.6f
                        )
                    )
                } else Modifier
            )
            .border(
                if (cryoLiquid && !CryoTheme.inGame) 1.4.dp else 1.dp,
                if (cryoLiquid && !CryoTheme.inGame) cryoLiquidRim(0.6f)
                else Brush.linearGradient(listOf(accent.copy(alpha = 0.75f), accent.copy(alpha = 0.08f), aurora.copy(alpha = 0.4f))),
                itemShape
            )
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
    ) {
        CompositionLocalProvider(LocalContentColor provides contentColor) {
            content()
        }
    }
}

private fun Color.compositeOverSafe(background: Color): Color {
    val a = alpha + background.alpha * (1f - alpha)
    if (a <= 0f) return Color.Transparent
    return Color(
        red = (red * alpha + background.red * background.alpha * (1f - alpha)) / a,
        green = (green * alpha + background.green * background.alpha * (1f - alpha)) / a,
        blue = (blue * alpha + background.blue * background.alpha * (1f - alpha)) / a,
        alpha = a
    )
}
