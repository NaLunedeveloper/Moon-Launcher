#!/usr/bin/env python3
"""Alpha 47: monotonic playtime tracking, midnight-safe sessions and reliable refresh."""
from pathlib import Path
import re

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher"
STATS = JAVA / "ui/subassembly/account/MoonPlayStats.kt"
CHART = JAVA / "ui/subassembly/account/MoonWeekPlaytimeChartView.kt"
MENU = MODULE / "src/main/java/net/kdt/pojavlaunch/fragments/MainMenuFragment.java"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 47 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, value: str) -> None:
    path.write_text(value, encoding="utf-8")


def replace_function(source: str, signature: str, replacement: str, label: str) -> str:
    start = source.find(signature)
    if start < 0:
        raise SystemExit(f"Alpha 47: cannot find {label}.")
    brace = source.find("{", start)
    if brace < 0:
        raise SystemExit(f"Alpha 47: malformed {label}.")
    depth = 0
    end = -1
    for index in range(brace, len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                end = index + 1
                break
    if end < 0:
        raise SystemExit(f"Alpha 47: unterminated {label}.")
    return source[:start] + replacement + source[end:]


def main() -> None:
    stats = read(STATS)

    if "import android.os.SystemClock" not in stats:
        import_anchor = "import android.os.Process\n"
        if stats.count(import_anchor) != 1:
            raise SystemExit("Alpha 47: cannot safely add SystemClock import.")
        stats = stats.replace(import_anchor, import_anchor + "import android.os.SystemClock\n", 1)

    if "import kotlinx.coroutines.CoroutineStart" not in stats:
        coroutine_anchor = "import kotlinx.coroutines.CoroutineScope\n"
        if stats.count(coroutine_anchor) != 1:
            raise SystemExit("Alpha 47: cannot safely add CoroutineStart import.")
        stats = stats.replace(
            coroutine_anchor,
            coroutine_anchor + "import kotlinx.coroutines.CoroutineStart\n",
            1
        )

    key_anchor = '    private val processIdKey = intPreferencesKey("session_process_id")'
    new_keys = '''    private val processIdKey = intPreferencesKey("session_process_id")
    private val activeStartElapsedKey = longPreferencesKey("active_start_elapsed_ms")
    private val activeHeartbeatElapsedKey = longPreferencesKey("active_heartbeat_elapsed_ms")'''
    if "activeStartElapsedKey" not in stats:
        if stats.count(key_anchor) != 1:
            raise SystemExit("Alpha 47: cannot locate unique playtime process key.")
        stats = stats.replace(key_anchor, new_keys, 1)

    begin = r'''    fun beginSession(context: Context) {
        val app = context.applicationContext
        // Acquire the session mutex in lifecycle-call order so a fast stop/start
        // transition cannot finish a newly opened session.
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            mutex.withLock {
                val store = app.moonPlayStatsDataStore
                val wallNow = System.currentTimeMillis()
                val elapsedNow = SystemClock.elapsedRealtime()
                store.edit { prefs ->
                    val oldStart = prefs[activeSinceKey] ?: 0L
                    if (oldStart > 0L) {
                        val oldPid = prefs[processIdKey] ?: -1
                        val oldElapsedStart = prefs[activeStartElapsedKey] ?: 0L
                        val safeEnd = if (oldPid == Process.myPid()) {
                            val elapsedDelta = elapsedNow - oldElapsedStart
                            if (oldElapsedStart > 0L && elapsedDelta >= 0L) {
                                oldStart + elapsedDelta
                            } else {
                                prefs[activeHeartbeatKey] ?: oldStart
                            }
                        } else {
                            prefs[activeHeartbeatKey] ?: oldStart
                        }
                        recordSegment(prefs, oldStart, safeEnd.coerceAtLeast(oldStart))
                    }

                    prefs[activeSinceKey] = wallNow
                    prefs[activeHeartbeatKey] = wallNow
                    prefs[activeStartElapsedKey] = elapsedNow
                    prefs[activeHeartbeatElapsedKey] = elapsedNow
                    prefs[processIdKey] = Process.myPid()
                    prefs[lastLaunchKey] = wallNow
                }

                heartbeatJob?.cancel()
                heartbeatJob = scope.launch {
                    while (isActive) {
                        delay(10_000L)
                        val heartbeatWall = System.currentTimeMillis()
                        val heartbeatElapsed = SystemClock.elapsedRealtime()
                        mutex.withLock {
                            store.edit { prefs ->
                                val started = prefs[activeSinceKey] ?: 0L
                                val pid = prefs[processIdKey] ?: -1
                                if (started > 0L && pid == Process.myPid()) {
                                    prefs[activeHeartbeatKey] = heartbeatWall
                                    prefs[activeHeartbeatElapsedKey] = heartbeatElapsed
                                }
                            }
                        }
                    }
                }
            }
        }
    }'''
    stats = replace_function(stats, "fun beginSession(context: Context)", begin,
                             "MoonPlayStats.beginSession()")

    finish = r'''    fun finishSession(context: Context) {
        val app = context.applicationContext
        scope.launch(start = CoroutineStart.UNDISPATCHED) {
            mutex.withLock {
                heartbeatJob?.cancel()
                heartbeatJob = null
                val store = app.moonPlayStatsDataStore
                val elapsedNow = SystemClock.elapsedRealtime()
                store.edit { prefs ->
                    val started = prefs[activeSinceKey] ?: 0L
                    if (started > 0L) {
                        val pid = prefs[processIdKey] ?: -1
                        val elapsedStart = prefs[activeStartElapsedKey] ?: 0L
                        val elapsedDelta = elapsedNow - elapsedStart
                        val end = if (pid == Process.myPid() && elapsedStart > 0L && elapsedDelta >= 0L) {
                            started + elapsedDelta
                        } else {
                            // Never turn downtime or an old-format session into playtime.
                            prefs[activeHeartbeatKey] ?: started
                        }
                        recordSegment(prefs, started, end.coerceAtLeast(started))
                    }
                    prefs.remove(activeSinceKey)
                    prefs.remove(activeHeartbeatKey)
                    prefs.remove(activeStartElapsedKey)
                    prefs.remove(activeHeartbeatElapsedKey)
                    prefs.remove(processIdKey)
                }
            }
        }
    }'''
    stats = replace_function(stats, "fun finishSession(context: Context)", finish,
                             "MoonPlayStats.finishSession()")

    refresh = r'''    fun refresh(root: View) {
        val app = root.context.applicationContext
        scope.launch {
            val wallNow = System.currentTimeMillis()
            val elapsedNow = SystemClock.elapsedRealtime()

            // Serialize snapshots with session writes and recover only to the
            // last durable heartbeat when a previous process was killed.
            val prefs = mutex.withLock {
                val store = app.moonPlayStatsDataStore
                val initial = store.data.first()
                val abandonedStart = initial[activeSinceKey] ?: 0L
                val abandonedPid = initial[processIdKey] ?: -1
                val abandonedElapsedStart = initial[activeStartElapsedKey] ?: 0L
                val elapsedClockReset = abandonedElapsedStart > 0L && elapsedNow < abandonedElapsedStart
                if (abandonedStart > 0L &&
                    (abandonedPid != Process.myPid() || elapsedClockReset)
                ) {
                    store.edit { values ->
                        val started = values[activeSinceKey] ?: 0L
                        val pid = values[processIdKey] ?: -1
                        val storedElapsedStart = values[activeStartElapsedKey] ?: 0L
                        val clockReset = storedElapsedStart > 0L && elapsedNow < storedElapsedStart
                        if (started > 0L &&
                            (pid != Process.myPid() || clockReset)
                        ) {
                            val recoveredEnd = values[activeHeartbeatKey] ?: started
                            recordSegment(values, started, recoveredEnd.coerceAtLeast(started))
                            values.remove(activeSinceKey)
                            values.remove(activeHeartbeatKey)
                            values.remove(activeStartElapsedKey)
                            values.remove(activeHeartbeatElapsedKey)
                            values.remove(processIdKey)
                        }
                    }
                }
                store.data.first()
            }

            val activeSince = prefs[activeSinceKey] ?: 0L
            val activePid = prefs[processIdKey] ?: -1
            val elapsedStart = prefs[activeStartElapsedKey] ?: 0L
            val activeElapsed = elapsedNow - elapsedStart
            val currentSessionIsValid = activeSince > 0L &&
                activePid == Process.myPid() &&
                (elapsedStart <= 0L || activeElapsed >= 0L)
            val currentSessionStart = if (currentSessionIsValid) activeSince else 0L
            val activeDuration = if (currentSessionStart > 0L) {
                if (elapsedStart > 0L) {
                    activeElapsed
                } else {
                    (wallNow - currentSessionStart).coerceAtLeast(0L)
                }
            } else {
                0L
            }
            // Anchor the active interval to its original wall-clock date. This
            // prevents manual clock changes from adding or subtracting playtime.
            val effectiveNow = if (currentSessionStart > 0L) {
                currentSessionStart + activeDuration
            } else {
                wallNow
            }

            val (weekDays, todayIndex) = mondayWeekDays(prefs, effectiveNow, currentSessionStart)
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
    }'''
    stats = replace_function(stats, "fun refresh(root: View)", refresh,
                             "MoonPlayStats.refresh()")

    # Preserve the second-resolution formatter introduced by Alpha 46.
    if "totalSeconds % 60L" not in stats or "R.string.moon_stats_time_format" not in stats:
        raise SystemExit("Alpha 47: Alpha 46 second-precision formatter is missing.")

    write(STATS, stats)

    chart = read(CHART)
    if "private fun formatValue(millis: Long)" not in chart:
        raise SystemExit("Alpha 47: weekly playtime chart formatter is missing.")

    # The home fragment is resumed after Minecraft closes; refresh then so the
    # last committed session is immediately visible instead of a stale snapshot.
    menu = read(MENU)
    if "MoonPlayStats.refresh(binding.getRoot());" not in menu:
        raise SystemExit("Alpha 47: home screen does not refresh playtime on resume.")

    required = [
        "activeStartElapsedKey",
        "activeHeartbeatElapsedKey",
        "CoroutineStart.UNDISPATCHED",
        "SystemClock.elapsedRealtime()",
        "val effectiveNow =",
        "recordSegment(prefs, started, end.coerceAtLeast(started))",
        "values.remove(activeStartElapsedKey)",
        "R.string.moon_stats_time_format",
    ]
    for marker in required:
        if marker not in stats:
            raise SystemExit(f"Alpha 47 verification failed: MoonPlayStats.kt lacks {marker!r}")

    print("Alpha 47: session durations use monotonic elapsedRealtime instead of the adjustable wall clock.")
    print("Alpha 47: weekly/day buckets use a stable session timeline and split sessions at local midnight.")
    print("Alpha 47: crash recovery stops at the last persisted heartbeat and clears all session markers.")
    print("Alpha 47: home statistics refresh after returning from Minecraft; hours/minutes/seconds remain enabled.")


if __name__ == "__main__":
    main()
