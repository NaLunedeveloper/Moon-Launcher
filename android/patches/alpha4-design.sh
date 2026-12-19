#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
LAYOUT="$MODULE/src/main/res/layout/fragment_launcher.xml"
DRAWABLE="$MODULE/src/main/res/drawable"
mkdir -p "$DRAWABLE"

# Alpha 4 shared visual language: deep cosmic surfaces, low-contrast borders,
# restrained gradients, and readable contrast on compact landscape displays.
cat > "$DRAWABLE/moon_menu_item.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
    android:color="#557F72C9">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="13dp" />
            <solid android:color="#17152B" />
            <stroke android:width="1dp" android:color="#383052" />
        </shape>
    </item>
</ripple>
XML

cat > "$DRAWABLE/moon_home_panel.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <corners android:radius="18dp" />
    <gradient
        android:angle="0"
        android:startColor="#29224D"
        android:centerColor="#1B1938"
        android:endColor="#12162C" />
    <stroke android:width="1dp" android:color="#5B4D83" />
</shape>
XML

cat > "$DRAWABLE/moon_play_button.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
    android:color="#99FFFFFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="14dp" />
            <gradient
                android:angle="0"
                android:startColor="#7554D8"
                android:centerColor="#6354CC"
                android:endColor="#3D66C8" />
            <stroke android:width="1dp" android:color="#9F8BEA" />
        </shape>
    </item>
</ripple>
XML

python3 - "$LAYOUT" <<'PY'
from pathlib import Path
import re
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

menu_ids = {
    "about_button",
    "custom_control_button",
    "open_main_dir_button",
    "install_jar_button",
    "share_logs_button",
}
tag_pattern = re.compile(
    r'<com\.movtery\.zalithlauncher\.ui\.layout\.AnimRelativeLayout\b[^>]*>',
    re.S,
)

seen = set()
def update_tag(match):
    tag = match.group(0)
    found = re.search(r'android:id="@\+id/([^"]+)"', tag)
    if not found or found.group(1) not in menu_ids:
        return tag
    name = found.group(1)
    seen.add(name)

    tag = re.sub(
        r'android:background="@drawable/[^"]+"',
        'android:background="@drawable/moon_menu_item"',
        tag,
        count=1,
    )
    tag = re.sub(
        r'android:layout_marginTop="@dimen/_12sdp"',
        'android:layout_marginTop="@dimen/_8sdp"',
        tag,
        count=1,
    )
    tag = re.sub(
        r'android:translationZ="[^"]+"',
        'android:translationZ="0dp"',
        tag,
        count=1,
    )
    tag = re.sub(
        r'android:paddingVertical="@dimen/_12sdp"',
        'android:paddingVertical="@dimen/_10sdp"',
        tag,
        count=1,
    )
    return tag

text = tag_pattern.sub(update_tag, text)
missing = menu_ids - seen
if missing:
    raise SystemExit("Could not locate Alpha 4 menu cards: " + ", ".join(sorted(missing)))

# Keep the existing binding IDs and account/version/play flows untouched.
if 'android:id="@+id/moon_home_brand"' not in text:
    raise SystemExit("Moon home brand card is missing; refusing to alter an unexpected layout.")
if 'android:id="@+id/play_button"\n                    android:background="@drawable/moon_play_button"' not in text:
    old = 'android:id="@+id/play_button"'
    if text.count(old) != 1:
        raise SystemExit("Could not locate the main play button.")
    text = text.replace(
        old,
        old + '\n                    android:background="@drawable/moon_play_button"',
        1,
    )

path.write_text(text, encoding="utf-8")
print("Moon Launcher Alpha 4 home surfaces and menu cards applied.")
PY

# Reduce repeated list-copy work, avoid unnecessary list animations, cache version
# artwork, and use an adaptive initial Java heap without changing the user Xmx cap.
python3 - "$MODULE/src/main/java/com/movtery/zalithlauncher/feature/version/VersionsManager.kt" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

old = "import java.util.concurrent.CopyOnWriteArrayList\n"
if old in text:
    text = text.replace(old, "", 1)

old = """    private val versions = CopyOnWriteArrayList<Version>()
"""
new = """    // Version refreshes build a complete snapshot on Dispatchers.IO. A normal
    // ArrayList avoids CopyOnWriteArrayList's O(n) array copy on every add().
    private val versions = ArrayList<Version>()
    private val versionsLock = Any()
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate VersionsManager collection declaration.")

old = """    private var isRefreshing: Boolean = false
"""
new = """    @Volatile
    private var isRefreshing: Boolean = false
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate VersionsManager refresh state.")

old = """    fun getVersions() = versions.toList()
"""
new = """    fun getVersions(): List<Version> = synchronized(versionsLock) {
        versions.toList()
    }
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate getVersions().")

old = """        versions.clear()

        val versionsHome: String = ProfilePathHome.getVersionsHome()
        File(versionsHome).listFiles()?.forEach { versionFile ->
            runCatching {
                processVersionFile(versionsHome, versionFile, refreshVersionInfo)
            }
        }

        versions.sortWith { o1, o2 ->
            var sort = -SortStrings.compareClassVersions(
                o1.getVersionInfo()?.minecraftVersion ?: o1.getVersionName(),
                o2.getVersionInfo()?.minecraftVersion ?: o2.getVersionName()
            )
            if (sort == 0) sort = SortStrings.compareChar(o1.getVersionName(), o2.getVersionName())
            sort
        }
"""
new = """        synchronized(versionsLock) {
            versions.clear()

            val versionsHome: String = ProfilePathHome.getVersionsHome()
            File(versionsHome).listFiles()?.forEach { versionFile ->
                runCatching {
                    processVersionFile(versionsHome, versionFile, refreshVersionInfo)
                }
            }

            versions.sortWith { o1, o2 ->
                var sort = -SortStrings.compareClassVersions(
                    o1.getVersionInfo()?.minecraftVersion ?: o1.getVersionName(),
                    o2.getVersionInfo()?.minecraftVersion ?: o2.getVersionName()
                )
                if (sort == 0) sort = SortStrings.compareChar(o1.getVersionName(), o2.getVersionName())
                sort
            }
        }
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not safely wrap VersionsManager refresh mutation.")

old = """    fun checkVersionExistsByName(versionName: String?) =
        versionName?.let { name -> versions.any { it.getVersionName() == name } } ?: false
"""
new = """    fun checkVersionExistsByName(versionName: String?) =
        versionName?.let { name ->
            synchronized(versionsLock) { versions.any { it.getVersionName() == name } }
        } ?: false
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate checkVersionExistsByName().")

old = """        if (versions.isEmpty()) return null

        fun returnVersionByFirst(): Version? {
            return versions.find { it.isValid() }?.apply {
"""
new = """        if (getVersions().isEmpty()) return null

        fun returnVersionByFirst(): Version? {
            return getVersions().find { it.isValid() }?.apply {
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate getCurrentVersion() collection reads.")

old = """        name?.let { versionName ->
            return versions.find { it.getVersionName() == versionName }?.takeIf { it.isValid() }
        }
"""
new = """        name?.let { versionName ->
            return synchronized(versionsLock) {
                versions.find { it.getVersionName() == versionName }?.takeIf { it.isValid() }
            }
        }
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate getVersion() collection read.")

if "import java.util.concurrent.CopyOnWriteArrayList" in text or "CopyOnWriteArrayList<Version>" in text:
    raise SystemExit("Unexpected copy-on-write version collection remains.")
path.write_text(text, encoding="utf-8")
print("Version indexing now uses a locked ArrayList snapshot.")
PY

python3 - "$MODULE/src/main/java/com/movtery/zalithlauncher/feature/version/utils/VersionIconUtils.kt" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
old = """                Glide.with(imageView)
                    .load(icon)
                    .diskCacheStrategy(DiskCacheStrategy.NONE)
                    .skipMemoryCache(true)
                    .into(imageView)
"""
new = """                Glide.with(imageView)
                    .load(icon)
                    // Reuse decoded custom icons while scrolling the version list.
                    .diskCacheStrategy(DiskCacheStrategy.AUTOMATIC)
                    .into(imageView)
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate custom version icon Glide request.")
path.write_text(text, encoding="utf-8")
print("Version artwork now uses Glide memory/disk caching.")
PY

python3 - "$MODULE/src/main/java/com/movtery/zalithlauncher/ui/fragment/VersionsListFragment.kt" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

old = """            versions.apply {
                layoutAnimation = LayoutAnimationController(
                    AnimationUtils.loadAnimation(view.context, R.anim.fade_downwards)
                )
                layoutManager = LinearLayoutManager(requireContext())
                this.adapter = versionsAdapter
            }
"""
new = """            versions.apply {
                setHasFixedSize(true)
                setItemViewCacheSize(6)
                itemAnimator = null
                layoutManager = LinearLayoutManager(requireContext())
                this.adapter = versionsAdapter
            }
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate versions RecyclerView setup.")

old = """            binding.versions.scheduleLayoutAnimation()
"""
if old in text:
    text = text.replace(old, "", 1)

path.write_text(text, encoding="utf-8")
print("Version list avoids repeated full-list animations and keeps a small view cache.")
PY

python3 - "$MODULE/src/main/java/net/kdt/pojavlaunch/utils/JREUtils.java" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
old = """        userArgs.add("-Xms" + AllSettings.getRamAllocation().getValue().getValue() + "M");
        userArgs.add("-Xmx" + AllSettings.getRamAllocation().getValue().getValue() + "M");
"""
new = """        // Start with a modest heap and let the JVM grow up to the user's
        // configured maximum. This lowers initial committed heap pressure on
        // Android while preserving the existing Xmx allocation limit.
        final int maxHeapMb = AllSettings.getRamAllocation().getValue().getValue();
        final int initialHeapMb = Math.min(
                maxHeapMb,
                Math.max(128, Math.min(512, maxHeapMb / 4))
        );
        userArgs.add("-Xms" + initialHeapMb + "M");
        userArgs.add("-Xmx" + maxHeapMb + "M");
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate generated Xms/Xmx arguments.")
path.write_text(text, encoding="utf-8")
print("Minecraft initial heap is adaptive; maximum user RAM allocation is unchanged.")
PY


python3 - "$MODULE/src/main/java/net/kdt/pojavlaunch/tasks/MinecraftDownloader.java" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
old = """        int maxThreads = AllSettings.getMaxDownloadThreads().getValue();
        if (mScheduledDownloadTasks.size() <= maxThreads) {
            maxThreads = mScheduledDownloadTasks.size();
        }
"""
new = """        // Treat the user's setting as an upper bound, then scale it for
        // mobile CPU capacity. A hard ceiling avoids dozens of simultaneous
        // sockets and worker stacks competing with the game and Android.
        int requestedThreads = AllSettings.getMaxDownloadThreads().getValue();
        int cpuCount = Math.max(1, java.lang.Runtime.getRuntime().availableProcessors());
        int deviceThreadLimit = Math.max(4, Math.min(16, cpuCount * 2));
        int maxThreads = Math.max(1, Math.min(requestedThreads, deviceThreadLimit));
        if (mScheduledDownloadTasks.size() <= maxThreads) {
            maxThreads = mScheduledDownloadTasks.size();
        }
"""
if old in text:
    text = text.replace(old, new, 1)
elif new not in text:
    raise SystemExit("Could not locate Minecraft download thread pool sizing.")
path.write_text(text, encoding="utf-8")
print("Minecraft download concurrency is CPU-aware and capped at 16 workers.")
PY
