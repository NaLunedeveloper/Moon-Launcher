# Moon Launcher — Android

Этот репозиторий содержит **Android-приложение Moon Launcher** для Minecraft Java: исходники, патчи, ассеты и GitHub Actions для сборки APK.

## Сборка APK

1. Открой GitHub → **Actions**.
2. Выбери workflow **Moon Launcher Android**.
3. Нажми **Run workflow**.
4. После успешной сборки APK появится в артефактах и соответствующем GitHub Release.

## Структура

- `android/` — документация, исходные материалы и патчи Android-лаунчера.
- `moon-source-parts/` — части исходного архива Android-лаунчера.
- `moon-assets.zip` — ассеты Moon Launcher.
- `.github/workflows/android-build.yml` — сборка Android APK.

## Сайт Moon Launcher

Исходники сайта, Moon Account, Moon Catalog и серверные функции перенесены в отдельный репозиторий:

https://github.com/NaLunedeveloper/Moon-launcher-website

Публикация и хостинг сайта настраиваются отдельно от сборки Android-приложения.
