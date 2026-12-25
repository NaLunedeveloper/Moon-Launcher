#!/usr/bin/env python3
"""Alpha 44: seven-day playtime chart and accurate Minecraft activity lifecycle tracking."""
from pathlib import Path
import re

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher"
NET = MODULE / "src/main/java/net/kdt/pojavlaunch"
RES = MODULE / "src/main/res"
STATS = JAVA / "ui/subassembly/account/MoonPlayStats.kt"
LAUNCHER = NET / "LauncherActivity.java"
GAME_ACTIVITY = NET / "MainActivity.java"
STATS_LAYOUT = RES / "layout/moon_stats_card.xml"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 44 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, value: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(value, encoding="utf-8")


def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count == 0 and new in source:
        return source
    if count != 1:
        raise SystemExit(f"{label}: expected exactly one anchor, found {count}")
    return source.replace(old, new, 1)


def add_strings(path: Path, entries: dict[str, str]) -> None:
    source = read(path)
    for name, value in entries.items():
        pattern = rf'<string\s+name="{re.escape(name)}"[^>]*>[\s\S]*?</string>'
        if re.search(pattern, source):
            continue
        closing = source.rfind("</resources>")
        if closing < 0:
            raise SystemExit(f"Invalid Android strings resource: {path}")
        value = (value.replace("&", "&amp;").replace("<", "&lt;")
                      .replace(">", "&gt;"))
        source = source[:closing] + f'    <string name="{name}">{value}</string>\n' + source[closing:]
    write(path, source)


def move_tracking_to_game_activity() -> None:
    launcher = read(LAUNCHER)
    launcher = launcher.replace(
        "import com.movtery.zalithlauncher.ui.subassembly.account.MoonPlayStats;\n", ""
    )
    launcher = launcher.replace(
        "        MoonPlayStats.finishSession(this);\n", ""
    )

    launch_start = launcher.find("    private void launchGame(Version version) {")
    if launch_start < 0:
        raise SystemExit("LauncherActivity.launchGame() was not found.")
    launch_end = launcher.find("    private void checkNotice()", launch_start)
    if launch_end < 0:
        raise SystemExit("LauncherActivity launchGame() end marker was not found.")

    launch_method = launcher[launch_start:launch_end]
    if "launchTrackedGame(version);" in launch_method:
        launch_method = launch_method.replace(
            "launchTrackedGame(version);",
            "preLaunch(LauncherActivity.this, version);"
        )
        launcher = launcher[:launch_start] + launch_method + launcher[launch_end:]

    helper = (
        "    private void launchTrackedGame(Version version) {\n"
        "        MoonPlayStats.beginSession(this);\n"
        "        preLaunch(this, version);\n"
        "    }\n\n"
    )
    if helper in launcher:
        launcher = launcher.replace(helper, "", 1)

    if "MoonPlayStats" in launcher:
        raise SystemExit("LauncherActivity still contains old playtime hooks.")
    write(LAUNCHER, launcher)

    game = read(GAME_ACTIVITY)
    import_line = "import com.movtery.zalithlauncher.R;\n"
    stats_import = "import com.movtery.zalithlauncher.ui.subassembly.account.MoonPlayStats;\n"
    if stats_import not in game:
        game = replace_once(game, import_line, import_line + stats_import,
                            "MainActivity MoonPlayStats import")

    start_marker = (
        "    protected void onStart() {\n"
        "        super.onStart();\n"
        "        CallbackBridge.nativeSetWindowAttrib"
    )
    start_replacement = (
        "    protected void onStart() {\n"
        "        super.onStart();\n"
        "        MoonPlayStats.beginSession(this);\n"
        "        CallbackBridge.nativeSetWindowAttrib"
    )
    game = replace_once(game, start_marker, start_replacement,
                        "start playtime only when Minecraft activity becomes visible")

    stop_marker = (
        "    protected void onStop() {\n"
        "        CallbackBridge.nativeSetWindowAttrib(LwjglGlfwKeycode.GLFW_VISIBLE, 0);\n"
        "        super.onStop();"
    )
    stop_replacement = (
        "    protected void onStop() {\n"
        "        MoonPlayStats.finishSession(this);\n"
        "        CallbackBridge.nativeSetWindowAttrib(LwjglGlfwKeycode.GLFW_VISIBLE, 0);\n"
        "        super.onStop();"
    )
    game = replace_once(game, stop_marker, stop_replacement,
                        "finish playtime when Minecraft activity leaves foreground")
    write(GAME_ACTIVITY, game)


def update_stats_repository() -> None:
    source = read(STATS)

    refresh_start = "    @JvmStatic\n    fun refresh(root: View) {"
    refresh_end = "    private fun formatDuration(context: Context, millis: Long): String {"
    start = source.find(refresh_start)
    end = source.find(refresh_end, start + len(refresh_start)) if start >= 0 else -1
    if start < 0 or end < 0:
        raise SystemExit("Could not locate MoonPlayStats.refresh() block.")

    refresh = '''    @JvmStatic
    fun refresh(root: View) {
        val app = root.context.applicationContext
        scope.launch {
            val now = System.currentTimeMillis()

            // Serialize the read with begin/finish writes. The active session is
            // also added to the snapshot, so the card cannot show the previous
            // session total while finishSession is still being persisted.
            val prefs = mutex.withLock {
                val store = app.moonPlayStatsDataStore
                val initial = store.data.first()
                val abandonedStart = initial[activeSinceKey] ?: 0L
                val abandonedPid = initial[processIdKey] ?: -1
                if (abandonedStart > 0L && abandonedPid != Process.myPid()) {
                    store.edit { values ->
                        val started = values[activeSinceKey] ?: 0L
                        val pid = values[processIdKey] ?: -1
                        if (started > 0L && pid != Process.myPid()) {
                            val recoveredEnd = values[activeHeartbeatKey] ?: started
                            recordSegment(values, started, recoveredEnd.coerceAtLeast(started))
                            values.remove(activeSinceKey)
                            values.remove(activeHeartbeatKey)
                            values.remove(processIdKey)
                        }
                    }
                }
                store.data.first()
            }

            val activeSince = prefs[activeSinceKey] ?: 0L
            val activePid = prefs[processIdKey] ?: -1
            val currentSessionStart = if (activeSince > 0L && activePid == Process.myPid()) {
                activeSince
            } else {
                0L
            }
            val activeDuration = if (currentSessionStart > 0L) {
                (now - currentSessionStart).coerceAtLeast(0L)
            } else {
                0L
            }

            val (weekDays, todayIndex) = mondayWeekDays(prefs, now, currentSessionStart)
            val total = (prefs[totalKey] ?: 0L) + activeDuration
            val today = weekDays[todayIndex].millis
            val week = weekDays.sumOf { it.millis }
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
                root.findViewById<MoonWeekPlaytimeChartView>(R.id.moon_week_chart)
                    ?.setDays(weekDays, todayIndex)
            }
        }
    }

'''
    source = source[:start] + refresh + source[end:]

    days_start = "    private fun mondayWeekTotal("
    days_end = "    private fun recordSegment("
    start = source.find(days_start)
    end = source.find(days_end, start + len(days_start)) if start >= 0 else -1
    if start < 0 or end < 0:
        raise SystemExit("Could not locate existing weekly aggregation helper.")

    days_helper = '''    /**
     * Monday through Sunday for the current calendar week. Every day is shown,
     * including future days (zero), so the chart always has seven columns.
     */
    private fun mondayWeekDays(
        prefs: androidx.datastore.preferences.core.Preferences,
        now: Long,
        activeStart: Long
    ): Pair<List<MoonWeekPlaytimeChartView.DayData>, Int> {
        val calendar = Calendar.getInstance().apply { timeInMillis = now }
        val todayIndex = (calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7
        calendar.add(Calendar.DAY_OF_YEAR, -todayIndex)
        calendar.set(Calendar.HOUR_OF_DAY, 0)
        calendar.set(Calendar.MINUTE, 0)
        calendar.set(Calendar.SECOND, 0)
        calendar.set(Calendar.MILLISECOND, 0)

        val formatter = SimpleDateFormat("EE", Locale.getDefault())
        val days = ArrayList<MoonWeekPlaytimeChartView.DayData>(7)

        repeat(7) {
            val dayStart = calendar.timeInMillis
            calendar.add(Calendar.DAY_OF_YEAR, 1)
            val dayEnd = calendar.timeInMillis

            var duration = prefs[dayKey(dayStart)] ?: 0L
            if (activeStart > 0L) {
                val overlapStart = maxOf(activeStart, dayStart)
                val overlapEnd = minOf(now, dayEnd)
                if (overlapEnd > overlapStart) {
                    duration += overlapEnd - overlapStart
                }
            }

            val label = formatter.format(Date(dayStart))
                .replace(".", "")
                .uppercase(Locale.getDefault())
            days.add(MoonWeekPlaytimeChartView.DayData(label, duration))
        }

        return Pair(days, todayIndex)
    }

'''
    source = source[:start] + days_helper + source[end:]
    write(STATS, source)


def create_week_chart() -> None:
    chart_path = JAVA / "ui/subassembly/account/MoonWeekPlaytimeChartView.kt"
    chart_source = r'''package com.movtery.zalithlauncher.ui.subassembly.account

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.util.AttributeSet
import android.view.View
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/**
 * Compact weekly chart: seven fixed weekday columns, Monday through Sunday.
 * The current day is highlighted. Values are read from MoonPlayStats DataStore.
 */
class MoonWeekPlaytimeChartView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null
) : View(context, attrs) {

    data class DayData(val label: String, val millis: Long)

    private var days: List<DayData> = emptyList()
    private var todayIndex: Int = -1
    private val density = resources.displayMetrics.density
    private val scaledDensity = resources.displayMetrics.scaledDensity

    private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFF302744.toInt()
    }
    private val regularBarPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFF9276D8.toInt()
    }
    private val todayBarPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFF9BCBFF.toInt()
    }
    private val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFBDB4D4.toInt()
        textSize = 9f * scaledDensity
        textAlign = Paint.Align.CENTER
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }
    private val todayLabelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFE6F2FF.toInt()
        textSize = 9f * scaledDensity
        textAlign = Paint.Align.CENTER
        typeface = Typeface.create(Typeface.DEFAULT_BOLD, Typeface.BOLD)
    }
    private val valuePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0xFFD8CCF6.toInt()
        textSize = 8f * scaledDensity
        textAlign = Paint.Align.CENTER
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }

    fun setDays(value: List<DayData>, currentDayIndex: Int) {
        days = value.take(7)
        todayIndex = currentDayIndex.coerceIn(0, 6)
        contentDescription = days.joinToString(separator = "; ") {
            "__KOTLIN_INTERP__it.label: __KOTLIN_INTERP__{formatValue(it.millis)}"
        }
        invalidate()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val desiredHeight = (72f * density + 0.5f).toInt()
        val measuredHeight = resolveSize(desiredHeight, heightMeasureSpec)
        val measuredWidth = resolveSize(suggestedMinimumWidth, widthMeasureSpec)
        setMeasuredDimension(measuredWidth, measuredHeight)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (days.isEmpty()) return

        val columnWidth = width.toFloat() / 7f
        val barWidth = min(14f * density, columnWidth * 0.30f)
        val trackTop = 16f * density
        val chartBottom = height - 18f * density
        val availableHeight = max(4f * density, chartBottom - trackTop)
        val maxDuration = max(1L, days.maxOf { it.millis })

        days.forEachIndexed { index, day ->
            val centerX = columnWidth * (index + 0.5f)
            val track = RectF(
                centerX - barWidth / 2f,
                trackTop,
                centerX + barWidth / 2f,
                chartBottom
            )
            canvas.drawRoundRect(track, barWidth / 2f, barWidth / 2f, trackPaint)

            if (day.millis > 0L) {
                val ratio = (day.millis.toFloat() / maxDuration.toFloat()).coerceIn(0f, 1f)
                val fillHeight = max(2f * density, availableHeight * ratio)
                val fill = RectF(
                    centerX - barWidth / 2f,
                    chartBottom - fillHeight,
                    centerX + barWidth / 2f,
                    chartBottom
                )
                canvas.drawRoundRect(
                    fill,
                    barWidth / 2f,
                    barWidth / 2f,
                    if (index == todayIndex) todayBarPaint else regularBarPaint
                )

                val valueY = max(10f * density, chartBottom - fillHeight - 3f * density)
                canvas.drawText(formatValue(day.millis), centerX, valueY, valuePaint)
            }

            canvas.drawText(
                day.label,
                centerX,
                height - 3f * density,
                if (index == todayIndex) todayLabelPaint else labelPaint
            )
        }
    }

    private fun formatValue(millis: Long): String {
        val minutes = millis.coerceAtLeast(0L) / 60_000L
        val hours = minutes / 60L
        return when {
            hours > 0L -> String.format(Locale.getDefault(), "%dч", hours)
            minutes > 0L -> String.format(Locale.getDefault(), "%dм", minutes)
            else -> "0м"
        }
    }
}
'''
    chart_source = chart_source.replace("__KOTLIN_INTERP__", "$")
    write(chart_path, chart_source)

    layout = read(STATS_LAYOUT)
    anchor = '''    <View
        android:layout_width="match_parent"
        android:layout_height="1dp"
        android:layout_marginVertical="@dimen/_5sdp"
        android:background="#665879" />'''
    chart_block = '''    <TextView
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_9sdp"
        android:text="@string/moon_stats_week_chart_title"
        android:textColor="#B6A6E7"
        android:textSize="@dimen/_6ssp"
        android:textStyle="bold" />

    <com.movtery.zalithlauncher.ui.subassembly.account.MoonWeekPlaytimeChartView
        android:id="@+id/moon_week_chart"
        android:layout_width="match_parent"
        android:layout_height="@dimen/_72sdp"
        android:layout_marginTop="@dimen/_2sdp" />

'''
    if chart_block not in layout:
        layout = replace_once(layout, anchor, chart_block + anchor,
                              "insert seven-day chart into Moon stats card")
    write(STATS_LAYOUT, layout)

    add_strings(RES / "values/strings.xml", {
        "moon_stats_week_chart_title": "ИГРОВОЕ ВРЕМЯ ПО ДНЯМ НЕДЕЛИ"
    })
    add_strings(RES / "values-en/strings.xml", {
        "moon_stats_week_chart_title": "WEEKLY PLAYTIME"
    })


def main() -> None:
    move_tracking_to_game_activity()
    update_stats_repository()
    create_week_chart()

    checks = [
        (GAME_ACTIVITY, "MoonPlayStats.beginSession(this);"),
        (GAME_ACTIVITY, "MoonPlayStats.finishSession(this);"),
        (LAUNCHER, "private void launchGame(Version version)"),
        (STATS, "mutex.withLock"),
        (STATS, "mondayWeekDays"),
        (STATS, "activeDuration"),
        (JAVA / "ui/subassembly/account/MoonWeekPlaytimeChartView.kt", "class MoonWeekPlaytimeChartView"),
        (STATS_LAYOUT, "moon_week_chart"),
        (RES / "values/strings.xml", "moon_stats_week_chart_title"),
    ]
    for path, marker in checks:
        if marker not in read(path):
            raise SystemExit(f"Alpha 44 verification failed: {path} lacks {marker!r}")

    launcher = read(LAUNCHER)
    if "MoonPlayStats" in launcher:
        raise SystemExit("Old LauncherActivity playtime hooks were not fully removed.")

    print("Alpha 44: gameplay time starts from MainActivity.onStart and ends in MainActivity.onStop.")
    print("Alpha 44: LauncherActivity no longer prematurely finalizes game sessions.")
    print("Alpha 44: stats reads are serialized with writes and include the active session duration.")
    print("Alpha 44: abandoned sessions recover only to the last durable heartbeat.")
    print("Alpha 44: weekly statistics show seven columns, Monday through Sunday.")


if __name__ == "__main__":
    main()
