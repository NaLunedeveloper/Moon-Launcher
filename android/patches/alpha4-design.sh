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
