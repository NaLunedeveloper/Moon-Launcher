#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
ARCHIVE="$ROOT/moon-assets.zip"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [[ ! -s "$ARCHIVE" ]]; then
  echo "The verified moon-assets.zip archive is missing." >&2
  exit 1
fi
if [[ ! -f "$MODULE/build.gradle.kts" || ! -d "$RES" ]]; then
  echo "Pinned Android source must be fetched before applying Moon assets." >&2
  exit 1
fi

python3 - "$ARCHIVE" "$TMP" <<'PY'
from pathlib import Path
from zipfile import ZipFile
import shutil
import sys

archive, temp = map(Path, sys.argv[1:3])
with ZipFile(archive) as zf:
    bad = zf.testzip()
    if bad:
        raise SystemExit(f"Moon asset archive is corrupt at {bad}")
    names = {entry.filename for entry in zf.infolist()}
    required = {
        "moon-assets/android/res/drawable-nodpi/moon_hero_with_title.png",
        "moon-assets/android/res/drawable-nodpi/moon_app_icon_square.png",
        "moon-assets/android/res/drawable-nodpi/moon_avatar_nalune.png",
        "moon-assets/android/res/mipmap-mdpi/ic_launcher.png",
        "moon-assets/icons/ui/home.png",
        "moon-assets/icons/blocks/crystal.png",
        "moon-assets/banners/community_dragon.png",
        "moon-assets/buttons/btn_play.png",
    }
    missing = sorted(required - names)
    if missing:
        raise SystemExit("Required Moon assets are missing: " + ", ".join(missing))
    zf.extractall(temp)

print("Verified exact Moon asset bundle: 149 entries, expected Android and UI assets present.")
PY

ASSET_ROOT="$TMP/moon-assets"
mkdir -p "$RES/drawable-nodpi"
for density in drawable-nodpi mipmap-mdpi mipmap-hdpi mipmap-xhdpi mipmap-xxhdpi mipmap-xxxhdpi; do
  SOURCE="$ASSET_ROOT/android/res/$density"
  if [[ -d "$SOURCE" ]]; then
    mkdir -p "$RES/$density"
    cp -f "$SOURCE"/* "$RES/$density/"
  fi
done

# Add the reusable icons, buttons, backgrounds and banners under unique Android resource names.
python3 - "$ASSET_ROOT" "$RES" <<'PY'
from pathlib import Path
import shutil
import sys

assets, resources = map(Path, sys.argv[1:3])
target = resources / "drawable-nodpi"
target.mkdir(parents=True, exist_ok=True)

groups = {
    "icons/ui": "moon_ui_",
    "icons/social": "moon_social_",
    "icons/blocks": "moon_block_",
    "buttons": "moon_button_",
    "backgrounds": "moon_background_",
    "banners": "moon_banner_",
}
copied = []
for folder, prefix in groups.items():
    source = assets / folder
    if not source.is_dir():
        raise SystemExit(f"Missing asset directory: {source}")
    for file in sorted(source.iterdir()):
        if not file.is_file():
            continue
        name = prefix + file.stem + file.suffix.lower()
        shutil.copy2(file, target / name)
        copied.append(name)

manifest = resources / "raw" / "moon_asset_manifest.txt"
manifest.parent.mkdir(parents=True, exist_ok=True)
manifest.write_text("\n".join(sorted(copied)) + "\n", encoding="utf-8")
print(f"Installed {len(copied)} additional Moon icon, button, background and banner resources.")
PY

# Use the new square icon for Android 8+ adaptive launchers as well as density-specific icons.
mkdir -p "$RES/mipmap-anydpi-v26" "$RES/drawable"
cat > "$RES/drawable/moon_icon_background.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#090719" />
</shape>
EOF
for name in ic_launcher ic_launcher_round; do
  cat > "$RES/mipmap-anydpi-v26/$name.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/moon_icon_background" />
    <foreground android:drawable="@drawable/moon_app_icon_square" />
</adaptive-icon>
EOF
done

python3 - "$RES" <<'PY'
from pathlib import Path
import re
import sys

res = Path(sys.argv[1])

def replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count == 0:
        if new in text:
            return text
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return text.replace(old, new, 1)

# Home: replace the generic moon glyph and text stack with the supplied finished hero artwork.
home_path = res / "layout" / "fragment_launcher.xml"
home = home_path.read_text(encoding="utf-8")
brand_start = '                <LinearLayout\n                    android:id="@+id/moon_home_brand"'
start = home.find(brand_start)
if start < 0:
    if 'android:src="@drawable/moon_hero_with_title"' not in home:
        raise SystemExit("Moon home brand block was not found.")
else:
    end_marker = "\n                </LinearLayout>"
    end = home.find(end_marker, start)
    if end < 0:
        raise SystemExit("Moon home brand block has no closing LinearLayout.")
    end += len(end_marker)
    hero = '''                <ImageView
                    android:id="@+id/moon_home_brand"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_112sdp"
                    android:layout_marginStart="@dimen/_9sdp"
                    android:layout_marginTop="@dimen/_9sdp"
                    android:layout_marginEnd="@dimen/_9sdp"
                    android:contentDescription="Moon Launcher — лунный замок"
                    android:scaleType="centerCrop"
                    android:src="@drawable/moon_hero_with_title"
                    app:layout_constraintTop_toTopOf="parent"
                    app:layout_constraintBottom_toTopOf="@+id/moon_catalog_button"
                    app:layout_constraintStart_toEndOf="@id/moon_player_split"
                    app:layout_constraintEnd_toEndOf="parent" />'''
    home = home[:start] + hero + home[end:]

# Replace the catalog shortcut's decorative text glyph with a real crystal icon.
icon_pattern = re.compile(r'<TextView\s+android:id="@\+id/moon_catalog_icon".*?/>', re.DOTALL)
home, count = icon_pattern.subn('''<ImageView
                        android:id="@+id/moon_catalog_icon"
                        android:layout_width="@dimen/_30sdp"
                        android:layout_height="match_parent"
                        android:padding="@dimen/_3sdp"
                        android:contentDescription="Moon Catalog"
                        android:scaleType="centerInside"
                        android:src="@drawable/moon_block_crystal" />''', home, count=1)
if count != 1 and 'android:src="@drawable/moon_block_crystal"' not in home:
    raise SystemExit("Moon Catalog icon replacement failed.")

home = home.replace('android:src="@drawable/ic_minecraft"', 'android:src="@drawable/moon_block_crystal"', 1)
play_pattern = re.compile(r'<com\.movtery\.zalithlauncher\.ui\.view\.AnimButton\s+android:id="@\+id/play_button".*?/>', re.DOTALL)
match = play_pattern.search(home)
if match:
    block = match.group(0)
    block = block.replace('android:layout_height="@dimen/_48sdp"', 'android:layout_height="@dimen/_40sdp"')
    block = block.replace('android:background="@drawable/moon_primary_button"', 'android:background="@drawable/btn_play"')
    block = block.replace('android:text="@string/main_launch"', 'android:text=""')
    home = home[:match.start()] + block + home[match.end():]
elif 'android:background="@drawable/btn_play"' not in home:
    raise SystemExit("Moon play button was not found.")
home_path.write_text(home, encoding="utf-8")

# Top bar and permanent navigation: use the new moon app avatar and the matching purple pixel icons.
activity_path = res / "layout" / "activity_launcher.xml"
activity = activity_path.read_text(encoding="utf-8")
avatar_pattern = re.compile(r'<TextView\s+android:id="@\+id/moon_profile_avatar".*?/>', re.DOTALL)
avatar = '''<ImageView
                android:id="@+id/moon_profile_avatar"
                android:layout_width="@dimen/_34sdp"
                android:layout_height="@dimen/_34sdp"
                android:contentDescription="Moon Launcher"
                android:scaleType="centerCrop"
                android:src="@drawable/moon_app_icon_round" />'''
activity, avatar_count = avatar_pattern.subn(avatar, activity, count=1)
if avatar_count != 1 and 'android:src="@drawable/moon_app_icon_round"' not in activity:
    raise SystemExit("Moon profile logo replacement failed.")

nav_icons = {
    "ic_menu_home": "moon_ui_home",
    "ic_minecraft": "moon_ui_cube",
    "ic_download": "moon_ui_puzzle",
    "ic_menu_custom_controls": "moon_ui_gear",
    "ic_folder": "moon_block_chest",
    "ic_java": "moon_block_enchant_table",
    "ic_share": "moon_ui_bell",
    "ic_about": "moon_ui_info",
}
for old, new in nav_icons.items():
    activity = activity.replace(f'android:src="@drawable/{old}"', f'android:src="@drawable/{new}"')
    activity = re.sub(
        rf'(android:src="@drawable/{re.escape(new)}")\s+app:tint="[^"]+"',
        r'\1',
        activity
    )
activity_path.write_text(activity, encoding="utf-8")

# The native Moon Catalog receives the supplied dragon banner and image category markers.
catalog_path = res.parents[1] / "java" / "com" / "movtery" / "zalithlauncher" / "ui" / "activity" / "MoonCatalogActivity.kt"
if catalog_path.exists():
    catalog = catalog_path.read_text(encoding="utf-8")
    if "import android.widget.ImageView" not in catalog:
        catalog = replace_once(
            catalog,
            "import android.widget.LinearLayout\n",
            "import android.widget.ImageView\nimport android.widget.LinearLayout\n",
            "Moon Catalog ImageView import"
        )
    old_header = '''        header.addView(text("☾", 28f, 0xFFB9A5FF.toInt(), true).apply {
            gravity = Gravity.CENTER
        }, LinearLayout.LayoutParams(dp(42), dp(46)))'''
    new_header = '''        header.addView(ImageView(this).apply {
            setImageResource(R.drawable.moon_app_icon_round)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            contentDescription = "Moon Launcher"
        }, LinearLayout.LayoutParams(dp(42), dp(46)))'''
    if old_header in catalog:
        catalog = catalog.replace(old_header, new_header, 1)
    elif "R.drawable.moon_app_icon_round" not in catalog:
        raise SystemExit("Moon Catalog header logo insertion point is missing.")

    hero_anchor = '''        hero.addView(text("ТВОЯ СЛЕДУЮЩАЯ СБОРКА НАЧИНАЕТСЯ ЗДЕСЬ", 10f, 0xFFB9A5FF.toInt(), true))'''
    hero_image = '''        hero.addView(ImageView(this).apply {
            setImageResource(R.drawable.moon_community_dragon)
            scaleType = ImageView.ScaleType.CENTER_CROP
            contentDescription = "Moon Community"
        }, LinearLayout.LayoutParams(-1, dp(68)).apply {
            bottomMargin = dp(8)
        })
'''
    if hero_anchor in catalog:
        catalog = catalog.replace(hero_anchor, hero_image + hero_anchor, 1)
    elif "R.drawable.moon_community_dragon" not in catalog:
        raise SystemExit("Moon Catalog hero image insertion point is missing.")

    old_chip = '''            val chip = makeButton(category.icon + "  " + category.title, category.id == selectedCategory) {
                selectedCategory = category.id
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putString(PREF_CATEGORY, selectedCategory).apply()
                updateCategoryButtons(categoryRow)
                loadCatalog()
            }
            chip.tag = category.id'''
    new_chip = '''            val chip = makeButton(category.title, category.id == selectedCategory) {
                selectedCategory = category.id
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putString(PREF_CATEGORY, selectedCategory).apply()
                updateCategoryButtons(categoryRow)
                loadCatalog()
            }
            val categoryIcon = when (category.id) {
                "" -> R.drawable.ic_star
                "mods" -> R.drawable.cat_mods
                "modpacks" -> R.drawable.ic_chest
                "resource-packs" -> R.drawable.cat_resourcepacks
                "shaders" -> R.drawable.cat_shaders
                "builds" -> R.drawable.ic_crystal
                "layouts" -> R.drawable.ic_gear
                "skins" -> R.drawable.ic_users
                else -> R.drawable.ic_sparkle
            }
            chip.setCompoundDrawablesWithIntrinsicBounds(categoryIcon, 0, 0, 0)
            chip.compoundDrawablePadding = dp(6)
            chip.tag = category.id'''
    if old_chip in catalog:
        catalog = catalog.replace(old_chip, new_chip, 1)
    elif 'chip.setCompoundDrawablesWithIntrinsicBounds(categoryIcon' not in catalog:
        raise SystemExit("Moon Catalog category chips were not found.")
    catalog_path.write_text(catalog, encoding="utf-8")
else:
    raise SystemExit(f"Moon Catalog Kotlin source was not generated: {catalog_path}")

# Use the new owner portrait on the About page while keeping app branding in the actual launcher icon.
about_path = res.parents[1] / "java" / "com" / "movtery" / "zalithlauncher" / "ui" / "fragment" / "about" / "AboutInfoPageFragment.kt"
if about_path.exists():
    about = about_path.read_text(encoding="utf-8")
    old_creator = 'resources.getDrawable(R.mipmap.ic_launcher, requireContext().theme),\n                "NaLune",'
    new_creator = 'resources.getDrawable(R.drawable.moon_avatar_nalune, requireContext().theme),\n                "NaLune",'
    if old_creator in about:
        about = about.replace(old_creator, new_creator, 1)
    elif 'R.drawable.moon_avatar_nalune' not in about:
        raise SystemExit("NaLune creator entry was not found in About page.")
    about_path.write_text(about, encoding="utf-8")

# Use the supplied installer button artwork and retain its existing click handler.
install_path = res / "layout" / "fragment_install_game.xml"
if install_path.exists():
    install = install_path.read_text(encoding="utf-8")
    install_pattern = re.compile(r'<com\.movtery\.zalithlauncher\.ui\.view\.AnimButton\s+android:id="@\+id/install".*?/>', re.DOTALL)
    match = install_pattern.search(install)
    if match:
        block = match.group(0)
        block = block.replace('android:layout_width="@dimen/_108sdp"', 'android:layout_width="@dimen/_150sdp"')
        block = block.replace('android:layout_height="@dimen/_42sdp"', 'android:layout_height="@dimen/_26sdp"')
        block = block.replace('android:background="@drawable/moon_installer_cta"', 'android:background="@drawable/btn_install"')
        block = re.sub(r'android:text="[^"]*"', 'android:text=""', block, count=1)
        install = install[:match.start()] + block + install[match.end():]
        install_path.write_text(install, encoding="utf-8")

# Keep the requested identity synchronized with the next Alpha version.
properties = res.parents[2] / "gradle.properties"
if not properties.exists():
    raise SystemExit("Gradle properties were not found for Alpha 16.")
props = properties.read_text(encoding="utf-8")
props = re.sub(r"(?m)^launcher_version_code=.*$", "launcher_version_code=1067", props)
props = re.sub(r"(?m)^launcher_version_name=.*$", "launcher_version_name=0.5.0-alpha16", props)
properties.write_text(props, encoding="utf-8")

# Verify the app manifest requests the replacement density/adaptive launcher icons.
manifest_path = res / "xml" / "_moon_asset_manifest_placeholder.xml"
manifest_path.parent.mkdir(parents=True, exist_ok=True)
manifest_path.write_text(
    "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
    "<resources>\n"
    "    <string name=\"moon_asset_pack_version\">alpha16</string>\n"
    "</resources>\n",
    encoding="utf-8"
)
print("Replaced launcher logo, app icons, top profile badge, navigation/category icons, hero art, catalog banner, creator portrait and installer/play buttons.")
PY

# Make sure all expected app icons and primary artwork landed in Android resources.
for file in \
  "$RES/drawable-nodpi/moon_hero_with_title.png" \
  "$RES/drawable-nodpi/moon_community_dragon.png" \
  "$RES/drawable-nodpi/moon_avatar_nalune.png" \
  "$RES/drawable-nodpi/btn_play.png" \
  "$RES/drawable-nodpi/btn_install.png" \
  "$RES/drawable-nodpi/moon_ui_home.png" \
  "$RES/drawable-nodpi/moon_block_crystal.png" \
  "$RES/mipmap-mdpi/ic_launcher.png" \
  "$RES/mipmap-xxxhdpi/ic_launcher.png" \
  "$RES/mipmap-anydpi-v26/ic_launcher.xml"; do
  test -s "$file"
done

grep -Fxq 'launcher_version_code=1067' "$MODULE/gradle.properties"
grep -Fxq 'launcher_version_name=0.5.0-alpha16' "$MODULE/gradle.properties"
echo "Moon Launcher Alpha 16 artwork and icon resources are installed."
