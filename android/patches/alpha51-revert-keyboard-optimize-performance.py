#!/usr/bin/env python3
"""Alpha 51: revert Alpha 50 keyboard UI, tune safe FPS profiles and refresh Moon GPU test."""
from pathlib import Path
import re
import sys

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java"
MAIN = JAVA / "net/kdt/pojavlaunch/MainActivity.java"
MANIFEST = MODULE / "src/main/AndroidManifest.xml"
GAME_LAYOUT = MODULE / "src/main/res/layout/activity_game.xml"
SETTINGS = JAVA / "com/movtery/zalithlauncher/setting/AllSettings.kt"
PERFORMANCE = JAVA / "com/movtery/zalithlauncher/ui/fragment/settings/MoonPerformanceSettingsFragment.kt"
VIDEO = JAVA / "com/movtery/zalithlauncher/ui/fragment/settings/VideoSettingsFragment.kt"
BENCHMARK_SOURCE = ROOT / "android/patches/alpha41/MoonRendererBenchmarkDialog.kt"
BENCHMARK_TARGET = JAVA / "com/movtery/zalithlauncher/ui/dialog/MoonRendererBenchmarkDialog.kt"
EN_STRINGS = MODULE / "src/main/res/values/strings.xml"
RU_STRINGS = MODULE / "src/main/res/values-ru/strings.xml"


def read(path: Path) -> str:
    if not path.is_file():
        raise SystemExit(f"Alpha 51 required source is missing: {path}")
    return path.read_text(encoding="utf-8")


def write(path: Path, value: str) -> None:
    path.write_text(value, encoding="utf-8")


def replace_once(source: str, old: str, new: str, label: str) -> str:
    # Check the old anchor first. The new text may be a prefix or substring of
    # the old one (for example a Kotlin expression followed by a method call).
    # Testing "new in source" first would then silently skip a required edit.
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Alpha 51: could not find {label} anchor or its replacement.")
    if count != 1:
        raise SystemExit(f"Alpha 51: expected one {label} anchor, found {count}.")
    return source.replace(old, new, 1)


def find_method_end(source: str, signature: str) -> int:
    if source.count(signature) != 1:
        raise SystemExit(f"Alpha 51: expected exactly one method: {signature}")
    start = source.index(signature)
    brace = source.index("{", start)
    depth = 0
    for index in range(brace, len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                return index + 1
    raise SystemExit(f"Alpha 51: unterminated method: {signature}")


def method_body(source: str, signature: str) -> str:
    start = source.index(signature)
    end = find_method_end(source, signature)
    return source[start:end]


def replace_method(source: str, signature: str, replacement: str) -> str:
    start = source.index(signature)
    end = find_method_end(source, signature)
    return source[:start] + replacement + source[end:]


def remove_method_with_doc(source: str, signature: str) -> str:
    method_start = source.index(signature)
    end = find_method_end(source, signature)
    doc_start = source.rfind("\n    /**", 0, method_start)
    if doc_start >= 0 and source[doc_start:method_start].strip().endswith("*/"):
        method_start = doc_start + 1
    return source[:method_start] + source[end:]


def replace_element_by_id(source: str, element_id: str, replacement: str, label: str) -> str:
    start_marker = f'        <LinearLayout\n            android:id="@+id/{element_id}"'
    start = source.find(start_marker)
    if start < 0:
        if replacement.strip() in source:
            return source
        raise SystemExit(f"Alpha 51: cannot find {label} layout.")
    end = source.find("        </LinearLayout>", start)
    if end < 0:
        raise SystemExit(f"Alpha 51: cannot find the end of {label} layout.")
    end += len("        </LinearLayout>")
    return source[:start] + replacement + source[end:]


def set_string_resource(path: Path, name: str, value: str) -> None:
    source = read(path)
    pattern = re.compile(
        rf'(<string\s+name="{re.escape(name)}"[^>]*>)(.*?)(</string>)',
        re.DOTALL
    )
    escaped = value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    updated, count = pattern.subn(lambda m: m.group(1) + escaped + m.group(3), source, count=1)
    if count != 1:
        raise SystemExit(f"Alpha 51: missing string resource {name} in {path}.")
    write(path, updated)


def replace_section(source: str, start_marker: str, end_marker: str, replacement: str, label: str) -> str:
    start = source.find(start_marker)
    end = source.find(end_marker, start + len(start_marker)) if start >= 0 else -1
    if start < 0 or end < 0:
        if replacement.strip() in source:
            return source
        raise SystemExit(f"Alpha 51: cannot locate {label} section.")
    return source[:start] + replacement + source[end:]


def revert_keyboard_ui() -> None:
    main = read(MAIN)
    original_callback = r'''    public void onGlobalLayout() {
        Rect rect = new Rect();
        View decorView = getWindow().getDecorView();
        decorView.getWindowVisibleDisplayFrame(rect);

        int screenHeight = decorView.getHeight();
        if (screenHeight * 2 / 3 > rect.bottom) {
            if (!isKeyboardVisible) {
                binding.mainTouchCharInput.addTextChangedListener(mInputWatcher);
                setInputPreview(true);
            }
            isKeyboardVisible = true;
        } else if (isKeyboardVisible) {
            binding.mainTouchCharInput.removeTextChangedListener(mInputWatcher);
            setInputPreview(false);
            isKeyboardVisible = false;
        }
    }'''

    method_index = main.index("    public void onGlobalLayout()")
    prefix = main[:method_index].splitlines()
    if not prefix or prefix[-1].strip() != "@Override":
        raise SystemExit("Alpha 51: onGlobalLayout() must retain its original @Override.")
    if len(prefix) > 1 and prefix[-2].strip() == "@Override":
        raise SystemExit("Alpha 51: duplicate @Override found before onGlobalLayout().")

    main = replace_method(main, "    public void onGlobalLayout()", original_callback)
    main = remove_method_with_doc(main, "    private void prepareWindowForSoftKeyboard()")
    main = remove_method_with_doc(main, "    private void restoreImmersiveWindow()")
    main = main.replace("    private int mKeyboardReferenceHeight = 0;\n", "")
    write(MAIN, main)

    manifest = read(MANIFEST)
    main_activity_name = 'android:name="net.kdt.pojavlaunch.MainActivity"'
    name_index = manifest.find(main_activity_name)
    if name_index < 0:
        raise SystemExit("Alpha 51: MainActivity manifest entry was not found.")
    activity_start = manifest.rfind("<activity", 0, name_index)
    activity_close = manifest.find("/>", name_index)
    if activity_start < 0 or activity_close < 0:
        raise SystemExit("Alpha 51: MainActivity manifest entry is malformed.")
    activity_close += 2
    main_activity_block = manifest[activity_start:activity_close]
    adjust_resize_anchor = '\n            android:windowSoftInputMode="adjustResize"'
    if adjust_resize_anchor in main_activity_block:
        if main_activity_block.count(adjust_resize_anchor) != 1:
            raise SystemExit("Alpha 51: expected one Alpha 50 adjustResize setting on MainActivity.")
        main_activity_block = main_activity_block.replace(adjust_resize_anchor, "", 1)
    elif 'android:windowSoftInputMode="adjustResize"' in main_activity_block:
        raise SystemExit("Alpha 51: found an unexpected adjustResize declaration on MainActivity.")
    # Keep adjustResize on the normal launcher activity; revert only the game Activity.
    manifest = manifest[:activity_start] + main_activity_block + manifest[activity_close:]
    write(MANIFEST, manifest)

    original_preview = '''        <LinearLayout
            android:id="@+id/input_preview_layout"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:layout_gravity="center_horizontal"
            android:background="@drawable/background_card"
            android:orientation="vertical"
            android:paddingHorizontal="@dimen/_8sdp"
            android:paddingVertical="@dimen/_4sdp"
            android:visibility="gone">

            <TextView
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_gravity="start"
                android:text="@string/input_preview_tip"
                android:textSize="@dimen/_9sdp"/>

            <TextView
                android:id="@+id/input_preview"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_gravity="center_horizontal"/>

        </LinearLayout>'''
    game_layout = replace_element_by_id(read(GAME_LAYOUT), "input_preview_layout",
                                        original_preview, "chat input preview")
    write(GAME_LAYOUT, game_layout)

    settings = read(SETTINGS)
    settings = replace_once(
        settings,
        'val gameMenuLocation = StringSettingUnit("gameMenuLocation", "top_or_center")',
        'val gameMenuLocation = StringSettingUnit("gameMenuLocation", "center")',
        "restore centered floating menu default"
    )
    write(SETTINGS, settings)

    main = read(MAIN)
    manifest = read(MANIFEST)
    game_layout = read(GAME_LAYOUT)
    settings = read(SETTINGS)
    callback = method_body(main, "public void onGlobalLayout()")
    name_index = manifest.find('android:name="net.kdt.pojavlaunch.MainActivity"')
    activity_start = manifest.rfind("<activity", 0, name_index)
    activity_close = manifest.find("/>", name_index) + 2
    main_activity_block = manifest[activity_start:activity_close]
    assert "mKeyboardReferenceHeight" not in main
    assert "prepareWindowForSoftKeyboard" not in main
    assert "restoreImmersiveWindow" not in main
    assert 'android:windowSoftInputMode="adjustResize"' not in main_activity_block
    assert 'android:layout_gravity="center_horizontal"' in game_layout
    assert 'android:layout_gravity="bottom"' not in callback
    assert 'StringSettingUnit("gameMenuLocation", "center")' in settings
    assert "binding.mainTouchCharInput.addTextChangedListener(mInputWatcher);" in callback
    print("Alpha 51: the Alpha 50 keyboard viewport changes are reverted to the original Zalith/Moon behavior.")


def optimize_performance_profiles() -> None:
    source = read(PERFORMANCE)

    source = replace_once(
        source,
        "import net.kdt.pojavlaunch.prefs.LauncherPreferences\n",
        "import net.kdt.pojavlaunch.prefs.LauncherPreferences\nimport kotlin.math.roundToInt\n",
        "display refresh rate import"
    )

    old_profiles = '''    private val profiles = listOf(
        Profile("fps", "Максимум FPS", "Минимум тяжёлых эффектов и меньшее разрешение для слабых устройств.", 5, 4, 120, 2, 70),
        Profile("balanced", "Баланс", "Плавная игра без чрезмерной нагрузки на процессор и видеоядро.", 8, 5, 60, 1, 85),
        Profile("quality", "Качество", "Более высокая дальность прорисовки и чёткая картинка.", 12, 8, 90, 0, 100)
    )'''
    new_profiles = '''    private val profiles = listOf(
        Profile("fps", "Высокий и стабильный FPS", "Умеренная дальность, минимум частиц и масштаб 80%. Частота кадров ограничивается частотой экрана.", 6, 4, 120, 2, 80),
        Profile("balanced", "Стабильный баланс", "Ровная нагрузка на процессор и GPU для длительной игры.", 8, 5, 60, 1, 90),
        Profile("quality", "Качество", "Повышенная дальность и полный масштаб изображения. Требует более мощного устройства.", 12, 8, 60, 0, 100)
    )'''
    source = replace_once(source, old_profiles, new_profiles, "performance profile values")

    old_auto = '''        val deviceRam = Tools.getTotalDeviceMemory(requireContext())
        val autoProfile = when {
            deviceRam < 3072 -> profiles[0]
            deviceRam < 6144 -> profiles[1]
            else -> profiles[2]
        }'''
    new_auto = '''        val deviceRam = Tools.getTotalDeviceMemory(requireContext())
        val activityManager = requireContext().getSystemService(Context.ACTIVITY_SERVICE) as? android.app.ActivityManager
        val lowRamDevice = activityManager?.isLowRamDevice == true
        // RAM alone does not prove that the GPU is fast. Auto mode therefore
        // chooses a safe balanced profile unless the device is memory-constrained.
        val autoProfile = if (lowRamDevice || deviceRam < 3072) profiles[0] else profiles[1]'''
    source = replace_once(source, old_auto, new_auto, "safe auto profile selection")

    display_rate = '''    @Suppress("DEPRECATION")
    private fun displayRefreshLimit(): Int = runCatching {
        requireActivity().windowManager.defaultDisplay.refreshRate
            .roundToInt()
            .coerceIn(60, 120)
    }.getOrDefault(60)

'''
    if "private fun displayRefreshLimit()" not in source:
        source = replace_once(source, "    private fun applyProfile(profile: Profile) {",
                              display_rate + "    private fun applyProfile(profile: Profile) {",
                              "insert refresh-rate-aware FPS cap")

    apply_profile = '''    private fun applyProfile(profile: Profile) {
        captureOriginalSettings()

        val tunedProfile = profile.copy(
            maxFps = profile.maxFps.coerceAtMost(displayRefreshLimit())
        )
        AllSettings.moonPerformanceProfile.put(profile.id).save()
        AllSettings.resolutionRatio.put(tunedProfile.resolution).save()
        // Android sustained-performance mode favors a stable long session over
        // a short burst followed by thermal throttling. It is applied on next launch.
        AllSettings.sustainedPerformance.put(true).save()

        val recommendedRam = LauncherPreferences.findBestRAMAllocation(requireContext())
        AllSettings.ramAllocation.value.put(recommendedRam).save()

        val updated = updateInstalledGameOptions(tunedProfile)
        Toast.makeText(
            requireContext(),
            getString(R.string.moon_performance_applied, updated, tunedProfile.resolution, recommendedRam),
            Toast.LENGTH_LONG
        ).show()
    }'''
    source = replace_method(source, "    private fun applyProfile(profile: Profile)", apply_profile)

    update_options = '''    private fun updateInstalledGameOptions(profile: Profile): Int {
        var updated = 0
        val changes = linkedMapOf(
            "renderDistance" to profile.renderDistance.toString(),
            "simulationDistance" to profile.simulationDistance.toString(),
            "maxFps" to profile.maxFps.toString(),
            "particles" to profile.particles.toString(),
            "entityShadows" to if (profile.id == "quality") "true" else "false"
        )

        gameDirectories().forEach { directory ->
            val optionsFile = File(directory, "options.txt")
            if (!optionsFile.isFile) return@forEach

            val backup = File(directory, "options.txt.moon-backup")
            if (!backup.exists()) {
                val backupCreated = runCatching {
                    optionsFile.copyTo(backup, overwrite = false)
                    backup.isFile
                }.getOrDefault(false)
                if (!backupCreated) return@forEach
            }

            val temporaryFile = File(directory, "options.txt.moon-tmp")
            runCatching {
                // Replace only the keys managed by Moon. Keep comments, unknown
                // options, ordering and other version-specific entries untouched.
                val originalLines = optionsFile.readLines()
                val replacedKeys = HashSet<String>()
                val updatedLines = ArrayList<String>(originalLines.size + changes.size)

                originalLines.forEach { line ->
                    val separator = line.indexOf(':')
                    if (separator <= 0) {
                        updatedLines.add(line)
                    } else {
                        val key = line.substring(0, separator)
                        val replacement = changes[key]
                        if (replacement != null) {
                            updatedLines.add("$key:$replacement")
                            replacedKeys.add(key)
                        } else {
                            updatedLines.add(line)
                        }
                    }
                }

                changes.forEach { (key, value) ->
                    if (replacedKeys.add(key)) updatedLines.add("$key:$value")
                }

                temporaryFile.writeText(updatedLines.joinToString("\\n", postfix = "\\n"))
                if (!temporaryFile.renameTo(optionsFile)) {
                    temporaryFile.copyTo(optionsFile, overwrite = true)
                    temporaryFile.delete()
                }
                updated++
            }.onFailure {
                temporaryFile.delete()
            }
        }
        return updated
    }'''
    source = replace_method(source, "    private fun updateInstalledGameOptions(profile: Profile)", update_options)
    write(PERFORMANCE, source)

    set_string_resource(
        EN_STRINGS,
        "moon_performance_description",
        "Choose a profile for smooth frame pacing, image quality, heat and memory usage. Game options apply after Minecraft restarts."
    )
    set_string_resource(
        RU_STRINGS,
        "moon_performance_description",
        "Выбери профиль для ровного FPS, качества изображения, нагрева и расхода памяти. Игровые параметры применятся после перезапуска Minecraft."
    )
    set_string_resource(
        EN_STRINGS,
        "moon_performance_applied",
        "Updated options in %1$d game folders. Render scale: %2$d%%. RAM: %3$d MB. Restart Minecraft to apply the game options."
    )
    set_string_resource(
        RU_STRINGS,
        "moon_performance_applied",
        "Обновлено папок Minecraft: %1$d. Масштаб: %2$d%%. ОЗУ: %3$d МБ. Перезапусти Minecraft для применения игровых параметров."
    )

    checked = read(PERFORMANCE)
    for marker in (
        "private fun displayRefreshLimit()",
        "profile.maxFps.coerceAtMost(displayRefreshLimit())",
        "AllSettings.sustainedPerformance.put(true).save()",
        "val lowRamDevice = activityManager?.isLowRamDevice == true",
        "val replacedKeys = HashSet<String>()",
        'val temporaryFile = File(directory, "options.txt.moon-tmp")',
    ):
        if marker not in checked:
            raise SystemExit(f"Alpha 51 performance verification failed: missing {marker!r}")
    if "AllSettings.forceVsync.put(false)" in checked or "AllSettings.vsyncInZink.put(false)" in checked:
        raise SystemExit("Alpha 51: performance profiles must not override renderer-specific VSync choices.")
    if "AllSettings.gameMenuShowFPS.put(true)" in checked:
        raise SystemExit("Alpha 51: performance profiles must not enable an always-running FPS overlay.")
    print("Alpha 51: auto mode no longer assumes high RAM means a fast GPU; FPS caps follow the screen refresh rate.")
    print("Alpha 51: options.txt updates preserve unrelated lines and use a temporary file before replacement.")


def redesign_gpu_benchmark() -> None:
    source = read(BENCHMARK_SOURCE)
    target = read(BENCHMARK_TARGET)

    def update_benchmark(code: str) -> str:
        # Moon's dark navy, violet and blue palette.
        palette = {
            "0xFF09080B": "0xFF080B18",
            "0xFF46362D": "0xFF151B32",
            "0xFF654B3D": "0xFF273456",
            "0xFFFFB88F": "0xFF9B7CFF",
            "0xFFF4E7E0": "0xFFF4F2FF",
            "0xFFAA958B": "0xFFA8B5D8",
            "0x665F4A3F": "0x665D6FA3",
            "0xFF4A2C1F": "0xFF17132B",
            "0xFF776158": "0xFF6574B5",
            "0xFF775F53": "0xFF6574B5",
            "0xD908070B": "0xE8080B18",
            "0xFFE9DAD2": "0xFFDCE4FF",
        }
        for old, new in palette.items():
            code = code.replace(old, new)

        code = replace_once(
            code,
            '''        fun panelBackground(): GradientDrawable = GradientDrawable().apply {
            setColor(PANEL)
            cornerRadius = dp(15).toFloat()
        }''',
            '''        fun panelBackground(): GradientDrawable = GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(PANEL, 0xFF10172B.toInt())
        ).apply {
            cornerRadius = dp(18).toFloat()
            setStroke(dp(1), 0x886F7DFF.toInt())
        }''',
            "Moon gradient benchmark panels"
        )
        code = replace_once(
            code,
            '''                    if (primary) setColor(ACCENT) else {
                        setColor(Color.TRANSPARENT)
                        setStroke(dp(1), 0xFF6574B5.toInt())
                    }''',
            '''                    if (primary) {
                        colors = intArrayOf(0xFF9276FF.toInt(), 0xFF557DFF.toInt())
                        orientation = GradientDrawable.Orientation.LEFT_RIGHT
                        setStroke(dp(1), 0xFFB2A4FF.toInt())
                    } else {
                        setColor(Color.TRANSPARENT)
                        setStroke(dp(1), 0xFF6574B5.toInt())
                    }''',
            "Moon gradient benchmark action buttons"
        )
        code = replace_once(
            code,
            'text(label, 14f, if (primary) 0xFF17132B.toInt() else WHITE, true)',
            'text(label, 14f, WHITE, true)',
            "white button labels"
        )
        code = replace_once(
            code,
            '''        overlay.addView(text("GPU Benchmark", 22f, Color.WHITE, true).apply {
            gravity = Gravity.CENTER
        }, LinearLayout.LayoutParams(-1, dp(44)))''',
            '''        overlay.addView(text("MOON  ·  ТЕСТ GPU", 20f, ACCENT, true).apply {
            gravity = Gravity.CENTER
        }, LinearLayout.LayoutParams(-1, dp(44)))''',
            "Moon GPU benchmark heading"
        )

        code = replace_once(
            code,
            "        val available = renderers.distinctBy { it.getUniqueIdentifier() }\n        val selected = ArrayList<RendererInterface>().apply { addAll(available) }",
            '        // This is a standalone GLES2 workload, not a test of Minecraft renderer plugins.\n        val selected = listOf("GPU · OpenGL ES 2.0")',
            "remove misleading renderer comparison selection"
        )

        selection = r'''        showSelection = {
            running = false
            removeSurface()
            overlay.background = ColorDrawable(BG)
            body.removeAllViews()
            actions.removeAllViews()

            val card = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(20), dp(20), dp(20), dp(20))
                background = panelBackground()
            }
            card.addView(text("ПРОВЕРКА ГРАФИКИ", 18f, WHITE, true))
            card.addView(text(
                "15 секунд измерений после короткого прогрева GPU",
                13f, ACCENT, true
            ).apply {
                setPadding(0, dp(8), 0, dp(16))
            })
            card.addView(divider(), LinearLayout.LayoutParams(-1, dp(1)).apply {
                bottomMargin = dp(14)
            })
            card.addView(text("Что измеряется", 14f, WHITE, true))
            card.addView(text(
                "Средняя частота кадров, 1% low, P99 и стабильность времени кадра в отдельном GLES2-тесте.",
                12f, MUTED
            ).apply {
                setPadding(0, dp(6), 0, dp(16))
                setLineSpacing(0f, 1.08f)
            })
            card.addView(text("Важно", 14f, WHITE, true))
            card.addView(text(
                "Тест не запускает Minecraft и не переключает игровой рендерер. Результат показывает только поведение отдельной графической нагрузки, а не FPS в твоём мире.",
                12f, MUTED
            ).apply {
                setPadding(0, dp(6), 0, dp(8))
                setLineSpacing(0f, 1.08f)
            })
            body.addView(card, FrameLayout.LayoutParams(-1, -1))
            addPrimaryAndSecondary(
                "Начать тест", {
                    results.clear()
                    currentIndex = 0
                    running = true
                    startCurrentRenderer()
                },
                "Закрыть", { dialog.dismiss() }
            )
        }'''
        code = replace_section(
            code,
            "        showSelection = {",
            "\n\n        showRunning = {",
            selection,
            "GPU benchmark selection"
        )

        code = replace_once(
            code,
            "val rendererName = selected.getOrNull(currentIndex)?.getRendererName().orEmpty()",
            "val rendererName = selected.getOrNull(currentIndex).orEmpty()",
            "single GLES2 test label in progress view"
        )
        code = replace_once(
            code,
            '(currentIndex + 1).toString() + " of " + selected.size',
            '(currentIndex + 1).toString() + " из " + selected.size',
            "Russian benchmark progress count"
        )
        code = replace_once(
            code,
            'remainingText?.text = "Benchmarking... " + remaining + "s remaining"',
            'remainingText?.text = "Осталось: " + remaining + " с"',
            "Russian benchmark remaining time"
        )
        code = replace_once(
            code,
            'card.addView(text("Benchmarking: " + rendererName, 17f, WHITE, true).apply {',
            'card.addView(text("Тестирование · " + rendererName, 17f, WHITE, true).apply {',
            "Russian benchmark running title"
        )
        code = replace_once(
            code,
            '            val remaining = text("Benchmarking... 15s remaining", 16f, WHITE).apply {',
            '            val remaining = text("Подготовка GPU...", 16f, WHITE).apply {',
            "Russian benchmark warmup status"
        )
        code = replace_once(
            code,
            '''            card.addView(text(
                "Tests raw GLES draw-call throughput (500 quads × 15 s). " +
                    "The test does not launch Minecraft or switch its renderer backend.",
                11f, MUTED
            ).apply {''',
            '''            card.addView(text(
                "Отдельная нагрузка OpenGL ES 2.0 · 500 простых объектов. Игровой FPS не измеряется.",
                11f, MUTED
            ).apply {''',
            "honest benchmark workload note"
        )
        code = replace_once(
            code,
            'actions.addView(action("Cancel", true) {',
            'actions.addView(action("Отмена", true) {',
            "Russian benchmark cancel action"
        )
        code = replace_once(
            code,
            'resultContent.addView(text("Comparison Results", 17f, WHITE, true))',
            'resultContent.addView(text("РЕЗУЛЬТАТЫ ТЕСТА", 17f, WHITE, true))',
            "Russian benchmark results title"
        )
        code = replace_once(
            code,
            'top.addView(text("Score: " + run.result.score, 14f, ACCENT, true))',
            'top.addView(text("Индекс: " + run.result.score, 14f, ACCENT, true))',
            "Russian benchmark score"
        )
        code = replace_once(
            code,
            'addTableRow("Renderer", "Avg", "Min", "P99", "Stab%", true)',
            'addTableRow("Тест", "Средний", "1% low", "P99", "Ровность", true)',
            "Russian benchmark metrics header"
        )
        code = replace_once(
            code,
            'run.result.minFps.toString(),',
            'run.result.onePercentLowFps.toString(),',
            "1 percent low result column"
        )
        code = replace_once(
            code,
            '''            resultContent.addView(text(
                "Tests raw GLES draw-call throughput (500 quads × 15 s). " +
                    "Results describe the standalone GLES test workload, not Minecraft FPS or " +
                    "a per-backend Minecraft comparison.",
                11f, MUTED
            ).apply {''',
            '''            resultContent.addView(text(
                "Метрики получены в отдельном GLES2-тесте. Они не являются FPS Minecraft и не позволяют выбрать лучший игровой рендерер.",
                11f, MUTED
            ).apply {''',
            "clear benchmark result disclaimer"
        )
        code = replace_once(code, '"Run Again", { showSelection() },', '"Повторить", { showSelection() },',
                            "Russian benchmark repeat action")
        code = replace_once(code, '"Close", { dialog.dismiss() }', '"Закрыть", { dialog.dismiss() }',
                            "Russian benchmark close action")
        code = replace_once(
            code,
            'card.addView(text("Benchmark failed", 18f, WHITE, true).apply {',
            'card.addView(text("Не удалось выполнить тест", 18f, WHITE, true).apply {',
            "Russian benchmark failure heading"
        )
        code = replace_once(
            code,
            'actions.addView(action("Close", true) { dialog.dismiss() },',
            'actions.addView(action("Закрыть", true) { dialog.dismiss() },',
            "Russian benchmark failure close"
        )
        code = replace_once(
            code,
            "val rendererName = selected[currentIndex].getRendererName()",
            "val rendererName = selected[currentIndex]",
            "single GLES2 test renderer name"
        )

        code = replace_once(
            code,
            "    private const val DURATION_MS = 15_000L",
            "    private const val WARMUP_MS = 1_500L\n    private const val DURATION_MS = 15_000L",
            "benchmark warmup duration"
        )
        code = replace_once(
            code,
            "        val minFps: Int,",
            "        val onePercentLowFps: Int,",
            "rename minimum FPS metric to one-percent low"
        )
        code = replace_once(
            code,
            "        private val frameTimes = ArrayList<Long>(1200)\n        private var startNanos = 0L\n        private var lastNanos = 0L",
            "        private val frameTimes = ArrayList<Long>(2400)\n        private var warmupStartNanos = 0L\n        private var measurementStartNanos = 0L\n        private var lastNanos = 0L",
            "warmup and frame sample state"
        )
        code = replace_once(
            code,
            "                startNanos = 0L\n                lastNanos = 0L",
            "                warmupStartNanos = 0L\n                measurementStartNanos = 0L\n                lastNanos = 0L",
            "reset warmup sample state"
        )
        frame_block = '''            val now = System.nanoTime()
            if (startNanos == 0L) {
                startNanos = now
                lastNanos = now
            } else {
                frameTimes.add((now - lastNanos).coerceAtLeast(1L))
                lastNanos = now
            }

            val elapsedMs = (now - startNanos) / 1_000_000L
            val remainingMs = (durationMs - elapsedMs).coerceAtLeast(0L)
            val remainingSeconds = (remainingMs / 1000.0).roundToInt()
                .coerceIn(0, (durationMs / 1000L).toInt())
            if (remainingSeconds != lastProgressSecond) {
                lastProgressSecond = remainingSeconds
                main.post { if (!done) onProgress(remainingSeconds) }
            }

            if (elapsedMs >= durationMs && frameTimes.size > 20) {'''
        frame_replacement = '''            val now = System.nanoTime()
            if (warmupStartNanos == 0L) {
                warmupStartNanos = now
                lastNanos = now
            }

            // Ignore shader/cache and first-frame startup costs. The displayed
            // 15-second score starts only after the short warm-up has completed.
            val warmupElapsedMs = (now - warmupStartNanos) / 1_000_000L
            if (warmupElapsedMs >= WARMUP_MS) {
                if (measurementStartNanos == 0L) {
                    measurementStartNanos = now
                    lastNanos = now
                    lastProgressSecond = -1
                } else {
                    frameTimes.add((now - lastNanos).coerceAtLeast(1L))
                    lastNanos = now
                }
            }

            val elapsedMs = if (measurementStartNanos == 0L) 0L
                else (now - measurementStartNanos) / 1_000_000L
            val remainingMs = (durationMs - elapsedMs).coerceAtLeast(0L)
            val remainingSeconds = (remainingMs / 1000.0).roundToInt()
                .coerceIn(0, (durationMs / 1000L).toInt())
            if (measurementStartNanos != 0L && remainingSeconds != lastProgressSecond) {
                lastProgressSecond = remainingSeconds
                main.post { if (!done) onProgress(remainingSeconds) }
            }

            if (measurementStartNanos != 0L && elapsedMs >= durationMs && frameTimes.size > 20) {'''
        code = replace_once(code, frame_block, frame_replacement, "exclude initial GLES warmup from frame samples")

        compute = '''        private fun computeResult(): Result {
            val milliseconds = frameTimes.map { it / 1_000_000.0 }
                .filter { it > 0.0 }
                .sorted()
            if (milliseconds.isEmpty()) return Result(0, 0, 0, 0, 0, 0)

            val averageMs = milliseconds.average().coerceAtLeast(0.001)
            val maxMs = milliseconds.last().coerceAtLeast(0.001)
            val p99Index = ((milliseconds.size - 1) * 0.99).roundToInt()
                .coerceIn(0, milliseconds.lastIndex)
            val p99Ms = milliseconds[p99Index].coerceAtLeast(0.001)

            val averageFps = (1000.0 / averageMs).roundToInt()
            val minimumFps = (1000.0 / maxMs).roundToInt()
            val p99Fps = (1000.0 / p99Ms).roundToInt()
            val stability = ((minimumFps.toDouble() / averageFps.coerceAtLeast(1)) * 100.0)
                .roundToInt().coerceIn(0, 100)
            val score = (averageFps * stability / 100.0).roundToInt()
            return Result(averageFps, minimumFps, p99Fps, stability, score, milliseconds.size)
        }'''
        compute_replacement = '''        private fun computeResult(): Result {
            val milliseconds = frameTimes.map { it / 1_000_000.0 }
                .filter { it > 0.0 }
                .sorted()
            if (milliseconds.isEmpty()) return Result(0, 0, 0, 0, 0, 0)

            val averageMs = milliseconds.average().coerceAtLeast(0.001)
            val slowSampleCount = (milliseconds.size * 0.01).roundToInt()
                .coerceAtLeast(1)
            val onePercentLowMs = milliseconds.takeLast(slowSampleCount).average()
                .coerceAtLeast(0.001)
            val p99Index = ((milliseconds.size - 1) * 0.99).roundToInt()
                .coerceIn(0, milliseconds.lastIndex)
            val p99Ms = milliseconds[p99Index].coerceAtLeast(0.001)

            val averageFps = (1000.0 / averageMs).roundToInt()
            val onePercentLowFps = (1000.0 / onePercentLowMs).roundToInt()
            val p99Fps = (1000.0 / p99Ms).roundToInt()
            val stability = ((p99Fps.toDouble() / averageFps.coerceAtLeast(1)) * 100.0)
                .roundToInt().coerceIn(0, 100)
            val score = (averageFps * stability / 100.0).roundToInt()
            return Result(averageFps, onePercentLowFps, p99Fps, stability, score, milliseconds.size)
        }'''
        code = replace_once(code, compute, compute_replacement, "robust average and 1 percent low metrics")

        # Keep the test description explicit about what is and is not measured.
        code = replace_once(
            code,
            "    private const val MAX_PROGRESS = 1000",
            "    private const val MAX_PROGRESS = 1000",
            "benchmark progress constant"
        )
        if "Select Renderers to Compare" in code or "selected.size == available.size" in code:
            raise SystemExit("Alpha 51 benchmark verification failed: misleading renderer picker remains.")
        if "getRendererName()" in code:
            raise SystemExit("Alpha 51 benchmark verification failed: synthetic test still labels backend renderers.")
        if "startNanos" in code or "minimumFps" in code or "minFps" in code:
            raise SystemExit("Alpha 51 benchmark verification failed: old timing/metric names remain.")
        if "WARMUP_MS" not in code or "onePercentLowFps" not in code:
            raise SystemExit("Alpha 51 benchmark verification failed: warmup or 1% low metric is missing.")
        return code

    updated_source = update_benchmark(source)
    updated_target = update_benchmark(target)
    write(BENCHMARK_SOURCE, updated_source)
    write(BENCHMARK_TARGET, updated_target)

    video = read(VIDEO)
    video = replace_once(
        video,
        'text = "15 секунд · FPS · стабильность · индекс"',
        'text = "GLES2 · средний FPS · 1% low · стабильность"',
        "Moon benchmark subtitle"
    )
    write(VIDEO, video)

    print("Alpha 51: benchmark uses Moon's navy/violet/blue visual system and Russian labels.")
    print("Alpha 51: misleading per-renderer comparison is removed; the standalone GLES2 workload is described honestly.")
    print("Alpha 51: a warm-up is excluded and results report average FPS, 1% low and P99 stability.")


def verify_all() -> None:
    main_source = read(MAIN)
    performance = read(PERFORMANCE)
    benchmark = read(BENCHMARK_TARGET)
    manifest = read(MANIFEST)
    main_activity_name = 'android:name="net.kdt.pojavlaunch.MainActivity"'
    name_index = manifest.find(main_activity_name)
    activity_start = manifest.rfind("<activity", 0, name_index)
    activity_close = manifest.find("/>", name_index) + 2
    main_activity_block = manifest[activity_start:activity_close]
    assert 'android:windowSoftInputMode="adjustResize"' not in main_activity_block
    assert "mKeyboardReferenceHeight" not in main_source
    assert "profile.maxFps.coerceAtMost(displayRefreshLimit())" in performance
    assert "temporaryFile.writeText(updatedLines.joinToString" in performance
    assert "0xFF151B32" in benchmark and "0xFF9B7CFF" in benchmark
    assert "Тестирование" in benchmark and "1% low" in benchmark
    assert "не являются FPS Minecraft" in benchmark
    print("Alpha 51: keyboard, performance profiles and Moon benchmark checks passed.")


def main(stage: str = "all") -> None:
    if stage not in ("all", "keyboard", "performance", "benchmark", "verify"):
        raise SystemExit(f"Alpha 51: unknown stage {stage!r}.")
    if stage in ("all", "keyboard"):
        revert_keyboard_ui()
    if stage in ("all", "performance"):
        optimize_performance_profiles()
    if stage in ("all", "benchmark"):
        redesign_gpu_benchmark()
    if stage in ("all", "verify"):
        verify_all()


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "all")
