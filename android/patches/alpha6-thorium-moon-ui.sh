#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
JAVA="$MODULE/src/main/java"

mkdir -p "$RES/drawable"

cat > "$RES/drawable/moon_top_bar.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="0" android:startColor="#171322" android:centerColor="#21172E" android:endColor="#121B31" />
    <corners android:radius="18dp" />
    <stroke android:width="1dp" android:color="#62516E" />
</shape>
EOF

cat > "$RES/drawable/moon_nav_surface.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="90" android:startColor="#21172F" android:centerColor="#151225" android:endColor="#100F20" />
    <corners android:radius="18dp" />
    <stroke android:width="1dp" android:color="#574761" />
</shape>
EOF

cat > "$RES/drawable/moon_nav_item.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#887D64C9">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="13dp" />
            <solid android:color="#151225" />
        </shape>
    </item>
</ripple>
EOF

cat > "$RES/drawable/moon_nav_item_selected.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android" android:color="#A88FDEFF">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="13dp" />
            <gradient android:angle="0" android:startColor="#41305F" android:endColor="#302848" />
            <stroke android:width="1dp" android:color="#8878B8" />
        </shape>
    </item>
</ripple>
EOF

cat > "$RES/drawable/moon_play_dock.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="0" android:startColor="#21182F" android:centerColor="#171528" android:endColor="#121A2E" />
    <corners android:radius="20dp" />
    <stroke android:width="1dp" android:color="#62516E" />
EOF
# Ensure the gradient drawable XML is complete and valid.
cat >> "$RES/drawable/moon_play_dock.xml" <<'EOF'
</shape>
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

    <!-- Kept for the launcher's existing tool bindings; the tools now live in Moon's global rail. -->
    <androidx.constraintlayout.widget.ConstraintLayout
        android:id="@+id/launcher_menu"
        android:layout_width="1dp"
        android:layout_height="1dp"
        android:visibility="gone"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toTopOf="parent">

        <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
            android:id="@+id/about_button"
            android:layout_width="1dp"
            android:layout_height="1dp">
            <ImageView android:id="@+id/about_icon" android:layout_width="1dp" android:layout_height="1dp" />
            <TextView android:id="@+id/about_text" android:layout_width="1dp" android:layout_height="1dp" />
        </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
        <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
            android:id="@+id/custom_control_button"
            android:layout_width="1dp" android:layout_height="1dp" />
        <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
            android:id="@+id/open_main_dir_button"
            android:layout_width="1dp" android:layout_height="1dp" />
        <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
            android:id="@+id/install_jar_button"
            android:layout_width="1dp" android:layout_height="1dp" />
        <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
            android:id="@+id/share_logs_button"
            android:layout_width="1dp" android:layout_height="1dp" />
        <include
            android:id="@+id/view_account"
            layout="@layout/view_account"
            android:layout_width="1dp"
            android:layout_height="1dp" />
    </androidx.constraintlayout.widget.ConstraintLayout>

    <androidx.constraintlayout.widget.ConstraintLayout
        android:id="@+id/play_layout"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        app:layout_constraintTop_toTopOf="parent"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintEnd_toEndOf="parent">

        <androidx.constraintlayout.widget.ConstraintLayout
            android:id="@+id/play_main_layout"
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:background="#33110E24"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent">

            <androidx.constraintlayout.widget.ConstraintLayout
                android:id="@+id/play_buttons_layout"
                android:layout_width="match_parent"
                android:layout_height="match_parent">

                <LinearLayout
                    android:id="@+id/moon_home_brand"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:gravity="center"
                    android:orientation="vertical"
                    app:layout_constraintTop_toTopOf="parent"
                    app:layout_constraintBottom_toTopOf="@+id/moon_catalog_button"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintVertical_bias="0.43">

                    <TextView
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:text="☾"
                        android:textColor="#E1D2FF"
                        android:textSize="@dimen/_58ssp"
                        android:shadowColor="#B78DFF"
                        android:shadowRadius="18" />

                    <TextView
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:layout_marginTop="@dimen/_2sdp"
                        android:letterSpacing="0.15"
                        android:text="MOON LAUNCHER"
                        android:textColor="#F4F0FF"
                        android:textSize="@dimen/_25ssp"
                        android:textStyle="bold"
                        android:shadowColor="#B78DFF"
                        android:shadowRadius="12" />

                    <TextView
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:layout_marginTop="@dimen/_7sdp"
                        android:letterSpacing="0.08"
                        android:text="ТВОЙ МИР. ТВОИ ПРАВИЛА."
                        android:textColor="#D0C2F3"
                        android:textSize="@dimen/_10ssp"
                        android:textStyle="bold" />
                </LinearLayout>

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/moon_mod_catalog_button"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_46sdp"
                    android:layout_marginStart="@dimen/_12sdp"
                    android:layout_marginEnd="@dimen/_5sdp"
                    android:layout_marginBottom="@dimen/_94sdp"
                    android:background="@drawable/moon_menu_item"
                    android:gravity="center_vertical"
                    android:paddingHorizontal="@dimen/_12sdp"
                    android:contentDescription="Каталог модов Modrinth и CurseForge"
                    android:visibility="visible"
                    app:layout_constraintBottom_toBottomOf="parent"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintEnd_toStartOf="@id/moon_catalog_button"
                    app:ripple_for_relative="true">

                    <TextView
                        android:layout_width="@dimen/_30sdp"
                        android:layout_height="match_parent"
                        android:gravity="center"
                        android:text="↓"
                        android:textColor="#D9C8FF"
                        android:textSize="@dimen/_22ssp" />

                    <TextView
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_30sdp"
                        android:text="КАТАЛОГ МОДОВ"
                        android:textColor="#F1EAFF"
                        android:textSize="@dimen/_10ssp"
                        android:textStyle="bold"
                        android:singleLine="true" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/moon_catalog_button"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_46sdp"
                    android:layout_marginStart="@dimen/_5sdp"
                    android:layout_marginEnd="@dimen/_12sdp"
                    android:layout_marginBottom="@dimen/_94sdp"
                    android:background="@drawable/moon_menu_item"
                    android:gravity="center_vertical"
                    android:paddingHorizontal="@dimen/_12sdp"
                    android:visibility="visible"
                    app:layout_constraintBottom_toBottomOf="parent"
                    app:layout_constraintStart_toEndOf="@id/moon_mod_catalog_button"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:ripple_for_relative="true">

                    <TextView
                        android:id="@+id/moon_catalog_icon"
                        android:layout_width="@dimen/_30sdp"
                        android:layout_height="match_parent"
                        android:gravity="center"
                        android:text="✦"
                        android:textColor="#D9C8FF"
                        android:textSize="@dimen/_20ssp" />

                    <TextView
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:layout_toEndOf="@id/moon_catalog_icon"
                        android:layout_centerVertical="true"
                        android:layout_marginStart="@dimen/_10sdp"
                        android:text="MOON CATALOG   ›"
                        android:textColor="#F1EAFF"
                        android:textSize="@dimen/_11ssp"
                        android:textStyle="bold" />
                </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                <androidx.constraintlayout.widget.ConstraintLayout
                    android:id="@+id/moon_play_dock"
                    android:layout_width="0dp"
                    android:layout_height="@dimen/_68sdp"
                    android:layout_marginHorizontal="@dimen/_10sdp"
                    android:layout_marginBottom="@dimen/_10sdp"
                    android:background="@drawable/moon_play_dock"
                    android:paddingHorizontal="@dimen/_12sdp"
                    app:layout_constraintBottom_toBottomOf="parent"
                    app:layout_constraintStart_toStartOf="parent"
                    app:layout_constraintEnd_toEndOf="parent">

                    <ImageView
                        android:id="@+id/version_icon"
                        android:layout_width="@dimen/_42sdp"
                        android:layout_height="@dimen/_42sdp"
                        android:layout_marginStart="@dimen/_6sdp"
                        android:scaleType="centerInside"
                        android:src="@drawable/ic_minecraft"
                        app:layout_constraintStart_toStartOf="parent"
                        app:layout_constraintTop_toTopOf="parent"
                        app:layout_constraintBottom_toBottomOf="parent" />

                    <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                        android:id="@+id/version"
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_marginStart="@dimen/_10sdp"
                        android:background="@android:color/transparent"
                        app:layout_constraintStart_toEndOf="@id/version_icon"
                        app:layout_constraintEnd_toStartOf="@id/manager_profile_button"
                        app:layout_constraintTop_toTopOf="parent"
                        app:layout_constraintBottom_toBottomOf="parent">

                        <LinearLayout
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:layout_centerVertical="true"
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
                                android:textSize="@dimen/_13ssp"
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
                                android:textColor="#BEB5D6"
                                android:textSize="@dimen/_10ssp"
                                android:visibility="gone" />
                        </LinearLayout>
                    </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

                    <ImageButton
                        android:id="@+id/manager_profile_button"
                        android:layout_width="@dimen/_48sdp"
                        android:layout_height="@dimen/_48sdp"
                        android:layout_marginEnd="@dimen/_12sdp"
                        android:background="@drawable/moon_nav_item"
                        android:scaleType="centerInside"
                        android:src="@drawable/ic_setting"
                        app:tint="#E2D6FF"
                        app:layout_constraintEnd_toStartOf="@id/play_button"
                        app:layout_constraintTop_toTopOf="parent"
                        app:layout_constraintBottom_toBottomOf="parent" />

                    <com.movtery.zalithlauncher.ui.view.AnimButton
                        android:id="@+id/play_button"
                        android:layout_width="@dimen/_180sdp"
                        android:layout_height="@dimen/_48sdp"
                        android:background="@drawable/moon_primary_button"
                        android:text="@string/main_launch"
                        android:textAllCaps="false"
                        android:textColor="#FFFFFF"
                        android:textSize="@dimen/_13ssp"
                        android:textStyle="bold"
                        app:layout_constraintEnd_toEndOf="parent"
                        app:layout_constraintTop_toTopOf="parent"
                        app:layout_constraintBottom_toBottomOf="parent" />

                </androidx.constraintlayout.widget.ConstraintLayout>

            </androidx.constraintlayout.widget.ConstraintLayout>
        </androidx.constraintlayout.widget.ConstraintLayout>
    </androidx.constraintlayout.widget.ConstraintLayout>

</androidx.constraintlayout.widget.ConstraintLayout>
EOF

python3 - "$RES/layout/activity_launcher.xml" "$RES/layout/fragment_settings.xml" "$JAVA/net/kdt/pojavlaunch/LauncherActivity.java" "$JAVA/net/kdt/pojavlaunch/fragments/MainMenuFragment.java" <<'PY'
from pathlib import Path
import sys

activity_path, settings_path, launcher_java_path, menu_java_path = map(Path, sys.argv[1:5])
RES = activity_path.parent.parent

activity = activity_path.read_text(encoding="utf-8")
start = activity.index('    <androidx.constraintlayout.widget.ConstraintLayout\n        android:id="@+id/top_layout"')
end = activity.index('    <!-- Holding most of the dynamic content -->', start)

top = '''    <androidx.constraintlayout.widget.ConstraintLayout
        android:id="@+id/top_layout"
        android:layout_width="match_parent"
        android:layout_height="@dimen/_52sdp"
        android:layout_marginHorizontal="@dimen/_6sdp"
        android:layout_marginTop="@dimen/_5sdp"
        android:background="@drawable/moon_top_bar"
        app:layout_constraintTop_toTopOf="parent">

        <LinearLayout
            android:id="@+id/moon_profile_area"
            android:layout_width="wrap_content"
            android:layout_height="match_parent"
            android:gravity="center_vertical"
            android:orientation="horizontal"
            android:paddingStart="@dimen/_12sdp"
            android:paddingEnd="@dimen/_18sdp"
            android:background="?android:attr/selectableItemBackground"
            app:layout_constraintStart_toStartOf="parent"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent">

            <TextView
                android:id="@+id/moon_profile_avatar"
                android:layout_width="@dimen/_34sdp"
                android:layout_height="@dimen/_34sdp"
                android:background="@drawable/moon_hero_panel"
                android:gravity="center"
                android:text="☾"
                android:textColor="#E8DFFF"
                android:textSize="@dimen/_22ssp" />

            <LinearLayout
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_marginStart="@dimen/_8sdp"
                android:orientation="vertical">

                <TextView
                    android:id="@+id/moon_profile_name"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:text="Moon Account"
                    android:textColor="#F6F1FF"
                    android:textSize="@dimen/_12ssp"
                    android:textStyle="bold" />

                <TextView
                    android:id="@+id/moon_profile_provider"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:text="Выбери игровой аккаунт"
                    android:textColor="#BFB4D2"
                    android:textSize="@dimen/_9ssp" />
            </LinearLayout>
        </LinearLayout>

        <com.movtery.zalithlauncher.ui.view.AnimTextView
            android:id="@+id/app_title_text"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:visibility="gone"
            android:textColor="@color/menu_bar_text"
            android:textSize="@dimen/_16ssp"
            android:textStyle="bold"
            app:layout_constraintBottom_toBottomOf="parent"
            app:layout_constraintStart_toStartOf="parent"
            app:layout_constraintTop_toTopOf="parent" />

        <ImageButton
            android:id="@+id/download_button"
            android:layout_width="@dimen/_40sdp"
            android:layout_height="0dp"
            android:visibility="gone"
            android:background="?attr/selectableItemBackgroundBorderless"
            android:src="@drawable/ic_download"
            app:layout_constraintEnd_toStartOf="@id/setting_button"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent" />

        <ImageButton
            android:id="@+id/setting_button"
            android:layout_width="@dimen/_42sdp"
            android:layout_height="@dimen/_42sdp"
            android:layout_marginEnd="@dimen/_5sdp"
            android:background="@drawable/moon_nav_item"
            android:scaleType="fitCenter"
            android:src="@drawable/ic_menu_settings"
            app:tint="#FFFFFF"
            app:layout_constraintEnd_toEndOf="parent"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent" />

    </androidx.constraintlayout.widget.ConstraintLayout>

    <LinearLayout
        android:id="@+id/moon_navigation_rail"
        android:layout_width="@dimen/_68sdp"
        android:layout_height="0dp"
        android:layout_marginStart="@dimen/_6sdp"
        android:layout_marginTop="@dimen/_7sdp"
        android:layout_marginBottom="@dimen/_6sdp"
        android:background="@drawable/moon_nav_surface"
        android:clipToPadding="false"
        android:gravity="top|center_horizontal"
        android:orientation="vertical"
        android:paddingHorizontal="@dimen/_4sdp"
        android:paddingTop="@dimen/_6sdp"
        android:paddingBottom="@dimen/_6sdp"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toBottomOf="@id/top_layout"
        app:layout_constraintBottom_toBottomOf="parent">

        <LinearLayout
            android:id="@+id/moon_nav_home"
            style="@style/MoonNavigationItem"
            android:background="@drawable/moon_nav_item_selected">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_menu_home" app:tint="#FFFFFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Home" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_versions"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_minecraft" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Versions" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_mods"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_download" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Моды" android:contentDescription="Каталог модов Modrinth и CurseForge" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_controls"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_menu_custom_controls" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Controls" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_folder"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_folder" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Folder" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_jar"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_java" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Run .jar" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_logs"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_share" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="Logs" />
        </LinearLayout>

        <LinearLayout
            android:id="@+id/moon_nav_about"
            style="@style/MoonNavigationItem">
            <ImageView android:layout_width="@dimen/_22sdp" android:layout_height="@dimen/_22sdp" android:src="@drawable/ic_about" app:tint="#E5DAFF" />
            <TextView style="@style/MoonNavigationLabel" android:text="About" />
        </LinearLayout>

    </LinearLayout>

'''
activity = activity[:start] + top + activity[end:]

# Use the area to the right of Moon's permanent navigation rail for all dynamic fragments.
activity = activity.replace(
    '''    <androidx.fragment.app.FragmentContainerView
        android:id="@+id/container_fragment"
        android:layout_width="match_parent"''',
    '''    <androidx.fragment.app.FragmentContainerView
        android:id="@+id/container_fragment"
        android:layout_width="0dp"'''
)
activity = activity.replace(
    '''        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintTop_toBottomOf="@id/top_layout" />''',
    '''        android:layout_marginStart="@dimen/_5sdp"
        android:layout_marginEnd="@dimen/_5sdp"
        app:layout_constraintStart_toEndOf="@id/moon_navigation_rail"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintTop_toBottomOf="@id/top_layout" />''',
    1
)
# The content shadow and progress strip should not overlap the navigation rail.
activity = activity.replace(
    '''    <View
        android:id="@+id/shadowView"
        android:layout_width="match_parent"''',
    '''    <View
        android:id="@+id/shadowView"
        android:layout_width="0dp"'''
)
activity = activity.replace(
    '''        android:background="@drawable/shadow_gradient_down"
        app:layout_constraintTop_toBottomOf="@id/top_layout" />''',
    '''        android:background="@drawable/shadow_gradient_down"
        app:layout_constraintStart_toEndOf="@id/moon_navigation_rail"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintTop_toBottomOf="@id/top_layout" />''',
    1
)
activity = activity.replace(
    '''        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toStartOf="parent" />''',
    '''        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toEndOf="@id/moon_navigation_rail" />''',
    1
)
activity = activity.replace(
    '''    <com.kdt.mcgui.ProgressLayout
        android:id="@+id/progress_layout"
        android:layout_width="match_parent"''',
    '''    <com.kdt.mcgui.ProgressLayout
        android:id="@+id/progress_layout"
        android:layout_width="0dp"'''
)
activity = activity.replace(
    '''        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintEnd_toEndOf="parent" />''',
    '''        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintStart_toEndOf="@id/moon_navigation_rail"
        app:layout_constraintEnd_toEndOf="parent" />''',
    1
)
activity = activity.replace(
    '''        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toBottomOf="@id/top_layout"''',
    '''        app:layout_constraintStart_toEndOf="@id/moon_navigation_rail"
        app:layout_constraintTop_toBottomOf="@id/top_layout"''',
    1
)
activity_path.write_text(activity, encoding="utf-8")

# A compact style resource for the persistent vertical menu.
values = RES / "values"
values.mkdir(parents=True, exist_ok=True)
styles = values / "moon_navigation_styles.xml"
styles.write_text('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="MoonNavigationItem">
        <item name="android:layout_width">match_parent</item>
        <item name="android:layout_height">0dp</item>
        <item name="android:layout_weight">1</item>
        <item name="android:orientation">vertical</item>
        <item name="android:gravity">center</item>
        <item name="android:paddingVertical">3dp</item>
        <item name="android:layout_marginVertical">2dp</item>
        <item name="android:background">@drawable/moon_nav_item</item>
        <item name="android:clickable">true</item>
        <item name="android:focusable">true</item>
    </style>
    <style name="MoonNavigationLabel">
        <item name="android:layout_width">match_parent</item>
        <item name="android:layout_height">wrap_content</item>
        <item name="android:gravity">center</item>
        <item name="android:layout_marginTop">2dp</item>
        <item name="android:textColor">#EAE4F8</item>
        <item name="android:textSize">9sp</item>
        <item name="android:textStyle">bold</item>
    </style>
</resources>
''', encoding="utf-8")

# Give settings its own second navigation column, matching the reference composition.
settings = settings_path.read_text(encoding="utf-8")
settings = settings.replace(
    '''        android:layout_width="wrap_content"
        android:layout_height="0dp"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintStart_toStartOf="parent"''',
    '''        android:layout_width="@dimen/_150sdp"
        android:layout_height="0dp"
        android:background="@drawable/moon_nav_surface"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintStart_toStartOf="parent"''',
    1
)
settings = settings.replace(
    '''        android:layout_marginStart="@dimen/_minus4sdp"
        app:layout_constraintBottom_toBottomOf="parent"''',
    '''        android:layout_marginStart="@dimen/_6sdp"
        app:layout_constraintBottom_toBottomOf="parent"''',
    1
)
settings_path.write_text(settings, encoding="utf-8")

# Connect all permanent rail items to the existing native fragments and actions.
java = launcher_java_path.read_text(encoding="utf-8")
imports = [
    "import com.movtery.zalithlauncher.event.single.AccountUpdateEvent;",
    "import com.movtery.zalithlauncher.feature.accounts.AccountUtils;",
    "import com.movtery.zalithlauncher.ui.fragment.AboutFragment;",
    "import com.movtery.zalithlauncher.ui.fragment.AccountFragment;",
    "import com.movtery.zalithlauncher.ui.fragment.ControlButtonFragment;",
    "import com.movtery.zalithlauncher.ui.fragment.DownloadFragment;",
    "import com.movtery.zalithlauncher.ui.fragment.FilesFragment;",
    "import com.movtery.zalithlauncher.ui.fragment.VersionsListFragment;",
    "import com.movtery.zalithlauncher.ui.fragment.VersionManagerFragment;",
    "import com.movtery.zalithlauncher.utils.path.PathManager;"
]
anchor = "import com.movtery.zalithlauncher.event.single.AccountUpdateEvent;\n"
for line in imports:
    if line not in java:
        java = java.replace("import com.movtery.zalithlauncher.InfoDistributor;\n",
                            "import com.movtery.zalithlauncher.InfoDistributor;\n" + line + "\n", 1)

# Add a fragment-aware rail update to the existing Settings/Home icon lifecycle callback.
old_callback = '''            if (f instanceof MainMenuFragment) {
                mSettingsButtonWrapper.setButtonType(ButtonType.SETTINGS);
            } else {
                mSettingsButtonWrapper.setButtonType(ButtonType.HOME);
            }'''
new_callback = '''            if (mSettingsButtonWrapper != null) {
                if (f instanceof MainMenuFragment) {
                    mSettingsButtonWrapper.setButtonType(ButtonType.SETTINGS);
                } else {
                    mSettingsButtonWrapper.setButtonType(ButtonType.HOME);
                }
            }
            updateMoonNavigationSelection(f);
            updateMoonProfile();'''
if old_callback not in java:
    raise SystemExit("Cannot find launcher fragment lifecycle callback.")
java = java.replace(old_callback, new_callback, 1)

# Install the permanent Moon rail after the original launcher controls are initialized.
needle = '''        mSettingsButtonWrapper = new SettingsButtonWrapper(binding.settingButton);
        mSettingsButtonWrapper.setOnTypeChangeListener(type -> ViewAnimUtils.setViewAnim(binding.settingButton, Animations.Pulse));'''
addition = needle + '''
        setupMoonNavigation();'''
if "setupMoonNavigation();" not in java:
    if java.count(needle) != 1:
        raise SystemExit("Cannot find SettingsButtonWrapper initialization.")
    java = java.replace(needle, addition, 1)

# Methods are idempotently inserted before processViews().
methods = '''
    private Fragment getMoonCurrentFragment() {
        return getSupportFragmentManager().findFragmentById(binding.containerFragment.getId());
    }

    private void navigateMoon(Class fragmentClass, String tag, Bundle args) {
        Fragment current = getMoonCurrentFragment();
        if (current == null || fragmentClass.isInstance(current)) return;
        ZHTools.swapFragmentWithAnim(current, fragmentClass, tag, args);
    }

    private void setupMoonNavigation() {
        binding.moonProfileArea.setOnClickListener(v ->
                navigateMoon(AccountFragment.class, AccountFragment.TAG, null));

        binding.moonNavHome.setOnClickListener(v -> Tools.backToMainMenu(this));
        binding.moonNavVersions.setOnClickListener(v ->
                navigateMoon(VersionsListFragment.class, VersionsListFragment.TAG, null));
        binding.moonNavMods.setOnClickListener(v ->
                navigateMoon(DownloadFragment.class, DownloadFragment.TAG, null));
        binding.moonNavControls.setOnClickListener(v ->
                navigateMoon(ControlButtonFragment.class, ControlButtonFragment.TAG, null));
        binding.moonNavFolder.setOnClickListener(v -> {
            Bundle args = new Bundle();
            args.putString(FilesFragment.BUNDLE_LIST_PATH, PathManager.DIR_GAME_HOME);
            navigateMoon(FilesFragment.class, FilesFragment.TAG, args);
        });
        binding.moonNavJar.setOnClickListener(v -> {
            if (ProgressKeeper.getTaskCount() == 0) Tools.installMod(this, false);
            else Toast.makeText(this, R.string.tasks_ongoing, Toast.LENGTH_LONG).show();
        });
        binding.moonNavLogs.setOnClickListener(v -> ZHTools.shareLogs(this));
        binding.moonNavAbout.setOnClickListener(v ->
                navigateMoon(AboutFragment.class, AboutFragment.TAG, null));

        updateMoonNavigationSelection(getMoonCurrentFragment());
        updateMoonProfile();
    }

    private void updateMoonNavigationSelection(Fragment fragment) {
        if (binding == null) return;
        View[] items = new View[] {
                binding.moonNavHome, binding.moonNavVersions, binding.moonNavMods,
                binding.moonNavControls, binding.moonNavFolder, binding.moonNavJar,
                binding.moonNavLogs, binding.moonNavAbout
        };
        int selected = -1;
        if (fragment instanceof MainMenuFragment) selected = 0;
        else if (fragment instanceof VersionsListFragment || fragment instanceof VersionManagerFragment) selected = 1;
        else if (fragment instanceof DownloadFragment || fragment instanceof DownloadModFragment) selected = 2;
        else if (fragment instanceof ControlButtonFragment) selected = 3;
        else if (fragment instanceof FilesFragment) selected = 4;
        else if (fragment instanceof AboutFragment) selected = 7;

        for (int i = 0; i < items.length; i++) {
            items[i].setBackgroundResource(i == selected
                    ? R.drawable.moon_nav_item_selected
                    : R.drawable.moon_nav_item);
        }
    }

    private void updateMoonProfile() {
        if (binding == null) return;
        MinecraftAccount account = AccountsManager.INSTANCE.getCurrentAccount();
        if (account == null) {
            binding.moonProfileName.setText("Moon Account");
            binding.moonProfileProvider.setText("Выбери игровой аккаунт");
        } else {
            binding.moonProfileName.setText(account.username == null ? "Minecraft" : account.username);
            binding.moonProfileProvider.setText(AccountUtils.Companion.getAccountTypeName(this, account));
        }
    }

    @Subscribe(threadMode = ThreadMode.MAIN)
    public void event(AccountUpdateEvent event) {
        updateMoonProfile();
    }

'''
marker = "    private void processViews() {"
if "private void setupMoonNavigation()" not in java:
    if java.count(marker) != 1:
        raise SystemExit("Cannot locate processViews() insertion point.")
    java = java.replace(marker, methods + marker, 1)

# Keep the profile title fresh after account selection and login.
old_resume = '''        setPageOpacity(AllSettings.getPageOpacity().getValue());
        VersionsManager.INSTANCE.refresh("LauncherActivity:onResume", false);'''
new_resume = '''        setPageOpacity(AllSettings.getPageOpacity().getValue());
        updateMoonProfile();
        updateMoonNavigationSelection(getMoonCurrentFragment());
        VersionsManager.INSTANCE.refresh("LauncherActivity:onResume", false);'''
if old_resume in java:
    java = java.replace(old_resume, new_resume, 1)
elif "updateMoonNavigationSelection(getMoonCurrentFragment());" not in java:
    raise SystemExit("Cannot locate LauncherActivity onResume block.")

# Make sure new event subscriptions are available on the activity lifecycle.
# LauncherActivity does not subscribe to EventBus upstream; attach it for live profile refresh.
start_block = '''    protected void onStart() {
        super.onStart();
        getSupportFragmentManager().registerFragmentLifecycleCallbacks(mFragmentCallbackListener, true);
    }'''
new_start = '''    protected void onStart() {
        super.onStart();
        if (!EventBus.getDefault().isRegistered(this)) EventBus.getDefault().register(this);
        getSupportFragmentManager().registerFragmentLifecycleCallbacks(mFragmentCallbackListener, true);
    }'''
if start_block in java:
    java = java.replace(start_block, new_start, 1)
elif "EventBus.getDefault().isRegistered(this)" not in java:
    raise SystemExit("Cannot locate LauncherActivity onStart block.")

if "protected void onStop()" not in java:
    stop_block = '''    @Override
    protected void onDestroy() {'''
    stop_method = '''    @Override
    protected void onStop() {
        if (EventBus.getDefault().isRegistered(this)) EventBus.getDefault().unregister(this);
        super.onStop();
    }

'''
    if java.count(stop_block) != 1:
        raise SystemExit("Cannot locate LauncherActivity onDestroy insertion point.")
    java = java.replace(stop_block, stop_method + stop_block, 1)

launcher_java_path.write_text(java, encoding="utf-8")

# Add a clearly visible home-screen shortcut to the existing Modrinth / CurseForge downloader.
menu_java = menu_java_path.read_text(encoding="utf-8")
download_import = "import com.movtery.zalithlauncher.ui.fragment.DownloadFragment;\n"
if download_import not in menu_java:
    about_import = "import com.movtery.zalithlauncher.ui.fragment.AboutFragment;\n"
    if about_import not in menu_java:
        raise SystemExit("Cannot find AboutFragment import in MainMenuFragment.")
    menu_java = menu_java.replace(about_import, download_import + about_import, 1)

if "moon_mod_catalog_button" not in menu_java:
    catalog_listener = '''        View moonCatalogButton = binding.getRoot().findViewById(R.id.moon_catalog_button);
        if (moonCatalogButton != null) {
            moonCatalogButton.setOnClickListener(v ->
                    startActivity(new Intent(requireActivity(), MoonCatalogActivity.class)));
        }
'''
    if catalog_listener not in menu_java:
        raise SystemExit("Cannot find the existing Moon Catalog home button listener.")
    mods_listener = catalog_listener + '''        View moonModCatalogButton = binding.getRoot().findViewById(R.id.moon_mod_catalog_button);
        if (moonModCatalogButton != null) {
            moonModCatalogButton.setOnClickListener(v ->
                    ZHTools.swapFragmentWithAnim(this, DownloadFragment.class, DownloadFragment.TAG, null));
        }
'''
    menu_java = menu_java.replace(catalog_listener, mods_listener, 1)
    menu_java_path.write_text(menu_java, encoding="utf-8")
elif "DownloadFragment.class" not in menu_java:
    raise SystemExit("Moon mod catalog button exists without its navigation action.")

print("Moon home has separate shortcuts for Modrinth / CurseForge and Moon Community Catalog.")

PY

echo "Moon Alpha 6 layout patch applied."
