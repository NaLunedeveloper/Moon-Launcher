package com.movtery.zalithlauncher.ui.dialog

import android.app.Activity
import android.app.Dialog
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.ScrollView
import android.widget.TextView
import com.movtery.zalithlauncher.renderer.RendererInterface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt

/**
 * Moon synthetic GPU test, adapted from the public ZL2 Plus benchmark design.
 *
 * The test renders a fixed GLES2 workload in its own GLSurfaceView. It does NOT
 * switch Minecraft's renderer backend and must not be presented as Minecraft FPS.
 */
object MoonRendererBenchmarkDialog {
    private const val DURATION_MS = 15_000L
    private const val BG = 0xFF0B0A19.toInt()
    private const val PANEL = 0xFF19152E.toInt()
    private const val PANEL_DARK = 0xFF121329.toInt()
    private const val PURPLE = 0xFFB88CFF.toInt()
    private const val WHITE = 0xFFF6F0FF.toInt()
    private const val MUTED = 0xFFB9B0D1.toInt()

    private data class Result(
        val avgFps: Int,
        val minFps: Int,
        val p99Fps: Int,
        val stabilityPct: Int,
        val score: Int,
        val frameCount: Int
    )

    @JvmStatic
    fun show(activity: Activity, renderers: List<RendererInterface>, currentRendererId: String) {
        if (activity.isFinishing || activity.isDestroyed) return

        val density = activity.resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density + 0.5f).toInt()

        fun text(value: String, size: Float, color: Int, bold: Boolean = false): TextView =
            TextView(activity).apply {
                this.text = value
                textSize = size
                setTextColor(color)
                if (bold) setTypeface(typeface, Typeface.BOLD)
                includeFontPadding = false
            }

        fun panelBackground(): GradientDrawable = GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            intArrayOf(0xFF28204A.toInt(), PANEL_DARK)
        ).apply {
            cornerRadius = dp(18).toFloat()
            setStroke(dp(1), 0x665E4C91)
        }

        fun action(label: String, primary: Boolean): TextView = text(
            label, 13f, WHITE, true
        ).apply {
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(12), dp(16), dp(12))
            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                if (primary) intArrayOf(0xFF6944C8.toInt(), 0xFF9A69F2.toInt())
                else intArrayOf(0xFF29243F.toInt(), 0xFF1D2038.toInt())
            ).apply {
                cornerRadius = dp(14).toFloat()
                if (!primary) setStroke(dp(1), 0x665C527D)
            }
            isClickable = true
            isFocusable = true
        }

        val dialog = Dialog(activity)
        dialog.setCancelable(true)

        val scroll = ScrollView(activity).apply {
            isFillViewport = true
            clipToPadding = false
            setPadding(dp(12), dp(12), dp(12), dp(12))
        }
        val content = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(16), dp(16), dp(16))
            background = panelBackground()
        }
        scroll.addView(content, FrameLayout.LayoutParams(-1, -2))

        val header = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val art = ImageView(activity).apply {
            val id = activity.resources.getIdentifier("moon_home_benchmark", "drawable", activity.packageName)
            if (id != 0) setImageResource(id)
            scaleType = ImageView.ScaleType.FIT_CENTER
        }
        header.addView(art, LinearLayout.LayoutParams(dp(54), dp(54)))
        val titleColumn = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), 0, 0, 0)
        }
        titleColumn.addView(text("MOON GPU BENCHMARK", 16f, WHITE, true))
        titleColumn.addView(text("Синтетический тест графического конвейера", 10f, MUTED).apply {
            setPadding(0, dp(4), 0, 0)
        })
        header.addView(titleColumn, LinearLayout.LayoutParams(0, -2, 1f))
        content.addView(header)

        val activeRenderer = renderers.firstOrNull {
            it.getUniqueIdentifier() == currentRendererId
        }?.getRendererName() ?: "Не определён"
        val availableText = renderers.map { it.getRendererName() }.distinct().joinToString(" · ")
            .ifBlank { "Список рендереров недоступен" }

        val info = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(13), dp(11), dp(13), dp(11))
            background = GradientDrawable().apply {
                setColor(0x331A1732)
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), 0x554E4770)
            }
        }
        info.addView(text("В настройках выбран: " + activeRenderer, 12f, WHITE, true))
        info.addView(text("Все рендереры в лаунчере (" + renderers.size + "): " + availableText, 10f, MUTED).apply {
            setPadding(0, dp(5), 0, 0)
        })
        content.addView(info, LinearLayout.LayoutParams(-1, -2).apply {
            topMargin = dp(13)
        })

        val disclaimer = text(
            "Тест запускает отдельную OpenGL ES 2.0 сцену с 500 движущимися объектами. " +
                "Он измеряет производительность тестовой сцены, а не FPS Minecraft, " +
                "и не переключает GL4ES, Zink или другие игровые backend-ы.",
            11f, MUTED
        ).apply {
            setPadding(dp(2), dp(11), dp(2), dp(4))
            setLineSpacing(0f, 1.12f)
        }
        content.addView(disclaimer)

        val status = text("Готов к запуску · 15 секунд", 12f, PURPLE, true).apply {
            setPadding(0, dp(10), 0, dp(7))
        }
        content.addView(status)

        val progress = ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = DURATION_MS.toInt()
            progress = 0
            progressTintList = android.content.res.ColorStateList.valueOf(PURPLE)
            progressBackgroundTintList = android.content.res.ColorStateList.valueOf(0xFF34304A.toInt())
        }
        content.addView(progress, LinearLayout.LayoutParams(-1, dp(7)))

        val surfaceContainer = FrameLayout(activity).apply {
            visibility = View.GONE
            background = GradientDrawable().apply {
                setColor(0xFF090916.toInt())
                cornerRadius = dp(12).toFloat()
            }
            clipToOutline = true
        }
        content.addView(surfaceContainer, LinearLayout.LayoutParams(-1, dp(158)).apply {
            topMargin = dp(10)
        })

        val resultsPanel = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            visibility = View.GONE
            setPadding(dp(13), dp(12), dp(13), dp(12))
            background = GradientDrawable().apply {
                setColor(0x331B1738)
                cornerRadius = dp(14).toFloat()
                setStroke(dp(1), 0x665A4C8A)
            }
        }
        content.addView(resultsPanel, LinearLayout.LayoutParams(-1, -2).apply {
            topMargin = dp(10)
        })

        val buttons = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val dialogRoot = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(8), dp(8), dp(8), dp(8))
            background = panelBackground()
        }
        val primary = action("Начать тест", true)
        val close = action("Закрыть", false)
        buttons.addView(primary, LinearLayout.LayoutParams(0, dp(46), 1f).apply {
            marginEnd = dp(7)
        })
        buttons.addView(close, LinearLayout.LayoutParams(dp(112), dp(46)).apply {
            marginStart = dp(7)
        })
        dialogRoot.addView(scroll, LinearLayout.LayoutParams(-1, 0, 1f))
        dialogRoot.addView(buttons, LinearLayout.LayoutParams(-1, dp(46)).apply {
            topMargin = dp(8)
        })

        var running = false
        var lastResult: Result? = null
        var surface: GLSurfaceView? = null
        val main = Handler(Looper.getMainLooper())

        fun removeSurface() {
            surface?.let { view ->
                runCatching { view.onPause() }
                (view.parent as? ViewGroup)?.removeView(view)
            }
            surface = null
            surfaceContainer.removeAllViews()
            surfaceContainer.visibility = View.GONE
        }

        fun showResult(result: Result) {
            lastResult = result
            resultsPanel.removeAllViews()
            resultsPanel.visibility = View.VISIBLE
            resultsPanel.addView(text("РЕЗУЛЬТАТ ТЕСТА", 10f, PURPLE, true))
            resultsPanel.addView(text(result.score.toString(), 32f, WHITE, true).apply {
                setPadding(0, dp(5), 0, dp(2))
            })
            resultsPanel.addView(text("Индекс производительности · условные баллы", 10f, MUTED))

            fun metricRow(leftLabel: String, leftValue: String, rightLabel: String, rightValue: String) {
                val row = LinearLayout(activity).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                }
                fun metric(label: String, value: String): LinearLayout =
                    LinearLayout(activity).apply {
                        orientation = LinearLayout.VERTICAL
                        addView(text(label, 9f, MUTED))
                        addView(text(value, 16f, WHITE, true).apply { setPadding(0, dp(3), 0, 0) })
                    }
                row.addView(metric(leftLabel, leftValue), LinearLayout.LayoutParams(0, -2, 1f))
                row.addView(metric(rightLabel, rightValue), LinearLayout.LayoutParams(0, -2, 1f))
                resultsPanel.addView(row, LinearLayout.LayoutParams(-1, -2).apply {
                    topMargin = dp(12)
                })
            }
            metricRow("СРЕДНИЙ FPS", result.avgFps.toString(), "МИНИМАЛЬНЫЙ FPS", result.minFps.toString())
            metricRow("P99 FRAME FPS", result.p99Fps.toString(), "СТАБИЛЬНОСТЬ", result.stabilityPct.toString() + "%")
            resultsPanel.addView(text("Кадров измерено: " + result.frameCount, 10f, MUTED).apply {
                setPadding(0, dp(10), 0, 0)
            })
            resultsPanel.addView(text(
                "Результат зависит от температуры, энергосбережения, частоты экрана и фоновых задач. " +
                    "Сравнивай результаты на одном устройстве в одинаковых условиях.",
                10f, MUTED
            ).apply { setPadding(0, dp(8), 0, 0) })
        }

        fun cancelTest(message: String) {
            running = false
            removeSurface()
            status.text = message
            progress.progress = 0
            primary.text = "Запустить снова"
            primary.isEnabled = true
            primary.alpha = 1f
        }

        fun startTest() {
            if (running) {
                cancelTest("Тест отменён")
                return
            }
            running = true
            lastResult = null
            resultsPanel.visibility = View.GONE
            resultsPanel.removeAllViews()
            progress.progress = 0
            status.text = "Подготовка графической сцены…"
            primary.text = "Отменить тест"
            primary.isEnabled = true
            surfaceContainer.visibility = View.VISIBLE

            val glView = GLSurfaceView(activity).apply {
                setEGLContextClientVersion(2)
                preserveEGLContextOnPause = true
            }
            surface = glView
            val glRenderer = BenchmarkGLRenderer(
                DURATION_MS,
                onProgress = { remaining ->
                    main.post {
                        if (!running) return@post
                        val elapsed = (DURATION_MS / 1000L - remaining.toLong()).coerceIn(0L, 15L)
                        progress.progress = (elapsed * 1000L).toInt()
                        status.text = "Тест выполняется · осталось " + remaining + " сек."
                    }
                },
                onComplete = { result ->
                    main.post {
                        if (!running) return@post
                        running = false
                        removeSurface()
                        progress.progress = progress.max
                        status.text = "Тест завершён"
                        primary.text = "Повторить тест"
                        showResult(result)
                    }
                },
                onError = { message ->
                    main.post {
                        if (!running) return@post
                        cancelTest("Не удалось запустить тест: " + message)
                    }
                }
            )
            // GLSurfaceView creates its GLThread inside setRenderer(). Set the render mode
            // only after that call; setting it earlier dereferences a null GLThread and crashes.
            glView.setRenderer(glRenderer)
            glView.renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
            surfaceContainer.addView(glView, FrameLayout.LayoutParams(-1, -1))
            glView.onResume()
        }

        primary.setOnClickListener { startTest() }
        close.setOnClickListener { dialog.dismiss() }
        dialog.setOnDismissListener {
            running = false
            removeSurface()
            main.removeCallbacksAndMessages(null)
        }

        dialog.setContentView(dialogRoot)
        dialog.show()
        dialog.window?.apply {
            setBackgroundDrawable(android.graphics.drawable.ColorDrawable(Color.TRANSPARENT))
            clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            setDimAmount(0.58f)
            val width = (activity.resources.displayMetrics.widthPixels * 0.94f).toInt()
                .coerceAtLeast(dp(300))
            val height = (activity.resources.displayMetrics.heightPixels * 0.92f).toInt()
                .coerceAtLeast(dp(300))
            setLayout(width, height)
        }
    }

    private class BenchmarkGLRenderer(
        private val durationMs: Long,
        private val onProgress: (Int) -> Unit,
        private val onComplete: (Result) -> Unit,
        private val onError: (String) -> Unit
    ) : GLSurfaceView.Renderer {
        private val main = Handler(Looper.getMainLooper())
        private val frameTimes = ArrayList<Long>(1200)
        private var startNanos = 0L
        private var lastNanos = 0L
        private var lastProgressSecond = -1
        private var programId = 0
        private var vboId = 0
        private var positionLocation = -1
        private var rotationLocation = -1
        private var offsetLocation = -1
        private var rotation = 0f
        private var done = false

        private val vertexShader = """
            attribute vec2 aPos;
            uniform mediump float uRot;
            uniform vec2 uOff;
            void main() {
                float r = uRot * 3.1415926 / 180.0;
                float c = cos(r);
                float s = sin(r);
                vec2 p = vec2(aPos.x * c - aPos.y * s, aPos.x * s + aPos.y * c);
                gl_Position = vec4(p * 0.035 + uOff, 0.0, 1.0);
            }
        """.trimIndent()

        private val fragmentShader = """
            precision mediump float;
            uniform mediump float uRot;
            void main() {
                float t = mod(uRot, 360.0) / 360.0;
                gl_FragColor = vec4(0.35 + t * 0.55, 0.42 - t * 0.18, 0.92 - t * 0.35, 1.0);
            }
        """.trimIndent()

        override fun onSurfaceCreated(gl: javax.microedition.khronos.opengles.GL10?, config: javax.microedition.khronos.egl.EGLConfig?) {
            try {
                GLES20.glClearColor(0.035f, 0.035f, 0.075f, 1f)
                programId = createProgram(vertexShader, fragmentShader)
                positionLocation = GLES20.glGetAttribLocation(programId, "aPos")
                rotationLocation = GLES20.glGetUniformLocation(programId, "uRot")
                offsetLocation = GLES20.glGetUniformLocation(programId, "uOff")
                vboId = createQuadBuffer()
                startNanos = 0L
                lastNanos = 0L
                lastProgressSecond = -1
                done = false
            } catch (error: Exception) {
                done = true
                main.post { onError(error.message ?: "ошибка OpenGL ES") }
            }
        }

        override fun onSurfaceChanged(gl: javax.microedition.khronos.opengles.GL10?, width: Int, height: Int) {
            GLES20.glViewport(0, 0, width, height)
        }

        override fun onDrawFrame(gl: javax.microedition.khronos.opengles.GL10?) {
            if (done || programId == 0 || vboId == 0) return

            val now = System.nanoTime()
            if (startNanos == 0L) {
                startNanos = now
                lastNanos = now
            } else {
                frameTimes.add((now - lastNanos).coerceAtLeast(1L))
                lastNanos = now
            }

            val elapsedMs = (now - startNanos) / 1_000_000L
            val remainingMs = (durationMs - elapsedMs).coerceAtLeast(0L)
            val remainingSeconds = (remainingMs / 1000.0).roundToInt().coerceIn(0, 15)
            if (remainingSeconds != lastProgressSecond) {
                lastProgressSecond = remainingSeconds
                main.post { if (!done) onProgress(remainingSeconds) }
            }

            if (elapsedMs >= durationMs && frameTimes.size > 20) {
                done = true
                val result = computeResult()
                main.post { onComplete(result) }
                return
            }

            rotation = (rotation + 2f) % 360f
            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
            GLES20.glUseProgram(programId)
            GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, vboId)
            GLES20.glEnableVertexAttribArray(positionLocation)
            GLES20.glVertexAttribPointer(positionLocation, 2, GLES20.GL_FLOAT, false, 8, 0)

            repeat(500) { index ->
                val angle = (rotation + index * 0.72f) % 360f
                val column = index % 20 - 10
                val row = index / 20 - 12
                GLES20.glUniform1f(rotationLocation, angle)
                GLES20.glUniform2f(offsetLocation, column * 0.095f, row * 0.082f)
                GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
            }

            GLES20.glDisableVertexAttribArray(positionLocation)
            GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, 0)
        }

        private fun computeResult(): Result {
            val milliseconds = frameTimes.map { it / 1_000_000.0 }.filter { it > 0.0 }.sorted()
            if (milliseconds.isEmpty()) return Result(0, 0, 0, 0, 0, 0)
            val averageMs = milliseconds.average().coerceAtLeast(0.001)
            val maxMs = milliseconds.last().coerceAtLeast(0.001)
            val p99Index = ((milliseconds.size - 1) * 0.99).roundToInt().coerceIn(0, milliseconds.lastIndex)
            val p99Ms = milliseconds[p99Index].coerceAtLeast(0.001)
            val averageFps = (1000.0 / averageMs).roundToInt()
            val minimumFps = (1000.0 / maxMs).roundToInt()
            val p99Fps = (1000.0 / p99Ms).roundToInt()
            val stability = ((minimumFps.toDouble() / averageFps.coerceAtLeast(1)) * 100.0)
                .roundToInt().coerceIn(0, 100)
            val score = (averageFps * stability / 100.0).roundToInt()
            return Result(averageFps, minimumFps, p99Fps, stability, score, milliseconds.size)
        }

        private fun compileShader(type: Int, source: String): Int {
            val shader = GLES20.glCreateShader(type)
            if (shader == 0) throw IllegalStateException("glCreateShader вернул 0")
            GLES20.glShaderSource(shader, source)
            GLES20.glCompileShader(shader)
            val status = IntArray(1)
            GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, status, 0)
            if (status[0] == 0) {
                val log = GLES20.glGetShaderInfoLog(shader)
                GLES20.glDeleteShader(shader)
                throw IllegalStateException(log.ifBlank { "ошибка компиляции шейдера" })
            }
            return shader
        }

        private fun createProgram(vertex: String, fragment: String): Int {
            val vertexId = compileShader(GLES20.GL_VERTEX_SHADER, vertex)
            val fragmentId = compileShader(GLES20.GL_FRAGMENT_SHADER, fragment)
            val program = GLES20.glCreateProgram()
            if (program == 0) throw IllegalStateException("glCreateProgram вернул 0")
            GLES20.glAttachShader(program, vertexId)
            GLES20.glAttachShader(program, fragmentId)
            GLES20.glLinkProgram(program)
            GLES20.glDeleteShader(vertexId)
            GLES20.glDeleteShader(fragmentId)
            val status = IntArray(1)
            GLES20.glGetProgramiv(program, GLES20.GL_LINK_STATUS, status, 0)
            if (status[0] == 0) {
                val log = GLES20.glGetProgramInfoLog(program)
                GLES20.glDeleteProgram(program)
                throw IllegalStateException(log.ifBlank { "ошибка линковки шейдера" })
            }
            return program
        }

        private fun createQuadBuffer(): Int {
            val vertices = floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)
            val buffer = ByteBuffer.allocateDirect(vertices.size * 4)
                .order(ByteOrder.nativeOrder()).asFloatBuffer()
            buffer.put(vertices).position(0)
            val ids = IntArray(1)
            GLES20.glGenBuffers(1, ids, 0)
            if (ids[0] == 0) throw IllegalStateException("Не удалось создать GPU buffer")
            GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, ids[0])
            GLES20.glBufferData(
                GLES20.GL_ARRAY_BUFFER,
                vertices.size * 4,
                buffer,
                GLES20.GL_STATIC_DRAW
            )
            GLES20.glBindBuffer(GLES20.GL_ARRAY_BUFFER, 0)
            return ids[0]
        }
    }
}
