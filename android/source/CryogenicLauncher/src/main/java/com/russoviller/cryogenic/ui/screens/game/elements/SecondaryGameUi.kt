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

package com.russoviller.cryogenic.ui.screens.game.elements

import android.graphics.SurfaceTexture
import android.view.Surface
import android.view.TextureView
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.renderer.Renderers
import com.russoviller.cryogenic.game.secondary.SecondaryGame
import com.russoviller.cryogenic.game.secondary.SecondaryAccounts
import com.russoviller.cryogenic.game.account.Account
import com.russoviller.cryogenic.game.account.isLocalAccount
import com.russoviller.cryogenic.game.account.isMicrosoftAccount
import com.russoviller.cryogenic.game.account.microsoftLoginDetached
import com.russoviller.cryogenic.game.account.refreshMicrosoftDetached
import kotlinx.coroutines.launch
import com.russoviller.cryogenic.game.version.installed.Version
import com.russoviller.cryogenic.game.version.installed.VersionsManager
import com.russoviller.cryogenic.setting.AllSettings
import com.russoviller.cryogenic.ui.components.CryoDanger
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.lazyScrollWithBar
import com.russoviller.cryogenic.ui.screens.content.elements.VersionIconImage
import com.russoviller.cryogenic.utils.platform.getTotalMemory
import kotlin.math.roundToInt

private val PanelShape = RoundedCornerShape(18.dp)
private val WindowShape = RoundedCornerShape(16.dp)

/** Memória total do aparelho (lida uma vez por processo). */
@Composable
private fun rememberDeviceRam(): Long {
    val context = LocalContext.current
    return remember { runCatching { getTotalMemory(context) }.getOrDefault(0L) }
}

/** O botão "Versão Secundária" só existe em aparelhos de 12 GB de RAM ou mais. */
@Composable
fun rememberSecondaryGameSupported(): Boolean {
    val total = rememberDeviceRam()
    return remember(total) { SecondaryGame.isSupported(total) }
}

// ===================================================================== painel do menu CRYO-MODE

@Composable
fun SecondaryVersionPanel(
    mainVersion: Version?,
    closeScreen: () -> Unit,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val total = rememberDeviceRam()
    val maxRam = remember(total) { SecondaryGame.maxRamMb(total) }
    val versions by VersionsManager.versions.collectAsState()
    LaunchedEffect(Unit) {
        if (VersionsManager.versions.value.isEmpty()) VersionsManager.refresh("SecondaryVersionPanel")
    }
    val mainName = mainVersion?.getVersionName()
    val candidates = remember(versions, mainName) {
        versions.filter { it.getVersionName() != mainName && runCatching { it.isValid() }.getOrDefault(false) }
    }
    val sdlFlags = remember(candidates) { candidates.associate { it.getVersionName() to SecondaryGame.usesSdlWindow(it) } }
    var selected by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(candidates) {
        if (selected == null || candidates.none { it.getVersionName() == selected }) {
            val saved = AllSettings.cryoSecondaryVersion.getValue()
            selected = candidates.firstOrNull { it.getVersionName() == saved && sdlFlags[saved] != true }?.getVersionName()
                ?: candidates.firstOrNull { sdlFlags[it.getVersionName()] != true }?.getVersionName()
        }
    }
    var ram by remember { mutableIntStateOf(SecondaryGame.clampRam(AllSettings.cryoSecondaryRam.getValue(), total)) }
    val renderer = remember { runCatching { Renderers.getCurrentRenderer() }.getOrNull() }
    var accountId by remember { mutableStateOf(AllSettings.cryoSecondaryAccount.getValue()) }
    var accountsVersion by remember { mutableIntStateOf(0) }
    var starting by remember { mutableStateOf(false) }
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    val phase = SecondaryGame.phase
    val listState = rememberLazyListState()

    LazyColumn(
        modifier = modifier.fillMaxSize().lazyScrollWithBar(listState),
        state = listState,
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        item {
            SecondaryCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(Brush.linearGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora))),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(painterResource(R.drawable.ic_cryo_pip), null, Modifier.size(20.dp), tint = CryoGlassColors.Deep)
                    }
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text(
                            stringResource(R.string.cryo_secondary_title),
                            style = MaterialTheme.typography.titleMedium,
                            fontWeight = FontWeight.Black,
                            color = Color.White
                        )
                        Text(
                            stringResource(R.string.cryo_secondary_desc),
                            style = MaterialTheme.typography.bodySmall,
                            color = Color.White.copy(alpha = 0.72f)
                        )
                    }
                }
            }
        }

        SecondaryGame.lastExitCode?.let { code ->
            item {
                SecondaryCard(accent = CryoDanger) {
                    Text(
                        stringResource(R.string.cryo_secondary_exited, code),
                        style = MaterialTheme.typography.bodySmall,
                        color = Color.White
                    )
                }
            }
        }

        if (phase != SecondaryGame.Phase.IDLE) {
            item {
                SecondaryCard(accent = CryoGlassColors.Ice) {
                    Text(
                        SecondaryGame.versionName.orEmpty(),
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        stringResource(
                            if (phase == SecondaryGame.Phase.STARTING) R.string.cryo_secondary_starting
                            else R.string.cryo_secondary_running
                        ),
                        style = MaterialTheme.typography.bodySmall,
                        color = CryoGlassColors.Ice
                    )
                    Text(
                        stringResource(
                            if (SecondaryGame.hudOnSecondary) R.string.cryo_secondary_hud_secondary
                            else R.string.cryo_secondary_hud_main
                        ),
                        style = MaterialTheme.typography.bodySmall,
                        color = Color.White.copy(alpha = 0.75f)
                    )
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        SecondaryButton(
                            modifier = Modifier.weight(1f),
                            text = stringResource(R.string.cryo_secondary_toggle_hud),
                            icon = R.drawable.ic_cryo_swap,
                            filled = true,
                            onClick = {
                                SecondaryGame.toggleHud()
                                closeScreen()
                            }
                        )
                        SecondaryButton(
                            modifier = Modifier.weight(1f),
                            text = stringResource(R.string.cryo_secondary_stop),
                            icon = R.drawable.ic_close,
                            danger = true,
                            onClick = { SecondaryGame.stop() }
                        )
                    }
                    Spacer(Modifier.height(8.dp))
                    Text(
                        stringResource(R.string.cryo_secondary_tip),
                        style = MaterialTheme.typography.labelSmall,
                        color = Color.White.copy(alpha = 0.6f)
                    )
                }
            }
            return@LazyColumn
        }

        item {
            SecondaryCard {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        stringResource(R.string.cryo_secondary_ram),
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        modifier = Modifier.weight(1f)
                    )
                    Text(
                        "$ram MB",
                        style = MaterialTheme.typography.titleSmall,
                        fontWeight = FontWeight.Black,
                        color = CryoGlassColors.Ice
                    )
                }
                Slider(
                    value = ram.toFloat(),
                    onValueChange = { ram = it.roundToInt() },
                    onValueChangeFinished = { AllSettings.cryoSecondaryRam.save(ram) },
                    valueRange = SecondaryGame.RAM_MIN.toFloat()..maxRam.coerceAtLeast(SecondaryGame.RAM_MIN + 1).toFloat(),
                    colors = SliderDefaults.colors(
                        thumbColor = CryoGlassColors.Ice,
                        activeTrackColor = CryoGlassColors.Ice,
                        inactiveTrackColor = Color.White.copy(alpha = 0.18f)
                    )
                )
                Row {
                    Text("${SecondaryGame.RAM_MIN} MB", style = MaterialTheme.typography.labelSmall, color = Color.White.copy(alpha = 0.6f))
                    Spacer(Modifier.weight(1f))
                    Text(
                        "${SecondaryGame.RAM_DEFAULT} MB",
                        style = MaterialTheme.typography.labelSmall,
                        color = CryoGlassColors.Ice,
                        modifier = Modifier
                            .clip(CircleShape)
                            .clickable {
                                ram = SecondaryGame.clampRam(SecondaryGame.RAM_DEFAULT, total)
                                AllSettings.cryoSecondaryRam.save(ram)
                            }
                            .padding(horizontal = 8.dp)
                    )
                    Spacer(Modifier.weight(1f))
                    Text("$maxRam MB", style = MaterialTheme.typography.labelSmall, color = Color.White.copy(alpha = 0.6f))
                }
                Spacer(Modifier.height(6.dp))
                Text(
                    stringResource(R.string.cryo_secondary_renderer, renderer?.getRendererName() ?: "--"),
                    style = MaterialTheme.typography.bodySmall,
                    color = Color.White.copy(alpha = 0.75f)
                )
            }
        }

        item {
            SecondaryAccountCard(
                main = SecondaryGame.mainAccount,
                selectedId = accountId,
                onSelected = { accountId = it.uniqueUUID },
                refreshKey = accountsVersion,
                onChanged = { accountsVersion++ }
            )
        }

        item {
            Text(
                stringResource(R.string.cryo_secondary_versions),
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.Bold,
                color = CryoGlassColors.Ice,
                modifier = Modifier.padding(start = 6.dp, top = 4.dp)
            )
        }

        if (candidates.isEmpty()) {
            item {
                SecondaryCard {
                    Text(
                        stringResource(R.string.cryo_secondary_empty),
                        style = MaterialTheme.typography.bodySmall,
                        color = Color.White.copy(alpha = 0.75f)
                    )
                }
            }
        }

        items(candidates, key = { it.getVersionName() }) { version ->
            val name = version.getVersionName()
            val sdl = sdlFlags[name] == true
            SecondaryVersionRow(
                version = version,
                selected = selected == name,
                enabled = !sdl,
                note = if (sdl) stringResource(R.string.cryo_secondary_sdl) else null,
                onClick = { selected = name }
            )
        }

        item {
            val target = candidates.firstOrNull { it.getVersionName() == selected }
            //nunca a conta do jogo principal: só a conta escolhida para a tela secundária
            val account = remember(accountId, accountsVersion) {
                SecondaryAccounts.selected(SecondaryGame.mainAccount)
            }
            if (account == null) {
                Text(
                    stringResource(R.string.cryo_secondary_account_none),
                    style = MaterialTheme.typography.labelSmall,
                    color = CryoDanger,
                    modifier = Modifier.padding(start = 6.dp)
                )
            }
            SecondaryButton(
                modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                text = stringResource(if (starting) R.string.cryo_secondary_account_logging else R.string.cryo_secondary_start),
                icon = R.drawable.ic_play_arrow_filled,
                filled = true,
                enabled = target != null && account != null && renderer != null && !starting,
                onClick = {
                    if (target != null && account != null && renderer != null) {
                        AllSettings.cryoSecondaryVersion.save(target.getVersionName())
                        AllSettings.cryoSecondaryRam.save(ram)
                        val launch = {
                            SecondaryGame.start(context, target, account, ram, renderer.getUniqueIdentifier())
                            closeScreen()
                        }
                        val expired = account.isMicrosoftAccount() &&
                            System.currentTimeMillis() > account.expiresAt - 5 * 60 * 1000
                        if (!expired) {
                            launch()
                        } else {
                            //token vencido: renova antes (sem isso o servidor recusa a entrada)
                            starting = true
                            scope.launch {
                                val ok = runCatching { account.refreshMicrosoftDetached() }
                                    .onSuccess { SecondaryAccounts.update(account) }
                                    .onFailure { t ->
                                        com.russoviller.cryogenic.utils.CryoToast.makeText(
                                            context,
                                            context.getString(R.string.cryo_secondary_account_login_failed, t.message ?: t.javaClass.simpleName),
                                            android.widget.Toast.LENGTH_LONG
                                        ).show()
                                    }.isSuccess
                                starting = false
                                if (ok) launch()
                            }
                        }
                    }
                }
            )
        }
    }
}

@Composable
private fun SecondaryCard(accent: Color? = null, content: @Composable () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(PanelShape)
            .background(Brush.verticalGradient(listOf(Color.White.copy(alpha = 0.10f), Color.Black.copy(alpha = 0.30f))))
            .border(1.dp, (accent ?: Color.White).copy(alpha = if (accent != null) 0.7f else 0.16f), PanelShape)
            .padding(12.dp)
    ) {
        content()
    }
}

@Composable
private fun SecondaryVersionRow(
    version: Version,
    selected: Boolean,
    enabled: Boolean,
    note: String?,
    onClick: () -> Unit
) {
    val shape = RoundedCornerShape(16.dp)
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(shape)
            .background(
                if (selected) Brush.horizontalGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.30f), CryoGlassColors.Aurora.copy(alpha = 0.12f)))
                else Brush.horizontalGradient(listOf(Color.White.copy(alpha = 0.06f), Color.White.copy(alpha = 0.03f)))
            )
            .border(1.dp, if (selected) CryoGlassColors.Ice else Color.White.copy(alpha = 0.12f), shape)
            .clickable(enabled = enabled, onClick = onClick)
            .graphicsLayer { alpha = if (enabled) 1f else 0.45f }
            .padding(horizontal = 10.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        VersionIconImage(version = version, modifier = Modifier.size(34.dp).clip(RoundedCornerShape(10.dp)))
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(
                version.getVersionName(),
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.Bold,
                color = Color.White,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
            val info = version.getVersionInfo()
            val sub = note ?: listOfNotNull(info?.minecraftVersion, info?.loaderInfos?.firstOrNull()?.loader?.displayName).joinToString(" · ")
            if (sub.isNotEmpty()) {
                Text(
                    sub,
                    style = MaterialTheme.typography.labelSmall,
                    color = if (note != null) CryoDanger else Color.White.copy(alpha = 0.6f),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis
                )
            }
        }
        if (selected) {
            Box(
                modifier = Modifier.size(20.dp).clip(CircleShape).background(CryoGlassColors.Ice),
                contentAlignment = Alignment.Center
            ) {
                Box(Modifier.size(8.dp).clip(CircleShape).background(CryoGlassColors.Deep))
            }
        }
    }
}

/**
 * Conta da tela secundária: escolhe uma conta do Launcher (menos a principal) ou cria uma só para
 * ela (offline ou outra Microsoft).
 */
@Composable
private fun SecondaryAccountCard(
    main: Account?,
    selectedId: String,
    onSelected: (Account) -> Unit,
    refreshKey: Int,
    onChanged: () -> Unit
) {
    val context = LocalContext.current
    val scope = androidx.compose.runtime.rememberCoroutineScope()
    val launcherAccounts by com.russoviller.cryogenic.game.account.AccountsManager.accountsFlow.collectAsState()
    val list = remember(main, refreshKey, launcherAccounts) { SecondaryAccounts.candidates(main) }
    var creating by remember { mutableStateOf(false) }
    var name by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<Int?>(null) }
    var logging by remember { mutableStateOf(false) }

    SecondaryCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(painterResource(R.drawable.ic_person_outlined), null, Modifier.size(20.dp), tint = CryoGlassColors.Ice)
            Spacer(Modifier.width(8.dp))
            Text(
                stringResource(R.string.cryo_secondary_account_title),
                style = MaterialTheme.typography.titleSmall,
                fontWeight = FontWeight.Bold,
                color = Color.White,
                modifier = Modifier.weight(1f)
            )
        }
        Text(
            stringResource(R.string.cryo_secondary_account_desc, main?.username ?: "--"),
            style = MaterialTheme.typography.labelSmall,
            color = Color.White.copy(alpha = 0.65f)
        )
        Spacer(Modifier.height(8.dp))
        list.forEach { account ->
            val selected = account.uniqueUUID == selectedId
            val own = remember(account, refreshKey) { SecondaryAccounts.isOwn(account) }
            val shape = RoundedCornerShape(14.dp)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 6.dp)
                    .clip(shape)
                    .background(
                        if (selected) Brush.horizontalGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.30f), CryoGlassColors.Aurora.copy(alpha = 0.12f)))
                        else Brush.horizontalGradient(listOf(Color.White.copy(alpha = 0.06f), Color.White.copy(alpha = 0.03f)))
                    )
                    .border(1.dp, if (selected) CryoGlassColors.Ice else Color.White.copy(alpha = 0.12f), shape)
                    .clickable {
                        SecondaryAccounts.select(account)
                        onSelected(account)
                    }
                    .padding(horizontal = 10.dp, vertical = 7.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Box(
                    modifier = Modifier
                        .size(28.dp)
                        .clip(CircleShape)
                        .background(if (selected) CryoGlassColors.Ice else Color.White.copy(alpha = 0.12f)),
                    contentAlignment = Alignment.Center
                ) {
                    Text(
                        account.username.take(1).uppercase(),
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.Black,
                        color = if (selected) CryoGlassColors.Deep else Color.White
                    )
                }
                Spacer(Modifier.width(10.dp))
                Column(Modifier.weight(1f)) {
                    Text(
                        account.username,
                        style = MaterialTheme.typography.bodyMedium,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        (if (account.isMicrosoftAccount()) "Microsoft" else if (account.isLocalAccount()) "Offline" else (account.otherBaseUrl ?: "")) +
                            " · " + stringResource(if (own) R.string.cryo_secondary_account_only else R.string.cryo_secondary_account_launcher),
                        style = MaterialTheme.typography.labelSmall,
                        color = Color.White.copy(alpha = 0.6f),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                if (own) {
                    Box(
                        modifier = Modifier
                            .size(26.dp)
                            .clip(CircleShape)
                            .background(CryoDanger.copy(alpha = 0.18f))
                            .border(1.dp, CryoDanger.copy(alpha = 0.7f), CircleShape)
                            .clickable {
                                SecondaryAccounts.remove(account)
                                onChanged()
                            },
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(painterResource(R.drawable.ic_close), null, Modifier.size(14.dp), tint = CryoDanger)
                    }
                }
            }
        }
        if (creating) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                androidx.compose.foundation.text.BasicTextField(
                    value = name,
                    onValueChange = { name = it.take(16); error = null },
                    singleLine = true,
                    textStyle = MaterialTheme.typography.bodyMedium.copy(color = Color.White),
                    cursorBrush = androidx.compose.ui.graphics.SolidColor(CryoGlassColors.Ice),
                    modifier = Modifier
                        .weight(1f)
                        .height(44.dp)
                        .clip(CircleShape)
                        .background(Color.Black.copy(alpha = 0.3f))
                        .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.6f), CircleShape)
                        .padding(horizontal = 16.dp),
                    decorationBox = { inner ->
                        Box(contentAlignment = Alignment.CenterStart, modifier = Modifier.fillMaxSize()) {
                            if (name.isEmpty()) {
                                Text(
                                    stringResource(R.string.cryo_secondary_account_name_hint),
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = Color.White.copy(alpha = 0.45f)
                                )
                            }
                            inner()
                        }
                    }
                )
                SecondaryButton(
                    text = stringResource(R.string.cryo_secondary_account_create),
                    icon = R.drawable.ic_add,
                    filled = true,
                    onClick = {
                        val (result, account) = SecondaryAccounts.addOffline(name, main)
                        error = when (result) {
                            SecondaryAccounts.OfflineResult.OK -> null
                            SecondaryAccounts.OfflineResult.SAME_AS_MAIN -> R.string.cryo_secondary_account_err_same
                            SecondaryAccounts.OfflineResult.EXISTS -> R.string.cryo_secondary_account_err_exists
                            else -> R.string.cryo_secondary_account_err_invalid
                        }
                        if (account != null) {
                            creating = false
                            name = ""
                            onSelected(account)
                            onChanged()
                        }
                    }
                )
            }
            error?.let {
                Text(
                    stringResource(it),
                    style = MaterialTheme.typography.labelSmall,
                    color = CryoDanger,
                    modifier = Modifier.padding(start = 8.dp, top = 4.dp)
                )
            }
            Spacer(Modifier.height(6.dp))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            SecondaryButton(
                modifier = Modifier.weight(1f),
                text = stringResource(R.string.cryo_secondary_account_offline),
                icon = R.drawable.ic_add,
                onClick = { creating = !creating; error = null }
            )
            SecondaryButton(
                modifier = Modifier.weight(1f),
                text = stringResource(if (logging) R.string.cryo_secondary_account_logging else R.string.cryo_secondary_account_microsoft),
                icon = R.drawable.ic_person_outlined,
                enabled = !logging,
                onClick = {
                    logging = true
                    scope.launch {
                        runCatching { microsoftLoginDetached(context) }
                            .onSuccess { account ->
                                if (SecondaryAccounts.isSameAsMain(account, main)) {
                                    com.russoviller.cryogenic.utils.CryoToast.makeText(context, R.string.cryo_secondary_account_err_same, android.widget.Toast.LENGTH_LONG).show()
                                } else {
                                    SecondaryAccounts.addMicrosoft(account)
                                    onSelected(account)
                                    onChanged()
                                }
                            }
                            .onFailure { t ->
                                if (t !is kotlinx.coroutines.CancellationException) {
                                    com.russoviller.cryogenic.utils.CryoToast.makeText(
                                        context,
                                        context.getString(R.string.cryo_secondary_account_login_failed, t.message ?: t.javaClass.simpleName),
                                        android.widget.Toast.LENGTH_LONG
                                    ).show()
                                }
                            }
                        logging = false
                    }
                }
            )
        }
    }
}

@Composable
private fun SecondaryButton(
    text: String,
    icon: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    filled: Boolean = false,
    danger: Boolean = false,
    enabled: Boolean = true
) {
    val accent = if (danger) CryoDanger else CryoGlassColors.Ice
    Row(
        modifier = modifier
            .height(44.dp)
            .clip(CircleShape)
            .background(
                when {
                    filled -> Brush.horizontalGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora))
                    else -> Brush.horizontalGradient(listOf(accent.copy(alpha = 0.22f), accent.copy(alpha = 0.10f)))
                }
            )
            .border(1.dp, accent.copy(alpha = 0.8f), CircleShape)
            .clickable(enabled = enabled, onClick = onClick)
            .graphicsLayer { alpha = if (enabled) 1f else 0.4f }
            .padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center
    ) {
        val fg = if (filled) CryoGlassColors.Deep else Color.White
        Icon(painterResource(icon), null, Modifier.size(18.dp), tint = fg)
        Spacer(Modifier.width(8.dp))
        Text(text, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Black, color = fg, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

// ===================================================================== janela flutuante (abaixo do HUD)

/** Posição padrão: canto superior direito, 40% da largura, 16:9. */
private fun defaultWindowRect(screenW: Float, screenH: Float, margin: Float): Rect {
    val w = (screenW * 0.40f).coerceAtLeast(1f)
    val h = (w * 9f / 16f).coerceAtMost(screenH * 0.6f)
    return Rect(screenW - w - margin, margin * 2.5f, screenW - margin, margin * 2.5f + h)
}

private fun Rect.clampTo(screenW: Float, screenH: Float, minW: Float, minH: Float): Rect {
    val w = width.coerceIn(minW, screenW)
    val h = height.coerceIn(minH, screenH)
    val l = left.coerceIn(0f, (screenW - w).coerceAtLeast(0f))
    val t = top.coerceIn(0f, (screenH - h).coerceAtLeast(0f))
    return Rect(l, t, l + w, t + h)
}

/**
 * Superfície do jogo secundário. Fica entre o jogo principal e o HUD: o HUD continua por cima dela.
 */
@Composable
fun SecondaryGameWindowLayer(modifier: Modifier = Modifier) {
    val phase = SecondaryGame.phase
    if (phase == SecondaryGame.Phase.IDLE) return
    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val density = LocalDensity.current
        val screenW = constraints.maxWidth.toFloat()
        val screenH = constraints.maxHeight.toFloat()
        val margin = with(density) { 12.dp.toPx() }
        val minW = with(density) { 200.dp.toPx() }
        val minH = with(density) { 112.dp.toPx() }
        LaunchedEffect(screenW, screenH) {
            SecondaryGame.setScreenSize(screenW.toInt(), screenH.toInt())
            SecondaryGame.windowRect = (SecondaryGame.windowRect ?: defaultWindowRect(screenW, screenH, margin))
                .clampTo(screenW, screenH, minW, minH)
        }
        val rect = SecondaryGame.windowRect ?: return@BoxWithConstraints
        val onHud = SecondaryGame.hudOnSecondary
        val ring by animateFloatAsState(if (onHud) 1f else 0f, tween(220), label = "ring")
        //minimizada: só a imagem encolhe (o jogo continua do mesmo tamanho, sem redimensionar)
        val mini by animateFloatAsState(if (SecondaryGame.minimized) 1f else 0f, tween(260), label = "mini")
        val origin = miniOrigin(rect, screenW, screenH)
        Box(
            modifier = Modifier
                .offset { IntOffset(rect.left.roundToInt(), rect.top.roundToInt()) }
                .size(with(density) { rect.width.toDp() }, with(density) { rect.height.toDp() })
                .graphicsLayer {
                    val sc = 1f - (1f - MINI_SCALE) * mini
                    scaleX = sc
                    scaleY = sc
                    transformOrigin = origin
                }
                .clip(WindowShape)
                .background(Color.Black)
        ) {
            AndroidView(
                modifier = Modifier.fillMaxSize(),
                factory = { context ->
                    TextureView(context).apply {
                        isOpaque = true
                        surfaceTextureListener = object : TextureView.SurfaceTextureListener {
                            override fun onSurfaceTextureAvailable(texture: SurfaceTexture, width: Int, height: Int) {
                                SecondaryGame.onSurfaceAvailable(Surface(texture), width, height)
                            }

                            override fun onSurfaceTextureSizeChanged(texture: SurfaceTexture, width: Int, height: Int) {
                                SecondaryGame.onSurfaceSizeChanged(width, height)
                            }

                            override fun onSurfaceTextureDestroyed(texture: SurfaceTexture): Boolean {
                                SecondaryGame.onSurfaceDestroyed()
                                return true
                            }

                            override fun onSurfaceTextureUpdated(texture: SurfaceTexture) {}
                        }
                    }
                }
            )
            if (phase == SecondaryGame.Phase.STARTING) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Brush.verticalGradient(listOf(CryoGlassColors.Navy, CryoGlassColors.Deep))),
                    verticalArrangement = Arrangement.Center,
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Icon(painterResource(R.drawable.ic_cryo_pip), null, Modifier.size(28.dp), tint = CryoGlassColors.Ice)
                    Spacer(Modifier.height(6.dp))
                    Text(
                        stringResource(R.string.cryo_secondary_starting),
                        style = MaterialTheme.typography.labelLarge,
                        fontWeight = FontWeight.Black,
                        color = Color.White
                    )
                    Text(
                        SecondaryGame.versionName.orEmpty(),
                        style = MaterialTheme.typography.labelSmall,
                        color = CryoGlassColors.Ice,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.padding(horizontal = 12.dp)
                    )
                }
            }
            //aro: aceso quando o HUD está controlando esta janela
            Box(
                Modifier
                    .fillMaxSize()
                    .border(
                        width = (1.5f + ring * 1.5f).dp,
                        brush = Brush.linearGradient(
                            listOf(
                                lerpColor(Color.White.copy(alpha = 0.35f), CryoGlassColors.Ice, ring),
                                lerpColor(Color.White.copy(alpha = 0.15f), CryoGlassColors.Aurora, ring)
                            )
                        ),
                        shape = WindowShape
                    )
            )
        }
    }
}

private fun lerpColor(a: Color, b: Color, t: Float) = androidx.compose.ui.graphics.lerp(a, b, t)

/** Tamanho da miniatura (fração da janela) quando minimizada. */
private const val MINI_SCALE = 0.26f

/** A miniatura encolhe na direção do canto da tela mais perto da janela. */
private fun miniOrigin(rect: Rect, screenW: Float, screenH: Float): androidx.compose.ui.graphics.TransformOrigin {
    val right = rect.center.x > screenW / 2f
    val bottom = rect.center.y > screenH / 2f
    return androidx.compose.ui.graphics.TransformOrigin(if (right) 1f else 0f, if (bottom) 1f else 0f)
}

/** Retângulo da miniatura na tela. */
private fun miniRect(rect: Rect, screenW: Float, screenH: Float): Rect {
    val o = miniOrigin(rect, screenW, screenH)
    val w = rect.width * MINI_SCALE
    val h = rect.height * MINI_SCALE
    val left = rect.left + (rect.width - w) * o.pivotFractionX
    val top = rect.top + (rect.height - h) * o.pivotFractionY
    return Rect(left, top, left + w, top + h)
}

// ===================================================================== alças e botão "Alternar HUD" (acima do HUD)

/**
 * Por cima do HUD ficam só as partes que precisam de toque: a barra para mover a janela, o canto
 * para mudar o tamanho e o botão "Alternar HUD".
 */
@Composable
fun SecondaryGameControls(modifier: Modifier = Modifier) {
    if (SecondaryGame.phase == SecondaryGame.Phase.IDLE) return
    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val density = LocalDensity.current
        val screenW = constraints.maxWidth.toFloat()
        val screenH = constraints.maxHeight.toFloat()
        val minW = with(density) { 200.dp.toPx() }
        val minH = with(density) { 112.dp.toPx() }
        val rect = SecondaryGame.windowRect
        if (rect != null) {
            if (SecondaryGame.minimized) {
                MiniRestore(rect = rect, screenW = screenW, screenH = screenH)
            } else {
                WindowGrip(rect = rect, screenW = screenW, screenH = screenH, minW = minW, minH = minH)
                ResizeGrip(rect = rect, screenW = screenW, screenH = screenH, minW = minW, minH = minH)
            }
        }
        HudToggleButton(screenW = screenW, screenH = screenH)
    }
}

@Composable
private fun WindowGrip(rect: Rect, screenW: Float, screenH: Float, minW: Float, minH: Float) {
    val density = LocalDensity.current
    val gripH = with(density) { 26.dp.toPx() }
    val gripW = (rect.width * 0.62f).coerceAtLeast(with(density) { 150.dp.toPx() })
    //acima da janela quando cabe; senão, dentro da borda de cima
    val above = rect.top >= gripH + with(density) { 4.dp.toPx() }
    val y = if (above) rect.top - gripH - with(density) { 4.dp.toPx() } else rect.top + with(density) { 4.dp.toPx() }
    val x = rect.left + (rect.width - gripW) / 2f
    val current by rememberUpdatedState(rect)
    Row(
        modifier = Modifier
            .offset { IntOffset(x.roundToInt(), y.roundToInt()) }
            .size(with(density) { gripW.toDp() }, with(density) { gripH.toDp() })
            .clip(CircleShape)
            .background(Brush.horizontalGradient(listOf(CryoGlassColors.Navy.copy(alpha = 0.92f), CryoGlassColors.Deep.copy(alpha = 0.92f))))
            .border(1.dp, if (SecondaryGame.hudOnSecondary) CryoGlassColors.Ice else Color.White.copy(alpha = 0.35f), CircleShape)
            .pointerInput(screenW, screenH) {
                detectDragGestures { change, drag ->
                    change.consume()
                    SecondaryGame.windowRect = current.translate(drag).clampTo(screenW, screenH, minW, minH)
                }
            },
        verticalAlignment = Alignment.CenterVertically
    ) {
        Spacer(Modifier.width(10.dp))
        Icon(painterResource(R.drawable.ic_drag_handle), null, Modifier.size(16.dp), tint = Color.White.copy(alpha = 0.85f))
        Spacer(Modifier.width(6.dp))
        Text(
            SecondaryGame.versionName.orEmpty(),
            style = MaterialTheme.typography.labelSmall.copy(fontSize = 10.sp),
            fontWeight = FontWeight.Bold,
            color = Color.White,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f)
        )
        //minimizar: vira miniatura e o HUD volta para o jogo principal
        Box(
            modifier = Modifier
                .padding(end = 4.dp)
                .size(20.dp)
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.22f))
                .clickable { SecondaryGame.minimize() },
            contentAlignment = Alignment.Center
        ) {
            Icon(painterResource(R.drawable.ic_cryo_minimize), null, Modifier.size(12.dp), tint = Color.White)
        }
        Box(
            modifier = Modifier
                .padding(end = 3.dp)
                .size(20.dp)
                .clip(CircleShape)
                .background(CryoDanger.copy(alpha = 0.85f))
                .clickable { SecondaryGame.stop() },
            contentAlignment = Alignment.Center
        ) {
            Icon(painterResource(R.drawable.ic_close), null, Modifier.size(12.dp), tint = Color.White)
        }
    }
}

/** Por cima da miniatura (acima do HUD): tocar restaura a janela. */
@Composable
private fun MiniRestore(rect: Rect, screenW: Float, screenH: Float) {
    val density = LocalDensity.current
    val mini = miniRect(rect, screenW, screenH)
    Box(
        modifier = Modifier
            .offset { IntOffset(mini.left.roundToInt(), mini.top.roundToInt()) }
            .size(with(density) { mini.width.toDp() }, with(density) { mini.height.toDp() })
            .clip(RoundedCornerShape(10.dp))
            .border(1.5.dp, CryoGlassColors.Ice, RoundedCornerShape(10.dp))
            .clickable { SecondaryGame.restore() },
        contentAlignment = Alignment.Center
    ) {
        Box(
            modifier = Modifier
                .size(24.dp)
                .clip(CircleShape)
                .background(Brush.linearGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora))),
            contentAlignment = Alignment.Center
        ) {
            Icon(painterResource(R.drawable.ic_cryo_resize), null, Modifier.size(13.dp), tint = CryoGlassColors.Deep)
        }
    }
}

@Composable
private fun ResizeGrip(rect: Rect, screenW: Float, screenH: Float, minW: Float, minH: Float) {
    val density = LocalDensity.current
    val size = with(density) { 30.dp.toPx() }
    //enquanto arrasta, só o contorno muda; o jogo secundário muda de tamanho uma vez, ao soltar
    var preview by remember { mutableStateOf<Rect?>(null) }
    val current by rememberUpdatedState(rect)
    preview?.let { p ->
        Box(
            Modifier
                .offset { IntOffset(p.left.roundToInt(), p.top.roundToInt()) }
                .size(with(density) { p.width.toDp() }, with(density) { p.height.toDp() })
                .border(2.dp, CryoGlassColors.Ice, WindowShape)
        )
    }
    val anchor = preview ?: rect
    Box(
        modifier = Modifier
            .offset { IntOffset((anchor.right - size * 0.7f).roundToInt(), (anchor.bottom - size * 0.7f).roundToInt()) }
            .size(30.dp)
            .clip(CircleShape)
            .background(Brush.linearGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora)))
            .border(1.dp, Color.White.copy(alpha = 0.8f), CircleShape)
            .pointerInput(screenW, screenH) {
                detectDragGestures(
                    onDragStart = { preview = current },
                    onDragEnd = {
                        preview?.let { SecondaryGame.windowRect = it }
                        preview = null
                    },
                    onDragCancel = { preview = null }
                ) { change, drag ->
                    change.consume()
                    val base = preview ?: current
                    val w = (base.width + drag.x).coerceIn(minW, screenW - base.left)
                    val h = (base.height + drag.y).coerceIn(minH, screenH - base.top)
                    preview = Rect(base.left, base.top, base.left + w, base.top + h)
                }
            },
        contentAlignment = Alignment.Center
    ) {
        Icon(painterResource(R.drawable.ic_cryo_resize), null, Modifier.size(14.dp), tint = CryoGlassColors.Deep)
    }
}

@Composable
private fun HudToggleButton(screenW: Float, screenH: Float) {
    val density = LocalDensity.current
    val btnW = with(density) { 132.dp.toPx() }
    val btnH = with(density) { 40.dp.toPx() }
    val edge = with(density) { 24.dp.toPx() }
    val margin = with(density) { 12.dp.toPx() }
    //posição padrão: no alto, centralizado
    fun posX() = SecondaryGame.toggleX.takeUnless { it.isNaN() } ?: ((screenW - btnW) / 2f)
    fun posY() = SecondaryGame.toggleY.takeUnless { it.isNaN() } ?: (margin * 4f)
    val onHud = SecondaryGame.hudOnSecondary

    if (SecondaryGame.toggleHidden) {
        //escondido: só uma aba na borda; tocar traz o botão de volta
        val tabW = with(density) { 18.dp.toPx() }
        val tabH = with(density) { 56.dp.toPx() }
        val right = SecondaryGame.toggleHiddenRight
        val y = posY().coerceIn(0f, screenH - tabH)
        val tabShape = CircleShape
        Box(
            modifier = Modifier
                .offset { IntOffset((if (right) screenW - tabW else 0f).roundToInt(), y.roundToInt()) }
                .size(with(density) { tabW.toDp() }, with(density) { tabH.toDp() })
                .clip(tabShape)
                .background(Brush.verticalGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora)))
                .clickable {
                    SecondaryGame.toggleHidden = false
                    SecondaryGame.toggleX = if (right) screenW - btnW - margin else margin
                    SecondaryGame.toggleY = y
                },
            contentAlignment = Alignment.Center
        ) {
            Icon(
                painterResource(if (right) R.drawable.ic_keyboard_arrow_left else R.drawable.ic_keyboard_arrow_right),
                null,
                Modifier.size(14.dp),
                tint = CryoGlassColors.Deep
            )
        }
        return
    }

    Row(
        modifier = Modifier
            .offset { IntOffset(posX().roundToInt(), posY().roundToInt()) }
            .size(with(density) { btnW.toDp() }, with(density) { btnH.toDp() })
            .clip(CircleShape)
            .background(
                if (onHud) Brush.horizontalGradient(listOf(CryoGlassColors.Ice, CryoGlassColors.Aurora))
                else Brush.horizontalGradient(listOf(CryoGlassColors.Navy.copy(alpha = 0.92f), CryoGlassColors.Deep.copy(alpha = 0.92f)))
            )
            .border(1.5.dp, if (onHud) Color.White else CryoGlassColors.Ice, CircleShape)
            .pointerInput(screenW, screenH) {
                detectTapGestures { SecondaryGame.toggleHud() }
            }
            .pointerInput(screenW, screenH) {
                detectDragGestures(
                    onDragEnd = {
                        //solto encostado na borda: esconde
                        when {
                            posX() <= edge -> {
                                SecondaryGame.toggleHiddenRight = false
                                SecondaryGame.toggleHidden = true
                            }
                            posX() + btnW >= screenW - edge -> {
                                SecondaryGame.toggleHiddenRight = true
                                SecondaryGame.toggleHidden = true
                            }
                        }
                    }
                ) { change, drag: Offset ->
                    change.consume()
                    SecondaryGame.toggleX = (posX() + drag.x).coerceIn(-btnW * 0.4f, screenW - btnW * 0.6f)
                    SecondaryGame.toggleY = (posY() + drag.y).coerceIn(0f, screenH - btnH)
                }
            },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.Center
    ) {
        val fg = if (onHud) CryoGlassColors.Deep else Color.White
        Icon(painterResource(R.drawable.ic_cryo_swap), null, Modifier.size(16.dp), tint = fg)
        Spacer(Modifier.width(6.dp))
        Text(
            stringResource(R.string.cryo_secondary_toggle_hud),
            style = MaterialTheme.typography.labelMedium,
            fontWeight = FontWeight.Black,
            color = fg,
            maxLines = 1
        )
    }
}
