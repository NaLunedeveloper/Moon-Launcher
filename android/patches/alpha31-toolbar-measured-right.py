#!/usr/bin/env python3
"""Alpha 31: move the complete Moon navigation block using measured runtime geometry."""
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
        next_char = source[index + 1] if index + 1 < len(source) else ""
        if in_line_comment:
            if char == "\n":
                in_line_comment = False
            continue
        if in_block_comment:
            if char == "*" and next_char == "/":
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
        if char == "/" and next_char == "/":
            in_line_comment = True
            continue
        if char == "/" and next_char == "*":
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


def main() -> None:
    if not JAVA.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("LauncherActivity.java or gradle.properties is missing")

    java = JAVA.read_text(encoding="utf-8")

    field_old = "    private android.widget.LinearLayout moonNavigationCluster;"
    field_new = "    private boolean moonToolbarLayoutListenerInstalled = false;"
    if field_old in java and field_new not in java:
        java = java.replace(field_old, field_new, 1)
    elif field_new not in java:
        marker = "    private void applyMoonToolbarRightAlignment() {"
        if marker not in java:
            raise ValueError("Alpha 30 toolbar alignment method is missing")
        java = java.replace(marker, field_new + "\n\n" + marker, 1)

    # Remove the old reparenting helper. The new implementation never reparents
    # views and never changes their LayoutParams.
    child_params_sig = "    private android.widget.LinearLayout.LayoutParams moonToolbarChildParams("
    if child_params_sig in java:
        start, end = method_bounds(java, child_params_sig)
        java = java[:start] + java[end:]

    right_align = r'''    /**
     * Move the already-existing Website + Catalog + Console views as a group
     * by translating them to the measured right edge of top_layout.
     *
     * This deliberately does not reparent views or edit ConstraintLayout
     * anchors: those approaches left the buttons at their old left positions
     * on real devices. All three views stay in their original ViewGroup, keep
     * their XML sizing, listeners, accessibility and hit targets, and only
     * receive one shared horizontal translation.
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
            toolbar.addOnLayoutChangeListener((view, left, top, right, bottom,
                    oldLeft, oldTop, oldRight, oldBottom) -> {
                if (binding != null) {
                    binding.topLayout.post(this::applyMoonToolbarRightAlignment);
                }
            });
            moonToolbarLayoutListenerInstalled = true;
        }

        // All navigation buttons are direct children of top_layout in the
        // actual launcher XML. Abort with a useful log rather than silently
        // positioning an incomplete group.
        if (website.getParent() != toolbar ||
                catalogs.getParent() != toolbar ||
                console.getParent() != toolbar ||
                settings.getParent() != toolbar) {
            android.util.Log.e("MoonToolbar",
                    "Toolbar hierarchy mismatch: website=" + website.getParent() +
                    ", catalogs=" + catalogs.getParent() +
                    ", console=" + console.getParent() +
                    ", settings=" + settings.getParent());
            return;
        }

        if (toolbar.getWidth() <= 0 ||
                website.getWidth() <= 0 ||
                catalogs.getWidth() <= 0) {
            toolbar.post(this::applyMoonToolbarRightAlignment);
            return;
        }

        final android.view.View rightAnchor =
                download.getVisibility() == android.view.View.VISIBLE && download.getWidth() > 0
                        ? download : settings;
        final float targetRight = rightAnchor.getX() -
                (8.0f * getResources().getDisplayMetrics().density);

        android.view.View[] navigation = new android.view.View[] {
                website, catalogs, console
        };
        float currentRight = Float.NEGATIVE_INFINITY;
        for (android.view.View item : navigation) {
            if (item.getVisibility() != android.view.View.VISIBLE || item.getWidth() <= 0) {
                continue;
            }
            currentRight = Math.max(currentRight, item.getX() + item.getWidth());
        }

        if (currentRight == Float.NEGATIVE_INFINITY) {
            android.util.Log.e("MoonToolbar", "No visible navigation controls to align");
            return;
        }

        final float delta = targetRight - currentRight;
        for (android.view.View item : navigation) {
            if (item.getVisibility() == android.view.View.VISIBLE) {
                item.setTranslationX(item.getTranslationX() + delta);
            }
        }

        float finalRight = Float.NEGATIVE_INFINITY;
        float finalLeft = Float.POSITIVE_INFINITY;
        for (android.view.View item : navigation) {
            if (item.getVisibility() != android.view.View.VISIBLE || item.getWidth() <= 0) {
                continue;
            }
            finalLeft = Math.min(finalLeft, item.getX());
            finalRight = Math.max(finalRight, item.getX() + item.getWidth());
        }

        android.util.Log.i("MoonToolbar",
                "Right aligned Website/Catalog/Console: left=" + finalLeft +
                ", right=" + finalRight + ", targetRight=" + targetRight +
                ", delta=" + delta + ", toolbarWidth=" + toolbar.getWidth());
    }
'''
    java = replace_method(
        java,
        "    private void applyMoonToolbarRightAlignment() {",
        right_align.rstrip(),
    )

    # Re-align after responsive button widths are updated. Post on the parent,
    # not an individual button, so layout has completed before measuring.
    java = java.replace(
        "binding.moonWebsiteButton.post(this::applyMoonToolbarRightAlignment);",
        "binding.topLayout.post(this::applyMoonToolbarRightAlignment);"
    )

    # Re-align when the role API makes Console visible/hidden or changes its size.
    console_sig = "    private void updateMoonConsoleButton() {"
    c_start, c_end = method_bounds(java, console_sig)
    console_method = java[c_start:c_end]
    console_call = "        binding.topLayout.post(this::applyMoonToolbarRightAlignment);"
    if console_call not in console_method:
        console_method = console_method[:-1] + "\n" + console_call + "\n    }"
        java = java[:c_start] + console_method + java[c_end:]

    JAVA.write_text(java, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1083"),
        ("launcher_version_name", "0.6.11-alpha"),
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
        "final androidx.constraintlayout.widget.ConstraintLayout toolbar = binding.topLayout;",
        "website.getParent() != toolbar",
        "catalogs.getParent() != toolbar",
        "console.getParent() != toolbar",
        "final float targetRight = rightAnchor.getX()",
        "item.setTranslationX(item.getTranslationX() + delta)",
        'Log.i("MoonToolbar"',
    )
    for token in required:
        if token not in method:
            raise AssertionError(f"Measured toolbar alignment missing: {token}")
    forbidden = (
        "toolbar.removeView(",
        "toolbar.addView(",
        "createHorizontalChain(",
        "setLayoutParams(",
    )
    if any(token in method for token in forbidden):
        raise AssertionError("Toolbar alignment still mutates parent/layout constraints")
    if "private boolean moonToolbarLayoutListenerInstalled" not in check:
        raise AssertionError("Toolbar layout listener flag is missing")
    if "binding.topLayout.post(this::applyMoonToolbarRightAlignment);" not in check:
        raise AssertionError("Toolbar alignment is not scheduled after responsive sizing")
    if "launcher_version_code=1083" not in properties:
        raise AssertionError("Incorrect Alpha 31 version code")
    if "launcher_version_name=0.6.11-alpha" not in properties:
        raise AssertionError("Incorrect Alpha 31 version name")

    print("Alpha 31: measured translation places Website, catalogs and Console at the right edge.")
    print("Original view parents, layout params, clicks, transparent bars and lower play area remain unchanged.")
    print("Moon Launcher 0.6.11-alpha (build 1083) configured.")


if __name__ == "__main__":
    main()
