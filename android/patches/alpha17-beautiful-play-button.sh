#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
HOME_LAYOUT="$RES/layout/fragment_launcher.xml"
PROPERTIES="$MODULE/gradle.properties"

test -s "$HOME_LAYOUT"
test -s "$PROPERTIES"
mkdir -p "$RES/drawable"

cat > "$RES/drawable/moon_play_button_alpha17.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
    android:color="#A6FFFFFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="19dp" />
            <gradient
                android:angle="0"
                android:startColor="#A979FF"
                android:centerColor="#8154ED"
                android:endColor="#5637B6"
                android:type="linear" />
            <stroke
                android:width="1dp"
                android:color="#D9C6FF" />
            <padding
                android:left="18dp"
                android:top="6dp"
                android:right="18dp"
                android:bottom="6dp" />
        </shape>
    </item>
</ripple>
EOF

cat > "$RES/drawable/moon_play_triangle_alpha17.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="27dp"
    android:height="27dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M8,5.55 L19,12 L8,18.45 Z" />
</vector>
EOF

python3 - "$HOME_LAYOUT" "$PROPERTIES" <<'PY'
from pathlib import Path
import re
import sys

layout_path, properties_path = map(Path, sys.argv[1:3])
layout = layout_path.read_text(encoding="utf-8")

pattern = re.compile(
    r'<com\.movtery\.zalithlauncher\.ui\.view\.AnimButton\b(?:(?!</com\.movtery\.zalithlauncher\.ui\.view\.AnimButton>).)*?android:id="@\+id/play_button"(?:(?!</com\.movtery\.zalithlauncher\.ui\.view\.AnimButton>).)*?/>',
    re.DOTALL
)
match = pattern.search(layout)
if not match:
    raise SystemExit("Could not locate the existing play_button AnimButton.")

button = match.group(0)

def set_attr(xml: str, name: str, value: str) -> str:
    attr = re.compile(rf'\s+android:{re.escape(name)}="[^"]*"')
    replacement = f'\n                        android:{name}="{value}"'
    if attr.search(xml):
        return attr.sub(replacement, xml, count=1)
    return xml.replace(
        '<com.movtery.zalithlauncher.ui.view.AnimButton',
        '<com.movtery.zalithlauncher.ui.view.AnimButton' + replacement,
        1
    )

# Keep the original view ID and its existing Android click handler intact.
# Only the presentation changes: visible Russian label, play symbol, gradient and ripple.
for name, value in {
    "layout_width": "@dimen/_210sdp",
    "layout_height": "@dimen/_52sdp",
    "background": "@drawable/moon_play_button_alpha17",
    "text": "ИГРАТЬ",
    "textAllCaps": "true",
    "textColor": "#FFFFFF",
    "textSize": "@dimen/_14ssp",
    "textStyle": "bold",
    "gravity": "center",
    "drawableStart": "@drawable/moon_play_triangle_alpha17",
    "drawablePadding": "@dimen/_9sdp",
    "drawableTint": "#FFFFFF",
    "includeFontPadding": "false",
    "letterSpacing": "0.06",
    "paddingStart": "@dimen/_16sdp",
    "paddingEnd": "@dimen/_16sdp",
    "elevation": "@dimen/_4sdp",
}.items():
    button = set_attr(button, name, value)

if 'android:id="@+id/play_button"' not in button:
    raise SystemExit("The play_button ID changed unexpectedly.")
if 'android:text="ИГРАТЬ"' not in button:
    raise SystemExit("The visible play label was not applied.")
if 'android:background="@drawable/moon_play_button_alpha17"' not in button:
    raise SystemExit("The new Moon play background was not applied.")

layout = layout[:match.start()] + button + layout[match.end():]
layout_path.write_text(layout, encoding="utf-8")

props = properties_path.read_text(encoding="utf-8")
def set_property(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf'(?m)^{re.escape(key)}=.*$')
    result, count = pattern.subn(f"{key}={value}", text)
    if count != 1:
        raise SystemExit(f"Expected one {key} property, found {count}.")
    return result

props = set_property(props, "launcher_version_code", "1068")
props = set_property(props, "launcher_version_name", "0.5.0-alpha17")
properties_path.write_text(props, encoding="utf-8")

print("Alpha 17 play button restored with a visible label, play icon, purple gradient and ripple.")
print("The existing play_button ID is preserved; its original LaunchGameEvent click handler remains connected.")
PY

test -s "$RES/drawable/moon_play_button_alpha17.xml"
test -s "$RES/drawable/moon_play_triangle_alpha17.xml"
grep -q 'android:id="@+id/play_button"' "$HOME_LAYOUT"
grep -q 'android:text="ИГРАТЬ"' "$HOME_LAYOUT"
grep -q 'moon_play_button_alpha17' "$HOME_LAYOUT"
grep -Fxq 'launcher_version_code=1068' "$PROPERTIES"
grep -Fxq 'launcher_version_name=0.5.0-alpha17' "$PROPERTIES"
echo "Moon Launcher Alpha 17 play button resources and version verified."
