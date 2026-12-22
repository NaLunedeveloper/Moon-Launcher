#!/usr/bin/env python3
"""Alpha 32: keep the toolbar transparent at runtime and start the Rust UI core."""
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


def main() -> None:
    if not JAVA.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("LauncherActivity.java or gradle.properties is missing")

    java = JAVA.read_text(encoding="utf-8")
    class_marker = "public class LauncherActivity extends BaseActivity {"
    native_bridge = r'''
    // Rust owns the toolbar layout calculation; Android Views remain the platform adapter.
    static {
        try {
            System.loadLibrary("moon_ui");
        } catch (UnsatisfiedLinkError error) {
            android.util.Log.w("MoonRustUI",
                    "Rust UI core unavailable; using the safe Java layout fallback.", error);
        }
    }

    private static native float moonRustToolbarOffset(float targetRight, float currentRight);

'''
    if "private static native float moonRustToolbarOffset(" not in java:
        if java.count(class_marker) != 1:
            raise ValueError("Cannot locate LauncherActivity class declaration")
        java = java.replace(class_marker, class_marker + "\n" + native_bridge, 1)

    align_sig = "    private void applyMoonToolbarRightAlignment() {"
    a_start, a_end = method_bounds(java, align_sig)
    align_method = java[a_start:a_end]
    old_delta = "        final float delta = targetRight - currentRight;"
    new_delta = r'''        final float delta;
        try {
            delta = moonRustToolbarOffset(targetRight, currentRight);
        } catch (UnsatisfiedLinkError error) {
            android.util.Log.w("MoonRustUI",
                    "Using Java toolbar offset fallback.", error);
            delta = targetRight - currentRight;
        }'''
    if old_delta in align_method:
        align_method = align_method.replace(old_delta, new_delta, 1)
    elif "moonRustToolbarOffset(targetRight, currentRight)" not in align_method:
        raise ValueError("Cannot find toolbar offset calculation from Alpha 31")
    java = java[:a_start] + align_method + java[a_end:]

    # Re-run alignment after the initial Activity view hierarchy is inflated.
    process_sig = "    private void processViews() {"
    p_start, p_end = method_bounds(java, process_sig)
    process_method = java[p_start:p_end]
    process_call = "        binding.topLayout.post(this::applyMoonToolbarRightAlignment);"
    if process_call not in process_method:
        process_method = process_method[:-1] + "\n" + process_call + "\n    }"
        java = java[:p_start] + process_method + java[p_end:]

    # refreshBackground() calls this method again when a wallpaper is loaded.
    # Never restore an opaque palette/theme color behind the top navigation.
    refresh_sig = "    private void refreshTopBarColor(boolean loadFromBackground) {"
    refresh = r'''    private void refreshTopBarColor(boolean loadFromBackground) {
        int textColor = ContextCompat.getColor(this, R.color.menu_bar_text);
        if (loadFromBackground) {
            Bitmap bitmap = ImageUtils.getBitmapFromImageView(binding.backgroundView);
            if (bitmap != null) {
                Palette palette = Palette.from(bitmap).generate();
                boolean isDarkMode = ZHTools.isDarkMode(this);
                textColor = isDarkMode
                        ? palette.getLightMutedColor(0xFFFFFFFF)
                        : palette.getDarkMutedColor(0xFFFFFFFF);
            }
        }

        // The wallpaper must remain visible through the complete toolbar.
        binding.topLayout.setBackgroundColor(android.graphics.Color.TRANSPARENT);
        binding.appTitleText.setTextColor(textColor);
        ColorStateList colorStateList = ColorStateList.valueOf(textColor);
        binding.downloadButton.setImageTintList(colorStateList);
        binding.settingButton.setImageTintList(colorStateList);
    }'''
    java = replace_method(java, refresh_sig, refresh)

    JAVA.write_text(java, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1084"),
        ("launcher_version_name", "0.6.12-alpha"),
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
    if "System.loadLibrary(\"moon_ui\")" not in check:
        raise AssertionError("Rust UI native library is not loaded")
    if "moonRustToolbarOffset(targetRight, currentRight)" not in check:
        raise AssertionError("Toolbar positioning is not routed through Rust")
    if "binding.topLayout.setBackgroundColor(android.graphics.Color.TRANSPARENT);" not in check:
        raise AssertionError("Runtime toolbar transparency is missing")
    if "binding.topLayout.post(this::applyMoonToolbarRightAlignment);" not in check:
        raise AssertionError("Initial measured toolbar alignment is not scheduled")
    if "binding.topLayout.setBackgroundColor(backgroundMenuTop)" in check:
        raise AssertionError("Opaque toolbar background assignment remains")
    if "launcher_version_code=1084" not in properties:
        raise AssertionError("Incorrect Alpha 32 version code")
    if "launcher_version_name=0.6.12-alpha" not in properties:
        raise AssertionError("Incorrect Alpha 32 version name")

    print("Alpha 32: toolbar background remains transparent after wallpaper callbacks.")
    print("Toolbar offset calculation is provided by the packaged Rust native module.")
    print("Moon Launcher 0.6.12-alpha (build 1084) configured.")


if __name__ == "__main__":
    main()
