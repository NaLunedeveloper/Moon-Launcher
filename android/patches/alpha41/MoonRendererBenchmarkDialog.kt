package com.movtery.zalithlauncher.ui.dialog

import android.app.Activity
import android.app.Dialog
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.CheckBox
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.ScrollView
import android.widget.TextView
import com.movtery.zalithlauncher.renderer.RendererInterface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.roundToInt

/**
 * Moon adaptation of the Zalith Launcher 2 Plus renderer benchmark flow.
 * The same standalone GLES2 draw-call workload is repeated for each selected row.
 * It does not launch Minecraft or switch Minecraft's renderer backend, so this is not FPS Minecraft.
 */
object MoonRendererBenchmarkDialog {
    private const val DURATION_MS = 15_000L
    private const val BG = 0xFF09080B.toInt()
    private const val PANEL = 0xFF46362D.toInt()
    private const val PANEL_TRACK = 0xFF654B3D.toInt()
    private const val ACCENT = 0xFFFFB88F.toInt()
    private const val WHITE = 0xFFF4E7E0.toInt()
    private const val MUTED = 0xFFAA958B.toInt()
    private const val MAX_PROGRESS = 1000

    private data class Result(
        val avgFps: Int,
        val minFps: Int,
        val p99Fps: Int,
        val stabilityPct: Int,
        val score: Int,
        val frameCount: Int
    )

    private data class RendererRun(val rendererName: String, val result: Result)

    @JvmStatic
    fun show(activity: Activity, renderers: List<RendererInterface>, currentRendererId: String) {
        if (activity.isFinishing || activity.isDestroyed) return

        val density = activity.resources.displayMetrics.density
        fun dp(value: Int): Int = (value * density + 0.5f).toInt()

        val available = renderers.distinctBy { it.getUniqueIdentifier() }
        val selected = ArrayList<RendererInterface>().apply { addAll(available) }
        val results = ArrayList<RendererRun>()
        val main = Handler(Looper.getMainLooper())

        fun text(value: String, size: Float, color: Int, bold: Boolean = false): TextView =
            TextView(activity).apply {
                this.text = value
                textSize = size
                setTextColor(color)
                if (bold) setTypeface(typeface, Typeface.BOLD)
                includeFontPadding = false
            }

        fun panelBackground(): GradientDrawable = GradientDrawable().apply {
            setColor(PANEL)
            cornerRadius = dp(15).toFloat()
        }

        fun divider(): View = View(activity).apply { setBackgroundColor(0x665F4A3F) }

        fun action(label: String, primary: Boolean, click: () -> Unit): TextView =
            text(label, 14f, if (primary) 0xFF4A2C1F.toInt() else WHITE, true).apply {
                gravity = Gravity.CENTER
                setPadding(dp(20), dp(12), dp(20), dp(12))
                minWidth = dp(112)
                background = GradientDrawable().apply {
                    cornerRadius = dp(24).toFloat()
                    if (primary) setColor(ACCENT) else {
                        setColor(Color.TRANSPARENT)
                        setStroke(dp(1), 0xFF776158.toInt())
                    }
                }
                isClickable = true
                isFocusable = true
                setOnClickListener { click() }
            }

        val dialog = Dialog(activity)
        dialog.setCancelable(true)

        val dialogRoot = FrameLayout(activity).apply { setBackgroundColor(BG) }
        val overlay = LinearLayout(activity).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(16), dp(14), dp(16), dp(14))
            setBackgroundColor(BG)
        }
        overlay.addView(text("GPU Benchmark", 22f, Color.WHITE, true).apply {
            gravity = Gravity.CENTER
        }, LinearLayout.LayoutParams(-1, dp(44)))

        val body = FrameLayout(activity)
        overlay.addView(body, LinearLayout.LayoutParams(-1, 0, 1f).apply {
            topMargin = dp(8)
            bottomMargin = dp(10)
        })

        val actions = LinearLayout(activity).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }
        overlay.addView(actions, LinearLayout.LayoutParams(-1, dp(52)))
        dialogRoot.addView(overlay, FrameLayout.LayoutParams(-1, -1))

        var running = false
        var currentIndex = 0
        var currentSurface: GLSurfaceView? = null
        var currentProgress: ProgressBar? = null
        var remainingText: TextView? = null

        fun removeSurface() {
            currentSurface?.let { surface ->
                runCatching { surface.onPause() }
                (surface.parent as? ViewGroup)?.removeView(surface)
            }
            currentSurface = null
        }

        fun addPrimaryAndSecondary(
            primaryLabel: String,
            primaryClick: () -> Unit,
            secondaryLabel: String,
            secondaryClick: () -> Unit
        ) {
            actions.removeAllViews()
            actions.addView(action(secondaryLabel, false, secondaryClick),
                LinearLayout.LayoutParams(-2, dp(48)).apply { marginEnd = dp(8) })
            actions.addView(action(primaryLabel, true, primaryClick),
                LinearLayout.LayoutParams(-2, dp(48)).apply { marginStart = dp(8) })
        }

        lateinit var showSelection: () -> Unit
        lateinit var showRunning: () -> Unit
        lateinit var showResults: () -> Unit
        lateinit var showError: (String) -> Unit
        lateinit var startCurrentRenderer: () -> Unit

        showSelection = {
            running = false
            removeSurface()
            overlay.background = ColorDrawable(BG)
            body.removeAllViews()
            actions.removeAllViews()

            val card = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(16), dp(14), dp(16), dp(14))
                background = panelBackground()
            }
            val heading = LinearLayout(activity).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
            }
            heading.addView(text("Select Renderers to Compare", 16f, WHITE, true),
                LinearLayout.LayoutParams(0, -2, 1f))

            val toggle = text(
                if (selected.size == available.size) "Deselect All" else "Select All",
                12f, WHITE, true
            ).apply {
                gravity = Gravity.CENTER
                setPadding(dp(14), dp(9), dp(14), dp(9))
                background = GradientDrawable().apply {
                    cornerRadius = dp(22).toFloat()
                    setColor(Color.TRANSPARENT)
                    setStroke(dp(1), 0xFF775F53.toInt())
                }
                isClickable = true
                isFocusable = true
            }
            toggle.setOnClickListener {
                if (selected.size == available.size) selected.clear()
                else {
                    selected.clear()
                    selected.addAll(available)
                }
                showSelection()
            }
            heading.addView(toggle)
            card.addView(heading, LinearLayout.LayoutParams(-1, dp(42)))
            card.addView(divider(), LinearLayout.LayoutParams(-1, dp(1)).apply {
                topMargin = dp(8)
                bottomMargin = dp(6)
            })

            val scroll = ScrollView(activity).apply {
                isFillViewport = false
                clipToPadding = false
                setPadding(0, dp(2), 0, dp(2))
            }
            val list = LinearLayout(activity).apply { orientation = LinearLayout.VERTICAL }

            if (available.isEmpty()) {
                list.addView(text("No renderers were found in this launcher build.", 13f, MUTED).apply {
                    setPadding(dp(8), dp(18), dp(8), dp(18))
                })
            } else {
                available.forEach { renderer ->
                    val identifier = renderer.getUniqueIdentifier()
                    val checkbox = CheckBox(activity).apply {
                        text = renderer.getRendererName()
                        textSize = 14f
                        setTextColor(WHITE)
                        buttonTintList = ColorStateList.valueOf(ACCENT)
                        isChecked = selected.any { it.getUniqueIdentifier() == identifier }
                        setPadding(dp(2), dp(6), dp(4), dp(6))
                        minHeight = dp(48)
                        setOnCheckedChangeListener { _, checked ->
                            val existing = selected.indexOfFirst {
                                it.getUniqueIdentifier() == identifier
                            }
                            if (checked && existing < 0) selected.add(renderer)
                            if (!checked && existing >= 0) selected.removeAt(existing)
                            toggle.text = if (selected.size == available.size) "Deselect All" else "Select All"
                        }
                    }
                    val row = LinearLayout(activity).apply {
                        orientation = LinearLayout.HORIZONTAL
                        gravity = Gravity.CENTER_VERTICAL
                        addView(checkbox, LinearLayout.LayoutParams(-1, -2))
                        setOnClickListener { checkbox.isChecked = !checkbox.isChecked }
                    }
                    list.addView(row, LinearLayout.LayoutParams(-1, -2))
                }
            }

            scroll.addView(list, ScrollView.LayoutParams(-1, -2))
            card.addView(scroll, LinearLayout.LayoutParams(-1, 0, 1f))
            if (selected.isEmpty()) {
                card.addView(text("Select at least one renderer to continue.", 11f, ACCENT).apply {
                    setPadding(dp(2), dp(6), dp(2), 0)
                })
            }

            body.addView(card, FrameLayout.LayoutParams(-1, -1))
            actions.addView(action("Cancel", false) { dialog.dismiss() },
                LinearLayout.LayoutParams(-2, dp(48)).apply { marginEnd = dp(8) })
            val start = action("Start Benchmark", true) {
                if (selected.isNotEmpty()) {
                    results.clear()
                    currentIndex = 0
                    running = true
                    startCurrentRenderer()
                }
            }
            start.isEnabled = selected.isNotEmpty()
            start.alpha = if (start.isEnabled) 1f else 0.45f
            actions.addView(start, LinearLayout.LayoutParams(-2, dp(48)).apply {
                marginStart = dp(8)
            })
        }

        showRunning = {
            overlay.background = ColorDrawable(0xD908070B.toInt())
            body.removeAllViews()
            actions.removeAllViews()

            val card = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                setPadding(dp(18), dp(22), dp(18), dp(22))
                background = panelBackground()
            }
            val rendererName = selected.getOrNull(currentIndex)?.getRendererName().orEmpty()
            card.addView(text("Benchmarking: " + rendererName, 17f, WHITE, true).apply {
                gravity = Gravity.CENTER
            })
            card.addView(text(
                (currentIndex + 1).toString() + " of " + selected.size,
                13f, MUTED
            ).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(12), 0, dp(8))
            })

            val bar = ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal).apply {
                max = MAX_PROGRESS
                progress = ((currentIndex.toFloat() / selected.size.toFloat()) * MAX_PROGRESS).toInt()
                progressTintList = ColorStateList.valueOf(ACCENT)
                progressBackgroundTintList = ColorStateList.valueOf(PANEL_TRACK)
            }
            card.addView(bar, LinearLayout.LayoutParams(-1, dp(7)).apply {
                topMargin = dp(4)
                bottomMargin = dp(12)
            })
            currentProgress = bar

            val spinner = ProgressBar(activity).apply {
                indeterminateTintList = ColorStateList.valueOf(ACCENT)
            }
            card.addView(spinner, LinearLayout.LayoutParams(dp(34), dp(34)).apply {
                gravity = Gravity.CENTER_HORIZONTAL
                bottomMargin = dp(12)
            })

            val remaining = text("Benchmarking... 15s remaining", 16f, WHITE).apply {
                gravity = Gravity.CENTER
            }
            card.addView(remaining)
            remainingText = remaining

            card.addView(text(
                "Tests raw GLES draw-call throughput (500 quads × 15 s). " +
                    "The test does not launch Minecraft or switch its renderer backend.",
                11f, MUTED
            ).apply {
                gravity = Gravity.CENTER
                setPadding(dp(6), dp(14), dp(6), 0)
                setLineSpacing(0f, 1.08f)
            })

            body.addView(card, FrameLayout.LayoutParams(-1, -2, Gravity.CENTER))
            actions.addView(action("Cancel", true) {
                running = false
                removeSurface()
                dialog.dismiss()
            }, LinearLayout.LayoutParams(-2, dp(48)))
        }

        showResults = {
            running = false
            removeSurface()
            overlay.background = ColorDrawable(BG)
            body.removeAllViews()
            actions.removeAllViews()

            val sorted = results.sortedByDescending { it.result.score }
            val maxScore = sorted.maxOfOrNull { it.result.score }?.coerceAtLeast(1) ?: 1
            val card = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(16), dp(14), dp(16), dp(14))
                background = panelBackground()
            }
            val scroll = ScrollView(activity).apply {
                isFillViewport = false
                clipToPadding = false
            }
            val resultContent = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
            }
            resultContent.addView(text("Comparison Results", 17f, WHITE, true))
            resultContent.addView(divider(), LinearLayout.LayoutParams(-1, dp(1)).apply {
                topMargin = dp(12)
                bottomMargin = dp(10)
            })

            sorted.forEachIndexed { index, run ->
                val row = LinearLayout(activity).apply {
                    orientation = LinearLayout.VERTICAL
                    setPadding(0, dp(3), 0, dp(7))
                }
                val top = LinearLayout(activity).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                }
                val winner = if (index == 0 && sorted.size > 1) " 🏆" else ""
                top.addView(text(run.rendererName + winner, 14f, WHITE, true),
                    LinearLayout.LayoutParams(0, -2, 1f))
                top.addView(text("Score: " + run.result.score, 14f, ACCENT, true))
                row.addView(top)

                val scoreBar = ProgressBar(activity, null, android.R.attr.progressBarStyleHorizontal).apply {
                    max = maxScore
                    progress = run.result.score.coerceAtLeast(0)
                    progressTintList = ColorStateList.valueOf(ACCENT)
                    progressBackgroundTintList = ColorStateList.valueOf(PANEL_TRACK)
                }
                row.addView(scoreBar, LinearLayout.LayoutParams(-1, dp(7)).apply {
                    topMargin = dp(7)
                })
                resultContent.addView(row, LinearLayout.LayoutParams(-1, -2))
            }

            resultContent.addView(divider(), LinearLayout.LayoutParams(-1, dp(1)).apply {
                topMargin = dp(6)
                bottomMargin = dp(10)
            })

            val tableScroll = HorizontalScrollView(activity).apply {
                isHorizontalScrollBarEnabled = true
            }
            val table = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                minimumWidth = dp(430)
            }

            fun addTableRow(
                name: String,
                avg: String,
                min: String,
                p99: String,
                stability: String,
                header: Boolean = false
            ) {
                val row = LinearLayout(activity).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER_VERTICAL
                    setPadding(0, dp(7), 0, dp(7))
                }
                val color = if (header) WHITE else 0xFFE9DAD2.toInt()
                val size = if (header) 11f else 12f
                row.addView(text(name, size, color, header),
                    LinearLayout.LayoutParams(0, -2, 2f))
                listOf(avg, min, p99, stability).forEach { value ->
                    row.addView(text(value, size, color, header).apply {
                        gravity = Gravity.CENTER
                    }, LinearLayout.LayoutParams(0, -2, 1f))
                }
                table.addView(row, LinearLayout.LayoutParams(-1, -2))
            }

            addTableRow("Renderer", "Avg", "Min", "P99", "Stab%", true)
            sorted.forEach { run ->
                addTableRow(
                    run.rendererName,
                    run.result.avgFps.toString(),
                    run.result.minFps.toString(),
                    run.result.p99Fps.toString(),
                    run.result.stabilityPct.toString() + "%"
                )
            }
            tableScroll.addView(table)
            resultContent.addView(tableScroll, LinearLayout.LayoutParams(-1, -2))

            resultContent.addView(text(
                "Tests raw GLES draw-call throughput (500 quads × 15 s). " +
                    "Results describe the standalone GLES test workload, not Minecraft FPS or " +
                    "a per-backend Minecraft comparison.",
                11f, MUTED
            ).apply {
                setPadding(0, dp(12), 0, dp(4))
                setLineSpacing(0f, 1.08f)
            })

            scroll.addView(resultContent, ScrollView.LayoutParams(-1, -2))
            card.addView(scroll, LinearLayout.LayoutParams(-1, -1))
            body.addView(card, FrameLayout.LayoutParams(-1, -1))
            addPrimaryAndSecondary(
                "Run Again", { showSelection() },
                "Close", { dialog.dismiss() }
            )
        }

        showError = { message ->
            running = false
            removeSurface()
            overlay.background = ColorDrawable(BG)
            body.removeAllViews()
            actions.removeAllViews()
            val card = LinearLayout(activity).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setPadding(dp(20), dp(24), dp(20), dp(24))
                background = panelBackground()
            }
            card.addView(text("Benchmark failed", 18f, WHITE, true).apply {
                gravity = Gravity.CENTER
            })
            card.addView(text(message, 12f, MUTED).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(12), 0, 0)
            })
            body.addView(card, FrameLayout.LayoutParams(-1, -2, Gravity.CENTER))
            actions.addView(action("Close", true) { dialog.dismiss() },
                LinearLayout.LayoutParams(-2, dp(48)))
        }

        startCurrentRenderer = {
            if (running && currentIndex < selected.size) {
                showRunning()
                val rendererName = selected[currentIndex].getRendererName()
                val surface = GLSurfaceView(activity).apply {
                    setEGLContextClientVersion(2)
                    preserveEGLContextOnPause = true
                }
                currentSurface = surface

                val glRenderer = BenchmarkGLRenderer(
                    DURATION_MS,
                    onProgress = { remaining ->
                        main.post {
                            if (!running) return@post
                            val elapsed = (DURATION_MS / 1000L - remaining.toLong())
                                .coerceIn(0L, DURATION_MS / 1000L)
                            val total = selected.size.coerceAtLeast(1)
                            val overall = ((currentIndex + elapsed.toFloat() / (DURATION_MS / 1000L)) /
                                total * MAX_PROGRESS).toInt().coerceIn(0, MAX_PROGRESS)
                            currentProgress?.progress = overall
                            remainingText?.text = "Benchmarking... " + remaining + "s remaining"
                        }
                    },
                    onComplete = { result ->
                        main.post {
                            if (!running) return@post
                            removeSurface()
                            results.add(RendererRun(rendererName, result))
                            currentIndex++
                            if (currentIndex >= selected.size) showResults()
                            else startCurrentRenderer()
                        }
                    },
                    onError = { message ->
                        main.post {
                            if (!running) return@post
                            showError(rendererName + ": " + message)
                        }
                    }
                )

                // setRenderer() starts the GL thread; assign renderMode only afterwards.
                surface.setRenderer(glRenderer)
                surface.renderMode = GLSurfaceView.RENDERMODE_CONTINUOUSLY
                dialogRoot.addView(surface, 0, FrameLayout.LayoutParams(-1, -1))
                surface.onResume()
            }
        }

        dialog.setOnDismissListener {
            running = false
            removeSurface()
            main.removeCallbacksAndMessages(null)
        }

        dialog.setContentView(dialogRoot)
        dialog.show()
        showSelection()

        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            setDimAmount(0.35f)
            val width = (activity.resources.displayMetrics.widthPixels * 0.94f).toInt()
                .coerceAtLeast(dp(300))
            val height = (activity.resources.displayMetrics.heightPixels * 0.92f).toInt()
                .coerceAtLeast(dp(360))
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

        override fun onSurfaceCreated(
            gl: javax.microedition.khronos.opengles.GL10?,
            config: javax.microedition.khronos.egl.EGLConfig?
        ) {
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
                main.post { onError(error.message ?: "OpenGL ES initialization error") }
            }
        }

        override fun onSurfaceChanged(
            gl: javax.microedition.khronos.opengles.GL10?,
            width: Int,
            height: Int
        ) {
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
            val remainingSeconds = (remainingMs / 1000.0).roundToInt()
                .coerceIn(0, (durationMs / 1000L).toInt())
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
        }

        private fun compileShader(type: Int, source: String): Int {
            val shader = GLES20.glCreateShader(type)
            if (shader == 0) throw IllegalStateException("glCreateShader returned 0")
            GLES20.glShaderSource(shader, source)
            GLES20.glCompileShader(shader)
            val status = IntArray(1)
            GLES20.glGetShaderiv(shader, GLES20.GL_COMPILE_STATUS, status, 0)
            if (status[0] == 0) {
                val log = GLES20.glGetShaderInfoLog(shader)
                GLES20.glDeleteShader(shader)
                throw IllegalStateException(log.ifBlank { "shader compilation failed" })
            }
            return shader
        }

        private fun createProgram(vertex: String, fragment: String): Int {
            val vertexId = compileShader(GLES20.GL_VERTEX_SHADER, vertex)
            val fragmentId = compileShader(GLES20.GL_FRAGMENT_SHADER, fragment)
            val program = GLES20.glCreateProgram()
            if (program == 0) throw IllegalStateException("glCreateProgram returned 0")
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
                throw IllegalStateException(log.ifBlank { "shader program link failed" })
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
            if (ids[0] == 0) throw IllegalStateException("Unable to create GPU buffer")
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
