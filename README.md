# Moon Launcher

Единый репозиторий проекта **Moon Launcher** от NaLune. Здесь находятся сайт и Android-лаунчер; это два отдельных приложения с независимыми сборками.

## Структура

- `moon-launcher-source-xz/` — проверяемые части архива исходников сайта.
- `.github/workflows/deploy.yml` — проверка и публикация сайта на Cloudflare Pages.
- `android/` — настройки Android-сборки, оформление Moon Launcher и информация об авторстве.

## Сайт

Целевой адрес: https://moon-launcher.pages.dev

Сборка сайта восстанавливает архив из `moon-launcher-source-xz/01.part` … `07.part`, проверяет SHA-256, запускает проверку структуры и публикует сайт на Cloudflare Pages. Сайт автоматически получает опубликованные GitHub Releases Moon Launcher.

Для публикации сайта используются GitHub Actions secrets:
- `CLOUDFLARE_API_TOKEN`
- `CLOUDFLARE_ACCOUNT_ID`
- `MOON_ADMIN_TOKEN`

## Android-лаунчер

Android-версия основана на **Zalith Launcher 1**, не на Cryogenic Launcher и не на Zalith Launcher 2.

1. Открой GitHub → **Actions**.
2. Выбери **Moon Launcher Android (Zalith 1)**.
3. Нажми **Run workflow**.
4. APK ARM64 появится в Artifacts; после успешной сборки он также публикуется в GitHub Releases.

Исходники Zalith Launcher 1 загружаются во временную среду сборки по закреплённому commit, а не хранятся второй копией в репозитории Moon Launcher. Настройки сборки и статус возможностей описаны в [android/README.md](android/README.md).

Для Microsoft-входа требуется корректно настроенный OAuth Client ID и секрет GitHub Actions `OAUTH_CLIENT_ID`. Наличие секрета само по себе не означает, что авторизация проверена на устройстве.

## Авторство и лицензии

**Moon Launcher — проект NaLune.** Это указание относится к названию, продукту и собственным изменениям Moon Launcher; оно не означает присвоение авторства стороннего исходного кода.

Android-версия является неофициальной модификацией Zalith Launcher 1 и компонентов PojavLauncher. Их авторские уведомления, лицензии и обязательные указания происхождения сохраняются. Zalith Launcher 1 распространяется по GPL-3.0. Подробности находятся в [android/ATTRIBUTION.md](android/ATTRIBUTION.md).

## Важно

- APK и сайт собираются независимо.
- Не добавляй API-ключи, пароли и приватные токены в исходный код.
- Наличие workflow ещё не означает, что APK успешно собран: результат проверяется в GitHub Actions → Artifacts.
