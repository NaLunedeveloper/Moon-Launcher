# Moon Launcher 0.4.0-alpha4 — performance & visual refresh

## Scope

Alpha 4 is a focused quality release after alpha 3. It should improve the launcher experience without removing Zalith 1 functionality, renderer choices, Moon Account, or the existing Minecraft account flows.

## Visual direction

- One Moon design system across the website and Android app: near-black navy surfaces, restrained violet/blue accents, readable neutral text, consistent borders and radii.
- Rebuild the launcher home screen as a clear dashboard: brand/header, selected Minecraft version, primary Play action, and secondary tools.
- Restyle account, settings, downloads, version manager, dialogs, and admin/Moon Account surfaces so they feel like one product.
- Preserve compact-landscape usability: no clipped controls, no forced vertical scrolling for primary actions, and comfortable touch targets.
- Use subtle transitions and avoid decorative motion that competes with the Play action.

## Performance work

Do not claim performance gains until they are measured on the same device and Minecraft version. Capture an alpha 3 baseline first:
- Cold launch to interactive home screen.
- Warm launch to interactive home screen.
- Time to open account and version manager.
- Idle RAM after home screen settles.
- Peak RAM during version installation and game startup.
- Main-thread stalls, dropped frames, and crash/ANR logs.
- APK size and installed size.

Then profile and address the largest measured costs in order:
1. Main-thread disk/network work and repeated account/profile reads.
2. Duplicate image decoding, oversized bitmaps, and avoidable view/layout work.
3. Repeated parsing of version metadata and configuration.
4. Unnecessary startup initialization and work performed before the home screen is usable.
5. Native renderer/game memory issues only where traces identify an actionable launcher-side cause.

## Acceptance checks

- Existing account types (Microsoft, third-party, Local/offline) remain available.
- Moon Account login remains independent of Microsoft login.
- Admin privileges remain server-verified; offline names never prove ownership.
- All existing renderer entries and ARM64 native libraries remain present.
- No removed buttons, binding IDs, or Minecraft management actions.
- Build and install test passes on ARM64; cold/warm launch and memory numbers are recorded against alpha 3.

## Current branch work

The first Alpha 4 UI pass introduces shared home/menu surfaces and tighter menu spacing while preserving existing view IDs and actions. Performance changes remain measurement-led; no unverified RAM or FPS claims are included.
