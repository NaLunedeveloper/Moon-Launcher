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


cat > "$MODULE/src/main/res/drawable/moon_home_panel.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="14dp" />
    <gradient android:angle="0" android:startColor="#30265D" android:centerColor="#211D45" android:endColor="#15172F" />
    <stroke android:width="1dp" android:color="#806F64D8" />
</shape>
EOF

cat > "$MODULE/src/main/res/drawable/moon_play_button.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#88FFFFFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="12dp" />
            <gradient android:angle="0" android:startColor="#8B5CF6" android:centerColor="#695FE8" android:endColor="#3569D8" />
            <stroke android:width="1dp" android:color="#BBAEFFFF" />
        </shape>
    </item>
</ripple>
EOF

python3 - "$MODULE/src/main/res/layout/fragment_launcher.xml" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

header_anchor = '''                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/about_button"'''
header = '''                <LinearLayout
                    android:id="@+id/moon_home_brand"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginStart="@dimen/_12sdp"
                    android:layout_marginTop="@dimen/_12sdp"
                    android:layout_marginEnd="@dimen/_8sdp"
                    android:background="@drawable/moon_home_panel"
                    android:gravity="center_vertical"
                    android:orientation="horizontal"
                    android:paddingHorizontal="@dimen/_12sdp"
                    android:paddingVertical="@dimen/_12sdp">

                    <TextView
                        android:layout_width="@dimen/_42sdp"
                        android:layout_height="wrap_content"
                        android:gravity="center"
                        android:text="☾"
                        android:textColor="#C4B5FD"
                        android:textSize="@dimen/_34sdp" />

                    <LinearLayout
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_weight="1"
                        android:orientation="vertical">

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:letterSpacing="0.08"
                            android:text="MOON LAUNCHER"
                            android:textColor="#F4F0FF"
                            android:textSize="@dimen/_15sdp"
                            android:textStyle="bold" />

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:layout_marginTop="3dp"
                            android:letterSpacing="0.03"
                            android:text="ТВОЙ МИР. ТВОИ ПРАВИЛА."
                            android:textColor="#C4B5FD"
                            android:textSize="@dimen/_9sdp" />

                    </LinearLayout>
                </LinearLayout>

''' + header_anchor

if 'android:id="@+id/moon_home_brand"' not in text:
    if text.count(header_anchor) != 1:
        raise SystemExit("Could not safely locate the home menu insertion point.")
    text = text.replace(header_anchor, header, 1)

version_anchor = '''                    android:id="@+id/version"
                    android:layout_width="0dp"'''
version_replacement = '''                    android:id="@+id/version"
                    android:background="@drawable/moon_home_panel"
                    android:paddingHorizontal="@dimen/_6sdp"
                    android:layout_width="0dp"'''
if 'android:id="@+id/version"\n                    android:background="@drawable/moon_home_panel"' not in text:
    if text.count(version_anchor) != 1:
        raise SystemExit("Could not safely locate the selected-version card.")
    text = text.replace(version_anchor, version_replacement, 1)

play_anchor = '''                    android:id="@+id/play_button"
                    android:layout_width="0dp"'''
play_replacement = '''                    android:id="@+id/play_button"
                    android:background="@drawable/moon_play_button"
                    android:textColor="#FFFFFF"
                    android:textStyle="bold"
                    android:layout_width="0dp"'''
if 'android:id="@+id/play_button"\n                    android:background="@drawable/moon_play_button"' not in text:
    if text.count(play_anchor) != 1:
        raise SystemExit("Could not safely locate the play button.")
    text = text.replace(play_anchor, play_replacement, 1)

path.write_text(text, encoding="utf-8")
print("Moon Launcher home branding, version card and play button applied.")
PY


ICON_DIR="$MODULE/src/main/res/drawable-nodpi"
mkdir -p "$ICON_DIR"
curl --fail --location --silent --show-error --retry 3 --max-time 60 \
  "https://moon-launcher.pages.dev/assets/moon-logo.webp" \
  -o "$ICON_DIR/moon_logo.webp"

python3 - "$ICON_DIR/moon_logo.webp" "$MODULE/src/main/res/mipmap-anydpi-v26/ic_launcher.xml" "$MODULE/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml" "$MODULE/src/main/res/drawable/ic_launcher_background.xml" <<'PY'
from pathlib import Path
import sys

icon = Path(sys.argv[1])
data = icon.read_bytes()
if len(data) < 16 or data[:4] != b"RIFF" or data[8:12] != b"WEBP":
    raise SystemExit("The website icon URL did not return a valid WebP image.")
if len(data) > 2_000_000:
    raise SystemExit("The website icon is unexpectedly large; refusing to package it.")
print(f"Verified official Moon website icon: {len(data)} bytes")

for filename in sys.argv[2:4]:
    path = Path(filename)
    content = path.read_text(encoding="utf-8")
    old = '@mipmap/ic_launcher_foreground'
    new = '@drawable/moon_logo'
    if old in content:
        content = content.replace(old, new)
    elif new not in content:
        raise SystemExit(f"Could not safely update adaptive icon: {path}")
    path.write_text(content, encoding="utf-8")

background = Path(sys.argv[4])
background.write_text("""<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient
        android:angle="45"
        android:startColor="#080916"
        android:centerColor="#21164B"
        android:endColor="#080916"
        android:type="linear" />
    <size android:height="3dp" />
</shape>
""", encoding="utf-8")
PY

grep -Fq 'applicationId = appId' "$BUILD_FILE"
grep -Fq 'launcher_app_name=Moon Launcher' "$MODULE/gradle.properties"
echo "Moon Launcher identity and dark cosmic palette prepared on Zalith Launcher 1."
