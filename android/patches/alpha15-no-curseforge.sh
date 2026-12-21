#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
JAVA="$ROOT/android/source/ZalithLauncher/src/main/java/com/movtery/zalithlauncher"

python3 - \
  "$ROOT/android/source/ZalithLauncher/build.gradle.kts" \
  "$JAVA/ui/fragment/download/resource/AbstractResourceDownloadFragment.kt" \
  "$JAVA/feature/download/platform/curseforge/CurseForgeHelper.kt" \
  "$JAVA/ui/activity/MoonCatalogActivity.kt" <<'PY'
from pathlib import Path
import re
import sys

gradle_path, abstract_path, curse_path, catalog_activity_path = map(Path, sys.argv[1:5])

def replace_once(source: str, old: str, new: str, label: str) -> str:
    if new in source and old not in source:
        return source
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"Expected exactly one {label}; found {count}.")
    return source.replace(old, new, 1)

# Remove CurseForge from the launcher UI. Modrinth becomes the only selectable provider.
source = abstract_path.read_text(encoding="utf-8")
source = replace_once(
    source,
    "private val recommendedPlatform: Platform = Platform.CURSEFORGE",
    "private val recommendedPlatform: Platform = Platform.MODRINTH",
    "Modrinth-only provider default"
)
source = replace_once(
    source,
    "mPlatformAdapter.setItems(Platform.entries)",
    "mPlatformAdapter.setItems(listOf(Platform.MODRINTH))",
    "Modrinth-only provider list"
)
source = replace_once(
    source,
    "platformSpinner.selectItemByIndex(recommendedPlatform.ordinal)",
    "platformSpinner.selectItemByIndex(0)",
    "single-provider spinner index"
)
source = replace_once(
    source,
    "            initInstallButton(binding.installButton)\n",
    "            initInstallButton(binding.installButton)\n            platformLayout.visibility = View.GONE\n",
    "remove provider selector from search UI"
)

# Remove the previous Alpha 14 CurseForge-only key error state.
source = re.sub(r"^\s*ERROR_CURSEFORGE_API_KEY_MISSING -> .*?\n", "", source, flags=re.M)
source = re.sub(r"^\s*const val ERROR_CURSEFORGE_API_KEY_MISSING: Int = 3\n", "", source, flags=re.M)
source = replace_once(
    source,
    """                    val missingCurseForgeKey = generateSequence(e) { it.cause }
                        .any { it.message?.contains("CURSEFORGE_API_KEY_MISSING") == true }
                    when {
                        e is PlatformNotSupportedException -> onSearchError(ERROR_PLATFORM_NOT_SUPPORTED)
                        missingCurseForgeKey -> onSearchError(ERROR_CURSEFORGE_API_KEY_MISSING)
                        else -> onSearchError(ERROR_INTERNAL)
                    }""",
    """                    if (e is PlatformNotSupportedException) {
                        onSearchError(ERROR_PLATFORM_NOT_SUPPORTED)
                    } else {
                        onSearchError(ERROR_INTERNAL)
                    }""",
    "remove CurseForge-only error branch"
)
abstract_path.write_text(source, encoding="utf-8")

# Do not read a CurseForge secret or a local key file during builds.
gradle = gradle_path.read_text(encoding="utf-8")
gradle, count = re.subn(
    r'val getCFApiKey = \{[\s\S]*?\n\}\n\n(?=val getBuildType)',
    'val getCFApiKey = { "DUMMY" }\n\n',
    gradle,
    count=1
)
if count != 1:
    raise SystemExit("Could not remove the CurseForge build secret dependency.")
gradle_path.write_text(gradle, encoding="utf-8")

# The legacy helper remains in upstream source for binary compatibility, but is no longer selectable.
curse = curse_path.read_text(encoding="utf-8")
curse = curse.replace("import com.movtery.zalithlauncher.InfoDistributor\n", "")
curse, guard_count = re.subn(r"\n    private fun requireApiKey\(\) \{[\s\S]*?\n    \}\n", "\n", curse, count=1)
if guard_count not in (0, 1):
    raise SystemExit("Unexpected number of CurseForge key guards.")
curse = curse.replace("        requireApiKey()\n", "")
curse_path.write_text(curse, encoding="utf-8")

# Remove the obsolete provider name from the native community publishing dialog.
activity = catalog_activity_path.read_text(encoding="utf-8")
activity = replace_once(
    activity,
    "HTTPS-ссылка на Modrinth / CurseForge / GitHub",
    "HTTPS-ссылка на Modrinth / GitHub / MediaFire",
    "native catalog provider hint"
)
catalog_activity_path.write_text(activity, encoding="utf-8")

print("Alpha 15 Android patch: Modrinth-only search, no CurseForge key dependency or provider UI.")
PY

echo "Moon Alpha 15 CurseForge removal patch applied."
