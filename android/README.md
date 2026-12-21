# Moon Launcher — Android

Android-лаунчер Moon Launcher для ARM64. Приложение использует фирменное оформление Moon: тёмная космическая палитра, лунная символика и фиолетово-синие акценты.

## Сборка APK

Открой GitHub → **Actions → Moon Launcher Android → Run workflow**. Workflow получает зафиксированные исходные компоненты, применяет изменения Moon Launcher, собирает Debug APK для ARM64 и проверяет наличие графических библиотек.

APK после успешной сборки:
- сохраняется как GitHub Actions Artifact;
- публикуется отдельным предварительным GitHub Release;
- автоматически появляется в списке релизов сайта.

## Alpha 11 — Liquid Glass UI

Alpha 11 carries the Liquid Glass visual refresh into the launcher: enlarged landscape home layout, frosted translucent player and statistics panels, independently configurable animated wallpaper effects, and switches for the 3D player and playtime statistics. Existing Alpha 9 play statistics are retained.

- The playtime statistics card is moved slightly upward on the home screen.
- Moon Catalog now uses the deployed API contract consistently for category filters, item metadata, publication and file downloads.
- The API accepts both the native launcher category names and the server's normalized item types, so categories no longer silently return an unfiltered list.

Alpha 11 carries the Liquid Glass visual refresh into the launcher: enlarged landscape home layout, frosted translucent player and statistics panels, independently configurable animated wallpaper effects, and switches for the 3D player and playtime statistics. Existing Alpha 9 play statistics are retained.

## Alpha 10 — Moon UI Evolution

Alpha 10 expands the landscape home layout and adds real Moon wallpaper quality controls:
- The 3D player column and playtime statistics card receive more visual space.
- Moon live wallpaper can independently enable or disable stars, ambient glow, and animated motion.
- These switches persist locally and refresh the wallpaper renderer immediately.
- Moon UI settings can independently hide or show the 3D player panel and playtime statistics card.
- Existing wallpaper enable, effect selection and intensity controls remain available.

## Alpha 9 — compact play statistics

Alpha 9 adds a compact statistics card to the right side of the horizontal Moon home screen:
- **Total playtime** is saved locally and displayed as hours and minutes.
- **Last launch** is shown in the device's local time zone as `dd.MM.yyyy · HH:mm`.
- A play session starts when the launcher hands the selected Minecraft version to the game startup flow and is added to the total when the launcher becomes visible again.
- Statistics stay on the device in private app preferences; no account or network service is required.

## Alpha 8 — Landscape Moon interface

Alpha 8 keeps the separate Moon screens in the same orientation as the main launcher:

- Moon Catalog, Moon Account and Moon Settings are locked to landscape, so entering one of these screens no longer rotates the device back into portrait.
- The catalogue reduces header, hero, search, category, status and footer spacing in landscape so the material list keeps more usable height.
- The catalogue grid adapts between one, two and three columns based on the available width.

All Alpha 7 character preview, account, Ely.by, version installer and launcher navigation features remain included.

## Alpha 7 — Moon character panel and version installer

Alpha 7 adds two interface improvements on top of the Moon navigation introduced in Alpha 6:

- The home screen has a dedicated left-side 3D Minecraft character panel. The active Minecraft nickname is shown above the character and the account provider is shown below it.
- The live preview follows account selection and refresh events. It uses the account's custom PNG skin first, then the regular Minecraft skin cache; Ely.by public skins can be fetched through the existing Ely.by Skin System adapter.
- Version setup is presented as two clear steps: select the Minecraft base version, then name the build and select compatible loaders.
- The loader choices use Moon glass-style cards with clear selected/disabled states and a prominent Install action. Existing incompatibility checks and vanilla, Fabric, Fabric API, Forge, NeoForge, OptiFine, Quilt and Quilt API installation tasks are unchanged.

The UI uses Moon's own palette and components. It borrows common usability ideas such as staged setup, prominent selection cards and clear status labels, without importing another launcher's branding or code.

## Alpha 6 — Moon Thorium-inspired UI

Alpha 6 adopts the reference layout structure while keeping Moon's own branding and colors:
- a persistent left navigation rail for Home, Versions, Mods, Controls, Folder, Run .jar, Logs and About;
- a top profile bar showing the active Minecraft account and provider, with the launcher Settings/Home toggle at the right;
- a full-stage home screen with the Moon wordmark, Moon Catalog shortcut and a wide bottom play dock containing the selected version, version settings and Launch Game;
- a second category rail inside Settings, alongside the settings content panel;
- all navigation entries connect to existing native launcher fragments or actions; the global rail does not replace the game/account/version implementations.

Moon Catalog and Moon Settings remain fully native Android screens. The previous Alpha 5 layout is replaced by this navigation and home composition.

## Alpha 5 — Moon Native UI

Alpha 5 replaces the launcher presentation with a dedicated Moon design system:
- a new Moon home screen with a branded hero panel, a visible Moon Catalog shortcut, compact tools and a redesigned play/version area;
- custom Moon surfaces, buttons, toolbar and palette across the launcher, account, settings and version screens;
- **Moon Catalog is a native Android screen**, not an embedded website or WebView. It has category filters, search, item cards, file metadata, download notifications and a Moon Account publishing flow connected directly to the Moon Catalog API;
- **Moon Settings is a native Android screen** for live-wallpaper effects, animation styles and intensity;
- the existing account, authentication, version installation, renderer and Minecraft launch mechanisms remain in place.

The native Catalog reads published items from `/api/catalog`, downloads from `/api/catalog/download`, and submits files to `/api/catalog/publish` when the API reports `upload_enabled=true`. While Cloudflare R2 is not enabled for the project, browsing and downloads remain available but publishing is shown as disabled. The native screen does not open the catalog website.

The look and navigation take familiar cues from modern Minecraft mod libraries, but use Moon's own branding, color palette and components rather than copying another launcher's assets or source.

## Moon Account

В разделе **Аккаунт** доступен самостоятельный Moon Account. Он использует логин и пароль Moon, не требует Microsoft для входа в профиль Moon и отделён от Microsoft-авторизации Minecraft.

В игровом выборе аккаунта есть отдельный тип **Moon Account** через Yggdrasil/Authlib-Injector. Он подходит для одиночной игры и серверов, настроенных на Moon Yggdrasil. Он не заменяет Microsoft/Mojang для Realms или обычных vanilla online-mode серверов.

Права владельца/администратора подтверждаются сервером. Offline-профиль с таким же именем не получает административных прав.

## Оформление Moon

- В «О программе» используется фирменная текстовая надпись **MOON LAUNCHER**, старый растровый логотип заменён.
- В разделе **Аккаунты** скин можно вращать горизонтальным движением пальца по предпросмотру.
- Прямо поверх текущих обоев лаунчера работает прозрачный анимированный слой: лунная пыль, туманность, северное сияние и метеоры.
- В **Настройки → Экспериментальные → MOON LIVE WALLPAPER** можно отключить эффекты, переключить режим и отрегулировать интенсивность. Существующий импорт собственных фоновых изображений остаётся доступен.

Анимация ограничена примерно 24 кадрами в секунду и останавливается, когда экран с ней отсоединён. Это снижает лишнюю нагрузку по сравнению с бесконечной отрисовкой на максимальной частоте.

## Скин персонажа в разделе аккаунтов

В правой панели экрана **Аккаунты** показывается объёмный предпросмотр персонажа, ник расположен над головой. Скин можно вращать горизонтальным движением пальца.

Кнопка **«Загрузить скин PNG»** открывает галерею Android. Принимается стандартный Minecraft PNG **64 × 64 px** размером до **128 KiB**. Файл сохраняется в локальном кэше и для игрового профиля Moon Account загружается на сервер с помощью Yggdrasil access token.

**С Moon Account** скин передаётся Minecraft через Yggdrasil `textures` property. Поэтому он отображается в одиночном мире и на серверах, которые настроены на Moon Yggdrasil/Authlib-Injector и используют profile properties. Сервер выдаёт PNG по URL с SHA-256-хешем, а список `skinDomains` разрешает клиенту скачать текстуру.

Для Microsoft/локальных аккаунтов файл сохраняется в кэше предпросмотра, но не публикуется в Mojang и не гарантирует отображение в игре. Microsoft/Mojang online-mode серверы и Realms не принимают токен Moon Account. Cape и официальная загрузка Microsoft-скинов не затрагиваются.

Подробности серверной совместимости — в [MOON_YGGDRASIL.md](MOON_YGGDRASIL.md).

## 3D-предпросмотр и Ely.by

В Alpha 4 правая панель **Аккаунты** использует перспективную 3D-модель игрока Minecraft: голова, корпус, обе руки и ноги имеют отдельные текстурированные грани, а второй слой скина отображается как прозрачная одежда. Модель Steve/Wide и Alex/Slim определяется по текстуре; поворот выполняется перетаскиванием пальцем, после отпускания есть короткая инерция.

Для внешнего аккаунта Ely.by лаунчер получает публичную текстуру по игровому нику через официальный [Ely.by Skin System API](https://docs.ely.by/ru/skins-system.html). Используются endpoint `/textures/{nickname}` для определения модели и `/skins/{nickname}.png` для PNG. Скин сохраняется в локальном кеше; пароль Ely.by для запроса текстуры не используется. Если пользователь загрузил собственный PNG в лаунчер, его локальный скин имеет приоритет над автоматической загрузкой.

Поддерживаются обычные текстуры Minecraft 64×64 и legacy 64×32. HD-текстуры и плащи не заявляются.

## Moon Settings и Moon Catalog

Оба раздела находятся прямо в лаунчере:

**Настройки → Экспериментальные → Moon Settings**

**Настройки → Экспериментальные → Moon Catalog**

Они открываются во встроенном интерфейсе приложения, без перехода во внешний браузер. Каталог предназначен для публикации и просмотра пользовательских сборок, ресурс-паков, шейдеров, модов, раскладок управления и JSON-пресетов. Поддерживаются импортёры совместимых раскладок из других лаунчеров; неподдерживаемые типы виджетов и событий могут быть пропущены.

Moon Account, настройки и каталог используют сервер Moon Launcher:
- Account: https://moon-launcher.pages.dev/account/
- Moon Settings: https://moon-launcher.pages.dev/moon-settings/
- Moon Catalog: https://moon-launcher.pages.dev/catalog/

## Хранилище каталога (R2)

Файлы каталога хранятся в Cloudflare R2:
- bucket: `moon-catalog-files`;
- Pages/Workers binding: `CATALOG_FILES`;
- GitHub Actions secret: `CLOUDFLARE_API_TOKEN`.

Токену нужен уровень **Account → R2 Storage: Edit**. Без этого разрешения каталог может показывать метаданные, но загрузка и скачивание файлов отключены. На последней проверенной публикации `storage_available=false`; после добавления разрешения нужно повторно запустить **Deploy Moon Launcher to Cloudflare Pages** и проверить API каталога.

## Производительность

В Alpha 2 добавлены/усилены:
- публикация неизменяемого снимка списка версий после фонового сканирования, без удержания блокировки во время чтения JSON и каталогов;
- отсутствие повторного копирования массива версий при каждом чтении;
- кэширование пользовательских иконок с ограничением размера декодируемого изображения;
- увеличенный кэш строк списка версий и отключение дорогой анимации полного списка;
- адаптивный начальный размер Java heap при сохранении выбранного пользователем максимума;
- ограничение параллельных загрузок с учётом числа CPU.

Эти изменения уменьшают лишнюю работу и конкуренцию за память/потоки. Они не являются обещанием запуска Minecraft за 3 секунды: точное время зависит от устройства, версии игры, файлов и драйвера.

## OAuth и секреты

Для Microsoft-входа необходим корректно настроенный OAuth Client ID и GitHub Actions secret `OAUTH_CLIENT_ID`. Никогда не помещай API-ключи, пароли или токены в исходный код.

## Авторство и лицензии

Moon Launcher — самостоятельный проект NaLune. Обязательные авторские уведомления, LICENSE-файлы и сведения об источниках сторонних компонентов сохранены. См. [ATTRIBUTION.md](ATTRIBUTION.md) и [RENDERER_SOURCES.md](RENDERER_SOURCES.md).


## Alpha 13 — Dual catalogs

- The Moon home screen has a dedicated **Каталог модов** entry which opens the original native Zalith download manager with Modrinth and CurseForge providers, version and loader filters, and install handling.
- **Moon Catalog** remains a separate user-submitted community library with search, category filters, downloads and admin moderation.
- While Cloudflare R2 is unavailable, users can submit HTTPS links from Modrinth, CurseForge, GitHub, MediaFire or Dropbox for moderation. Direct file uploads remain available when the R2 bucket binding is enabled.
