#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export M="$ROOT/android/source/ZalithLauncher"
python3 - <<'PY'
import os, re
from pathlib import Path
m = Path(os.environ["M"])
j = m / "src/main/java"

def sub(path, old, new):
    s = path.read_text(encoding="utf-8")
    if s.count(old) != 1:
        raise SystemExit(f"{path.name}: expected one match for {old!r}, found {s.count(old)}")
    path.write_text(s.replace(old, new), encoding="utf-8")

# 1) Keep every toolbar action in a non-overlapping right-to-left constraint chain:
#    Website -> catalog group -> Console -> Settings.
layout = m / "src/main/res/layout/activity_launcher.xml"
s = layout.read_text(encoding="utf-8")

def set_end_anchor(source, view_id, target_id):
    pattern = re.compile(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*android:id="@\+id/' + re.escape(view_id) + r'")[^>]*>',
        re.DOTALL
    )
    matches = list(pattern.finditer(source))
    if len(matches) != 1:
        raise SystemExit(f"{view_id}: expected one toolbar view, found {len(matches)}")
    tag = matches[0].group(0)
    anchor = re.compile(r'\s+app:layout_constraintEnd_to(?:StartOf|EndOf)="[^"]*"')
    tag2, count = anchor.subn('', tag, count=1)
    if count > 1:
        raise SystemExit(f"{view_id}: expected at most one end constraint, found {count}")
    # Some upstream toolbar variants omit the end constraint entirely.
    tag2 = tag2[:-1] + f'\n            app:layout_constraintEnd_toStartOf="@id/{target_id}">'
    return source[:matches[0].start()] + tag2 + source[matches[0].end():]

s = set_end_anchor(s, "moon_website_button", "moon_top_catalog_group")
s = set_end_anchor(s, "moon_top_catalog_group", "moon_console_button")
s = set_end_anchor(s, "moon_console_button", "setting_button")
layout.write_text(s, encoding="utf-8")

# 2) MP4: fill the landscape screen without stretching.
v = j / "com/movtery/zalithlauncher/ui/view/MoonVideoWallpaperView.kt"
sub(v, "ready.setVideoScalingMode(MediaPlayer.VIDEO_SCALING_MODE_SCALE_TO_FIT_WITH_CROPPING)",
       "fit(ready.videoWidth, ready.videoHeight)")
sub(v, "height: Int) = Unit",
       "height: Int) {\n        mediaPlayer?.let { if (prepared) fit(it.videoWidth, it.videoHeight) }\n    }")
sub(v, "    private fun resumePlayerIfVisible() {", '''    private fun fit(videoW: Int, videoH: Int) {
        if (videoW <= 0 || videoH <= 0 || width <= 0 || height <= 0) return
        val scale = maxOf(width.toFloat() / videoW, height.toFloat() / videoH)
        setTransform(android.graphics.Matrix().apply {
            setScale(videoW * scale / width, videoH * scale / height, width / 2f, height / 2f)
        })
    }

    private fun resumePlayerIfVisible() {''')

# 3) Badge color per role.
a = j / "net/kdt/pojavlaunch/LauncherActivity.java"
show = "binding.moonProfileVerifiedBadge.setVisibility(android.view.View.VISIBLE);"
sub(a, show, show + '''
            android.graphics.drawable.Drawable badgeBg =
                    binding.moonProfileVerifiedBadge.getBackground().mutate();
            if (badgeBg instanceof android.graphics.drawable.GradientDrawable) {
                String color = "owner".equals(role) ? "#E5B83B"
                        : "moderator".equals(role) ? "#49B6E8" : "#8B65F2";
                ((android.graphics.drawable.GradientDrawable) badgeBg)
                        .setColor(android.graphics.Color.parseColor(color));
            }''')

p = m / "gradle.properties"
s = p.read_text(encoding="utf-8")
s, code_count = re.subn(r"(?m)^launcher_version_code=.*$", "launcher_version_code=1079", s)
s, name_count = re.subn(r"(?m)^launcher_version_name=.*$", "launcher_version_name=0.6.7-alpha", s)
if code_count != 1 or name_count != 1:
    raise SystemExit(f"Unexpected version properties counts: code={code_count}, name={name_count}")
p.write_text(s, encoding="utf-8")
PY
echo "Alpha 28 applied."
