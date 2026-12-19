# Moon Yggdrasil — игровой вход Moon Account

API root: `https://moon-launcher.pages.dev/api/yggdrasil/`

Moon Account может использоваться как игровой аккаунт Minecraft Java через стандартный Authlib-Injector / Yggdrasil API. В лаунчере Moon сервер добавляется автоматически как отдельная вкладка **Moon Account** в разделе аккаунтов.

## Что поддерживается

- Вход по логину и паролю Moon Account.
- Один Java-профиль на аккаунт с постоянным UUID и игровым именем.
- Выдача, обновление, проверка и отзыв игровых токенов.
- Проверка игровой сессии для серверов с Authlib-Injector.
- Автоматический выбор Moon Yggdrasil как типа игрового аккаунта в Minecraft Launcher.

## Важные ограничения

Это отдельная система авторизации, а не Microsoft/Mojang Premium. Moon Account сможет входить на серверы, которые настроены на Moon Yggdrasil/Authlib-Injector. Он не предоставляет лицензию Minecraft Java и не авторизует на официальных серверах Mojang/Microsoft. Для официальных серверов остаётся нужен Microsoft-аккаунт с лицензией.

Moon Yggdrasil пока не выпускает текстуры/скины и cape-свойства. Пользовательский игровой профиль запускается без гарантии показа скина; поддержку подписанных текстур нужно добавлять отдельным этапом с ключами подписи.

## Безопасность

Пароль Moon Account проверяется сервером и не хранится в JSON-файле игрового аккаунта. В лаунчере сохраняются игровой access token, client token, UUID и адрес сервера; токены можно отозвать выходом из аккаунта или серверной блокировкой. Все привилегии сайта и лаунчера по-прежнему проверяются через отдельный Moon Account API, а не по игровому имени или Yggdrasil UUID.

## Развёртывание

GitHub Actions собирает Pages Function из `site-overlay/owner-flow/yggdrasil.js`, устанавливает миграцию `0003_moon_yggdrasil.sql` в Cloudflare D1 и деплоит API вместе с сайтом. Путь функции: `functions/api/yggdrasil/[[path]].js`.
