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

package com.russoviller.cryogenic.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import androidx.compose.foundation.layout.offset
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Dois cartões lado a lado que trocam de lugar. Segurar um deles (0,35 s) o levanta; ao arrastar,
 * o outro cartão desliza para o lado oposto acompanhando o dedo (sem saltos); ao soltar, os dois
 * terminam o caminho suavemente — trocando de lugar se o arraste passou da metade do caminho, ou
 * voltando se não passou. A ordem escolhida é salva por quem usa ([swapped] / [onSwap]).
 *
 * @param weightFirst peso do cartão [first] (a largura acompanha o cartão quando ele troca de lado)
 */
@Composable
fun SwappablePair(
    modifier: Modifier = Modifier,
    swapped: Boolean,
    onSwap: (Boolean) -> Unit,
    weightFirst: Float = 1f,
    weightSecond: Float = 1f,
    gap: Dp = 14.dp,
    first: @Composable (Modifier) -> Unit,
    second: @Composable (Modifier) -> Unit
) {
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current
    val density = LocalDensity.current
    val currentSwapped by rememberUpdatedState(swapped)
    val currentOnSwap by rememberUpdatedState(onSwap)

    BoxWithConstraints(modifier = modifier) {
        val total = constraints.maxWidth.toFloat()
        val gapPx = with(density) { gap.toPx() }
        val usable = (total - gapPx).coerceAtLeast(0f)
        val sum = (weightFirst + weightSecond).coerceAtLeast(0.001f)
        val widths = floatArrayOf(usable * weightFirst / sum, usable * weightSecond / sum)

        //posição de cada cartão para uma ordem: o que vem primeiro começa em 0
        fun slotX(card: Int, order: Boolean): Float {
            val firstCard = if (order) 1 else 0
            return if (card == firstCard) 0f else widths[firstCard] + gapPx
        }

        //cartão segurado (-1 = nenhum) e se há movimento em andamento (arraste ou assentando)
        var held by remember { mutableStateOf(-1) }
        var moving by remember { mutableStateOf(false) }
        val pos = remember { arrayOf(Animatable(slotX(0, swapped)), Animatable(slotX(1, swapped))) }

        //fora do arraste, cada cartão fica no seu lugar (ex.: tela mudou de largura)
        LaunchedEffect(swapped, total) {
            if (!moving) {
                pos[0].snapTo(slotX(0, swapped))
                pos[1].snapTo(slotX(1, swapped))
            }
        }

        val lift0 by animateFloatAsState(if (held == 0) 1f else 0f, tween(220, easing = FastOutSlowInEasing), label = "lift0")
        val lift1 by animateFloatAsState(if (held == 1) 1f else 0f, tween(220, easing = FastOutSlowInEasing), label = "lift1")
        val settle = tween<Float>(300, easing = FastOutSlowInEasing)

        for (card in 0..1) {
            val lift = if (card == 0) lift0 else lift1
            Box(
                modifier = Modifier
                    .zIndex(if (held == card) 5f else if (moving) 1f else 0f)
                    //nunca sai da área dos dois cartões
                    .offset { IntOffset(pos[card].value.coerceIn(0f, (total - widths[card]).coerceAtLeast(0f)).roundToInt(), 0) }
                    .width(with(density) { widths[card].toDp() })
                    .fillMaxHeight()
                    .graphicsLayer {
                        //levantar: cresce um pouco, sobe e ganha sombra
                        val sc = 1f + 0.02f * lift
                        translationY = -4.dp.toPx() * lift
                        scaleX = sc
                        scaleY = sc
                        shadowElevation = 18.dp.toPx() * lift
                        shape = androidx.compose.foundation.shape.RoundedCornerShape(28.dp)
                        clip = false
                    }
                    .pointerInput(card, total) {
                        val slop = viewConfiguration.touchSlop
                        awaitEachGesture {
                            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                            if (moving) return@awaitEachGesture
                            //segurar parado: assim rolagens e toques nos botões continuam normais
                            var cancelled = false
                            withTimeoutOrNull(350L) {
                                while (!cancelled) {
                                    val ev = awaitPointerEvent(PointerEventPass.Initial)
                                    val ch = ev.changes.firstOrNull { it.id == down.id }
                                    if (ch == null || !ch.pressed || (ch.position - down.position).getDistance() > slop) {
                                        cancelled = true
                                    }
                                }
                            }
                            if (cancelled) return@awaitEachGesture
                            val other = 1 - card
                            val order = currentSwapped
                            val from = slotX(card, order)
                            val to = slotX(card, !order)
                            val otherFrom = slotX(other, order)
                            val otherTo = slotX(other, !order)
                            held = card
                            moving = true
                            haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                            var x = from
                            var progress = 0f
                            var passedHalf = false
                            while (true) {
                                val ev = awaitPointerEvent(PointerEventPass.Initial)
                                val ch = ev.changes.firstOrNull { it.id == down.id } ?: break
                                if (!ch.pressed) {
                                    ch.consume()
                                    break
                                }
                                x = (x + ch.positionChange().x).coerceIn(0f, (total - widths[card]).coerceAtLeast(0f))
                                ev.changes.forEach { it.consume() }
                                //quanto do caminho até o outro lado já foi feito (0..1)
                                progress = if (to == from) 0f else ((x - from) / (to - from)).coerceIn(0f, 1f)
                                //o outro cartão anda junto, na direção oposta, sem saltos
                                val eased = progress * progress * (3f - 2f * progress)
                                val ox = otherFrom + (otherTo - otherFrom) * eased
                                scope.launch {
                                    pos[card].snapTo(x)
                                    pos[other].snapTo(ox)
                                }
                                if ((progress > 0.5f) != passedHalf) {
                                    passedHalf = progress > 0.5f
                                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                }
                            }
                            val swap = progress > 0.5f
                            held = -1
                            scope.launch {
                                //os dois terminam o caminho juntos e suaves
                                val a = launch { pos[card].animateTo(if (swap) to else from, settle) }
                                val b = launch { pos[other].animateTo(if (swap) otherTo else otherFrom, settle) }
                                a.join()
                                b.join()
                                if (swap) currentOnSwap(!order)
                                moving = false
                            }
                        }
                    }
            ) {
                if (card == 0) first(Modifier.fillMaxSize()) else second(Modifier.fillMaxSize())
            }
        }
    }
}
