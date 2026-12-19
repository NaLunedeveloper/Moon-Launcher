# Moon Launcher 0.5.0-alpha1 — Moon Platform plan

This branch is the next development line after the separately published 0.4.0-alpha4.
It does not replace or rewrite Alpha 4.

## Android settings

- Adds a dedicated sixth **Moon** tab inside launcher Settings.
- Provides shortcuts to Moon Account and Moon Catalog.
- Routes the import shortcut into the Catalog's import flow.
- Keeps Microsoft Minecraft login separate from Moon Account identity.

## Moon Catalog

The Catalog is intended to host user-submitted:
- Minecraft builds and modpacks;
- resource packs, shaders and skins;
- touch-control layouts;
- launcher themes and customization presets.

Each item needs a title, description, file type, supported Minecraft versions, source launcher/format, owner, checksum, file size, download count, publication status and moderation status.

Uploads must be authenticated with Moon Account. New uploads should stay pending until validation/moderation passes. Published downloads must be streamed from object storage; do not put arbitrary binary packages into the D1 database.

## Import adapters

The import flow should offer automatic detection and manual source selection:
- Zalith Launcher 2;
- Fold Craft Launcher (FCL);
- Cryogenic Launcher;
- Moon format / generic JSON.

A safe importer must inspect archive entries, reject path traversal and oversized/uncompressed bombs, preserve the original file, convert only understood fields, and show a preview before applying a preset. Layouts and visual themes are separate preset types; importing a preset must never execute code.

## Moon Account direction

The account experience should grow toward an Ely.by-style game identity:
- public player profile and unique player ID;
- profile/skin management and visible account badge;
- linked Minecraft identities shown separately from Moon identity;
- a Yggdrasil-compatible authentication/session API before offering Moon Account as a Minecraft multiplayer authentication provider.

Moon Account's current password/session API is not itself a Yggdrasil authentication server. Do not claim compatibility with third-party Minecraft servers until the authenticate, refresh, validate, invalidate, join and hasJoined flows are implemented and tested end-to-end. Microsoft authentication remains available.

## Fast launch and background checks

A fixed 3-second startup cannot be guaranteed across devices, Minecraft versions, cold starts or first downloads.

Implemented in the Alpha 5 Android patch:
- a persistent local verification cache for files whose SHA-1 check completed successfully;
- cache entries are keyed by file path and require the expected SHA-1, file size and modification time to match;
- an unknown, modified or mismatched file always falls back to the original full SHA-1 verification/download path;
- the cache is flushed after the background download task finishes; an unreadable cache is ignored and cannot block startup.

The existing Zalith download task runs through the launcher task executor and a worker pool, so download and file verification work does not run on the Android UI thread. The selected game still waits for required missing or changed files to be ready before starting.

Next performance gates:
1. measure cold and warm starts on the same Android device and Minecraft version;
2. add a low-priority idle-time audit for cached files, without racing active game files;
3. use cached metadata and local state to reduce avoidable network round-trips before launch.

Never launch against missing/corrupt critical libraries to save time. First install/download cannot be counted as a 3-second launch. No exact three-second result is claimed until measured on-device.

## Release gate

This branch is a development/test build only. Alpha 5 is not auto-published as a GitHub Release. Release only after Android compile, API tests, importer fixtures (ZL2/FCL/Cryogenic), upload/download tests, auth tests and an on-device cold/warm launch benchmark pass.
