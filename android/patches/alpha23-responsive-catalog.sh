#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
MANIFEST="$MODULE/src/main/AndroidManifest.xml"
CATALOG="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"
PROPERTIES="$MODULE/gradle.properties"

for file in "$MANIFEST" "$CATALOG" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Alpha 23 input is missing: $file" >&2; exit 1; }
done

python3 - "$MANIFEST" "$CATALOG" "$PROPERTIES" <<'PY'
from pathlib import Path
import re
import sys

manifest_path, catalog_path, properties_path = map(Path, sys.argv[1:4])
manifest = manifest_path.read_text(encoding="utf-8")
catalog = catalog_path.read_text(encoding="utf-8")
properties = properties_path.read_text(encoding="utf-8")

def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return source.replace(old, new, 1)

# Allow the native catalog to follow the device orientation. Other Moon screens
# retain their previous orientation policy.
class_name = "com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity"
pattern = re.compile(
    r'<activity\b(?=[^>]*\bandroid:name="' + re.escape(class_name) + r'")[^>]*>',
    re.DOTALL
)
matches = list(pattern.finditer(manifest))
if len(matches) != 1:
    raise SystemExit(f"Expected one manifest entry for {class_name}; found {len(matches)}.")
tag = matches[0].group(0)
if re.search(r'\bandroid:screenOrientation="[^"]+"', tag):
    updated_tag = re.sub(
        r'\bandroid:screenOrientation="[^"]+"',
        'android:screenOrientation="unspecified"',
        tag,
        count=1
    )
else:
    exported = 'android:exported="false"'
    if exported not in tag:
        raise SystemExit("Cannot safely enable responsive catalog orientation.")
    updated_tag = tag.replace(
        exported,
        exported + '\n            android:screenOrientation="unspecified"',
        1
    )
manifest = manifest[:matches[0].start()] + updated_tag + manifest[matches[0].end():]

# The community banner is artwork, not a cropped cover photo: show the complete
# asset on narrow phones and keep the hero strip proportionate to the device.
catalog = replace_once(
    catalog,
    "scaleType = ImageView.ScaleType.CENTER_CROP",
    "scaleType = ImageView.ScaleType.FIT_CENTER",
    "Moon Catalog hero image scale type"
)
catalog = replace_once(
    catalog,
    "LinearLayout.LayoutParams(-1, dp(68)).apply {\n            bottomMargin = dp(8)",
    "LinearLayout.LayoutParams(-1, adaptiveDp(54, 72)).apply {\n            bottomMargin = adaptiveDp(5, 8)",
    "Moon Catalog responsive hero image height"
)

# Category pills remain horizontally scrollable, with visible edge affordances
# and no clipped content. Portrait mode uses compact typography.
catalog = replace_once(
    catalog,
    "isHorizontalScrollBarEnabled = false\n            clipToPadding = false",
    "isHorizontalScrollBarEnabled = false\n            isFillViewport = true\n            isHorizontalFadingEdgeEnabled = true\n            setFadingEdgeLength(dp(18))\n            overScrollMode = View.OVER_SCROLL_NEVER\n            clipToPadding = false",
    "category scroller behaviour"
)
catalog = replace_once(
    catalog,
    "chip.compoundDrawablePadding = dp(6)\n            chip.tag = category.id",
    "chip.compoundDrawablePadding = dp(6)\n            chip.textSize = adaptiveText(10f, 11f)\n            chip.minHeight = adaptiveDp(32, 38)\n            chip.tag = category.id",
    "responsive category chip typography"
)

# The file-storage notice must not push the catalog off a phone screen. Tapping
# the compact notice opens the complete explanation instead of losing content.
notice_anchor = "background = gradient(0xFF201D37.toInt(), 0xFF171A30.toInt(), 10)\n        }"
notice_replacement = """background = gradient(0xFF201D37.toInt(), 0xFF171A30.toInt(), 10)
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
            setOnClickListener {
                val message = text?.toString().orEmpty()
                if (message.isNotBlank()) {
                    AlertDialog.Builder(this@MoonCatalogActivity)
                        .setTitle("Публикация в Moon Catalog")
                        .setMessage(message)
                        .setPositiveButton("Понятно", null)
                        .show()
                }
            }
        }"""
catalog = replace_once(
    catalog,
    notice_anchor,
    notice_replacement,
    "compact catalog notice"
)

# Make empty and loading states explicit. They must occupy the available content
# area instead of collapsing into a thin divider between the status row and dock.
empty_anchor = """        root.addView(emptyState, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(dp(12), dp(5), dp(12), dp(8))
        })"""
empty_replacement = """        emptyState.minimumHeight = dp(168)
        emptyState.elevation = dp(2).toFloat()
        root.addView(emptyState, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            setMargins(adaptiveDp(8, 12), dp(5), adaptiveDp(8, 12), dp(8))
        })"""
catalog = replace_once(catalog, empty_anchor, empty_replacement, "visible empty catalog state")

# Keep the footer legible on phones and tablets without letting its long caption
# squeeze the publish action out of the row.
footer_old = """        bottom.addView(text("MOON COMMUNITY  ·  НОВЫЕ МАТЕРИАЛЫ ПРОХОДЯТ ПРОВЕРКУ", 9f,
            0xFF8F89AA.toInt(), true), LinearLayout.LayoutParams(0, -2, 1f))"""
footer_new = """        val footerLabel = text("MOON COMMUNITY  ·  ПУБЛИКАЦИИ ПОСЛЕ МОДЕРАЦИИ", 9f,
            0xFF8F89AA.toInt(), true).apply {
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        bottom.addView(footerLabel, LinearLayout.LayoutParams(0, -2, 1f))"""
catalog = replace_once(catalog, footer_old, footer_new, "compact catalog footer")

# Keep a little more room for the result/empty-state area in short portrait view.
catalog = replace_once(
    catalog,
    "root.addView(bottom, LinearLayout.LayoutParams(-1, adaptiveDp(48, 60)))",
    "root.addView(bottom, LinearLayout.LayoutParams(-1, adaptiveDp(46, 52)))",
    "responsive catalog bottom dock"
)

def set_property(source: str, key: str, value: str) -> str:
    pattern = re.compile(rf"(?m)^{re.escape(key)}=.*$")
    updated, count = pattern.subn(f"{key}={value}", source)
    if count != 1:
        raise SystemExit(f"Expected exactly one {key}; found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1074")
properties = set_property(properties, "launcher_version_name", "0.6.2")

manifest_path.write_text(manifest, encoding="utf-8")
catalog_path.write_text(catalog, encoding="utf-8")
properties_path.write_text(properties, encoding="utf-8")

print("Moon Catalog is now orientation-aware with complete hero artwork, compact notices, scroll affordances and an explicit empty state.")
print("Version set to 0.6.2 (build 1074).")
PY

echo "Moon Launcher Alpha 23 responsive catalog patch applied."
