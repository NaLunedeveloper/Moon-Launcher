#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
RES="$MODULE/src/main/res"
JAVA="$MODULE/src/main/java"
HOME_LAYOUT="$RES/layout/fragment_launcher.xml"
ACTIVITY_LAYOUT="$RES/layout/activity_launcher.xml"
LAUNCHER_ACTIVITY="$JAVA/net/kdt/pojavlaunch/LauncherActivity.java"
STATS_KT="$JAVA/com/movtery/zalithlauncher/ui/subassembly/account/MoonPlayStats.kt"
GRADLE="$MODULE/build.gradle.kts"
PROPERTIES="$MODULE/gradle.properties"

for file in "$HOME_LAYOUT" "$ACTIVITY_LAYOUT" "$LAUNCHER_ACTIVITY" "$STATS_KT" "$GRADLE"; do
  test -s "$file" || { echo "Required Alpha 18 source is missing: $file" >&2; exit 1; }
done

mkdir -p "$RES/drawable" "$RES/layout" "$RES/values" "$JAVA/com/movtery/zalithlauncher/ui/subassembly/account"

cat > "$RES/drawable/moon_top_catalog_button.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
    android:color="#557F6DCE">
    <item>
        <shape android:shape="rectangle">
            <corners android:radius="11dp" />
            <solid android:color="#251E3C" />
            <stroke android:width="1dp" android:color="#776A92" />
        </shape>
    </item>
</ripple>
EOF

python3 - "$HOME_LAYOUT" "$ACTIVITY_LAYOUT" "$LAUNCHER_ACTIVITY" "$GRADLE" "$RES/values/strings.xml" "$RES/values-en/strings.xml" "$RES/layout/moon_stats_card.xml" "$STATS_KT" <<'PY'
from pathlib import Path
import re
import sys
from textwrap import dedent

(home_path, activity_path, activity_java_path, gradle_path,
 ru_strings_path, en_strings_path, stats_layout_path, stats_kt_path) = map(Path, sys.argv[1:9])

def replace_attr(tag: str, prefix: str, name: str, value: str) -> str:
    attr = re.compile(rf'\s+{re.escape(prefix)}:{re.escape(name)}="[^"]*"')
    replacement = f'\n                    {prefix}:{name}="{value}"'
    if attr.search(tag):
        return attr.sub(replacement, tag, count=1)
    return tag[:-2] + replacement + " />"

def remove_attr(tag: str, prefix: str, name: str) -> str:
    return re.sub(
        rf'\s+{re.escape(prefix)}:{re.escape(name)}="[^"]*"',
        "",
        tag,
        count=1
    )

def find_tag(text: str, view_id: str) -> tuple[int, int, str]:
    pattern = re.compile(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/' +
        re.escape(view_id) + r'")[^>]*>',
        re.DOTALL
    )
    matches = list(pattern.finditer(text))
    if len(matches) != 1:
        raise SystemExit(f"Expected one XML view with id {view_id}; found {len(matches)}")
    m = matches[0]
    return m.start(), m.end(), m.group(0)

# ---------------------------------------------------------------------------
# Strings: Russian is the default Android resource language.
# ---------------------------------------------------------------------------
ru_entries = {
    "moon_top_mod_catalog": "Каталог модов",
    "moon_top_catalog": "Moon Catalog",
    "moon_stats_title": "СТАТИСТИКА ИГРЫ",
    "moon_stats_total": "ВСЕГО В ИГРЕ",
    "moon_stats_today": "ЗА СЕГОДНЯ",
    "moon_stats_week": "ЗА НЕДЕЛЮ",
    "moon_stats_last_launch": "ПОСЛЕДНИЙ ЗАПУСК",
    "moon_stats_never": "Ещё не запускалась",
    "moon_stats_time_format": "%1$d ч %2$02d м",
    "moon_stats_zero_time": "0 ч 00 м",
}
en_entries = {
    "moon_top_mod_catalog": "Mods",
    "moon_top_catalog": "Moon Catalog",
    "moon_stats_title": "PLAYTIME",
    "moon_stats_total": "TOTAL PLAYTIME",
    "moon_stats_today": "TODAY",
    "moon_stats_week": "THIS WEEK",
    "moon_stats_last_launch": "LAST LAUNCH",
    "moon_stats_never": "Not launched yet",
    "moon_stats_time_format": "%1$d h %2$02d m",
    "moon_stats_zero_time": "0 h 00 m",
}

def add_strings(path: Path, entries: dict[str, str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists():
        content = path.read_text(encoding="utf-8")
    else:
        content = '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n</resources>\n'
    for name, value in entries.items():
        if re.search(rf'<string\s+name="{re.escape(name)}">', content):
            continue
        xml_value = (value.replace("&", "&amp;").replace("<", "&lt;")
                          .replace(">", "&gt;").replace("'", "\\'"))
        content = content.replace("</resources>", f'    <string name="{name}">{xml_value}</string>\n</resources>')
    path.write_text(content, encoding="utf-8")

add_strings(ru_strings_path, ru_entries)
add_strings(en_strings_path, en_entries)

# ---------------------------------------------------------------------------
# Reusable StatsCard layout. Its view IDs stay stable for the DataStore binder.
# ---------------------------------------------------------------------------
stats_layout = '''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/moon_play_stats"
    android:layout_width="match_parent"
    android:layout_height="wrap_content"
    android:background="@drawable/moon_stats_panel"
    android:orientation="vertical"
    android:paddingHorizontal="@dimen/_10sdp"
    android:paddingVertical="@dimen/_8sdp">

    <TextView
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:letterSpacing="0.09"
        android:text="@string/moon_stats_title"
        android:textColor="#B6A6E7"
        android:textSize="@dimen/_7ssp"
        android:textStyle="bold" />

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_5sdp"
        android:orientation="horizontal"
        android:weightSum="3">

        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="1.25"
            android:orientation="vertical">

            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:text="@string/moon_stats_total"
                android:textColor="#AFA6C7"
                android:textSize="@dimen/_6ssp"
                android:textStyle="bold" />

            <TextView
                android:id="@+id/moon_total_play_time"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginTop="@dimen/_1sdp"
                android:text="@string/moon_stats_zero_time"
                android:textColor="#F4F0FF"
                android:textSize="@dimen/_11ssp"
                android:textStyle="bold" />
        </LinearLayout>

        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="0.9"
            android:orientation="vertical">

            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:text="@string/moon_stats_today"
                android:textColor="#AFA6C7"
                android:textSize="@dimen/_6ssp"
                android:textStyle="bold" />

            <TextView
                android:id="@+id/moon_today_play_time"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginTop="@dimen/_1sdp"
                android:text="@string/moon_stats_zero_time"
                android:textColor="#F4F0FF"
                android:textSize="@dimen/_9ssp"
                android:textStyle="bold" />
        </LinearLayout>

        <LinearLayout
            android:layout_width="0dp"
            android:layout_height="wrap_content"
            android:layout_weight="0.85"
            android:orientation="vertical">

            <TextView
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:text="@string/moon_stats_week"
                android:textColor="#AFA6C7"
                android:textSize="@dimen/_6ssp"
                android:textStyle="bold" />

            <TextView
                android:id="@+id/moon_week_play_time"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginTop="@dimen/_1sdp"
                android:text="@string/moon_stats_zero_time"
                android:textColor="#F4F0FF"
                android:textSize="@dimen/_9ssp"
                android:textStyle="bold" />
        </LinearLayout>
    </LinearLayout>

    <View
        android:layout_width="match_parent"
        android:layout_height="1dp"
        android:layout_marginVertical="@dimen/_5sdp"
        android:background="#665879" />

    <TextView
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:text="@string/moon_stats_last_launch"
        android:textColor="#AFA6C7"
        android:textSize="@dimen/_6ssp"
        android:textStyle="bold" />

    <TextView
        android:id="@+id/moon_last_played_at"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_2sdp"
        android:ellipsize="end"
        android:maxLines="1"
        android:text="@string/moon_stats_never"
        android:textColor="#F4F0FF"
        android:textSize="@dimen/_8ssp"
        android:textStyle="bold" />
</LinearLayout>
'''
stats_layout_path.write_text(stats_layout, encoding="utf-8")

# ---------------------------------------------------------------------------
# Main screen: StatsCard occupies a dedicated row above the banner.
# The large lower catalog buttons are hidden; IDs remain for legacy listeners.
# ---------------------------------------------------------------------------
home = home_path.read_text(encoding="utf-8")
if 'android:id="@+id/moon_play_stats"' not in home:
    raise SystemExit("The Alpha 9 play statistics card is not present in fragment_launcher.xml.")

stats_start = home.find('                <LinearLayout\n                    android:id="@+id/moon_play_stats"')
if stats_start < 0:
    raise SystemExit("Could not locate the existing inline Moon stats card.")
stats_end_marker = "                </LinearLayout>"
stats_end = home.find(stats_end_marker, stats_start)
if stats_end < 0:
    raise SystemExit("Could not locate the end of the existing Moon stats card.")
stats_end += len(stats_end_marker)

stats_include = '''                <include
                    android:id="@+id/moon_play_stats"
                    layout="@layout/moon_stats_card"
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_marginStart="@dimen/_5sdp"
                    android:layout_marginTop="@dimen/_7sdp"
                    android:layout_marginEnd="@dimen/_8sdp"
                    android:layout_marginBottom="@dimen/_7sdp"
                    app:layout_constraintStart_toEndOf="@id/moon_stats_split"
                    app:layout_constraintEnd_toEndOf="parent"
                    app:layout_constraintTop_toTopOf="parent"
                    app:layout_constraintBottom_toTopOf="@id/moon_home_brand"
                    app:layout_constraintVertical_bias="0.0" />'''
home = home[:stats_start] + stats_include + home[stats_end:]

# The supplied wide Moon banner now follows the stats card and cannot overlap it.
brand_start, brand_end, brand_tag = find_tag(home, "moon_home_brand")
brand_tag = replace_attr(brand_tag, "android", "layout_height", "@dimen/_88sdp")
brand_tag = replace_attr(brand_tag, "android", "scaleType", "centerCrop")
brand_tag = remove_attr(brand_tag, "app", "layout_constraintTop_toTopOf")
brand_tag = replace_attr(brand_tag, "app", "layout_constraintTop_toBottomOf", "@id/moon_play_stats")
brand_tag = replace_attr(brand_tag, "app", "layout_constraintBottom_toTopOf", "@id/moon_play_dock")
brand_tag = replace_attr(brand_tag, "app", "layout_constraintVertical_bias", "0.0")
home = home[:brand_start] + brand_tag + home[brand_end:]

# Remove the two obsolete, full-width lower shortcuts; their actions are moved to the toolbar.
for view_id in ("moon_mod_catalog_button", "moon_catalog_button"):
    start, end, tag = find_tag(home, view_id)
    tag = replace_attr(tag, "android", "visibility", "gone")
    home = home[:start] + tag + home[end:]

home_path.write_text(home, encoding="utf-8")

# ---------------------------------------------------------------------------
# Top toolbar: compact catalog buttons inserted before the existing settings gear.
# ---------------------------------------------------------------------------
activity = activity_path.read_text(encoding="utf-8")
if 'android:id="@+id/top_layout"' not in activity or 'android:id="@+id/setting_button"' not in activity:
    raise SystemExit("The expected Moon top bar or settings control is missing.")

if 'android:id="@+id/moon_top_catalog_group"' not in activity:
    setting_start, _, _ = find_tag(activity, "setting_button")
    toolbar_group = '''        <LinearLayout
            android:id="@+id/moon_top_catalog_group"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:layout_marginEnd="@dimen/_8sdp"
            android:gravity="center_vertical"
            android:orientation="horizontal"
            app:layout_constraintEnd_toStartOf="@id/setting_button"
            app:layout_constraintTop_toTopOf="parent"
            app:layout_constraintBottom_toBottomOf="parent">

            <LinearLayout
                android:id="@+id/moon_top_mod_catalog_button"
                android:layout_width="wrap_content"
                android:layout_height="@dimen/_40sdp"
                android:layout_marginEnd="@dimen/_7sdp"
                android:background="@drawable/moon_top_catalog_button"
                android:clickable="true"
                android:contentDescription="@string/moon_top_mod_catalog"
                android:focusable="true"
                android:gravity="center"
                android:minWidth="@dimen/_42sdp"
                android:orientation="horizontal"
                android:paddingHorizontal="@dimen/_10sdp">

                <ImageView
                    android:id="@+id/moon_top_mod_catalog_icon"
                    android:layout_width="@dimen/_18sdp"
                    android:layout_height="@dimen/_18sdp"
                    android:contentDescription="@null"
                    android:scaleType="fitCenter"
                    android:src="@drawable/moon_ui_puzzle" />

                <TextView
                    android:id="@+id/moon_top_mod_catalog_label"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_marginStart="@dimen/_6sdp"
                    android:singleLine="true"
                    android:text="@string/moon_top_mod_catalog"
                    android:textColor="#F1EAFF"
                    android:textSize="@dimen/_9ssp"
                    android:textStyle="bold" />
            </LinearLayout>

            <LinearLayout
                android:id="@+id/moon_top_catalog_button"
                android:layout_width="wrap_content"
                android:layout_height="@dimen/_40sdp"
                android:background="@drawable/moon_top_catalog_button"
                android:clickable="true"
                android:contentDescription="@string/moon_top_catalog"
                android:focusable="true"
                android:gravity="center"
                android:minWidth="@dimen/_42sdp"
                android:orientation="horizontal"
                android:paddingHorizontal="@dimen/_10sdp">

                <ImageView
                    android:id="@+id/moon_top_catalog_icon"
                    android:layout_width="@dimen/_18sdp"
                    android:layout_height="@dimen/_18sdp"
                    android:contentDescription="@null"
                    android:scaleType="fitCenter"
                    android:src="@drawable/moon_block_crystal" />

                <TextView
                    android:id="@+id/moon_top_catalog_label"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_marginStart="@dimen/_6sdp"
                    android:singleLine="true"
                    android:text="@string/moon_top_catalog"
                    android:textColor="#F1EAFF"
                    android:textSize="@dimen/_9ssp"
                    android:textStyle="bold" />
            </LinearLayout>
        </LinearLayout>

'''
    activity = activity[:setting_start] + toolbar_group + activity[setting_start:]

activity_path.write_text(activity, encoding="utf-8")

# ---------------------------------------------------------------------------
# Existing LauncherActivity owns navigation. Keep both original native actions.
# ---------------------------------------------------------------------------
launcher = activity_java_path.read_text(encoding="utf-8")
setup_marker = "    private void setupMoonNavigation() {"
if setup_marker not in launcher:
    raise SystemExit("Could not find setupMoonNavigation() in LauncherActivity.")

mod_listener = '''        binding.moonTopModCatalogButton.setOnClickListener(v ->
                navigateMoon(DownloadFragment.class, DownloadFragment.TAG, null));
        binding.moonTopCatalogButton.setOnClickListener(v ->
                startActivity(new android.content.Intent(this,
                        com.movtery.zalithlauncher.ui.activity.MoonCatalogActivity.class)));
        updateMoonTopCatalogButtons();
'''
if "binding.moonTopModCatalogButton.setOnClickListener" not in launcher:
    anchor = setup_marker + "\n"
    if launcher.count(anchor) != 1:
        raise SystemExit("Could not insert top catalog listeners into setupMoonNavigation().")
    launcher = launcher.replace(anchor, anchor + mod_listener, 1)

if "private void updateMoonTopCatalogButtons()" not in launcher:
    method = '''    private void updateMoonTopCatalogButtons() {
        boolean compact = getResources().getConfiguration().screenWidthDp < 760;
        binding.moonTopModCatalogLabel.setVisibility(compact
                ? android.view.View.GONE : android.view.View.VISIBLE);
        binding.moonTopCatalogLabel.setVisibility(compact
                ? android.view.View.GONE : android.view.View.VISIBLE);

        int compactWidth = (int) (42 * getResources().getDisplayMetrics().density + 0.5f);
        android.view.ViewGroup.LayoutParams mods = binding.moonTopModCatalogButton.getLayoutParams();
        mods.width = compact ? compactWidth : android.view.ViewGroup.LayoutParams.WRAP_CONTENT;
        binding.moonTopModCatalogButton.setLayoutParams(mods);

        android.view.ViewGroup.LayoutParams catalog = binding.moonTopCatalogButton.getLayoutParams();
        catalog.width = compact ? compactWidth : android.view.ViewGroup.LayoutParams.WRAP_CONTENT;
        binding.moonTopCatalogButton.setLayoutParams(catalog);
    }

'''
    process_marker = "    private void processViews() {"
    if launcher.count(process_marker) != 1:
        raise SystemExit("Could not locate LauncherActivity method insertion point.")
    launcher = launcher.replace(process_marker, method + process_marker, 1)

# Adapt again after Activity returns from another screen / window size changes.
resume_call = "        updateMoonProfile();"
if launcher.count(resume_call) < 1:
    raise SystemExit("Cannot find LauncherActivity profile refresh call.")
if "        updateMoonTopCatalogButtons();\n        updateMoonNavigationSelection" not in launcher:
    launcher = launcher.replace(
        "        updateMoonProfile();\n        updateMoonNavigationSelection",
        "        updateMoonProfile();\n        updateMoonTopCatalogButtons();\n        updateMoonNavigationSelection",
        1
    )
activity_java_path.write_text(launcher, encoding="utf-8")

# ---------------------------------------------------------------------------
# Preferences DataStore-backed playtime repository.
# A 10s heartbeat lets the next process recover an interrupted/crashed session
# to the latest durable timestamp instead of counting time while the app is closed.
# ---------------------------------------------------------------------------
stats_source = r'''package com.movtery.zalithlauncher.ui.subassembly.account

import android.content.Context
import android.os.Process
import android.view.View
import android.widget.TextView
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.movtery.zalithlauncher.R
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.isActive

private val Context.moonPlayStatsDataStore by preferencesDataStore(name = "moon_launcher_play_stats")

/**
 * Local play-session repository backed by Preferences DataStore.
 *
 * The launcher starts a session immediately before preLaunch(), and closes it
 * when LauncherActivity returns to the foreground. While Minecraft is running,
 * a heartbeat is persisted every ten seconds. If Android kills the process,
 * the next foreground recovery counts only up to the last durable heartbeat.
 */
object MoonPlayStats {
    private val totalKey = longPreferencesKey("total_play_ms")
    private val lastLaunchKey = longPreferencesKey("last_launch_ms")
    private val activeSinceKey = longPreferencesKey("active_since_ms")
    private val activeHeartbeatKey = longPreferencesKey("active_heartbeat_ms")
    private val processIdKey = intPreferencesKey("session_process_id")

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mutex = Mutex()
    private var heartbeatJob: Job? = null

    @JvmStatic
    fun beginSession(context: Context) {
        val app = context.applicationContext
        scope.launch {
            mutex.withLock {
                val store = app.moonPlayStatsDataStore
                val now = System.currentTimeMillis()
                store.edit { prefs ->
                    val oldStart = prefs[activeSinceKey] ?: 0L
                    if (oldStart > 0L) {
                        val oldPid = prefs[processIdKey] ?: -1
                        val safeEnd = if (oldPid == Process.myPid()) {
                            now
                        } else {
                            prefs[activeHeartbeatKey] ?: oldStart
                        }
                        recordSegment(prefs, oldStart, safeEnd.coerceAtLeast(oldStart))
                    }

                    prefs[activeSinceKey] = now
                    prefs[activeHeartbeatKey] = now
                    prefs[processIdKey] = Process.myPid()
                    prefs[lastLaunchKey] = now
                }
                heartbeatJob?.cancel()
                heartbeatJob = scope.launch {
                    while (isActive) {
                        delay(10_000L)
                        mutex.withLock {
                            store.edit { prefs ->
                                val started = prefs[activeSinceKey] ?: 0L
                                val pid = prefs[processIdKey] ?: -1
                                if (started > 0L && pid == Process.myPid()) {
                                    prefs[activeHeartbeatKey] = System.currentTimeMillis()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @JvmStatic
    fun finishSession(context: Context) {
        val app = context.applicationContext
        scope.launch {
            mutex.withLock {
                heartbeatJob?.cancel()
                heartbeatJob = null
                val store = app.moonPlayStatsDataStore
                val now = System.currentTimeMillis()
                store.edit { prefs ->
                    val started = prefs[activeSinceKey] ?: 0L
                    if (started > 0L) {
                        val pid = prefs[processIdKey] ?: -1
                        val end = if (pid == Process.myPid()) {
                            now
                        } else {
                            prefs[activeHeartbeatKey] ?: started
                        }
                        recordSegment(prefs, started, end.coerceAtLeast(started))
                    }
                    prefs.remove(activeSinceKey)
                    prefs.remove(activeHeartbeatKey)
                    prefs.remove(processIdKey)
                }
            }
        }
    }

    @JvmStatic
    fun refresh(root: View) {
        val app = root.context.applicationContext
        scope.launch {
            val prefs = app.moonPlayStatsDataStore.data.first()
            val now = System.currentTimeMillis()
            val total = prefs[totalKey] ?: 0L
            val today = prefs[dayKey(now)] ?: 0L
            val week = mondayWeekTotal(prefs, now)
            val lastLaunch = prefs[lastLaunchKey] ?: 0L

            val totalText = formatDuration(app, total)
            val todayText = formatDuration(app, today)
            val weekText = formatDuration(app, week)
            val lastText = if (lastLaunch > 0L) {
                SimpleDateFormat("dd.MM.yyyy · HH:mm", Locale.getDefault())
                    .format(Date(lastLaunch))
            } else {
                app.getString(R.string.moon_stats_never)
            }

            withContext(Dispatchers.Main) {
                root.findViewById<TextView>(R.id.moon_total_play_time)?.text = totalText
                root.findViewById<TextView>(R.id.moon_today_play_time)?.text = todayText
                root.findViewById<TextView>(R.id.moon_week_play_time)?.text = weekText
                root.findViewById<TextView>(R.id.moon_last_played_at)?.text = lastText
            }
        }
    }

    private fun formatDuration(context: Context, millis: Long): String {
        val totalMinutes = millis.coerceAtLeast(0L) / 60_000L
        return context.getString(
            R.string.moon_stats_time_format,
            totalMinutes / 60L,
            totalMinutes % 60L
        )
    }

    private fun dayKey(timestamp: Long) =
        longPreferencesKey("day_" + SimpleDateFormat("yyyyMMdd", Locale.US).format(Date(timestamp)))

    private fun mondayWeekTotal(
        prefs: androidx.datastore.preferences.core.Preferences,
        now: Long
    ): Long {
        val calendar = Calendar.getInstance().apply { timeInMillis = now }
        val offsetFromMonday = (calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7
        calendar.add(Calendar.DAY_OF_YEAR, -offsetFromMonday)
        var total = 0L
        repeat(offsetFromMonday + 1) {
            total += prefs[dayKey(calendar.timeInMillis)] ?: 0L
            calendar.add(Calendar.DAY_OF_YEAR, 1)
        }
        return total
    }

    private fun recordSegment(prefs: MutablePreferences, start: Long, end: Long) {
        if (end <= start) return
        prefs[totalKey] = (prefs[totalKey] ?: 0L) + (end - start)

        var cursor = start
        while (cursor < end) {
            val nextMidnight = Calendar.getInstance().apply {
                timeInMillis = cursor
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_YEAR, 1)
            }.timeInMillis
            val segmentEnd = minOf(end, nextMidnight)
            val key = dayKey(cursor)
            prefs[key] = (prefs[key] ?: 0L) + (segmentEnd - cursor)
            cursor = segmentEnd
        }
    }
}
'''
stats_kt_path.write_text(stats_source, encoding="utf-8")

# Add the official AndroidX Preferences DataStore runtime to the upstream app module.
gradle = gradle_path.read_text(encoding="utf-8")
dependency = '    implementation("androidx.datastore:datastore-preferences:1.1.1")'
if dependency not in gradle:
    block_start = gradle.find("\ndependencies {")
    if block_start < 0:
        raise SystemExit("Cannot locate the Android module dependencies block.")
    block_end = gradle.find("\n}", block_start)
    if block_end < 0:
        raise SystemExit("Cannot locate the end of the Android dependencies block.")
    gradle = gradle[:block_end] + "\n" + dependency + gradle[block_end:]
gradle_path.write_text(gradle, encoding="utf-8")

# Bump Alpha 17 to Alpha 18 after the original Alpha 17 patch has run.
properties_path = Path(sys.argv[1]).parent / "gradle.properties"
properties = properties_path.read_text(encoding="utf-8")
def set_property(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf'(?m)^{re.escape(key)}=.*
# right-hand stage above the existing bottom play dock.
home = home_path.read_text(encoding="utf-8")
_, _, stats_tag = find_tag(home, "moon_play_stats")
_, _, brand_tag = find_tag(home, "moon_home_brand")
for token in (
    'app:layout_constraintTop_toTopOf="parent"',
    'app:layout_constraintBottom_toTopOf="@id/moon_home_brand"'
):
    if token not in stats_tag:
        raise SystemExit("StatsCard is missing its non-overlapping top/banner constraints.")
for token in (
    'app:layout_constraintTop_toBottomOf="@id/moon_play_stats"',
    'app:layout_constraintBottom_toTopOf="@id/moon_play_dock"'
):
    if token not in brand_tag:
        raise SystemExit("Moon banner is not constrained below StatsCard and above the play dock.")

print("Alpha 18 home screen: top toolbar catalogs, separated stats card, and banner row applied.")
print("Preferences DataStore playtime: total, today, Monday-to-today week, last launch, and crash recovery heartbeat.")
PY

echo "Moon Launcher Alpha 18 home layout and statistics patch applied."
)
    updated, count = pattern.subn(f"{key}={value}", text)
    if count != 1:
        raise SystemExit(f"Expected one {key} in gradle.properties, found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1069")
properties = set_property(properties, "launcher_version_name", "0.5.0-alpha18")
properties_path.write_text(properties, encoding="utf-8")

# Check that the generated layout points the banner below stats and into the free
# right-hand stage above the existing bottom play dock.
home = home_path.read_text(encoding="utf-8")
_, _, stats_tag = find_tag(home, "moon_play_stats")
_, _, brand_tag = find_tag(home, "moon_home_brand")
for token in (
    'app:layout_constraintTop_toTopOf="parent"',
    'app:layout_constraintBottom_toTopOf="@id/moon_home_brand"'
):
    if token not in stats_tag:
        raise SystemExit("StatsCard is missing its non-overlapping top/banner constraints.")
for token in (
    'app:layout_constraintTop_toBottomOf="@id/moon_play_stats"',
    'app:layout_constraintBottom_toTopOf="@id/moon_play_dock"'
):
    if token not in brand_tag:
        raise SystemExit("Moon banner is not constrained below StatsCard and above the play dock.")

print("Alpha 18 home screen: top toolbar catalogs, separated stats card, and banner row applied.")
print("Preferences DataStore playtime: total, today, Monday-to-today week, last launch, and crash recovery heartbeat.")
PY

echo "Moon Launcher Alpha 18 home layout and statistics patch applied."
