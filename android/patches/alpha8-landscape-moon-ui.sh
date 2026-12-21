#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
MANIFEST="$MODULE/src/main/AndroidManifest.xml"
CATALOG="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"

python3 - "$MANIFEST" "$CATALOG" <<'PY'
from pathlib import Path
import re
import sys

manifest_path, catalog_path = map(Path, sys.argv[1:3])
manifest = manifest_path.read_text(encoding="utf-8")

# Moon's main launcher is landscape. Keep the separately hosted Moon screens
# in the same orientation so moving between Catalog, Account and Settings
# never turns the phone back into portrait mode.
activities = (
    "com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity",
    "com.movtery.zalithlauncher.ui.activity.MoonAccountActivity",
    "com.movtery.zalithlauncher.ui.activity.MoonSettingsActivity",
)

for class_name in activities:
    pattern = re.compile(
        r'<activity\b(?=[^>]*\bandroid:name="' + re.escape(class_name) + r'")[^>]*>',
        re.DOTALL
    )
    matches = list(pattern.finditer(manifest))
    if len(matches) != 1:
        raise SystemExit(
            f"Expected exactly one manifest entry for {class_name}; found {len(matches)}"
        )

    tag = matches[0].group(0)
    if re.search(r'\bandroid:screenOrientation="[^"]+"', tag):
        updated = re.sub(
            r'\bandroid:screenOrientation="[^"]+"',
            'android:screenOrientation="landscape"',
            tag,
            count=1
        )
    else:
        exported = 'android:exported="false"'
        if exported not in tag:
            raise SystemExit(f"Cannot safely add orientation to {class_name}: exported flag not found")
        updated = tag.replace(
            exported,
            exported + '\n            android:screenOrientation="landscape"',
            1
        )

    manifest = manifest[:matches[0].start()] + updated + manifest[matches[0].end():]

manifest_path.write_text(manifest, encoding="utf-8")

# The catalogue previously used portrait-sized vertical spacing. In landscape,
# compress the fixed controls so the actual material grid keeps useful height.
catalog = catalog_path.read_text(encoding="utf-8")

def replace_once(old: str, new: str, label: str) -> None:
    global catalog
    count = catalog.count(old)
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}")
    catalog = catalog.replace(old, new, 1)

replace_once(
    '''    private fun buildInterface() {
        val root = LinearLayout(this).apply {''',
    '''    private fun buildInterface() {
        val landscapeMode = resources.configuration.orientation ==
            android.content.res.Configuration.ORIENTATION_LANDSCAPE
        fun adaptiveDp(landscape: Int, portrait: Int): Int =
            dp(if (landscapeMode) landscape else portrait)
        fun adaptiveText(landscape: Float, portrait: Float): Float =
            if (landscapeMode) landscape else portrait

        val root = LinearLayout(this).apply {''',
    "landscape sizing helpers"
)

replace_once(
    'setPadding(dp(18), dp(12), dp(18), dp(12))',
    'setPadding(adaptiveDp(12, 18), adaptiveDp(7, 12), adaptiveDp(12, 18), adaptiveDp(7, 12))',
    "header padding"
)
replace_once(
    'LinearLayout.LayoutParams(dp(42), dp(46))',
    'LinearLayout.LayoutParams(adaptiveDp(34, 42), adaptiveDp(38, 46))',
    "header icon dimensions"
)
replace_once(
    'brand.addView(text("MOON CATALOG", 17f,',
    'brand.addView(text("MOON CATALOG", adaptiveText(15f, 17f),',
    "catalog title text size"
)
replace_once(
    'brand.addView(text("COMMUNITY LIBRARY", 9f,',
    'brand.addView(text("COMMUNITY LIBRARY", adaptiveText(8f, 9f),',
    "catalog subtitle text size"
)
replace_once(
    'LinearLayout.LayoutParams(dp(94), dp(40))',
    'LinearLayout.LayoutParams(adaptiveDp(84, 94), adaptiveDp(34, 40))',
    "account button dimensions"
)
replace_once(
    'LinearLayout.LayoutParams(dp(82), dp(40)).apply { marginStart = dp(8) }',
    'LinearLayout.LayoutParams(adaptiveDp(72, 82), adaptiveDp(34, 40)).apply { marginStart = adaptiveDp(6, 8) }',
    "back button dimensions"
)
replace_once(
    '''root.addView(header, LinearLayout.LayoutParams(-1, dp(68)).apply {
            setMargins(dp(12), dp(12), dp(12), dp(10))''',
    '''root.addView(header, LinearLayout.LayoutParams(-1, adaptiveDp(54, 68)).apply {
            setMargins(adaptiveDp(8, 12), adaptiveDp(7, 12), adaptiveDp(8, 12), adaptiveDp(6, 10))''',
    "header row height and margins"
)

replace_once(
    'setPadding(dp(18), dp(15), dp(18), dp(16))',
    'setPadding(adaptiveDp(12, 18), adaptiveDp(8, 15), adaptiveDp(12, 18), adaptiveDp(9, 16))',
    "hero padding"
)
replace_once(
    'text("Открой новые возможности Minecraft", 21f,',
    'text("Открой новые возможности Minecraft", adaptiveText(17f, 21f),',
    "hero title text size"
)
replace_once(
    'setPadding(0, dp(5), 0, dp(4))',
    'setPadding(0, adaptiveDp(3, 5), 0, adaptiveDp(2, 4))',
    "hero title spacing"
)
replace_once(
    '            12f, 0xFFB9B5CC.toInt(), false',
    '            adaptiveText(10f, 12f), 0xFFB9B5CC.toInt(), false',
    "hero description text size"
)
replace_once(
    '''root.addView(hero, LinearLayout.LayoutParams(-1, -2).apply {
            setMargins(dp(12), 0, dp(12), dp(12))''',
    '''root.addView(hero, LinearLayout.LayoutParams(-1, -2).apply {
            setMargins(adaptiveDp(8, 12), 0, adaptiveDp(8, 12), adaptiveDp(7, 12))''',
    "hero margins"
)

replace_once(
    '            textSize = 14f',
    '            textSize = adaptiveText(12f, 14f)',
    "search font size"
)
replace_once(
    'setPadding(dp(15), 0, dp(15), 0)',
    'setPadding(adaptiveDp(10, 15), 0, adaptiveDp(10, 15), 0)',
    "search field padding"
)
replace_once(
    '''root.addView(search, LinearLayout.LayoutParams(-1, dp(48)).apply {
            setMargins(dp(12), 0, dp(12), dp(10))''',
    '''root.addView(search, LinearLayout.LayoutParams(-1, adaptiveDp(40, 48)).apply {
            setMargins(adaptiveDp(8, 12), 0, adaptiveDp(8, 12), adaptiveDp(6, 10))''',
    "search row height and margins"
)

replace_once(
    'setPadding(dp(12), 0, dp(12), 0)',
    'setPadding(adaptiveDp(8, 12), 0, adaptiveDp(8, 12), 0)',
    "category row padding"
)
replace_once(
    'LinearLayout.LayoutParams(-2, dp(38)).apply {\n                marginEnd = dp(7)',
    'LinearLayout.LayoutParams(-2, adaptiveDp(32, 38)).apply {\n                marginEnd = adaptiveDp(5, 7)',
    "category chip sizing"
)
replace_once(
    'root.addView(categoryScroll, LinearLayout.LayoutParams(-1, dp(48)))',
    'root.addView(categoryScroll, LinearLayout.LayoutParams(-1, adaptiveDp(38, 48)))',
    "category strip height"
)

replace_once(
    'uploadNotice = text("", 11f,',
    'uploadNotice = text("", adaptiveText(10f, 11f),',
    "upload warning font size"
)
replace_once(
    '''uploadNotice = text("", adaptiveText(10f, 11f), 0xFFC9C2E8.toInt(), false).apply {
            setPadding(dp(12), dp(8), dp(12), dp(8))''',
    '''uploadNotice = text("", adaptiveText(10f, 11f), 0xFFFFD49A.toInt(), false).apply {
            setPadding(adaptiveDp(8, 12), adaptiveDp(5, 8), adaptiveDp(8, 12), adaptiveDp(5, 8))''',
    "upload warning padding"
)
replace_once(
    'setMargins(dp(12), dp(3), dp(12), dp(4))',
    'setMargins(adaptiveDp(8, 12), adaptiveDp(2, 3), adaptiveDp(8, 12), adaptiveDp(3, 4))',
    "upload warning margins"
)

replace_once(
    'setPadding(dp(14), dp(8), dp(14), dp(4))',
    'setPadding(adaptiveDp(10, 14), adaptiveDp(4, 8), adaptiveDp(10, 14), adaptiveDp(2, 4))',
    "status row padding"
)
replace_once(
    'status = text("Загрузка каталога…", 12f,',
    'status = text("Загрузка каталога…", adaptiveText(11f, 12f),',
    "status font size"
)
replace_once(
    'LinearLayout.LayoutParams(dp(22), dp(22))',
    'LinearLayout.LayoutParams(adaptiveDp(18, 22), adaptiveDp(18, 22))',
    "progress indicator size"
)
replace_once(
    'LinearLayout.LayoutParams(dp(44), dp(36)).apply {\n            marginStart = dp(8)',
    'LinearLayout.LayoutParams(adaptiveDp(38, 44), adaptiveDp(30, 36)).apply {\n            marginStart = adaptiveDp(6, 8)',
    "refresh button size"
)
replace_once(
    'root.addView(statusRow, LinearLayout.LayoutParams(-1, dp(48)))',
    'root.addView(statusRow, LinearLayout.LayoutParams(-1, adaptiveDp(38, 48)))',
    "status row height"
)

replace_once(
    'setPadding(dp(12), dp(6), dp(12), dp(12))',
    'setPadding(adaptiveDp(8, 12), adaptiveDp(4, 6), adaptiveDp(8, 12), adaptiveDp(6, 12))',
    "catalog grid padding"
)
replace_once(
    '''layoutManager = GridLayoutManager(this@MoonCatalogActivity,
                if (resources.configuration.screenWidthDp >= 720) 2 else 1)''',
    '''layoutManager = GridLayoutManager(this@MoonCatalogActivity, when {
                resources.configuration.screenWidthDp >= 1100 -> 3
                resources.configuration.screenWidthDp >= 640 -> 2
                else -> 1
            })''',
    "responsive material grid columns"
)

replace_once(
    'setPadding(dp(12), dp(8), dp(12), dp(8))',
    'setPadding(adaptiveDp(8, 12), adaptiveDp(5, 8), adaptiveDp(8, 12), adaptiveDp(5, 8))',
    "bottom dock padding"
)
replace_once(
    'LinearLayout.LayoutParams(dp(150), dp(42))',
    'LinearLayout.LayoutParams(adaptiveDp(132, 150), adaptiveDp(36, 42))',
    "publish button size"
)
replace_once(
    'root.addView(bottom, LinearLayout.LayoutParams(-1, dp(60)))',
    'root.addView(bottom, LinearLayout.LayoutParams(-1, adaptiveDp(48, 60)))',
    "bottom dock height"
)

catalog_path.write_text(catalog, encoding="utf-8")
print("Moon Catalog, Account and Settings are locked to landscape; catalogue spacing and card columns adapt to landscape height.")
PY

echo "Moon landscape screens patch applied."
