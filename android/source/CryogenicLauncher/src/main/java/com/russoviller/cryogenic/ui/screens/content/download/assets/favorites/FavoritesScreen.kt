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
 * favorites vault layout, original Cryogenic design.
 */

package com.russoviller.cryogenic.ui.screens.content.download.assets.favorites

import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.discoverGlass
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import com.russoviller.cryogenic.ui.components.CryoTagFont
import com.russoviller.cryogenic.ui.components.cryoFillFactor
import com.russoviller.cryogenic.ui.components.cryoGlass
import com.russoviller.cryogenic.ui.components.cryoTacticalBackdrop
import com.russoviller.cryogenic.ui.components.cryoTacticalPanelShape
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import com.russoviller.cryogenic.ui.components.PullToRefreshLayout
import androidx.compose.material3.rememberTopAppBarState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.drawscope.inset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.download.assets.favorites.FavoriteEntry
import com.russoviller.cryogenic.game.download.assets.favorites.FavoriteProjectsRepository
import com.russoviller.cryogenic.game.download.assets.platform.Platform
import com.russoviller.cryogenic.game.download.assets.platform.PlatformClasses
import com.russoviller.cryogenic.game.download.assets.platform.PlatformDisplayLabel
import com.russoviller.cryogenic.game.download.assets.platform.curseforge.models.curseForgeModLoaderFilters
import com.russoviller.cryogenic.game.download.assets.platform.modrinth.models.modrinthModLoaderFilters
import com.russoviller.cryogenic.setting.AllSettings
import com.russoviller.cryogenic.ui.base.BaseScreen
import com.russoviller.cryogenic.ui.components.AnimatedDirection
import com.russoviller.cryogenic.ui.components.EdgeDirection
import com.russoviller.cryogenic.ui.components.OwnOutlinedTextField
import com.russoviller.cryogenic.ui.components.TextRailItem
import com.russoviller.cryogenic.ui.components.animated
import com.russoviller.cryogenic.ui.components.fadeEdge
import com.russoviller.cryogenic.ui.components.rememberAnimatedContext
import com.russoviller.cryogenic.ui.components.topBarWheelFallback
import com.russoviller.cryogenic.ui.screens.NestedNavKey
import com.russoviller.cryogenic.ui.screens.TitledNavKey
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.FilterListLayout
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.FilterSelectionMode
import com.russoviller.cryogenic.ui.screens.content.elements.backgroundGlass
import com.russoviller.cryogenic.ui.theme.cardColor
import com.russoviller.cryogenic.ui.theme.onCardColor
import com.russoviller.cryogenic.viewmodel.backgroundVisible
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/**
 * 收藏排序方式
 */
private enum class FavoriteSortBy {
    /** 收藏时间，新到旧 */
    FOLLOW_TIME,
    /** 项目名称，字典序 */
    TITLE
}

/**
 * 收藏过滤器可用的模组加载器，两平台按显示名合并
 */
private val favoriteModLoaderFilters: List<PlatformDisplayLabel> =
    (modrinthModLoaderFilters + curseForgeModLoaderFilters).distinctBy { it.getDisplayName() }

private class FavoritesScreenViewModel : ViewModel() {
    /** 分类过滤器，null 表示全部 */
    var category by mutableStateOf<PlatformClasses?>(null)
        private set
    var searchName by mutableStateOf("")
    var platformFilter by mutableStateOf<Platform?>(null)
    var sortBy by mutableStateOf(FavoriteSortBy.FOLLOW_TIME)
    var modloaderFilter by mutableStateOf<List<PlatformDisplayLabel>>(emptyList())

    /**
     * 过滤后用于展示的收藏列表，仅从数据池中过滤，不触发任何加载
     */
    val items: List<FavoriteEntry> by derivedStateOf {
        val keyword = searchName.trim()
        val modloaderNames = modloaderFilter.map { it.getDisplayName() }.toSet()

        FavoriteProjectsRepository.projects.values
            .asSequence()
            .filter { entry -> category == null || entry.project.classes == category }
            .filter { entry ->
                keyword.isEmpty() || entry.displayTitle().contains(keyword, ignoreCase = true)
            }
            .filter { entry -> platformFilter == null || entry.platform == platformFilter }
            .filter { entry ->
                //加载器信息仅来自远端数据，未就绪的条目视为不匹配
                modloaderNames.isEmpty() ||
                        entry.remote?.platformModLoaders()
                            ?.any { it.getDisplayName() in modloaderNames } == true
            }
            .sortedWith(
                when (sortBy) {
                    FavoriteSortBy.FOLLOW_TIME -> compareByDescending { it.project.followTime }
                    FavoriteSortBy.TITLE -> compareBy { it.displayTitle().lowercase() }
                }
            )
            .toList()
    }

    fun onCategoryChange(value: PlatformClasses?) {
        category = value
        //分类不再需要模组加载器过滤时，重置过滤器，避免过滤器继续对列表生效
        if (value != PlatformClasses.MOD && value != PlatformClasses.MOD_PACK) {
            modloaderFilter = emptyList()
        }
    }

    fun reload() {
        viewModelScope.launch {
            //先完成数据同步，再基于最新数据池刷新远端数据
            FavoriteProjectsRepository.reload()
            FavoriteProjectsRepository.refreshRemote()
        }
    }
}

private fun FavoriteEntry.displayTitle(): String {
    return remote?.platformTitle() ?: project.title
}

@Composable
private fun rememberFavoritesScreenViewModel(): FavoritesScreenViewModel = viewModel {
    FavoritesScreenViewModel()
}

/**
 * @param swapToDownload 跳转到资源类型对应的下载分类屏幕详情页
 */
@Composable
fun FavoritesScreen(
    mainScreenKey: TitledNavKey?,
    parentScreenKey: TitledNavKey,
    parentCurrentKey: TitledNavKey?,
    screenKey: TitledNavKey,
    currentKey: TitledNavKey?,
    swapToDownload: (Platform, PlatformClasses, projectId: String, iconUrl: String?) -> Unit
) {
    val viewModel = rememberFavoritesScreenViewModel()

    BaseScreen(
        levels1 = listOf(
            Pair(NestedNavKey.Download::class.java, mainScreenKey)
        ),
        Triple(parentScreenKey, parentCurrentKey, false),
        Triple(screenKey, currentKey, false)
    ) { isVisible ->
        //每进入一次屏幕，重载收藏数据并刷新远端数据
        LaunchedEffect(Unit) {
            viewModel.reload()
        }

        Row(modifier = Modifier.fillMaxSize()) {
            val ctx = rememberAnimatedContext(isVisible = isVisible)
            FavoritesContent(
                modifier = Modifier
                    .fillMaxHeight()
                    .weight(7f)
                    .animated(ctx),
                viewModel = viewModel,
                swapToDownload = swapToDownload
            )

            val ctxX = rememberAnimatedContext(isVisible = isVisible)
            FavoritesFilter(
                modifier = Modifier
                    .fillMaxHeight()
                    .weight(3f)
                    .animated(ctxX, from = AnimatedDirection.Right),
                viewModel = viewModel
            )
        }
    }
}

@Composable
private fun FavoritesContent(
    modifier: Modifier = Modifier,
    viewModel: FavoritesScreenViewModel,
    swapToDownload: (Platform, PlatformClasses, projectId: String, iconUrl: String?) -> Unit
) {
    val repositoryLoaded = FavoriteProjectsRepository.initialized
    val repositoryEmpty = FavoriteProjectsRepository.projects.isEmpty()

    PullToRefreshLayout(
        modifier = modifier,
        isRefreshing = false,
        onRefresh = viewModel::reload,
    ) {
        if (!repositoryLoaded) {
            //dados dos favoritos carregando
        } else if (repositoryEmpty) {
            FavoritesEmpty(modifier = Modifier.align(Alignment.Center))
        } else {
            val entries = viewModel.items
            LazyVerticalGrid(
                modifier = Modifier.fillMaxSize(),
                columns = GridCells.Adaptive(minSize = 210.dp),
                contentPadding = PaddingValues(12.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                item(key = "header", span = { GridItemSpan(maxLineSpan) }) {
                    FavoritesHeader(viewModel = viewModel)
                }
                if (entries.isEmpty()) {
                    item(key = "empty", span = { GridItemSpan(maxLineSpan) }) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(top = 48.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = stringResource(R.string.favorites_empty_filtered),
                                style = MaterialTheme.typography.bodyMedium,
                                color = CryoGlassColors.Frost.copy(alpha = 0.8f)
                            )
                        }
                    }
                }
                items(entries, key = { "${it.platform}:${it.project.projectId}" }) { entry ->
                    FavoriteProjectLayout(
                        modifier = Modifier
                            .fillMaxWidth()
                            .animateItem(),
                        entry = entry,
                        onClick = {
                            swapToDownload(
                                entry.platform,
                                entry.project.classes,
                                entry.project.projectId,
                                entry.remote?.platformIconUrl() ?: entry.project.iconUrl
                            )
                        },
                        onUnfavorite = {
                            FavoriteProjectsRepository.unfavorite(entry.platform, entry.project.projectId)
                        }
                    )
                }
            }
        }
    }
}

/**
 * Cabeçalho do cofre de favoritos: coração com brilho, título, total e as categorias
 * como cristais com contador.
 */
@Composable
private fun FavoritesHeader(viewModel: FavoritesScreenViewModel) {
    val ice = CryoGlassColors.Ice
    val aurora = CryoGlassColors.Aurora
    val frost = CryoGlassColors.Frost
    val all = FavoriteProjectsRepository.projects.values
    val counts = remember(all.size, all.toList()) { all.groupingBy { it.project.classes }.eachCount() }
    val shape = RoundedCornerShape(22.dp)

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(shape)
            .cryoGlass(shape = shape, cornerRadius = 22.dp)
            .drawBehind {
                drawCircle(
                    brush = Brush.radialGradient(
                        listOf(FavoriteHeart.copy(alpha = 0.28f), Color.Transparent),
                        center = Offset(size.width, 0f),
                        radius = size.height * 1.4f
                    ),
                    radius = size.height * 1.4f,
                    center = Offset(size.width, 0f)
                )
            }
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(CircleShape)
                    .background(Brush.linearGradient(listOf(FavoriteHeart, Color(0xFFB57BFF))))
                    .border(1.5.dp, Color.White.copy(alpha = 0.35f), CircleShape),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    modifier = Modifier.size(24.dp),
                    painter = painterResource(R.drawable.ic_favorite_filled),
                    contentDescription = null,
                    tint = Color.White
                )
            }
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = stringResource(R.string.download_category_favorites),
                    style = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Black),
                    color = frost
                )
                Box(
                    modifier = Modifier
                        .padding(top = 4.dp)
                        .width(56.dp)
                        .height(2.dp)
                        .background(Brush.horizontalGradient(listOf(ice, aurora, Color.Transparent)))
                )
            }
            Text(
                text = all.size.toString().padStart(2, '0'),
                style = TextStyle(
                    fontFamily = CryoTagFont,
                    fontWeight = FontWeight.Black,
                    fontSize = 30.sp,
                    letterSpacing = 1.sp,
                    brush = Brush.verticalGradient(listOf(ice, aurora))
                )
            )
        }

        val scrollState = rememberScrollState()
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .fadeEdge(state = scrollState, length = 24.dp, direction = EdgeDirection.Horizontal)
                .horizontalScroll(scrollState),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            FavoriteCategoryChip(
                icon = R.drawable.ic_favorite_outlined,
                text = stringResource(R.string.generic_all),
                count = all.size,
                selected = viewModel.category == null,
                onClick = { viewModel.onCategoryChange(null) }
            )
            PlatformClasses.entries.forEach { classes ->
                FavoriteCategoryChip(
                    icon = classes.categoryIcon(),
                    text = stringResource(classes.categoryText()),
                    count = counts[classes] ?: 0,
                    selected = viewModel.category == classes,
                    onClick = { viewModel.onCategoryChange(classes) }
                )
            }
        }
    }
}

@Composable
private fun FavoriteCategoryChip(
    icon: Int,
    text: String,
    count: Int,
    selected: Boolean,
    onClick: () -> Unit
) {
    val ice = CryoGlassColors.Ice
    val aurora = CryoGlassColors.Aurora
    val frost = CryoGlassColors.Frost
    val shape = RoundedCornerShape(12.dp)
    val fg = if (selected) CryoGlassColors.Deep else frost
    Row(
        modifier = Modifier
            .clip(shape)
            .then(
                if (selected) Modifier.background(Brush.horizontalGradient(listOf(ice, aurora)))
                else Modifier
                    .background(CryoGlassColors.Deep.copy(alpha = 0.45f))
                    .border(1.dp, ice.copy(alpha = 0.35f), shape)
            )
            .clickable(onClick = onClick)
            .alpha(if (count == 0 && !selected) 0.55f else 1f)
            .padding(start = 10.dp, end = 6.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        Icon(
            modifier = Modifier.size(16.dp),
            painter = painterResource(icon),
            contentDescription = null,
            tint = if (selected) fg else ice
        )
        Text(
            text = text,
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
            color = fg,
            maxLines = 1
        )
        Box(
            modifier = Modifier
                .clip(RoundedCornerShape(50))
                .background(if (selected) CryoGlassColors.Deep.copy(alpha = 0.85f) else ice.copy(alpha = 0.16f))
                .padding(horizontal = 6.dp, vertical = 1.dp)
        ) {
            Text(
                text = count.toString(),
                style = TextStyle(fontFamily = CryoTagFont, fontWeight = FontWeight.Bold, fontSize = 10.sp),
                color = if (selected) ice else frost
            )
        }
    }
}

@Composable
private fun FavoritesEmpty(modifier: Modifier = Modifier) {
    Column(
        modifier = modifier.padding(horizontal = 24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Box(
            modifier = Modifier
                .size(88.dp)
                .clip(CircleShape)
                .background(
                    Brush.radialGradient(listOf(FavoriteHeart.copy(alpha = 0.35f), Color.Transparent))
                )
                .border(1.5.dp, Brush.linearGradient(listOf(CryoGlassColors.Ice, FavoriteHeart)), CircleShape),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                modifier = Modifier.size(42.dp),
                painter = painterResource(R.drawable.ic_favorite_outlined),
                contentDescription = null,
                tint = FavoriteHeart
            )
        }
        Text(
            text = stringResource(R.string.favorites_empty),
            style = MaterialTheme.typography.bodyMedium,
            color = CryoGlassColors.Frost,
            textAlign = TextAlign.Center
        )
    }
}

@Composable
private fun FavoritesFilter(
    modifier: Modifier = Modifier,
    viewModel: FavoritesScreenViewModel
) {
    val density = LocalDensity.current
    val panelShape = remember(density) {
        with(density) { cryoTacticalPanelShape(false, 20.dp.toPx(), 10.dp.toPx()) }
    }
    LazyColumn(
        modifier = modifier
            .padding(top = 12.dp, end = 12.dp, bottom = 12.dp)
            .discoverGlass(28.dp, strong = true),
        contentPadding = PaddingValues(start = 12.dp, top = 14.dp, end = 12.dp, bottom = 14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        //名称搜索，直接从数据池过滤，无需主动触发
        item {
            OwnOutlinedTextField(
                modifier = Modifier.fillMaxWidth(),
                value = viewModel.searchName,
                onValueChange = { viewModel.searchName = it },
                singleLine = true,
                label = {
                    Text(text = stringResource(R.string.download_assets_filter_search_name))
                },
                trailingIcon = {
                    Icon(
                        painter = painterResource(R.drawable.ic_search),
                        contentDescription = stringResource(R.string.generic_search)
                    )
                },
                shape = MaterialTheme.shapes.large
            )
        }

        //目标平台过滤
        item {
            FilterListLayout(
                modifier = Modifier.fillMaxWidth(),
                items = listOf<Platform?>(null) + Platform.available,
                selectionMode = FilterSelectionMode.Single,
                selectedItems = listOf(viewModel.platformFilter),
                onSelectionChange = { new ->
                    val value = new.firstOrNull()
                    if (value != viewModel.platformFilter) {
                        viewModel.platformFilter = value
                    }
                },
                getItemLabel = { item ->
                    item?.displayName ?: stringResource(R.string.generic_all)
                },
                title = stringResource(R.string.download_assets_filter_search_platform),
                cancelable = false
            )
        }

        //排序方式过滤
        item {
            FilterListLayout(
                modifier = Modifier.fillMaxWidth(),
                items = FavoriteSortBy.entries,
                selectionMode = FilterSelectionMode.Single,
                selectedItems = listOf(viewModel.sortBy),
                onSelectionChange = { new ->
                    new.firstOrNull()?.takeIf { it != viewModel.sortBy }?.let { value ->
                        viewModel.sortBy = value
                    }
                },
                getItemLabel = { item ->
                    stringResource(
                        when (item) {
                            FavoriteSortBy.FOLLOW_TIME -> R.string.favorites_sort_follow_time
                            FavoriteSortBy.TITLE -> R.string.favorites_sort_title
                        }
                    )
                },
                title = stringResource(R.string.sort_by),
                cancelable = false
            )
        }

        //模组加载器，仅模组、整合包分类提供
        val enableModLoader = viewModel.category == PlatformClasses.MOD ||
                viewModel.category == PlatformClasses.MOD_PACK
        if (enableModLoader) {
            item {
                FilterListLayout(
                    modifier = Modifier.fillMaxWidth(),
                    items = favoriteModLoaderFilters,
                    selectionMode = FilterSelectionMode.Multiple,
                    selectedItems = viewModel.modloaderFilter,
                    onSelectionChange = { new ->
                        viewModel.modloaderFilter = new
                    },
                    getItemLabel = { item ->
                        item.getDisplayName()
                    },
                    title = stringResource(R.string.download_assets_filter_modloader)
                )
            }
        }
    }
}
