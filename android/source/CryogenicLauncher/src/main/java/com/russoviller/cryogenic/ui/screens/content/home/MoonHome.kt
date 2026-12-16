package com.russoviller.cryogenic.ui.screens.content.home

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.account.Account
import com.russoviller.cryogenic.game.account.AccountsManager
import com.russoviller.cryogenic.game.account.getAccountTypeName
import com.russoviller.cryogenic.game.version.installed.Version
import com.russoviller.cryogenic.game.version.installed.VersionsManager
import com.russoviller.cryogenic.ui.screens.content.elements.PlayerFace
import com.russoviller.cryogenic.ui.screens.content.elements.VersionIconImage

private val MoonBackground = Color(0xFF08091B)
private val MoonPanel = Color(0xE8171A36)
private val MoonPanelSoft = Color(0xB5121630)
private val MoonViolet = Color(0xFF9B83FF)
private val MoonBlue = Color(0xFF5C9BFF)
private val MoonText = Color(0xFFF4F1FF)
private val MoonMuted = Color(0xFFA8A8C7)

@Composable
fun MoonHome(
    isVisible: Boolean,
    actions: CryoHomeActions,
    modifier: Modifier = Modifier
) {
    val account by AccountsManager.currentAccountFlow.collectAsStateWithLifecycle()
    val version by VersionsManager.currentVersion.collectAsStateWithLifecycle()
    val versions by VersionsManager.versions.collectAsStateWithLifecycle()
    var chooseVersion by remember { mutableStateOf(false) }

    Box(modifier = modifier.fillMaxSize().background(MoonBackground)) {
        MoonStarField(Modifier.fillMaxSize())
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(start = 18.dp, end = 18.dp, top = 14.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            item {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier.size(46.dp).clip(CircleShape)
                            .background(Brush.linearGradient(listOf(MoonViolet, MoonBlue))),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            painter = painterResource(R.drawable.ic_moon_mark),
                            contentDescription = null,
                            tint = Color.White,
                            modifier = Modifier.size(28.dp)
                        )
                    }
                    Column(Modifier.weight(1f).padding(start = 12.dp)) {
                        Text(
                            text = "MOON LAUNCHER",
                            color = MoonText,
                            fontSize = 18.sp,
                            fontWeight = FontWeight.Black,
                            letterSpacing = 2.sp
                        )
                        Text(
                            text = "ТВОЯ ВСЕЛЕННАЯ MINECRAFT",
                            color = MoonMuted,
                            fontSize = 10.sp,
                            letterSpacing = 1.4.sp
                        )
                    }
                    AccountChip(account = account, onClick = actions.openAccounts)
                }
            }

            item {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(14.dp)
                ) {
                    HeroPanel(
                        modifier = Modifier.weight(1.45f),
                        version = version,
                        onLaunch = { actions.launch(version) },
                        onDownload = actions.downloadGame
                    )
                    VersionPanel(
                        modifier = Modifier.weight(1f),
                        version = version,
                        onChoose = { chooseVersion = true },
                        onManage = actions.openVersions,
                        onSettings = { version?.let(actions.openVersionSettings) ?: actions.openVersions() }
                    )
                }
            }

            item {
                SectionTitle("ТВОЙ АККАУНТ", "Управление профилем")
                AccountPanel(account = account, onManage = actions.openAccounts, onWardrobe = actions.openWardrobe)
            }

            item {
                SectionTitle("МИР MINECRAFT", "Библиотека и дополнения")
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    ShortcutCard(
                        modifier = Modifier.weight(1f),
                        title = "Моды",
                        subtitle = "Новые возможности",
                        icon = R.drawable.ic_extension_outlined,
                        onClick = actions.downloadMods
                    )
                    ShortcutCard(
                        modifier = Modifier.weight(1f),
                        title = "Сборки",
                        subtitle = "Готовые наборы",
                        icon = R.drawable.ic_package_2_outlined,
                        onClick = actions.downloadModpacks
                    )
                    ShortcutCard(
                        modifier = Modifier.weight(1f),
                        title = "Ресурсы",
                        subtitle = "Текстуры и паки",
                        icon = R.drawable.ic_style_outlined,
                        onClick = actions.downloadResourcePacks
                    )
                    ShortcutCard(
                        modifier = Modifier.weight(1f),
                        title = "Шейдеры",
                        subtitle = "Атмосфера игры",
                        icon = R.drawable.ic_lightbulb,
                        onClick = actions.downloadShaders
                    )
                }
            }

            item {
                SectionTitle("БЫСТРЫЙ ДОСТУП", "Инструменты лаунчера")
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    UtilityCard(Modifier.weight(1f), "Настройки", "Параметры Moon Launcher", R.drawable.ic_settings_filled, actions.openLauncherSettings)
                    UtilityCard(Modifier.weight(1f), "Графика", "Рендерер и производительность", R.drawable.ic_gpu, actions.openRendererSettings)
                    UtilityCard(Modifier.weight(1f), "Управление", "Сенсорные кнопки", R.drawable.ic_touch_app_outlined, actions.openControlSettings)
                    UtilityCard(Modifier.weight(1f), "Файлы", "Игры и папки", R.drawable.ic_folder_outlined, actions.openFiles)
                }
            }

            item {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedButton(
                        modifier = Modifier.weight(1f).height(44.dp),
                        onClick = actions.openWebPage,
                        shape = RoundedCornerShape(14.dp),
                        border = androidx.compose.foundation.BorderStroke(1.dp, MoonViolet.copy(alpha = 0.55f))
                    ) {
                        Text("САЙТ MOON LAUNCHER", color = MoonText, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(
                        modifier = Modifier.weight(1f).height(44.dp),
                        onClick = actions.openAbout,
                        shape = RoundedCornerShape(14.dp),
                        border = androidx.compose.foundation.BorderStroke(1.dp, MoonBlue.copy(alpha = 0.55f))
                    ) {
                        Text("О ПРОЕКТЕ", color = MoonText, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }

    if (chooseVersion) {
        AlertDialog(
            onDismissRequest = { chooseVersion = false },
            containerColor = Color(0xFF15172F),
            titleContentColor = MoonText,
            textContentColor = MoonMuted,
            title = { Text("Выбрать версию", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    if (versions.isEmpty()) {
                        Text("Установленных версий пока нет.")
                    } else {
                        versions.forEach { item ->
                            val selected = item.getVersionName() == version?.getVersionName()
                            TextButton(
                                modifier = Modifier.fillMaxWidth(),
                                onClick = {
                                    VersionsManager.saveVersion(item)
                                    chooseVersion = false
                                }
                            ) {
                                Text(
                                    text = item.getVersionName() + if (selected) "  ✓" else "",
                                    modifier = Modifier.fillMaxWidth(),
                                    color = if (selected) MoonViolet else MoonText
                                )
                            }
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { chooseVersion = false }) {
                    Text("Закрыть", color = MoonViolet)
                }
            }
        )
    }
}

@Composable
private fun MoonStarField(modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val points = listOf(
            0.04f to 0.12f, 0.12f to 0.28f, 0.20f to 0.08f, 0.29f to 0.42f,
            0.38f to 0.17f, 0.46f to 0.07f, 0.54f to 0.31f, 0.62f to 0.13f,
            0.70f to 0.39f, 0.78f to 0.10f, 0.87f to 0.25f, 0.95f to 0.08f,
            0.08f to 0.69f, 0.21f to 0.84f, 0.33f to 0.75f, 0.47f to 0.91f,
            0.59f to 0.70f, 0.73f to 0.86f, 0.84f to 0.66f, 0.96f to 0.82f
        )
        points.forEachIndexed { index, point ->
            val radius = if (index % 5 == 0) 2.2.dp.toPx() else 1.1.dp.toPx()
            drawCircle(
                color = Color.White.copy(alpha = if (index % 3 == 0) 0.58f else 0.23f),
                radius = radius,
                center = androidx.compose.ui.geometry.Offset(size.width * point.first, size.height * point.second)
            )
        }
        drawCircle(
            brush = Brush.radialGradient(
                colors = listOf(MoonViolet.copy(alpha = 0.14f), Color.Transparent),
                center = androidx.compose.ui.geometry.Offset(size.width * 0.82f, size.height * 0.12f),
                radius = size.minDimension * 0.52f
            ),
            radius = size.minDimension * 0.52f,
            center = androidx.compose.ui.geometry.Offset(size.width * 0.82f, size.height * 0.12f)
        )
    }
}

@Composable
private fun HeroPanel(
    modifier: Modifier,
    version: Version?,
    onLaunch: () -> Unit,
    onDownload: () -> Unit
) {
    Card(
        modifier = modifier.height(190.dp),
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(containerColor = MoonPanel),
        border = androidx.compose.foundation.BorderStroke(1.dp, MoonViolet.copy(alpha = 0.36f))
    ) {
        Box(Modifier.fillMaxSize()) {
            Canvas(Modifier.fillMaxSize()) {
                drawCircle(
                    brush = Brush.radialGradient(
                        listOf(MoonViolet.copy(alpha = 0.36f), MoonBlue.copy(alpha = 0.08f), Color.Transparent),
                        center = androidx.compose.ui.geometry.Offset(size.width * 0.86f, size.height * 0.34f),
                        radius = size.height * 0.76f
                    ),
                    radius = size.height * 0.76f,
                    center = androidx.compose.ui.geometry.Offset(size.width * 0.86f, size.height * 0.34f)
                )
            }
            Column(
                modifier = Modifier.fillMaxSize().padding(18.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(
                        "ПРИГОТОВЬСЯ К ИГРЕ",
                        color = MoonViolet,
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        letterSpacing = 1.7.sp
                    )
                    Text(
                        if (version != null) "Твоя игра ждёт." else "Открой свой мир.",
                        color = MoonText,
                        fontSize = 27.sp,
                        fontWeight = FontWeight.ExtraBold
                    )
                    Text(
                        if (version != null) "Minecraft Java Edition на твоём устройстве"
                        else "Установи Minecraft Java Edition и начни приключение",
                        color = MoonMuted,
                        fontSize = 12.sp,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Button(
                        onClick = if (version != null) onLaunch else onDownload,
                        colors = ButtonDefaults.buttonColors(containerColor = MoonViolet, contentColor = Color.White),
                        shape = RoundedCornerShape(14.dp),
                        contentPadding = PaddingValues(horizontal = 18.dp, vertical = 10.dp)
                    ) {
                        Icon(
                            painter = painterResource(if (version != null) R.drawable.ic_play_arrow_filled else R.drawable.ic_download_2_filled),
                            contentDescription = null,
                            modifier = Modifier.size(18.dp)
                        )
                        Spacer(Modifier.width(8.dp))
                        Text(if (version != null) "ИГРАТЬ" else "УСТАНОВИТЬ", fontWeight = FontWeight.Black)
                    }
                    OutlinedButton(
                        onClick = onDownload,
                        shape = RoundedCornerShape(14.dp),
                        contentPadding = PaddingValues(horizontal = 14.dp, vertical = 10.dp),
                        border = androidx.compose.foundation.BorderStroke(1.dp, MoonBlue.copy(alpha = 0.55f))
                    ) {
                        Text("СКАЧАТЬ ВЕРСИЮ", color = MoonText, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                    }
                }
            }
        }
    }
}

@Composable
private fun VersionPanel(
    modifier: Modifier,
    version: Version?,
    onChoose: () -> Unit,
    onManage: () -> Unit,
    onSettings: () -> Unit
) {
    Card(
        modifier = modifier.height(190.dp),
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(containerColor = MoonPanelSoft),
        border = androidx.compose.foundation.BorderStroke(1.dp, MoonBlue.copy(alpha = 0.3f))
    ) {
        Column(
            modifier = Modifier.fillMaxSize().padding(16.dp),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            Text("ТЕКУЩАЯ ВЕРСИЯ", color = MoonBlue, fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (version != null) {
                    VersionIconImage(modifier = Modifier.size(46.dp), version = version)
                } else {
                    Box(Modifier.size(46.dp).clip(RoundedCornerShape(14.dp)).background(MoonBlue.copy(alpha = 0.12f)), contentAlignment = Alignment.Center) {
                        Icon(painterResource(R.drawable.ic_videogame_asset_outlined), contentDescription = null, tint = MoonBlue)
                    }
                }
                Column(Modifier.weight(1f)) {
                    Text(
                        version?.getVersionName() ?: "Не установлена",
                        color = MoonText,
                        fontWeight = FontWeight.Bold,
                        fontSize = 17.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        if (version != null) "Выбрана для запуска" else "Скачай первую версию",
                        color = MoonMuted,
                        fontSize = 11.sp
                    )
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(
                    onClick = onChoose,
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(12.dp),
                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 7.dp)
                ) { Text("ВЫБРАТЬ", color = MoonText, fontSize = 10.sp) }
                OutlinedButton(
                    onClick = onSettings,
                    shape = RoundedCornerShape(12.dp),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 7.dp)
                ) {
                    Icon(painterResource(R.drawable.ic_settings_filled), contentDescription = "Настройки версии", tint = MoonViolet, modifier = Modifier.size(16.dp))
                }
            }
        }
    }
}

@Composable
private fun AccountChip(account: Account?, onClick: () -> Unit) {
    Surface(
        modifier = Modifier.clip(RoundedCornerShape(50)).clickable(onClick = onClick),
        color = MoonPanel,
        shape = RoundedCornerShape(50),
        border = androidx.compose.foundation.BorderStroke(1.dp, MoonViolet.copy(alpha = 0.35f))
    ) {
        Row(
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Box(Modifier.size(28.dp).clip(CircleShape).background(MoonViolet.copy(alpha = 0.18f)), contentAlignment = Alignment.Center) {
                if (account != null) PlayerFace(account = account, avatarSize = 26.dp)
                else Icon(painterResource(R.drawable.ic_person_outlined), contentDescription = null, tint = MoonViolet, modifier = Modifier.size(18.dp))
            }
            Text(account?.username ?: "Войти", color = MoonText, fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1)
        }
    }
}

@Composable
private fun AccountPanel(account: Account?, onManage: () -> Unit, onWardrobe: () -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(20.dp),
        colors = CardDefaults.cardColors(containerColor = MoonPanel),
        border = androidx.compose.foundation.BorderStroke(1.dp, MoonViolet.copy(alpha = 0.22f))
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(
                Modifier.size(52.dp).clip(CircleShape).background(Brush.linearGradient(listOf(MoonViolet, MoonBlue))),
                contentAlignment = Alignment.Center
            ) {
                if (account != null) PlayerFace(account = account, avatarSize = 44.dp)
                else Icon(painterResource(R.drawable.ic_person_outlined), contentDescription = null, tint = Color.White, modifier = Modifier.size(26.dp))
            }
            Column(Modifier.weight(1f)) {
                Text(account?.username ?: "Аккаунт не выбран", color = MoonText, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                Text(account?.let { getAccountTypeName(it) } ?: "Войди, чтобы использовать свой профиль", color = MoonMuted, fontSize = 11.sp)
            }
            OutlinedButton(onClick = onWardrobe, shape = RoundedCornerShape(12.dp)) {
                Text("СКИН", color = MoonText, fontSize = 10.sp)
            }
            Button(
                onClick = onManage,
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(containerColor = MoonViolet)
            ) { Text("АККАУНТ", color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold) }
        }
    }
}

@Composable
private fun SectionTitle(title: String, subtitle: String) {
    Column(Modifier.fillMaxWidth().padding(bottom = 9.dp)) {
        Text(title, color = MoonViolet, fontSize = 10.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.6.sp)
        Text(subtitle, color = MoonText, fontSize = 15.sp, fontWeight = FontWeight.Bold)
    }
}

@Composable
private fun ShortcutCard(modifier: Modifier, title: String, subtitle: String, icon: Int, onClick: () -> Unit) {
    Card(
        modifier = modifier.height(92.dp).clickable(onClick = onClick),
        shape = RoundedCornerShape(17.dp),
        colors = CardDefaults.cardColors(containerColor = MoonPanel),
        border = androidx.compose.foundation.BorderStroke(1.dp, MoonViolet.copy(alpha = 0.18f))
    ) {
        Column(Modifier.fillMaxSize().padding(11.dp), verticalArrangement = Arrangement.SpaceBetween) {
            Icon(painterResource(icon), contentDescription = null, tint = MoonViolet, modifier = Modifier.size(21.dp))
            Column {
                Text(title, color = MoonText, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                Text(subtitle, color = MoonMuted, fontSize = 9.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

@Composable
private fun UtilityCard(modifier: Modifier, title: String, subtitle: String, icon: Int, onClick: () -> Unit) {
    Card(
        modifier = modifier.height(82.dp).clickable(onClick = onClick),
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MoonPanelSoft),
        border = androidx.compose.foundation.BorderStroke(1.dp, MoonBlue.copy(alpha = 0.18f))
    ) {
        Row(
            Modifier.fillMaxSize().padding(10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(9.dp)
        ) {
            Icon(painterResource(icon), contentDescription = null, tint = MoonBlue, modifier = Modifier.size(22.dp))
            Column(Modifier.weight(1f)) {
                Text(title, color = MoonText, fontWeight = FontWeight.Bold, fontSize = 11.sp)
                Text(subtitle, color = MoonMuted, fontSize = 9.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}
