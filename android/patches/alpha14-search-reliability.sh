#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
JAVA="$ROOT/android/source/ZalithLauncher/src/main/java/com/movtery/zalithlauncher"

python3 - \
  "$ROOT/android/source/ZalithLauncher/build.gradle.kts" \
  "$JAVA/ui/fragment/download/resource/AbstractResourceDownloadFragment.kt" \
  "$JAVA/ui/fragment/download/resource/ModDownloadFragment.kt" \
  "$JAVA/feature/download/platform/curseforge/CurseForgeHelper.kt" \
  "$JAVA/utils/path/UrlManager.kt" <<'PY'
from pathlib import Path
import sys

build_path, abstract_path, mod_fragment_path, curse_path, url_path = map(Path, sys.argv[1:6])

def replace_once(source: str, old: str, new: str, label: str) -> str:
    if new in source and old not in source:
        return source
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"Expected exactly one {label}; found {count}.")
    return source.replace(old, new, 1)

# Treat an empty Actions secret as a missing CurseForge key.
build = build_path.read_text(encoding="utf-8")
build = replace_once(
    build,
    'System.getenv("CURSEFORGE_API_KEY") ?: run {',
    'System.getenv("CURSEFORGE_API_KEY")?.trim()?.takeIf { it.isNotEmpty() } ?: run {',
    "CurseForge key validation"
)
build_path.write_text(build, encoding="utf-8")

# Make every search-affecting control run a fresh query.
source = abstract_path.read_text(encoding="utf-8")
source = replace_once(
    source,
    "import android.os.Bundle\n",
    "import android.os.Bundle\nimport android.os.Handler\nimport android.os.Looper\n",
    "Android search handler imports"
)
source = replace_once(
    source,
    "    private var mCurrentPlatform: Platform = Platform.CURSEFORGE\n    private val mFilters: Filters = Filters()\n",
    """    private var mCurrentPlatform: Platform = recommendedPlatform
    private val mFilters: Filters = Filters()
    private val searchHandler = Handler(Looper.getMainLooper())
    private var searchGeneration = 0
    private var suppressFilterSearch = false
    private val searchDebounce = Runnable {
        if (!suppressFilterSearch && isAdded && view != null) search()
    }
""",
    "search state"
)
source = replace_once(
    source,
    """            override fun loadMoreResult() {
                mTaskInProgress?.let { return }
                mTaskInProgress = SelfReferencingFuture(SearchApiTask(mCurrentResult))
                    .startOnExecutor(TaskExecutors.getDefault())
            }""",
    """            override fun loadMoreResult() {
                mTaskInProgress?.let { return }
                mTaskInProgress = SelfReferencingFuture(SearchApiTask(mCurrentResult, searchGeneration))
                    .startOnExecutor(TaskExecutors.getDefault())
            }""",
    "load more generation"
)
source = replace_once(
    source,
    """                if (mCurrentPlatform == it) return@setSpinnerListener
                mCurrentPlatform = it
                search()""",
    """                if (mCurrentPlatform == it) return@setSpinnerListener
                mCurrentPlatform = it
                if (!suppressFilterSearch) search()""",
    "platform spinner suppression"
)
source = replace_once(
    source,
    """            nameEdit.doAfterTextChanged { text ->
                mFilters.name = text?.toString() ?: ""
            }
            nameEdit.setOnEditorActionListener { _, _, _ ->
                search()
                nameEdit.clearFocus()
                false
            }""",
    """            nameEdit.doAfterTextChanged { text ->
                mFilters.name = text?.toString() ?: ""
                searchHandler.removeCallbacks(searchDebounce)
                if (!suppressFilterSearch) searchHandler.postDelayed(searchDebounce, 400L)
            }
            nameEdit.setOnEditorActionListener { _, _, _ ->
                searchHandler.removeCallbacks(searchDebounce)
                search()
                nameEdit.clearFocus()
                true
            }""",
    "live mod search input"
)
source = replace_once(
    source,
    """                    override fun onVersionSelected(version: String?) {
                        selectedMcVersionView.text = version
                        mFilters.mcVersion = version
                        selectVersionDialog.dismiss()
                    }""",
    """                    override fun onVersionSelected(version: String?) {
                        selectedMcVersionView.text = version
                        if (mFilters.mcVersion != version) {
                            mFilters.mcVersion = version
                            if (!suppressFilterSearch) search()
                        }
                        selectVersionDialog.dismiss()
                    }""",
    "Minecraft version filter"
)
source = replace_once(
    source,
    """            selectedMcVersionView.setOnLongClickListener {
                selectedMcVersionView.text = null
                true
            }""",
    """            selectedMcVersionView.setOnLongClickListener {
                selectedMcVersionView.text = null
                mFilters.mcVersion = null
                if (!suppressFilterSearch) search()
                true
            }""",
    "Minecraft version filter reset"
)
source = replace_once(
    source,
    """            setSpinnerListener<Sort>(sortSpinner) { mFilters.sort = it }

            setSpinner(categorySpinner, mCategoryAdapter)
            setSpinnerListener<Category>(binding.categorySpinner) { mFilters.category = it }""",
    """            setSpinnerListener<Sort>(sortSpinner) {
                if (mFilters.sort != it) {
                    mFilters.sort = it
                    if (!suppressFilterSearch) search()
                }
            }

            setSpinner(categorySpinner, mCategoryAdapter)
            setSpinnerListener<Category>(binding.categorySpinner) {
                if (mFilters.category != it) {
                    mFilters.category = it
                    if (!suppressFilterSearch) search()
                }
            }""",
    "sort and category search filters"
)
source = replace_once(
    source,
    """                setSpinnerListener<ModLoader>(modloaderSpinner) {
                    mFilters.modloader = it.takeIf { loader -> loader != ModLoader.ALL }
                }""",
    """                setSpinnerListener<ModLoader>(modloaderSpinner) {
                    val selected = it.takeIf { loader -> loader != ModLoader.ALL }
                    if (mFilters.modloader != selected) {
                        mFilters.modloader = selected
                        if (!suppressFilterSearch) search()
                    }
                }""",
    "mod loader search filter"
)
source = replace_once(
    source,
    """            initSpinnerIndex()

            reset.setOnClickListener {
                nameEdit.setText("")
                initSpinnerIndex()
                binding.selectedMcVersionView.text = null
                mFilters.mcVersion = null
            }""",
    """            suppressFilterSearch = true
            initSpinnerIndex()
            mFilters.sort = Sort.RELEVANT
            mFilters.category = Category.ALL
            mFilters.modloader = null
            suppressFilterSearch = false

            reset.setOnClickListener {
                suppressFilterSearch = true
                nameEdit.setText("")
                initSpinnerIndex()
                mFilters.name = ""
                mFilters.sort = Sort.RELEVANT
                mFilters.category = Category.ALL
                mFilters.modloader = null
                binding.selectedMcVersionView.text = null
                mFilters.mcVersion = null
                suppressFilterSearch = false
                search()
            }""",
    "filter initialization and reset"
)
source = replace_once(
    source,
    """                ERROR_INTERNAL -> getString(R.string.download_search_failed)
                ERROR_PLATFORM_NOT_SUPPORTED -> getString(R.string.download_search_platform_not_supported)
                else -> getString(R.string.download_search_no_result)""",
    """                ERROR_INTERNAL -> getString(R.string.download_search_failed)
                ERROR_PLATFORM_NOT_SUPPORTED -> getString(R.string.download_search_platform_not_supported)
                ERROR_CURSEFORGE_API_KEY_MISSING -> "Для поиска на CurseForge нужен API-ключ. Добавь его в GitHub Secret CURSEFORGE_API_KEY и пересобери лаунчер. Modrinth доступен без ключа."
                else -> getString(R.string.download_search_no_result)""",
    "search error messages"
)
source = replace_once(
    source,
    """    private fun search() {
        setStatusText(false)
        setRecyclerView(false)
        setLoadingLayout(true)
        binding.recyclerView.scrollToPosition(0)

        if (mTaskInProgress != null) {
            mTaskInProgress!!.cancel(true)
            mTaskInProgress = null
        }
        this.mLastPage = false
        mTaskInProgress = SelfReferencingFuture(SearchApiTask(null))
            .startOnExecutor(TaskExecutors.getDefault())
    }""",
    """    private fun search() {
        if (!isAdded || view == null) return
        searchHandler.removeCallbacks(searchDebounce)
        setStatusText(false)
        setRecyclerView(false)
        setLoadingLayout(true)
        binding.recyclerView.scrollToPosition(0)

        searchGeneration += 1
        val generation = searchGeneration
        mTaskInProgress?.cancel(true)
        mTaskInProgress = null
        mCurrentResult = null
        mLastPage = false
        mInfoAdapter.setItems(MOD_ITEMS_EMPTY)
        mTaskInProgress = SelfReferencingFuture(SearchApiTask(null, generation))
            .startOnExecutor(TaskExecutors.getDefault())
    }""",
    "fresh search lifecycle"
)
source = replace_once(
    source,
    """    override fun onStop() {
        closeSpinner()
        super.onStop()
        EventBus.getDefault().unregister(this)
    }""",
    """    override fun onStop() {
        searchHandler.removeCallbacks(searchDebounce)
        closeSpinner()
        super.onStop()
        EventBus.getDefault().unregister(this)
    }

    override fun onDestroyView() {
        searchHandler.removeCallbacks(searchDebounce)
        searchGeneration += 1
        mTaskInProgress?.cancel(true)
        mTaskInProgress = null
        super.onDestroyView()
    }""",
    "search lifecycle cleanup"
)
source = replace_once(
    source,
    """    private inner class SearchApiTask(
        private val mPreviousResult: SearchResult?
    ) : SelfReferencingFuture.FutureInterface {""",
    """    private inner class SearchApiTask(
        private val mPreviousResult: SearchResult?,
        private val generation: Int
    ) : SelfReferencingFuture.FutureInterface {""",
    "search task generation argument"
)
source = replace_once(
    source,
    """                    if (myFuture.isCancelled) return@runInUIThread
                    mTaskInProgress = null""",
    """                    if (myFuture.isCancelled || generation != searchGeneration || !isAdded || view == null) return@runInUIThread
                    mTaskInProgress = null""",
    "success stale result guard"
)
source = replace_once(
    source,
    """                    if (generation != searchGeneration || !isAdded || view == null) return@runInUIThread
                    mTaskInProgress = null
                    mCurrentResult = null
                    mLastPage = true
                    mInfoAdapter.setItems(MOD_ITEMS_EMPTY)
                    Logging.e("SearchTask", Tools.printToString(e))
                    if (e is PlatformNotSupportedException) {
                        onSearchError(ERROR_PLATFORM_NOT_SUPPORTED)
                    } else {
                        onSearchError(ERROR_NO_RESULTS)
                    }""",
    """                    mTaskInProgress = null
                    mCurrentResult = null
                    mLastPage = true
                    mInfoAdapter.setItems(MOD_ITEMS_EMPTY)
                    Logging.e("SearchTask", Tools.printToString(e))
                    val missingCurseForgeKey = generateSequence(e) { it.cause }
                        .any { it.message?.contains("CURSEFORGE_API_KEY_MISSING") == true }
                    when {
                        e is PlatformNotSupportedException -> onSearchError(ERROR_PLATFORM_NOT_SUPPORTED)
                        missingCurseForgeKey -> onSearchError(ERROR_CURSEFORGE_API_KEY_MISSING)
                        else -> onSearchError(ERROR_INTERNAL)
                    }""",
    "search exception reporting"
)
source = replace_once(
    source,
    """        const val ERROR_PLATFORM_NOT_SUPPORTED: Int = 2
    }""",
    """        const val ERROR_PLATFORM_NOT_SUPPORTED: Int = 2
        const val ERROR_CURSEFORGE_API_KEY_MISSING: Int = 3
    }""",
    "CurseForge key error constant"
)
abstract_path.write_text(source, encoding="utf-8")

# Default the mod browser to Modrinth, while leaving CurseForge selectable.
mod_fragment = mod_fragment_path.read_text(encoding="utf-8")
mod_fragment = replace_once(
    mod_fragment,
    "import com.movtery.zalithlauncher.feature.download.enums.Classify\n",
    "import com.movtery.zalithlauncher.feature.download.enums.Classify\nimport com.movtery.zalithlauncher.feature.download.enums.Platform\n",
    "Modrinth platform import"
)
mod_fragment = replace_once(
    mod_fragment,
    """    CategoryUtils.getModCategory(),
    true
) {""",
    """    CategoryUtils.getModCategory(),
    true,
    Platform.MODRINTH
) {""",
    "Modrinth default mod search platform"
)
mod_fragment_path.write_text(mod_fragment, encoding="utf-8")

# Surface a missing CurseForge API key instead of showing an empty result.
curse = curse_path.read_text(encoding="utf-8")
curse = replace_once(
    curse,
    "import com.movtery.zalithlauncher.R\n",
    "import com.movtery.zalithlauncher.R\nimport com.movtery.zalithlauncher.InfoDistributor\n",
    "CurseForge key import"
)
curse = replace_once(
    curse,
    """class CurseForgeHelper : AbstractPlatformHelper(PlatformUtils.createCurseForgeApi()) {
    override fun copy(): AbstractPlatformHelper {""",
    """class CurseForgeHelper : AbstractPlatformHelper(PlatformUtils.createCurseForgeApi()) {
    private fun requireApiKey() {
        val key = InfoDistributor.CURSEFORGE_API_KEY.trim()
        if (key.isEmpty() || key == "DUMMY") {
            throw IllegalStateException("CURSEFORGE_API_KEY_MISSING")
        }
    }

    override fun copy(): AbstractPlatformHelper {""",
    "CurseForge key guard"
)
for method in [
    "return CurseForgeModHelper.modLikeSearch(api, lastResult, filters, CURSEFORGE_MOD_CLASS_ID, Classify.MOD)",
    "return CurseForgeModHelper.modLikeSearch(api, lastResult, filters, CURSEFORGE_MODPACK_CLASS_ID, Classify.MODPACK)",
    "return CurseForgeCommonUtils.getResults(api, lastResult, filters, 12, Classify.RESOURCE_PACK)",
    "return CurseForgeCommonUtils.getResults(api, lastResult, filters, 17, Classify.WORLD)",
    "return CurseForgeCommonUtils.getResults(api, lastResult, filters, 6552, Classify.SHADER_PACK)"
]:
    curse = replace_once(curse, method, "requireApiKey()\n        " + method, "CurseForge search key check")
curse_path.write_text(curse, encoding="utf-8")

# Use a clearly identifying project User-Agent for Modrinth API requests.
url_source = url_path.read_text(encoding="utf-8")
url_source = replace_once(
    url_source,
    'private const val URL_USER_AGENT: String = "${InfoDistributor.LAUNCHER_NAME}/${BuildConfig.VERSION_NAME}"',
    'private const val URL_USER_AGENT: String = "NaLunedeveloper/Moon-Launcher/${BuildConfig.VERSION_NAME} (https://moon-launcher.pages.dev)"',
    "identifying Modrinth User-Agent"
)
url_path.write_text(url_source, encoding="utf-8")

print("Alpha 14 mod search, automatic filters, explicit CurseForge key status and Modrinth User-Agent installed.")
PY

echo "Moon Alpha 14 search reliability patch applied."
