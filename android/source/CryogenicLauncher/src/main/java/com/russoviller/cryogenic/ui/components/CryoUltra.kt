package com.russoviller.cryogenic.ui.components

import androidx.annotation.DrawableRes
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.russoviller.cryogenic.R

/**
 * "Cryo Ultra": visual das telas de versão (painéis escuros de obsidiana com cantos
 * assimétricos, marcas de canto de gelo e botões em squircle). As telas que usam o visual
 * fornecem [LocalCryoUltra] = true, e os componentes compartilhados (botões, itens, barras)
 * trocam para o estilo Ultra só dentro delas.
 */
val LocalCryoUltra = compositionLocalOf { false }

val UltraRed = Color(0xFFFF6B8A)
val UltraGreen = Color(0xFF7CF5A8)

/** Forma do Ultra: todos os cantos arredondados por igual ([small] é ignorado, mantido por compatibilidade). */
@Suppress("UNUSED_PARAMETER")
fun ultraShape(big: Dp = 22.dp, small: Dp = 8.dp): Shape = UltraRoundShape(big)

/** Canto redondo que guarda o raio (a lente do Liquid Glass precisa dele). */
class UltraRoundShape(val radius: Dp) : Shape by RoundedCornerShape(radius) {
    override fun equals(other: Any?): Boolean = other is UltraRoundShape && other.radius == radius
    override fun hashCode(): Int = radius.hashCode()
}

private fun Shape.ultraRadius(): Dp = (this as? UltraRoundShape)?.radius ?: 22.dp

/** Liquid Glass ligado (fora do jogo). */
private val ultraLiquid: Boolean get() = cryoLiquid && !CryoTheme.inGame

val UltraSquircle = RoundedCornerShape(12.dp)

/**
 * Painel de obsidiana: fundo escuro quase opaco (texto sempre legível sobre qualquer papel
 * de parede), brilho no topo, aurora no canto e marcas de canto de gelo.
 */
fun Modifier.ultraPanel(
    shape: Shape = ultraShape(),
    accent: Color? = null,
    corners: Boolean = false,
    strength: Float = 1f
): Modifier {
    val ice = accent ?: CryoGlassColors.Ice
    val aurora = CryoGlassColors.Aurora
    val deep = CryoGlassColors.Deep
    val navy = CryoGlassColors.Navy
    if (ultraLiquid) return this.ultraLiquidPanel(shape, ice, strength)
    return this
        .clip(shape)
        .background(
            Brush.linearGradient(
                listOf(
                    deep.copy(alpha = 0.90f * strength),
                    navy.copy(alpha = 0.82f * strength),
                    deep.copy(alpha = 0.93f * strength)
                )
            )
        )
        .drawBehind {
            drawRect(
                Brush.verticalGradient(
                    listOf(ice.copy(alpha = 0.10f), Color.Transparent),
                    endY = size.height * 0.4f
                )
            )
            val r = size.minDimension.coerceAtLeast(1f)
            drawCircle(
                Brush.radialGradient(
                    listOf(aurora.copy(alpha = 0.16f), Color.Transparent),
                    center = Offset(size.width, 0f),
                    radius = r
                ),
                radius = r,
                center = Offset(size.width, 0f)
            )
            if (corners) {
                val l = 16.dp.toPx()
                val sw = 2.dp.toPx()
                val i = 7.dp.toPx()
                val c = ice.copy(alpha = 0.85f)
                drawLine(c, Offset(i, i), Offset(i + l, i), sw, StrokeCap.Round)
                drawLine(c, Offset(i, i), Offset(i, i + l), sw, StrokeCap.Round)
                val bx = size.width - i
                val by = size.height - i
                drawLine(aurora.copy(alpha = 0.85f), Offset(bx, by), Offset(bx - l, by), sw, StrokeCap.Round)
                drawLine(aurora.copy(alpha = 0.85f), Offset(bx, by), Offset(bx, by - l), sw, StrokeCap.Round)
            }
        }
        .border(
            1.dp,
            Brush.linearGradient(listOf(ice.copy(alpha = 0.7f), ice.copy(alpha = 0.08f), aurora.copy(alpha = 0.5f))),
            shape
        )
}

/**
 * Painel no Liquid Glass: vidro de verdade (o fundo refratado aparece pela lente, Android 13+),
 * com película, brilho, aros claros e sombra, mas com o tom escuro bem mais fechado que o vidro
 * comum para as letras continuarem fáceis de ler.
 */
private fun Modifier.ultraLiquidPanel(shape: Shape, ice: Color, strength: Float): Modifier {
    val radius = shape.ultraRadius()
    val deep = CryoGlassColors.Deep
    val navy = CryoGlassColors.Navy
    val lens = CryoBackdrop.supported
    val lensActive = lens && CryoBackdrop.layer != null
    //com a lente o fundo já vem refratado e escurecido pelo tom: fica um pouco mais aberto
    val k = (if (lensActive) 0.74f else 0.82f) * strength
    return this
        .drawBehind {
            //sombra macia embaixo do vidro
            val r = radius.toPx().coerceAtMost(size.minDimension / 2f)
            for (i in 1..4) {
                val grow = i * 1.6.dp.toPx()
                drawRoundRect(
                    color = Color.Black.copy(alpha = 0.11f / i),
                    topLeft = Offset(-grow, -grow + 3.dp.toPx()),
                    size = androidx.compose.ui.geometry.Size(size.width + grow * 2, size.height + grow * 2),
                    cornerRadius = androidx.compose.ui.geometry.CornerRadius(r + grow),
                    style = androidx.compose.ui.graphics.drawscope.Stroke(2.2.dp.toPx())
                )
            }
        }
        .clip(shape)
        .then(if (lens) Modifier.cryoLens(radius) else Modifier)
        .drawWithCache {
            val fill = Brush.verticalGradient(
                listOf(navy.copy(alpha = 0.86f * k), deep.copy(alpha = 0.95f * k))
            )
            val frost = Brush.verticalGradient(
                listOf(Color.White.copy(alpha = 0.12f), Color.White.copy(alpha = 0.04f), ice.copy(alpha = 0.08f))
            )
            val band = minOf(size.height * 0.6f, 44.dp.toPx()).coerceAtLeast(1f)
            val sheenTop = Brush.verticalGradient(
                listOf(Color.White.copy(alpha = 0.24f), Color.White.copy(alpha = 0.05f), Color.Transparent),
                startY = 0f, endY = band
            )
            val sheenBottom = Brush.verticalGradient(
                listOf(Color.Transparent, ice.copy(alpha = 0.18f)),
                startY = size.height - band, endY = size.height
            )
            val corner = Brush.linearGradient(
                listOf(Color.White.copy(alpha = 0.16f), Color.Transparent),
                start = Offset.Zero,
                end = Offset(minOf(size.width * 0.55f, 260.dp.toPx()), minOf(size.height * 0.9f, 200.dp.toPx()))
            )
            val stroke = 1.8.dp.toPx()
            val inset1 = stroke + 1.dp.toPx()
            val outline = shape.createOutline(size, layoutDirection, this)
            val bevel = if (size.minDimension > inset1 * 4) {
                shape.createOutline(androidx.compose.ui.geometry.Size(size.width - inset1 * 2, size.height - inset1 * 2), layoutDirection, this)
            } else null
            val borderOutline = shape.createOutline(androidx.compose.ui.geometry.Size(size.width - stroke, size.height - stroke), layoutDirection, this)
            val rim = cryoLiquidRim()
            onDrawWithContent {
                drawOutline(outline, fill)
                drawOutline(outline, frost)
                drawOutline(outline, corner)
                drawOutline(outline, sheenTop)
                drawOutline(outline, sheenBottom)
                bevel?.let { translate(inset1, inset1) { drawOutline(it, Color.White.copy(alpha = 0.18f), style = androidx.compose.ui.graphics.drawscope.Stroke(1.2.dp.toPx())) } }
                drawContent()
                translate(stroke / 2f, stroke / 2f) {
                    drawOutline(borderOutline, rim, style = androidx.compose.ui.graphics.drawscope.Stroke(stroke))
                }
            }
        }
}

/** Superfície interna (cartões dentro de um painel). */
fun Modifier.ultraInset(shape: Shape = ultraShape(16.dp, 6.dp), accent: Color? = null, selected: Boolean = false): Modifier {
    val ice = accent ?: CryoGlassColors.Ice
    if (ultraLiquid) {
        //Liquid Glass: placa de vidro dentro do painel (película clara + aro branco)
        return this
            .clip(shape)
            .background(
                Brush.verticalGradient(
                    listOf(
                        Color.White.copy(alpha = if (selected) 0.16f else 0.09f),
                        ice.copy(alpha = if (selected) 0.16f else 0.06f),
                        CryoGlassColors.Deep.copy(alpha = 0.30f)
                    )
                )
            )
            .border(
                if (selected) 1.8.dp else 1.2.dp,
                if (selected) cryoGradient() else cryoLiquidRim(0.55f),
                shape
            )
    }
    return this
        .clip(shape)
        .background(
            Brush.linearGradient(
                listOf(
                    ice.copy(alpha = if (selected) 0.22f else 0.10f),
                    Color.White.copy(alpha = 0.03f),
                    CryoGlassColors.Deep.copy(alpha = 0.35f)
                )
            )
        )
        .border(
            if (selected) 1.5.dp else 1.dp,
            if (selected) cryoGradient()
            else Brush.linearGradient(listOf(ice.copy(alpha = 0.45f), ice.copy(alpha = 0.06f), CryoGlassColors.Aurora.copy(alpha = 0.25f))),
            shape
        )
}

/** Escala de toque (0.96 pressionado). */
@Composable
fun rememberUltraPress(): Pair<MutableInteractionSource, Float> {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.96f else 1f, spring(dampingRatio = 0.55f, stiffness = 900f), label = "ultraPress")
    return source to scale
}

/** Bloco de ícone em degradê do tema (ou vermelho para ações perigosas). */
@Composable
fun UltraIconTile(
    @DrawableRes icon: Int,
    modifier: Modifier = Modifier,
    size: Dp = 40.dp,
    danger: Boolean = false,
    muted: Boolean = false
) {
    val shape = RoundedCornerShape(size * 0.3f)
    Box(
        modifier = modifier
            .size(size)
            .clip(shape)
            .then(
                when {
                    danger -> Modifier
                        .background(Brush.linearGradient(listOf(UltraRed.copy(alpha = 0.35f), UltraRed.copy(alpha = 0.12f))))
                        .border(1.dp, UltraRed.copy(alpha = 0.6f), shape)
                    muted -> Modifier
                        .background(CryoGlassColors.Ice.copy(alpha = 0.10f))
                        .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.4f), shape)
                    else -> Modifier.cryoBackground(cryoGradient())
                }
            ),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            modifier = Modifier.size(size * 0.5f),
            painter = painterResource(icon),
            contentDescription = null,
            tint = when {
                danger -> UltraRed
                muted -> CryoGlassColors.Ice
                else -> CryoGlassColors.Deep
            }
        )
    }
}

/** Cabeçalho de seção: ícone, rótulo monoespaçado, título e ações à direita. */
@Composable
fun UltraHeader(
    @DrawableRes icon: Int,
    kicker: String,
    title: String,
    modifier: Modifier = Modifier,
    trailing: @Composable RowScope.() -> Unit = {}
) {
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        UltraIconTile(icon = icon, size = 42.dp)
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = kicker.uppercase(),
                style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 2.sp, fontSize = 10.sp),
                color = CryoGlassColors.Ice,
                maxLines = 1
            )
            Text(
                text = title,
                style = MaterialTheme.typography.titleMedium.copy(
                    brush = Brush.horizontalGradient(listOf(Color.White, CryoGlassColors.Ice))
                ),
                fontWeight = FontWeight.Black,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            Box(
                modifier = Modifier
                    .padding(top = 3.dp)
                    .width(44.dp)
                    .height(2.dp)
                    .clip(CircleShape)
                    .background(Brush.horizontalGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora, Color.Transparent)))
            )
        }
        trailing()
    }
}

/** Cartão de ação grande: ícone, título, descrição e seta. */
@Composable
fun UltraActionCard(
    @DrawableRes icon: Int,
    title: String,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    danger: Boolean = false,
    enabled: Boolean = true,
    onClick: () -> Unit
) {
    val (source, scale) = rememberUltraPress()
    val accent = if (danger) UltraRed else CryoGlassColors.Ice
    Row(
        modifier = modifier
            .heightIn(min = 64.dp)
            .graphicsLayer { scaleX = scale; scaleY = scale }
            .alpha(if (enabled) 1f else 0.45f)
            .ultraInset(accent = accent)
            .clickable(interactionSource = source, indication = androidx.compose.material3.ripple(), enabled = enabled, role = Role.Button, onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        UltraIconTile(icon = icon, size = 40.dp, danger = danger)
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Black,
                color = if (danger) UltraRed else Color.White,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis
            )
            subtitle?.let {
                Text(
                    text = it,
                    style = MaterialTheme.typography.labelSmall,
                    color = CryoGlassColors.Frost.copy(alpha = 0.72f),
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
        Box(
            modifier = Modifier
                .size(26.dp)
                .clip(CircleShape)
                .background(accent.copy(alpha = 0.14f)),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                modifier = Modifier.size(16.dp),
                painter = painterResource(R.drawable.ic_arrow_right_rounded),
                contentDescription = null,
                tint = accent
            )
        }
    }
}

/** Botão de ícone squircle (preenchido com o degradê ou escuro com borda). */
@Composable
fun UltraIconButton(
    @DrawableRes icon: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    filled: Boolean = false,
    danger: Boolean = false,
    enabled: Boolean = true,
    size: Dp = 38.dp,
    contentDescription: String? = null,
    iconRotation: Float = 0f
) {
    val (source, scale) = rememberUltraPress()
    val shape = RoundedCornerShape(size * 0.32f)
    val tint = when {
        danger -> UltraRed
        filled -> CryoGlassColors.Deep
        else -> CryoGlassColors.Ice
    }
    Box(
        modifier = modifier
            .size(size)
            .graphicsLayer { scaleX = scale; scaleY = scale }
            .alpha(if (enabled) 1f else 0.4f)
            .clip(shape)
            .then(
                when {
                    filled -> Modifier.cryoBackground(cryoGradient())
                    danger -> Modifier.background(UltraRed.copy(alpha = 0.14f)).border(1.dp, UltraRed.copy(alpha = 0.55f), shape)
                    else -> Modifier
                        .background(Brush.linearGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.14f), CryoGlassColors.Deep.copy(alpha = 0.55f))))
                        .border(1.dp, Brush.linearGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.6f), CryoGlassColors.Ice.copy(alpha = 0.12f))), shape)
                }
            )
            .clickable(interactionSource = source, indication = androidx.compose.material3.ripple(), enabled = enabled, role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            modifier = Modifier
                .size(size * 0.48f)
                .graphicsLayer { rotationZ = iconRotation },
            painter = painterResource(icon),
            contentDescription = contentDescription,
            tint = tint
        )
    }
}

/** Etiqueta pequena (monoespaçada, com ponto). */
@Composable
fun UltraChip(
    text: String,
    modifier: Modifier = Modifier,
    accent: Color = CryoGlassColors.Ice,
    solid: Boolean = false
) {
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(50))
            .then(
                if (solid) Modifier.cryoBackground(cryoGradient())
                else Modifier
                    .background(accent.copy(alpha = 0.14f))
                    .border(1.dp, accent.copy(alpha = 0.6f), RoundedCornerShape(50))
            )
            .padding(horizontal = 9.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp)
    ) {
        Box(
            modifier = Modifier
                .size(5.dp)
                .clip(CircleShape)
                .background(if (solid) CryoGlassColors.Deep else accent)
        )
        Text(
            text = text.uppercase(),
            style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 0.5.sp, fontSize = 10.sp),
            fontWeight = FontWeight.Bold,
            color = if (solid) CryoGlassColors.Deep else accent,
            maxLines = 1
        )
    }
}

/** Número grande com rótulo (painéis de resumo). */
@Composable
fun UltraStat(
    value: String,
    label: String,
    @DrawableRes icon: Int,
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null
) {
    Column(
        modifier = modifier
            .ultraInset()
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalArrangement = Arrangement.spacedBy(2.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(
                modifier = Modifier.size(14.dp),
                painter = painterResource(icon),
                contentDescription = null,
                tint = CryoGlassColors.Ice
            )
            Text(
                text = label.uppercase(),
                style = MaterialTheme.typography.labelSmall.copy(fontFamily = FontFamily.Monospace, letterSpacing = 1.sp, fontSize = 9.sp),
                color = CryoGlassColors.Ice,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Text(
            text = value,
            style = MaterialTheme.typography.headlineSmall.copy(
                fontFamily = FontFamily.Monospace,
                brush = Brush.verticalGradient(listOf(Color.White, CryoGlassColors.Ice))
            ),
            fontWeight = FontWeight.Black,
            maxLines = 1
        )
    }
}

/**
 * Seletor segmentado com indicador deslizante (degradê do tema que anda até a opção
 * escolhida).
 */
@Composable
fun <T> UltraSegmented(
    options: List<T>,
    selected: T,
    label: @Composable (T) -> String,
    onSelect: (T) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    dotColor: (T) -> Color? = { null }
) {
    val index = options.indexOf(selected).coerceAtLeast(0)
    BoxWithConstraints(
        modifier = modifier
            .height(40.dp)
            .alpha(if (enabled) 1f else 0.5f)
            .clip(RoundedCornerShape(12.dp))
            .background(CryoGlassColors.Deep.copy(alpha = 0.75f))
            .border(1.dp, Brush.linearGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.5f), CryoGlassColors.Ice.copy(alpha = 0.1f))), RoundedCornerShape(12.dp))
            .padding(3.dp)
    ) {
        val segment = maxWidth / options.size.coerceAtLeast(1)
        val offset by animateDpAsState(segment * index, spring(dampingRatio = 0.75f, stiffness = 500f), label = "ultraSegment")
        Box(
            modifier = Modifier
                .offset(x = offset)
                .width(segment)
                .fillMaxHeight()
                .clip(RoundedCornerShape(9.dp))
                .cryoBackground(cryoGradient())
        )
        Row(modifier = Modifier.fillMaxWidth().fillMaxHeight()) {
            options.forEach { option ->
                val isSelected = option == selected
                Row(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .clip(RoundedCornerShape(9.dp))
                        .clickable(enabled = enabled && !isSelected) { onSelect(option) },
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.Center
                ) {
                    dotColor(option)?.let { dot ->
                        Box(
                            modifier = Modifier
                                .padding(end = 6.dp)
                                .size(6.dp)
                                .clip(CircleShape)
                                .background(if (isSelected) CryoGlassColors.Deep else dot)
                        )
                    }
                    Text(
                        text = label(option),
                        style = MaterialTheme.typography.labelMedium.copy(shadow = null),
                        fontWeight = if (isSelected) FontWeight.Black else FontWeight.SemiBold,
                        color = if (isSelected) CryoGlassColors.Deep else CryoGlassColors.Frost,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
        }
    }
}
