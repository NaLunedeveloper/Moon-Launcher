#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE="$ROOT/android/source"
MODULE="$SOURCE/ZalithLauncher"
BUILD_FILE="$MODULE/build.gradle.kts"

if [[ ! -f "$SOURCE/gradlew" || ! -f "$BUILD_FILE" ]]; then
  echo "Zalith Launcher 1 source is missing. Run the Android build workflow to fetch it." >&2
  exit 1
fi

python3 - "$BUILD_FILE" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

def replace_once(old: str, new: str, label: str) -> None:
    global text
    count = text.count(old)
    if count == 0:
        if new in text:
            return
        raise SystemExit(f"Could not safely locate {label} in {path}.")
    if count != 1:
        raise SystemExit(f"Expected exactly one {label}; found {count}.")
    text = text.replace(old, new, 1)

replace_once(
    'val nameId = "com.movtery.zalithlauncher"',
    'val nameId = "com.movtery.zalithlauncher"\nval appId = "com.nalune.moonlauncher"',
    "Zalith namespace"
)
replace_once(
    'val storageProviderId = "$nameId.storage_provider"',
    'val storageProviderId = "$appId.storage_provider"',
    "storage provider authority"
)
replace_once(
    "applicationId = nameId",
    "applicationId = appId",
    "application ID"
)
replace_once(
    'val jreList = listOf("jre-8", "jre-17", "jre-21")',
    'val jreList = listOf("jre-8", "jre-17", "jre-21", "jre-25")',
    "JRE asset filtering"
)

path.write_text(text, encoding="utf-8")
PY

cat > "$MODULE/gradle.properties" <<'EOF'
launcher_name=MoonLauncher
launcher_app_name=Moon Launcher
launcher_version_code=1020
launcher_version_name=0.2.0-alpha1
EOF

python3 - "$MODULE/src/main/res/values/colors.xml" "$MODULE/src/main/res/values-night/colors_night.xml" <<'PY'
from pathlib import Path
import re
import sys

palette = {
    "black_or_white": "#F4F0FF",
    "background_app": "#0B0A19",
    "background_app_error": "#2A101D",
    "background_overlay": "#B81A1934",
    "background_status_bar": "#090815",
    "background_menu_top": "#17142B",
    "background_menu_top_error": "#7A243D",
    "background_menu_element": "#393064",
    "background_ripple_effect": "#7765B6",
    "button_background": "#19172D",
    "button_background_selected": "#30294F",
    "dialog_background": "#171529",
    "menu_bar": "#211D3B",
    "menu_bar_text": "#F0EBFF",
    "menu_overlay": "#D9100E20",
    "menu_progress": "#9B83FF",
    "background_item": "#D91A1830",
    "background_item_selected": "#E12E2858",
    "background_item_disabled": "#D9472535",
    "background_sponsor_intermediate": "#CC7E5D2F",
    "background_sponsor_advanced": "#CC9A3D56",
    "edit_box_fill": "#261F3F",
    "edit_box_fill_selected": "#382D5B",
    "mod_category_fill": "#805D5A86",
    "text_background_fill": "#B324223A",
    "settings_category": "#A18AFF",
    "favorite_color": "#FF7A9C",
    "icon_color": "#EAE5FF",
    "primary_text": "#F3F0FF",
}

for filename in sys.argv[1:]:
    path = Path(filename)
    content = path.read_text(encoding="utf-8")
    for name, value in palette.items():
        pattern = rf'(<color name="{re.escape(name)}">)[^<]*(</color>)'
        content = re.sub(pattern, rf'\g<1>{value}\g<2>', content, count=1)
    path.write_text(content, encoding="utf-8")

print("Moon cosmic color palette applied.")
PY

grep -Fq 'applicationId = appId' "$BUILD_FILE"
grep -Fq 'launcher_app_name=Moon Launcher' "$MODULE/gradle.properties"
echo "Moon Launcher identity and dark cosmic palette prepared on Zalith Launcher 1."
