# Moon Launcher — renderer sources

Moon Launcher keeps **Zalith Launcher 1** as its Android launcher base. The renderer set is a curated union of distinct implementations from the Zalith 1 and Zalith 2 source trees, with a plugin route for additional backends from FCL/Pojav-compatible projects. It is not a claim that every Android renderer ever published is bundled or works on every GPU.

## Built-in implementations in the ARM64 build

| Renderer | Implementation/source | Main native library |
|---|---|---|
| GL4ES | Zalith Launcher 1 | `libgl4es_114.so` |
| VGPU (legacy; through Minecraft 1.16.5) | FCL | `libvgpu.so` |
| VirGL | Zalith Launcher 1 | `libOSMesa_2121.so` |
| Freedreno (Adreno) | Zalith Launcher 1 | `libOSMesa_8.so` + `libvulkan_freedreno.so` driver |
| Panfrost (Mali) | Zalith Launcher 1 | `libOSMesa_2300d.so` |
| Krypton Wrapper (NG-GL4ES) | Zalith Launcher 2 | `libng_gl4es.so` |
| Kopper Zink | Zalith Launcher 2 | `libglxshim.so` + `libEGL_mesa.so` |
| MobileGlues | Zalith Launcher 2 | `libmobileglues.so` |

The previous Zalith 1 Vulkan Zink entry and Kopper Zink use the same renderer identity. Moon Launcher uses the newer Kopper Zink implementation in that slot rather than showing two duplicate Zink entries.

## Plugin compatibility

The launcher retains the Zalith/FCL V1 renderer-plugin loader and adds the FCL/Zalith Renderer Plugin V2 APK metadata format (`fclPlugin_V2`). This lets compatible separately installed plugin APKs expose their native libraries through Android's application native-library directory rather than copying every third-party renderer into Moon Launcher.

Additional projects and plugin families that can be used through a compatible plugin package include:

- **PojavLauncher ecosystem:** GL4ES, LTW and other renderer integrations documented by the Pojav project. The Android renderer guide notes that renderer support and Minecraft-version limits vary.
- **FCL built-ins:** Holy GL4ES (same GL4ES family), VGPU, Kopper Zink, Krypton Wrapper and MobileGlues. VGPU is the legacy implementation whose current FCL metadata declares compatibility only through Minecraft 1.16.5.
- **FCL renderer plugins:** ANGLE (legacy), GL4ES Plus, LTW, MobileGlues, Freedreno and Mesa-based plugin packages.
- **MobileGL Android Plugin:** DirectVulkan/Magma and DirectGLES/Espryt integrations, subject to a compatible plugin package and the device's driver support.
- **Older V1 plugin families:** including VGPU, where a working compatible ARM64 plugin is available.

The V2 adapter applies declared default values for selectable/customizable/toggleable environment entries. The full FCL V2 advanced renderer-configuration UI and preference persistence are not yet ported; some plugins may therefore run with their declared defaults only.

## Not separate renderer choices

- **Turnip** is a Vulkan driver from the Freedreno ecosystem, not a separate OpenGL renderer. Its presence does not make unsupported GPUs compatible.
- **SimpleFPEWrapper (SFPEW)** is a fixed-function OpenGL compatibility layer, not a standalone renderer.
- **Mesa version numbers** are versions/builds of the Mesa backend, not separate renderer implementations.
- **ANGLE** is available in older/plugin ecosystems but is not included as a separate built-in Moon Launcher backend in this build.

## Pinned upstream sources

- Zalith Launcher 1 base and original built-ins: [ZalithLauncher/ZalithLauncher](https://github.com/ZalithLauncher/ZalithLauncher/tree/ed8a5c873b25f19d08aef5bdfc1084fd9aff836c), commit `ed8a5c873b25f19d08aef5bdfc1084fd9aff836c`.
- Zalith Launcher 2 renderer implementations and native AARs: [ZalithLauncher/ZalithLauncher2](https://github.com/ZalithLauncher/ZalithLauncher2/tree/51ad6fb6981445d9af6f782fcb96cae70f48bc89), commit `51ad6fb6981445d9af6f782fcb96cae70f48bc89`.
- FCL renderer and plugin architecture, including the legacy VGPU native library: [FCL-Team/FoldCraftLauncher](https://github.com/FCL-Team/FoldCraftLauncher/tree/599cf8df6e7e23f029e9d038fded0d25765aca42), commit `599cf8df6e7e23f029e9d038fded0d25765aca42`.
- PojavLauncher renderer guide: [Android renderers](https://github.com/TeamPojavLauncher/teampojavlauncher.github.io/blob/main/markdown/wiki/faq/android/RENDERERS.md).
- MobileGL Android plugin source: [tfgh6/MobileGL-Android-Plugin](https://github.com/tfgh6/MobileGL-Android-Plugin).

## Compatibility and licensing

The APK produced by this workflow is ARM64. A renderer may be omitted on devices without the required Vulkan support, and a renderer can still fail on a GPU/driver combination that it does not support. Users should test each backend on the target device and Minecraft version.

Zalith launcher sources are GPL-3.0. The build keeps the upstream license/attribution files and copies the NG-GL4ES, GL4ES and ANGLE notices from the pinned Zalith 2 source tree. Renderer plugins and their native libraries retain their own licenses; only compatible, properly licensed plugin packages should be installed or redistributed.
