#!/usr/bin/env python3
"""Alpha 30: position Moon navigation at the right edge at runtime."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/net/kdt/pojavlaunch/LauncherActivity.java"
PROPERTIES = MODULE / "gradle.properties"


def find_method_bounds(source: str, signature: str) -> tuple[int, int]:
    start = source.find(signature)
    if start < 0:
        raise ValueError(f"Missing Java method: {signature}")
    opening = source.find("{", start)
    if opening < 0:
        raise ValueError(f"Missing opening brace for: {signature}")

    depth = 0
    in_string = False
    in_char = False
    escaped = False
    in_line_comment = False
    in_block_comment = False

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


def main() -> None:
    if not JAVA.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("LauncherActivity.java or gradle.properties is missing")

    java = JAVA.read_text(encoding="utf-8")

    helper = r'''
    /**
     * Keep all Moon navigation actions packed against the right side of the
     * top toolbar, immediately before the Settings gear. This is reapplied
     * after responsive width/visibility changes so XML defaults cannot pull
     * the controls back to the left on rotation or onResume.
     */
    private void applyMoonToolbarRightAlignment() {
        if (binding == null) return;
        android.view.View website = binding.moonWebsiteButton;
        if (!(website.getParent() instanceof androidx.constraintlayout.widget.ConstraintLayout)) return;

        androidx.constraintlayout.widget.ConstraintLayout toolbar =
                (androidx.constraintlayout.widget.ConstraintLayout) website.getParent();
        androidx.constraintlayout.widget.ConstraintSet constraints =
                new androidx.constraintlayout.widget.ConstraintSet();
        constraints.clone(toolbar);

        int[] navigationIds = new int[] {
                R.id.moon_website_button,
                R.id.moon_top_catalog_group,
                R.id.moon_console_button
        };

        // Remove stale XML links, then create one packed chain spanning from
        // the toolbar's left edge to the Settings gear's left edge.
        for (int id : navigationIds) {
            constraints.clear(id, androidx.constraintlayout.widget.ConstraintSet.START);
            constraints.clear(id, androidx.constraintlayout.widget.ConstraintSet.END);
        }

        constraints.createHorizontalChain(
                androidx.constraintlayout.widget.ConstraintSet.PARENT_ID,
                androidx.constraintlayout.widget.ConstraintSet.START,
                R.id.setting_button,
                androidx.constraintlayout.widget.ConstraintSet.START,
                navigationIds,
                null,
                androidx.constraintlayout.widget.ConstraintSet.CHAIN_PACKED
        );

        // Bias 1.0 pins the packed chain to the right, not to the center/left.
        constraints.setHorizontalBias(R.id.moon_website_button, 1.0f);

        int gap = (int) (6.0f * getResources().getDisplayMetrics().density + 0.5f);
        constraints.setMargin(R.id.moon_website_button,
                androidx.constraintlayout.widget.ConstraintSet.END, gap);
        constraints.setMargin(R.id.moon_top_catalog_group,
                androidx.constraintlayout.widget.ConstraintSet.END, gap);
        constraints.setMargin(R.id.moon_console_button,
                androidx.constraintlayout.widget.ConstraintSet.END, gap);

        constraints.applyTo(toolbar);
    }

'''
    if "private void applyMoonToolbarRightAlignment()" not in java:
        process_views = "    private void processViews() {"
        if java.count(process_views) != 1:
            raise ValueError("Cannot locate LauncherActivity.processViews()")
        java = java.replace(process_views, helper + process_views, 1)

    signature = "    private void updateMoonTopCatalogButtons() {"
    method_start, method_end = find_method_bounds(java, signature)
    method = java[method_start:method_end]

    call = "        binding.moonWebsiteButton.post(this::applyMoonToolbarRightAlignment);"
    if call not in method:
        # Alpha 24 adds Console visibility/width adjustment at the end of the
        # responsive toolbar updater. Reapply positioning after that adjustment.
        console_call = "        updateMoonConsoleButton();"
        if console_call in method:
            method = method.replace(
                console_call,
                console_call + "\n" + call,
                1,
            )
        else:
            method = method[:-1] + "\n" + call + "\n    }"
        java = java[:method_start] + method + java[method_end:]

    JAVA.write_text(java, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1081"),
        ("launcher_version_name", "0.6.9-alpha"),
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
    start, end = find_method_bounds(check, "    private void applyMoonToolbarRightAlignment() {")
    method_text = check[start:end]
    required = (
        "createHorizontalChain(",
        "ConstraintSet.CHAIN_PACKED",
        "setHorizontalBias(R.id.moon_website_button, 1.0f)",
        "R.id.moon_console_button",
        "R.id.setting_button",
    )
    for token in required:
        if token not in method_text:
            raise AssertionError(f"Right-toolbar positioning is missing: {token}")
    updater_start, updater_end = find_method_bounds(check, signature)
    if "post(this::applyMoonToolbarRightAlignment)" not in check[updater_start:updater_end]:
        raise AssertionError("Responsive toolbar updater does not reapply right alignment")

    print("Alpha 30: Website, Mod Catalog and Moon Catalog are packed at the right edge before Settings.")
    print("No changes were made to the already-transparent top rail or lower play controls.")
    print("Moon Launcher 0.6.9-alpha (build 1081) configured.")


if __name__ == "__main__":
    main()
