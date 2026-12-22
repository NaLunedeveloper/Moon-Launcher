#!/usr/bin/env python3
"""Alpha 29: move Moon navigation to the right, remove hero banner, clear rails."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
RES = MODULE / "src/main/res"
ACTIVITY = RES / "layout/activity_launcher.xml"
HOME = RES / "layout/fragment_launcher.xml"
PROPERTIES = MODULE / "gradle.properties"


def element_bounds(source: str, view_id: str) -> tuple[int, int, str, str]:
    opening = re.compile(
        r'<([A-Za-z0-9_:.]+)\b(?=[^>]*\bandroid:id="@\+id/' +
        re.escape(view_id) + r'")[^>]*>',
        re.DOTALL,
    )
    matches = list(opening.finditer(source))
    if len(matches) != 1:
        raise ValueError(f"{view_id}: expected exactly one view, found {len(matches)}")
    match = matches[0]
    tag_name = match.group(1)
    open_tag = match.group(0)
    if open_tag.rstrip().endswith("/>"):
        return match.start(), match.end(), tag_name, open_tag

    token = re.compile(r'</?' + re.escape(tag_name) + r'\b[^>]*>', re.DOTALL)
    depth = 1
    for item in token.finditer(source, match.end()):
        text = item.group(0)
        if text.startswith("</"):
            depth -= 1
        elif not text.rstrip().endswith("/>"):
            depth += 1
        if depth == 0:
            return match.start(), item.end(), tag_name, open_tag
    raise ValueError(f"{view_id}: matching closing tag was not found")


def extract_element(source: str, view_id: str) -> tuple[str, str]:
    start, end, tag_name, opening = element_bounds(source, view_id)
    full = source[start:end]
    # These three controls move under a LinearLayout. ConstraintLayout-specific
    # anchors are removed from their root tags; nested catalog buttons are kept.
    clean_opening = re.sub(
        r'\s+app:layout_constraint[A-Za-z0-9_]+="[^"]*"',
        "",
        opening,
    )
    full = clean_opening + full[len(opening):]
    return source[:start] + source[end:], full


def replace_root_attribute(source: str, view_id: str, namespace: str, attr: str, value: str) -> str:
    start, end, _, opening = element_bounds(source, view_id)
    pattern = re.compile(r'\s+' + re.escape(namespace) + ':' + re.escape(attr) + r'="[^"]*"')
    replacement = f'\n        {namespace}:{attr}="{value}"'
    if pattern.search(opening):
        new_opening, count = pattern.subn(replacement, opening, count=1)
        if count != 1:
            raise ValueError(f"{view_id}: failed to update {namespace}:{attr}")
    else:
        new_opening = opening[:-1] + f'\n        {namespace}:{attr}="{value}">'
    return source[:start] + new_opening + source[start + len(opening):]


def set_transparent(source: str, view_id: str) -> str:
    return replace_root_attribute(
        source, view_id, "android", "background", "@android:color/transparent"
    )


def main() -> None:
    for path in (ACTIVITY, HOME, PROPERTIES):
        if not path.is_file():
            raise FileNotFoundError(f"Required Android source is missing: {path}")

    activity = ACTIVITY.read_text(encoding="utf-8")

    required_ids = ("moon_website_button", "moon_top_catalog_group", "moon_console_button")
    for view_id in required_ids:
        element_bounds(activity, view_id)

    # Move all navigation controls into one right-aligned cluster. The order is
    # preserved as Website, Mod Catalog + Moon Catalog, Console, Settings.
    if 'android:id="@+id/moon_navigation_cluster"' not in activity:
        moved = {}
        for view_id in required_ids:
            activity, moved[view_id] = extract_element(activity, view_id)

        _, _, _, settings_tag = element_bounds(activity, "setting_button")
        cluster = '''        <LinearLayout
            android:id="@+id/moon_navigation_cluster"
            android:layout_width="wrap_content"
            android:layout_height="match_parent"
            android:layout_marginEnd="@dimen/_5sdp"
            android:gravity="center_vertical"
            android:orientation="horizontal"
            app:layout_constraintBottom_toBottomOf="parent"
            app:layout_constraintEnd_toStartOf="@id/setting_button"
            app:layout_constraintTop_toTopOf="parent">

''' + moved["moon_website_button"] + "\n\n" + moved["moon_top_catalog_group"] + "\n\n" + moved["moon_console_button"] + '''
        </LinearLayout>

'''
        # Recompute the position after removing the three old toolbar children.
        setting_start, _, _, _ = element_bounds(activity, "setting_button")
        activity = activity[:setting_start] + cluster + activity[setting_start:]

    # The top rail itself is clear; the individual Moon buttons keep their
    # purple translucent surfaces and the wallpaper remains visible behind them.
    activity = set_transparent(activity, "top_layout")
    ACTIVITY.write_text(activity, encoding="utf-8")

    home = HOME.read_text(encoding="utf-8")
    # Hide the Moon wordmark/banner itself. The image is no longer laid out in
    # the red-marked region; player, stats and launch controls remain intact.
    home = replace_root_attribute(home, "moon_home_brand", "android", "visibility", "gone")

    # The white-marked rails are overlays, not content: reveal the existing
    # launcher wallpaper behind the version/play area without hiding controls.
    for view_id in ("play_main_layout", "play_buttons_layout", "version"):
        try:
            home = set_transparent(home, view_id)
        except ValueError as exc:
            if "expected exactly one view, found 0" not in str(exc):
                raise
            # A layout variant may not have this optional view.
    if "moon_play_dock" in home:
        try:
            home = set_transparent(home, "moon_play_dock")
        except ValueError:
            pass
    HOME.write_text(home, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1080"),
        ("launcher_version_name", "0.6.8-alpha"),
    ):
        properties, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            f"{key}={value}",
            properties,
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key}; found {count}")
    PROPERTIES.write_text(properties, encoding="utf-8")

    # Static assertions make it impossible for an unused controller class to
    # masquerade as an applied UI change.
    final_activity = ACTIVITY.read_text(encoding="utf-8")
    final_home = HOME.read_text(encoding="utf-8")
    cluster_start, cluster_end, _, _ = element_bounds(final_activity, "moon_navigation_cluster")
    cluster_xml = final_activity[cluster_start:cluster_end]
    expected_order = [
        cluster_xml.find('android:id="@+id/moon_website_button"'),
        cluster_xml.find('android:id="@+id/moon_top_catalog_group"'),
        cluster_xml.find('android:id="@+id/moon_console_button"'),
    ]
    if any(pos < 0 for pos in expected_order) or expected_order != sorted(expected_order):
        raise AssertionError("Navigation controls are not in the requested right-side order.")
    if 'android:visibility="gone"' not in final_home[element_bounds(final_home, "moon_home_brand")[0]:element_bounds(final_home, "moon_home_brand")[1]]:
        raise AssertionError("Moon hero/banner is not hidden.")
    for view_id in ("top_layout",):
        _, _, _, tag = element_bounds(final_activity, view_id)
        if '@android:color/transparent' not in tag:
            raise AssertionError(f"{view_id} background is not transparent.")

    print("Alpha 29 applied: right-side toolbar cluster, hero banner hidden, marked rails transparent.")
    print("Moon Launcher 0.6.8-alpha (build 1080) configured.")


if __name__ == "__main__":
    main()
