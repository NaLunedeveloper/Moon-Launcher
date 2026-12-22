#!/usr/bin/env python3
"""Alpha 30: move the existing Moon toolbar buttons into a right-anchored row."""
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


def main() -> None:
    if not JAVA.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("LauncherActivity.java or gradle.properties is missing")

    java = JAVA.read_text(encoding="utf-8")

    helper = r'''
    /** A single real horizontal row for all Moon toolbar actions. */
    private android.widget.LinearLayout moonNavigationCluster;

    private android.widget.LinearLayout.LayoutParams moonToolbarChildParams(
            android.view.View child) {
        android.view.ViewGroup.LayoutParams old = child.getLayoutParams();
        int width = old == null
                ? android.view.ViewGroup.LayoutParams.WRAP_CONTENT : old.width;
        int height = old == null
                ? android.view.ViewGroup.LayoutParams.WRAP_CONTENT : old.height;
        android.widget.LinearLayout.LayoutParams params =
                new android.widget.LinearLayout.LayoutParams(width, height);
        if (old instanceof android.view.ViewGroup.MarginLayoutParams) {
            android.view.ViewGroup.MarginLayoutParams margins =
                    (android.view.ViewGroup.MarginLayoutParams) old;
            params.setMargins(margins.leftMargin, margins.topMargin,
                    margins.rightMargin, margins.bottomMargin);
            if (android.os.Build.VERSION.SDK_INT >= 17) {
                params.setMarginStart(margins.getMarginStart());
                params.setMarginEnd(margins.getMarginEnd());
            }
        }
        return params;
    }

    /**
     * Website, Mod Catalog and Moon Catalog are moved into one horizontal
     * LinearLayout anchored to the RIGHT edge of the top bar, immediately
     * before Settings (or the visible Download action). This is not a chain
     * of individually unconstrained buttons: the group itself owns the
     * right-side position, and all three original views keep their IDs,
     * click listeners and responsive sizing behaviour.
     */
    private void applyMoonToolbarRightAlignment() {
        if (binding == null) return;

        final android.view.View website = binding.moonWebsiteButton;
        final android.view.View catalog = binding.moonTopCatalogGroup;
        final android.view.View console = binding.moonConsoleButton;
        final android.view.View settings = binding.settingButton;

        if (moonNavigationCluster != null &&
                website.getParent() == moonNavigationCluster &&
                catalog.getParent() == moonNavigationCluster &&
                console.getParent() == moonNavigationCluster) {
            // Re-assert the right anchor after any responsive toolbar update.
            android.view.View rightAnchor =
                    binding.downloadButton.getVisibility() == android.view.View.VISIBLE
                            ? binding.downloadButton : settings;
            androidx.constraintlayout.widget.ConstraintLayout toolbar =
                    (androidx.constraintlayout.widget.ConstraintLayout)
                            moonNavigationCluster.getParent();
            androidx.constraintlayout.widget.ConstraintLayout.LayoutParams rowParams =
                    (androidx.constraintlayout.widget.ConstraintLayout.LayoutParams)
                            moonNavigationCluster.getLayoutParams();
            rowParams.startToStart =
                    androidx.constraintlayout.widget.ConstraintLayout.LayoutParams.PARENT_ID;
            rowParams.endToStart = rightAnchor.getId();
            rowParams.topToTop =
                    androidx.constraintlayout.widget.ConstraintLayout.LayoutParams.PARENT_ID;
            rowParams.bottomToBottom =
                    androidx.constraintlayout.widget.ConstraintLayout.LayoutParams.PARENT_ID;
            rowParams.horizontalBias = 1.0f;
            rowParams.setMarginEnd((int) (6.0f * getResources()
                    .getDisplayMetrics().density + 0.5f));
            moonNavigationCluster.setLayoutParams(rowParams);
            toolbar.requestLayout();
            return;
        }

        if (!(website.getParent() instanceof androidx.constraintlayout.widget.ConstraintLayout))
            return;

        androidx.constraintlayout.widget.ConstraintLayout toolbar =
                (androidx.constraintlayout.widget.ConstraintLayout) website.getParent();

        // The three controls must start as direct siblings in the real top bar.
        if (catalog.getParent() != toolbar || console.getParent() != toolbar ||
                settings.getParent() != toolbar) {
            android.util.Log.e("MoonToolbar",
                    "Expected Website, catalog, Console and Settings to share top_layout");
            return;
        }

        android.widget.LinearLayout row = new android.widget.LinearLayout(this);
        row.setOrientation(android.widget.LinearLayout.HORIZONTAL);
        row.setGravity(android.view.Gravity.CENTER_VERTICAL);
        row.setClipChildren(false);
        row.setClipToPadding(false);
        row.setId(android.view.View.generateViewId());

        androidx.constraintlayout.widget.ConstraintLayout.LayoutParams rowParams =
                new androidx.constraintlayout.widget.ConstraintLayout.LayoutParams(
                        android.view.ViewGroup.LayoutParams.WRAP_CONTENT,
                        android.view.ViewGroup.LayoutParams.MATCH_PARENT);
        android.view.View rightAnchor =
                binding.downloadButton.getVisibility() == android.view.View.VISIBLE
                        ? binding.downloadButton : settings;
        rowParams.startToStart =
                androidx.constraintlayout.widget.ConstraintLayout.LayoutParams.PARENT_ID;
        rowParams.endToStart = rightAnchor.getId();
        rowParams.topToTop =
                androidx.constraintlayout.widget.ConstraintLayout.LayoutParams.PARENT_ID;
        rowParams.bottomToBottom =
                androidx.constraintlayout.widget.ConstraintLayout.LayoutParams.PARENT_ID;
        rowParams.horizontalBias = 1.0f;
        rowParams.setMarginEnd((int) (6.0f * getResources()
                .getDisplayMetrics().density + 0.5f));

        // Save child sizing/margins before changing their parent LayoutParams.
        android.widget.LinearLayout.LayoutParams websiteParams =
                moonToolbarChildParams(website);
        android.widget.LinearLayout.LayoutParams catalogParams =
                moonToolbarChildParams(catalog);
        android.widget.LinearLayout.LayoutParams consoleParams =
                moonToolbarChildParams(console);

        // Add the right-anchored row, then move the same live Views into it.
        toolbar.addView(row, rowParams);
        toolbar.removeView(website);
        toolbar.removeView(catalog);
        toolbar.removeView(console);
        row.addView(website, websiteParams);
        row.addView(catalog, catalogParams);
        row.addView(console, consoleParams);

        moonNavigationCluster = row;
        row.bringToFront();
        settings.bringToFront();
        if (binding.downloadButton.getVisibility() == android.view.View.VISIBLE)
            binding.downloadButton.bringToFront();
        toolbar.requestLayout();
    }

'''
    if "private void applyMoonToolbarRightAlignment()" not in java:
        marker = "    private void processViews() {"
        if java.count(marker) != 1:
            raise ValueError("Cannot locate LauncherActivity.processViews()")
        java = java.replace(marker, helper + marker, 1)

    updater_signature = "    private void updateMoonTopCatalogButtons() {"
    updater_start, updater_end = method_bounds(java, updater_signature)
    updater = java[updater_start:updater_end]
    call = "        binding.moonWebsiteButton.post(this::applyMoonToolbarRightAlignment);"
    if call not in updater:
        updater = updater[:-1] + "\n" + call + "\n    }"
        java = java[:updater_start] + updater + java[updater_end:]

    # Also reapply from onResume, after the Activity window has attached views.
    resume_signature = "    protected void onResume() {"
    resume_start, resume_end = method_bounds(java, resume_signature)
    resume = java[resume_start:resume_end]
    resume_call = "        updateMoonTopCatalogButtons();"
    if resume_call not in resume:
        resume = resume[:-1] + "\n" + resume_call + "\n    }"
        java = java[:resume_start] + resume + java[resume_end:]

    JAVA.write_text(java, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1082"),
        ("launcher_version_name", "0.6.10-alpha"),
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
    method_start, method_end = method_bounds(
        check, "    private void applyMoonToolbarRightAlignment() {"
    )
    method = check[method_start:method_end]
    required = (
        "new android.widget.LinearLayout(this)",
        "rowParams.endToStart = rightAnchor.getId()",
        "rowParams.horizontalBias = 1.0f",
        "toolbar.removeView(website)",
        "toolbar.removeView(catalog)",
        "row.addView(website, websiteParams)",
        "row.addView(catalog, catalogParams)",
        "row.addView(console, consoleParams)",
        "moonNavigationCluster = row",
    )
    for token in required:
        if token not in method:
            raise AssertionError(f"Right-side toolbar row is missing: {token}")
    updater_start, updater_end = method_bounds(check, updater_signature)
    if "post(this::applyMoonToolbarRightAlignment)" not in check[updater_start:updater_end]:
        raise AssertionError("Responsive updater does not apply the right-side toolbar row")
    resume_start, resume_end = method_bounds(check, resume_signature)
    if "updateMoonTopCatalogButtons()" not in check[resume_start:resume_end]:
        raise AssertionError("onResume does not refresh the right-side toolbar row")

    print("Alpha 30: Website, Mod Catalog and Moon Catalog moved into a real right-anchored row.")
    print("The existing top background, lower play panel, character and statistics are unchanged.")
    print("Moon Launcher 0.6.10-alpha (build 1082) configured.")


if __name__ == "__main__":
    main()
