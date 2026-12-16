/*
 * Cryogenic Launcher (unofficial modified version of Zalith Launcher 2)
 * Copyright (C) 2025-2026 MovTery <movtery228@qq.com> and contributors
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

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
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
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.account.Account
import com.russoviller.cryogenic.game.account.getAccountTypeName
import com.russoviller.cryogenic.game.account.isAuthServerAccount
import com.russoviller.cryogenic.game.account.isLocalAccount
import com.russoviller.cryogenic.game.account.isMicrosoftAccount
import com.russoviller.petlib.ArmModel
import com.russoviller.cryogenic.game.account.wardrobe.SkinModelType
import com.russoviller.cryogenic.ui.components.CryoDanger
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.cryoBackground
import com.russoviller.cryogenic.ui.components.cryoGlass
import com.russoviller.cryogenic.ui.components.cryoGlow
import com.russoviller.cryogenic.ui.components.cryoGradient

/*
 * Tela de Contas (redesign "Cryo Pass"):
 *  - à esquerda, o passe da conta atual: nome, tipo, personagem no palco, UUID e modelo, e as ações;
 *  - à direita, o deck de contas em cartões (grade), com a conta em uso destacada.
 * Todos os painéis são de vidro (seguem a opacidade da interface e o Liquid Glass), então o
 * plano de fundo continua aparecendo.
 */

private val PassShape = RoundedCornerShape(28.dp)
private val CardShape = RoundedCornerShape(24.dp)
private val InUse = Color(0xFF7CF5A8)

private enum class AccountKind { MICROSOFT, LOCAL, SERVER }

private fun Account.kind(): AccountKind = when {
    isMicrosoftAccount() -> AccountKind.MICROSOFT
    isLocalAccount() -> AccountKind.LOCAL
    isAuthServerAccount() -> AccountKind.SERVER
    else -> AccountKind.LOCAL
}

private fun AccountKind.accent(): Color = when (this) {
    AccountKind.MICROSOFT -> Color(0xFF7FD4FF)
    AccountKind.LOCAL -> Color(0xFFFFC46B)
    AccountKind.SERVER -> Color(0xFFC79BFF)
}

@Composable
private fun AccountKind.label(): String = stringResource(
    when (this) {
        AccountKind.MICROSOFT -> R.string.cryo_account_kind_ms
        AccountKind.LOCAL -> R.string.cryo_account_kind_local
        AccountKind.SERVER -> R.string.cryo_account_kind_server
    }
)

// ===================================================================== passe (painel lateral)

@Composable
fun CryoPassPanel(
    modifier: Modifier = Modifier,
    account: Account?,
    skin: ByteArray?,
    cape: ByteArray?,
    arm: ArmModel?,
    dragging: Boolean,
    wardrobeAllowed: Boolean,
    onAddAccount: () -> Unit,
    onWardrobe: () -> Unit
) {
    val kind = account?.kind()
    val accent = kind?.accent() ?: CryoGlassColors.Ice
    Column(
        modifier = modifier
            .cryoGlass(shape = PassShape, cornerRadius = 28.dp, selected = dragging)
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        //cabeçalho: selo do passe + tipo da conta
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .clip(CircleShape)
                    .cryoBackground(cryoGradient())
                    .padding(horizontal = 10.dp, vertical = 3.dp)
            ) {
                Text(
                    text = stringResource(R.string.cryo_account_pass),
                    style = MaterialTheme.typography.labelSmall.copy(letterSpacing = 2.sp, fontFamily = FontFamily.Monospace, shadow = null),
                    fontWeight = FontWeight.Black,
                    color = CryoGlassColors.Deep,
                    maxLines = 1
                )
            }
            Spacer(Modifier.weight(1f))
            if (kind != null) KindChip(kind)
        }
        Text(
            text = account?.username ?: stringResource(R.string.account_no_account),
            style = MaterialTheme.typography.headlineSmall.copy(brush = Brush.horizontalGradient(listOf(Color.White, CryoGlassColors.Ice))),
            fontWeight = FontWeight.Black,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
        //palco do personagem, solto dentro do passe
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .clip(RoundedCornerShape(22.dp))
                .background(
                    Brush.verticalGradient(
                        listOf(Color.Transparent, accent.copy(alpha = 0.10f), CryoGlassColors.Deep.copy(alpha = 0.35f))
                    )
                )
        ) {
            OperatorSkinStage(
                modifier = Modifier.fillMaxSize(),
                skin = skin,
                cape = cape,
                arm = arm,
                dragging = dragging,
                framed = false
            )
        }
        if (account != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                PassInfo(
                    modifier = Modifier.weight(1f),
                    label = "UUID",
                    value = account.profileId.replace("-", "").take(8).uppercase()
                )
                PassInfo(
                    modifier = Modifier.weight(1f),
                    label = stringResource(R.string.cryo_account_model),
                    value = when (account.skinModelType) {
                        SkinModelType.ALEX -> "Slim"
                        SkinModelType.STEVE -> "Wide"
                        SkinModelType.NONE -> "—"
                    }
                )
            }
        }
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Row(
                modifier = Modifier
                    .weight(1f)
                    .height(46.dp)
                    .clip(CircleShape)
                    .cryoBackground(cryoGradient())
                    .border(1.dp, Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.7f), Color.Transparent)), CircleShape)
                    .clickable(onClick = onAddAccount)
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center
            ) {
                Icon(painterResource(R.drawable.ic_add), null, Modifier.size(18.dp), tint = CryoGlassColors.Deep)
                Spacer(Modifier.width(6.dp))
                Text(
                    text = stringResource(R.string.account_add_new_account),
                    style = MaterialTheme.typography.labelLarge.copy(shadow = null),
                    fontWeight = FontWeight.Black,
                    color = CryoGlassColors.Deep,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            if (wardrobeAllowed) {
                Box(
                    modifier = Modifier
                        .size(46.dp)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.08f))
                        .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.7f), CircleShape)
                        .clickable(onClick = onWardrobe),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        painterResource(R.drawable.ic_checkroom),
                        contentDescription = stringResource(R.string.account_wardrobe),
                        modifier = Modifier.size(20.dp),
                        tint = CryoGlassColors.Ice
                    )
                }
            }
        }
    }
}

@Composable
private fun PassInfo(modifier: Modifier, label: String, value: String) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .background(Color.White.copy(alpha = 0.06f))
            .border(1.dp, Color.White.copy(alpha = 0.10f), RoundedCornerShape(16.dp))
            .padding(horizontal = 10.dp, vertical = 6.dp)
    ) {
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(fontSize = 9.sp, letterSpacing = 1.5.sp, shadow = null),
            color = CryoGlassColors.Ice.copy(alpha = 0.85f),
            maxLines = 1
        )
        Text(
            text = value,
            style = MaterialTheme.typography.labelLarge.copy(fontFamily = FontFamily.Monospace),
            fontWeight = FontWeight.Black,
            color = Color.White,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
private fun KindChip(kind: AccountKind) {
    val accent = kind.accent()
    Row(
        modifier = Modifier
            .clip(CircleShape)
            .background(accent.copy(alpha = 0.16f))
            .border(1.dp, accent.copy(alpha = 0.75f), CircleShape)
            .padding(horizontal = 9.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Box(Modifier.size(6.dp).clip(CircleShape).background(accent))
        Spacer(Modifier.width(5.dp))
        Text(
            text = kind.label(),
            style = MaterialTheme.typography.labelSmall.copy(shadow = null),
            fontWeight = FontWeight.Bold,
            color = Color.White,
            maxLines = 1
        )
    }
}

// ===================================================================== deck de contas

@Composable
fun AccountDeck(
    modifier: Modifier = Modifier,
    accounts: List<Account>,
    currentAccount: Account?,
    onAddAccount: () -> Unit,
    onSelect: (Account) -> Unit,
    onWardrobe: (Account) -> Unit,
    wardrobeAllowed: (Account) -> Boolean,
    onRefresh: (Account) -> Unit,
    onCopyUUID: (Account) -> Unit,
    onDelete: (Account) -> Unit
) {
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        DeckHeader(accounts = accounts, onAddAccount = onAddAccount)
        if (accounts.isEmpty()) {
            Box(modifier = Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                Column(
                    modifier = Modifier
                        .cryoGlass(shape = CardShape, cornerRadius = 24.dp)
                        .padding(horizontal = 28.dp, vertical = 20.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    Icon(painterResource(R.drawable.ic_person_outlined), null, Modifier.size(34.dp), tint = CryoGlassColors.Ice)
                    Text(
                        text = stringResource(R.string.account_no_account),
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                        color = Color.White
                    )
                }
            }
            return@Column
        }
        val gridState = rememberLazyGridState()
        LazyVerticalGrid(
            modifier = Modifier.weight(1f).fillMaxWidth(),
            state = gridState,
            columns = GridCells.Adaptive(300.dp),
            contentPadding = PaddingValues(start = 2.dp, end = 2.dp, top = 2.dp, bottom = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            items(accounts, key = { it.uniqueUUID }) { account ->
                AccountCard(
                    account = account,
                    selected = currentAccount?.uniqueUUID == account.uniqueUUID,
                    wardrobeAllowed = wardrobeAllowed(account),
                    onSelect = { onSelect(account) },
                    onWardrobe = { onWardrobe(account) },
                    onRefresh = { onRefresh(account) },
                    onCopyUUID = { onCopyUUID(account) },
                    onDelete = { onDelete(account) }
                )
            }
        }
    }
}

@Composable
private fun DeckHeader(accounts: List<Account>, onAddAccount: () -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .cryoGlass(shape = CircleShape, glow = false, cornerRadius = 30.dp)
            .padding(start = 18.dp, end = 6.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = stringResource(R.string.cryo_account_title),
                style = MaterialTheme.typography.titleLarge.copy(brush = Brush.horizontalGradient(listOf(Color.White, CryoGlassColors.Ice))),
                fontWeight = FontWeight.Black,
                maxLines = 1
            )
            Text(
                text = stringResource(R.string.cryo_account_connected, accounts.size),
                style = MaterialTheme.typography.labelSmall,
                color = Color.White.copy(alpha = 0.7f),
                maxLines = 1
            )
        }
        //quantas contas de cada tipo
        val counts = remember(accounts) { accounts.groupingBy { it.kind() }.eachCount() }
        AccountKind.entries.forEach { kind ->
            val n = counts[kind] ?: 0
            if (n > 0) {
                val accent = kind.accent()
                Row(
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(accent.copy(alpha = 0.14f))
                        .border(1.dp, accent.copy(alpha = 0.6f), CircleShape)
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = "$n",
                        style = MaterialTheme.typography.labelLarge.copy(fontFamily = FontFamily.Monospace, shadow = null),
                        fontWeight = FontWeight.Black,
                        color = accent
                    )
                    Spacer(Modifier.width(5.dp))
                    Text(
                        text = kind.label(),
                        style = MaterialTheme.typography.labelSmall.copy(shadow = null),
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        maxLines = 1
                    )
                }
            }
        }
        Box(
            modifier = Modifier
                .size(42.dp)
                .clip(CircleShape)
                .cryoBackground(cryoGradient())
                .clickable(onClick = onAddAccount),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                painterResource(R.drawable.ic_add),
                contentDescription = stringResource(R.string.account_add_new_account),
                modifier = Modifier.size(20.dp),
                tint = CryoGlassColors.Deep
            )
        }
    }
}

@Composable
private fun AccountCard(
    account: Account,
    selected: Boolean,
    wardrobeAllowed: Boolean,
    onSelect: () -> Unit,
    onWardrobe: () -> Unit,
    onRefresh: () -> Unit,
    onCopyUUID: () -> Unit,
    onDelete: () -> Unit
) {
    val kind = account.kind()
    val accent = kind.accent()
    val glow by animateFloatAsState(if (selected) 1f else 0f, tween(260), label = "glow")
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .then(if (selected) Modifier.cryoGlow(24.dp, selected = true, strength = 0.8f) else Modifier)
            .cryoGlass(shape = CardShape, glow = false, cornerRadius = 24.dp, selected = selected)
            .clip(CardShape)
            .clickable(enabled = !selected, onClick = onSelect)
            .drawBehind {
                //faixa de luz do tipo da conta no topo do cartão
                drawRect(
                    Brush.verticalGradient(listOf(accent.copy(alpha = 0.18f + 0.12f * glow), Color.Transparent), startY = 0f, endY = size.height * 0.6f)
                )
            }
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(58.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .then(
                        if (selected) Modifier.cryoBackground(cryoGradient())
                        else Modifier.background(Brush.linearGradient(listOf(accent.copy(alpha = 0.6f), CryoGlassColors.Navy.copy(alpha = 0.6f))))
                    )
                    .padding(2.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(CryoGlassColors.Deep),
                contentAlignment = Alignment.Center
            ) {
                PlayerFace(account = account, avatarSize = 46.dp)
            }
            Spacer(Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    text = account.username,
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Black,
                    color = Color.White,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
                Text(
                    text = getAccountTypeName(account),
                    style = MaterialTheme.typography.labelSmall,
                    color = accent,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
            Spacer(Modifier.width(8.dp))
            UseBadge(selected = selected, onClick = onSelect)
        }
        //linha fina separando as ações
        Box(
            Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(Brush.horizontalGradient(listOf(Color.Transparent, Color.White.copy(alpha = 0.18f), Color.Transparent)))
        )
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            if (wardrobeAllowed) {
                CardAction(R.drawable.ic_checkroom, stringResource(R.string.account_wardrobe), onClick = onWardrobe)
            }
            CardAction(
                R.drawable.ic_refresh,
                stringResource(R.string.generic_refresh),
                enabled = kind != AccountKind.LOCAL,
                onClick = onRefresh
            )
            CardAction(R.drawable.ic_copy_all_outlined, stringResource(R.string.account_local_uuid_copy), onClick = onCopyUUID)
            Spacer(Modifier.weight(1f))
            CardAction(R.drawable.ic_delete_outlined, stringResource(R.string.generic_delete), danger = true, onClick = onDelete)
        }
    }
}

@Composable
private fun UseBadge(selected: Boolean, onClick: () -> Unit) {
    val shape = CircleShape
    Row(
        modifier = Modifier
            .clip(shape)
            .then(
                if (selected) Modifier
                    .background(Brush.horizontalGradient(listOf(InUse, InUse.copy(alpha = 0.7f))))
                else Modifier
                    .background(Color.White.copy(alpha = 0.06f))
                    .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.7f), shape)
                    .clickable(onClick = onClick)
            )
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (selected) {
            Box(Modifier.size(6.dp).clip(CircleShape).background(CryoGlassColors.Deep))
            Spacer(Modifier.width(5.dp))
        }
        Text(
            text = stringResource(if (selected) R.string.cryo_account_in_use else R.string.cryo_account_use),
            style = MaterialTheme.typography.labelMedium.copy(shadow = null),
            fontWeight = FontWeight.Black,
            color = if (selected) CryoGlassColors.Deep else Color.White,
            maxLines = 1
        )
    }
}

@Composable
private fun CardAction(
    iconRes: Int,
    description: String,
    enabled: Boolean = true,
    danger: Boolean = false,
    size: Dp = 36.dp,
    onClick: () -> Unit
) {
    val tint = if (danger) CryoDanger else CryoGlassColors.Ice
    Box(
        modifier = Modifier
            .size(size)
            .alpha(if (enabled) 1f else 0.35f)
            .clip(CircleShape)
            .background(tint.copy(alpha = 0.12f))
            .border(1.dp, tint.copy(alpha = 0.5f), CircleShape)
            .clickable(enabled = enabled, onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            modifier = Modifier.size(18.dp),
            painter = painterResource(iconRes),
            contentDescription = description,
            tint = tint
        )
    }
}
