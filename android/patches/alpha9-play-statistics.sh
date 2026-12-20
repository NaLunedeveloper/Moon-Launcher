#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
JAVA="$MODULE/src/main/java"

mkdir -p "$RES/drawable" "$JAVA/com/movtery/zalithlauncher/ui/subassembly/account"

cat > "$RES/drawable/moon_stats_panel.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android">
    <gradient android:angle="0" android:startColor="#261D40" android:centerColor="#1B1932" android:endColor="#172039" />
    <corners android:radius="17dp" />
    <stroke android:width="1dp" android:color="#66568C" />
</shape>
EOF

python3 - "$RES/layout/fragment_launcher.xml" \
  "$JAVA/net/kdt/pojavlaunch/fragments/MainMenuFragment.java" \
  "$JAVA/net/kdt/pojavlaunch/LauncherActivity.java" \
  "$JAVA/com/movtery/zalithlauncher/ui/subassembly/account/MoonPlayStats.kt" <<'PY'
from pathlib import Path
import sys

home_path, menu_path, activity_path, stats_path = map(Path, sys.argv[1:5])

home = home_path.read_text(encoding="utf-8")
if "moon_play_stats" not in home:
    brand_start = '''                <LinearLayout
                    android:id="@+id/moon_home_brand"'''
    catalog_start = '''                <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                    android:id="@+id/moon_catalog_button"'''
    if home.count(brand_start) != 1 or home.count(catalog_start) != 1:
        raise SystemExit("Cannot find unique Moon brand and Catalog blocks in the home layout.")

    start = home.index(brand_start)
    end = home.index(catalog_start, start)
    brand = home[start:end]

    width_marker = 'android:layout_width="wrap_content"'
    if brand.count(width_marker) != 1:
        raise SystemExit("Cannot safely expand the Moon brand area for the compact stats card.")
    brand = brand.replace(width_marker, 'android:layout_width="0dp"', 1)

    tagline = 'android:text="ТВОЙ МИР. ТВОИ ПРАВИЛА."'
    if brand.count(tagline) != 1:
        raise SystemExit("Cannot find the unique Moon home tagline.")
    tag_end = brand.index("</TextView>", brand.index(tagline)) + len("</TextView>")

    stats = '''
                    <LinearLayout
                        android:id="@+id/moon_play_stats"
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:layout_marginTop="@dimen/_11sdp"
                        android:background="@drawable/moon_stats_panel"
                        android:gravity="center_vertical"
                        android:orientation="vertical"
                        android:paddingHorizontal="@dimen/_12sdp"
                        android:paddingVertical="@dimen/_8sdp">

                        <TextView
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:letterSpacing="0.13"
                            android:text="СТАТИСТИКА ИГРЫ"
                            android:textColor="#B6A6E7"
                            android:textSize="@dimen/_8ssp"
                            android:textStyle="bold" />

                        <LinearLayout
                            android:layout_width="match_parent"
                            android:layout_height="wrap_content"
                            android:layout_marginTop="@dimen/_5sdp"
                            android:gravity="center_vertical"
                            android:orientation="horizontal">

                            <LinearLayout
                                android:layout_width="0dp"
                                android:layout_height="wrap_content"
                                android:layout_weight="1"
                                android:orientation="vertical">

                                <TextView
                                    android:layout_width="match_parent"
                                    android:layout_height="wrap_content"
                                    android:text="ВСЕГО В ИГРЕ"
                                    android:textColor="#AFA6C7"
                                    android:textSize="@dimen/_7ssp"
                                    android:textStyle="bold" />

                                <TextView
                                    android:id="@+id/moon_total_play_time"
                                    android:layout_width="match_parent"
                                    android:layout_height="wrap_content"
                                    android:layout_marginTop="@dimen/_2sdp"
                                    android:text="0 ч 00 м"
                                    android:textColor="#F4F0FF"
                                    android:textSize="@dimen/_13ssp"
                                    android:textStyle="bold" />
                            </LinearLayout>

                            <View
                                android:layout_width="1dp"
                                android:layout_height="@dimen/_31sdp"
                                android:layout_marginHorizontal="@dimen/_12sdp"
                                android:background="#665879" />

                            <LinearLayout
                                android:layout_width="0dp"
                                android:layout_height="wrap_content"
                                android:layout_weight="1.35"
                                android:orientation="vertical">

                                <TextView
                                    android:layout_width="match_parent"
                                    android:layout_height="wrap_content"
                                    android:text="ПОСЛЕДНИЙ ЗАПУСК"
                                    android:textColor="#AFA6C7"
                                    android:textSize="@dimen/_7ssp"
                                    android:textStyle="bold" />

                                <TextView
                                    android:id="@+id/moon_last_played_at"
                                    android:layout_width="match_parent"
                                    android:layout_height="wrap_content"
                                    android:layout_marginTop="@dimen/_2sdp"
                                    android:ellipsize="end"
                                    android:maxLines="1"
                                    android:text="Ещё не запускалась"
                                    android:textColor="#F4F0FF"
                                    android:textSize="@dimen/_10ssp"
                                    android:textStyle="bold" />
                            </LinearLayout>
                        </LinearLayout>
                    </LinearLayout>
'''
    brand = brand[:tag_end] + stats + brand[tag_end:]
    home = home[:start] + brand + home[end:]
    home_path.write_text(home, encoding="utf-8")

stats_source = r'''package com.movtery.zalithlauncher.ui.subassembly.account

import android.content.Context
import android.os.Process
import android.view.View
import android.widget.TextView
import com.movtery.zalithlauncher.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Persists local Minecraft play statistics for the Moon home screen.
 * A session starts only when the launcher actually hands control to preLaunch,
 * and is finalized when the launcher activity becomes visible again.
 */
object MoonPlayStats {
    private const val PREFS = "moon_launcher_play_stats"
    private const val KEY_TOTAL_MS = "total_play_ms"
    private const val KEY_LAST_LAUNCH = "last_launch_ms"
    private const val KEY_ACTIVE_SINCE = "active_since_ms"
    private const val KEY_PROCESS_ID = "session_process_id"

    private fun preferences(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    @JvmStatic
    fun beginSession(context: Context) {
        val now = System.currentTimeMillis()
        preferences(context).edit()
            .putLong(KEY_LAST_LAUNCH, now)
            .putLong(KEY_ACTIVE_SINCE, now)
            .putInt(KEY_PROCESS_ID, Process.myPid())
            .apply()
    }

    @JvmStatic
    fun finishSession(context: Context) {
        val prefs = preferences(context)
        val startedAt = prefs.getLong(KEY_ACTIVE_SINCE, 0L)
        if (startedAt <= 0L) return

        // If Android killed the launcher process, discard the abandoned session
        // instead of counting time spent with the app closed.
        if (prefs.getInt(KEY_PROCESS_ID, -1) != Process.myPid()) {
            prefs.edit().remove(KEY_ACTIVE_SINCE).remove(KEY_PROCESS_ID).apply()
            return
        }

        val elapsed = (System.currentTimeMillis() - startedAt).coerceAtLeast(0L)
        val total = prefs.getLong(KEY_TOTAL_MS, 0L)
        prefs.edit()
            .putLong(KEY_TOTAL_MS, total + elapsed)
            .remove(KEY_ACTIVE_SINCE)
            .remove(KEY_PROCESS_ID)
            .apply()
    }

    @JvmStatic
    fun refresh(root: View) {
        val context = root.context
        val prefs = preferences(context)
        val totalView = root.findViewById<TextView>(R.id.moon_total_play_time)
        val lastView = root.findViewById<TextView>(R.id.moon_last_played_at)

        val totalMs = prefs.getLong(KEY_TOTAL_MS, 0L)
        val totalMinutes = totalMs / 60_000L
        val hours = totalMinutes / 60L
        val minutes = totalMinutes % 60L
        totalView?.text = String.format(Locale.getDefault(), "%d ч %02d м", hours, minutes)

        val lastLaunch = prefs.getLong(KEY_LAST_LAUNCH, 0L)
        lastView?.text = if (lastLaunch > 0L) {
            SimpleDateFormat("dd.MM.yyyy · HH:mm", Locale.getDefault()).format(Date(lastLaunch))
        } else {
            "Ещё не запускалась"
        }
    }
}
'''
stats_path.write_text(stats_source, encoding="utf-8")

# Refresh the right-side labels both when the home view is created and when
# Minecraft closes and MainMenuFragment becomes visible again.
menu = menu_path.read_text(encoding="utf-8")
stats_import = "import com.movtery.zalithlauncher.ui.subassembly.account.MoonPlayStats;\n"
character_import = "import com.movtery.zalithlauncher.ui.subassembly.account.MoonHomeCharacterController;\n"
if stats_import not in menu:
    if menu.count(character_import) != 1:
        raise SystemExit("Cannot locate MoonHomeCharacterController import in MainMenuFragment.")
    menu = menu.replace(character_import, character_import + stats_import, 1)

refresh_line = "        moonHomeCharacterController.refresh();\n"
if menu.count(refresh_line) != 1:
    raise SystemExit("Cannot locate unique home character refresh call.")
if "MoonPlayStats.refresh(binding.getRoot());" not in menu:
    menu = menu.replace(
        refresh_line,
        refresh_line + "        MoonPlayStats.refresh(binding.getRoot());\n",
        1
    )

if "public void onResume()" not in menu:
    marker = "    @Override\n    public void onStart() {"
    resume = '''    @Override
    public void onResume() {
        super.onResume();
        if (binding != null) MoonPlayStats.refresh(binding.getRoot());
    }

'''
    if menu.count(marker) != 1:
        raise SystemExit("Cannot locate MainMenuFragment lifecycle insertion point.")
    menu = menu.replace(marker, resume + marker, 1)
menu_path.write_text(menu, encoding="utf-8")

# Mark the actual game handoff and close the session when LauncherActivity resumes.
activity = activity_path.read_text(encoding="utf-8")
stats_import = "import com.movtery.zalithlauncher.ui.subassembly.account.MoonPlayStats;\n"
import_marker = "import com.movtery.zalithlauncher.ui.subassembly.settingsbutton.ButtonType;\n"
if stats_import not in activity:
    if activity.count(import_marker) != 1:
        raise SystemExit("Cannot locate LauncherActivity import insertion point.")
    activity = activity.replace(import_marker, import_marker + stats_import, 1)

resume_marker = '''    protected void onResume() {
        super.onResume();
        setPageOpacity'''
if activity.count(resume_marker) != 1:
    raise SystemExit("Cannot locate unique LauncherActivity.onResume method.")
activity = activity.replace(
    resume_marker,
    '''    protected void onResume() {
        super.onResume();
        MoonPlayStats.finishSession(this);
        setPageOpacity''',
    1
)

launch_method_start = activity.index("    private void launchGame(Version version) {")
launch_method_end = activity.index("    private void checkNotice()", launch_method_start)
launch_method = activity[launch_method_start:launch_method_end]
if "launchTrackedGame(version)" not in launch_method:
    occurrences = launch_method.count("preLaunch(LauncherActivity.this, version);")
    if occurrences != 3:
        raise SystemExit(f"Expected 3 preLaunch handoffs inside launchGame; found {occurrences}.")
    launch_method = launch_method.replace(
        "preLaunch(LauncherActivity.this, version);",
        "launchTrackedGame(version);"
    )
    activity = activity[:launch_method_start] + launch_method + activity[launch_method_end:]

helper = '''    private void launchTrackedGame(Version version) {
        MoonPlayStats.beginSession(this);
        preLaunch(this, version);
    }

'''
if "private void launchTrackedGame(Version version)" not in activity:
    marker = "    private void launchGame(Version version) {"
    if activity.count(marker) != 1:
        raise SystemExit("Cannot add tracked-launch helper to LauncherActivity.")
    activity = activity.replace(marker, helper + marker, 1)

activity_path.write_text(activity, encoding="utf-8")

print("Compact right-side playtime card and persistent last-launch date/time tracking installed.")
PY

echo "Moon Alpha 9 play statistics patch applied."
