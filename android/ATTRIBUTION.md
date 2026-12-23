# Авторство и лицензии Android-версии Moon Launcher

## Moon Launcher

**Moon Launcher — created by NaLune.**

Авторство NaLune относится к названию Moon Launcher, его фирменному оформлению, сайту и собственным изменениям. Оно не означает авторство исходного движка запуска Minecraft или сторонних библиотек.

## Основа: Zalith Launcher 1

Android-версия Moon Launcher основана на открытом исходном коде **Zalith Launcher 1**:

- Проект: https://github.com/ZalithLauncher/ZalithLauncher
- Зафиксированная версия: **ed8a5c873b25f19d08aef5bdfc1084fd9aff836c**
- Оригинальный автор/сопровождающий: MovTery и участники ZalithLauncher.
- Лицензия: GNU General Public License v3.0 (GPL-3.0).

Moon Launcher является самостоятельной неофициальной модификацией и не одобрена разработчиками Zalith Launcher.

## Уведомления и сторонние компоненты

При распространении необходимо сохранять оригинальный файл LICENSE, авторские уведомления и лицензии компонентов, поставляемых с Zalith Launcher 1 и PojavLauncher. Это относится в том числе к runtime-файлам, нативным библиотекам, GL4ES, Mesa, VirGL, LWJGL и другим библиотекам, перечисленным в оригинальной документации.

Не удаляй лицензии и уведомления ради изменения названия или интерфейса приложения. Изменённый исходный код и распространяемые сборки должны соответствовать применимым условиям GPL-3.0.

## Распространение

Перед публикацией APK необходимо публиковать соответствующий исходный код модификаций и сохранять необходимые уведомления о лицензиях. Этот документ — памятка об авторстве, а не юридическая консультация.


## GPU benchmark

The synthetic GPU benchmark in Moon Launcher adapts the benchmark design and workload/metric approach from:

- [Star1xr/ZalithLauncher2Plus](https://github.com/Star1xr/ZalithLauncher2Plus)
- Source files: `BenchmarkGLRenderer.kt` and `RendererBenchmarkOverlay.kt`.
- The upstream project is distributed under GPL-3.0; this adaptation is kept under GPL-3.0.

The test renders a standalone OpenGL ES 2.0 scene in its own `GLSurfaceView`. It measures that test scene's frame cadence and stability. It does **not** switch Minecraft's active renderer backend and does not report Minecraft FPS or a true GL4ES/Zink backend ranking.
