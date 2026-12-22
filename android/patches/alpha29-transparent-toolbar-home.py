#!/usr/bin/env python3
"""Alpha 29: right-align Moon toolbar controls, remove hero, clear panels."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
RES = MODULE / "src/main/res"
ACTIVITY = RES / "layout/activity_launcher.xml"
HOME = RES / "layout/fragment_launcher.xml"
PROPERTIES = MODULE / "gradle.properties"


def update_tag(source: str, view_id: str, transform) -> str:
    # Same tag lookup pattern used successfully by the Alpha 28 patch.
    pattern = re.compile(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/' +
        re.escape(view_id) + r'")[^>]*>',
        re.DOTALL,
    )
    matches = list(pattern.finditer(source))
    if len(matches) != 1:
        raise ValueError(f"{view_id}: expected exactly one view, found {len(matches)}")
    match = matches[0]
    opening = match.group(0)
    updated = transform(opening)
    return source[:match.start()] + updated + source[match.end():]


def set_attr(tag: str, namespace: str, name: str, value: str) -> str:
    pattern = re.compile(r'\s+' + re.escape(namespace) + ':' + re.escape(name) + r'="[^"]*"')
    replacement = f'\n            {namespace}:{name}="{value}"'
    if pattern.search(tag):
        result, count = pattern.subn(replacement, tag, count=1)
        if count != 1:
            raise ValueError(f"Cannot update {namespace}:{name}")
        return result
    # Preserve Android self-closing tags such as <ImageView ... />.
    if tag.rstrip().endswith("/>"):
        trimmed = tag.rstrip()[:-2].rstrip()
        return trimmed + f'\n            {namespace}:{name}="{value}" />'
    return tag[:-1] + f'\n            {namespace}:{name}="{value}">'


def set_view_attr(source: str, view_id: str, namespace: str, name: str, value: str) -> str:
    return update_tag(source, view_id, lambda tag: set_attr(tag, namespace, name, value))


def main() -> None:
    for path in (ACTIVITY, HOME, PROPERTIES):
        if not path.is_file():
            raise FileNotFoundError(f"Required Android source is missing: {path}")

    activity = ACTIVITY.read_text(encoding="utf-8")

    # A packed horizontal chain spans from the parent start to the Settings gear.
    # Bias=1.0 packs all three existing views against the right edge, preserving
    # their IDs, view bindings and click listeners without reparenting.
    chain = (
        ("moon_website_button", {
            "layout_constraintStart_toStartOf": "parent",
            "layout_constraintEnd_toStartOf": "@id/moon_top_catalog_group",
            "layout_constraintHorizontal_chainStyle": "packed",
            "layout_constraintHorizontal_bias": "1.0",
        }),
        ("moon_top_catalog_group", {
            "layout_constraintStart_toEndOf": "@id/moon_website_button",
            "layout_constraintEnd_toStartOf": "@id/moon_console_button",
        }),
        ("moon_console_button", {
            "layout_constraintStart_toEndOf": "@id/moon_top_catalog_group",
            "layout_constraintEnd_toStartOf": "@id/setting_button",
        }),
    )
    for view_id, constraints in chain:
        # Validate and update the live toolbar view with the exact Alpha 28 matcher.
        for attr, value in constraints.items():
            activity = set_view_attr(activity, view_id, "app", attr, value)

    activity = set_view_attr(
        activity, "top_layout", "android", "background", "@android:color/transparent"
    )
    ACTIVITY.write_text(activity, encoding="utf-8")

    home = HOME.read_text(encoding="utf-8")
    # Hide the red-circled Moon hero banner directly in the actual home XML.
    home = set_view_attr(home, "moon_home_brand", "android", "visibility", "gone")

    # Clear the white-marked backplates only; all buttons and foreground cards stay.
    for view_id in ("play_main_layout", "play_buttons_layout", "version", "moon_play_dock"):
        try:
            home = set_view_attr(
                home, view_id, "android", "background", "@android:color/transparent"
            )
        except ValueError as error:
            if "expected exactly one view, found 0" not in str(error):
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

    # Verify that the exact IDs and right-side constraints are present.
    for view_id, attrs in chain:
        check_pattern = re.compile(
            r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/' +
            re.escape(view_id) + r'")[^>]*>',
            re.DOTALL,
        )
        match = check_pattern.search(activity)
        if match is None:
            raise AssertionError(f"{view_id} disappeared from toolbar XML")
        for attr, value in attrs.items():
            if f'app:{attr}="{value}"' not in match.group(0):
                raise AssertionError(f"{view_id} has incorrect app:{attr}")
    hero = re.search(
        r'<[A-Za-z0-9_:.]+\b(?=[^>]*\bandroid:id="@\+id/moon_home_brand")[^>]*>',
        home, re.DOTALL,
    )
    if hero is None or 'android:visibility="gone"' not in hero.group(0):
        raise AssertionError("Moon hero/banner is still visible")

    print("Alpha 29 applied: toolbar packed at right, hero hidden, marked panels transparent.")
    print("Moon Launcher 0.6.8-alpha (build 1080) configured.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        message = f"{type(error).__name__}: {error}".replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
        print(f"::error title=Alpha 29 layout patch::{message}", flush=True)
        raise
