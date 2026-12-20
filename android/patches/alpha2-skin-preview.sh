#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"
VIEW="$JAVA/ui/view/MoonSkinPreviewView.kt"
ACCOUNT_FRAGMENT="$JAVA/ui/fragment/AccountFragment.kt"
ACCOUNT_WRAPPER="$JAVA/ui/subassembly/account/AccountViewWrapper.kt"
ACCOUNT_LAYOUT="$MODULE/src/main/res/layout/view_account.xml"

mkdir -p "$(dirname "$VIEW")"

cat > "$VIEW" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.util.AttributeSet
import android.view.View
import com.movtery.zalithlauncher.R
import java.io.File

/**
 * Lightweight, pixel-perfect 3D-style Minecraft skin preview.
 * It draws the six-face body parts directly from a standard 64x64 skin atlas.
 */
class MoonSkinPreviewView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : View(context, attrs, defStyleAttr) {

    private var skinBitmap: Bitmap? = null
    private val texturePaint = Paint().apply {
        isAntiAlias = false
        isFilterBitmap = false
        isDither = false
    }
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0x52000000
        style = Paint.Style.FILL
    }

    init {
        setSkinFile(null)
    }

    fun setSkinFile(file: File?) {
        val loaded = runCatching {
            if (file != null && file.isFile) BitmapFactory.decodeFile(file.absolutePath) else null
        }.getOrNull()
        skinBitmap = loaded?.takeIf { it.width == 64 && it.height == 64 } ?: loadDefaultSkin()
        invalidate()
    }

    private fun loadDefaultSkin(): Bitmap? {
        return runCatching {
            context.assets.open("steve.png").use { BitmapFactory.decodeStream(it) }
        }.getOrNull()
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val bitmap = skinBitmap ?: return

        val unit = minOf(width / 22f, height / 36f)
        if (unit <= 0f) return

        val depth = unit * 1.55f
        val depthY = unit * 0.82f
        val characterWidth = unit * 16f + depth
        val startX = (width - characterWidth) / 2f
        val baseY = height - unit * 1.4f
        val armY = baseY - unit * 24f
        val legY = baseY - unit * 12f
        val bodyY = baseY - unit * 24f
        val headY = baseY - unit * 32f

        canvas.drawOval(
            startX + unit * 2f,
            baseY - unit * 0.5f,
            startX + unit * 16f + depth,
            baseY + unit * 0.45f,
            shadowPaint
        )

        // Back limbs first, then torso and head.
        drawCube(canvas, bitmap, Rect(4, 20, 8, 32), Rect(0, 20, 4, 32),
            Rect(4, 16, 8, 20), startX + unit * 4f, legY, unit * 4f, unit * 12f, depth, depthY)
        drawCube(canvas, bitmap, Rect(20, 52, 24, 64), Rect(16, 52, 20, 64),
            Rect(20, 48, 24, 52), startX + unit * 8f, legY, unit * 4f, unit * 12f, depth, depthY)

        drawCube(canvas, bitmap, Rect(44, 20, 48, 32), Rect(40, 20, 44, 32),
            Rect(44, 16, 48, 20), startX, armY, unit * 4f, unit * 12f, depth, depthY)
        drawCube(canvas, bitmap, Rect(36, 52, 40, 64), Rect(32, 52, 36, 64),
            Rect(36, 48, 40, 52), startX + unit * 12f, armY, unit * 4f, unit * 12f, depth, depthY)

        drawCube(canvas, bitmap, Rect(20, 20, 28, 32), Rect(28, 20, 32, 32),
            Rect(20, 16, 28, 20), startX + unit * 4f, bodyY, unit * 8f, unit * 12f, depth, depthY)

        drawCube(canvas, bitmap, Rect(8, 8, 16, 16), Rect(16, 8, 24, 16),
            Rect(8, 0, 16, 8), startX + unit * 4f, headY, unit * 8f, unit * 8f, depth, depthY)

        // Transparent outer layers: sleeves, trousers, jacket and headwear.
        val pad = unit * 0.12f
        drawCube(canvas, bitmap, Rect(44, 36, 48, 48), Rect(40, 36, 44, 48),
            Rect(44, 32, 48, 36), startX - pad, armY - pad, unit * 4f + pad * 2f,
            unit * 12f + pad * 2f, depth + pad, depthY)
        drawCube(canvas, bitmap, Rect(52, 52, 56, 64), Rect(48, 52, 52, 64),
            Rect(52, 48, 56, 52), startX + unit * 12f - pad, armY - pad,
            unit * 4f + pad * 2f, unit * 12f + pad * 2f, depth + pad, depthY)
        drawCube(canvas, bitmap, Rect(4, 36, 8, 48), Rect(0, 36, 4, 48),
            Rect(4, 32, 8, 36), startX + unit * 4f - pad, legY - pad,
            unit * 4f + pad * 2f, unit * 12f + pad * 2f, depth + pad, depthY)
        drawCube(canvas, bitmap, Rect(4, 52, 8, 64), Rect(0, 52, 4, 64),
            Rect(4, 48, 8, 52), startX + unit * 8f - pad, legY - pad,
            unit * 4f + pad * 2f, unit * 12f + pad * 2f, depth + pad, depthY)
        drawCube(canvas, bitmap, Rect(20, 36, 28, 48), Rect(28, 36, 32, 48),
            Rect(20, 32, 28, 36), startX + unit * 4f - pad, bodyY - pad,
            unit * 8f + pad * 2f, unit * 12f + pad * 2f, depth + pad, depthY)
        drawCube(canvas, bitmap, Rect(40, 8, 48, 16), Rect(48, 8, 56, 16),
            Rect(40, 0, 48, 8), startX + unit * 4f - pad, headY - pad,
            unit * 8f + pad * 2f, unit * 8f + pad * 2f, depth + pad, depthY)
    }

    private fun drawCube(
        canvas: Canvas,
        bitmap: Bitmap,
        front: Rect,
        side: Rect,
        top: Rect,
        x: Float,
        y: Float,
        w: Float,
        h: Float,
        depth: Float,
        depthY: Float
    ) {
        // Top and right faces create the angled 3D silhouette.
        drawQuad(
            canvas, bitmap, top,
            floatArrayOf(
                x, y,
                x + w, y,
                x + w + depth, y - depthY,
                x + depth, y - depthY
            )
        )
        drawQuad(
            canvas, bitmap, side,
            floatArrayOf(
                x + w, y,
                x + w + depth, y - depthY,
                x + w + depth, y + h - depthY,
                x + w, y + h
            )
        )
        drawQuad(
            canvas, bitmap, front,
            floatArrayOf(
                x, y,
                x + w, y,
                x + w, y + h,
                x, y + h
            )
        )
    }

    private fun drawQuad(canvas: Canvas, bitmap: Bitmap, source: Rect, target: FloatArray) {
        val sourcePoints = floatArrayOf(
            source.left.toFloat(), source.top.toFloat(),
            source.right.toFloat(), source.top.toFloat(),
            source.right.toFloat(), source.bottom.toFloat(),
            source.left.toFloat(), source.bottom.toFloat()
        )
        val matrix = Matrix()
        if (!matrix.setPolyToPoly(sourcePoints, 0, target, 0, 4)) return

        val clip = Path().apply {
            moveTo(target[0], target[1])
            lineTo(target[2], target[3])
            lineTo(target[4], target[5])
            lineTo(target[6], target[7])
            close()
        }
        val save = canvas.save()
        canvas.clipPath(clip)
        canvas.drawBitmap(bitmap, matrix, texturePaint)
        canvas.restoreToCount(save)
    }
}
KOTLIN

cat > "$ACCOUNT_LAYOUT" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<com.movtery.zalithlauncher.ui.layout.AnimConstraintLayout xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:app="http://schemas.android.com/apk/res-auto"
    xmlns:tools="http://schemas.android.com/tools"
    android:layout_width="wrap_content"
    android:layout_height="wrap_content"
    android:minWidth="@dimen/_160sdp"
    android:paddingHorizontal="@dimen/_8sdp"
    android:paddingVertical="@dimen/_6sdp"
    android:background="?android:attr/selectableItemBackgroundBorderless">

    <!-- Kept as a hidden binding for existing account/avatar integrations. -->
    <ImageView
        android:id="@+id/user_icon"
        android:layout_width="0dp"
        android:layout_height="0dp"
        android:visibility="gone"
        android:src="@drawable/ic_help"
        tools:ignore="ContentDescription" />

    <TextView
        android:id="@+id/user_name"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginBottom="@dimen/_2sdp"
        android:gravity="center"
        android:textSize="@dimen/_16ssp"
        android:textStyle="bold"
        app:layout_constraintBottom_toTopOf="@+id/skin_preview"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toTopOf="parent"
        tools:text="NaLune" />

    <com.movtery.zalithlauncher.ui.view.MoonSkinPreviewView
        android:id="@+id/skin_preview"
        android:layout_width="@dimen/_150sdp"
        android:layout_height="@dimen/_178sdp"
        app:layout_constraintBottom_toTopOf="@+id/account_type"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toBottomOf="@id/user_name" />

    <TextView
        android:id="@+id/account_type"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_2sdp"
        android:textSize="@dimen/_12ssp"
        app:layout_constraintBottom_toTopOf="@+id/upload_skin_button"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toBottomOf="@id/skin_preview"
        tools:text="Moon Account" />

    <com.movtery.zalithlauncher.ui.view.AnimButton
        android:id="@+id/upload_skin_button"
        android:layout_width="0dp"
        android:layout_height="wrap_content"
        android:layout_marginTop="@dimen/_8sdp"
        android:text="Загрузить скин PNG"
        android:textAllCaps="false"
        app:layout_constraintBottom_toBottomOf="parent"
        app:layout_constraintEnd_toEndOf="parent"
        app:layout_constraintStart_toStartOf="parent"
        app:layout_constraintTop_toBottomOf="@id/account_type" />

</com.movtery.zalithlauncher.ui.layout.AnimConstraintLayout>
XML

python3 - "$ACCOUNT_WRAPPER" "$ACCOUNT_FRAGMENT" <<'PY'
from pathlib import Path
import sys

wrapper_path, fragment_path = map(Path, sys.argv[1:3])

wrapper = wrapper_path.read_text(encoding="utf-8")
if "skinPreview.setSkinFile" not in wrapper:
    anchor = "import com.movtery.zalithlauncher.utils.skin.SkinLoader\n"
    if anchor not in wrapper:
        raise SystemExit("Cannot locate SkinLoader import in AccountViewWrapper.")
    wrapper = wrapper.replace(
        anchor,
        anchor + "import java.io.File\n",
        1
    )
    anchor = "                    userIcon.setImageDrawable(ContextCompat.getDrawable(mContext, R.drawable.ic_help))\n"
    if anchor not in wrapper:
        raise SystemExit("Cannot locate empty-account avatar branch.")
    wrapper = wrapper.replace(
        anchor,
        anchor + "                    skinPreview.setSkinFile(null)\n                    uploadSkinButton.visibility = View.GONE\n",
        1
    )
    anchor = "            userName.text = account.username\n"
    if anchor not in wrapper:
        raise SystemExit("Cannot locate account name binding.")
    wrapper = wrapper.replace(
        anchor,
        "            skinPreview.setSkinFile(File(mContext.getDir(\"moon_skins\", android.content.Context.MODE_PRIVATE), account.uniqueUUID + \".png\"))\n"
        "            uploadSkinButton.visibility = View.VISIBLE\n"
        + anchor,
        1
    )
wrapper_path.write_text(wrapper, encoding="utf-8")

fragment = fragment_path.read_text(encoding="utf-8")
imports = [
    "import android.graphics.BitmapFactory",
    "import android.net.Uri",
    "import androidx.activity.result.ActivityResultLauncher",
    "import androidx.activity.result.contract.ActivityResultContracts",
    "import java.io.ByteArrayOutputStream",
]
anchor = "import android.os.Bundle\n"
if not all(line in fragment for line in imports):
    if anchor not in fragment:
        raise SystemExit("Cannot locate AccountFragment Android imports.")
    fragment = fragment.replace(
        anchor,
        anchor + "\n".join(line for line in imports if line not in fragment) + "\n",
        1
    )

fields = (
    "    private var skinPicker: ActivityResultLauncher<Array<String>>? = null\n"
    "    private var skinPickerTargetUuid: String? = null\n"
)
if "private var skinPicker:" not in fragment:
    anchor = "    private val mAccountAdapter = AccountAdapter(mAccountsData)\n"
    if anchor not in fragment:
        raise SystemExit("Cannot locate AccountFragment account adapter field.")
    fragment = fragment.replace(anchor, anchor + fields, 1)

on_create = '''    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        skinPicker = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
            uri?.let { selectedUri ->
                val targetUuid = skinPickerTargetUuid
                if (targetUuid.isNullOrBlank()) {
                    Toast.makeText(requireContext(), "Сначала выбери игровой аккаунт.", Toast.LENGTH_LONG).show()
                    return@registerForActivityResult
                }
                val resolver = requireContext().contentResolver
                val appContext = requireContext().applicationContext
                val selectedAccount = AccountsManager.allAccounts.firstOrNull {
                    it.uniqueUUID == targetUuid
                } ?: run {
                    Toast.makeText(appContext, "Игровой аккаунт больше не найден.", Toast.LENGTH_LONG).show()
                    return@registerForActivityResult
                }
                Task.runTask {
                    saveSkinFromGallery(resolver, selectedUri, targetUuid)
                }.ended(TaskExecutors.getAndroidUI()) { message ->
                    mAccountViewWrapper.refreshAccountInfo()
                    mAccountAdapter.notifyDataSetChanged()
                    Toast.makeText(appContext, message, Toast.LENGTH_LONG).show()
                }.onThrowable { error ->
                    TaskExecutors.runInUIThread {
                        if (isAdded) {
                            Toast.makeText(
                                appContext,
                                "Не удалось загрузить скин: " + (error.message ?: "ошибка"),
                                Toast.LENGTH_LONG
                            ).show()
                        }
                    }
                }.execute()
            }
        }
    }
'''
'''
if "override fun onCreate(savedInstanceState: Bundle?)" not in fragment:
    anchor = "    override fun onCreateView(\n"
    if anchor not in fragment:
        raise SystemExit("Cannot locate AccountFragment onCreateView().")
    fragment = fragment.replace(anchor, on_create + anchor, 1)

button = '''            viewAccount.uploadSkinButton.setOnClickListener {
                val account = AccountsManager.currentAccount
                if (account == null) {
                    Toast.makeText(context, "Сначала выбери игровой аккаунт.", Toast.LENGTH_LONG).show()
                } else {
                    skinPickerTargetUuid = account.uniqueUUID
                    skinPicker?.launch(arrayOf("image/png"))
                }
            }

'''
if "viewAccount.uploadSkinButton.setOnClickListener" not in fragment:
    anchor = "            accountsRecycler.adapter = mAccountAdapter\n"
    if anchor not in fragment:
        raise SystemExit("Cannot locate accountsRecycler adapter setup.")
    fragment = fragment.replace(anchor, anchor + "\n" + button, 1)

save_method = '''    private fun saveSkinFromGallery(
        resolver: android.content.ContentResolver,
        uri: Uri,
        accountUuid: String
    ) {
        val bytes = resolver.openInputStream(uri)?.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            var total = 0
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                total += count
                require(total <= 1024 * 1024) { "PNG-файл должен быть не больше 1 МБ." }
                output.write(buffer, 0, count)
            }
            output.toByteArray()
        } ?: error("Не удалось прочитать выбранный PNG-файл.")

        require(
            bytes.size >= 8 &&
                bytes[0] == 0x89.toByte() &&
                bytes[1] == 0x50.toByte() &&
                bytes[2] == 0x4E.toByte() &&
                bytes[3] == 0x47.toByte()
        ) { "Выбери изображение в формате PNG." }

        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        require(options.outWidth == 64 && options.outHeight == 64) {
            "Размер скина Minecraft должен быть 64 × 64 пикселя."
        }

        val validationBitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            ?: error("PNG-файл повреждён или не поддерживается.")
        validationBitmap.recycle()

        val skinFile = File(requireContext().getDir("moon_skins", android.content.Context.MODE_PRIVATE), accountUuid + ".png")
        val parent = skinFile.parentFile ?: error("Не удалось определить папку скинов.")
        if (!parent.exists() && !parent.mkdirs()) {
            error("Не удалось создать папку для скинов.")
        }

        val temporaryFile = File(parent, skinFile.name + ".tmp")
        temporaryFile.writeBytes(bytes)
        if (skinFile.exists() && !skinFile.delete()) {
            temporaryFile.delete()
            error("Не удалось заменить предыдущий скин.")
        }
        if (!temporaryFile.renameTo(skinFile)) {
            temporaryFile.delete()
            error("Не удалось сохранить новый скин.")
        }
    }

'''
if "private fun saveSkinFromGallery(" not in fragment:
    anchor = "    private fun localLogin() {\n"
    if anchor not in fragment:
        raise SystemExit("Cannot locate localLogin() insertion point.")
    fragment = fragment.replace(anchor, save_method + anchor, 1)
fragment_path.write_text(fragment, encoding="utf-8")

print("Added per-account 64x64 PNG skin upload and an in-panel 3D-style character preview.")
PY
