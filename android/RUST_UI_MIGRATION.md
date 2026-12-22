# Moon Launcher Rust UI migration

## Current state (0.6.12-alpha)

The launcher is not yet fully rewritten in Rust. This release adds the first
packaged ARM64 Rust UI library and routes the home-toolbar alignment calculation
through it. Android's existing Activity/View layer still owns rendering,
lifecycle, click listeners, permissions, file pickers and game-launch actions.

## Target architecture

- Rust UI core: screen state, layout, styling, animation and rendering.
- Android platform adapter: Activity lifecycle, Surface/input delivery,
  permissions, SAF, notifications and platform services.
- Existing Minecraft runtime: JVM, LWJGL, renderer libraries, account
  authentication and version-install pipeline remain compatible and are not
  rewritten as UI code.

## Migration order

1. Home: player card, playtime card, navigation and play dock.
2. Catalogs: both catalog screens, search, filters, upload and download states.
3. Accounts: Moon Account, Microsoft/Ely.by/offline profiles and skin preview.
4. Versions and installer: version list, loader selection and progress states.
5. Settings, console, dialogs and remaining fragments.

Each screen must be migrated with behavior parity and ARM64 build/device checks
before its old Android UI is removed. No screen is considered migrated merely
because a Rust source file exists or the native library is packaged.
