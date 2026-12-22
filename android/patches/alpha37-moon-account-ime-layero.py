#!/usr/bin/env python3
"""Alpha 37: correct Layero API host and keep Moon Account inputs visible with the IME."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher/ui/activity/MoonAccountActivity.kt"
SESSION = MODULE / "src/main/java/com/movtery/zalithlauncher/account/MoonAccountSession.kt"
MANIFEST = MODULE / "src/main/AndroidManifest.xml"
PROPERTIES = MODULE / "gradle.properties"
BASE_URL = "https://moon-launcher-website-main.layero.app"


def once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count != 1:
        raise ValueError(f"{label}: expected exactly one insertion point, found {count}")
    return source.replace(old, new, 1)


def main() -> None:
    for path in (JAVA, SESSION, MANIFEST, PROPERTIES):
        if not path.is_file():
            raise FileNotFoundError(f"Alpha 37 source missing: {path}")

    # Native requests (profile, admin rights and Minecraft linking) must target Layero.
    session = SESSION.read_text(encoding="utf-8")
    old_host = 'const val BASE_URL = "https://moon-launcher.pages.dev"'
    if old_host in session:
        session = once(session, old_host, f'const val BASE_URL = "{BASE_URL}"', "Moon Account API host")
    elif f'const val BASE_URL = "{BASE_URL}"' not in session:
        raise ValueError("Unexpected MoonAccountSession.BASE_URL value; refusing to guess.")

    source = JAVA.read_text(encoding="utf-8")

    # AndroidX Core is already part of the pinned Zalith 1 source (core-ktx 1.13.0).
    import_anchor = "import android.view.ViewGroup\n"
    if "import androidx.core.view.ViewCompat" not in source:
        source = once(
            source,
            import_anchor,
            import_anchor
            + "import android.view.WindowManager\n"
            + "import androidx.core.view.ViewCompat\n"
            + "import androidx.core.view.WindowInsetsCompat\n",
            "WindowInsetsCompat imports"
        )

    field_anchor = "    private lateinit var webView: WebView\n"
    if "private lateinit var headerBar: LinearLayout" not in source:
        source = once(
            source,
            field_anchor,
            field_anchor
            + "    private lateinit var headerBar: LinearLayout\n"
            + "    private var imeVisible = false\n",
            "IME state fields"
        )

    source = once(
        source,
        "        super.onCreate(savedInstanceState)\n",
        "        super.onCreate(savedInstanceState)\n"
        + "        window.setSoftInputMode(\n"
        + "            WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE or\n"
        + "                WindowManager.LayoutParams.SOFT_INPUT_STATE_ALWAYS_HIDDEN\n"
        + "        )\n",
        "Activity adjustResize"
    )

    header_anchor = '        header.addView(makeButton("‹ Назад")'
    if "        headerBar = header\n" not in source:
        source = once(source, header_anchor, "        headerBar = header\n" + header_anchor, "header reference")

    layout_anchor = (
        "        setContentView(root)\n"
        "    }\n\n"
        "    private fun buildAdminTabs()"
    )
    layout_replacement = (
        "        setContentView(root)\n"
        "        installImeInsets(root)\n"
        "    }\n\n"
        "    private fun buildAdminTabs()"
    )
    if "installImeInsets(root)" not in source:
        source = once(source, layout_anchor, layout_replacement, "install IME insets listener")

    ime_helpers = r'''    private fun installImeInsets(root: View) {
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            applyImeVisibility(insets.isVisible(WindowInsetsCompat.Type.ime()))
            insets
        }
        root.post { ViewCompat.requestApplyInsets(root) }
    }

    private fun applyImeVisibility(visible: Boolean) {
        imeVisible = visible
        val compactWebInput = visible && webView.visibility == View.VISIBLE && webView.hasFocus()

        // In landscape the keyboard can take most of the height. Remove native chrome
        // while a WebView field is being edited so the page receives the resized area.
        headerBar.visibility = if (compactWebInput) View.GONE else View.VISIBLE
        tabs.visibility = if (!compactWebInput && adminMode) View.VISIBLE else View.GONE
        accountActions.visibility = if (
            !compactWebInput && currentPath == "/account/" && requestedPage == PAGE_ACCOUNT
        ) View.VISIBLE else View.GONE

        if (compactWebInput) pageStatus.visibility = View.GONE

        if (::webView.isInitialized && webView.visibility == View.VISIBLE) {
            val keyboardClass = compactWebInput.toString()
            webView.post {
                if (!isFinishing && !isDestroyed) {
                    webView.evaluateJavascript(
                        "(function(){if(document.body)document.body.classList.toggle('keyboard-open',$keyboardClass);" +
                            "if($keyboardClass&&window.__moonScrollFocusedInput)window.__moonScrollFocusedInput();})();",
                        null
                    )
                }
            }
        }
    }

'''
    if "private fun installImeInsets(root: View)" not in source:
        marker = "    @SuppressLint(\"SetJavaScriptEnabled\")\n    private fun configureWebView() {"
        source = once(source, marker, ime_helpers + marker, "IME helper methods")

    # Do not navigate/reload the WebView when showWeb is called for the page already open.
    old_show = r'''    private fun showWeb(path: String) {
        currentPath = path
        accountActions.visibility = if (path == "/account/") View.VISIBLE else View.GONE
        consoleView.visibility = View.GONE
        webView.visibility = View.VISIBLE
        pageStatus.visibility = View.VISIBLE
        pageStatus.text = "Открываем Moon Launcher…"
        webView.loadUrl(BASE + path)
    }'''
    new_show = r'''    private fun showWeb(path: String) {
        currentPath = path
        accountActions.visibility = if (path == "/account/") View.VISIBLE else View.GONE
        consoleView.visibility = View.GONE
        webView.visibility = View.VISIBLE
        pageStatus.visibility = View.VISIBLE
        pageStatus.text = "Открываем Moon Account…"
        val targetUrl = BASE + path
        val currentUrl = webView.url?.substringBefore("#")
        if (currentUrl == targetUrl) {
            pageStatus.visibility = View.GONE
            bootstrapPage()
        } else {
            webView.loadUrl(targetUrl)
        }
    }'''
    if old_show in source:
        source = once(source, old_show, new_show, "avoid duplicate WebView navigation")
    elif "if (currentUrl == targetUrl)" not in source:
        raise ValueError("showWeb method changed unexpectedly; cannot safely prevent reloads.")

    # The previous bridge injected the token then called window.location.reload().
    # That reload can discard the live DOM/form state. Persist it in-place instead.
    old_reload = r'''              if (stored && existing !== stored && !window.__moonTokenBootstrapped) {
                window.__moonTokenBootstrapped = true;
                sessionStorage.setItem('moonAccessToken', stored);
                localStorage.setItem('moonAccessToken', stored);
                window.location.reload();
                return;
              }'''
    new_in_place = r'''              if (stored && existing !== stored) {
                try {
                  sessionStorage.setItem('moonAccessToken', stored);
                  localStorage.setItem('moonAccessToken', stored);
                } catch (_) {
                  // The encrypted Android Keystore copy remains authoritative.
                }
              }'''
    if old_reload in source:
        source = once(source, old_reload, new_in_place, "remove full-page token bootstrap reload")
    elif "window.location.reload();" in source:
        raise ValueError("Unexpected WebView reload remains in the Moon Account bootstrap.")

    focus_anchor = "              const originalSet = Storage.prototype.setItem;"
    focus_helpers = r'''              const scrollFocusedInput = function() {
                const field = document.activeElement;
                if (!field || !field.matches || !field.matches('input, textarea, select')) return;
                window.setTimeout(function() {
                  try { field.scrollIntoView({ block: 'center', inline: 'nearest', behavior: 'smooth' }); }
                  catch (_) { field.scrollIntoView(false); }
                }, 140);
              };
              window.__moonScrollFocusedInput = scrollFocusedInput;
              document.addEventListener('focusin', function(event) {
                if (event.target && event.target.matches &&
                    event.target.matches('input, textarea, select')) scrollFocusedInput();
              }, true);
              if (window.visualViewport) {
                window.visualViewport.addEventListener('resize', scrollFocusedInput, { passive: true });
              }
'''
    if "window.__moonScrollFocusedInput = scrollFocusedInput;" not in source:
        source = once(source, focus_anchor, focus_helpers + focus_anchor, "focused input auto-scroll")
    JAVA.write_text(source, encoding="utf-8")
    SESSION.write_text(session, encoding="utf-8")

    manifest = MANIFEST.read_text(encoding="utf-8")
    activity_pattern = re.compile(
        r'(<activity\s+android:name="com\.movtery\.zalithlauncher\.ui\.activity\.MoonAccountActivity"'
        r'[\s\S]*?android:configChanges="keyboardHidden\|orientation\|screenSize\|smallestScreenSize\|screenLayout")'
        r'(\s*/>)'
    )
    match = activity_pattern.search(manifest)
    if not match:
        raise ValueError("Could not locate registered MoonAccountActivity manifest entry.")
    activity_block = match.group(0)
    if "android:windowSoftInputMode=" not in activity_block:
        manifest = manifest[:match.start()] + match.group(1) + (
            ' android:windowSoftInputMode="adjustResize|stateAlwaysHidden"'
        ) + match.group(2) + manifest[match.end():]
    elif 'android:windowSoftInputMode="adjustResize' not in activity_block:
        raise ValueError("MoonAccountActivity already has a conflicting windowSoftInputMode.")
    MANIFEST.write_text(manifest, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1090"),
        ("launcher_version_name", "0.6.18-alpha"),
    ):
        properties, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            f"{key}={value}",
            properties
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key}; found {count}")
    PROPERTIES.write_text(properties, encoding="utf-8")

    # Final source assertions fail the Android build before Gradle if a required fix is absent.
    account = JAVA.read_text(encoding="utf-8")
    session_check = SESSION.read_text(encoding="utf-8")
    manifest_check = MANIFEST.read_text(encoding="utf-8")
    assert f'const val BASE_URL = "{BASE_URL}"' in session_check
    assert "SOFT_INPUT_ADJUST_RESIZE" in account
    assert "WindowInsetsCompat.Type.ime()" in account
    assert "headerBar.visibility = if (compactWebInput) View.GONE else View.VISIBLE" in account
    assert "window.__moonScrollFocusedInput = scrollFocusedInput;" in account
    assert "window.location.reload();" not in account
    assert "if (currentUrl == targetUrl)" in account
    assert 'android:windowSoftInputMode="adjustResize|stateAlwaysHidden"' in manifest_check
    assert "launcher_version_code=1090" in properties
    assert "launcher_version_name=0.6.18-alpha" in properties

    print("Alpha 37: Moon Account API requests now target Layero.")
    print("Alpha 37: Android Activity uses adjustResize and WindowInsetsCompat IME detection.")
    print("Alpha 37: native header/tabs/link panel hide during WebView text entry.")
    print("Alpha 37: WebView focused inputs scroll into the resized viewport.")
    print("Alpha 37: token bootstrap no longer reloads the WebView or destroys form state.")
    print("Alpha 37: Moon Launcher 0.6.18-alpha (build 1090) configured.")


if __name__ == "__main__":
    main()
