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

package com.russoviller.cryogenic.ui.screens.content.download.assets.download

import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.discoverGlass
import com.russoviller.cryogenic.ui.components.cryoBackground

import com.russoviller.cryogenic.ui.components.cryoTacticalBackdrop
import com.russoviller.cryogenic.ui.components.cryoFillFactor
import com.russoviller.cryogenic.ui.components.cryoGradient
import com.russoviller.cryogenic.ui.components.cryoGlow
import com.russoviller.cryogenic.ui.components.cryoGlass
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import androidx.compose.ui.res.painterResource
import androidx.compose.material3.Icon
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.alpha
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.clickable
import androidx.compose.foundation.border
import androidx.compose.foundation.background
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LinearWavyProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.russoviller.cryogenic.R
import com.russoviller.cryogenic.game.download.assets.favorites.FavoriteProjectsRepository
import com.russoviller.cryogenic.game.download.assets.platform.Platform
import com.russoviller.cryogenic.game.download.assets.platform.PlatformClasses
import com.russoviller.cryogenic.game.download.assets.platform.PlatformProject
import com.russoviller.cryogenic.game.download.assets.platform.PlatformVersion
import com.russoviller.cryogenic.game.download.assets.platform.cacheKey
import com.russoviller.cryogenic.game.download.assets.platform.getProject
import com.russoviller.cryogenic.game.download.assets.platform.getVersionById
import com.russoviller.cryogenic.game.download.assets.platform.getVersions
import com.russoviller.cryogenic.game.download.assets.platform.isAllNull
import com.russoviller.cryogenic.game.download.assets.utils.getMcmodTitle
import com.russoviller.cryogenic.game.download.assets.utils.getTranslations
import com.russoviller.cryogenic.game.version.mod.InstalledMod
import com.russoviller.cryogenic.game.versioninfo.filterRelease
import com.russoviller.cryogenic.ui.AndroidStringText
import com.russoviller.cryogenic.ui.androidText
import com.russoviller.cryogenic.ui.base.BaseScreen
import com.russoviller.cryogenic.ui.components.AnimatedDirection
import com.russoviller.cryogenic.ui.components.BackgroundCard
import com.russoviller.cryogenic.ui.components.CheckChip
import com.russoviller.cryogenic.ui.components.ScalingLabel
import com.russoviller.cryogenic.ui.components.ShimmerBox
import com.russoviller.cryogenic.ui.components.SimpleTextInputField
import com.russoviller.cryogenic.ui.components.animated
import com.russoviller.cryogenic.ui.components.rememberAnimatedContext
import com.russoviller.cryogenic.ui.screens.NestedNavKey
import com.russoviller.cryogenic.ui.screens.NormalNavKey
import com.russoviller.cryogenic.ui.screens.TitledNavKey
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.AssetsIcon
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.AssetsVersionItemLayout
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.ClassesIdentifier
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.DependencyEntry
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.DownloadAssetsState
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.DownloadAssetsVersionLoading
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.FavoriteIdentifier
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.ProjectUrlsContent
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.ScreenshotItemLayout
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.VersionInfoMap
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.initAll
import com.russoviller.cryogenic.ui.screens.content.download.assets.elements.mapWithVersions
import com.russoviller.cryogenic.ui.theme.onCardColor
import com.russoviller.cryogenic.viewmodel.EventViewModel
import io.ktor.client.plugins.ClientRequestException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Semaphore
import kotlinx.coroutines.sync.withPermit
import org.jackhuang.hmcl.addon.AddonProjectInfo
import kotlin.time.Duration.Companion.milliseconds

private class DownloadScreenViewModel(
    private val platform: Platform,
    private val projectId: String,
    initialClasses: PlatformClasses
): ViewModel() {
    /**
     * 资源类型，优先使用项目详情返回的准确类型
     */
    var classes by mutableStateOf(initialClasses)
        private set

    //版本
    private var _versionsList by mutableStateOf<List<VersionInfoMap>>(emptyList())
    //未经映射的原始版本数据，类型修正后用于重新映射
    private var rawVersions: List<PlatformVersion> = emptyList()
    var versionsResult by mutableStateOf<DownloadAssetsState<List<VersionInfoMap>>>(DownloadAssetsState.Getting())
    var versionsLoading by mutableStateOf<DownloadAssetsVersionLoading>(DownloadAssetsVersionLoading.None)
        private set

    var showOnlyMCRelease by mutableStateOf(true)
    var searchMCVersion by mutableStateOf("")

    fun filterWith(
        showOnlyMCRelease: Boolean = this.showOnlyMCRelease,
        searchMCVersion: String = this.searchMCVersion
    ) {
        this.showOnlyMCRelease = showOnlyMCRelease
        this.searchMCVersion = searchMCVersion
        viewModelScope.launch {
            versionsLoading = DownloadAssetsVersionLoading.None
            val infos = _versionsList.filterInfos()
            versionsResult = DownloadAssetsState.Success(infos)
        }
    }

    private fun List<VersionInfoMap>.filterInfos(): List<VersionInfoMap> {
        return filter { info ->
            (!showOnlyMCRelease || filterRelease(info.gameVersion)) &&
                    (searchMCVersion.isEmpty() || info.gameVersion.contains(searchMCVersion, true))
        }
    }

    /**
     * 类型修正后，使用原始版本数据重新映射版本列表
     */
    private fun remapVersions() {
        if (rawVersions.isEmpty()) return
        _versionsList = rawVersions.mapWithVersions(classes)
        versionsResult = DownloadAssetsState.Success(_versionsList.filterInfos())
    }

    fun getVersions() {
        viewModelScope.launch {
            versionsResult = DownloadAssetsState.Getting()
            //重新加载时重试此前获取失败的依赖项目
            failedDependencyProjects.clear()
            if (platform == Platform.CURSEFORGE) {
                versionsLoading = DownloadAssetsVersionLoading.StartLoadPage
            }

            getVersions(
                projectID = projectId,
                platform = platform,
                pageCallback = { chunk, page ->
                    versionsLoading = DownloadAssetsVersionLoading.LoadingPage(chunk, page)
                },
                onSuccess = { result ->
                    val versions: List<PlatformVersion> = result.initAll(projectId)
                    rawVersions = versions

                    //版本列表先行展示，依赖项目信息改为后台缓存，不再阻塞列表加载
                    _versionsList = versions.mapWithVersions(classes)
                    versionsResult = DownloadAssetsState.Success(_versionsList.filterInfos())
                    versionsLoading = DownloadAssetsVersionLoading.None

                    if (classes == PlatformClasses.MOD_PACK) return@getVersions
                    val dependencies = versions
                        .flatMap { it.platformDependencies() }
                        .distinctBy { it.cacheKey() }
                    if (dependencies.isEmpty()) return@getVersions

                    viewModelScope.launch {
                        val semaphore = Semaphore(8)
                        dependencies.map { dependency ->
                            async {
                                semaphore.withPermit {
                                    cacheDependencyProject(
                                        platform = dependency.platform,
                                        dependency = dependency
                                    )
                                }
                            }
                        }.awaitAll()
                    }
                },
                onError = {
                    versionsResult = it
                    versionsLoading = DownloadAssetsVersionLoading.None
                }
            )
        }
    }

    //项目信息
    var projectResult by mutableStateOf<DownloadAssetsState<Pair<PlatformProject, AddonProjectInfo?>>>(DownloadAssetsState.Getting())

    fun getProject() {
        viewModelScope.launch {
            projectResult = DownloadAssetsState.Getting()
            getProject(
                projectID = projectId,
                platform = platform,
                onSuccess = { result ->
                    //以项目详情返回的类型为准
                    val accurateClasses = result.platformClasses(classes)
                    if (accurateClasses != classes) {
                        classes = accurateClasses
                        remapVersions()
                    }
                    val mcmod = classes.getTranslations()?.getInfoByCurseForgeId(result.platformSlug())
                    projectResult = DownloadAssetsState.Success(Pair(result, mcmod))
                },
                onError = { state, _ ->
                    projectResult = state
                }
            )
        }
    }

    //缓存依赖项目
    val cachedDependencyProject = mutableStateMapOf<String, PlatformProject>()
    //该依赖项目未找到，但是多个版本同时依赖这个不存在的项目
    //就会进行很多次无效的访问，非常耗时
    //需要记录不存在的依赖项目的id，避免下次继续获取
    val notFoundDependencyProjects = mutableStateListOf<String>()
    //依赖项目信息获取失败，在对话框里展示占位项
    val failedDependencyProjects = mutableStateListOf<String>()

    /**
     * 缓存依赖项目
     */
    private suspend fun cacheDependencyProject(
        platform: Platform,
        dependency: PlatformVersion.PlatformDependency
    ) {
        val key = dependency.cacheKey()
        if (notFoundDependencyProjects.contains(key) || cachedDependencyProject.containsKey(key)) return

        try {
            val projectId = dependency.projectId ?: run {
                //依赖只标注了精确版本，先通过版本反查其所属项目
                getVersionById(
                    versionId = dependency.versionId
                        ?: error("The dependency does not provide a project id or a version id."),
                    platform = platform,
                    printLog = false
                ).platformProjectId()
            }
            getProject<PlatformProject>(
                projectID = projectId,
                platform = platform,
                onSuccess = { result ->
                    cachedDependencyProject[key] = result
                },
                onError = { _, e ->
                    if (e.isNotFound()) {
                        notFoundDependencyProjects.add(key)
                    } else {
                        if (!failedDependencyProjects.contains(key)) failedDependencyProjects.add(key)
                    }
                }
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: Throwable) {
            if (e.isNotFound()) {
                notFoundDependencyProjects.add(key)
            } else {
                if (!failedDependencyProjects.contains(key)) failedDependencyProjects.add(key)
            }
        }
    }

    init {
        //初始化后，获取项目、版本信息
        getVersions()
        getProject()
    }

    override fun onCleared() {
        viewModelScope.cancel()
    }
}

/**
 * 平台的接口是否返回了未找到
 */
private fun Throwable.isNotFound(): Boolean =
    this is ClientRequestException && response.status.value == 404

@Composable
private fun rememberDownloadAssetsViewModel(
    key: NormalNavKey.DownloadAssets
): DownloadScreenViewModel {
    return viewModel(
        key = key.toString()
    ) {
        DownloadScreenViewModel(
            platform = key.platform,
            projectId = key.projectId,
            initialClasses = key.classes
        )
    }
}

/**
 * @param parentScreenKey 父屏幕Key
 * @param parentCurrentKey 父屏幕当前Key
 * @param currentKey 当前的Key
 * @param installedChecker 查询版本本地是否已安装，null 则不进行已安装标注
 */
@Composable
fun DownloadAssetsScreen(
    mainScreenKey: TitledNavKey?,
    parentScreenKey: TitledNavKey,
    parentCurrentKey: TitledNavKey?,
    currentKey: TitledNavKey?,
    key: NormalNavKey.DownloadAssets,
    eventViewModel: EventViewModel,
    onItemClicked: (PlatformClasses, PlatformVersion, iconUrl: String?, deps: List<DependencyEntry>) -> Unit,
    nestedNavKeyClass: Class<out TitledNavKey>? = null,
    versionsUIWeight: Float = 6.5f,
    projectUIWeight: Float = 3.5f,
    installedChecker: ((PlatformVersion) -> InstalledMod?)? = null,
) {
    val viewModel: DownloadScreenViewModel = rememberDownloadAssetsViewModel(key)

    BaseScreen(
        levels1 = listOf(
            Pair(nestedNavKeyClass ?: NestedNavKey.Download::class.java, mainScreenKey)
        ),
        Triple(parentScreenKey, parentCurrentKey, false),
        Triple(key, currentKey, false),
    ) { isVisible ->
        Row(
            modifier = Modifier.fillMaxSize()
        ) {
            val projectCtx = rememberAnimatedContext(isVisible = isVisible)
            val density = androidx.compose.ui.platform.LocalDensity.current
            val panelShape = remember(density) {
                with(density) { com.russoviller.cryogenic.ui.components.cryoTacticalPanelShape(true, 22.dp.toPx(), 12.dp.toPx()) }
            }
            ProjectInfo(
                modifier = Modifier
                    .weight(projectUIWeight)
                    .fillMaxHeight()
                    .animated(projectCtx, from = AnimatedDirection.Left)
                    .padding(start = 12.dp, top = 12.dp, bottom = 12.dp)
                    .discoverGlass(28.dp, strong = true),
                projectResult = viewModel.projectResult,
                platform = key.platform,
                projectId = key.projectId,
                classes = viewModel.classes,
                onReload = { viewModel.getProject() },
                openLink = { url ->
                    eventViewModel.sendEvent(EventViewModel.Event.OpenLink(url))
                }
            )

            val versionCtx = rememberAnimatedContext(isVisible = isVisible)
            Versions(
                modifier = Modifier
                    .weight(versionsUIWeight)
                    .fillMaxHeight()
                    .animated(versionCtx, from = AnimatedDirection.Right),
                viewModel = viewModel,
                installedChecker = installedChecker,
                onReload = { viewModel.getVersions() },
                onItemClicked = { version ->
                    val deps = version.platformDependencies().mapNotNull { dep ->
                        val key = dep.cacheKey()
                        val project = viewModel.cachedDependencyProject[key]
                        when {
                            project != null -> DependencyEntry(dep, project)
                            viewModel.notFoundDependencyProjects.contains(key) ->
                                DependencyEntry(dep, null, notFound = true)
                            viewModel.failedDependencyProjects.contains(key) ->
                                DependencyEntry(dep, null)
                            else -> null
                        }
                    }
                    //sem ícone na chave (aba Otimização, ID, favoritos): usa o ícone do projeto carregado
                    val iconUrl = key.iconUrl?.takeIf { it.isNotBlank() }
                        ?: (viewModel.projectResult as? DownloadAssetsState.Success)?.result?.first
                            ?.let { runCatching { it.platformIconUrl() }.getOrNull() }
                    onItemClicked(viewModel.classes, version, iconUrl, deps)
                },
            )
        }
    }
}

/**
 * 所有版本列表
 */
@Composable
private fun Versions(
    modifier: Modifier = Modifier,
    viewModel: DownloadScreenViewModel,
    installedChecker: ((PlatformVersion) -> InstalledMod?)? = null,
    onReload: () -> Unit = {},
    onItemClicked: (PlatformVersion) -> Unit = {}
) {
    when (val versions = viewModel.versionsResult) {
        is DownloadAssetsState.Getting -> {
            Box(
                modifier.padding(all = 12.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Column(
                        modifier = Modifier.animateContentSize()
                    ) {
                        when (val state = viewModel.versionsLoading) {
                            is DownloadAssetsVersionLoading.None -> {}
                            is DownloadAssetsVersionLoading.StartLoadPage -> {
                                Text(
                                    text = stringResource(R.string.download_assets_loading_page_data),
                                    style = MaterialTheme.typography.labelMedium,
                                    color = MaterialTheme.colorScheme.onSurface,
                                    textAlign = TextAlign.Center
                                )
                            }
                            is DownloadAssetsVersionLoading.LoadingPage -> {
                                Text(
                                    text = stringResource(R.string.download_assets_loaded_chunk_page, state.chunk, state.page),
                                    style = MaterialTheme.typography.labelMedium,
                                    color = MaterialTheme.colorScheme.onSurface,
                                    textAlign = TextAlign.Center
                                )
                            }
                        }
                    }
                    LinearWavyProgressIndicator(
                        modifier = Modifier.width(168.dp),
                        wavelength = 32.dp
                    )
                }
            }
        }
        is DownloadAssetsState.Success -> {
            Column(modifier = modifier) {
                VersionsCapsule(
                    count = versions.result.size,
                    search = viewModel.searchMCVersion,
                    onSearch = { viewModel.filterWith(searchMCVersion = it) },
                    onlyRelease = viewModel.showOnlyMCRelease,
                    onToggleRelease = { viewModel.filterWith(showOnlyMCRelease = viewModel.showOnlyMCRelease.not()) }
                )

                val scrollState = rememberLazyListState()

                LaunchedEffect(Unit) {
                    delay(100L.milliseconds)
                    runCatching {
                        val result = versions.result
                        val index = versions.result.indexOfFirst { it.isAdapt }
                        if (index >= 0 && index < result.size) {
                            //自动滚动到适配的资源版本
                            scrollState.animateScrollToItem(index)
                        }
                    }
                }

                LazyColumn(
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(1f),
                    contentPadding = PaddingValues(start = 12.dp, end = 12.dp, top = 6.dp, bottom = 12.dp),
                    state = scrollState
                ) {
                    items(
                        items = versions.result,
                        key = { "${it.gameVersion}_${it.loader?.getDisplayName()}" }
                    ) { info ->
                        AssetsVersionItemLayout(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 5.dp),
                            infoMap = info,
                            installedChecker = installedChecker,
                            onItemClicked = onItemClicked
                        )
                    }
                }
            }
        }
        is DownloadAssetsState.Error -> {
            Box(modifier.padding(all = 12.dp)) {
                ScalingLabel(
                    modifier = Modifier.align(Alignment.Center),
                    text = {
                        AndroidStringText(
                            text = androidText(
                                R.string.download_assets_failed_to_get_versions,
                                versions.message
                            )
                        )
                    },
                    onClick = onReload
                )
            }
        }
    }
}

/**
 * 项目信息板块
 */
@Composable
internal fun ProjectInfo(
    modifier: Modifier = Modifier,
    projectResult: DownloadAssetsState<Pair<PlatformProject, AddonProjectInfo?>>,
    platform: Platform,
    projectId: String,
    classes: PlatformClasses,
    onReload: () -> Unit = {},
    openLink: (url: String) -> Unit = {}
) {
    val context = LocalContext.current
    Box(modifier = modifier) {
        Box(modifier = Modifier) {
            when (projectResult) {
                is DownloadAssetsState.Getting -> {
                    LazyColumn(
                        modifier = Modifier.fillMaxSize(),
                        contentPadding = PaddingValues(all = 12.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        //图标、标题、简介的骨架
                        item {
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 32.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                ShimmerBox(
                                    modifier = Modifier
                                        .clip(shape = RoundedCornerShape(10.dp))
                                        .size(72.dp)
                                )
                                Column(
                                    modifier = Modifier.padding(top = 8.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(8.dp)
                                ) {
                                    //标题
                                    ShimmerBox(
                                        modifier = Modifier
                                            .fillMaxWidth(0.6f)
                                            .height(20.dp)
                                            .clip(RoundedCornerShape(4.dp))
                                    )
                                    //简介
                                    ShimmerBox(
                                        modifier = Modifier
                                            .fillMaxWidth(0.9f)
                                            .height(16.dp)
                                            .clip(RoundedCornerShape(4.dp))
                                    )
                                }
                            }
                        }
                    }
                }
                is DownloadAssetsState.Success -> {
                    val (project, mcmod) = projectResult.result
                    //项目基本信息
                    val platform = remember { project.platform() }
                    val iconUrl = remember { project.platformIconUrl() }
                    val title = remember { project.platformTitle() }
                    val summary = remember { project.platformSummary() }
                    val urls = remember(classes) { project.platformUrls(classes) }
                    val screenshots = remember { project.platformScreenshots() }
                    val bannerUrl = remember { project.platformBannerUrl() }

                    val isFavorite = FavoriteProjectsRepository.isFavorite(platform, projectId)
                    LazyColumn(
                        modifier = Modifier.fillMaxSize(),
                        contentPadding = PaddingValues(all = 10.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp)
                    ) {
                        //capa: banner (ou o ícone gigante como marca d'água) e o ícone num anel de gelo
                        item {
                            DossierCover(
                                bannerUrl = bannerUrl,
                                iconUrl = iconUrl,
                                platform = platform
                            )
                        }
                        //nome, resumo, tipo e favorito
                        item {
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 6.dp),
                                verticalArrangement = Arrangement.spacedBy(6.dp)
                            ) {
                                Text(
                                    text = mcmod.getMcmodTitle(title, context),
                                    style = MaterialTheme.typography.titleLarge.copy(
                                        brush = Brush.horizontalGradient(listOf(Color.White, CryoGlassColors.Ice)),
                                        fontWeight = FontWeight.Black
                                    )
                                )
                                summary?.let { summary ->
                                    Text(
                                        text = summary,
                                        style = MaterialTheme.typography.bodySmall,
                                        color = CryoGlassColors.Frost.copy(alpha = 0.85f)
                                    )
                                }
                                Row(
                                    modifier = Modifier.padding(top = 4.dp),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    ClassesIdentifier(
                                        classes = classes,
                                        iconSize = 14.dp,
                                        textStyle = MaterialTheme.typography.labelMedium
                                    )
                                    FavoriteOrb(
                                        isFavorite = isFavorite,
                                        onClick = {
                                            if (isFavorite) FavoriteProjectsRepository.unfavorite(platform, projectId)
                                            else FavoriteProjectsRepository.favorite(project, classes)
                                        }
                                    )
                                }
                            }
                        }
                        //links como esferas
                        if (!urls.isAllNull()) {
                            item {
                                LinkOrbs(platform = platform, urls = urls, openLink = openLink)
                            }
                        }
                        //capturas de tela em carrossel
                        if (screenshots.isNotEmpty()) {
                            item {
                                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                    com.russoviller.cryogenic.ui.components.CryoSectionHeader(
                                        title = stringResource(R.string.download_assets_category_screenshot)
                                    )
                                    androidx.compose.foundation.lazy.LazyRow(
                                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                                    ) {
                                        items(screenshots) { screenshot ->
                                            ScreenshotItemLayout(
                                                modifier = Modifier.width(210.dp),
                                                screenshot = screenshot,
                                                shape = RoundedCornerShape(18.dp)
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                is DownloadAssetsState.Error -> {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(all = 12.dp)
                    ) {
                        ScalingLabel(
                            modifier = Modifier.align(Alignment.Center),
                            text = {
                                AndroidStringText(
                                    text = androidText(
                                        R.string.download_assets_failed_to_get_project,
                                        projectResult.message
                                    )
                                )
                            },
                            onClick = onReload
                        )
                    }
                }
            }

        }
    }
}

/** Capa do projeto: banner ou marca d'água do ícone, com o ícone num anel de gelo redondo. */
@Composable
private fun DossierCover(bannerUrl: String?, iconUrl: String?, platform: Platform) {
    val shape = RoundedCornerShape(26.dp)
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(150.dp)
            .clip(shape)
            .background(
                Brush.linearGradient(
                    listOf(CryoGlassColors.Ice.copy(alpha = 0.35f), CryoGlassColors.Navy.copy(alpha = 0.92f), CryoGlassColors.Aurora.copy(alpha = 0.3f))
                )
            )
            .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.35f), shape)
    ) {
        if (bannerUrl != null) {
            com.russoviller.cryogenic.ui.screens.content.download.assets.elements.DiscoverBanner(
                modifier = Modifier.fillMaxSize(),
                bannerUrl = bannerUrl,
                requestWidth = 1400,
                requestHeight = 420
            )
        } else {
            //sem banner: o próprio ícone, grande e inclinado, vira a arte da capa
            AssetsIcon(
                modifier = Modifier
                    .align(Alignment.CenterEnd)
                    .padding(end = 8.dp)
                    .rotate(-14f)
                    .alpha(0.22f)
                    .clip(RoundedCornerShape(30.dp)),
                size = 150.dp,
                iconUrl = iconUrl
            )
        }
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Brush.verticalGradient(listOf(Color.Transparent, CryoGlassColors.Deep.copy(alpha = 0.85f))))
        )
        //selo da plataforma
        Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(10.dp)
                .size(30.dp)
                .clip(CircleShape)
                .background(CryoGlassColors.Deep.copy(alpha = 0.75f))
                .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.5f), CircleShape),
            contentAlignment = Alignment.Center
        ) {
            androidx.compose.foundation.Image(
                modifier = Modifier.size(18.dp),
                painter = painterResource(
                    when (platform) {
                        Platform.CURSEFORGE -> R.drawable.img_platform_curseforge
                        Platform.MODRINTH -> R.drawable.img_platform_modrinth
                    }
                ),
                contentDescription = null
            )
        }
        Box(
            modifier = Modifier
                .align(Alignment.BottomStart)
                .padding(12.dp)
                .cryoGlow(44.dp, selected = true)
                .clip(CircleShape)
                .cryoBackground(cryoGradient())
                .padding(3.dp)
                .clip(CircleShape)
                .background(CryoGlassColors.Deep)
                .padding(5.dp)
        ) {
            AssetsIcon(
                modifier = Modifier.clip(CircleShape),
                size = 68.dp,
                iconUrl = iconUrl
            )
        }
    }
}

/** Favorito: esfera com coração (sem texto). */
@Composable
private fun FavoriteOrb(isFavorite: Boolean, onClick: () -> Unit) {
    val pink = Color(0xFFFF6FA5)
    Box(
        modifier = Modifier
            .size(32.dp)
            .clip(CircleShape)
            .background(if (isFavorite) pink else pink.copy(alpha = 0.12f))
            .border(1.dp, pink.copy(alpha = 0.8f), CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            modifier = Modifier.size(17.dp),
            painter = painterResource(if (isFavorite) R.drawable.ic_favorite_filled else R.drawable.ic_favorite_outlined),
            contentDescription = null,
            tint = if (isFavorite) Color.White else pink
        )
    }
}

/** Links do projeto como esferas com o nome embaixo. */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun LinkOrbs(
    platform: Platform,
    urls: com.russoviller.cryogenic.game.download.assets.platform.PlatformProject.Urls,
    openLink: (String) -> Unit
) {
    val links = buildList {
        urls.projectUrl?.takeIf { it.isNotBlank() }?.let {
            add(Triple(it, if (platform == Platform.CURSEFORGE) R.drawable.img_platform_curseforge else R.drawable.img_platform_modrinth, R.string.download_assets_project_link))
        }
        urls.sourceUrl?.takeIf { it.isNotBlank() }?.let { add(Triple(it, R.drawable.ic_code, R.string.download_assets_source_link)) }
        urls.issuesUrl?.takeIf { it.isNotBlank() }?.let { add(Triple(it, R.drawable.ic_chat_info, R.string.download_assets_issues_link)) }
        urls.wikiUrl?.takeIf { it.isNotBlank() }?.let { add(Triple(it, R.drawable.ic_import_contacts_outlined, R.string.download_assets_wiki_link)) }
    }
    if (links.isEmpty()) return
    androidx.compose.foundation.layout.FlowRow(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        links.forEach { (url, icon, label) ->
            Column(
                modifier = Modifier
                    .clip(RoundedCornerShape(20.dp))
                    .clickable { openLink(url) }
                    .padding(4.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(4.dp)
            ) {
                Box(
                    modifier = Modifier
                        .size(42.dp)
                        .clip(CircleShape)
                        .background(Brush.linearGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.22f), CryoGlassColors.Navy.copy(alpha = 0.8f))))
                        .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.55f), CircleShape),
                    contentAlignment = Alignment.Center
                ) {
                    Icon(
                        modifier = Modifier.size(20.dp),
                        painter = painterResource(icon),
                        contentDescription = null,
                        tint = if (icon == R.drawable.img_platform_curseforge || icon == R.drawable.img_platform_modrinth) Color.Unspecified else CryoGlassColors.Ice
                    )
                }
                Text(
                    text = stringResource(label),
                    style = MaterialTheme.typography.labelSmall,
                    color = CryoGlassColors.Frost.copy(alpha = 0.85f),
                    maxLines = 1
                )
            }
        }
    }
}

/** Cápsula do topo da lista de versões: contador, busca e o interruptor de lançamentos. */
@Composable
internal fun VersionsCapsule(
    count: Int,
    search: String,
    onSearch: (String) -> Unit,
    onlyRelease: Boolean,
    onToggleRelease: () -> Unit
) {
    //cápsula única: contador, busca e o interruptor de lançamentos
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(start = 12.dp, end = 12.dp, top = 12.dp)
            .clip(RoundedCornerShape(50))
            .background(
                Brush.horizontalGradient(
                    listOf(CryoGlassColors.Navy.copy(alpha = 0.82f), CryoGlassColors.Deep.copy(alpha = 0.86f))
                )
            )
            .border(1.dp, Brush.horizontalGradient(listOf(CryoGlassColors.Ice.copy(alpha = 0.7f), CryoGlassColors.Aurora.copy(alpha = 0.25f))), RoundedCornerShape(50))
            .padding(5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        Box(
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape)
                .cryoBackground(cryoGradient()),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = count.toString(),
                style = MaterialTheme.typography.titleSmall.copy(fontFamily = FontFamily.Monospace, shadow = null),
                fontWeight = FontWeight.Black,
                color = CryoGlassColors.Deep,
                maxLines = 1
            )
        }
        Row(
            modifier = Modifier
                .weight(1f)
                .padding(start = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Icon(
                modifier = Modifier.size(16.dp),
                painter = painterResource(R.drawable.ic_search),
                contentDescription = null,
                tint = CryoGlassColors.Ice
            )
            SimpleTextInputField(
                modifier = Modifier.weight(1f),
                value = search,
                onValueChange = onSearch,
                singleLine = true,
                textStyle = TextStyle(color = Color.White).copy(fontSize = 12.sp),
                hint = {
                    Text(
                        text = stringResource(R.string.download_assets_search_mc_versions),
                        style = TextStyle(color = CryoGlassColors.Frost.copy(alpha = 0.6f)).copy(fontSize = 12.sp),
                        maxLines = 1
                    )
                }
            )
        }
            Row(
            modifier = Modifier
                .clip(RoundedCornerShape(50))
                .clickable(onClick = onToggleRelease)
                .padding(horizontal = 8.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text(
                text = stringResource(R.string.download_assets_show_only_mc_release),
                style = MaterialTheme.typography.labelMedium.copy(shadow = null),
                fontWeight = FontWeight.Bold,
                color = if (onlyRelease) Color.White else CryoGlassColors.Frost.copy(alpha = 0.7f),
                maxLines = 1
            )
            //interruptor redondo próprio
            val knob by androidx.compose.animation.core.animateDpAsState(if (onlyRelease) 16.dp else 0.dp)
            Box(
                modifier = Modifier
                    .size(width = 36.dp, height = 20.dp)
                    .clip(RoundedCornerShape(50))
                    .then(
                        if (onlyRelease) Modifier.cryoBackground(cryoGradient())
                        else Modifier.background(CryoGlassColors.Ice.copy(alpha = 0.16f))
                    )
                    .border(1.dp, CryoGlassColors.Ice.copy(alpha = 0.6f), RoundedCornerShape(50))
                    .padding(2.dp)
            ) {
                Box(
                    modifier = Modifier
                        .padding(start = knob)
                        .size(16.dp)
                        .clip(CircleShape)
                        .background(if (onlyRelease) CryoGlassColors.Deep else CryoGlassColors.Frost)
                )
            }
        }
    }
}
