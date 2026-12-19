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

A fixed 3-second startup cannot be guaranteed across devices, Minecraft versions, cold starts or first downloads. The target is a warm-start path:
1. persist a verified local launch manifest;
2. check the manifest and critical launch files quickly on the launch path;
3. run full non-critical hash verification and remote metadata refresh in the background;
4. download missing/corrupt files in the background when possible;
5. require the user to relaunch if a critical runtime/library was repaired.

Never launch against missing/corrupt critical libraries to save time. First install/download cannot be counted as a 3-second launch.

## Release gate

This branch is a development/test build only. Alpha 5 is not auto-published as a GitHub Release. Release only after Android compile, API tests, importer fixtures (ZL2/FCL/Cryogenic), upload/download tests, auth tests and an on-device cold/warm launch benchmark pass.
