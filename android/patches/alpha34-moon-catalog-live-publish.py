#!/usr/bin/env python3
"""Alpha 34: polish Moon Catalog and make successful submissions live immediately."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
CATALOG = MODULE / "src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"
PROPERTIES = MODULE / "gradle.properties"


def replace_once(source: str, old: str, new: str, label: str) -> str:
    count = source.count(old)
    if count != 1:
        raise ValueError(f"{label}: expected exactly one match, found {count}")
    return source.replace(old, new, 1)


def replace_all(source: str, old: str, new: str, label: str, expected: int) -> str:
    count = source.count(old)
    if count != expected:
        raise ValueError(f"{label}: expected {expected} matches, found {count}")
    return source.replace(old, new)


def main() -> None:
    if not CATALOG.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("MoonCatalogActivity.kt or gradle.properties is missing")

    catalog = CATALOG.read_text(encoding="utf-8")

    # The catalog has a large unused blank panel when the library is empty.
    # Keep the empty-state card centered and content-sized, not stretched to
    # every remaining pixel of the portrait screen.
    old_empty_frame = "contentFrame.addView(emptyState, android.widget.FrameLayout.LayoutParams(-1, -1))"
    new_empty_frame = """val emptyCardWidth = if (resources.configuration.screenWidthDp >= 720) dp(560) else -1
        contentFrame.addView(
            emptyState,
            android.widget.FrameLayout.LayoutParams(emptyCardWidth, dp(268), Gravity.CENTER)
        )"""
    catalog = replace_once(catalog, old_empty_frame, new_empty_frame, "centered empty-state card")

    # Tighten spacing without hiding controls or changing the horizontal category scroller.
    catalog = replace_once(
        catalog,
        'root.addView(header, LinearLayout.LayoutParams(-1, dp(68)).apply {',
        'root.addView(header, LinearLayout.LayoutParams(-1, dp(62)).apply {',
        "catalog header height"
    )
    catalog = replace_once(
        catalog,
        'setMargins(dp(12), dp(12), dp(12), dp(10))',
        'setMargins(dp(10), dp(8), dp(10), dp(7))',
        "catalog header margins"
    )
    catalog = replace_once(
        catalog,
        'root.addView(search, LinearLayout.LayoutParams(-1, dp(48)).apply {',
        'root.addView(search, LinearLayout.LayoutParams(-1, dp(44)).apply {',
        "catalog search height"
    )
    catalog = replace_once(
        catalog,
        'root.addView(categoryScroll, LinearLayout.LayoutParams(-1, dp(48)))',
        'root.addView(categoryScroll, LinearLayout.LayoutParams(-1, dp(43)))',
        "catalog category rail height"
    )
    catalog = replace_once(
        catalog,
        'root.addView(modeRow, LinearLayout.LayoutParams(-1, dp(50)))',
        'root.addView(modeRow, LinearLayout.LayoutParams(-1, dp(46)))',
        "catalog tab row height"
    )

    # Explain the real storage constraint, but make clear that links publish live.
    catalog = replace_all(
        catalog,
        "Прямая загрузка файлов пока отключена. Можно отправить ссылку на Modrinth, GitHub, MediaFire или Dropbox.",
        "Загрузка файлов станет доступна после подключения хранилища. Ссылки на Modrinth, GitHub, MediaFire и Dropbox публикуются сразу.",
        "storage notice",
        1
    )
    catalog = replace_all(
        catalog,
        "Публичная библиотека · пока пусто",
        "Публичная библиотека · пока пусто",
        "public empty status",
        1
    )
    catalog = replace_once(
        catalog,
        "Опубликованные материалы появятся здесь после проверки. Ты уже можешь отправить ссылку на проект или загрузить файл, если хранилище подключено.",
        "Публикации появляются здесь сразу после отправки. Добавь ссылку на проект или загрузи файл, когда хранилище будет подключено.",
        "public empty-state description"
    )
    catalog = replace_once(
        catalog,
        "Отправь ссылку или файл. Все твои материалы будут отображаться здесь со статусом проверки до одобрения.",
        "Здесь собраны все твои материалы. После публикации они сразу становятся видны в общей библиотеке Moon.",
        "my publications empty-state description"
    )

    # Change every remaining user-facing moderation instruction to immediate publishing.
    catalog = replace_once(
        catalog,
        'setMessage("Ссылка появится в общем каталоге после проверки администратором Moon.")',
        'setMessage("Ссылка появится в общей библиотеке сразу после проверки допустимого HTTPS-адреса.")',
        "external-link publish explanation"
    )
    catalog = replace_all(
        catalog,
        '.setPositiveButton("Отправить на проверку")',
        '.setPositiveButton("Опубликовать")',
        "publish dialog button labels",
        2
    )
    catalog = replace_once(
        catalog,
        'Toast.makeText(this, json.optString("message", "Ссылка отправлена на проверку."), Toast.LENGTH_LONG).show()',
        'Toast.makeText(this, json.optString("message", "Ссылка опубликована в Moon Catalog."), Toast.LENGTH_LONG).show()',
        "external publish success message"
    )
    catalog = replace_once(
        catalog,
        'Toast.makeText(this, json.optString("message", "Материал отправлен на проверку."),',
        'Toast.makeText(this, json.optString("message", "Материал опубликован в Moon Catalog."),',
        "file publish success message"
    )
    catalog = replace_once(
        catalog,
        'MOON COMMUNITY  ·  ПУБЛИКАЦИИ ПОСЛЕ МОДЕРАЦИИ',
        'MOON COMMUNITY  ·  ПУБЛИКАЦИИ СРАЗУ ПОСЛЕ ОТПРАВКИ',
        "catalog footer message"
    )

    # The catalog should show the user's newly-live publication immediately in
    # "My publications"; old pending records remain visible with their legacy status.
    required = (
        "private fun openMySubmissions()",
        'if (requestedMine) "&mine=1" else ""',
        'item.optString("status", "approved")',
        'json.optString("message", "Ссылка опубликована в Moon Catalog.")',
        'json.optString("message", "Материал опубликован в Moon Catalog.")'
    )
    for token in required:
        if token not in catalog:
            raise AssertionError(f"Missing working catalog behavior: {token}")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1087"),
        ("launcher_version_name", "0.6.15-alpha"),
    ):
        properties, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            f"{key}={value}",
            properties
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key}; found {count}")

    CATALOG.write_text(catalog, encoding="utf-8")
    PROPERTIES.write_text(properties, encoding="utf-8")

    check = CATALOG.read_text(encoding="utf-8")
    if "FrameLayout.LayoutParams(emptyCardWidth, dp(268), Gravity.CENTER)" not in check:
        raise AssertionError("Compact centered empty state was not installed")
    if "после проверки администратором Moon" in check or "Отправить на проверку" in check:
        raise AssertionError("Old admin-approval copy remains in the catalog")
    if "Публикации появляются здесь сразу после отправки." not in check:
        raise AssertionError("Immediate-publishing empty state is missing")
    if "launcher_version_code=1087" not in properties:
        raise AssertionError("Incorrect Alpha 34 version code")
    if "launcher_version_name=0.6.15-alpha" not in properties:
        raise AssertionError("Incorrect Alpha 34 version name")

    print("Alpha 34: centered compact Moon Catalog empty state and tighter responsive spacing.")
    print("Alpha 34: publication UI no longer promises admin approval; new entries are live after server validation.")
    print("Moon Launcher 0.6.15-alpha (build 1087) configured.")


if __name__ == "__main__":
    main()
