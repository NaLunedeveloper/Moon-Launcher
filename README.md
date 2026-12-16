# Moon Launcher

Исходный проект сайта Moon Launcher для Minecraft: публичная страница, каталог игровых материалов, новости, загрузка APK, административная панель, API и база Cloudflare D1.

Полный исходный пакет хранится в каталоге `moon-source-parts/` в виде проверяемых частей архива. GitHub Actions собирает их, проверяет SHA-256, извлекает сайт и публикует его на Cloudflare Pages.

## Для публикации

Добавь в Settings → Secrets and variables → Actions три секрета:
- `CLOUDFLARE_API_TOKEN` — API Token Cloudflare с правами Account → Cloudflare Pages → Edit и Account → D1 → Edit.
- `CLOUDFLARE_ACCOUNT_ID` — ID аккаунта Cloudflare.
- `MOON_ADMIN_TOKEN` — длинный случайный токен для входа в административную панель сайта.

После добавления секретов открой Actions → Deploy Moon Launcher to Cloudflare Pages → Run workflow. Workflow создаёт D1 `moon-launcher-db`, создаёт Pages-проект `moon-launcher` при необходимости, применяет миграции, задаёт секрет администратора и развёртывает сайт.

Целевой адрес: https://moon-launcher.pages.dev. Он станет доступен после успешного запуска workflow и подтверждения Cloudflare.

## Важно

- Wrangler/workerd не поддерживает Android ARM64 в Termux. Используй GitHub Actions runner на Linux.
- Не отправляй Cloudflare API Token и MOON_ADMIN_TOKEN в чат и не сохраняй в публичных исходниках.
- APK и файлы каталога должны иметь реальные HTTPS-ссылки; проект не подставляет фиктивные URL.
