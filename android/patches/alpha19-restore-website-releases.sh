#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
ACTIVITY_LAYOUT="$RES/layout/activity_launcher.xml"
ACTIVITY_JAVA="$MODULE/src/main/java/net/kdt/pojavlaunch/LauncherActivity.java"
PROPERTIES="$MODULE/gradle.properties"

for file in "$ACTIVITY_LAYOUT" "$ACTIVITY_JAVA" "$PROPERTIES"; do
  test -s "$file" || { echo "Required source file is missing: $file" >&2; exit 1; }
done

mkdir -p "$RES/drawable"
cat > "$RES/drawable/moon_website_globe_alpha19.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="@android:color/transparent"
        android:strokeColor="#FFFFFFFF"
        android:strokeWidth="1.65"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:pathData="M12,2.4 A9.6,9.6 0,1 0,12 21.6 A9.6,9.6 0,1 0,12 2.4 M2.7,12 H21.3 M12,2.4 C6.9,7.5 6.9,16.5 12,21.6 M12,2.4 C17.1,7.5 17.1,16.5 12,21.6 M4.4,7.2 H19.6 M4.4,16.8 H19.6" />
</vector>
EOF

python3 - "$ACTIVITY_LAYOUT" "$ACTIVITY_JAVA" "$RES/values/strings.xml" "$RES/values-en/strings.xml" "$PROPERTIES" <<'PY'
from pathlib import Path
import re
import sys

layout_path, java_path, ru_path, en_path, properties_path = map(Path, sys.argv[1:6])

# Add the official site shortcut between the catalog group and the settings gear.
layout = layout_path.read_text(encoding="utf-8")
setting_pattern = re.compile(
    r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/setting_button")[^>]*>',
    re.DOTALL
)
matches = list(setting_pattern.finditer(layout))
if len(matches) != 1:
    raise SystemExit(f"Expected exactly one settings gear in the launcher toolbar; found {len(matches)}")

if 'android:id="@+id/moon_website_button"' not in layout:
    catalog_end_pattern = re.compile(
        r'app:layout_constraintEnd_toStartOf="[^"]*setting_button"'
    )
    catalog_end_match = catalog_end_pattern.search(layout)
    if catalog_end_match:
        layout = layout[:catalog_end_match.start()] + (
            'app:layout_constraintEnd_toStartOf="@id/moon_website_button"'
        ) + layout[catalog_end_match.end():]
    else:
        # Some Zalith toolbar variants pin the catalog group to the parent's end.
        # Move that end constraint to the new site shortcut without changing its
        # start/top/bottom anchors.
        group_pattern = re.compile(
            r'<LinearLayout\b(?=[^>]*android:id="@\+id/moon_top_catalog_group")[^>]*>',
            re.DOTALL
        )
        group_match = group_pattern.search(layout)
        if not group_match:
            raise SystemExit("Cannot find the top catalog group in activity_launcher.xml.")
        group_tag = group_match.group(0)
        end_pattern = re.compile(r'app:layout_constraintEnd_toEndOf="[^"]*"')
        if end_pattern.search(group_tag):
            group_tag = end_pattern.sub(
                'app:layout_constraintEnd_toStartOf="@id/moon_website_button"',
                group_tag,
                count=1
            )
        else:
            group_tag = group_tag[:-1] + ' app:layout_constraintEnd_toStartOf="@id/moon_website_button">'
        layout = layout[:group_match.start()] + group_tag + layout[group_match.end():]
    match = setting_pattern.search(layout)
    if not match:
        raise SystemExit("Settings gear disappeared while inserting the official site shortcut.")

    site_button = '''        <LinearLayout
            android:id="@+id/moon_website_button"
            android:layout_width="wrap_content"
            android:layout_height="@dimen/_40sdp"
            android:layout_marginEnd="@dimen/_7sdp"
            android:background="@drawable/moon_top_catalog_button"
            android:clickable="true"
            android:contentDescription="@string/moon_official_site"
            android:focusable="true"
            android:gravity="center"
            android:minWidth="@dimen/_42sdp"
            android:orientation="horizontal"
            android:paddingHorizontal="@dimen/_10sdp"
            app:layout_constraintEnd_toStartOf="@id/setting_button"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent">

            <ImageView
                android:id="@+id/moon_website_icon"
                android:layout_width="@dimen/_18sdp"
                android:layout_height="@dimen/_18sdp"
                android:contentDescription="@null"
                android:scaleType="fitCenter"
                android:src="@drawable/moon_website_globe_alpha19" />

            <TextView
                android:id="@+id/moon_website_label"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_marginStart="@dimen/_6sdp"
                android:singleLine="true"
                android:text="@string/moon_official_site_short"
                android:textColor="#F1EAFF"
                android:textSize="@dimen/_9ssp"
                android:textStyle="bold" />
        </LinearLayout>

'''
    layout = layout[:match.start()] + site_button + layout[match.start():]
layout_path.write_text(layout, encoding="utf-8")

# Add a localized label to the existing Android string resources.
def add_string(path: Path, name: str, value: str) -> None:
    if path.exists():
        content = path.read_text(encoding="utf-8")
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        content = '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n</resources>\n'
    if re.search(rf'<string\s+name="{re.escape(name)}">', content):
        return
    escaped = value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    if "</resources>" not in content:
        raise SystemExit(f"Missing resources closing tag in {path}")
    content = content.replace("</resources>", f'    <string name="{name}">{escaped}</string>\n</resources>')
    path.write_text(content, encoding="utf-8")

add_string(ru_path, "moon_official_site", "Официальный сайт Moon Launcher")
add_string(ru_path, "moon_official_site_short", "САЙТ")
add_string(en_path, "moon_official_site", "Official Moon Launcher website")
add_string(en_path, "moon_official_site_short", "WEBSITE")

# Open the public website in the user's browser; never embed an admin/API token.
java = java_path.read_text(encoding="utf-8")
setup = "    private void setupMoonNavigation() {"
if setup not in java:
    raise SystemExit("Cannot find setupMoonNavigation() in LauncherActivity.")
listener = '''        binding.moonWebsiteButton.setOnClickListener(v -> {
            android.content.Intent siteIntent = new android.content.Intent(
                    android.content.Intent.ACTION_VIEW,
                    android.net.Uri.parse("https://moon-launcher-website-main.layero.app/"));
            startActivity(siteIntent);
        });
'''
if "binding.moonWebsiteButton.setOnClickListener" not in java:
    java = java.replace(setup + "\n", setup + "\n" + listener, 1)

# Existing responsive toolbar hides catalog labels on narrow screens. Apply the
# same rule to the website shortcut and make its width icon-only below 760dp.
visibility_anchor = '''        binding.moonTopCatalogLabel.setVisibility(compact
                ? android.view.View.GONE : android.view.View.VISIBLE);
'''
website_visibility = visibility_anchor + '''        binding.moonWebsiteLabel.setVisibility(compact
                ? android.view.View.GONE : android.view.View.VISIBLE);
'''
if "binding.moonWebsiteLabel.setVisibility" not in java:
    if java.count(visibility_anchor) != 1:
        raise SystemExit("Cannot find the responsive top-catalog label visibility block.")
    java = java.replace(visibility_anchor, website_visibility, 1)

width_anchor = '''        binding.moonTopCatalogButton.setLayoutParams(catalog);
'''
website_width = width_anchor + '''        android.view.ViewGroup.LayoutParams website = binding.moonWebsiteButton.getLayoutParams();
        website.width = compact ? compactWidth : android.view.ViewGroup.LayoutParams.WRAP_CONTENT;
        binding.moonWebsiteButton.setLayoutParams(website);
'''
if "binding.moonWebsiteButton.setLayoutParams(website)" not in java:
    if java.count(width_anchor) != 1:
        raise SystemExit("Cannot find the responsive catalog width block.")
    java = java.replace(width_anchor, website_width, 1)

java_path.write_text(java, encoding="utf-8")

# Alpha 19 version code/name: all subsequent releases are derived from these
# Gradle properties by the publishing workflow, not by a hard-coded tag.
properties = properties_path.read_text(encoding="utf-8")
def set_property(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf'(?m)^{re.escape(key)}=.*$')
    updated, count = pattern.subn(f"{key}={value}", text)
    if count != 1:
        raise SystemExit(f"Expected one {key} in gradle.properties, found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1070")
properties = set_property(properties, "launcher_version_name", "0.5.0-alpha19")
properties_path.write_text(properties, encoding="utf-8")
print("Official Moon website shortcut restored in the launcher toolbar.")
print("The website opens in the browser; narrow layouts show only the globe icon.")
print("Moon Launcher version advanced to 0.5.0-alpha19 (1070).")
PY

test -s "$RES/drawable/moon_website_globe_alpha19.xml"
grep -q 'moon_website_button' "$ACTIVITY_LAYOUT"
grep -q 'moonWebsiteButton.setOnClickListener' "$ACTIVITY_JAVA"
grep -q 'https://moon-launcher-website-main.layero.app/' "$ACTIVITY_JAVA"
grep -Fxq 'launcher_version_code=1070' "$PROPERTIES"
grep -Fxq 'launcher_version_name=0.5.0-alpha19' "$PROPERTIES"
echo "Moon Launcher Alpha 19 website link and version verified."
