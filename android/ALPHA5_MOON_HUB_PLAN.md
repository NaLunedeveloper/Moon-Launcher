# Moon Launcher Alpha 5 — Moon Hub, Catalog and fast startup

Base: `alpha4/performance-design`. Alpha 4 and its release remain unchanged.

## Product scope

Alpha 5 introduces a dedicated **Moon** area in launcher Settings. The area contains:
- Moon Account (profile, avatar, public profile, account security and linked game identities);
- Moon Catalog (community content browser and publishing entry);
- import/export tools and compatibility diagnostics;
- customization presets and appearance controls.

## Moon Account

Moon Account is both the launcher/community identity and a third-party Java Edition game account, similar in user experience to Ely.by. The launcher authenticates Moon credentials through the Moon Yggdrasil/Authlib-Injector API and stores a separate Minecraft profile UUID, access token and client token. Passwords must not be persisted in the Minecraft account JSON; existing Yggdrasil access tokens are refreshed server-side. Moon Yggdrasil accounts work in single-player and on multiplayer servers configured to trust the Moon Yggdrasil/Authlib-Injector service. They do not authenticate against Mojang/Microsoft session servers, Realms or arbitrary vanilla online-mode servers. Microsoft login remains available as a separate official account type. Offline/local profiles remain explicitly unverified and never receive owner/admin/creator privileges from their nickname.

Security requirements:
- server-side authorization for every privileged action;
- password hashing and rate limits; short-lived revocable sessions;
- account recovery that does not expose passwords;
- optional linking/unlinking of Microsoft/Minecraft identity through official flows;
- report/block/moderation and privacy controls for community profiles.

## Moon Catalog

Content types:
1. Minecraft modpacks/instances and configuration bundles;
2. resource packs and shader packs;
3. control layouts/keymaps;
4. launcher appearance/customization presets;
5. optional screenshots and documentation.

Each listing needs title, description, author, version, supported Minecraft/launcher versions, content type, file size, checksum, license/permissions, screenshots, tags, moderation status and download statistics. Uploads require authentication, file-type and size validation, malware scanning where available, checksum verification, abuse reporting and moderator review. Never execute scripts or installers from a catalog item automatically.

Publishing flow: sign in → choose type → select file → validate metadata/compatibility → upload → moderation → public listing. Downloads are verified before import and installed into an isolated staging directory; user confirms the final install.

## Import and export

Build a provider-based importer interface with preview, backup, conflict detection and rollback. Initial adapters:
- Zalith Launcher 2 (ZL2) layouts/configurations;
- Fold Craft Launcher (FCL) layouts/configurations;
- common Android Minecraft launcher formats where documented;
- Cryogenic Launcher control layouts in its current Zalith 2 JSON format. This is a layout import, not a claim that every Cryogenic Theme Studio setting has a portable export format.

Do not claim universal compatibility. Detect source format and version, show what can be imported, skip unsupported fields safely, and preserve the original files. Export to Moon's documented portable format so users can move their presets between supported launchers.

## Customization

Provide themes, accent colors, backgrounds, launcher cards, button styles, home-screen layouts and control presets. Presets can be exported/imported as versioned JSON with schema validation. Keep accessibility, text contrast and reset-to-default options.

## Fast launch and background work

A three-second Minecraft start is a **performance target, not a guarantee**. Actual launch time depends on device, Android storage, network, Minecraft version, renderer, Java runtime and whether game files are already installed.

Implement in measurable stages:
- separate game preparation from launch; pre-verify files and metadata in background;
- incremental checksum validation (only changed/missing files), cache manifests and version metadata;
- bounded parallel downloads with retry/backoff and resumable partial files;
- background WorkManager jobs with notifications and battery/network constraints;
- avoid blocking the UI thread; lazy-load catalog/profile screens;
- warm reusable launcher metadata and renderer/runtime discovery without starting the game process;
- show a clear readiness state and exact remaining work; never pretend missing game assets are ready;
- collect opt-in startup timings by phase and compare on the same device before claiming improvements.

Do not run full integrity scans on every tap. Schedule them in background and perform mandatory verification for missing, changed or suspicious files before launch. A game launch cannot safely skip required asset integrity checks.

## Implementation milestones

1. **Foundation:** branch-only work, API/data contracts, Moon Settings entry, account profile UI and importer interfaces.
2. **Catalog MVP:** authenticated listing/search/details, safe upload/download, checksums and moderation workflow.
3. **Import/export MVP:** ZL2 and FCL layout adapters; documented Moon preset format; Cryogenic/ZL2 JSON layout conversion with unsupported widgets explicitly skipped; full Theme Studio preset conversion remains separate until a documented export schema is available.
4. **Customization:** preset editor, preview, export/import and catalog integration.
5. **Startup pipeline:** background verification/download queue, incremental checks, timings and device benchmarks.
6. **Release gate:** unit/instrumentation tests, API security checks, import fixture tests, APK build and manual device testing. Publish as a separate `0.5.0-alpha1` prerelease only after checks pass.

## Acceptance criteria

- Moon Settings is separate from the existing Minecraft account controls.
- Moon Account identity is never confused with offline Minecraft profile or Microsoft identity.
- Catalog uploads/downloads are authenticated, validated, checksum-verified and moderated.
- Importers preview changes, back up originals and never overwrite silently.
- Background checks do not freeze the launcher UI and show progress/notifications.
- No unsupported promise of a universal 3-second launch; publish measured results only.
- Alpha 4 tag/release and main branch are not modified by Alpha 5 work.
