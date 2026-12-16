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

package com.russoviller.cryogenic.ui.components

import androidx.compose.foundation.layout.Box
import androidx.compose.ui.unit.isSpecified
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.clickable
import androidx.compose.foundation.border
import androidx.compose.foundation.background
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonColors
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ButtonElevation
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RichTooltip
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TooltipAnchorPosition
import androidx.compose.material3.TooltipBox
import androidx.compose.material3.TooltipDefaults
import androidx.compose.material3.TooltipScope
import androidx.compose.material3.rememberTooltipState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.russoviller.cryogenic.ui.screens.content.elements.DisabledAlpha
import kotlinx.coroutines.launch

@Composable
fun ScalingActionButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    shape: Shape = MaterialTheme.shapes.medium,
    colors: ButtonColors = ButtonDefaults.buttonColors(),
    elevation: ButtonElevation? = ButtonDefaults.buttonElevation(),
    border: BorderStroke? = null,
    contentPadding: PaddingValues = ButtonDefaults.ContentPadding,
    content: @Composable RowScope.() -> Unit
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isPressed by interactionSource.collectIsPressedAsState()
    val scale = animateFloatAsState(
        targetValue = if (isPressed) 0.95f else 1f,
        animationSpec = MaterialTheme.motionScheme.fastSpatialSpec(),
        label = "ButtonScale"
    )

    CryoButton(
        onClick = onClick,
        modifier = modifier.graphicsLayer {
            scaleX = scale.value
            scaleY = scale.value
        },
        enabled = enabled,
        shape = shape,
        colors = colors,
        elevation = elevation,
        border = border,
        contentPadding = contentPadding,
        interactionSource = interactionSource,
        content = content
    )
}

@Composable
fun MarqueeText(
    modifier: Modifier = Modifier,
    text: String,
    color: Color = Color.Unspecified,
    style: TextStyle = LocalTextStyle.current,
    textAlign: TextAlign? = null
) {
    val merged = LocalTextStyle.current.merge(style)
    val baseSize = if (merged.fontSize.isSp) merged.fontSize else 14.sp
    val minSize = baseSize * 0.72f
    var overflowing by remember(text) { mutableStateOf(false) }
    androidx.compose.foundation.layout.Box(
        modifier = modifier,
        contentAlignment = androidx.compose.ui.Alignment.CenterStart
    ) {
        Text(
            modifier = if (overflowing) Modifier.basicMarquee(Int.MAX_VALUE, initialDelayMillis = 1800) else Modifier,
            text = text,
            color = color,
            style = merged.copy(fontSize = if (overflowing) minSize else baseSize),
            maxLines = 1,
            softWrap = false,
            textAlign = textAlign,
            autoSize = if (overflowing) null else androidx.compose.foundation.text.TextAutoSize.StepBased(
                minFontSize = minSize,
                maxFontSize = baseSize,
                stepSize = 0.25.sp
            ),
            onTextLayout = { result ->
                if (!overflowing && result.hasVisualOverflow) overflowing = true
            }
        )
    }
}

@Composable
fun IconTextButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    shape: Shape = MaterialTheme.shapes.large,
    iconSize: Dp = 24.dp,
    painter: Painter,
    text: String,
    contentDescription: String? = text,
    style: TextStyle = MaterialTheme.typography.labelMedium,
    enabled: Boolean = true,
    onLongClick: () -> Unit = {},
) {
    BaseIconTextButton(
        onClick = onClick,
        modifier = modifier,
        shape = shape,
        icon = { modifier1 ->
            Icon(
                modifier = modifier1.size(iconSize),
                painter = painter,
                contentDescription = contentDescription
            )
        },
        text = text,
        style = style,
        enabled = enabled,
        onLongClick = onLongClick
    )
}

@Composable
fun IconTextButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    shape: Shape = MaterialTheme.shapes.large,
    iconSize: Dp = 24.dp,
    imageVector: ImageVector,
    text: String,
    contentDescription: String? = text,
    style: TextStyle = MaterialTheme.typography.labelMedium,
    enabled: Boolean = true,
    onLongClick: () -> Unit = {},
) {
    BaseIconTextButton(
        onClick = onClick,
        modifier = modifier,
        shape = shape,
        icon = { modifier1 ->
            Icon(
                modifier = modifier1.size(iconSize),
                imageVector = imageVector,
                contentDescription = contentDescription
            )
        },
        text = text,
        style = style,
        enabled = enabled,
        onLongClick = onLongClick
    )
}

@Composable
fun BaseIconTextButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    shape: Shape = MaterialTheme.shapes.large,
    icon: @Composable (Modifier) -> Unit,
    text: String,
    style: TextStyle = MaterialTheme.typography.labelMedium,
    enabled: Boolean = true,
    onLongClick: () -> Unit = {},
) {
    val ultra = LocalCryoUltra.current
    val pill = if (ultra) androidx.compose.foundation.shape.RoundedCornerShape(12.dp) else androidx.compose.foundation.shape.RoundedCornerShape(50)
    val fillFactor = cryoFillFactor().coerceAtMost(1f)
    Row(
        modifier = modifier
            .alpha(if (enabled) 1f else DisabledAlpha)
            .defaultMinSize(minHeight = 36.dp)
            .clip(pill)
            .background(
                if (ultra) androidx.compose.ui.graphics.Brush.linearGradient(
                    listOf(CryoGlassColors.Ice.copy(alpha = 0.16f), CryoGlassColors.Deep.copy(alpha = 0.7f))
                )
                else androidx.compose.ui.graphics.Brush.verticalGradient(
                    listOf(
                        CryoGlassColors.Ice.copy(alpha = 0.10f + 0.10f * fillFactor),
                        CryoGlassColors.Navy.copy(alpha = 0.30f + 0.35f * fillFactor)
                    )
                )
            )
            .border(1.dp, cryoBorderBrush(), pill)
            .combinedClickable(enabled = enabled, onClick = onClick, onLongClick = onLongClick)
            .padding(start = 4.dp, end = 12.dp, top = 3.dp, bottom = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Box(
            modifier = Modifier
                .size(28.dp)
                .clip(if (ultra) androidx.compose.foundation.shape.RoundedCornerShape(8.dp) else CircleShape)
                .cryoBackground(cryoGradient()),
            contentAlignment = Alignment.Center
        ) {
            CompositionLocalProvider(LocalContentColor provides CryoGlassColors.Deep) {
                icon(Modifier.size(16.dp))
            }
        }
        Text(
            text = text,
            style = style.copy(shadow = null),
            fontWeight = androidx.compose.ui.text.font.FontWeight.Bold,
            color = CryoGlassColors.Frost,
            maxLines = 1
        )
    }
}

@Composable
fun CryoIconButton(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    colors: androidx.compose.material3.IconButtonColors? = null,
    content: @Composable () -> Unit
) {
    val ultra = LocalCryoUltra.current
    val btnShape = if (ultra) androidx.compose.foundation.shape.RoundedCornerShape(12.dp) else CircleShape
    Box(
        modifier = modifier
            .padding(3.dp)
            .size(38.dp)
            .alpha(if (enabled) 1f else DisabledAlpha)
            .clip(btnShape)
            .background(
                androidx.compose.ui.graphics.Brush.linearGradient(
                    if (ultra) listOf(CryoGlassColors.Ice.copy(alpha = 0.18f), CryoGlassColors.Deep.copy(alpha = 0.7f))
                    else listOf(CryoGlassColors.Ice.copy(alpha = 0.16f), CryoGlassColors.Navy.copy(alpha = 0.45f))
                )
            )
            .border(1.dp, cryoBorderBrush(), btnShape)
            .clickable(enabled = enabled, role = Role.Button, onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        CompositionLocalProvider(LocalContentColor provides CryoGlassColors.Ice) {
            Box(modifier = Modifier.size(20.dp), contentAlignment = Alignment.Center) {
                content()
            }
        }
    }
}

@Composable
fun TouchableButton(
    modifier: Modifier = Modifier,
    onTouch: (isPressed: Boolean) -> Unit = {},
    text: String
) {
    Surface(
        shape = CircleShape,
        color = ButtonDefaults.buttonColors().containerColor,
        contentColor = ButtonDefaults.buttonColors().contentColor,
        modifier = modifier
            .semantics { role = Role.Button }
            .pointerInput(Unit) {
                awaitEachGesture {
                    val down = awaitFirstDown()
                    onTouch(true)

                    do {
                        val event = awaitPointerEvent()
                        val change = event.changes.firstOrNull { it.id == down.id }
                    } while (change != null && change.pressed)

                    onTouch(false)
                }
            }
    ) {
        val mergedStyle = LocalTextStyle.current.merge(MaterialTheme.typography.labelLarge)
        CompositionLocalProvider(
            LocalContentColor provides ButtonDefaults.buttonColors().contentColor,
            LocalTextStyle provides mergedStyle,
        ) {
            Row(
                Modifier.defaultMinSize(
                    minWidth = ButtonDefaults.MinWidth,
                    minHeight = ButtonDefaults.MinHeight
                )
                    .padding(ButtonDefaults.ContentPadding),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(text = text)
            }
        }
    }
}

@Composable
@OptIn(ExperimentalMaterial3Api::class)
fun TooltipIconButton(
    modifier: Modifier = Modifier,
    tooltipTitle: String,
    tooltipMessage: String,
    content: @Composable () -> Unit
) {
    TooltipIconButton(
        modifier = modifier,
        tooltip = {
            RichTooltip(
                modifier = Modifier.padding(all = 3.dp),
                title = { Text(text = tooltipTitle) },
                shadowElevation = 3.dp
            ) {
                Text(text = tooltipMessage)
            }
        },
        content = content
    )
}

@Composable
@OptIn(ExperimentalMaterial3Api::class)
fun TooltipIconButton(
    modifier: Modifier = Modifier,
    tooltip: @Composable (TooltipScope.() -> Unit),
    content: @Composable () -> Unit
) {
    val tooltipState = rememberTooltipState(isPersistent = true)
    val coroutineScope = rememberCoroutineScope()

    TooltipBox(
        modifier = modifier,
        positionProvider = TooltipDefaults.rememberTooltipPositionProvider(
            positioning = TooltipAnchorPosition.Below
        ),
        tooltip = tooltip,
        state = tooltipState,
        enableUserInput = false
    ) {
        IconButton(
            onClick = {
                coroutineScope.launch {
                    if (tooltipState.isVisible) {
                        tooltipState.dismiss()
                    } else {
                        tooltipState.show()
                    }
                }
            }
        ) {
            content()
        }
    }
}
