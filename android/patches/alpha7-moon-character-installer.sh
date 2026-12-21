#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
JAVA="$MODULE/src/main/java"

mkdir -p "$RES/drawable"

cat > "$RES/drawable/moon_player_panel.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="90" android:startColor="#282044" android:centerColor="#19182E" android:endColor="#111A2C" />
    <corners android:radius="20dp" />
    <stroke android:width="1dp" android:color="#75668F" />
</shape>
EOF

cat > "$RES/drawable/moon_installer_panel.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="0" android:startColor="#211B37" android:centerColor="#19172D" android:endColor="#141B30" />
    <corners android:radius="18dp" />
    <stroke android:width="1dp" android:color="#574B77" />
</shape>
EOF

cat > "$RES/drawable/moon_installer_card.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<selector xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:state_selected="true">
        <shape android:shape="rectangle">
            <corners android:radius="15dp" />
            <gradient android:angle="0" android:startColor="#3B2E5E" android:endColor="#25213F" />
            <stroke android:width="1.5dp" android:color="#9A82E8" />
        </shape>
    </item>
    <item android:state_enabled="false">
        <shape android:shape="rectangle">
            <corners android:radius="15dp" />
            <solid android:color="#211F2D" />
            <stroke android:width="1dp" android:color="#393445" />
        </shape>
    </item>
    <item>
        <ripple android:color="#557E69E8">
            <item>
                <shape android:shape="rectangle">
                    <corners android:radius="15dp" />
                    <gradient android:angle="0" android:startColor="#211E36" android:endColor="#181A2D" />
                    <stroke android:width="1dp" android:color="#3C3658" />
                </shape>
            </item>
        </ripple>
    </item>
</selector>
EOF

cat > "$RES/drawable/moon_installer_input.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <corners android:radius="13dp" />
    <solid android:color="#121426" />
    <stroke android:width="1dp" android:color="#655589" />
</shape>
EOF

cat > "$RES/drawable/moon_installer_cta.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#AAFFFFFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="14dp" />
            <gradient android:angle="0" android:startColor="#9B68F0" android:centerColor="#7959E8" android:endColor="#4A7BE5" />
            <stroke android:width="1dp" android:color="#B9A8FF" />
        </shape>
    </item>
</ripple>
EOF

python3 - "$RES/layout/fragment_launcher.xml" "$RES/layout/fragment_version.xml" "$RES/layout/fragment_install_game.xml" "$JAVA/net/kdt/pojavlaunch/fragments/MainMenuFragment.java" "$JAVA/com/movtery/zalithlauncher/ui/fragment/InstallGameFragment.kt" "$JAVA/com/movtery/zalithlauncher/ui/subassembly/account/MoonHomeCharacterController.kt" <<'PY'
from pathlib import Path
import sys

home_path, selector_path, install_path, menu_path, install_kt_path, controller_path = map(Path, sys.argv[1:7])

# 1) Home screen: a live 3D Minecraft character with the player's nickname above it.
home = home_path.read_text(encoding="utf-8")
brand_marker = '''                <LinearLayout
                    android:id="@+id/moon_home_brand"'''
player_panel = '''                <androidx.constraintlayout.widget.Guideline
                    android:id="@+id/moon_player_split"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:orientation="vertical"
                    app:layout_constraintGuide_percent="0.34" />

                <LinearLayout
                    android:id="@+id/moon_player_panel"
                    android:layout_width="0dp"
                    android:layout_height="0dp"
                    android:layout_marginStart="@dimen/_7sdp"
                    android:layout_marginTop="@dimen/_10sdp"
                    android:layout_marginEnd="@dimen/_6sdp"
                    android:layout_marginBottom="@dimen/_8sdp"
                    android:background="@drawable/moon_player_panel"
                    android:gravity="center_horizontal"
                    android:orientation="vertical"
                    android:paddingHorizontal="@dimen/_7sdp"
                    android:paddingTop="@dimen/_10sdp"
                    android:paddingBottom="@dimen/_8sdp"
                    app:layout_constraintBottom_toTopOf="@id/moon_play_dock"
                    app:layout_constraintEnd_toStartOf="@id/moon_player_split"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintTop_toTopOf="parent">

                    <TextView
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:gravity="center"
                        android:letterSpacing="0.13"
                        android:text="ТВОЙ ПЕРСОНАЖ"
                        android:textColor="#A99AE2"
                        android:textSize="@dimen/_8ssp"
                        android:textStyle="bold" />

                    <TextView
                        android:id="@+id/moon_player_name"
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:layout_marginTop="@dimen/_6sdp"
                        android:ellipsize="middle"
                        android:gravity="center"
                        android:maxLines="1"
                        android:text="Steve"
                        android:textColor="#F4F0FF"
                        android:textSize="@dimen/_15ssp"
                        android:textStyle="bold" />

                    <TextView
                        android:id="@+id/moon_player_provider"
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:layout_marginTop="@dimen/_2sdp"
                        android:gravity="center"
                        android:text="Локальный профиль"
                        android:textColor="#BEB4D4"
                        android:textSize="@dimen/_8ssp" />

                    <com.movtery.zalithlauncher.ui.view.MoonSkinPreviewView
                        android:id="@+id/moon_home_skin_preview"
                        android:layout_width="match_parent"
                        android:layout_height="0dp"
                        android:layout_marginTop="@dimen/_5sdp"
                        android:layout_weight="1"
                        android:minHeight="@dimen/_112sdp"
                        android:contentDescription="3D-персонаж Minecraft" />

                    <TextView
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:gravity="center"
                        android:text="Проведи, чтобы повернуть"
                        android:textColor="#A99AE2"
                        android:textSize="@dimen/_8ssp" />
                </LinearLayout>

'''
if "moon_home_skin_preview" not in home:
    if home.count(brand_marker) != 1:
        raise SystemExit("Cannot locate unique Moon home brand insertion point.")
    home = home.replace(brand_marker, player_panel + brand_marker, 1)

# Move the Moon wordmark and Catalog into the right-hand content area, leaving room for the character.
brand_start = '''                <LinearLayout
                    android:id="@+id/moon_home_brand"'''
brand_end = "\n                </LinearLayout>"
start = home.index(brand_start)
end = home.index(brand_end, start) + len(brand_end) - 1
brand_block = home[start:end]
brand_block = brand_block.replace(
    'app:layout_constraintStart_toStartOf="parent"',
    'app:layout_constraintStart_toEndOf="@id/moon_player_split"', 1
)
if 'app:layout_constraintEnd_toEndOf="parent"' not in brand_block:
    raise SystemExit("Moon home brand has no end constraint.")
home = home[:start] + brand_block + home[end:]

catalog_start = home.index('                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout\n                    android:id="@+id/moon_catalog_button"')
catalog_end = home.index('                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>', catalog_start) + len("                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>")
catalog_block = home[catalog_start:catalog_end]
catalog_block = catalog_block.replace(
    'app:layout_constraintStart_toStartOf="parent"',
    'app:layout_constraintStart_toEndOf="@id/moon_player_split"', 1
)
home = home[:catalog_start] + catalog_block + home[catalog_end:]

# Keep both home shortcuts in the content column to the right of the 3D player.
mod_catalog_id = home.index('android:id="@+id/moon_mod_catalog_button"')
mod_catalog_start = home.rfind('<com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout', 0, mod_catalog_id)
if mod_catalog_start < 0:
    raise SystemExit("Cannot locate Modrinth / CurseForge home button.")
mod_catalog_end = home.index('                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>', mod_catalog_start) + len("                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>")
mod_catalog_block = home[mod_catalog_start:mod_catalog_end]
mod_catalog_block = mod_catalog_block.replace(
    'app:layout_constraintStart_toStartOf="parent"',
    'app:layout_constraintStart_toEndOf="@id/moon_player_split"', 1
)
home = home[:mod_catalog_start] + mod_catalog_block + home[mod_catalog_end:]
home_path.write_text(home, encoding="utf-8")

# 2) Step one: a more polished Minecraft version picker.
selector = selector_path.read_text(encoding="utf-8")
tab_marker = '''            <com.google.android.material.tabs.TabLayout
                android:id="@+id/version_tab"'''
selector_header = '''            <LinearLayout
                android:id="@+id/moon_install_selector_header"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_10sdp"
                android:layout_marginTop="@dimen/_10sdp"
                android:background="@drawable/moon_hero_panel"
                android:orientation="vertical"
                android:paddingHorizontal="@dimen/_14sdp"
                android:paddingVertical="@dimen/_11sdp"
                app:layout_constraintTop_toTopOf="parent">

                <TextView
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:letterSpacing="0.14"
                    android:text="MOON INSTALLER  •  ШАГ 01"
                    android:textColor="#C5B6FF"
                    android:textSize="@dimen/_8ssp"
                    android:textStyle="bold" />

                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_4sdp"
                    android:text="Выбери версию Minecraft"
                    android:textColor="#F6F1FF"
                    android:textSize="@dimen/_15ssp"
                    android:textStyle="bold" />

                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_2sdp"
                    android:text="Сначала выбери базовую версию, затем настрой загрузчики."
                    android:textColor="#C7BFE0"
                    android:textSize="@dimen/_9ssp" />
            </LinearLayout>

'''
if "moon_install_selector_header" not in selector:
    if selector.count(tab_marker) != 1:
        raise SystemExit("Cannot locate version selector tabs.")
    selector = selector.replace(tab_marker, selector_header + tab_marker, 1)
selector = selector.replace(
    '''                android:layout_marginTop="@dimen/_8sdp"
                android:background="@drawable/background_item"''',
    '''                android:layout_marginTop="@dimen/_10sdp"
                android:background="@drawable/moon_installer_card"''',
    1
)
selector = selector.replace(
    '''                app:layout_constraintTop_toTopOf="parent"
                app:tabGravity="fill"''',
    '''                app:layout_constraintTop_toBottomOf="@id/moon_install_selector_header"
                app:tabGravity="fill"''',
    1
)
selector = selector.replace('@drawable/background_card', '@drawable/moon_installer_panel')
selector = selector.replace('@drawable/background_item', '@drawable/moon_installer_card')
selector = selector.replace('@drawable/background_edit_box', '@drawable/moon_installer_input')
selector = selector.replace(
    '''                android:hint="@string/generic_search"
                android:paddingHorizontal="@dimen/_8sdp"''',
    '''                android:hint="Поиск версии Minecraft"
                android:textColor="#F4F0FF"
                android:textColorHint="#A99FBF"
                android:paddingHorizontal="@dimen/_10sdp"''',
    1
)
selector_path.write_text(selector, encoding="utf-8")

# 3) Step two: rename the build, pick compatible loaders, and use an obvious install action.
install = install_path.read_text(encoding="utf-8")
root_marker = '''    <androidx.constraintlayout.widget.ConstraintLayout
        android:id="@+id/name_layout"'''
install_header = '''    <LinearLayout
        android:id="@+id/moon_install_builder_header"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_8sdp"
        android:background="@drawable/moon_hero_panel"
        android:orientation="vertical"
        android:paddingHorizontal="@dimen/_16sdp"
        android:paddingVertical="@dimen/_12sdp">

        <TextView
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:letterSpacing="0.14"
            android:text="MOON INSTALLER  •  ШАГ 02"
            android:textColor="#C5B6FF"
            android:textSize="@dimen/_8ssp"
            android:textStyle="bold" />

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="@dimen/_4sdp"
            android:text="Настрой свою сборку"
            android:textColor="#F6F1FF"
            android:textSize="@dimen/_17ssp"
            android:textStyle="bold" />

        <TextView
            android:id="@+id/moon_install_mc_version"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="@dimen/_3sdp"
            android:text="Minecraft"
            android:textColor="#C8BDE3"
            android:textSize="@dimen/_10ssp" />

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="@dimen/_4sdp"
            android:text="Добавь совместимые загрузчики и придумай название профиля."
            android:textColor="#C8BDE3"
            android:textSize="@dimen/_9ssp" />
    </LinearLayout>

'''
if "moon_install_builder_header" not in install:
    if install.count(root_marker) != 1:
        raise SystemExit("Cannot locate install builder name panel.")
    install = install.replace(root_marker, install_header + root_marker, 1)

install = install.replace(
    '''        android:layout_marginTop="@dimen/_12sdp"
        android:background="@drawable/background_item"''',
    '''        android:layout_marginTop="@dimen/_8sdp"
        android:background="@drawable/moon_installer_panel"''',
    1
)
install = install.replace('@drawable/background_card', '@drawable/moon_installer_panel')
install = install.replace('@drawable/background_item', '@drawable/moon_installer_card')
install = install.replace('@drawable/background_edit_box', '@drawable/moon_installer_input')

# The icon-only download image becomes a large, labelled CTA; the Kotlin click handler remains the same.
old_install_button = '''        <ImageView
            android:id="@+id/install"
            android:layout_width="@dimen/_28sdp"
            android:layout_height="@dimen/_28sdp"
            android:layout_marginEnd="@dimen/_8sdp"
            android:src="@drawable/ic_download"
            android:background="?attr/selectableItemBackgroundBorderless"
            app:layout_constraintBottom_toBottomOf="parent"
            app:layout_constraintEnd_toEndOf="parent"
            app:layout_constraintTop_toTopOf="parent" />'''
new_install_button = '''        <com.movtery.zalithlauncher.ui.view.AnimButton
            android:id="@+id/install"
            android:layout_width="@dimen/_108sdp"
            android:layout_height="@dimen/_42sdp"
            android:layout_marginEnd="@dimen/_5sdp"
            android:background="@drawable/moon_installer_cta"
            android:text="Установить"
            android:textAllCaps="false"
            android:textColor="#FFFFFF"
            android:textSize="@dimen/_10ssp"
            android:textStyle="bold"
            app:layout_constraintBottom_toBottomOf="parent"
            app:layout_constraintEnd_toEndOf="parent"
            app:layout_constraintTop_toTopOf="parent" />'''
if old_install_button in install:
    install = install.replace(old_install_button, new_install_button, 1)
elif 'android:id="@+id/install"' not in install:
    raise SystemExit("Cannot locate install action button.")

# A separate component section makes the available loader choices explicit.
addons_marker = '''    <ScrollView
        android:id="@+id/addons_layout"'''
addons_title = '''    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_10sdp"
        android:layout_marginBottom="@dimen/_5sdp"
        android:orientation="vertical">

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:letterSpacing="0.08"
            android:text="ЗАГРУЗЧИКИ И ДОПОЛНЕНИЯ"
            android:textColor="#B8A7EA"
            android:textSize="@dimen/_9ssp"
            android:textStyle="bold" />

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="@dimen/_2sdp"
            android:text="Выбери нужные компоненты. Moon проверит их совместимость."
            android:textColor="#AAA4C2"
            android:textSize="@dimen/_8ssp" />
    </LinearLayout>

'''
if "ЗАГРУЗЧИКИ И ДОПОЛНЕНИЯ" not in install:
    if install.count(addons_marker) != 1:
        raise SystemExit("Cannot locate add-on scroll container.")
    install = install.replace(addons_marker, addons_title + addons_marker, 1)

install = install.replace(
    '''        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_8sdp">''',
    '''        android:layout_height="0dp"
        android:layout_weight="1"
        android:layout_marginTop="@dimen/_4sdp"
        android:fillViewport="true"
        android:scrollbars="none">''',
    1
)
install_path.write_text(install, encoding="utf-8")

# 4) A small controller keeps the home preview synchronized with the active account and skin cache.
controller = r'''package com.movtery.zalithlauncher.ui.subassembly.account

import android.content.Context
import android.view.View
import android.widget.TextView
import com.movtery.zalithlauncher.R
import com.movtery.zalithlauncher.feature.accounts.AccountUtils
import com.movtery.zalithlauncher.feature.accounts.AccountsManager
import com.movtery.zalithlauncher.task.Task
import com.movtery.zalithlauncher.task.TaskExecutors
import com.movtery.zalithlauncher.ui.view.MoonSkinPreviewView
import com.movtery.zalithlauncher.utils.path.PathManager
import com.movtery.zalithlauncher.utils.skin.ElySkinDownloader
import java.io.File

/**
 * Keeps the home-screen character preview in sync with the selected Minecraft account.
 * Local PNG skins take priority, followed by the regular game skin cache and public Ely.by skins.
 */
class MoonHomeCharacterController(private val root: View) {
    fun refresh() {
        val context = root.context
        val preview = root.findViewById<MoonSkinPreviewView>(R.id.moon_home_skin_preview) ?: return
        val name = root.findViewById<TextView>(R.id.moon_player_name)
        val provider = root.findViewById<TextView>(R.id.moon_player_provider)
        val account = AccountsManager.currentAccount

        if (account == null) {
            name?.text = "Steve"
            provider?.text = "Локальный профиль"
            preview.setSkinFile(null)
            return
        }

        val selectedName = account.username?.takeIf { it.isNotBlank() } ?: "Minecraft"
        name?.text = selectedName
        provider?.text = AccountUtils.getAccountTypeName(context, account)

        val customSkin = File(
            context.getDir("moon_skins", Context.MODE_PRIVATE),
            account.uniqueUUID + ".png"
        )
        val syncedSkin = File(PathManager.DIR_USER_SKIN, account.uniqueUUID + ".png")
        preview.setSkinFile(if (customSkin.isFile) customSkin else syncedSkin.takeIf { it.isFile })

        val isElyAccount = account.accountType.equals("Ely.by", true) ||
            account.otherBaseUrl?.contains("ely.by", true) == true
        if (isElyAccount && !customSkin.isFile) {
            val selectedUuid = account.uniqueUUID
            Task.runTask {
                ElySkinDownloader.downloadSkin(selectedName, syncedSkin)
            }.ended(TaskExecutors.getAndroidUI()) { model ->
                if (AccountsManager.currentAccount?.uniqueUUID == selectedUuid &&
                    !customSkin.isFile && model != null
                ) {
                    preview.setSkinFile(syncedSkin, model)
                }
            }.execute()
        }
    }
}
'''
controller_path.write_text(controller, encoding="utf-8")

# Attach the controller to MainMenuFragment's existing account update flow.
menu = menu_path.read_text(encoding="utf-8")
controller_import = "import com.movtery.zalithlauncher.ui.subassembly.account.MoonHomeCharacterController;\n"
account_import = "import com.movtery.zalithlauncher.ui.subassembly.account.AccountViewWrapper;\n"
if controller_import not in menu:
    if menu.count(account_import) != 1:
        raise SystemExit("Cannot locate unique AccountViewWrapper import in MainMenuFragment.")
    menu = menu.replace(account_import, controller_import, 1)

account_field = "    private AccountViewWrapper accountViewWrapper;\n"
binding_field = "    private FragmentLauncherBinding binding;\n"
if "private MoonHomeCharacterController moonHomeCharacterController;" not in menu:
    if menu.count(binding_field) != 1:
        raise SystemExit("Cannot locate MainMenuFragment binding field.")
    menu = menu.replace(binding_field, binding_field + "    private MoonHomeCharacterController moonHomeCharacterController;\n", 1)
if account_field in menu:
    menu = menu.replace(account_field, "", 1)

needle = """        accountViewWrapper = new AccountViewWrapper(this, binding.viewAccount);
        accountViewWrapper.refreshAccountInfo();
        return binding.getRoot();"""
replacement = """        moonHomeCharacterController = new MoonHomeCharacterController(binding.getRoot());
        moonHomeCharacterController.refresh();
        return binding.getRoot();"""
if needle in menu:
    menu = menu.replace(needle, replacement, 1)
elif "moonHomeCharacterController = new MoonHomeCharacterController" not in menu:
    raise SystemExit("Cannot connect character preview to MainMenuFragment.onCreateView.")

old_event = """    public void event(AccountUpdateEvent event) {
        if (accountViewWrapper != null) accountViewWrapper.refreshAccountInfo();
    }"""
new_event = """    public void event(AccountUpdateEvent event) {
        if (moonHomeCharacterController != null) moonHomeCharacterController.refresh();
    }"""
if old_event in menu:
    menu = menu.replace(old_event, new_event, 1)
elif "moonHomeCharacterController.refresh();" not in menu:
    raise SystemExit("Cannot connect character refresh to AccountUpdateEvent.")

if "protected void onDestroyView()" not in menu:
    marker = """    private void runInstallerWithConfirmation(boolean isCustomArgs) {"""
    destroy = """    @Override
    public void onDestroyView() {
        moonHomeCharacterController = null;
        binding = null;
        super.onDestroyView();
    }

"""
    if menu.count(marker) != 1:
        raise SystemExit("Cannot locate MainMenuFragment view cleanup insertion point.")
    menu = menu.replace(marker, destroy + marker, 1)

menu_path.write_text(menu, encoding="utf-8")

# Reflect the Minecraft base version in the second installation step's summary.
install_kt = install_kt_path.read_text(encoding="utf-8")
name_line = '''            nameEdit.setText(mcVersion)'''
if 'moonInstallMcVersion.text = "Minecraft $mcVersion"' not in install_kt:
    if install_kt.count(name_line) != 1:
        raise SystemExit("Cannot locate InstallGameFragment name initialization.")
    install_kt = install_kt.replace(
        name_line,
        name_line + '''
            moonInstallMcVersion.text = "Minecraft $mcVersion"''',
        1
    )
install_kt_path.write_text(install_kt, encoding="utf-8")

print("Moon left-side 3D player card, live nickname/skin sync, and two-step version installer UI installed.")
PY

echo "Moon character and installer UI patch applied."
