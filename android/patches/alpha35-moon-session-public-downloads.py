#!/usr/bin/env python3
"""Alpha 35: reuse the existing Moon Account WebView session in the native catalog."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
SESSION = MODULE / "src/main/java/com/movtery/zalithlauncher/account/MoonAccountSession.kt"
CATALOG = MODULE / "src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"
PROPERTIES = MODULE / "gradle.properties"


def replace_between(source: str, start_marker: str, end_marker: str, replacement: str, label: str) -> str:
    start = source.find(start_marker)
    if start < 0:
        raise ValueError(f"{label}: start marker missing")
    end = source.find(end_marker, start + len(start_marker))
    if end < 0:
        raise ValueError(f"{label}: end marker missing")
    return source[:start] + replacement.rstrip() + "\n\n" + source[end:]


def main() -> None:
    for path in (SESSION, CATALOG, PROPERTIES):
        if not path.is_file():
            raise FileNotFoundError(f"Required Alpha 35 source missing: {path}")

    session = SESSION.read_text(encoding="utf-8")
    token_method = r'''    @Synchronized
    fun token(context: Context): String? {
        val stored = prefs(context)
        val data = stored.getString(TOKEN_DATA, null)
        val iv = stored.getString(TOKEN_IV, null)
        val encryptedToken = if (!data.isNullOrBlank() && !iv.isNullOrBlank()) {
            try {
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(
                    Cipher.DECRYPT_MODE,
                    key(),
                    GCMParameterSpec(128, Base64.decode(iv, Base64.NO_WRAP))
                )
                String(cipher.doFinal(Base64.decode(data, Base64.NO_WRAP)), StandardCharsets.UTF_8)
                    .takeIf { it.isNotBlank() }
            } catch (_: Exception) {
                clear(context)
                null
            }
        } else null

        // The account screen is a WebView. Its HttpOnly moon_session cookie is
        // shared with other WebViews in the app, even when the JS token bridge
        // has not yet copied the Bearer token into encrypted preferences.
        val webViewToken = runCatching {
            android.webkit.CookieManager.getInstance()
                .getCookie(BASE_URL)
                ?.split(";")
                ?.asSequence()
                ?.map { it.trim() }
                ?.firstOrNull { it.startsWith("moon_session=") }
                ?.substringAfter("moon_session=")
                ?.let { android.net.Uri.decode(it) }
                ?.takeIf { it.isNotBlank() && it.length <= 256 }
        }.getOrNull()

        // Prefer a newer WebView session after a login/refresh in Moon Account.
        val accessToken = webViewToken ?: encryptedToken
        if (!accessToken.isNullOrBlank() && accessToken != encryptedToken) {
            save(context, accessToken, stored.getString(USERNAME, "").orEmpty())
        }
        return accessToken
    }'''
    session = replace_between(
        session,
        "    @Synchronized\n    fun token(context: Context): String? {",
        "    fun clear(context: Context) {",
        token_method,
        "Moon Account encrypted/WebView token bridge"
    )

    catalog = CATALOG.read_text(encoding="utf-8")
    start_method = r'''    private fun startPublish() {
        val accessToken = MoonAccountSession.token(this)
        if (accessToken.isNullOrBlank()) {
            Toast.makeText(this, "Войди в Moon Account, чтобы публиковать материалы.", Toast.LENGTH_LONG).show()
            startActivity(Intent(this, MoonAccountActivity::class.java)
                .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
            return
        }

        // Reuse and validate the session which already exists in Moon Account.
        // Do not ask the user to sign in again just because this is a native screen.
        publishButton.isEnabled = false
        MoonAccountSession.fetchProfile(this) { user ->
            if (isFinishing || isDestroyed) return@fetchProfile
            publishButton.isEnabled = true
            if (user == null) {
                Toast.makeText(this, "Сеанс Moon Account истёк. Войди снова.", Toast.LENGTH_LONG).show()
                startActivity(Intent(this, MoonAccountActivity::class.java)
                    .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
                return@fetchProfile
            }

            when {
                uploadEnabled -> chooseUploadFile.launch(arrayOf("*/*"))
                linkPublishEnabled -> preparePublishLink()
                else -> Toast.makeText(this, "Публикация пока недоступна.", Toast.LENGTH_LONG).show()
            }
        }
    }'''
    catalog = replace_between(
        catalog,
        "    private fun startPublish() {",
        "    private fun preparePublishLink() {",
        start_method,
        "native publish session check"
    )

    # Make the access split explicit and keep public browsing/downloading free of account checks.
    download_start = catalog.find("    private fun downloadItem(item: JSONObject) {")
    if download_start < 0:
        raise ValueError("Native public download handler is missing")
    download_body = catalog[download_start:catalog.find("    private fun setLoading", download_start)]
    if not download_body or "MoonAccountSession.token" in download_body:
        raise ValueError("The native download handler must not require Moon Account")

    required_session = (
        "android.webkit.CookieManager.getInstance()",
        '.firstOrNull { it.startsWith("moon_session=") }',
        "val accessToken = webViewToken ?: encryptedToken",
        "MoonAccountSession.fetchProfile(this)"
    )
    for marker in required_session:
        if marker not in session + catalog:
            raise AssertionError(f"Moon Account session reuse marker missing: {marker}")

    SESSION.write_text(session, encoding="utf-8")
    CATALOG.write_text(catalog, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1088"),
        ("launcher_version_name", "0.6.16-alpha"),
    ):
        properties, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            f"{key}={value}",
            properties
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key}; found {count}")
    PROPERTIES.write_text(properties, encoding="utf-8")

    check_session = SESSION.read_text(encoding="utf-8")
    check_catalog = CATALOG.read_text(encoding="utf-8")
    if "val webViewToken" not in check_session or "moon_session=" not in check_session:
        raise AssertionError("WebView Moon Account cookie fallback is not installed")
    if "MoonAccountSession.fetchProfile(this)" not in check_catalog:
        raise AssertionError("Publish action does not validate the current account session")
    publish_start = check_catalog.find("    private fun startPublish() {")
    publish_end = check_catalog.find("    private fun preparePublishLink() {", publish_start)
    if publish_start < 0 or publish_end < 0:
        raise AssertionError("Could not isolate the native publish action for validation")
    publish_method = check_catalog[publish_start:publish_end]
    if "MoonAccountSession.token(this).isNullOrBlank()" in publish_method:
        raise AssertionError("Old direct token-only publish gate remains")
    if "launcher_version_code=1088" not in properties:
        raise AssertionError("Incorrect Alpha 35 build code")
    if "launcher_version_name=0.6.16-alpha" not in properties:
        raise AssertionError("Incorrect Alpha 35 version")
    print("Alpha 35: native catalog reuses the active Moon Account WebView session.")
    print("Public catalog and downloads remain accessible without authentication.")
    print("Publishing validates the existing session and only opens login when it is missing/expired.")
    print("Moon Launcher 0.6.16-alpha (build 1088) configured.")


if __name__ == "__main__":
    main()
