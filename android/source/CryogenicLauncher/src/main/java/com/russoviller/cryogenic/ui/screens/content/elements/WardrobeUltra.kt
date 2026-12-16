/*
 * Cryogenic Launcher (unofficial modified version of Zalith Launcher 2)
 * Copyright (C) 2026 RussoViller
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

package com.russoviller.cryogenic.ui.screens.content.elements

import android.os.Build
import android.view.WindowManager
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.DialogWindowProvider
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.PetModelView
import com.russoviller.cryogenic.ui.components.cryoBackground
import com.russoviller.cryogenic.ui.components.cryoGradient
import com.russoviller.cryogenic.ui.components.cryoLiquid
import com.russoviller.cryogenic.ui.components.cryoLiquidRim
import com.russoviller.cryogenic.ui.components.safeRadialGradient
import com.russoviller.petlib.ArmModel
import com.russoviller.petlib.PetAnimation
import com.russoviller.petlib.PetTapReaction
import kotlinx.coroutines.delay
import kotlin.math.cos
import kotlin.math.sin
import kotlin.random.Random

/*
 * Guarda-roupa "Ultra": vidro mais fechado (o fundo quase não aparece), palco com piso e pedestal
 * onde o personagem pisa de verdade, e o personagem vivo com o tempo (olha para os lados, acena).
 */

/**
 * Janela do guarda-roupa sobre o fundo escurecido: o que está atrás não compete com a tela.
 * (Sem desfoque da janela de trás: ele refazia o fundo a cada quadro da prévia e derrubava o FPS.)
 */
@Composable
fun WardrobeWindowBackdrop() {
    val view = LocalView.current
    DisposableEffect(view) {
        val window = (view.parent as? DialogWindowProvider)?.window
        if (window != null) {
            window.addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            window.setDimAmount(0.62f)
        }
        onDispose { }
    }
}

/**
 * Vidro do guarda-roupa. Com Liquid Glass: vidro escuro e denso (quase opaco), película clara,
 * reflexo no topo, chanfro interno e aro de luz; sem Liquid Glass: painel escuro com aro do tema.
 */
fun Modifier.wardrobeGlass(shape: Shape, radius: Dp, liquid: Boolean): Modifier {
    val deep = CryoGlassColors.Deep
    val navy = CryoGlassColors.Navy
    val ice = CryoGlassColors.Ice
    val aurora = CryoGlassColors.Aurora
    val base = this
        .drawBehind {
            //sombra macia embaixo do vidro
            val r = radius.toPx().coerceAtMost(size.minDimension / 2f)
            for (i in 1..4) {
                val grow = i * 2.dp.toPx()
                drawRoundRect(
                    color = Color.Black.copy(alpha = 0.14f / i),
                    topLeft = Offset(-grow, -grow + 4.dp.toPx()),
                    size = Size(size.width + grow * 2, size.height + grow * 2),
                    cornerRadius = CornerRadius(r + grow),
                    style = Stroke(2.6.dp.toPx())
                )
            }
        }
        .clip(shape)
    return base.drawWithCache {
        val outline = shape.createOutline(size, layoutDirection, this)
        val fill = if (liquid) Brush.verticalGradient(listOf(navy.copy(alpha = 0.86f), deep.copy(alpha = 0.93f), deep.copy(alpha = 0.96f)))
        else Brush.linearGradient(listOf(deep.copy(alpha = 0.95f), navy.copy(alpha = 0.92f), deep.copy(alpha = 0.97f)))
        val band = minOf(size.height * 0.5f, 60.dp.toPx()).coerceAtLeast(1f)
        val sheen = Brush.verticalGradient(
            listOf(Color.White.copy(alpha = if (liquid) 0.20f else 0.08f), Color.White.copy(alpha = 0.03f), Color.Transparent),
            startY = 0f, endY = band
        )
        val glowR = size.minDimension.coerceAtLeast(1f)
        val tint = safeRadialGradient(
            listOf(aurora.copy(alpha = 0.16f), Color.Transparent),
            center = Offset(size.width, 0f),
            radius = glowR
        )
        val tint2 = safeRadialGradient(
            listOf(ice.copy(alpha = 0.12f), Color.Transparent),
            center = Offset(0f, size.height),
            radius = glowR
        )
        val inset = 3.dp.toPx()
        val bevel = if (liquid && size.minDimension > inset * 4)
            shape.createOutline(Size(size.width - inset * 2, size.height - inset * 2), layoutDirection, this) else null
        val stroke = (if (liquid) 1.8.dp else 1.2.dp).toPx()
        val border = shape.createOutline(Size(size.width - stroke, size.height - stroke), layoutDirection, this)
        val rim = if (liquid) cryoLiquidRimBrush() else Brush.linearGradient(listOf(ice.copy(alpha = 0.7f), ice.copy(alpha = 0.08f), aurora.copy(alpha = 0.45f)))
        onDrawWithContent {
            drawOutline(outline, fill)
            drawCircle(tint, glowR, Offset(size.width, 0f))
            drawCircle(tint2, glowR, Offset(0f, size.height))
            drawOutline(outline, sheen)
            bevel?.let { translate(inset, inset) { drawOutline(it, Color.White.copy(alpha = 0.10f), style = Stroke(1.4.dp.toPx())) } }
            drawContent()
            translate(stroke / 2f, stroke / 2f) { drawOutline(border, rim, style = Stroke(stroke)) }
        }
    }
}

private fun cryoLiquidRimBrush(): Brush = Brush.verticalGradient(
    listOf(Color.White.copy(alpha = 0.85f), Color.White.copy(alpha = 0.18f), CryoGlassColors.Ice.copy(alpha = 0.55f))
)

private const val MODEL_HEIGHT_FRACTION = 0.75f
private const val MODEL_FEET_FRACTION = 0.85f

/**
 * Palco do guarda-roupa ("vitrine"): luz de cima, um disco giratório de vidro onde o personagem
 * anda (mesma animação do Zalith Launcher 2: caminhando, 0,8x) e, embaixo, a barra com o modelo
 * do braço e o botão de pausar. O cenário é desenhado uma vez; só o personagem se mexe.
 */
@Composable
fun WardrobeStage(
    modifier: Modifier = Modifier,
    skin: ByteArray?,
    cape: ByteArray?,
    arm: ArmModel?,
    frozen: Boolean,
    paused: Boolean,
    modelLabel: String?,
    onToggleFrozen: () -> Unit
) {
    val liquid = cryoLiquid
    val shape = RoundedCornerShape(26.dp)
    val ice = CryoGlassColors.Ice
    val aurora = CryoGlassColors.Aurora

    Box(
        modifier = modifier
            .clip(shape)
            .background(Brush.verticalGradient(listOf(CryoGlassColors.Navy, CryoGlassColors.Deep, Color(0xFF03070C))))
            .border(1.2.dp, if (liquid) cryoLiquidRim(0.7f) else Brush.linearGradient(listOf(ice.copy(alpha = 0.5f), ice.copy(alpha = 0.06f))), shape)
    ) {
        BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
            val dock = 58.dp
            //o personagem ocupa ~58% da altura do palco (menor, como no Zalith)
            val stageH = maxHeight - dock
            val modelH = (stageH * 0.58f).coerceAtMost(maxWidth * 1.1f)
            val viewSize = modelH / MODEL_HEIGHT_FRACTION
            val feetY = stageH - 40.dp
            Canvas(modifier = Modifier.fillMaxSize().graphicsLayer()) {
                val w = size.width
                val h = size.height
                val cx = w / 2f
                val floor = feetY.toPx()
                //luz de cima, bem aberta
                drawCircle(
                    safeRadialGradient(listOf(ice.copy(alpha = 0.22f), aurora.copy(alpha = 0.08f), Color.Transparent), center = Offset(cx, floor * 0.45f), radius = h * 0.6f),
                    radius = h * 0.6f,
                    center = Offset(cx, floor * 0.45f)
                )
                val beam = Path().apply {
                    moveTo(cx - w * 0.05f, 0f)
                    lineTo(cx + w * 0.05f, 0f)
                    lineTo(cx + w * 0.26f, floor)
                    lineTo(cx - w * 0.26f, floor)
                    close()
                }
                drawPath(beam, Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.10f), Color.Transparent), startY = 0f, endY = floor))
                //disco giratório
                val rw = (w * 0.34f).coerceAtMost(modelH.toPx() * 0.62f)
                val rh = rw * 0.22f
                val thick = 6.dp.toPx()
                drawOval(
                    safeRadialGradient(listOf(Color.Black.copy(alpha = 0.55f), Color.Transparent), center = Offset(cx, floor + rh * 0.8f), radius = rw * 1.3f),
                    topLeft = Offset(cx - rw * 1.3f, floor - rh * 0.1f),
                    size = Size(rw * 2.6f, rh * 2.2f)
                )
                drawOval(
                    Brush.verticalGradient(listOf(ice.copy(alpha = 0.35f), aurora.copy(alpha = 0.15f)), startY = floor, endY = floor + rh + thick),
                    topLeft = Offset(cx - rw, floor - rh + thick),
                    size = Size(rw * 2f, rh * 2f)
                )
                drawOval(
                    Brush.radialGradient(
                        listOf(ice.copy(alpha = 0.30f), CryoGlassColors.Navy.copy(alpha = 0.85f)),
                        center = Offset(cx, floor),
                        radius = rw
                    ),
                    topLeft = Offset(cx - rw, floor - rh),
                    size = Size(rw * 2f, rh * 2f)
                )
                for (k in 1..3) {
                    val f = k / 4f
                    drawOval(
                        ice.copy(alpha = 0.10f + 0.06f * k),
                        Offset(cx - rw * f, floor - rh * f),
                        Size(rw * 2f * f, rh * 2f * f),
                        style = Stroke(1.dp.toPx())
                    )
                }
                drawOval(Color.White.copy(alpha = 0.55f), Offset(cx - rw, floor - rh), Size(rw * 2f, rh * 2f), style = Stroke(1.5.dp.toPx()))
                //sombra de contato dos pés
                drawOval(
                    safeRadialGradient(listOf(Color.Black.copy(alpha = 0.5f), Color.Transparent), center = Offset(cx, floor), radius = rw * 0.38f),
                    topLeft = Offset(cx - rw * 0.38f, floor - rh * 0.3f),
                    size = Size(rw * 0.76f, rh * 0.6f)
                )
            }

            PetModelView(
                modifier = Modifier
                    .requiredSize(viewSize)
                    .align(Alignment.TopCenter)
                    .offset(y = feetY - viewSize * MODEL_FEET_FRACTION + ((viewSize - maxHeight) / 2).coerceAtLeast(0.dp)),
                skin = skin,
                cape = cape,
                arm = arm,
                animation = if (frozen) null else PetAnimation.Walking,
                animationSpeed = 0.8f,
                tapReaction = PetTapReaction.Squash,
                gazeEnabled = false,
                //personagem menor: dá para rodar a 60 FPS sem pesar
                maxFps = 60,
                superSample = 1f,
                threadCap = 3,
                paused = paused
            )

            //barra de baixo: modelo do braço + pausar/animar
            Row(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 10.dp)
                    .height(40.dp)
                    .clip(CircleShape)
                    .background(Color.Black.copy(alpha = 0.35f))
                    .border(1.dp, Color.White.copy(alpha = 0.14f), CircleShape)
                    .padding(4.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                modelLabel?.let { label ->
                    Box(
                        modifier = Modifier
                            .height(32.dp)
                            .clip(CircleShape)
                            .background(ice.copy(alpha = 0.12f))
                            .padding(horizontal = 14.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = label,
                            style = MaterialTheme.typography.labelMedium.copy(letterSpacing = 1.5.sp, shadow = null),
                            fontWeight = FontWeight.Black,
                            color = ice,
                            maxLines = 1
                        )
                    }
                }
                Row(
                    modifier = Modifier
                        .height(32.dp)
                        .clip(CircleShape)
                        .then(
                            if (frozen) Modifier.cryoBackground(cryoGradient())
                            else Modifier.background(Color.White.copy(alpha = 0.08f))
                        )
                        .clickable(onClick = onToggleFrozen)
                        .padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Icon(
                        modifier = Modifier.size(16.dp),
                        painter = painterResource(if (frozen) R.drawable.ic_play_arrow_filled else R.drawable.ic_pause_filled),
                        contentDescription = null,
                        tint = if (frozen) CryoGlassColors.Deep else ice
                    )
                    Text(
                        text = stringResource(if (frozen) R.string.cryo_wardrobe_animate else R.string.cryo_wardrobe_freeze),
                        style = MaterialTheme.typography.labelMedium.copy(shadow = null),
                        fontWeight = FontWeight.Black,
                        color = if (frozen) CryoGlassColors.Deep else Color.White,
                        maxLines = 1
                    )
                }
            }
        }
    }
}

/**
 * Guarda-roupa novo: só o personagem, grande, à esquerda (sem palco, luz ou botões em volta).
 * Arraste para girar; toque para ele reagir.
 */
@Composable
fun WardrobeCharacter(
    modifier: Modifier = Modifier,
    skin: ByteArray?,
    cape: ByteArray?,
    arm: ArmModel?,
    frozen: Boolean,
    paused: Boolean,
    /** Outra parte da tela está rolando: a prévia baixa o FPS para não disputar a CPU. */
    busy: Boolean = false
) {
    //Girando/tocando: 60 FPS. Parado (só a animação de respirar): 30 FPS.
    var touching by remember { mutableStateOf(false) }
    BoxWithConstraints(
        modifier = modifier.pointerInput(Unit) {
            awaitPointerEventScope {
                while (true) {
                    val event = awaitPointerEvent(androidx.compose.ui.input.pointer.PointerEventPass.Initial)
                    touching = event.changes.any { it.pressed }
                }
            }
        }
    ) {
        //o personagem ocupa ~84% da altura da coluna
        val modelH = (maxHeight * 0.845f).coerceAtMost(maxWidth * 1.55f)
        val viewSize = modelH / MODEL_HEIGHT_FRACTION
        val feetY = maxHeight * 0.95f
        //Rasterizador na CPU: o buffer fica com no máx. ~760 px de lado e o TextureView amplia
        val density = androidx.compose.ui.platform.LocalDensity.current
        val renderScale = remember(viewSize, density) {
            val px = with(density) { viewSize.toPx() }
            if (px <= 0f) 1f else (760f / px).coerceIn(0.5f, 1f)
        }
        PetModelView(
            modifier = Modifier
                .requiredSize(viewSize)
                .align(Alignment.TopCenter)
                .offset(y = feetY - viewSize * MODEL_FEET_FRACTION + ((viewSize - maxHeight) / 2).coerceAtLeast(0.dp)),
            skin = skin,
            cape = cape,
            arm = arm,
            animation = if (frozen) null else PetAnimation.Idle,
            tapReaction = PetTapReaction.Squash,
            gazeEnabled = false,
            maxFps = when {
                touching -> 60
                busy -> 20
                else -> 30
            },
            superSample = 1f,
            threadCap = 3,
            paused = paused,
            renderScale = renderScale
        )
    }
}
