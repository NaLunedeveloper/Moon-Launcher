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

def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected exactly one {label}; found {count}.")
    return source.replace(old, new, 1)

# The empty state and RecyclerView previously competed as two weighted siblings
# in a vertical LinearLayout. Put them in one shared content frame instead.
# This guarantees the empty state actually receives the available height on
# landscape phones/tablets and while the catalog is loading or empty.
catalog = replace_once(
    catalog,
    '''        emptyState.minimumHeight = dp(168)
        emptyState.elevation = dp(2).toFloat()
        root.addView(emptyState, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(adaptiveDp(8, 12), dp(5), adaptiveDp(8, 12), dp(8))
        })''',
    '''        emptyState.minimumHeight = dp(168)
        emptyState.elevation = dp(2).toFloat()
        val contentFrame = android.widget.FrameLayout(this).apply {
            clipToPadding = false
            clipChildren = false
        }
        contentFrame.addView(emptyState, android.widget.FrameLayout.LayoutParams(-1, -1))''',
    "shared catalog content frame insertion"
)

catalog = replace_once(
    catalog,
    '''        root.addView(grid, LinearLayout.LayoutParams(-1, 0, 1f))''',
    '''        contentFrame.addView(grid, android.widget.FrameLayout.LayoutParams(-1, -1))
        root.addView(contentFrame, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(adaptiveDp(8, 12), dp(3), adaptiveDp(8, 12), dp(6))
        })''',
    "single weighted catalog content container"
)

# Give the empty panel a stable, readable minimum on short landscape screens.
catalog = replace_once(
    catalog,
    '''            setPadding(dp(24), dp(20), dp(24), dp(20))
            background = gradient(0xFF17162D.toInt(), 0xFF211D3C.toInt(), 20)''',
    '''            setPadding(adaptiveDp(16, 24), adaptiveDp(12, 20), adaptiveDp(16, 24), adaptiveDp(12, 20))
            background = gradient(0xFF17162D.toInt(), 0xFF211D3C.toInt(), 20)
            gravity = Gravity.CENTER
            isFocusable = false''',
    "responsive empty panel spacing"
)

# Make the large hero copy less dominant while preserving the community artwork.
catalog = replace_once(
    catalog,
    'text("Открой новые возможности Minecraft", 21f, 0xFFF4F0FF.toInt(), true)',
    'text("Открой новые возможности Minecraft", adaptiveText(17f, 20f), 0xFFF4F0FF.toInt(), true)',
    "responsive catalog hero title"
)

# Keep the toolbar/search/category/footer compact without removing any controls.
catalog = replace_once(
    catalog,
    'root.addView(search, LinearLayout.LayoutParams(-1, dp(48)).apply {',
    'root.addView(search, LinearLayout.LayoutParams(-1, adaptiveDp(42, 46)).apply {',
    "responsive catalog search height"
)
catalog = replace_once(
    catalog,
    'root.addView(categoryScroll, LinearLayout.LayoutParams(-1, dp(48)))',
    'root.addView(categoryScroll, LinearLayout.LayoutParams(-1, adaptiveDp(42, 46)))',
    "responsive catalog category row height"
)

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
print("Catalog hero, search and category rows use compact adaptive sizing.")
print("Version set to 0.6.4 (build 1076).")
PY

echo "Moon Launcher Alpha 25 catalog layout fix applied."
