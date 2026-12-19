#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/fragment"
RES="$MODULE/src/main/res"

SETTINGS_KT="$JAVA/SettingsFragment.kt"
SETTINGS_XML="$RES/layout/fragment_settings.xml"
ACCOUNT_ACTIVITY="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/activity/MoonAccountActivity.kt"

for required in "$SETTINGS_KT" "$SETTINGS_XML" "$ACCOUNT_ACTIVITY"; do
  test -s "$required" || { echo "Missing expected Zalith source: $required" >&2; exit 1; }
done

mkdir -p "$JAVA/settings" "$RES/layout" "$RES/drawable"

cat > "$RES/drawable/moon_tab_icon.xml" <<'XML'
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="28dp"
    android:height="28dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#C4B5FD"
        android:pathData="M12,2.4A9.6,9.6 0,1 0,21.6 12,7.8 7.8,0 1,1 12,2.4Z"/>
    <path
        android:fillColor="#8B7BEA"
        android:pathData="M17.9,3.8L18.6,5.4 20.2,6.1 18.6,6.8 17.9,8.4 17.2,6.8 15.6,6.1 17.2,5.4Z"/>
</vector>
XML

cat > "$RES/drawable/moon_settings_panel.xml" <<'XML'
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="16dp"/>
    <gradient android:angle="0" android:startColor="#29224D" android:centerColor="#1B1938" android:endColor="#12162C"/>
    <stroke android:width="1dp" android:color="#62518F"/>
</shape>
XML

cat > "$RES/layout/fragment_moon_settings.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<ScrollView xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="#0B0A19"
    android:fillViewport="true">

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="vertical"
        android:padding="16dp">

        <LinearLayout
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:background="@drawable/moon_settings_panel"
            android:gravity="center_vertical"
            android:orientation="horizontal"
            android:padding="16dp">

            <ImageView
                android:layout_width="48dp"
                android:layout_height="48dp"
                android:contentDescription="Moon"
                android:src="@drawable/moon_tab_icon" />

            <LinearLayout
                android:layout_width="0dp"
                android:layout_height="wrap_content"
                android:layout_marginStart="12dp"
                android:layout_weight="1"
                android:orientation="vertical">

                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:text="MOON SETTINGS"
                    android:textColor="#F4F0FF"
                    android:textSize="18sp"
                    android:textStyle="bold" />

                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="4dp"
                    android:text="Аккаунт, каталог и персонализация лаунчера"
                    android:textColor="#C4B5FD"
                    android:textSize="12sp" />
            </LinearLayout>
        </LinearLayout>

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="20dp"
            android:text="MOON ACCOUNT"
            android:textColor="#A78BFA"
            android:textSize="12sp"
            android:textStyle="bold" />

        <Button
            android:id="@+id/moon_account_button"
            android:layout_width="match_parent"
            android:layout_height="52dp"
            android:layout_marginTop="8dp"
            android:backgroundTint="#30265D"
            android:text="Открыть Moon Account"
            android:textAllCaps="false"
            android:textColor="#FFFFFF" />

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="20dp"
            android:text="MOON CATALOG"
            android:textColor="#A78BFA"
            android:textSize="12sp"
            android:textStyle="bold" />

        <Button
            android:id="@+id/moon_catalog_button"
            android:layout_width="match_parent"
            android:layout_height="52dp"
            android:layout_marginTop="8dp"
            android:backgroundTint="#7252D6"
            android:text="Открыть Moon Catalog"
            android:textAllCaps="false"
            android:textColor="#FFFFFF" />

        <Button
            android:id="@+id/moon_import_button"
            android:layout_width="match_parent"
            android:layout_height="48dp"
            android:layout_marginTop="8dp"
            android:backgroundTint="#211D3B"
            android:text="Импортировать раскладку или пресет"
            android:textAllCaps="false"
            android:textColor="#EDE9FE" />

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="8dp"
            android:lineSpacingExtra="3dp"
            android:text="В каталоге будут сборки, ресурс-паки, шейдеры, модпаки, раскладки управления и пресеты кастомизации. Импорт из ZL2, FCL и Cryogenic будет выполняться через конвертеры форматов."
            android:textColor="#A9A3BD"
            android:textSize="12sp" />

        <TextView
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="18dp"
            android:background="@drawable/moon_settings_panel"
            android:padding="14dp"
            android:text="Быстрый запуск и фоновые проверки: готовим отдельный режим, который проверяет игровые файлы без блокировки главного экрана и повторно использует подтверждённый локальный кэш. Полное первое скачивание всё равно зависит от скорости сети."
            android:textColor="#D8D2EB"
            android:textSize="12sp" />

    </LinearLayout>
</ScrollView>
XML

cat > "$JAVA/settings/MoonSettingsFragment.kt" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.fragment.settings

import android.content.Intent
import android.os.Bundle
import android.view.View
import com.movtery.anim.AnimPlayer
import com.movtery.anim.animations.Animations
import com.movtery.zalithlauncher.R
import com.movtery.zalithlauncher.ui.activity.MoonAccountActivity
import com.movtery.zalithlauncher.ui.fragment.FragmentWithAnim

class MoonSettingsFragment : FragmentWithAnim(R.layout.fragment_moon_settings) {
    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)

        view.findViewById<View>(R.id.moon_account_button).setOnClickListener {
            openPage(MoonAccountActivity.PAGE_ACCOUNT)
        }
        view.findViewById<View>(R.id.moon_catalog_button).setOnClickListener {
            openPage(MoonAccountActivity.PAGE_CATALOG)
        }
        view.findViewById<View>(R.id.moon_import_button).setOnClickListener {
            openPage(MoonAccountActivity.PAGE_CATALOG, "import")
        }
    }

    private fun openPage(page: String, action: String? = null) {
        val intent = Intent(requireContext(), MoonAccountActivity::class.java)
            .putExtra(MoonAccountActivity.EXTRA_PAGE, page)
        if (action != null) intent.putExtra("moon_catalog_action", action)
        startActivity(intent)
    }

    override fun slideIn(animPlayer: AnimPlayer) {
        animPlayer.apply(AnimPlayer.Entry(requireView(), Animations.BounceInDown))
    }

    override fun slideOut(animPlayer: AnimPlayer) {
        animPlayer.apply(AnimPlayer.Entry(requireView(), Animations.FadeOutUp))
    }
}
KOTLIN

python3 - "$SETTINGS_KT" "$SETTINGS_XML" "$ACCOUNT_ACTIVITY" "$MODULE/gradle.properties" <<'PY'
from pathlib import Path
import sys

settings_kt, settings_xml, activity, gradle = map(Path, sys.argv[1:])

text = settings_kt.read_text(encoding="utf-8")
import_line = "import com.movtery.zalithlauncher.ui.fragment.settings.MoonSettingsFragment\n"
if import_line not in text:
    anchor = "import com.movtery.zalithlauncher.ui.fragment.settings.LauncherSettingsFragment\n"
    if text.count(anchor) != 1:
        raise SystemExit("Cannot safely locate SettingsFragment imports.")
    text = text.replace(anchor, anchor + import_line, 1)

old_count = "override fun getItemCount(): Int = 5"
new_count = "override fun getItemCount(): Int = 6"
if old_count in text:
    text = text.replace(old_count, new_count, 1)
elif new_count not in text:
    raise SystemExit("Cannot safely update settings tab count.")

old_branch = """                4 -> ExperimentalSettingsFragment()
                else -> VideoSettingsFragment()"""
new_branch = """                4 -> ExperimentalSettingsFragment()
                5 -> MoonSettingsFragment()
                else -> VideoSettingsFragment()"""
if old_branch in text:
    text = text.replace(old_branch, new_branch, 1)
elif new_branch not in text:
    raise SystemExit("Cannot safely add Moon settings page to ViewPager adapter.")
settings_kt.write_text(text, encoding="utf-8")

xml = settings_xml.read_text(encoding="utf-8")
marker = "        </com.angcyo.tablayout.DslTabLayout>"
tab = """
            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:padding="@dimen/_8sdp">

                <ImageView
                    android:id="@+id/moon_settings_image"
                    android:layout_width="@dimen/_28sdp"
                    android:layout_height="@dimen/_28sdp"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_6sdp"
                    android:contentDescription="Moon"
                    android:src="@drawable/moon_tab_icon" />

                <TextView
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_8sdp"
                    android:layout_toEndOf="@+id/moon_settings_image"
                    android:text="Moon"
                    android:textColor="@color/black_or_white" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

"""
if "android:id=\"@+id/moon_settings_image\"" not in xml:
    if xml.count(marker) != 1:
        raise SystemExit("Cannot safely locate DslTabLayout end marker.")
    xml = xml.replace(marker, tab + marker, 1)
settings_xml.write_text(xml, encoding="utf-8")

kt = activity.read_text(encoding="utf-8")
if 'const val PAGE_CATALOG = "catalog"' not in kt:
    anchor = '        const val PAGE_ADMIN = "admin"\n'
    if kt.count(anchor) != 1:
        raise SystemExit("Cannot safely locate MoonAccountActivity page constants.")
    kt = kt.replace(anchor, anchor + '        const val PAGE_CATALOG = "catalog"\n', 1)

old_title = 'text = if (requestedPage == PAGE_ADMIN) "MOON  /  ADMIN" else "MOON  /  ACCOUNT"'
new_title = '''text = when (requestedPage) {
                PAGE_ADMIN -> "MOON  /  ADMIN"
                PAGE_CATALOG -> "MOON  /  CATALOG"
                else -> "MOON  /  ACCOUNT"
            }'''
if old_title in kt:
    kt = kt.replace(old_title, new_title, 1)
elif new_title not in kt:
    raise SystemExit("Cannot safely update Moon Activity header title.")

old_flow = '''        } else {
            showWeb("/account/")
        }
    }

    private fun buildLayout()'''
new_flow = '''        } else if (requestedPage == PAGE_CATALOG) {
            showWeb("/catalog/")
        } else {
            showWeb("/account/")
        }
    }

    private fun buildLayout()'''
if old_flow in kt:
    kt = kt.replace(old_flow, new_flow, 1)
elif new_flow not in kt:
    raise SystemExit("Cannot safely add Moon Catalog route to MoonAccountActivity.")

old_boot = '''        webView.loadUrl(BASE + path)
    }'''
new_boot = '''        val action = intent.getStringExtra("moon_catalog_action").orEmpty()
        val target = if (path == "/catalog/" && action.isNotBlank()) {
            path + "?action=" + Uri.encode(action)
        } else {
            path
        }
        webView.loadUrl(BASE + target)
    }'''
if old_boot in kt:
    kt = kt.replace(old_boot, new_boot, 1)
elif new_boot not in kt:
    raise SystemExit("Cannot safely pass Moon Catalog import action to the website.")
activity.write_text(kt, encoding="utf-8")

props = gradle.read_text(encoding="utf-8")
props = props.replace("launcher_version_code=1043", "launcher_version_code=1050")
props = props.replace("launcher_version_name=0.4.0-alpha4", "launcher_version_name=0.5.0-alpha1")
gradle.write_text(props, encoding="utf-8")

print("Moon settings tab, Account shortcut, Catalog shortcut and importer entry added.")
PY

echo "Moon Platform Android integration prepared."
