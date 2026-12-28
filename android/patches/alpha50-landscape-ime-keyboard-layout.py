#!/usr/bin/env python3
"""Alpha 50: keep the Minecraft view, controls and chat preview usable with Android IME."""
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
MAIN = MODULE / "src/main/java/net/kdt/pojavlaunch/MainActivity.java"
MANIFEST = MODULE / "src/main/AndroidManifest.xml"
GAME_LAYOUT = MODULE / "src/main/res/layout/activity_game.xml"
SETTINGS = MODULE / "src/main/java/com/movtery/zalithlauncher/setting/AllSettings.kt"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 50 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, value: str) -> None:
    path.write_text(value, encoding="utf-8")


def replace_once(source: str, old: str, new: str, label: str) -> str:
    if new in source:
        return source
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"Alpha 50: expected one {label} anchor, found {count}.")
    return source.replace(old, new, 1)


def replace_method(source: str, signature: str, replacement: str, label: str) -> str:
    if source.count(signature) != 1:
        raise SystemExit(f"Alpha 50: expected exactly one {label} method.")
    start = source.index(signature)
    brace = source.index("{", start)
    depth = 0
    end = -1
    for index in range(brace, len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                end = index + 1
                break
    if end < 0:
        raise SystemExit(f"Alpha 50: unterminated {label} method.")
    return source[:start] + replacement + source[end:]


def method_body(source: str, signature: str) -> str:
    start = source.index(signature)
    brace = source.index("{", start)
    depth = 0
    for index in range(brace, len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                return source[start:index + 1]
    raise SystemExit(f"Alpha 50: cannot read body for {signature}.")


def replace_layout_block(source: str, start_marker: str, replacement: str, label: str) -> str:
    if replacement.strip() in source:
        return source
    start = source.find(start_marker)
    if start < 0:
        raise SystemExit(f"Alpha 50: cannot find {label} layout.")
    end = source.find("</LinearLayout>", start)
    if end < 0:
        raise SystemExit(f"Alpha 50: unterminated {label} layout.")
    end += len("</LinearLayout>")
    return source[:start] + replacement + source[end:]


def main() -> None:
    manifest = read(MANIFEST)
    activity_anchor = '''        <activity
            android:name="net.kdt.pojavlaunch.MainActivity"
            android:configChanges="keyboardHidden|orientation|screenSize|smallestScreenSize|screenLayout|keyboard|navigation"
            android:launchMode="singleTop"
            android:process=":game"
            android:screenOrientation="sensorLandscape" />'''
    activity_replacement = '''        <activity
            android:name="net.kdt.pojavlaunch.MainActivity"
            android:configChanges="keyboardHidden|orientation|screenSize|smallestScreenSize|screenLayout|keyboard|navigation"
            android:launchMode="singleTop"
            android:process=":game"
            android:screenOrientation="sensorLandscape"
            android:windowSoftInputMode="adjustResize" />'''
    manifest = replace_once(manifest, activity_anchor, activity_replacement,
                            "MainActivity adjustResize manifest")
    write(MANIFEST, manifest)

    main = read(MAIN)
    main = replace_once(
        main,
        "    boolean isKeyboardVisible = false;\n",
        "    boolean isKeyboardVisible = false;\n"
        "    private int mKeyboardReferenceHeight = 0;\n",
        "keyboard reference height field"
    )

    on_global_layout = r'''    public void onGlobalLayout() {
        Rect rect = new Rect();
        View decorView = getWindow().getDecorView();
        decorView.getWindowVisibleDisplayFrame(rect);

        // Keep a full-height reference because adjustResize changes the Activity
        // root height while the IME is open. The visible frame alone is not enough
        // on fullscreen/immersive devices.
        int rootHeight = decorView.getRootView().getHeight();
        int displayHeight = getResources().getDisplayMetrics().heightPixels;
        int fullHeight = Math.max(mKeyboardReferenceHeight, Math.max(rootHeight, displayHeight));
        int keyboardHeight = Math.max(0, fullHeight - rect.bottom);
        int keyboardThreshold = Math.max(
                (int) (getResources().getDisplayMetrics().density * 112f),
                fullHeight / 6
        );
        boolean keyboardNowVisible = keyboardHeight > keyboardThreshold;

        if (keyboardNowVisible && !isKeyboardVisible) {
            isKeyboardVisible = true;
            prepareWindowForSoftKeyboard();
            binding.mainTouchCharInput.addTextChangedListener(mInputWatcher);
            setInputPreview(true);
        } else if (!keyboardNowVisible && isKeyboardVisible) {
            isKeyboardVisible = false;
            binding.mainTouchCharInput.removeTextChangedListener(mInputWatcher);
            setInputPreview(false);
            restoreImmersiveWindow();
        }

        if (!isKeyboardVisible) {
            mKeyboardReferenceHeight = Math.max(rootHeight, rect.bottom);
        }
    }

    /** Let Android resize the game viewport while the system keyboard is visible. */
    private void prepareWindowForSoftKeyboard() {
        getWindow().setSoftInputMode(
                android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE
        );

        View decorView = getWindow().getDecorView();
        // Tools.setFullscreen() normally re-hides system bars immediately. Suspend
        // that listener while the IME is open so Android can lay out the keyboard.
        decorView.setOnSystemUiVisibilityChangeListener(null);

        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
            decorView.setSystemUiVisibility(
                    View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                            | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
            );
            android.view.WindowInsetsController controller = getWindow().getInsetsController();
            if (controller != null) {
                controller.setSystemBarsBehavior(
                        android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                );
                controller.hide(android.view.WindowInsets.Type.statusBars());
            }
        } else {
            // Older Android versions need the legacy fullscreen flag removed for
            // adjustResize to take effect; the IME controls the bottom navigation area.
            decorView.setSystemUiVisibility(View.SYSTEM_UI_FLAG_LAYOUT_STABLE);
        }
    }

    /** Restore the launcher's immersive game view after the keyboard closes. */
    private void restoreImmersiveWindow() {
        Tools.setFullscreen(this);
    }'''
    # MainActivity already declares @Override before this method; preserve it once.
    method_index = main.index("    public void onGlobalLayout()")
    method_prefix = main[:method_index].splitlines()
    if not method_prefix or method_prefix[-1].strip() != "@Override":
        raise SystemExit("Alpha 50: expected the existing @Override before onGlobalLayout().")
    if len(method_prefix) > 1 and method_prefix[-2].strip() == "@Override":
        raise SystemExit("Alpha 50: duplicate @Override already exists before onGlobalLayout().")
    main = replace_method(main, "    public void onGlobalLayout()", on_global_layout,
                          "MainActivity.onGlobalLayout()")
    updated_index = main.index("    public void onGlobalLayout()")
    updated_prefix = main[:updated_index].splitlines()
    if not updated_prefix or updated_prefix[-1].strip() != "@Override":
        raise SystemExit("Alpha 50 verification failed: onGlobalLayout() must have one @Override.")
    if len(updated_prefix) > 1 and updated_prefix[-2].strip() == "@Override":
        raise SystemExit("Alpha 50 verification failed: duplicate @Override remains.")
    write(MAIN, main)

    game_layout = read(GAME_LAYOUT)
    preview_replacement = '''        <LinearLayout
            android:id="@+id/input_preview_layout"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_gravity="bottom"
            android:layout_marginHorizontal="@dimen/_4sdp"
            android:layout_marginBottom="@dimen/_4sdp"
            android:background="@drawable/background_card"
            android:gravity="center_vertical"
            android:orientation="horizontal"
            android:paddingHorizontal="@dimen/_10sdp"
            android:paddingVertical="@dimen/_4sdp"
            android:visibility="gone">

            <TextView
                android:id="@+id/input_preview"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:gravity="center_vertical"
                android:minHeight="@dimen/_30sdp"
                android:singleLine="true"
                android:ellipsize="start"
                android:textColor="@android:color/white"
                android:textSize="@dimen/_14ssp" />

        </LinearLayout>'''
    game_layout = replace_layout_block(
        game_layout,
        '        <LinearLayout\n            android:id="@+id/input_preview_layout"',
        preview_replacement,
        "input preview"
    )
    write(GAME_LAYOUT, game_layout)

    settings = read(SETTINGS)
    settings = replace_once(
        settings,
        'val gameMenuLocation = StringSettingUnit("gameMenuLocation", "center")',
        'val gameMenuLocation = StringSettingUnit("gameMenuLocation", "top_or_center")',
        "top-center game menu default"
    )
    write(SETTINGS, settings)

    # Verify the exact behavior and the screenshot's three-part layout.
    manifest = read(MANIFEST)
    main = read(MAIN)
    game_layout = read(GAME_LAYOUT)
    settings = read(SETTINGS)
    callback = method_body(main, "public void onGlobalLayout()")
    prepare = method_body(main, "private void prepareWindowForSoftKeyboard()")
    restore = method_body(main, "private void restoreImmersiveWindow()")

    checks = [
        ('android:name="net.kdt.pojavlaunch.MainActivity"' in manifest and
         'android:windowSoftInputMode="adjustResize"' in manifest,
         "MainActivity must use adjustResize"),
        ("mKeyboardReferenceHeight" in callback and "keyboardThreshold" in callback,
         "IME visibility must use a stable height reference"),
        ("prepareWindowForSoftKeyboard();" in callback and "setInputPreview(true);" in callback,
         "keyboard-open transition must prepare the IME window and preview"),
        ("restoreImmersiveWindow();" in callback and "setInputPreview(false);" in callback,
         "keyboard-close transition must restore immersive mode"),
        ("setOnSystemUiVisibilityChangeListener(null)" in prepare and
         "SOFT_INPUT_ADJUST_RESIZE" in prepare,
         "fullscreen listener must be suspended while the IME is active"),
        ("Tools.setFullscreen(this);" in restore,
         "immersive mode must be restored after the IME closes"),
        ('android:layout_width="match_parent"' in game_layout and
         'android:layout_gravity="bottom"' in game_layout and
         'android:id="@+id/input_preview"' in game_layout,
         "chat preview must span the game viewport directly above the IME"),
        ('StringSettingUnit("gameMenuLocation", "top_or_center")' in settings,
         "floating settings button must default to the top center"),
    ]
    for valid, message in checks:
        if not valid:
            raise SystemExit(f"Alpha 50 verification failed: {message}.")

    print("Alpha 50: the Android IME resizes the Minecraft viewport instead of covering the in-game controls.")
    print("Alpha 50: the live input preview is shown as a full-width bottom input strip above the keyboard.")
    print("Alpha 50: fullscreen mode is restored when the IME closes; the floating menu defaults to top-center.")


if __name__ == "__main__":
    main()
