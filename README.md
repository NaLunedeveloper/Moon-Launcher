# Moon Launcher

Единый репозиторий проекта **Moon Launcher** от NaLune. Здесь находятся сайт и Android-лаунчер; это два отдельных приложения с независимыми сборками.

## Структура

- `moon-launcher-source-xz/` — проверяемые части архива исходников сайта.
- `.github/workflows/deploy.yml` — проверка и публикация сайта на Cloudflare Pages.
- `android/` — Android-лаунчер Minecraft Java. После импорта исходники будут находиться в `android/source/`.

## Сайт

Целевой адрес: https://moon-launcher.pages.dev

Сборка сайта восстанавливает архив из `moon-launcher-source-xz/01.part` … `07.part`, проверяет SHA-256, запускает проверку структуры и публикует сайт на Cloudflare Pages.

Для публикации сайта используются GitHub Actions secrets:
- `CLOUDFLARE_API_TOKEN`
- `CLOUDFLARE_ACCOUNT_ID`
- `MOON_ADMIN_TOKEN`

## Android-лаунчер

1. Открой GitHub → **Actions**.
2. Выбери **Import Android Launcher Source**.
3. Нажми **Run workflow**. Workflow загрузит зафиксированную версию исходников Cryogenic Launcher в `android/source/`, сохранит лицензионные файлы и создаст коммит в этом же репозитории.
4. После импорта запустится отдельная сборка **Moon Launcher Android**. APK появится в разделе Artifacts соответствующего запуска.

Для Microsoft-входа добавь GitHub Actions secret `OAUTH_CLIENT_ID`. Без настроенного OAuth Client ID сборка может пройти, но Microsoft-авторизация не будет готова к полноценному использованию.

Инструкции и статус функций: [android/README.md](android/README.md).

## Авторство и лицензии

**Moon Launcher — проект NaLune.** Это указание относится к названию, продукту и собственным изменениям Moon Launcher; оно не означает присвоение авторства стороннего исходного кода.

Android-версия создаётся на основе Cryogenic Launcher и содержит код Zalith Launcher 2 и других компонентов. Их авторские уведомления, лицензии и обязательные указания происхождения сохраняются. В частности, модифицированная версия должна показывать уведомление **“Based on Cryogenic Launcher by RussoViller.”** Подробности находятся в [android/ATTRIBUTION.md](android/ATTRIBUTION.md) и исходных файлах лицензий.

## Важно

- APK и сайт собираются независимо.
- Не добавляй API-ключи, пароли и приватные токены в исходный код.
- Наличие workflow ещё не означает, что APK успешно собран: результат проверяется в GitHub Actions → Artifacts.
