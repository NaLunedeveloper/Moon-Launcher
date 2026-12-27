#!/usr/bin/env python3
"""Alpha 49: prevent crashes when reloading or exiting a control layout."""
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
CONTROL_LAYOUT = MODULE / "src/main/java/net/kdt/pojavlaunch/customcontrols/ControlLayout.java"
CONTROL_BUTTON = MODULE / "src/main/java/net/kdt/pojavlaunch/customcontrols/buttons/ControlButton.java"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 49 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, value: str) -> None:
    path.write_text(value, encoding="utf-8")


def replace_once(source: str, old: str, new: str, label: str) -> str:
    if new in source:
        return source
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"Alpha 49: expected one {label} anchor, found {count}.")
    return source.replace(old, new, 1)


def replace_method(source: str, signature: str, replacement: str, label: str) -> str:
    if source.count(signature) != 1:
        raise SystemExit(f"Alpha 49: expected exactly one {label} method.")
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
        raise SystemExit(f"Alpha 49: unterminated {label} method.")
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
    raise SystemExit(f"Alpha 49: cannot read body for {signature}.")


def main() -> None:
    layout = read(CONTROL_LAYOUT)

    # loadLayout(null) removes all controls and returns early. The old code only
    # invalidated mButtons after adding a non-null layout, leaving detached Views
    # cached. A following reload then called cancelActivePointers() on those
    # detached controls, whose View parent was null.
    layout = replace_once(
        layout,
        "\t\tremoveAllButtons();\n\t\tif(mLayout != null) {",
        "\t\tremoveAllButtons();\n"
        "\t\t// Invalidate cached children before the null-layout early return.\n"
        "\t\tmButtons = null;\n"
        "\t\tif(mLayout != null) {",
        "ControlLayout child-cache invalidation"
    )
    write(CONTROL_LAYOUT, layout)

    button = read(CONTROL_BUTTON)
    if "private final ControlLayout mControlLayout;" not in button or "mControlLayout = layout;" not in button:
        raise SystemExit("Alpha 49: ControlButton's owning ControlLayout reference was not found.")

    cancel_replacement = '''    public void cancelActivePointers() {
        // Keep the constructor-captured owner: getParent() may already be null
        // when an old control is being cleaned up during a layout replacement.
        ControlLayout layout = mControlLayout;
        if (layout != null) {
            for (int i = 0; i < mActivePointers.size(); i++) {
                layout.releaseSwipePointer(mActivePointers.keyAt(i));
            }
            layout.releaseSwipeTargetsFor(this);
        }
        mActivePointers.clear();
        mOutOfBoundsPointers.clear();
        mSwipePointers.clear();
        if (mProperties.isToggle && mIsToggled) {
            mIsToggled = false;
            invalidate();
            sendKeyPresses(false);
        }
        if (mInputPressed) {
            mInputPressed = false;
            sendKeyPresses(false);
        }
    }'''
    button = replace_method(
        button,
        "    public void cancelActivePointers()",
        cancel_replacement,
        "ControlButton.cancelActivePointers()"
    )
    write(CONTROL_BUTTON, button)

    layout = read(CONTROL_LAYOUT)
    button = read(CONTROL_BUTTON)
    load_body = method_body(layout, "public void loadLayout(CustomControls controlLayout)")
    cancel_body = method_body(button, "public void cancelActivePointers()")

    if "removeAllButtons();\n\t\t// Invalidate cached children before the null-layout early return.\n\t\tmButtons = null;" not in load_body:
        raise SystemExit("Alpha 49 verification failed: mButtons must be invalidated immediately after removeAllButtons().")
    if "ControlLayout layout = mControlLayout;" not in cancel_body:
        raise SystemExit("Alpha 49 verification failed: cancelActivePointers() must use its owning layout reference.")
    if "getControlLayoutParent()" in cancel_body:
        raise SystemExit("Alpha 49 verification failed: cancelActivePointers() still depends on the View parent.")
    if "layout.releaseSwipeTargetsFor(this);" not in cancel_body:
        raise SystemExit("Alpha 49 verification failed: swipe targets are not released.")

    print("Alpha 49: cached control children are invalidated immediately after removal, including null-layout clears.")
    print("Alpha 49: pointer cleanup uses the owning ControlLayout reference and is safe for detached Views.")


if __name__ == "__main__":
    main()
