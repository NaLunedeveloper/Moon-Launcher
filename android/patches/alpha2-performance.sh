#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java"

python3 - "$JAVA/com/movtery/zalithlauncher/feature/version/VersionsManager.kt" \
  "$JAVA/com/movtery/zalithlauncher/feature/version/utils/VersionIconUtils.kt" \
  "$JAVA/com/movtery/zalithlauncher/ui/fragment/VersionsListFragment.kt" <<'PY'
from pathlib import Path
import re
import sys

versions_path, icon_path, list_path = map(Path, sys.argv[1:4])

# Build the new list away from the UI-facing reference and atomically publish
# one immutable snapshot. Readers no longer copy an ArrayList or wait while
# JSON metadata is parsed and directories are scanned.
text = versions_path.read_text(encoding="utf-8")
text, count = re.subn(
    r"    private val versions = ArrayList<Version>\(\)\n    private val versionsLock = Any\(\)",
    "    @Volatile\n    private var versions: List<Version> = emptyList()",
    text,
    count=1,
)
if count != 1 and "private var versions: List<Version> = emptyList()" not in text:
    raise SystemExit("Could not locate the Alpha 4 version list declaration.")

text, count = re.subn(
    r"    fun getVersions\(\): List<Version> = synchronized\(versionsLock\) \{\n        versions\.toList\(\)\n    \}",
    "    fun getVersions(): List<Version> = versions",
    text,
    count=1,
)
if count != 1 and "fun getVersions(): List<Version> = versions" not in text:
    raise SystemExit("Could not replace the version list copy method.")

handler_start = text.find("    private fun handleRefreshOperation(")
handler_end = text.find("    private fun processVersionFile(", handler_start)
if handler_start < 0 or handler_end < 0:
    raise SystemExit("Could not locate version refresh methods.")
handler = text[handler_start:handler_end]
start = handler.find("        synchronized(versionsLock) {\n            versions.clear()")
end = handler.find("\n\n        currentGameInfo", start)
new_scan = """        val refreshedVersions = ArrayList<Version>()
        val versionsHome: String = ProfilePathHome.getVersionsHome()
        File(versionsHome).listFiles()?.forEach { versionFile ->
            runCatching {
                processVersionFile(versionsHome, versionFile, refreshVersionInfo, refreshedVersions)
            }
        }

        refreshedVersions.sortWith { o1, o2 ->
            var sort = -SortStrings.compareClassVersions(
                o1.getVersionInfo()?.minecraftVersion ?: o1.getVersionName(),
                o2.getVersionInfo()?.minecraftVersion ?: o2.getVersionName()
            )
            if (sort == 0) sort = SortStrings.compareChar(o1.getVersionName(), o2.getVersionName())
            sort
        }
        versions = refreshedVersions.toList()"""
if start >= 0 and end > start:
    handler = handler[:start] + new_scan + handler[end:]
elif "val refreshedVersions = ArrayList<Version>()" not in handler:
    raise SystemExit("Could not replace the locked version scan.")
text = text[:handler_start] + handler + text[handler_end:]

old_signature = "private fun processVersionFile(versionsHome: String, versionFile: File, refreshVersionInfo: Boolean)"
new_signature = "private fun processVersionFile(versionsHome: String, versionFile: File, refreshVersionInfo: Boolean, targetVersions: MutableList<Version>)"
if old_signature in text:
    text = text.replace(old_signature, new_signature, 1)
elif new_signature not in text:
    raise SystemExit("Could not update processVersionFile() signature.")
if "            versions.add(version)" in text:
    text = text.replace("            versions.add(version)", "            targetVersions.add(version)", 1)
elif "            targetVersions.add(version)" not in text:
    raise SystemExit("Could not redirect version additions to the local snapshot.")

old_check = """    fun checkVersionExistsByName(versionName: String?) =
        versionName?.let { name ->
            synchronized(versionsLock) { versions.any { it.getVersionName() == name } }
        } ?: false"""
new_check = """    fun checkVersionExistsByName(versionName: String?) =
        versionName?.let { name -> versions.any { it.getVersionName() == name } } ?: false"""
if old_check in text:
    text = text.replace(old_check, new_check, 1)
elif "synchronized(versionsLock)" in text:
    raise SystemExit("Unexpected version lookup lock remains.")

old_current = """        if (getVersions().isEmpty()) return null

        fun returnVersionByFirst(): Version? {
            return getVersions().find { it.isValid() }?.apply {"""
new_current = """        val versionSnapshot = versions
        if (versionSnapshot.isEmpty()) return null

        fun returnVersionByFirst(): Version? {
            return versionSnapshot.find { it.isValid() }?.apply {"""
if old_current in text:
    text = text.replace(old_current, new_current, 1)
elif "val versionSnapshot = versions" not in text:
    raise SystemExit("Could not make current-version lookup use the immutable snapshot.")

old_lookup = """        name?.let { versionName ->
            return synchronized(versionsLock) {
                versions.find { it.getVersionName() == versionName }?.takeIf { it.isValid() }
            }
        }"""
new_lookup = """        name?.let { versionName ->
            val snapshot = versions
            return snapshot.find { it.getVersionName() == versionName }?.takeIf { it.isValid() }
        }"""
if old_lookup in text:
    text = text.replace(old_lookup, new_lookup, 1)
elif "synchronized(versionsLock)" in text:
    raise SystemExit("Could not remove the last version lookup lock.")

text = text.replace("    private var lastRefreshTime = 0L", "    @Volatile\n    private var lastRefreshTime = 0L", 1)
if "versionsLock" in text or "CopyOnWriteArrayList<Version>" in text or "import java.util.concurrent.CopyOnWriteArrayList" in text:
    raise SystemExit("The version collection still contains an old lock/copy-on-write path.")
versions_path.write_text(text, encoding="utf-8")
print("Version refresh now publishes immutable snapshots without blocking readers.")

# Avoid decoding unusually large custom icons into small list cells.
icon = icon_path.read_text(encoding="utf-8")
old_icon = """.load(icon)
                    // Reuse decoded custom icons while scrolling the version list.
                    .diskCacheStrategy(DiskCacheStrategy.AUTOMATIC)"""
new_icon = """.load(icon)
                    // Keep list thumbnails bounded and reuse them between refreshes.
                    .override(128, 128)
                    .diskCacheStrategy(DiskCacheStrategy.AUTOMATIC)"""
if old_icon in icon:
    icon = icon.replace(old_icon, new_icon, 1)
elif ".override(128, 128)" not in icon:
    raise SystemExit("Could not add bounded custom icon decoding.")
icon_path.write_text(icon, encoding="utf-8")

# Recycle a few more version rows and avoid expensive full-list animations.
listing = list_path.read_text(encoding="utf-8")
listing = listing.replace("setItemViewCacheSize(6)", "setItemViewCacheSize(8)", 1)
if "setItemViewCacheSize(8)" not in listing:
    raise SystemExit("Could not increase the version row cache.")
list_path.write_text(listing, encoding="utf-8")
print("Version list thumbnail decoding and recycled row cache optimized.")
PY
