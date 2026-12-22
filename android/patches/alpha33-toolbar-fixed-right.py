#!/usr/bin/env python3
"""Alpha 33: position the toolbar controls by absolute screen geometry.

Unlike the earlier accumulated translation, this sets each view's translation
from its desired screen X on every pass. It works even when the controls and
the settings anchor are not direct siblings in the same ViewGroup.
"""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/net/kdt/pojavlaunch/LauncherActivity.java"
PROPERTIES = MODULE / "gradle.properties"


def method_bounds(source: str, signature: str) -> tuple[int, int]:
    start = source.find(signature)
    if start < 0:
        raise ValueError(f"Missing Java method: {signature}")
    opening = source.find("{", start)
    if opening < 0:
        raise ValueError(f"Missing opening brace for: {signature}")
    depth = 0
    in_string = in_char = escaped = False
    in_line_comment = in_block_comment = False
    for index in range(opening, len(source)):
        char = source[index]
        nxt = source[index + 1] if index + 1 < len(source) else ""
        if in_line_comment:
            if char == "\n":
                in_line_comment = False
            continue
        if in_block_comment:
            if char == "*" and nxt == "/":
                in_block_comment = False
            continue
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            continue
        if in_char:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == "'":
                in_char = False
            continue
        if char == "/" and nxt == "/":
            in_line_comment = True
            continue
        if char == "/" and nxt == "*":
            in_block_comment = True
            continue
        if char == '"':
            in_string = True
            continue
        if char == "'":
            in_char = True
            continue
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return start, index + 1
    raise ValueError(f"Unclosed Java method: {signature}")


def replace_method(source: str, signature: str, replacement: str) -> str:
    start, end = method_bounds(source, signature)
    return source[:start] + replacement + source[end:]


def append_to_method(source: str, signature: str, statement: str) -> str:
    start, end = method_bounds(source, signature)
    body = source[start:end]
    if statement in body:
        return source
    body = body[:-1] + "\n" + statement + "\n    }"
    return source[:start] + body + source[end:]


def main() -> None:
    if not JAVA.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("LauncherActivity.java or gradle.properties is missing")

    java = JAVA.read_text(encoding="utf-8")
    if "private static native float moonRustToolbarOffset(" not in java:
        raise ValueError("Alpha 32 Rust toolbar bridge is missing")
    if "private boolean moonToolbarLayoutListenerInstalled" not in java:
        raise ValueError("Alpha 31 toolbar layout listener field is missing")

    replacement = r'''    /**
     * Pin Website, the two-catalog group and the optional owner Console to the
     * right edge, immediately before Download (when visible) or Settings.
     *
     * Positions are calculated in screen coordinates and converted back to
     * each view's own parent coordinates. Every pass sets an absolute
     * translation from getLeft(), never adds to a previous translation.
     */
    private void applyMoonToolbarRightAlignment() {
        if (binding == null) return;

        final androidx.constraintlayout.widget.ConstraintLayout toolbar = binding.topLayout;
        final android.view.View website = binding.moonWebsiteButton;
        final android.view.View catalogs = binding.moonTopCatalogGroup;
        final android.view.View console = binding.moonConsoleButton;
        final android.view.View settings = binding.settingButton;
        final android.view.View download = binding.downloadButton;

        if (!moonToolbarLayoutListenerInstalled) {
            android.view.View.OnLayoutChangeListener relayout =
                    (view, left, top, right, bottom, oldLeft, oldTop, oldRight, oldBottom) -> {
                if (binding != null) {
                    binding.topLayout.post(this::applyMoonToolbarRightAlignment);
                }
            };
            toolbar.addOnLayoutChangeListener(relayout);
            website.addOnLayoutChangeListener(relayout);
            catalogs.addOnLayoutChangeListener(relayout);
            console.addOnLayoutChangeListener(relayout);
            settings.addOnLayoutChangeListener(relayout);
            download.addOnLayoutChangeListener(relayout);
            moonToolbarLayoutListenerInstalled = true;
        }

        final android.view.View rightAnchor =
                download.getVisibility() == android.view.View.VISIBLE && download.getWidth() > 0
                        ? download : settings;

        if (toolbar.getWidth() <= 0 || rightAnchor.getWidth() <= 0 ||
                website.getWidth() <= 0 || catalogs.getWidth() <= 0) {
            toolbar.post(this::applyMoonToolbarRightAlignment);
            return;
        }

        android.view.View[] candidates = new android.view.View[] {
                website, catalogs, console
        };
        android.view.View[] navigation = new android.view.View[candidates.length];
        int count = 0;
        for (android.view.View item : candidates) {
            if (item.getVisibility() != android.view.View.VISIBLE) continue;
            if (!(item.getParent() instanceof android.view.View)) {
                android.util.Log.e("MoonToolbar", "Navigation view has no positioned parent: " + item);
                continue;
            }
            if (item.getWidth() <= 0) {
                toolbar.post(this::applyMoonToolbarRightAlignment);
                return;
            }
            navigation[count++] = item;
        }

        if (count < 2) {
            android.util.Log.e("MoonToolbar",
                    "Expected Website and Catalog controls to be visible; visible=" + count);
            return;
        }

        final float density = getResources().getDisplayMetrics().density;
        final float gap = 7.0f * density;
        int totalWidth = 0;
        for (int i = 0; i < count; i++) {
            totalWidth += navigation[i].getWidth();
        }
        totalWidth += Math.round(gap * (count - 1));

        int[] anchorLocation = new int[2];
        rightAnchor.getLocationOnScreen(anchorLocation);
        final float rightEdge = anchorLocation[0] - gap;

        float cursor;
        try {
            // Rust returns rightEdge - occupiedWidth = absolute group left.
            cursor = moonRustToolbarOffset(rightEdge, totalWidth);
        } catch (UnsatisfiedLinkError error) {
            android.util.Log.w("MoonRustUI",
                    "Using Java toolbar-position fallback.", error);
            cursor = rightEdge - totalWidth;
        }

        final float groupLeft = cursor;
        for (int i = 0; i < count; i++) {
            android.view.View item = navigation[i];
            android.view.View parent = (android.view.View) item.getParent();
            int[] parentLocation = new int[2];
            parent.getLocationOnScreen(parentLocation);

            // Absolute assignment: safe to call again after rotation/resizing.
            item.setTranslationX(cursor - parentLocation[0] - item.getLeft());
            cursor += item.getWidth() + gap;
        }

        int[] firstLocation = new int[2];
        int[] lastLocation = new int[2];
        navigation[0].getLocationOnScreen(firstLocation);
        navigation[count - 1].getLocationOnScreen(lastLocation);
        android.util.Log.i("MoonToolbar",
                "Pinned Website/Catalogs to right: left=" + firstLocation[0] +
                ", right=" + (lastLocation[0] + navigation[count - 1].getWidth()) +
                ", desiredLeft=" + groupLeft + ", anchorLeft=" + anchorLocation[0] +
                ", toolbarWidth=" + toolbar.getWidth());
    }'''
    java = replace_method(
        java,
        "    private void applyMoonToolbarRightAlignment() {",
        replacement,
    )

    # Re-run after the button text/role/visibility has been refreshed.
    java = append_to_method(
        java,
        "    private void updateMoonTopCatalogButtons() {",
        "        binding.topLayout.post(this::applyMoonToolbarRightAlignment);",
    )
    java = append_to_method(
        java,
        "    private void updateMoonConsoleButton() {",
        "        binding.topLayout.post(this::applyMoonToolbarRightAlignment);",
    )
    java = append_to_method(
        java,
        "    private void processViews() {",
        "        binding.topLayout.post(this::applyMoonToolbarRightAlignment);",
    )
    java = append_to_method(
        java,
        "    protected void onResume() {",
        "        binding.topLayout.post(this::applyMoonToolbarRightAlignment);",
    )

    JAVA.write_text(java, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1086"),
        ("launcher_version_name", "0.6.14-alpha"),
    ):
        properties, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            f"{key}={value}",
            properties,
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key}; found {count}")
    PROPERTIES.write_text(properties, encoding="utf-8")

    check = JAVA.read_text(encoding="utf-8")
    start, end = method_bounds(
        check, "    private void applyMoonToolbarRightAlignment() {"
    )
    method = check[start:end]
    required = (
        "website, catalogs, console",
        "rightAnchor.getLocationOnScreen(anchorLocation)",
        "moonRustToolbarOffset(rightEdge, totalWidth)",
        "item.setTranslationX(cursor - parentLocation[0] - item.getLeft())",
        "Pinned Website/Catalogs to right",
    )
    for token in required:
        if token not in method:
            raise AssertionError(f"Absolute toolbar positioning missing: {token}")
    forbidden = (
        "item.setTranslationX(item.getTranslationX() + delta)",
        "website.getParent() != toolbar",
        "catalogs.getParent() != toolbar",
        "console.getParent() != toolbar",
    )
    if any(token in method for token in forbidden):
        raise AssertionError("Previous cumulative translation/parent guard is still present")
    if "launcher_version_code=1086" not in properties:
        raise AssertionError("Incorrect Alpha 33 version code")
    if "launcher_version_name=0.6.14-alpha" not in properties:
        raise AssertionError("Incorrect Alpha 33 version name")

    print("Alpha 33: Website and both catalogs receive absolute right-side positions.")
    print("Every position is recalculated from screen geometry without cumulative translation.")
    print("Moon Launcher 0.6.14-alpha (build 1086) configured.")


if __name__ == "__main__":
    main()
