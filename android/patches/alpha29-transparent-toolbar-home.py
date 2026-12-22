#!/usr/bin/env python3
"""Alpha 29: move Moon navigation to the right, remove hero banner, clear rails."""
from __future__ import annotations

import re
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
RES = MODULE / "src/main/res"
ACTIVITY = RES / "layout/activity_launcher.xml"
HOME = RES / "layout/fragment_launcher.xml"
PROPERTIES = MODULE / "gradle.properties"

ANDROID = "http://schemas.android.com/apk/res/android"
APP = "http://schemas.android.com/apk/res-auto"


def load_xml(path: Path) -> ET.ElementTree:
    # Preserve the namespace prefixes already used by the source resource.
    for _, (prefix, uri) in ET.iterparse(path, events=("start-ns",)):
        ET.register_namespace(prefix, uri)
    parser = ET.XMLParser(target=ET.TreeBuilder(insert_comments=True))
    return ET.parse(path, parser=parser)


def find_by_id(root: ET.Element, view_id: str) -> ET.Element:
    target = f"@+id/{view_id}"
    matches = [node for node in root.iter() if node.attrib.get(ANDROID + "id") == target]
    if len(matches) != 1:
        raise ValueError(f"{view_id}: expected exactly one view, found {len(matches)}")
    return matches[0]


def parent_of(root: ET.Element, child: ET.Element) -> ET.Element:
    for parent in root.iter():
        if child in list(parent):
            return parent
    raise ValueError("Parent view was not found in the resource tree")


def set_transparent(root: ET.Element, view_id: str, required: bool = True) -> None:
    try:
        node = find_by_id(root, view_id)
    except ValueError:
        if required:
            raise
        return
    node.set(ANDROID + "background", "@android:color/transparent")


def save_xml(tree: ET.ElementTree, path: Path) -> None:
    tree.write(path, encoding="utf-8", xml_declaration=True)


def main() -> None:
    for path in (ACTIVITY, HOME, PROPERTIES):
        if not path.is_file():
            raise FileNotFoundError(f"Required Android source is missing: {path}")

    activity_tree = load_xml(ACTIVITY)
    activity_root = activity_tree.getroot()
    top = find_by_id(activity_root, "top_layout")
    settings = find_by_id(activity_root, "setting_button")

    nav_ids = ("moon_website_button", "moon_top_catalog_group", "moon_console_button")
    nav_nodes = [find_by_id(activity_root, view_id) for view_id in nav_ids]
    nav_parents = [parent_of(activity_root, node) for node in nav_nodes]
    if any(parent is not top for parent in nav_parents):
        raise ValueError("Website, catalog and Console controls must be direct toolbar children")

    # Reparent the existing live controls into a single horizontal group. IDs and
    # click listeners stay intact, so ViewBinding and role checks keep working.
    cluster_id = "@+id/moon_navigation_cluster"
    try:
        cluster = find_by_id(activity_root, "moon_navigation_cluster")
        if parent_of(activity_root, cluster) is not top:
            raise ValueError("moon_navigation_cluster is not a child of top_layout")
    except ValueError as exc:
        if "found 0" not in str(exc):
            raise
        cluster = ET.Element("LinearLayout", {
            ANDROID + "id": cluster_id,
            ANDROID + "layout_width": "wrap_content",
            ANDROID + "layout_height": "match_parent",
            ANDROID + "layout_marginEnd": "@dimen/_5sdp",
            ANDROID + "gravity": "center_vertical",
            ANDROID + "orientation": "horizontal",
            APP + "layout_constraintBottom_toBottomOf": "parent",
            APP + "layout_constraintEnd_toStartOf": "@id/setting_button",
            APP + "layout_constraintTop_toTopOf": "parent",
        })
        settings_index = list(top).index(settings)
        top.insert(settings_index, cluster)

    for node in nav_nodes:
        old_parent = parent_of(activity_root, node)
        if old_parent is not cluster:
            old_parent.remove(node)
            # ConstraintLayout params are invalid after reparenting to LinearLayout.
            for attribute in list(node.attrib):
                if attribute.startswith(APP + "layout_constraint"):
                    del node.attrib[attribute]
            cluster.append(node)

    # Right-align the cluster immediately before the Settings gear.
    top.set(ANDROID + "background", "@android:color/transparent")
    save_xml(activity_tree, ACTIVITY)

    home_tree = load_xml(HOME)
    home_root = home_tree.getroot()

    # Remove the Moon hero image/banner from the layout itself. This is static
    # XML visibility, not an uncalled controller or a runtime-only suggestion.
    hero = find_by_id(home_root, "moon_home_brand")
    hero.set(ANDROID + "visibility", "gone")

    # Clear the highlighted upper/lower panels and version strip, while leaving
    # individual player, stats, Settings and Play controls untouched.
    set_transparent(home_root, "play_main_layout")
    set_transparent(home_root, "play_buttons_layout")
    set_transparent(home_root, "version")
    set_transparent(home_root, "moon_play_dock", required=False)
    save_xml(home_tree, HOME)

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

    # Final source assertions.
    final_activity = load_xml(ACTIVITY).getroot()
    final_home = load_xml(HOME).getroot()
    final_cluster = find_by_id(final_activity, "moon_navigation_cluster")
    child_ids = [child.attrib.get(ANDROID + "id") for child in list(final_cluster)]
    expected = [
        "@+id/moon_website_button",
        "@+id/moon_top_catalog_group",
        "@+id/moon_console_button",
    ]
    if child_ids != expected:
        raise AssertionError(f"Toolbar order mismatch: {child_ids!r}")
    if find_by_id(final_home, "moon_home_brand").attrib.get(ANDROID + "visibility") != "gone":
        raise AssertionError("Moon hero/banner remains visible")
    for view_id in ("top_layout",):
        if find_by_id(final_activity, view_id).attrib.get(ANDROID + "background") != "@android:color/transparent":
            raise AssertionError(f"{view_id} is not transparent")
    for view_id in ("play_main_layout", "play_buttons_layout", "version"):
        if find_by_id(final_home, view_id).attrib.get(ANDROID + "background") != "@android:color/transparent":
            raise AssertionError(f"{view_id} is not transparent")

    print("Alpha 29 applied: right-side toolbar cluster, hero banner hidden, marked rails transparent.")
    print("Moon Launcher 0.6.8-alpha (build 1080) configured.")


if __name__ == "__main__":
    main()
