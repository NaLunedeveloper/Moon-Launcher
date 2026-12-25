#!/usr/bin/env python3
"""Alpha 48: exit the in-game control editor without finishing Minecraft."""
from pathlib import Path

ROOT = Path.cwd()
MAIN = ROOT / "android/source/ZalithLauncher/src/main/java/net/kdt/pojavlaunch/MainActivity.java"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 48 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, value: str) -> None:
    path.write_text(value, encoding="utf-8")


def replace_method(source: str, signature: str, replacement: str) -> str:
    start = source.find(signature)
    if start < 0:
        raise SystemExit("Alpha 48: MainActivity.exitEditor() was not found.")
    brace = source.find("{", start)
    if brace < 0:
        raise SystemExit("Alpha 48: exitEditor() declaration is malformed.")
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
        raise SystemExit("Alpha 48: exitEditor() body is unterminated.")
    return source[:start] + replacement + source[end:]


def main() -> None:
    source = read(MAIN)

    method_signature = "    public void exitEditor()"
    if source.count(method_signature) != 1:
        raise SystemExit("Alpha 48: expected exactly one MainActivity.exitEditor() method.")
    method_index = source.index(method_signature)
    method_prefix = source[:method_index].splitlines()
    if not method_prefix or method_prefix[-1].strip() != "@Override":
        raise SystemExit("Alpha 48: expected the existing @Override before exitEditor().")
    if len(method_prefix) > 1 and method_prefix[-2].strip() == "@Override":
        raise SystemExit("Alpha 48: duplicate @Override already exists before exitEditor().")

    field_anchor = "    boolean isInEditor;\n"
    field_replacement = (
        "    boolean isInEditor;\n"
        "    private boolean mControlEditorExitInProgress;\n"
    )
    if "mControlEditorExitInProgress" not in source:
        if source.count(field_anchor) != 1:
            raise SystemExit("Alpha 48: cannot locate the unique in-game editor state field.")
        source = source.replace(field_anchor, field_replacement, 1)

    replacement = r'''    public void exitEditor() {
        // This is an in-place editor inside Minecraft's MainActivity.
        // Exiting the editor must never finish the game Activity or its process.
        if (!isInEditor || mControlEditorExitInProgress) return;
        mControlEditorExitInProgress = true;

        ControlLayout controlLayout = binding.mainControlLayout;
        try {
            // Clear controls while edit mode is still active so ControlLayout
            // refreshes its child cache, then leave edit mode and reload the saved
            // layout. Save & Exit has written the file; plain Exit restores it.
            try {
                controlLayout.loadLayout((CustomControls) null);
                controlLayout.setModifiable(false);
                controlLayout.loadLayout(minecraftVersion.getControl());
            } catch (Throwable restoreError) {
                Logging.e("ControlEditor", "Could not reload the saved control layout; keeping the current layout.", restoreError);
                Tools.showError(this, restoreError);
            }

            if (mGameMenuWrapper != null) {
                mGameMenuWrapper.setVisibility(!controlLayout.hasMenuButton());
            }
        } catch (Throwable editorError) {
            // A layout problem should not crash Minecraft while leaving the
            // editor screen attached.
            Logging.e("ControlEditor", "Failed to leave control editing mode.", editorError);
            try {
                controlLayout.setModifiable(false);
            } catch (Throwable cleanupError) {
                Logging.e("ControlEditor", "Failed to disable control editing mode.", cleanupError);
            }
            Tools.showError(this, editorError);
        } finally {
            try {
                binding.mainNavigationView.removeAllViews();
                binding.mainNavigationView.addView(mGameMenuBinding.getRoot());
            } catch (Throwable menuError) {
                Logging.e("ControlEditor", "Failed to restore the in-game menu after editing.", menuError);
            }
            isInEditor = false;
            mControlEditorExitInProgress = false;
        }
    }'''

    source = replace_method(source, "    public void exitEditor()", replacement)
    write(MAIN, source)

    updated = read(MAIN)
    start = updated.find("    public void exitEditor()")
    updated_prefix = updated[:start].splitlines()
    if not updated_prefix or updated_prefix[-1].strip() != "@Override":
        raise SystemExit("Alpha 48 verification failed: exitEditor() must have exactly one @Override.")
    if len(updated_prefix) > 1 and updated_prefix[-2].strip() == "@Override":
        raise SystemExit("Alpha 48 verification failed: duplicate @Override remains.")
    brace = updated.find("{", start)
    depth = 0
    end = -1
    for index in range(brace, len(updated)):
        if updated[index] == "{":
            depth += 1
        elif updated[index] == "}":
            depth -= 1
            if depth == 0:
                end = index + 1
                break
    body = updated[start:end] if end > 0 else ""
    checks = [
        "if (!isInEditor || mControlEditorExitInProgress) return;",
        "controlLayout.setModifiable(false);",
        "controlLayout.loadLayout(minecraftVersion.getControl());",
        "binding.mainNavigationView.addView(mGameMenuBinding.getRoot());",
        "isInEditor = false;",
    ]
    for marker in checks:
        if marker not in body:
            raise SystemExit(f"Alpha 48 verification failed: exitEditor() lacks {marker!r}")
    if "finish()" in body or "System.gc()" in body:
        raise SystemExit("Alpha 48 verification failed: game finish/forced GC remains in exitEditor().")

    print("Alpha 48: Save & Exit and Exit return from the in-game layout editor to Minecraft.")
    print("Alpha 48: the configured layout is restored, editor state is cleared in finally, and Minecraft Activity is never finished.")


if __name__ == "__main__":
    main()
