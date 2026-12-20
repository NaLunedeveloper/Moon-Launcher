# Moon Yggdrasil — игровой вход и скины Moon Account

API root: `https://moon-launcher.pages.dev/api/yggdrasil/`

Moon Account использует Authlib-Injector / Yggdrasil для Minecraft Java. Это отдельная система авторизации: она не заменяет Microsoft/Mojang для Realms и официальных серверов.

## Скины профиля

- Игрок выбирает PNG в разделе **Аккаунты** лаунчера. Поддерживается стандартная текстура Minecraft **64×64 px**, размер файла до **128 KiB**.
- Файл сохраняется в локальном кэше лаунчера и загружается через `PUT /api/user/profile/{uuid}/skin` с игровым Yggdrasil access token.
- Сервер проверяет, что токен принадлежит именно этому UUID профиля; затем сохраняет PNG, модель и SHA-256-хеш в Cloudflare D1.
- `GET /sessionserver/session/minecraft/profile/{uuid}` возвращает Base64 `textures` property, а `hasJoined` включает то же свойство в профиль игрока.
- Текстура раздаётся по публичному адресу `/textures/{sha256}`; имя файла-хеша меняется вместе с содержимым, чтобы клиенты не использовали старый кэш.
- Metadata `skinDomains` разрешает Minecraft скачивать изображения с `moon-launcher.pages.dev`.

Скин появляется в одиночном мире, когда запущен именно профиль **Moon Account**, и на multiplayer-серверах, настроенных на Moon Yggdrasil/Authlib-Injector. Другие игроки увидят текстуру, если сервер передаёт свойства профиля из `hasJoined` в Minecraft GameProfile.

## Ограничения совместимости

- Обычные Microsoft/Mojang online-mode серверы и Realms не принимают токен Moon Account.
- На сервере должна быть настроена аутентификация Moon Yggdrasil через Authlib-Injector; одного IP-адреса сервера или локальной загрузки PNG недостаточно.
- Серверы, которые требуют только подписанные Mojang текстуры или игнорируют Yggdrasil profile properties, не гарантируют отображение пользовательского скина.
- Этот механизм передаёт skin-текстуры. Cape и официальный Microsoft skin upload не изменяются.

## Безопасность

Пароль Moon Account проверяется сервером и не хранится в JSON-файле игрового аккаунта. Для загрузки скина применяется игровой access token из Yggdrasil. Сервер сверяет UUID токена и профиля, проверяет PNG-сигнатуру, размер 64×64 и лимит 128 KiB. Другой аккаунт или offline-профиль не может заменить чужой скин.

## Развёртывание

GitHub Actions публикует Pages Function из `site-overlay/owner-flow/yggdrasil.js`, применяет миграции `0003_moon_yggdrasil.sql` и `0005_moon_skins.sql` в Cloudflare D1. Хранение скинов не зависит от R2. Путь функции: `functions/api/yggdrasil/[[path]].js`.
