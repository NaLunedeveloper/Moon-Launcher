#!/usr/bin/env python3
"""Alpha 42: Russian-first Moon settings, Moon Theme page and MobileGlues controls."""
from pathlib import Path
import re

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher"
RES = MODULE / "src/main/res"


def read(path: Path) -> str:
    if not path.is_file():
        raise FileNotFoundError(path)
    return path.read_text(encoding="utf-8")


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count == 0 and new in text:
        return text
    if count != 1:
        raise SystemExit(f"{label}: expected exactly one anchor, found {count}")
    return text.replace(old, new, 1)


def add_strings(path: Path, entries: dict[str, str]) -> None:
    text = read(path)
    for name, value in entries.items():
        pattern = rf'<string\s+name="{re.escape(name)}"[^>]*>[\s\S]*?</string>'
        if re.search(pattern, text):
            continue
        closing = text.rfind("</resources>")
        if closing < 0:
            raise SystemExit(f"Missing resources closing tag: {path}")
        value = value.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        text = text[:closing] + f'    <string name="{name}">{value}</string>\n' + text[closing:]
    write(path, text)


def main() -> None:
    # Default language and dark Moon theme for fresh installations.
    all_settings = JAVA / "setting/AllSettings.kt"
    source = read(all_settings)
    source = once(
        source,
        '        val launcherTheme = StringSettingUnit("launcherTheme", "system")',
        '        val launcherTheme = StringSettingUnit("launcherTheme", "dark")\n\n'
        '        @JvmStatic\n'
        '        val appLanguage = StringSettingUnit("moonAppLanguage", "ru")',
        "Moon default theme and app language setting"
    )
    write(all_settings, source)

    locale = JAVA / "context/LocaleHelper.kt"
    source = read(locale)
    source = once(
        source,
        "import android.content.ContextWrapper\n",
        "import android.content.ContextWrapper\n"
        "import android.content.res.Configuration\n"
        "import com.movtery.zalithlauncher.setting.AllSettings\n"
        "import java.util.Locale\n",
        "locale imports"
    )
    source = once(
        source,
        "            LauncherPreferences.loadPreferences()\n"
        "            return LocaleHelper(context)",
        "            LauncherPreferences.loadPreferences()\n"
        "            val language = AllSettings.appLanguage.getValue()\n"
        "            val localizedContext = if (language == \"system\") {\n"
        "                context\n"
        "            } else {\n"
        "                val configuration = Configuration(context.resources.configuration)\n"
        "                configuration.setLocale(Locale.forLanguageTag(language))\n"
        "                context.createConfigurationContext(configuration)\n"
        "            }\n"
        "            return LocaleHelper(localizedContext)",
        "apply persisted Moon app language before creating launcher UI"
    )
    write(locale, source)

    arrays = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string-array name="moon_app_language_names">
        <item>@string/moon_language_russian</item>
        <item>@string/moon_language_english</item>
        <item>@string/moon_language_system</item>
    </string-array>
    <string-array name="moon_app_language_values">
        <item>ru</item>
        <item>en</item>
        <item>system</item>
    </string-array>
</resources>
'''
    write(RES / "values/moon_settings_arrays.xml", arrays)
    write(RES / "values-ru/moon_settings_arrays.xml", arrays)

    # Russian/English/system choice in Launcher settings.
    launcher_xml = RES / "layout/settings_fragment_launcher.xml"
    source = read(launcher_xml)
    language_card = '''        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/moon_language_category"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginBottom="@dimen/_12sdp"
            android:background="@drawable/background_card"
            android:orientation="vertical"
            android:paddingHorizontal="@dimen/_2sdp"
            android:paddingVertical="@dimen/_12sdp">
            <TextView
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:layout_marginHorizontal="@dimen/_12sdp"
                android:text="@string/moon_settings_general"
                android:textColor="@color/settings_category" />
            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonAppLanguageLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">
                <TextView
                    android:id="@+id/moonAppLanguageTitle"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="@string/moon_language_title"
                    android:textColor="@color/black_or_white" />
                <TextView
                    android:id="@+id/moonAppLanguageValue"
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_below="@+id/moonAppLanguageTitle"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="@string/moon_language_russian" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>
        </androidx.appcompat.widget.LinearLayoutCompat>

        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/download_category"'''
    source = once(
        source,
        '        <androidx.appcompat.widget.LinearLayoutCompat\n            android:id="@+id/download_category"',
        language_card,
        "insert Moon app language selector"
    )
    write(launcher_xml, source)

    launcher_fragment = JAVA / "ui/fragment/settings/LauncherSettingsFragment.kt"
    source = read(launcher_fragment)
    source = once(
        source,
        "        val context = requireContext()\n",
        "        val context = requireContext()\n\n"
        "        ListSettingsWrapper(\n"
        "            context,\n"
        "            AllSettings.appLanguage,\n"
        "            binding.moonAppLanguageLayout,\n"
        "            binding.moonAppLanguageTitle,\n"
        "            binding.moonAppLanguageValue,\n"
        "            R.array.moon_app_language_names,\n"
        "            R.array.moon_app_language_values\n"
        "        ).setRequiresReboot()\n\n"
        "        binding.personalizationCategory.visibility = View.GONE\n",
        "wire language selector and move personalization into its own page"
    )
    write(launcher_fragment, source)

    # Two additional settings tabs: MobileGlues and Moon Theme.
    settings_fragment = JAVA / "ui/fragment/SettingsFragment.kt"
    source = read(settings_fragment)
    source = once(
        source,
        "import com.movtery.zalithlauncher.ui.fragment.settings.LauncherSettingsFragment\n",
        "import com.movtery.zalithlauncher.ui.fragment.settings.LauncherSettingsFragment\n"
        "import com.movtery.zalithlauncher.ui.fragment.settings.MoonMobileGluesSettingsFragment\n"
        "import com.movtery.zalithlauncher.ui.fragment.settings.MoonThemeSettingsFragment\n",
        "settings page imports"
    )
    source = once(source, "override fun getItemCount(): Int = 5", "override fun getItemCount(): Int = 7", "seven settings pages")
    source = once(
        source,
        "                4 -> ExperimentalSettingsFragment()\n"
        "                else -> VideoSettingsFragment()",
        "                4 -> ExperimentalSettingsFragment()\n"
        "                5 -> MoonMobileGluesSettingsFragment()\n"
        "                6 -> MoonThemeSettingsFragment(fragment)\n"
        "                else -> VideoSettingsFragment()",
        "connect MobileGlues and Moon Theme settings pages"
    )
    write(settings_fragment, source)

    category = JAVA / "ui/fragment/settings/SettingCategory.kt"
    source = once(
        read(category),
        "    VIDEO, CONTROL, GAME, LAUNCHER, EXPERIMENTAL",
        "    VIDEO, CONTROL, GAME, LAUNCHER, EXPERIMENTAL, MOBILEGLUES, THEME",
        "settings category indices"
    )
    write(category, source)

    tab_layout = RES / "layout/fragment_settings.xml"
    source = read(tab_layout)
    new_tabs = '''            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:padding="@dimen/_8sdp">
                <ImageView
                    android:id="@+id/moon_mobileglues_image"
                    android:layout_width="@dimen/_28sdp"
                    android:layout_height="@dimen/_28sdp"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_6sdp"
                    android:background="@android:color/transparent"
                    android:contentDescription="@string/moon_settings_tab_mobileglues"
                    android:scaleType="fitCenter"
                    app:srcCompat="@drawable/ic_moon_mobileglues" />
                <TextView
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_8sdp"
                    android:layout_toEndOf="@+id/moon_mobileglues_image"
                    android:text="@string/moon_settings_tab_mobileglues"
                    android:textColor="@color/black_or_white" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:padding="@dimen/_8sdp">
                <ImageView
                    android:id="@+id/moon_theme_image"
                    android:layout_width="@dimen/_28sdp"
                    android:layout_height="@dimen/_28sdp"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_6sdp"
                    android:background="@android:color/transparent"
                    android:contentDescription="@string/moon_settings_tab_theme"
                    android:scaleType="fitCenter"
                    app:srcCompat="@drawable/ic_moon_theme" />
                <TextView
                    android:layout_width="0dp"
                    android:layout_height="wrap_content"
                    android:layout_alignParentEnd="true"
                    android:layout_centerVertical="true"
                    android:layout_marginStart="@dimen/_8sdp"
                    android:layout_toEndOf="@+id/moon_theme_image"
                    android:text="@string/moon_settings_tab_theme"
                    android:textColor="@color/black_or_white" />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

        </com.angcyo.tablayout.DslTabLayout>'''
    source = once(source, "        </com.angcyo.tablayout.DslTabLayout>", new_tabs, "add Moon MobileGlues and Theme tabs")
    write(tab_layout, source)

    write(RES / "drawable/ic_moon_mobileglues.xml", '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FFB9A7FF" android:pathData="M12,2a10,10 0,1 0,10 10A10,10 0,0 0,12 2Zm0,2a8,8 0,0 1,7.75 6H14a2,2 0,0 0,-4 0H4.25A8,8 0,0 1,12 4Zm-8,8h5.15a3,3 0,0 0,5.7 0H20a8,8 0,0 1,-16 0Z"/>
    <path android:fillColor="#FFFFFFFF" android:pathData="M8,7a1,1 0,1 0,0 2a1,1 0,0 0,0 -2m8,0a1,1 0,1 0,0 2a1,1 0,0 0,0 -2"/>
</vector>
''')
    write(RES / "drawable/ic_moon_theme.xml", '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">
    <path android:fillColor="#FFB9A7FF" android:pathData="M12,2a9.5,9.5 0,1 0,10 12.5A8,8 0,0 1,12 2Zm-1,2.2a8,8 0,0 0,8.8 9.5A7.5,7.5 0,1 1,11 4.2Z"/>
    <path android:fillColor="#FF8CCBFF" android:pathData="M18.5,2l0.8,2.2L21.5,5l-2.2,0.8L18.5,8l-0.8,-2.2L15.5,5l2.2,-0.8Z"/>
</vector>
''')

    en = {
        "moon_settings_general": "General",
        "moon_language_title": "Moon Launcher language",
        "moon_language_russian": "Русский",
        "moon_language_english": "English",
        "moon_language_system": "Follow system",
        "moon_settings_tab_mobileglues": "MobileGlues",
        "moon_settings_tab_theme": "Moon Theme",
        "moon_settings_mobileglues_note": "These options are saved for the MobileGlues renderer and take effect the next time Minecraft starts.",
        "moon_mobileglues_rendering": "Rendering",
        "moon_mobileglues_extensions": "Graphics extensions",
        "moon_mobileglues_cache": "Shader cache",
        "moon_mobileglues_angle": "ANGLE mode",
        "moon_mobileglues_angle_disable": "Disabled",
        "moon_mobileglues_angle_auto": "Automatic",
        "moon_mobileglues_angle_force": "Force",
        "moon_mobileglues_angle_compatible": "Compatibility",
        "moon_mobileglues_no_error": "OpenGL error handling",
        "moon_mobileglues_strict": "Strict",
        "moon_mobileglues_moderate": "Moderate",
        "moon_mobileglues_relaxed": "Relaxed",
        "moon_mobileglues_ignore_all": "Ignore all",
        "moon_mobileglues_multidraw": "Multidraw mode",
        "moon_mobileglues_auto": "Automatic",
        "moon_mobileglues_basevertex": "Base vertex",
        "moon_mobileglues_compute": "Compute",
        "moon_mobileglues_depth_clear": "ANGLE depth clear fix",
        "moon_mobileglues_off": "Off",
        "moon_mobileglues_mode1": "Mode 1",
        "moon_mobileglues_mode2": "Mode 2",
        "moon_mobileglues_gl_version": "Reported OpenGL version",
        "moon_mobileglues_gl_none": "Default",
        "moon_mobileglues_compute_shader": "Compute shader extension",
        "moon_mobileglues_compute_shader_desc": "Enable EXT_compute_shader",
        "moon_mobileglues_timer_query": "Timer query extension",
        "moon_mobileglues_timer_query_desc": "Enable EXT_timer_query. This switch uses inverted storage in the driver config.",
        "moon_mobileglues_dsa": "Direct state access extension",
        "moon_mobileglues_dsa_desc": "Enable EXT_direct_state_access",
        "moon_mobileglues_cache_size": "GLSL shader cache (MB)",
        "moon_mobileglues_cache_desc": "Use 0 for the default cache size. Use -1 to clear the cache.",
        "moon_mobileglues_reset": "Reset MobileGlues settings",
        "moon_mobileglues_reset_done": "MobileGlues settings were reset.",
        "moon_mobileglues_reset_confirm": "Restore all MobileGlues options to their defaults?",
        "moon_mobileglues_save": "Save",
        "moon_mobileglues_invalid_cache": "Enter a whole number, 0 or greater, or -1 to clear the cache.",
        "moon_theme_description": "Personalize the appearance of Moon Launcher.",
        "moon_wallpaper_title": "Moon live wallpaper",
        "moon_wallpaper_enabled": "Animated cosmic background",
        "moon_wallpaper_style": "Cosmic effect",
        "moon_wallpaper_intensity": "Effect intensity",
        "moon_wallpaper_description": "Choose a visual style for the animated Moon background.",
        "moon_wallpaper_stars": "Star field",
        "moon_wallpaper_glow": "Soft glow",
        "moon_wallpaper_motion": "Motion and particles",
        "moon_ui_header": "MOON INTERFACE",
        "moon_ui_player": "Show 3D character",
        "moon_ui_stats": "Show game statistics",
        "moon_wallpaper_style_dust": "Moon dust",
        "moon_wallpaper_style_nebula": "Nebula",
        "moon_wallpaper_style_aurora": "Northern lights",
        "moon_wallpaper_style_meteors": "Meteors"
    }
    ru = {
        "moon_settings_general": "Основные",
        "moon_language_title": "Язык Moon Launcher",
        "moon_language_russian": "Русский",
        "moon_language_english": "Английский",
        "moon_language_system": "Как в системе",
        "moon_settings_tab_mobileglues": "MobileGlues",
        "moon_settings_tab_theme": "Тема Moon",
        "moon_settings_mobileglues_note": "Параметры сохраняются для рендерера MobileGlues и применяются при следующем запуске Minecraft.",
        "moon_mobileglues_rendering": "Рендеринг",
        "moon_mobileglues_extensions": "Графические расширения",
        "moon_mobileglues_cache": "Кэш шейдеров",
        "moon_mobileglues_angle": "Режим ANGLE",
        "moon_mobileglues_angle_disable": "Выключен",
        "moon_mobileglues_angle_auto": "Автоматически",
        "moon_mobileglues_angle_force": "Принудительно",
        "moon_mobileglues_angle_compatible": "Совместимый режим",
        "moon_mobileglues_no_error": "Обработка ошибок OpenGL",
        "moon_mobileglues_strict": "Строгая",
        "moon_mobileglues_moderate": "Умеренная",
        "moon_mobileglues_relaxed": "Мягкая",
        "moon_mobileglues_ignore_all": "Игнорировать все",
        "moon_mobileglues_multidraw": "Режим Multidraw",
        "moon_mobileglues_auto": "Автоматически",
        "moon_mobileglues_basevertex": "Base vertex",
        "moon_mobileglues_compute": "Compute",
        "moon_mobileglues_depth_clear": "Исправление очистки глубины ANGLE",
        "moon_mobileglues_off": "Выключено",
        "moon_mobileglues_mode1": "Режим 1",
        "moon_mobileglues_mode2": "Режим 2",
        "moon_mobileglues_gl_version": "Отображаемая версия OpenGL",
        "moon_mobileglues_gl_none": "По умолчанию",
        "moon_mobileglues_compute_shader": "Расширение Compute Shader",
        "moon_mobileglues_compute_shader_desc": "Включает EXT_compute_shader",
        "moon_mobileglues_timer_query": "Расширение Timer Query",
        "moon_mobileglues_timer_query_desc": "Включает EXT_timer_query. Переключатель использует обратное значение в конфигурации драйвера.",
        "moon_mobileglues_dsa": "Расширение Direct State Access",
        "moon_mobileglues_dsa_desc": "Включает EXT_direct_state_access",
        "moon_mobileglues_cache_size": "Кэш шейдеров GLSL (МБ)",
        "moon_mobileglues_cache_desc": "0 означает размер кэша по умолчанию. -1 очищает кэш.",
        "moon_mobileglues_reset": "Сбросить настройки MobileGlues",
        "moon_mobileglues_reset_done": "Настройки MobileGlues сброшены.",
        "moon_mobileglues_reset_confirm": "Вернуть все настройки MobileGlues к значениям по умолчанию?",
        "moon_mobileglues_save": "Сохранить",
        "moon_mobileglues_invalid_cache": "Введите целое число от 0 или -1 для очистки кэша.",
        "moon_theme_description": "Настройте внешний вид Moon Launcher.",
        "moon_wallpaper_title": "Живые обои Moon",
        "moon_wallpaper_enabled": "Анимированный космический фон",
        "moon_wallpaper_style": "Космический эффект",
        "moon_wallpaper_intensity": "Интенсивность эффектов",
        "moon_wallpaper_description": "Выберите стиль анимированного фона Moon.",
        "moon_wallpaper_stars": "Звёздное небо",
        "moon_wallpaper_glow": "Мягкое свечение",
        "moon_wallpaper_motion": "Движение и частицы",
        "moon_ui_header": "ИНТЕРФЕЙС MOON",
        "moon_ui_player": "Показывать 3D-персонажа",
        "moon_ui_stats": "Показывать статистику игры",
        "moon_wallpaper_style_dust": "Лунная пыль",
        "moon_wallpaper_style_nebula": "Туманность",
        "moon_wallpaper_style_aurora": "Северное сияние",
        "moon_wallpaper_style_meteors": "Метеоры"
    }
    add_strings(RES / "values/strings.xml", en)
    add_strings(RES / "values-ru/strings.xml", ru)

    # Localize all Moon-created labels in the original effects card.
    experimental_xml = RES / "layout/settings_fragment_experimental.xml"
    experimental_layout = read(experimental_xml)
    moon_labels = {
        'android:text="MOON LIVE WALLPAPER"': 'android:text="@string/moon_wallpaper_title"',
        'android:text="Живые космические обои"': 'android:text="@string/moon_wallpaper_enabled"',
        'android:text="Космический эффект"': 'android:text="@string/moon_wallpaper_style"',
        'android:text="Лунная пыль"': 'android:text="@string/moon_wallpaper_style_dust"',
        'android:text="Интенсивность эффектов"': 'android:text="@string/moon_wallpaper_intensity"',
        'android:text="Режимы: лунная пыль, туманность, северное сияние и метеоры. Эффекты накладываются поверх выбранных обоев."': 'android:text="@string/moon_wallpaper_description"',
        'android:text="Звёздное небо"': 'android:text="@string/moon_wallpaper_stars"',
        'android:text="Мягкое свечение"': 'android:text="@string/moon_wallpaper_glow"',
        'android:text="Движение и частицы"': 'android:text="@string/moon_wallpaper_motion"',
        'android:text="MOON UI"': 'android:text="@string/moon_ui_header"',
        'android:text="Показывать 3D-персонажа"': 'android:text="@string/moon_ui_player"',
        'android:text="Показывать статистику игры"': 'android:text="@string/moon_ui_stats"',
    }
    for old_label, new_label in moon_labels.items():
        experimental_layout = experimental_layout.replace(old_label, new_label)
    write(experimental_xml, experimental_layout)

    # Keep the effects card on the Theme page rather than duplicating it in Experimental.
    experimental_fragment = JAVA / "ui/fragment/settings/ExperimentalSettingsFragment.kt"
    source = read(experimental_fragment)
    source = once(
        source,
        "        val context = requireContext()\n",
        "        val context = requireContext()\n        binding.moonWallpaperCategory.visibility = View.GONE\n",
        "move Moon appearance settings out of Experimental"
    )
    write(experimental_fragment, source)

    mobile_fragment = r'''package com.movtery.zalithlauncher.ui.fragment.settings

import android.app.AlertDialog
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Switch
import android.widget.TextView
import android.widget.Toast
import com.movtery.anim.AnimPlayer
import com.movtery.anim.animations.Animations
import com.movtery.zalithlauncher.R
import com.movtery.zalithlauncher.utils.path.PathManager
import org.json.JSONObject
import java.io.File

class MoonMobileGluesSettingsFragment :
    AbstractSettingsFragment(R.layout.settings_fragment_mobileglues, SettingCategory.MOBILEGLUES) {

    private lateinit var cardRoot: LinearLayout
    private lateinit var config: JSONObject
    private var currentCard: LinearLayout? = null
    private val configFile: File
        get() = File(PathManager.DIR_FILE, "mobileglues/config.json")

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density + 0.5f).toInt()

    private fun value(key: String, fallback: Int): Int = config.optInt(key, fallback)

    private fun saveConfig() {
        runCatching {
            configFile.parentFile?.mkdirs()
            configFile.writeText(config.toString(2), Charsets.UTF_8)
        }
    }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        config = runCatching {
            if (configFile.isFile) JSONObject(configFile.readText(Charsets.UTF_8)) else JSONObject()
        }.getOrElse { JSONObject() }
        cardRoot = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(14), dp(14), dp(22))
        }
        return ScrollView(requireContext()).apply {
            isFillViewport = true
            addView(cardRoot, ViewGroup.LayoutParams(-1, -2))
        }
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        val context = requireContext()
        addText(getString(R.string.moon_settings_tab_mobileglues), 21f, Color.WHITE, true, 0, 3)
        addText(getString(R.string.moon_settings_mobileglues_note), 12f, 0xFFBDB6D2.toInt(), false, 0, 14)

        section(R.string.moon_mobileglues_rendering)
        choice("enableANGLE", R.string.moon_mobileglues_angle, 1, arrayOf(
            R.string.moon_mobileglues_angle_disable to 0,
            R.string.moon_mobileglues_angle_auto to 1,
            R.string.moon_mobileglues_angle_force to 2,
            R.string.moon_mobileglues_angle_compatible to 3
        ))
        choice("enableNoError", R.string.moon_mobileglues_no_error, 0, arrayOf(
            R.string.moon_mobileglues_strict to 0,
            R.string.moon_mobileglues_moderate to 1,
            R.string.moon_mobileglues_relaxed to 2,
            R.string.moon_mobileglues_ignore_all to 3
        ))
        choice("multidrawMode", R.string.moon_mobileglues_multidraw, 0, arrayOf(
            R.string.moon_mobileglues_auto to 0,
            R.string.moon_mobileglues_basevertex to 1,
            R.string.moon_mobileglues_compute to 2
        ))
        choice("angleDepthClearFixMode", R.string.moon_mobileglues_depth_clear, 0, arrayOf(
            R.string.moon_mobileglues_off to 0,
            R.string.moon_mobileglues_mode1 to 1,
            R.string.moon_mobileglues_mode2 to 2
        ))
        val glVersions = mutableListOf(0 to getString(R.string.moon_mobileglues_gl_none))
        listOf(32, 33, 40, 41, 42, 43, 44, 45, 46).forEach {
            glVersions += it to ("OpenGL " + (it / 10) + "." + (it % 10))
        }
        choice("customGLVersion", getString(R.string.moon_mobileglues_gl_version), 0,
            glVersions.map { it.second to it.first }.toTypedArray())

        section(R.string.moon_mobileglues_extensions)
        toggle("enableExtComputeShader", R.string.moon_mobileglues_compute_shader,
            R.string.moon_mobileglues_compute_shader_desc, false, 0)
        toggle("enableExtTimerQuery", R.string.moon_mobileglues_timer_query,
            R.string.moon_mobileglues_timer_query_desc, true, 0)
        toggle("enableExtDirectStateAccess", R.string.moon_mobileglues_dsa,
            R.string.moon_mobileglues_dsa_desc, false, 0)

        section(R.string.moon_mobileglues_cache)
        cacheEditor()

        val reset = Button(context).apply {
            text = getString(R.string.moon_mobileglues_reset)
            setOnClickListener {
                AlertDialog.Builder(context, R.style.CustomAlertDialogTheme)
                    .setTitle(R.string.moon_mobileglues_reset)
                    .setMessage(R.string.moon_mobileglues_reset_confirm)
                    .setNegativeButton(R.string.generic_close, null)
                    .setPositiveButton(R.string.generic_reset) { _, _ ->
                        config = JSONObject()
                            .put("enableANGLE", 1)
                            .put("enableNoError", 0)
                            .put("enableExtTimerQuery", 0)
                            .put("enableExtComputeShader", 0)
                            .put("enableExtDirectStateAccess", 0)
                            .put("maxGlslCacheSize", 32)
                            .put("multidrawMode", 0)
                            .put("angleDepthClearFixMode", 0)
                            .put("customGLVersion", 0)
                        saveConfig()
                        Toast.makeText(context, R.string.moon_mobileglues_reset_done, Toast.LENGTH_SHORT).show()
                        requireActivity().recreate()
                    }
                    .show()
            }
        }
        cardRoot.addView(reset, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(12) })
    }

    private fun section(resource: Int) {
        cardRoot.addView(TextView(requireContext()).apply {
            text = getString(resource).uppercase()
            textSize = 11f
            letterSpacing = 0.08f
            setTypeface(typeface, Typeface.BOLD)
            setTextColor(0xFFB7A2FF.toInt())
            setPadding(dp(5), dp(10), dp(5), dp(9))
        })
        val card = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(6), dp(5), dp(6), dp(5))
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(0xF024203E.toInt(), 0xF014172E.toInt())
            ).apply {
                cornerRadius = dp(16).toFloat()
                setStroke(dp(1), 0x776E5BA8)
            }
        }
        currentCard = card
        cardRoot.addView(card, LinearLayout.LayoutParams(-1, -2).apply {
            bottomMargin = dp(12)
        })
    }

    private fun addText(text: String, size: Float, color: Int, bold: Boolean, top: Int, bottom: Int) {
        cardRoot.addView(TextView(requireContext()).apply {
            this.text = text
            textSize = size
            setTextColor(color)
            if (bold) setTypeface(typeface, Typeface.BOLD)
            setPadding(dp(5), dp(top), dp(5), dp(bottom))
        })
    }

    private fun row(title: String, description: String): Pair<LinearLayout, TextView> {
        val outer = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(11), dp(11), dp(11), dp(11))
        }
        outer.addView(TextView(requireContext()).apply {
            text = title
            textSize = 14f
            setTextColor(Color.WHITE)
            setTypeface(typeface, Typeface.BOLD)
        })
        val summary = TextView(requireContext()).apply {
            text = description
            textSize = 11f
            setTextColor(0xFFBDB6D2.toInt())
            setPadding(0, dp(3), 0, 0)
        }
        outer.addView(summary)
        currentCard?.addView(outer, LinearLayout.LayoutParams(-1, -2))
        return outer to summary
    }

    private fun choice(key: String, titleResource: Int, fallback: Int, options: Array<Pair<Int, Int>>) {
        choice(key, getString(titleResource), fallback,
            options.map { getString(it.first) to it.second }.toTypedArray())
    }

    private fun choice(key: String, title: String, fallback: Int, options: Array<Pair<String, Int>>) {
        val current = options.firstOrNull { it.second == value(key, fallback) }?.first ?: options.first().first
        val (item, summary) = row(title, current)
        item.setOnClickListener {
            val currentIndex = options.indexOfFirst { it.second == value(key, fallback) }.coerceAtLeast(0)
            AlertDialog.Builder(requireContext(), R.style.CustomAlertDialogTheme)
                .setTitle(title)
                .setSingleChoiceItems(options.map { it.first }.toTypedArray(), currentIndex) { dialog, which ->
                    config.put(key, options[which].second)
                    saveConfig()
                    summary.text = options[which].first
                    dialog.dismiss()
                }
                .setNegativeButton(R.string.generic_close, null)
                .show()
        }
    }

    private fun toggle(
        key: String, titleResource: Int, descriptionResource: Int,
        inverted: Boolean, defaultValue: Int
    ) {
        val (item, _) = row(getString(titleResource), getString(descriptionResource))
        val initiallyChecked = if (inverted) value(key, defaultValue) == 0 else value(key, defaultValue) != 0
        item.addView(Switch(requireContext()).apply {
            this.isChecked = initiallyChecked
            setOnCheckedChangeListener { _, checked ->
                config.put(key, if (inverted) if (checked) 0 else 1 else if (checked) 1 else 0)
                saveConfig()
            }
        }, LinearLayout.LayoutParams(-2, -2).apply {
            gravity = Gravity.END
            topMargin = dp(6)
        })
    }

    private fun cacheEditor() {
        val (item, _) = row(
            getString(R.string.moon_mobileglues_cache_size),
            getString(R.string.moon_mobileglues_cache_desc)
        )
        val editor = EditText(requireContext()).apply {
            setText(value("maxGlslCacheSize", 32).toString())
            inputType = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_SIGNED
            textSize = 13f
            setTextColor(Color.WHITE)
            background = GradientDrawable().apply {
                setColor(0xFF211D38.toInt())
                cornerRadius = dp(9).toFloat()
                setStroke(dp(1), 0x776E5BA8)
            }
            setPadding(dp(10), dp(9), dp(10), dp(9))
            singleLine = true
        }
        item.addView(editor, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        item.addView(Button(requireContext()).apply {
            text = getString(R.string.moon_mobileglues_save)
            setOnClickListener {
                val parsed = editor.text.toString().toIntOrNull()
                if (parsed == null || parsed < -1) {
                    editor.error = getString(R.string.moon_mobileglues_invalid_cache)
                } else {
                    config.put("maxGlslCacheSize", parsed)
                    saveConfig()
                    editor.error = null
                }
            }
        }, LinearLayout.LayoutParams(-2, -2).apply {
            topMargin = dp(6)
            gravity = Gravity.END
        })
    }

    override fun slideIn(animPlayer: AnimPlayer) {
        animPlayer.apply(AnimPlayer.Entry(view ?: return, Animations.BounceInDown))
    }
}
'''
    write(JAVA / "ui/fragment/settings/MoonMobileGluesSettingsFragment.kt", mobile_fragment)

    theme_fragment = r'''package com.movtery.zalithlauncher.ui.fragment.settings

import android.content.Context
import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import com.movtery.anim.AnimPlayer
import com.movtery.anim.animations.Animations
import com.movtery.zalithlauncher.R
import com.movtery.zalithlauncher.databinding.SettingsFragmentLauncherBinding
import com.movtery.zalithlauncher.event.single.PageOpacityChangeEvent
import com.movtery.zalithlauncher.setting.AllSettings
import com.movtery.zalithlauncher.ui.fragment.CustomBackgroundFragment
import com.movtery.zalithlauncher.ui.fragment.FragmentWithAnim
import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.BaseSettingsWrapper
import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.ListSettingsWrapper
import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.SeekBarSettingsWrapper
import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.SwitchSettingsWrapper
import com.movtery.zalithlauncher.utils.ZHTools
import org.greenrobot.eventbus.EventBus

class MoonThemeSettingsFragment() :
    AbstractSettingsFragment(R.layout.settings_fragment_launcher, SettingCategory.THEME) {
    private lateinit var binding: SettingsFragmentLauncherBinding
    private var launcherParent: FragmentWithAnim? = null

    constructor(parentFragment: FragmentWithAnim?) : this() {
        launcherParent = parentFragment
    }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        binding = SettingsFragmentLauncherBinding.inflate(layoutInflater)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        val parent = binding.personalizationCategory.parent as? ViewGroup ?: return
        for (index in 0 until parent.childCount) {
            val child = parent.getChildAt(index)
            child.visibility = if (child.id == binding.personalizationCategory.id) View.VISIBLE else View.GONE
        }

        val context = requireContext()
        val wallpaperSource = layoutInflater.inflate(R.layout.settings_fragment_experimental, null, false)
        val wallpaperCategory = wallpaperSource.findViewById<View>(R.id.moonWallpaperCategory)
        if (wallpaperCategory != null) {
            (wallpaperCategory.parent as? ViewGroup)?.removeView(wallpaperCategory)
            val insertAt = (parent.indexOfChild(binding.personalizationCategory) + 1).coerceAtMost(parent.childCount)
            parent.addView(wallpaperCategory, insertAt)
            setupMoonWallpaper(wallpaperCategory)
        }

        ListSettingsWrapper(
            context, AllSettings.launcherTheme,
            binding.launcherThemeLayout, binding.launcherThemeTitle, binding.launcherThemeValue,
            R.array.launcher_theme_names, R.array.launcher_theme_values
        ).setRequiresReboot()

        BaseSettingsWrapper(context, binding.customBackgroundLayout) {
            launcherParent?.let {
                ZHTools.swapFragmentWithAnim(
                    it, CustomBackgroundFragment::class.java, CustomBackgroundFragment.TAG, null
                )
            }
        }

        SwitchSettingsWrapper(context, AllSettings.animation, binding.animationLayout, binding.animation)
        SeekBarSettingsWrapper(
            context, AllSettings.animationSpeed,
            binding.animationSpeedLayout, binding.animationSpeedTitle,
            binding.animationSpeedSummary, binding.animationSpeedValue,
            binding.animationSpeed, "мс"
        )
        SeekBarSettingsWrapper(
            context, AllSettings.pageOpacity,
            binding.pageOpacityLayout, binding.pageOpacityTitle,
            binding.pageOpacitySummary, binding.pageOpacityValue,
            binding.pageOpacity, "%"
        ).setOnSeekBarProgressChangeListener {
            EventBus.getDefault().post(PageOpacityChangeEvent(it))
        }
    }

    private fun setupMoonWallpaper(category: View) {
        val context = requireContext()
        val prefs = context.getSharedPreferences("moon_live_wallpaper", Context.MODE_PRIVATE)

        val enabled = category.findViewById<Switch>(R.id.moonWallpaperEnabled)
        enabled.isChecked = prefs.getBoolean("enabled", true)
        enabled.setOnCheckedChangeListener { _, checked ->
            prefs.edit().putBoolean("enabled", checked).apply()
            com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView.refreshAll()
        }

        val styleButton = category.findViewById<TextView>(R.id.moonWallpaperStyleButton)
        val styles = arrayOf(
            getString(R.string.moon_wallpaper_style_dust),
            getString(R.string.moon_wallpaper_style_nebula),
            getString(R.string.moon_wallpaper_style_aurora),
            getString(R.string.moon_wallpaper_style_meteors)
        )
        var style = prefs.getInt("style", 0).coerceIn(0, styles.lastIndex)
        styleButton.text = styles[style]
        styleButton.setOnClickListener {
            style = (style + 1) % styles.size
            prefs.edit().putInt("style", style).apply()
            styleButton.text = styles[style]
            com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView.refreshAll()
        }

        val intensity = category.findViewById<SeekBar>(R.id.moonWallpaperIntensity)
        intensity.progress = prefs.getInt("intensity", 68).coerceIn(0, 100)
        intensity.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(seekBar: SeekBar?, progress: Int, fromUser: Boolean) = Unit
            override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit
            override fun onStopTrackingTouch(seekBar: SeekBar?) {
                prefs.edit().putInt("intensity", seekBar?.progress ?: 68).apply()
                com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView.refreshAll()
            }
        })

        fun bindEffect(id: Int, key: String) {
            val control = category.findViewById<Switch>(id) ?: return
            control.isChecked = prefs.getBoolean(key, true)
            control.setOnCheckedChangeListener { _, checked ->
                prefs.edit().putBoolean(key, checked).apply()
                com.movtery.zalithlauncher.ui.view.MoonLiveWallpaperView.refreshAll()
            }
        }
        bindEffect(R.id.moonWallpaperStars, "show_stars")
        bindEffect(R.id.moonWallpaperGlow, "show_glow")
        bindEffect(R.id.moonWallpaperMotion, "show_motion")

        val uiPrefs = context.getSharedPreferences("moon_home_ui", Context.MODE_PRIVATE)
        val player = category.findViewById<Switch>(R.id.moonShowPlayerPanel)
        player?.isChecked = uiPrefs.getBoolean("show_player", true)
        player?.setOnCheckedChangeListener { _, checked ->
            uiPrefs.edit().putBoolean("show_player", checked).apply()
        }
        val stats = category.findViewById<Switch>(R.id.moonShowStatsCard)
        stats?.isChecked = uiPrefs.getBoolean("show_stats", true)
        stats?.setOnCheckedChangeListener { _, checked ->
            uiPrefs.edit().putBoolean("show_stats", checked).apply()
        }
    }

    override fun slideIn(animPlayer: AnimPlayer) {
        animPlayer.apply(AnimPlayer.Entry(binding.root, Animations.BounceInDown))
    }
}
'''
    write(JAVA / "ui/fragment/settings/MoonThemeSettingsFragment.kt", theme_fragment)
    write(RES / "layout/settings_fragment_mobileglues.xml", '''<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent" />
''')

    # Original settings cards and rail gain Moon's dark glass treatment.
    write(RES / "drawable/background_card.xml", '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <corners android:radius="14dp" />
    <gradient android:angle="90" android:startColor="#E8272344" android:centerColor="#E91B1932" android:endColor="#EE11172C" />
    <stroke android:width="1dp" android:color="#776E62A9" />
</shape>
''')
    write(RES / "drawable/moon_settings_sidebar.xml", '''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#E90D0B1C" />
    <stroke android:width="1dp" android:color="#665C5290" />
</shape>
''')
    source = read(tab_layout)
    rail_match = re.search(r'<com\\.angcyo\\.tablayout\\.DslTabLayout\\b[^>]*>', source, re.DOTALL)
    if not rail_match:
        raise SystemExit("Cannot locate Moon settings navigation rail.")
    rail_opening = re.sub(r'\\s+android:background="[^"]+"', '', rail_match.group(0))
    if 'android:background=' not in rail_opening:
        rail_opening = rail_opening[:-1] + ' android:background="@drawable/moon_settings_sidebar">'
    source = source[:rail_match.start()] + rail_opening + source[rail_match.end():]
    write(tab_layout, source)

    checks = [
        (JAVA / "ui/fragment/SettingsFragment.kt", "getItemCount(): Int = 7"),
        (JAVA / "ui/fragment/SettingsFragment.kt", "MoonMobileGluesSettingsFragment()"),
        (JAVA / "ui/fragment/SettingsFragment.kt", "MoonThemeSettingsFragment(fragment)"),
        (JAVA / "context/LocaleHelper.kt", "Locale.forLanguageTag(language)"),
        (JAVA / "ui/fragment/settings/MoonMobileGluesSettingsFragment.kt", '"maxGlslCacheSize"'),
        (JAVA / "ui/fragment/settings/MoonThemeSettingsFragment.kt", "AllSettings.pageOpacity"),
        (RES / "values-ru/strings.xml", "Параметры сохраняются для рендерера MobileGlues"),
    ]
    for path, marker in checks:
        if marker not in read(path):
            raise SystemExit(f"Verification failed: {path} lacks {marker!r}")

    print("Alpha 42: Russian is the default Moon Launcher language; English and system language remain selectable.")
    print("Alpha 42: seven settings tabs, including MobileGlues and a dedicated Moon Theme page.")
    print("Alpha 42: MobileGlues options save to its renderer config directory; settings cards use Moon glass styling.")


if __name__ == "__main__":
    main()
