#!/usr/bin/env python3
"""Alpha 36: landscape Moon Catalog UI, original Moon art and persistent account handoff."""
from __future__ import annotations

import re
import shutil
from pathlib import Path

ROOT = Path.cwd()
MODULE = ROOT / "android/source/ZalithLauncher"
JAVA = MODULE / "src/main/java/com/movtery/zalithlauncher/ui/activity/MoonCatalogActivity.kt"
PROPERTIES = MODULE / "gradle.properties"
ASSET_SOURCE = ROOT / "android/assets/moon-catalog"
ASSET_TARGET = MODULE / "src/main/res/drawable-nodpi"

BUILD_INTERFACE = r'''    private fun buildInterface() {
        requestedOrientation = android.content.pm.ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        window.statusBarColor = 0xFF080714.toInt()
        window.navigationBarColor = 0xFF080714.toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(8), dp(10), dp(8))
            setBackgroundColor(0xFF080714.toInt())
        }

        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(5), dp(12), dp(5))
            background = gradient(0xFF1B1438.toInt(), 0xFF11182F.toInt(), 16)
        }
        header.addView(moonCatalogArt("moon_catalog_moon"), LinearLayout.LayoutParams(dp(42), dp(42)))
        val brand = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(8), 0, 0, 0)
        }
        brand.addView(text("MOON CATALOG", 16f, 0xFFF5F0FF.toInt(), true))
        brand.addView(text("COMMUNITY LIBRARY  ·  MOON LAUNCHER", 9f, 0xFFAAA0CB.toInt(), true))
        header.addView(brand, LinearLayout.LayoutParams(0, -2, 1f))
        header.addView(makeButton("Аккаунт", true) {
            startActivity(Intent(this, MoonAccountActivity::class.java)
                .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_ACCOUNT))
        }, LinearLayout.LayoutParams(dp(104), dp(38)))
        header.addView(makeButton("Назад", true) { finish() },
            LinearLayout.LayoutParams(dp(82), dp(38)).apply { marginStart = dp(8) })
        root.addView(header, LinearLayout.LayoutParams(-1, dp(54)).apply {
            bottomMargin = dp(8)
        })

        val workspace = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.FILL
        }
        root.addView(workspace, LinearLayout.LayoutParams(-1, 0, 1f))

        val sidebar = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(10), dp(10), dp(10))
            background = gradient(0xFF17132E.toInt(), 0xFF121A34.toInt(), 16)
        }
        workspace.addView(sidebar, LinearLayout.LayoutParams(0, -1, 0.39f).apply {
            marginEnd = dp(8)
        })

        val hero = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(8), dp(8), dp(8))
            background = gradient(0xFF31215F.toInt(), 0xFF171D3C.toInt(), 14)
        }
        val heroCopy = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        heroCopy.addView(text("ТВОЯ СЛЕДУЮЩАЯ СБОРКА", 9f, 0xFFC0A9FF.toInt(), true))
        heroCopy.addView(text("Открой новые миры Minecraft", 15f, 0xFFF5F0FF.toInt(), true).apply {
            setPadding(0, dp(3), 0, dp(3))
        })
        heroCopy.addView(text("Моды · модпаки · шейдеры · ресурсы Moon", 10f, 0xFFC4BED8.toInt(), false))
        hero.addView(heroCopy, LinearLayout.LayoutParams(0, -2, 1f))
        hero.addView(moonCatalogArt("moon_catalog_character"), LinearLayout.LayoutParams(dp(76), dp(76)))
        sidebar.addView(hero, LinearLayout.LayoutParams(-1, dp(88)).apply { bottomMargin = dp(8) })

        search = EditText(this).apply {
            hint = "Поиск по названию или версии…"
            setHintTextColor(0xFF8C84A9.toInt())
            setTextColor(0xFFF5F0FF.toInt())
            textSize = 13f
            setSingleLine(true)
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            setPadding(dp(13), 0, dp(13), 0)
            background = gradient(0xFF111126.toInt(), 0xFF252044.toInt(), 12)
        }
        sidebar.addView(search, LinearLayout.LayoutParams(-1, dp(42)).apply { bottomMargin = dp(7) })
        search.addTextChangedListener(object : android.text.TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {
                query = s?.toString()?.trim().orEmpty()
                main.removeCallbacks(searchRunnable)
                main.postDelayed(searchRunnable, 320)
            }
            override fun afterTextChanged(s: android.text.Editable?) = Unit
        })
        search.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_SEARCH) {
                main.removeCallbacks(searchRunnable)
                loadCatalog()
                true
            } else false
        }

        val categoryScroll = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            clipToPadding = false
            setPadding(0, 0, dp(2), 0)
        }
        val categoryRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        categories.forEach { category ->
            val chip = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                setPadding(dp(9), dp(4), dp(12), dp(4))
                tag = category.id
                background = gradient(
                    if (category.id == selectedCategory) 0xFF6944D8.toInt() else 0xFF211B3C.toInt(),
                    if (category.id == selectedCategory) 0xFF9A69FF.toInt() else 0xFF343050.toInt(),
                    12
                )
                addView(moonCatalogArt(categoryArt(category.id)), LinearLayout.LayoutParams(dp(28), dp(28)))
                addView(text(category.title, 10f,
                    if (category.id == selectedCategory) 0xFFFFFFFF.toInt() else 0xFFD8D0EA.toInt(),
                    true).apply { setPadding(dp(6), 0, 0, 0) })
                setOnClickListener {
                    selectedCategory = category.id
                    getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                        .putString(PREF_CATEGORY, selectedCategory).apply()
                    updateCategoryButtons(categoryRow)
                    loadCatalog()
                }
            }
            categoryRow.addView(chip, LinearLayout.LayoutParams(-2, dp(38)).apply {
                marginEnd = dp(6)
            })
        }
        categoryScroll.addView(categoryRow)
        sidebar.addView(categoryScroll, LinearLayout.LayoutParams(-1, dp(40)).apply {
            bottomMargin = dp(7)
        })

        uploadNotice = text("", 10f, 0xFFD4C8F2.toInt(), false).apply {
            setPadding(dp(10), dp(7), dp(10), dp(7))
            maxLines = 2
            ellipsize = android.text.TextUtils.TruncateAt.END
            background = gradient(0xFF211B3B.toInt(), 0xFF171A30.toInt(), 10)
            visibility = View.GONE
        }
        sidebar.addView(uploadNotice, LinearLayout.LayoutParams(-1, -2).apply {
            bottomMargin = dp(7)
        })

        val modeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        catalogModeButton = makeButton("Каталог", true) { setCatalogMode(false) }
        mineModeButton = makeButton("Мои публикации", true) { setCatalogMode(true) }
        modeRow.addView(catalogModeButton, LinearLayout.LayoutParams(0, dp(40), 1f).apply {
            marginEnd = dp(5)
        })
        modeRow.addView(mineModeButton, LinearLayout.LayoutParams(0, dp(40), 1f).apply {
            marginStart = dp(5)
        })
        sidebar.addView(modeRow, LinearLayout.LayoutParams(-1, dp(40)).apply {
            bottomMargin = dp(7)
        })
        updateModeButtons()

        publishButton = makeButton("＋  Опубликовать материал", false) { startPublish() }
        sidebar.addView(publishButton, LinearLayout.LayoutParams(-1, dp(44)))
        sidebar.addView(text("Публикация доступна после входа в Moon Account. Скачивание открыто всем.",
            9f, 0xFF9189AD.toInt(), false).apply {
            gravity = Gravity.CENTER
            setPadding(dp(2), dp(6), dp(2), 0)
        }, LinearLayout.LayoutParams(-1, -2))

        val library = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), dp(9), dp(10), dp(9))
            background = gradient(0xFF13152A.toInt(), 0xFF1A1734.toInt(), 16)
        }
        workspace.addView(library, LinearLayout.LayoutParams(0, -1, 0.61f))

        val statusRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(4), 0, dp(4), dp(7))
        }
        val statusBlock = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        status = text("Загрузка каталога…", 12f, 0xFFE9E2FF.toInt(), true)
        statusBlock.addView(status)
        statusBlock.addView(text("ПУБЛИЧНАЯ БИБЛИОТЕКА MOON", 8f, 0xFF938BAF.toInt(), true))
        statusRow.addView(statusBlock, LinearLayout.LayoutParams(0, -2, 1f))
        progress = ProgressBar(this).apply {
            isIndeterminate = true
            indeterminateTintList = android.content.res.ColorStateList.valueOf(0xFFB28AFF.toInt())
            visibility = View.GONE
        }
        statusRow.addView(progress, LinearLayout.LayoutParams(dp(20), dp(20)))
        refreshButton = makeButton("↻", true) { loadCatalog() }
        statusRow.addView(refreshButton, LinearLayout.LayoutParams(dp(42), dp(34)).apply {
            marginStart = dp(8)
        })
        library.addView(statusRow, LinearLayout.LayoutParams(-1, dp(42)))

        val contentFrame = android.widget.FrameLayout(this).apply {
            clipToPadding = false
            clipChildren = false
        }
        emptyState = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(16), dp(16), dp(16))
            background = gradient(0xFF1E1740.toInt(), 0xFF171A35.toInt(), 18)
        }
        emptyState.addView(moonCatalogArt("moon_catalog_crystal"),
            LinearLayout.LayoutParams(dp(150), dp(150)).apply { marginEnd = dp(14) })

        val emptyCopy = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
        }
        emptyTitle = text("Каталог Moon ждёт первые материалы", 18f, 0xFFF7F2FF.toInt(), true)
        emptyCopy.addView(emptyTitle, LinearLayout.LayoutParams(-1, -2))
        emptyDescription = text(
            "Добавь ссылку на мод, модпак или ресурс — материалы появятся в библиотеке Moon.",
            11f, 0xFFC1B9D8.toInt(), false
        ).apply {
            maxLines = 4
            setPadding(0, dp(7), 0, dp(12))
        }
        emptyCopy.addView(emptyDescription, LinearLayout.LayoutParams(-1, -2))
        emptyAction = makeButton("＋  Опубликовать материал", false) { startPublish() }
        emptyCopy.addView(emptyAction, LinearLayout.LayoutParams(dp(218), dp(42)))
        emptyState.addView(emptyCopy, LinearLayout.LayoutParams(0, -2, 1f))

        grid = RecyclerView(this).apply {
            clipToPadding = false
            setPadding(dp(5), dp(5), dp(5), dp(5))
            layoutManager = GridLayoutManager(this@MoonCatalogActivity,
                if (resources.configuration.screenWidthDp >= 1100) 3 else 2)
            itemAnimator = null
            setHasFixedSize(false)
            setItemViewCacheSize(10)
        }
        adapter = CatalogAdapter { item -> downloadItem(item) }
        grid.adapter = adapter
        contentFrame.addView(emptyState, android.widget.FrameLayout.LayoutParams(-1, -1))
        contentFrame.addView(grid, android.widget.FrameLayout.LayoutParams(-1, -1))
        library.addView(contentFrame, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            topMargin = dp(2)
        })

        val footer = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(8), dp(3), dp(8), dp(3))
        }
        footer.addView(moonCatalogArt("moon_catalog_moon"),
            LinearLayout.LayoutParams(dp(24), dp(24)))
        footer.addView(text("MOON COMMUNITY  ·  СКАЧИВАНИЕ ОТКРЫТО ВСЕМ", 8f,
            0xFF8E87A8.toInt(), true).apply { setPadding(dp(7), 0, 0, 0) },
            LinearLayout.LayoutParams(0, -2, 1f))
        root.addView(workspace, LinearLayout.LayoutParams(-1, 0, 1f))
        root.addView(footer, LinearLayout.LayoutParams(-1, dp(30)))
        setContentView(root)
    }'''

def replace_method(source: str, signature: str, next_signature: str, replacement: str, label: str) -> str:
    start = source.find(signature)
    if start < 0:
        raise ValueError(f"{label}: start marker missing")
    end = source.find(next_signature, start + len(signature))
    if end < 0:
        raise ValueError(f"{label}: end marker missing")
    return source[:start] + replacement.rstrip() + "\n\n    " + source[end:]


def main() -> None:
    if not JAVA.is_file() or not PROPERTIES.is_file():
        raise FileNotFoundError("MoonCatalogActivity.kt or gradle.properties missing")

    required_assets = (
        "moon_catalog_moon.webp",
        "moon_catalog_character.webp",
        "moon_catalog_crystal.webp",
        "moon_catalog_mods.webp",
        "moon_catalog_modpacks.webp",
        "moon_catalog_resources.webp",
        "moon_catalog_shaders.webp",
        "moon_catalog_builds.webp",
    )
    ASSET_TARGET.mkdir(parents=True, exist_ok=True)
    for name in required_assets:
        source = ASSET_SOURCE / name
        if not source.is_file():
            raise FileNotFoundError(f"Original Moon catalog art missing: {source}")
        shutil.copy2(source, ASSET_TARGET / name)

    catalog = JAVA.read_text(encoding="utf-8")
    catalog = replace_method(
        catalog,
        "    private fun buildInterface() {",
        "    private fun updateCategoryButtons(row: LinearLayout) {",
        BUILD_INTERFACE,
        "horizontal catalog screen"
    )

    update_categories = r'''    private fun updateCategoryButtons(row: LinearLayout) {
        for (index in 0 until row.childCount) {
            val child = row.getChildAt(index) as? LinearLayout ?: continue
            val id = child.tag as? String ?: ""
            val selected = id == selectedCategory
            child.background = gradient(
                if (selected) 0xFF6944D8.toInt() else 0xFF211B3C.toInt(),
                if (selected) 0xFF9A69FF.toInt() else 0xFF343050.toInt(),
                12
            )
            (child.getChildAt(1) as? TextView)?.setTextColor(
                if (selected) 0xFFFFFFFF.toInt() else 0xFFD8D0EA.toInt()
            )
        }
    }'''
    catalog = replace_method(
        catalog,
        "    private fun updateCategoryButtons(row: LinearLayout) {",
        "    private fun setCatalogMode(mine: Boolean) {",
        update_categories,
        "custom art category chips"
    )

    # Resolve assets by resource name so the patch remains independent of generated R import paths.
    art_helper = r'''    private fun moonCatalogArt(name: String): android.widget.ImageView =
        android.widget.ImageView(this).apply {
            val identifier = resources.getIdentifier(name, "drawable", packageName)
            if (identifier != 0) setImageResource(identifier)
            scaleType = android.widget.ImageView.ScaleType.FIT_CENTER
            contentDescription = name.replace("moon_catalog_", "Moon ")
        }

    private fun categoryArt(id: String): String = when (id) {
        "" -> "moon_catalog_crystal"
        "mods" -> "moon_catalog_mods"
        "modpacks" -> "moon_catalog_modpacks"
        "resource-packs" -> "moon_catalog_resources"
        "shaders" -> "moon_catalog_shaders"
        "builds" -> "moon_catalog_builds"
        "skins" -> "moon_catalog_character"
        else -> "moon_catalog_moon"
    }

'''
    if "private fun moonCatalogArt(name: String)" not in catalog:
        marker = "    private fun categoryTitle(id: String): String"
        if marker not in catalog:
            raise ValueError("Category helper insertion point missing")
        catalog = catalog.replace(marker, art_helper + marker, 1)

    JAVA.write_text(catalog, encoding="utf-8")

    properties = PROPERTIES.read_text(encoding="utf-8")
    for key, value in (
        ("launcher_version_code", "1089"),
        ("launcher_version_name", "0.6.17-alpha"),
    ):
        properties, count = re.subn(
            rf"(?m)^{re.escape(key)}=.*$",
            f"{key}={value}",
            properties
        )
        if count != 1:
            raise ValueError(f"Expected exactly one {key}; found {count}")
    PROPERTIES.write_text(properties, encoding="utf-8")

    check = JAVA.read_text(encoding="utf-8")
    for marker in (
        "SCREEN_ORIENTATION_SENSOR_LANDSCAPE",
        "orientation = LinearLayout.HORIZONTAL",
        "moonCatalogArt(\"moon_catalog_crystal\")",
        "moonCatalogArt(categoryArt(category.id))",
        "contentFrame.addView(emptyState",
        "contentFrame.addView(grid",
        "private fun moonCatalogArt(name: String)",
        "private fun categoryArt(id: String)",
    ):
        if marker not in check:
            raise AssertionError(f"Horizontal Moon Catalog feature missing: {marker}")
    if "launcher_version_code=1089" not in properties or "launcher_version_name=0.6.17-alpha" not in properties:
        raise AssertionError("Incorrect Alpha 36 version configuration")

    print("Alpha 36: Moon Catalog is a dedicated landscape interface.")
    print("Search, category filters and publishing live in a compact left rail.")
    print("Public library and horizontal empty-state artwork occupy the right content panel.")
    print("Original Moon-generated artwork is packaged as Android drawable resources.")
    print("Moon Launcher 0.6.17-alpha (build 1089) configured.")


if __name__ == "__main__":
    main()
