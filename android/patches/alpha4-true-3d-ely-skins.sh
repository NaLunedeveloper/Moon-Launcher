#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"
VIEW="$JAVA/ui/view/MoonSkinPreviewView.kt"
WRAPPER="$JAVA/ui/subassembly/account/AccountViewWrapper.kt"
ACCOUNT_MODEL="$MODULE/src/main/java/net/kdt/pojavlaunch/value/MinecraftAccount.java"
ELY="$JAVA/utils/skin/ElySkinDownloader.kt"

mkdir -p "$(dirname "$VIEW")" "$(dirname "$ELY")"

cat > "$VIEW" <<'KOTLIN'
package com.movtery.zalithlauncher.ui.view

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.util.AttributeSet
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.os.SystemClock
import java.io.File
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.cos
import kotlin.math.sqrt
import kotlin.math.tan

private data class MoonVec3(val x: Float, val y: Float, val z: Float) {
    operator fun plus(other: MoonVec3) = MoonVec3(x + other.x, y + other.y, z + other.z)
    operator fun minus(other: MoonVec3) = MoonVec3(x - other.x, y - other.y, z - other.z)
    operator fun times(value: Float) = MoonVec3(x * value, y * value, z * value)
    fun dot(other: MoonVec3) = x * other.x + y * other.y + z * other.z
    fun length() = sqrt(dot(this))
    fun normalized(): MoonVec3 {
        val length = length().coerceAtLeast(0.0001f)
        return this * (1f / length)
    }
}

private data class MoonSkinFace(
    val origin: MoonVec3,
    val axisU: MoonVec3,
    val axisV: MoonVec3,
    val normal: MoonVec3,
    val width: Int,
    val height: Int,
    val pixels: IntArray,
    val shade: Float
)

private data class MoonVisibleFace(
    val face: MoonSkinFace,
    val origin: MoonVec3,
    val axisU: MoonVec3,
    val axisV: MoonVec3,
    val normal: MoonVec3,
    val depth: Float
)

/**
 * Perspective 3D Minecraft player preview.
 *
 * The player is a six-part cuboid mesh with a separate transparent overlay mesh.
 * Each visible texture pixel is projected as two coloured triangles, so all six
 * sides remain textured while the model is dragged around its vertical axis.
 */
class MoonSkinPreviewView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
    defStyleAttr: Int = 0
) : View(context, attrs, defStyleAttr) {

    private var mesh: List<MoonSkinFace> = emptyList()
    private var rotationY = -0.22f
    private var angularVelocity = 0f
    private var lastTouchX = 0f
    private var lastTouchTime = 0L
    private var lastFrameTime = 0L
    private var skinKey = ""
    private val touchSlop = ViewConfiguration.get(context).scaledTouchSlop

    private val meshPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        // drawVertices multiplies per-vertex skin colors by the Paint color.
        // WHITE preserves the source texture instead of turning every face black.
        color = android.graphics.Color.WHITE
        style = Paint.Style.FILL
        isDither = false
    }
    private val shadowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = 0x56000000
        style = Paint.Style.FILL
    }
    private val shadowRect = RectF()
    private var vertices = FloatArray(0)
    private var colors = IntArray(0)
    private var vertexFloatCount = 0
    private var vertexCount = 0

    init {
        isClickable = true
        // drawVertices uses the software Canvas path on devices with inconsistent GPU support.
        setLayerType(View.LAYER_TYPE_SOFTWARE, null)
        setSkinFile(null)
    }

    /**
     * modelHint may be "slim", "classic", or null (detect from the skin atlas).
     */
    fun setSkinFile(file: File?, modelHint: String? = null) {
        val key = (file?.absolutePath ?: "default") + ":" +
            (file?.lastModified() ?: 0L) + ":" + (modelHint ?: "auto")
        if (key == skinKey && mesh.isNotEmpty()) return
        val bitmap = runCatching {
            if (file != null && file.isFile) BitmapFactory.decodeFile(file.absolutePath) else null
        }.getOrNull() ?: loadDefaultSkin()
        mesh = if (bitmap != null) {
            try {
                buildPlayerMesh(bitmap, modelHint)
            } finally {
                bitmap.recycle()
            }
        } else emptyList()
        skinKey = key
        invalidate()
    }

    private fun loadDefaultSkin(): Bitmap? = runCatching {
        context.assets.open("steve.png").use { BitmapFactory.decodeStream(it) }
    }.getOrNull()

    private fun buildPlayerMesh(bitmap: Bitmap, modelHint: String?): List<MoonSkinFace> {
        val sourceWidth = bitmap.width
        val sourceHeight = bitmap.height
        if (sourceWidth < 64 || sourceWidth % 64 != 0 ||
            !(sourceHeight == sourceWidth || sourceHeight * 2 == sourceWidth)
        ) return emptyList()

        val scale = sourceWidth / 64
        val legacy = sourceHeight * 2 == sourceWidth
        val atlas = IntArray(64 * 64)
        for (y in 0 until 64) {
            for (x in 0 until 64) {
                val sx = x * scale
                val sy = y * scale
                if (sx < sourceWidth && sy < sourceHeight) {
                    atlas[y * 64 + x] = bitmap.getPixel(sx, sy)
                }
            }
        }

        if (legacy) {
            mirrorLegacyLimb(atlas, 0, 16, 16, 48, 4, 12, 4)
            mirrorLegacyLimb(atlas, 40, 16, 32, 48, 4, 12, 4)
        }

        val detectedSlim = (atlas[20 * 64 + 54] ushr 24) == 0
        val armWidth = if (modelHint.equals("slim", ignoreCase = true) ||
            (modelHint == null && detectedSlim && !legacy)
        ) 3 else 4

        val faces = ArrayList<MoonSkinFace>(72)
        addBox(faces, atlas, -4f, 24f, -4f, 8, 8, 8, 0, 0, 0f, 1f)
        addBox(faces, atlas, -4f, 24f, -4f, 8, 8, 8, 32, 0, 0.48f, 1f)

        addBox(faces, atlas, -4f, 12f, -2f, 8, 12, 4, 16, 16, 0f, 0.92f)
        addBox(faces, atlas, -4f, 12f, -2f, 8, 12, 4, 16, 32, 0.25f, 0.92f)

        addBox(faces, atlas, -4f - armWidth, 12f, -2f, armWidth, 12, 4, 40, 16, 0f, 0.86f)
        addBox(faces, atlas, -4f - armWidth, 12f, -2f, armWidth, 12, 4, 40, 32, 0.25f, 0.86f)
        addBox(faces, atlas, 4f, 12f, -2f, armWidth, 12, 4, 32, 48, 0f, 0.86f)
        addBox(faces, atlas, 4f, 12f, -2f, armWidth, 12, 4, 48, 48, 0.25f, 0.86f)

        addBox(faces, atlas, -4f, 0f, -2f, 4, 12, 4, 0, 16, 0f, 0.9f)
        addBox(faces, atlas, -4f, 0f, -2f, 4, 12, 4, 0, 32, 0.25f, 0.9f)
        addBox(faces, atlas, 0f, 0f, -2f, 4, 12, 4, 16, 48, 0f, 0.9f)
        addBox(faces, atlas, 0f, 0f, -2f, 4, 12, 4, 0, 48, 0.25f, 0.9f)
        return faces
    }

    private fun mirrorLegacyLimb(
        atlas: IntArray,
        sourceU: Int,
        sourceV: Int,
        destinationU: Int,
        destinationV: Int,
        width: Int,
        height: Int,
        depth: Int
    ) {
        fun copy(sx: Int, sy: Int, dx: Int, dy: Int, w: Int, h: Int) {
            for (y in 0 until h) {
                for (x in 0 until w) {
                    atlas[(dy + y) * 64 + dx + x] =
                        atlas[(sy + y) * 64 + sx + (w - 1 - x)]
                }
            }
        }
        copy(sourceU + depth, sourceV, destinationU + depth, destinationV, width, depth)
        copy(sourceU + depth + width, sourceV, destinationU + depth + width, destinationV, width, depth)
        copy(sourceU, sourceV + depth, destinationU + depth + width, destinationV + depth, depth, height)
        copy(sourceU + depth, sourceV + depth, destinationU + depth, destinationV + depth, width, height)
        copy(sourceU + depth + width, sourceV + depth, destinationU, destinationV + depth, depth, height)
        copy(sourceU + depth * 2 + width, sourceV + depth, destinationU + depth * 2 + width, destinationV + depth, width, height)
    }

    private fun addBox(
        out: MutableList<MoonSkinFace>,
        atlas: IntArray,
        x: Float,
        y: Float,
        z: Float,
        width: Int,
        height: Int,
        depth: Int,
        u: Int,
        v: Int,
        inflate: Float,
        bodyShade: Float
    ) {
        val x0 = x - inflate
        val y0 = y - inflate
        val z0 = z - inflate
        val x1 = x + width + inflate
        val y1 = y + height + inflate
        val z1 = z + depth + inflate
        val scaleU = (width + inflate * 2f) / width
        val scaleV = (height + inflate * 2f) / height
        val scaleD = (depth + inflate * 2f) / depth

        fun add(
            origin: MoonVec3,
            axisU: MoonVec3,
            axisV: MoonVec3,
            normal: MoonVec3,
            pixelWidth: Int,
            pixelHeight: Int,
            uvX: Int,
            uvY: Int,
            shade: Float
        ) {
            val pixels = IntArray(pixelWidth * pixelHeight)
            for (py in 0 until pixelHeight) {
                for (px in 0 until pixelWidth) {
                    pixels[py * pixelWidth + px] = atlas[(uvY + py) * 64 + uvX + px]
                }
            }
            out += MoonSkinFace(
                origin, axisU, axisV, normal, pixelWidth, pixelHeight, pixels, shade * bodyShade
            )
        }

        // Front (+Z), back (-Z), right (-X), left (+X), top (+Y), bottom (-Y).
        add(MoonVec3(x0, y1, z1), MoonVec3(scaleU, 0f, 0f), MoonVec3(0f, -scaleV, 0f),
            MoonVec3(0f, 0f, 1f), width, height, u + depth, v + depth, 1f)
        add(MoonVec3(x1, y1, z0), MoonVec3(-scaleU, 0f, 0f), MoonVec3(0f, -scaleV, 0f),
            MoonVec3(0f, 0f, -1f), width, height, u + depth * 2 + width, v + depth, 0.78f)
        add(MoonVec3(x0, y1, z0), MoonVec3(0f, 0f, scaleD), MoonVec3(0f, -scaleV, 0f),
            MoonVec3(-1f, 0f, 0f), depth, height, u, v + depth, 0.82f)
        add(MoonVec3(x1, y1, z1), MoonVec3(0f, 0f, -scaleD), MoonVec3(0f, -scaleV, 0f),
            MoonVec3(1f, 0f, 0f), depth, height, u + depth + width, v + depth, 0.82f)
        add(MoonVec3(x0, y1, z0), MoonVec3(scaleU, 0f, 0f), MoonVec3(0f, 0f, scaleD),
            MoonVec3(0f, 1f, 0f), width, depth, u + depth, v, 1.08f)
        add(MoonVec3(x0, y0, z1), MoonVec3(scaleU, 0f, 0f), MoonVec3(0f, 0f, -scaleD),
            MoonVec3(0f, -1f, 0f), width, depth, u + depth + width, v, 0.58f)
    }

    private fun rotateY(value: MoonVec3, angle: Float): MoonVec3 {
        val c = cos(angle)
        val s = sin(angle)
        return MoonVec3(value.x * c + value.z * s, value.y, -value.x * s + value.z * c)
    }

    private fun ensureCapacity(verticesNeeded: Int) {
        val floatsNeeded = verticesNeeded * 2
        if (vertices.size < floatsNeeded) {
            val next = max(floatsNeeded, max(4096, vertices.size * 2))
            vertices = FloatArray(next)
            colors = IntArray(next / 2)
        }
    }

    private fun project(
        point: MoonVec3,
        eye: MoonVec3,
        forward: MoonVec3,
        right: MoonVec3,
        up: MoonVec3,
        focal: Float,
        out: FloatArray,
        offset: Int
    ): Boolean {
        val delta = point - eye
        val depth = delta.dot(forward)
        if (depth <= 0.5f) return false
        out[offset] = width * 0.5f + focal * delta.dot(right) / depth
        out[offset + 1] = height * 0.53f - focal * delta.dot(up) / depth
        return true
    }

    private fun shadeColor(color: Int, amount: Float): Int {
        val alpha = (color ushr 24) and 0xFF
        if (alpha < 16) return 0
        val red = (((color shr 16) and 0xFF) * amount).toInt().coerceIn(0, 255)
        val green = (((color shr 8) and 0xFF) * amount).toInt().coerceIn(0, 255)
        val blue = ((color and 0xFF) * amount).toInt().coerceIn(0, 255)
        return (alpha shl 24) or (red shl 16) or (green shl 8) or blue
    }

    private fun addTriangle(
        points: FloatArray,
        a: Int,
        b: Int,
        c: Int,
        color: Int
    ) {
        vertices[vertexFloatCount++] = points[a]
        vertices[vertexFloatCount++] = points[a + 1]
        vertices[vertexFloatCount++] = points[b]
        vertices[vertexFloatCount++] = points[b + 1]
        vertices[vertexFloatCount++] = points[c]
        vertices[vertexFloatCount++] = points[c + 1]
        repeat(3) { colors[vertexCount++] = color }
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (mesh.isEmpty() || width <= 0 || height <= 0) return

        val totalPixels = mesh.sumOf { it.pixels.size }
        ensureCapacity(totalPixels * 6)
        vertexFloatCount = 0
        vertexCount = 0

        shadowRect.set(width * 0.26f, height * 0.86f, width * 0.74f, height * 0.92f)
        canvas.drawOval(shadowRect, shadowPaint)

        val eye = MoonVec3(0f, 18f, 48f)
        val target = MoonVec3(0f, 16f, 0f)
        val forward = (target - eye).normalized()
        val right = MoonVec3(
            forward.y * 0f - forward.z * 1f,
            forward.z * 0f - forward.x * 0f,
            forward.x * 1f - forward.y * 0f
        ).normalized()
        val up = MoonVec3(
            right.y * forward.z - right.z * forward.y,
            right.z * forward.x - right.x * forward.z,
            right.x * forward.y - right.y * forward.x
        ).normalized()
        val focal = (height * 0.5f) / tan(Math.toRadians(24.0)).toFloat()
        val light = MoonVec3(-0.35f, 0.85f, 0.55f).normalized()

        val visible = ArrayList<MoonVisibleFace>(mesh.size)
        for (face in mesh) {
            val origin = rotateY(face.origin, rotationY)
            val axisU = rotateY(face.axisU, rotationY)
            val axisV = rotateY(face.axisV, rotationY)
            val normal = rotateY(face.normal, rotationY)
            val center = origin + axisU * (face.width * 0.5f) + axisV * (face.height * 0.5f)
            if (normal.dot(eye - center) <= 0f) continue
            val depth = (center - eye).dot(forward)
            if (depth > 0.5f) visible += MoonVisibleFace(face, origin, axisU, axisV, normal, depth)
        }
        visible.sortByDescending { it.depth }

        val projected = FloatArray(8)
        for (visibleFace in visible) {
            val face = visibleFace.face
            val normalLight = max(0f, visibleFace.normal.dot(light))
            val shade = (face.shade * (0.70f + normalLight * 0.34f)).coerceIn(0.35f, 1.15f)
            for (py in 0 until face.height) {
                for (px in 0 until face.width) {
                    val sourceColor = face.pixels[py * face.width + px]
                    val pixelColor = shadeColor(sourceColor, shade)
                    if (pixelColor == 0) continue

                    val p00 = visibleFace.origin + visibleFace.axisU * px.toFloat() + visibleFace.axisV * py.toFloat()
                    val p10 = p00 + visibleFace.axisU
                    val p01 = p00 + visibleFace.axisV
                    val p11 = p10 + visibleFace.axisV
                    if (!project(p00, eye, forward, right, up, focal, projected, 0) ||
                        !project(p10, eye, forward, right, up, focal, projected, 2) ||
                        !project(p11, eye, forward, right, up, focal, projected, 4) ||
                        !project(p01, eye, forward, right, up, focal, projected, 6)
                    ) continue

                    addTriangle(projected, 0, 2, 4, pixelColor)
                    addTriangle(projected, 0, 4, 6, pixelColor)
                }
            }
        }

        if (vertexCount > 0) {
            canvas.drawVertices(
                Canvas.VertexMode.TRIANGLES,
                vertexFloatCount,
                vertices,
                0,
                null,
                0,
                colors,
                0,
                null,
                0,
                0,
                meshPaint
            )
        }

        applyInertia()
    }

    private fun applyInertia() {
        if (abs(angularVelocity) < 0.00008f) {
            angularVelocity = 0f
            return
        }
        val now = SystemClock.uptimeMillis()
        if (lastFrameTime == 0L) lastFrameTime = now
        val delta = (now - lastFrameTime).coerceIn(1L, 32L)
        lastFrameTime = now
        rotationY += angularVelocity * delta
        angularVelocity *= 0.90f
        postInvalidateOnAnimation()
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                lastTouchX = event.x
                lastTouchTime = SystemClock.uptimeMillis()
                angularVelocity = 0f
                lastFrameTime = 0L
                parent?.requestDisallowInterceptTouchEvent(true)
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val now = SystemClock.uptimeMillis()
                val deltaX = event.x - lastTouchX
                val deltaTime = (now - lastTouchTime).coerceAtLeast(1L)
                rotationY += deltaX * 0.012f
                angularVelocity = (deltaX * 0.012f / deltaTime).coerceIn(-0.012f, 0.012f)
                lastTouchX = event.x
                lastTouchTime = now
                invalidate()
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                performClick()
                if (abs(angularVelocity) > 0.00008f) {
                    lastFrameTime = 0L
                    postInvalidateOnAnimation()
                }
                return true
            }
        }
        return true
    }

    override fun performClick(): Boolean {
        super.performClick()
        return true
    }
}
KOTLIN

cat > "$ELY" <<'KOTLIN'
package com.movtery.zalithlauncher.utils.skin

import android.graphics.BitmapFactory
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Locale

/**
 * Public Ely.by Skin System adapter. It fetches only public skin textures by nickname;
 * it never requests or stores Ely.by account passwords or access tokens.
 *
 * API reference: https://docs.ely.by/ru/skins-system.html
 */
object ElySkinDownloader {
    private const val BASE = "https://skinsystem.ely.by"
    private const val MAX_BYTES = 2 * 1024 * 1024
    private const val CACHE_TTL = 10 * 60 * 1000L

    @JvmStatic
    fun downloadSkin(nickname: String, destination: File): String? {
        val cleanName = nickname.trim()
        if (!cleanName.matches(Regex("^[A-Za-z0-9_]{1,16}$"))) return null

        val modelFile = File(destination.absolutePath + ".ely-model")
        if (destination.isFile && destination.length() > 0 &&
            modelFile.isFile && System.currentTimeMillis() - modelFile.lastModified() < CACHE_TTL
        ) {
            return modelFile.readText().trim().takeIf { it == "slim" || it == "classic" }
        }

        val encoded = URLEncoder.encode(cleanName, "UTF-8")
        val textureInfo = requestText("$BASE/textures/$encoded?version=2")
            ?.let { runCatching { JSONObject(it) }.getOrNull() }
        val skinInfo = textureInfo?.optJSONObject("SKIN")
        val model = skinInfo?.optJSONObject("metadata")?.optString("model")
            ?.lowercase(Locale.ROOT)?.takeIf { it == "slim" } ?: "classic"

        val officialSkinUrl = "$BASE/skins/$encoded.png"
        var bytes = requestBytes(officialSkinUrl)
        if (bytes == null) {
            val textureUrl = skinInfo?.optString("url").orEmpty()
            if (isAllowedTextureUrl(textureUrl)) bytes = requestBytes(upgradeKnownHttpUrl(textureUrl))
        }
        if (bytes == null || !isValidSkinPng(bytes)) return null

        destination.parentFile?.let { parent ->
            if (!parent.exists() && !parent.mkdirs()) return null
        }
        val temporary = File(destination.parentFile, destination.name + ".ely.tmp")
        return runCatching {
            temporary.writeBytes(bytes)
            if (destination.exists() && !destination.delete()) {
                temporary.delete()
                return null
            }
            if (!temporary.renameTo(destination)) {
                temporary.delete()
                return null
            }
            modelFile.writeText(model)
            model
        }.getOrNull()
    }

    private fun isAllowedTextureUrl(value: String): Boolean {
        if (value.isBlank()) return false
        val host = runCatching { URL(value).host.lowercase(Locale.ROOT) }.getOrNull() ?: return false
        return host == "ely.by" || host.endsWith(".ely.by") || host == "textures.minecraft.net"
    }

    private fun upgradeKnownHttpUrl(value: String): String {
        if (!value.startsWith("http://", true)) return value
        val host = runCatching { URL(value).host.lowercase(Locale.ROOT) }.getOrNull().orEmpty()
        return if (host == "ely.by" || host.endsWith(".ely.by")) {
            "https://" + value.substringAfter("://")
        } else value
    }

    private fun requestText(address: String): String? {
        val bytes = requestBytes(address) ?: return null
        return runCatching { String(bytes, Charsets.UTF_8) }.getOrNull()
    }

    private fun requestBytes(address: String): ByteArray? {
        val primary = requestBytesOnce(address)
        if (primary != null) return primary

        // Ely.by documents the Skin System on HTTP. Prefer HTTPS, then fall back
        // only for Ely.by-owned hosts; keep Minecraft texture CDN requests HTTPS-only.
        val host = runCatching { URL(address).host.lowercase(Locale.ROOT) }.getOrNull().orEmpty()
        val isElyHost = host == "skinsystem.ely.by" || host == "ely.by" || host.endsWith(".ely.by")
        if (address.startsWith("https://", true) && isElyHost) {
            return requestBytesOnce("http://" + address.substringAfter("://"))
        }
        return null
    }

    private fun requestBytesOnce(address: String): ByteArray? {
        var connection: HttpURLConnection? = null
        return try {
            connection = (URL(address).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 8_000
                readTimeout = 12_000
                instanceFollowRedirects = true
                useCaches = true
                setRequestProperty("Accept", "application/json,image/png,*/*")
                setRequestProperty("User-Agent", "MoonLauncher/0.5.0-alpha4")
            }
            val status = connection.responseCode
            if (status !in 200..299) return null
            if (connection.contentLengthLong > MAX_BYTES) return null
            val input = connection.inputStream
            val output = ByteArrayOutputStream()
            input.use {
                val buffer = ByteArray(8192)
                while (true) {
                    val count = it.read(buffer)
                    if (count < 0) break
                    output.write(buffer, 0, count)
                    if (output.size() > MAX_BYTES) return null
                }
            }
            output.toByteArray()
        } catch (_: Exception) {
            null
        } finally {
            connection?.disconnect()
        }
    }

    private fun isValidSkinPng(bytes: ByteArray): Boolean {
        if (bytes.size < 24 ||
            bytes[0] != 0x89.toByte() || bytes[1] != 0x50.toByte() ||
            bytes[2] != 0x4E.toByte() || bytes[3] != 0x47.toByte()
        ) return false
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        val width = options.outWidth
        val height = options.outHeight
        return width >= 64 && width <= 1024 && width % 64 == 0 &&
            (height == width || height * 2 == width)
    }
}
KOTLIN

python3 - "$WRAPPER" "$ACCOUNT_MODEL" <<'PY'
from pathlib import Path
import sys

wrapper_path, account_path = map(Path, sys.argv[1:3])
wrapper = wrapper_path.read_text(encoding="utf-8")

imports = [
    "import com.movtery.zalithlauncher.task.Task",
    "import com.movtery.zalithlauncher.task.TaskExecutors",
    "import com.movtery.zalithlauncher.utils.path.PathManager",
    "import com.movtery.zalithlauncher.utils.skin.ElySkinDownloader",
    "import java.io.File",
]
anchor = "import com.movtery.zalithlauncher.utils.skin.SkinLoader\n"
if not all(line in wrapper for line in imports):
    if anchor not in wrapper:
        raise SystemExit("Cannot locate AccountViewWrapper imports.")
    wrapper = wrapper.replace(anchor, anchor + "\n".join(line for line in imports if line not in wrapper) + "\n", 1)

old = '            skinPreview.setSkinFile(File(mContext.getDir("moon_skins", android.content.Context.MODE_PRIVATE), account.uniqueUUID + ".png"))'
new = '''            val customSkin = File(mContext.getDir("moon_skins", android.content.Context.MODE_PRIVATE), account.uniqueUUID + ".png")
            val syncedSkin = File(PathManager.DIR_USER_SKIN, account.uniqueUUID + ".png")
            val isElyAccount = account.accountType.equals("Ely.by", true) ||
                account.otherBaseUrl?.contains("ely.by", true) == true
            skinPreview.setSkinFile(if (customSkin.isFile) customSkin else syncedSkin.takeIf { it.isFile })
            if (isElyAccount && !customSkin.isFile) {
                val selectedUuid = account.uniqueUUID
                Task.runTask {
                    ElySkinDownloader.downloadSkin(account.username, syncedSkin)
                }.ended(TaskExecutors.getAndroidUI()) { model ->
                    if (AccountsManager.currentAccount?.uniqueUUID == selectedUuid &&
                        !customSkin.isFile && model != null
                    ) {
                        skinPreview.setSkinFile(syncedSkin, model)
                    }
                }.execute()
            }'''
if old not in wrapper:
    if new not in wrapper:
        raise SystemExit("Cannot locate the generated skin preview call in AccountViewWrapper.")
else:
    wrapper = wrapper.replace(old, new, 1)
wrapper_path.write_text(wrapper, encoding="utf-8")

account = account_path.read_text(encoding="utf-8")
if "ElySkinDownloader" not in account:
    anchor = "import com.movtery.zalithlauncher.utils.skin.SkinFileDownloader;\n"
    if anchor not in account:
        raise SystemExit("Cannot locate MinecraftAccount skin imports.")
    account = account.replace(anchor, anchor + "import com.movtery.zalithlauncher.utils.skin.ElySkinDownloader;\n", 1)

old = '''    public void updateOtherSkin() {
        updateSkin(StringUtilsKt.removeSuffix(otherBaseUrl, "/") + "/sessionserver/");
    }'''
new = '''    public void updateOtherSkin() {
        String lowerBase = otherBaseUrl == null ? "" : otherBaseUrl.toLowerCase(Locale.ROOT);
        boolean isElyAccount = "Ely.by".equalsIgnoreCase(accountType) || lowerBase.contains("ely.by");
        if (isElyAccount) {
            File skinFile = new File(PathManager.DIR_USER_SKIN, uniqueUUID + ".png");
            String model = ElySkinDownloader.downloadSkin(username, skinFile);
            if (model != null) {
                Logging.i("SkinLoader", "Loaded Ely.by skin for " + username + " (" + model + ")");
                return;
            }
        }
        updateSkin(StringUtilsKt.removeSuffix(otherBaseUrl, "/") + "/sessionserver/");
    }'''
if old in account:
    account = account.replace(old, new, 1)
elif new not in account:
    raise SystemExit("Cannot locate MinecraftAccount.updateOtherSkin().")
account_path.write_text(account, encoding="utf-8")

print("Installed perspective 3D skin mesh, Ely.by downloader, account preview refresh and in-game skin cache fallback.")
PY
