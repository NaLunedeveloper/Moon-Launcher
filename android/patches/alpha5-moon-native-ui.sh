#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
JAVA="$MODULE/src/main/java"

mkdir -p "$RES/drawable"

cat > "$RES/drawable/moon_surface_card.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="18dp" />
    <solid android:color="#151427" />
    <stroke android:width="1dp" android:color="#302B50" />
</shape>
EOF

cat > "$RES/drawable/moon_menu_item.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#557E69E8">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="13dp" />
            <solid android:color="#1B1931" />
            <stroke android:width="1dp" android:color="#34304F" />
        </shape>
    </item>
</ripple>
EOF

cat > "$RES/drawable/moon_input_field.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="12dp" />
    <solid android:color="#1A1830" />
    <stroke android:width="1dp" android:color="#49406B" />
</shape>
EOF

cat > "$RES/drawable/moon_toolbar.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="0" android:startColor="#17132D" android:centerColor="#14182F" android:endColor="#101A32" />
    <stroke android:width="1dp" android:color="#30284F" />
</shape>
EOF

cat > "$RES/drawable/moon_hero_panel.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <corners android:radius="20dp" />
    <gradient android:angle="0" android:startColor="#30265D" android:centerColor="#211D45" android:endColor="#14243D" />
    <stroke android:width="1dp" android:color="#7767B7" />
</shape>
EOF

cat > "$RES/drawable/moon_primary_button.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#99FFFFFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="15dp" />
            <gradient android:angle="0" android:startColor="#8B5CF6" android:centerColor="#7059E5" android:endColor="#3B82D9" />
            <stroke android:width="1dp" android:color="#BBAEFFFF" />
        </shape>
    </item>
</ripple>
EOF

cat > "$RES/layout/fragment_launcher.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<androidx.constraintlayout.widget.ConstraintLayout xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:app="http://schemas.android.com/apk/res-auto"
    xmlns:tools="http://schemas.android.com/tools"
    android:id="@+id/fragment_menu_main"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@android:color/transparent"
    tools:ignore="ContentDescription">

    <androidx.constraintlayout.widget.ConstraintLayout
        android:id="@+id/launcher_menu"
        android:layout_width="0dp"
        android:layout_height="match_parent"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintEnd_toStartOf="@+id/play_layout"
        app:layout_constraintHorizontal_weight="7.0"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toTopOf="parent">

        <ScrollView
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:clipToPadding="false"
            android:fillViewport="true"
            android:scrollbars="none"
            app:layout_constraintBottom_toBottomOf="parent"
            app:layout_constraintEnd_toEndOf="parent"
            app:layout_constraintStart_toStartOf="parent"
            app:layout_constraintTop_toTopOf="parent">

            <LinearLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:orientation="vertical"
                android:paddingStart="@dimen/_14sdp"
                android:paddingTop="@dimen/_14sdp"
                android:paddingEnd="@dimen/_10sdp"
                android:paddingBottom="@dimen/_16sdp">

                <androidx.appcompat.widget.LinearLayoutCompat
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:background="@drawable/moon_hero_panel"
                    android:gravity="center_vertical"
                    android:orientation="horizontal"
                    android:paddingHorizontal="@dimen/_16sdp"
                    android:paddingVertical="@dimen/_16sdp">

                    <TextView
                        android:layout_width="@dimen/_54sdp"
                        android:layout_height="wrap_content"
                        android:gravity="center"
                        android:text="☾"
                        android:textColor="#D6C8FF"
                        android:textSize="@dimen/_40ssp" />

                    <LinearLayout
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_weight="1"
                        android:orientation="vertical">

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:letterSpacing="0.12"
                            android:text="MOON LAUNCHER"
                            android:textColor="#F4F0FF"
                            android:textSize="@dimen/_19ssp"
                            android:textStyle="bold" />

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:layout_marginTop="@dimen/_4sdp"
                            android:text="ТВОЙ МИР. ТВОИ ПРАВИЛА."
                            android:textColor="#D2C7FF"
                            android:textSize="@dimen/_10ssp"
                            android:textStyle="bold" />

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:layout_marginTop="@dimen/_4sdp"
                            android:text="Запускай Minecraft, собирай свой стиль и открывай новые возможности."
                            android:textColor="#C5C0D8"
                            android:textSize="@dimen/_10ssp" />
                    </LinearLayout>
                </androidx.appcompat.widget.LinearLayoutCompat>

                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_18sdp"
                    android:layout_marginBottom="@dimen/_8sdp"
                    android:letterSpacing="0.12"
                    android:text="ТВОЯ БИБЛИОТЕКА MOON"
                    android:textColor="#A99AE2"
                    android:textSize="@dimen/_9ssp"
                    android:textStyle="bold" />

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/moon_catalog_button"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_14sdp"
                    android:paddingVertical="@dimen/_13sdp"
                    app:ripple_for_relative="true">

                    <TextView
                        android:id="@+id/moon_catalog_icon"
                        android:layout_width="@dimen/_38sdp"
                        android:layout_height="@dimen/_38sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:background="@drawable/moon_hero_panel"
                        android:gravity="center"
                        android:text="✦"
                        android:textColor="#E7DEFF"
                        android:textSize="@dimen/_20ssp" />

                    <TextView
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_14sdp"
                        android:layout_marginEnd="@dimen/_8sdp"
                        android:layout_toEndOf="@id/moon_catalog_icon"
                        android:text="Moon Catalog  ›\nМоды, сборки, шейдеры и пресеты сообщества"
                        android:textColor="#F2EEFF"
                        android:textSize="@dimen/_12ssp"
                        android:textStyle="bold" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_18sdp"
                    android:layout_marginBottom="@dimen/_8sdp"
                    android:letterSpacing="0.12"
                    android:text="ИНСТРУМЕНТЫ"
                    android:textColor="#A99AE2"
                    android:textSize="@dimen/_9ssp"
                    android:textStyle="bold" />

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/about_button"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginBottom="@dimen/_7sdp"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_14sdp"
                    android:paddingVertical="@dimen/_12sdp"
                    app:ripple_for_relative="true">

                    <ImageView
                        android:id="@+id/about_icon"
                        android:layout_width="@dimen/_25sdp"
                        android:layout_height="@dimen/_25sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:src="@drawable/ic_about"
                        app:tint="#C7B9FF" />

                    <TextView
                        android:id="@+id/about_text"
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_13sdp"
                        android:layout_toEndOf="@id/about_icon"
                        android:textColor="#EAE5FA"
                        android:textSize="@dimen/_12ssp" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/custom_control_button"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginBottom="@dimen/_7sdp"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_14sdp"
                    android:paddingVertical="@dimen/_12sdp"
                    app:ripple_for_relative="true">

                    <ImageView
                        android:id="@+id/custom_control_icon"
                        android:layout_width="@dimen/_25sdp"
                        android:layout_height="@dimen/_25sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:src="@drawable/ic_menu_custom_controls"
                        app:tint="#C7B9FF" />

                    <TextView
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_13sdp"
                        android:layout_toEndOf="@id/custom_control_icon"
                        android:text="@string/custom_control_title"
                        android:textColor="#EAE5FA"
                        android:textSize="@dimen/_12ssp" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/open_main_dir_button"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginBottom="@dimen/_7sdp"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_14sdp"
                    android:paddingVertical="@dimen/_12sdp"
                    app:ripple_for_relative="true">

                    <ImageView
                        android:id="@+id/open_main_dir_icon"
                        android:layout_width="@dimen/_25sdp"
                        android:layout_height="@dimen/_25sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:src="@drawable/ic_folder"
                        app:tint="#C7B9FF" />

                    <TextView
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_13sdp"
                        android:layout_toEndOf="@id/open_main_dir_icon"
                        android:text="@string/main_open_main_dir"
                        android:textColor="#EAE5FA"
                        android:textSize="@dimen/_12ssp" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/install_jar_button"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginBottom="@dimen/_7sdp"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_14sdp"
                    android:paddingVertical="@dimen/_12sdp"
                    app:ripple_for_relative="true">

                    <ImageView
                        android:id="@+id/install_jar_icon"
                        android:layout_width="@dimen/_25sdp"
                        android:layout_height="@dimen/_25sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:src="@drawable/ic_java"
                        app:tint="#C7B9FF" />

                    <TextView
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_13sdp"
                        android:layout_toEndOf="@id/install_jar_icon"
                        android:text="@string/main_install_jar_file"
                        android:textColor="#EAE5FA"
                        android:textSize="@dimen/_12ssp" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/share_logs_button"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_14sdp"
                    android:paddingVertical="@dimen/_12sdp"
                    app:ripple_for_relative="true">

                    <ImageView
                        android:id="@+id/share_logs_icon"
                        android:layout_width="@dimen/_25sdp"
                        android:layout_height="@dimen/_25sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:src="@drawable/ic_share"
                        app:tint="#C7B9FF" />

                    <TextView
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_13sdp"
                        android:layout_toEndOf="@id/share_logs_icon"
                        android:text="@string/main_share_logs"
                        android:textColor="#EAE5FA"
                        android:textSize="@dimen/_12ssp" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            </LinearLayout>
        </ScrollView>
    </androidx.constraintlayout.widget.ConstraintLayout>

    <androidx.constraintlayout.widget.ConstraintLayout
        android:id="@+id/play_layout"
        android:layout_width="0dp"
        android:layout_height="match_parent"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintHorizontal_weight="3.3"
        app:layout_constraintStart_toEndOf="@id/launcher_menu"
        app:layout_constraintTop_toTopOf="parent">

        <View
            android:layout_width="@dimen/_1sdp"
            android:layout_height="match_parent"
            android:background="#403B5B"
            app:layout_constraintStart_toStartOf="parent"
            app:layout_constraintTop_toTopOf="parent" />

        <androidx.constraintlayout.widget.ConstraintLayout
            android:id="@+id/play_main_layout"
            android:layout_width="0dp"
            android:layout_height="match_parent"
            android:background="#A20F0E20"
            android:padding="@dimen/_12sdp"
            app:layout_constraintBottom_toBottomOf="parent"
            app:layout_constraintEnd_toEndOf="parent"
            app:layout_constraintStart_toStartOf="parent"
            app:layout_constraintTop_toTopOf="parent">

            <androidx.constraintlayout.widget.ConstraintLayout
                android:id="@+id/play_buttons_layout"
                android:layout_width="match_parent"
                android:layout_height="match_parent">

                <TextView
                    android:id="@+id/moon_profile_heading"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_8sdp"
                    android:letterSpacing="0.08"
                    android:text="ТВОЙ ПРОФИЛЬ"
                    android:textColor="#A99AE2"
                    android:textSize="@dimen/_9ssp"
                    android:textStyle="bold"
                    app:layout_constraintTop_toTopOf="parent" />

                <include
                    android:id="@+id/view_account"
                    layout="@layout/view_account"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_8sdp"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintTop_toBottomOf="@id/moon_profile_heading" />

                <TextView
                    android:id="@+id/moon_version_heading"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="@dimen/_12sdp"
                    android:letterSpacing="0.08"
                    android:text="ВЫБРАННАЯ ВЕРСИЯ"
                    android:textColor="#A99AE2"
                    android:textSize="@dimen/_9ssp"
                    android:textStyle="bold"
                    app:layout_constraintTop_toBottomOf="@id/view_account" />

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/version"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_56sdp"
                    android:layout_marginTop="@dimen/_7sdp"
                    android:background="@drawable/moon_menu_item"
                    android:paddingHorizontal="@dimen/_8sdp"
                    app:layout_constraintEnd_toStartOf="@id/manager_profile_button"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintTop_toBottomOf="@id/moon_version_heading">

                    <ImageView
                        android:id="@+id/version_icon"
                        android:layout_width="@dimen/_38sdp"
                        android:layout_height="@dimen/_38sdp"
                        android:layout_alignParentStart="true"
                        android:layout_centerVertical="true"
                        android:scaleType="centerInside"
                        android:src="@drawable/ic_minecraft" />

                    <LinearLayout
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_alignParentEnd="true"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_8sdp"
                        android:layout_toEndOf="@id/version_icon"
                        android:orientation="vertical">

                        <TextView
                            android:id="@+id/version_name"
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:ellipsize="marquee"
                            android:focusable="true"
                            android:focusableInTouchMode="true"
                            android:marqueeRepeatLimit="marquee_forever"
                            android:scrollHorizontally="true"
                            android:singleLine="true"
                            android:text="@string/version_no_versions"
                            android:textColor="#F4F0FF"
                            android:textSize="@dimen/_12ssp"
                            android:textStyle="bold" />

                        <TextView
                            android:id="@+id/version_info"
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:ellipsize="marquee"
                            android:focusable="true"
                            android:focusableInTouchMode="true"
                            android:marqueeRepeatLimit="marquee_forever"
                            android:scrollHorizontally="true"
                            android:singleLine="true"
                            android:textColor="#AAA4C2"
                            android:textSize="@dimen/_9ssp"
                            android:visibility="gone" />
                    </LinearLayout>
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <ImageButton
                    android:id="@+id/manager_profile_button"
                    android:layout_width="@dimen/_46sdp"
                    android:layout_height="@dimen/_46sdp"
                    android:layout_marginStart="@dimen/_7sdp"
                    android:background="@drawable/moon_menu_item"
                    android:scaleType="centerInside"
                    android:src="@drawable/ic_setting"
                    app:tint="#D7CBFF"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintTop_toTopOf="@id/version"
                    app:layout_constraintBottom_toBottomOf="@id/version" />

                <com.movtery.zalithlauncher.ui.view.AnimButton
                    android:id="@+id/play_button"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_50sdp"
                    android:layout_marginTop="@dimen/_12sdp"
                    android:background="@drawable/moon_primary_button"
                    android:text="@string/main_launch"
                    android:textAllCaps="false"
                    android:textColor="#FFFFFF"
                    android:textSize="@dimen/_14ssp"
                    android:textStyle="bold"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintTop_toBottomOf="@id/version" />

            </androidx.constraintlayout.widget.ConstraintLayout>
        </androidx.constraintlayout.widget.ConstraintLayout>
    </androidx.constraintlayout.widget.ConstraintLayout>

</androidx.constraintlayout.widget.ConstraintLayout>
EOF

python3 - "$RES/layout/activity_launcher.xml" "$RES/layout/fragment_account.xml" "$RES/layout/fragment_settings.xml" "$RES/layout/fragment_version.xml" "$RES/layout/fragment_version_manager.xml" "$RES/values/colors.xml" "$RES/values-night/colors_night.xml" <<'PY'
from pathlib import Path
import re, sys

activity, account, settings, version, manager, colors, night = map(Path, sys.argv[1:])

# Global surfaces used by the remaining game-management screens.
for path in (account, settings, version, manager):
    text = path.read_text(encoding="utf-8")
    text = text.replace("@drawable/background_card", "@drawable/moon_surface_card")
    text = text.replace("@drawable/background_item", "@drawable/moon_menu_item")
    text = text.replace("@drawable/background_edit_box", "@drawable/moon_input_field")
    text = text.replace("@color/menu_overlay", "#A20F0E20")
    path.write_text(text, encoding="utf-8")

text = activity.read_text(encoding="utf-8")
text = text.replace('android:layout_height="@dimen/_40sdp"', 'android:layout_height="@dimen/_52sdp"', 1)
text = text.replace('android:background="@color/background_menu_top"', 'android:background="@drawable/moon_toolbar"', 1)
text = text.replace('android:layout_marginStart="@dimen/_12sdp"\n            android:background="?android:attr/selectableItemBackground"', 'android:layout_marginStart="@dimen/_16sdp"\n            android:letterSpacing="0.08"\n            android:background="?android:attr/selectableItemBackground"', 1)
text = text.replace('android:textSize="@dimen/_16ssp"', 'android:textSize="@dimen/_15ssp"', 1)
activity.write_text(text, encoding="utf-8")

palette = {
    "black_or_white": "#F4F0FF",
    "background_app": "#090916",
    "background_app_error": "#2A101D",
    "background_overlay": "#B8100E20",
    "background_status_bar": "#090916",
    "background_menu_top": "#141329",
    "background_menu_top_error": "#7A243D",
    "background_menu_element": "#292344",
    "background_ripple_effect": "#7765B6",
    "button_background": "#201D37",
    "button_background_selected": "#302851",
    "dialog_background": "#171529",
    "menu_bar": "#17152B",
    "menu_bar_text": "#F4F0FF",
    "menu_overlay": "#A20F0E20",
    "menu_progress": "#9B83FF",
    "background_item": "#E51B1931",
    "background_item_selected": "#E6322B58",
    "background_item_disabled": "#D9472535",
    "background_sponsor_intermediate": "#CC7E5D2F",
    "background_sponsor_advanced": "#CC9A3D56",
    "edit_box_fill": "#211D3A",
    "edit_box_fill_selected": "#382D5B",
    "mod_category_fill": "#805D5A86",
    "text_background_fill": "#B324223A",
    "settings_category": "#AA98E8",
    "favorite_color": "#FF7A9C",
    "icon_color": "#EAE5FF",
    "primary_text": "#F3F0FF",
}
for path in (colors, night):
    if not path.exists():
        continue
    text = path.read_text(encoding="utf-8")
    for name, value in palette.items():
        pattern = rf'(<color name="{re.escape(name)}">)[^<]*(</color>)'
        text = re.sub(pattern, lambda m: m.group(1) + value + m.group(2), text, count=1)
    path.write_text(text, encoding="utf-8")
print("Moon design system applied to home, account, versions, settings and activity toolbar.")
PY

echo "Moon native launcher layout and visual system installed."
