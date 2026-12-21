#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
CATALOG="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"
PROPERTIES="$MODULE/gradle.properties"

for file in "$CATALOG" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Alpha 25 input is missing: $file" >&2; exit 1; }
done

python3 - "$CATALOG" "$PROPERTIES" <<'PY'
from pathlib import Path
import re
import sys

catalog_path, properties_path = map(Path, sys.argv[1:3])
catalog = catalog_path.read_text(encoding="utf-8")
properties = properties_path.read_text(encoding="utf-8")

# A single weighted frame must own both the empty state and result list.
# Previously the two views were separate weighted children of a vertical
# LinearLayout, which could collapse the empty state to a narrow strip.
if "val contentFrame = android.widget.FrameLayout(this)" not in catalog:
    empty_pattern = re.compile(
        r'        root\\.addView\\(emptyState, LinearLayout\\.LayoutParams\\(-1, 0, 1f\\)\\.apply \\{'
        r'\\s*setMargins\\(adaptiveDp\\(8, 12\\), dp\\(5\\), adaptiveDp\\(8, 12\\), dp\\(8\\)\\)'
        r'\\s*\\}\\)'
    )
    match = empty_pattern.search(catalog)
    if not match:
        raise SystemExit("Could not locate Alpha 23 empty-state container.")
    empty_replacement = '''        val contentFrame = android.widget.FrameLayout(this).apply {
            clipToPadding = false
            clipChildren = false
        }
        contentFrame.addView(emptyState, android.widget.FrameLayout.LayoutParams(-1, -1))'''
    catalog = catalog[:match.start()] + empty_replacement + catalog[match.end():]

if "contentFrame.addView(grid" not in catalog:
    grid_old = "        root.addView(grid, LinearLayout.LayoutParams(-1, 0, 1f))"
    if catalog.count(grid_old) != 1:
        raise SystemExit("Could not locate the native catalog result list.")
    grid_new = '''        contentFrame.addView(grid, android.widget.FrameLayout.LayoutParams(-1, -1))
        root.addView(contentFrame, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(adaptiveDp(8, 12), dp(3), adaptiveDp(8, 12), dp(6))
        })'''
    catalog = catalog.replace(grid_old, grid_new, 1)

if "contentFrame.addView(emptyState" not in catalog or "contentFrame.addView(grid" not in catalog:
    raise SystemExit("The empty state and result list are not both attached to the shared frame.")

def set_property(source: str, key: str, value: str) -> str:
    pattern = re.compile(rf"(?m)^{re.escape(key)}=.*$")
    updated, count = pattern.subn(f"{key}={value}", source)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key}; found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1076")
properties = set_property(properties, "launcher_version_name", "0.6.4")

catalog_path.write_text(catalog, encoding="utf-8")
properties_path.write_text(properties, encoding="utf-8")

print("Moon Catalog empty state and result list now share one responsive content frame.")
print("Existing Alpha 23 banner, search, categories, publishing and moderation layouts are preserved.")
print("Version set to 0.6.4 (build 1076).")
PY

echo "Moon Launcher Alpha 25 catalog layout fix applied."
