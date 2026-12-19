# Moon Launcher

Единый репозиторий проекта **Moon Launcher** от NaLune. Здесь находятся сайт и Android-лаунчер; они собираются и публикуются независимо.

## Сайт

Целевой адрес: https://moon-launcher.pages.dev

Сайт публикуется на Cloudflare Pages через GitHub Actions. Публичный список релизов и APK формируется автоматически из GitHub Releases.

Для деплоя используются GitHub Actions secrets:
- `CLOUDFLARE_API_TOKEN`
- `CLOUDFLARE_ACCOUNT_ID`
- `MOON_ADMIN_TOKEN`

Для загрузки файлов каталога дополнительно требуется Cloudflare Account permission `Workers R2 Storage: Edit`. Bucket: `moon-catalog-files`; binding в Pages Worker: `CATALOG_FILES`.

## Android-лаунчер

1. Открой GitHub → **Actions**.
2. Выбери **Moon Launcher Android**.
3. Нажми **Run workflow**.
4. После успешной сборки APK ARM64 появится в Artifacts и в отдельном предварительном GitHub Release.

Пользовательские настройки, Moon Account и каталог доступны внутри приложения. Пункты **Moon Settings** и **Moon Catalog** расположены в разделе **Настройки → Экспериментальные**. Они открываются во встроенном интерфейсе приложения и не требуют перехода во внешний браузер.

## Авторство и лицензии

**Moon Launcher — проект NaLune.** Это относится к названию, оформлению, сайту и собственным изменениям, но не присваивает авторство стороннего исходного кода или библиотек.

Обязательные лицензии, исходные уведомления и сведения об авторстве компонентов сохранены в проекте. См. [android/ATTRIBUTION.md](android/ATTRIBUTION.md) и [android/RENDERER_SOURCES.md](android/RENDERER_SOURCES.md).

## Важно

- APK и сайт собираются независимо.
- Не добавляй API-ключи, пароли и приватные токены в исходный код.
- Успешный запуск workflow не равен тесту на реальном телефоне: проверяй APK после установки.
