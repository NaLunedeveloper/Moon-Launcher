#!/usr/bin/env python3
"""Alpha 29: move navigation to right, remove hero banner, clear rails."""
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
    # Alpha 28 already verifies these literal android:id values using a regex.
    # Locate the exact literal directly to avoid regex namespace/format drift.
    target = f'android:id="@+id/{view_id}"'
    first = source.find(target)
    if first < 0:
        raise ValueError(f"{view_id}: literal Android id not found")
    if source.find(target, first + len(target)) >= 0:
        raise ValueError(f"{view_id}: duplicate literal Android id found")

    start = source.rfind("<", 0, first)
    if start < 0:
        raise ValueError(f"{view_id}: opening tag start not found")
    tag_end = source.find(">", first)
    if tag_end < 0:
        raise ValueError(f"{view_id}: opening tag end not found")
    opening = source[start:tag_end + 1]
    name_match = re.match(r'<([A-Za-z0-9_:.]+)', opening)
    if name_match is None:
        raise ValueError(f"{view_id}: invalid opening tag")
    tag_name = name_match.group(1)

    if opening.rstrip().endswith("/>"):
        return start, tag_end + 1, tag_name, opening

    token = re.compile(r'</?' + re.escape(tag_name) + r'\\b[^>]*>', re.DOTALL)
    depth = 1
    for item in token.finditer(source, tag_end + 1):
        token_text = item.group(0)
        if token_text.startswith("</"):
            depth -= 1
        elif not token_text.rstrip().endswith("/>"):
            depth += 1
        if depth == 0:
            return start, item.end(), tag_name, opening
    raise ValueError(f"{view_id}: matching closing tag was not found")


def update_opening(source: str, view_id: str, transform) -> str:
    start, end, tag_name, opening = element_bounds(source, view_id)
    updated = transform(opening)
    return source[:start] + updated + source[start + len(opening):]


def set_attribute(tag: str, namespace: str, name: str, value: str) -> str:
    attr = re.compile(r'\s+' + re.escape(namespace) + ':' + re.escape(name) + r'="[^"]*"')
    replacement = f'\n        {namespace}:{name}="{value}"'
    if attr.search(tag):
        result, count = attr.subn(replacement, tag, count=1)
        if count != 1:
            raise ValueError(f"Cannot update {namespace}:{name}")
        return result
    return tag[:-1] + f'\n        {namespace}:{name}="{value}">'


def strip_constraint_attributes(tag: str) -> str:
    return re.sub(r'\s+app:layout_constraint[A-Za-z0-9_]+="[^"]*"', "", tag)


def extract_element(source: str, view_id: str) -> tuple[str, str]:
    start, end, _, opening = element_bounds(source, view_id)
    full = source[start:end]
    cleaned = strip_constraint_attributes(opening)
    full = cleaned + full[len(opening):]
    return source[:start] + source[end:], full


def insert_inside(source: str, parent_id: str, payload: str) -> str:
    start, end, tag_name, opening = element_bounds(source, parent_id)
    close = f"</{tag_name}>"
    close_start = source.rfind(close, start, end)
    if close_start < 0:
        raise ValueError(f"{parent_id}: closing tag not found")
    return source[:close_start] + payload + "\n" + source[close_start:]


def set_root_attr(source: str, view_id: str, namespace: str, name: str, value: str) -> str:
    return update_opening(source, view_id, lambda tag: set_attribute(tag, namespace, name, value))


CURRENT_STAGE = "startup"


def main() -> None:
    global CURRENT_STAGE
    CURRENT_STAGE = "startup"
    for path in (ACTIVITY, HOME, PROPERTIES):
        if not path.is_file():
            raise FileNotFoundError(f"Required Android source is missing: {path}")

    activity = ACTIVITY.read_text(encoding="utf-8")
    # Ensure all controls exist before changing any source text.
    for view_id in ("top_layout", "setting_button", "moon_website_button",
                    "moon_top_catalog_group", "moon_console_button"):
        CURRENT_STAGE = f"precheck {view_id}"
        print(f"Alpha29 diagnostic: {CURRENT_STAGE}", flush=True)
        element_bounds(activity, view_id)

    if 'android:id="@+id/moon_navigation_cluster"' not in activity:
        moved = {}
        # Remove from leftmost to rightmost; recompute each source range after
        # every extraction so adjacent toolbar controls cannot be swallowed.
        for view_id in ("moon_website_button", "moon_top_catalog_group", "moon_console_button"):
            CURRENT_STAGE = f"extract {view_id}"
            print(f"Alpha29 diagnostic: {CURRENT_STAGE}", flush=True)
            activity, moved[view_id] = extract_element(activity, view_id)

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
        activity = insert_inside(activity, "top_layout", cluster)

    activity = set_root_attr(
        activity, "top_layout", "android", "background", "@android:color/transparent"
    )
    ACTIVITY.write_text(activity, encoding="utf-8")

    home = HOME.read_text(encoding="utf-8")
    home = set_root_attr(home, "moon_home_brand", "android", "visibility", "gone")

    # Make the right play/version layers transparent; optional containers differ
    # slightly between upstream layout revisions, so missing optional IDs skip.
    for view_id in ("play_main_layout", "play_buttons_layout", "version", "moon_play_dock"):
        try:
            home = set_root_attr(
                home, view_id, "android", "background", "@android:color/transparent"
            )
        except ValueError as exc:
            if "expected exactly one view, found 0" not in str(exc):
                raise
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

    # Static assertions: the controls must now live inside one right-side group.
    _, cluster_end, _, _ = element_bounds(activity, "moon_navigation_cluster")
    cluster_start, _, _, _ = element_bounds(activity, "moon_navigation_cluster")
    cluster_xml = activity[cluster_start:cluster_end]
    positions = [
        cluster_xml.find('android:id="@+id/moon_website_button"'),
        cluster_xml.find('android:id="@+id/moon_top_catalog_group"'),
        cluster_xml.find('android:id="@+id/moon_console_button"'),
    ]
    if any(p < 0 for p in positions) or positions != sorted(positions):
        raise AssertionError("Website/Catalog/Console controls are not in the right-side group")
    hero_start, hero_end, _, hero_tag = element_bounds(home, "moon_home_brand")
    if 'android:visibility="gone"' not in hero_tag:
        raise AssertionError("Moon hero/banner is not hidden")
    top_start, _, _, top_tag = element_bounds(activity, "top_layout")
    if '@android:color/transparent' not in top_tag:
        raise AssertionError("Top toolbar is not transparent")

    print("Alpha 29 applied: right-side toolbar cluster, hero banner hidden, marked rails transparent.")
    print("Moon Launcher 0.6.8-alpha (build 1080) configured.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        message = f"{type(error).__name__}: {error}".replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::error title=Alpha 29 layout patch::{message}", flush=True)
        raise
