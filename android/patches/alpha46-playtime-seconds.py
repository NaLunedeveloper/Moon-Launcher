#!/usr/bin/env python3
"""Alpha 46: expose playtime with hour, minute and second precision."""
from pathlib import Path
import re

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher"
STATS = JAVA / "ui/subassembly/account/MoonPlayStats.kt"
CHART = JAVA / "ui/subassembly/account/MoonWeekPlaytimeChartView.kt"
LAYOUT = MODULE / "src/main/res/layout/moon_stats_card.xml"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 46 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, text: str) -> None:
    path.write_text(text, encoding="utf-8")


def replace_function(source: str, signature: str, replacement: str, label: str) -> str:
    start = source.find(signature)
    if start < 0:
        raise SystemExit(f"Alpha 46: cannot find {label}.")
    brace = source.find("{", start)
    if brace < 0:
        raise SystemExit(f"Alpha 46: malformed {label} declaration.")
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
        raise SystemExit(f"Alpha 46: unterminated {label}.")
    return source[:start] + replacement + source[end:]


def main() -> None:
    stats = read(STATS)
    duration_signature = "private fun formatDuration(context: Context, millis: Long): String"
    duration_function = """private fun formatDuration(context: Context, millis: Long): String {
        val totalSeconds = millis.coerceAtLeast(0L) / 1_000L
        val hours = totalSeconds / 3_600L
        val minutes = (totalSeconds % 3_600L) / 60L
        val seconds = totalSeconds % 60L
        return context.getString(
            R.string.moon_stats_time_format,
            hours,
            minutes,
            seconds
        )
    }"""
    stats = replace_function(
        stats, duration_signature, duration_function,
        "MoonPlayStats.formatDuration()"
    )
    if stats.count("formatDuration(app,") < 3:
        raise SystemExit("Alpha 46: total, today and weekly duration fields are not all formatted.")
    write(STATS, stats)

    chart = read(CHART)
    chart_signature = "private fun formatValue(millis: Long): String"
    chart_function = """private fun formatValue(millis: Long): String {
        val totalSeconds = millis.coerceAtLeast(0L) / 1_000L
        val hours = totalSeconds / 3_600L
        val minutes = (totalSeconds % 3_600L) / 60L
        val seconds = totalSeconds % 60L
        return when {
            hours > 0L -> String.format(Locale.getDefault(), "%dч", hours)
            minutes > 0L -> String.format(Locale.getDefault(), "%dм", minutes)
            seconds > 0L -> String.format(Locale.getDefault(), "%dс", seconds)
            else -> "0с"
        }
    }"""
    chart = replace_function(chart, chart_signature, chart_function, "weekly chart formatValue()")
    write(CHART, chart)

    if LAYOUT.is_file():
        layout = read(LAYOUT)
        layout = re.sub(r"0\s*ч\s*00\s*м(?!\s*00\s*с)", "0 ч 00 м 00 с", layout)
        write(LAYOUT, layout)

    # Keep the displayed zero state and format string localized.
    string_files = [
        (MODULE / "src/main/res/values/strings.xml", {
            "moon_stats_time_format": "%1$d ч %2$02d м %3$02d с",
            "moon_stats_zero_time": "0 ч 00 м 00 с",
        }),
        (MODULE / "src/main/res/values-en/strings.xml", {
            "moon_stats_time_format": "%1$d h %2$02d m %3$02d s",
            "moon_stats_zero_time": "0 h 00 m 00 s",
        }),
    ]
    for path, entries in string_files:
        xml = read(path)
        for name, value in entries.items():
            pattern = rf'<string\\s+name="{re.escape(name)}">[\\s\\S]*?</string>'
            escaped = value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
            tag = f'<string name="{name}">{escaped}</string>'
            if re.search(pattern, xml):
                xml = re.sub(pattern, lambda _: tag, xml, count=1)
            else:
                close = xml.rfind("</resources>")
                if close < 0:
                    raise SystemExit(f"Alpha 46: invalid string resources file: {path}")
                xml = xml[:close] + "    " + tag + "\\n" + xml[close:]
        write(path, xml)

    checks = [
        (STATS, "R.string.moon_stats_time_format"),
        (STATS, "totalSeconds % 60L"),
        (CHART, '"%dс"'),
        (CHART, '"0с"'),
    ]
    for path, marker in checks:
        if marker not in read(path):
            raise SystemExit(f"Alpha 46 verification failed: {path} lacks {marker!r}")

    print("Alpha 46: total, today and weekly playtime now display hours, minutes and seconds.")
    print("Alpha 46: weekly chart labels preserve seconds for sessions shorter than one minute.")


if __name__ == "__main__":
    main()
