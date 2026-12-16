package com.russoviller.cryogenic.cmod

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import com.russoviller.cryogenic.cmod.api.CryoGameWindow
import com.russoviller.cryogenic.cmod.api.CryoWindowOptions
import com.russoviller.cryogenic.ui.components.CryoGlassColors
import androidx.compose.ui.graphics.toArgb

/**
 * Janela flutuante dos mods dentro do jogo (API 3): barra de título para arrastar, minimizar e
 * fechar, alça redonda para redimensionar, sempre dentro da tela, e lembra posição/tamanho por
 * mod + id. Fica na camada dos mods (por cima do jogo e dos controles); toques fora dela vão
 * para o jogo.
 */
@SuppressLint("ViewConstructor", "ClickableViewAccessibility")
internal class CmodWindow(
    private val context: Context,
    private val layer: FrameLayout,
    private val modId: String,
    private val opts: CryoWindowOptions,
    fallbackIcon: Bitmap?,
    private val guard: (() -> Unit) -> Unit,
    private val onClosed: (CmodWindow) -> Unit
) : CryoGameWindow {

    private val resources get() = context.resources
    private val density = resources.displayMetrics.density

    /** A View da janela (fica na camada dos mods). */
    val root: FrameLayout = object : FrameLayout(context) {
        override fun onInterceptTouchEvent(ev: MotionEvent): Boolean {
            if (ev.actionMasked == MotionEvent.ACTION_DOWN) bringToFront()
            return false
        }

        override fun dispatchTouchEvent(ev: MotionEvent): Boolean {
            //arraste começado pelo mod (startDrag): segue o dedo até soltar
            if (dragging && opts.frameless && ev.actionMasked != MotionEvent.ACTION_DOWN) return dragTouch(ev)
            return super.dispatchTouchEvent(ev)
        }
    }
    private fun dp(v: Float) = (v * density).toInt()

    private val accent = CryoGlassColors.Ice.toArgb()
    private val deep = CryoGlassColors.Deep.toArgb()
    private val navy = CryoGlassColors.Navy.toArgb()
    private val frost = CryoGlassColors.Frost.toArgb()

    private val column = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
    private val bar = LinearLayout(context)
    private val titleView = TextView(context)
    private val iconView = ImageView(context)
    private val minimizeBtn = roundButton("–")
    private val closeBtn = roundButton("×")
    private val body = FrameLayout(context)
    private val handle = ResizeHandle(context)

    private var content: View? = null
    private var closed = false
    private var minimized = false
    private var closeListener: Runnable? = null
    private var hiddenByMod = false
    private var suppressed = false

    private fun applyVisibility() {
        root.visibility = if (hiddenByMod || suppressed) View.GONE else View.VISIBLE
    }

    // tamanho e posição em px (posição = canto superior esquerdo dentro da camada)
    private var wPx = dp(opts.widthDp.coerceAtLeast(opts.minWidthDp).toFloat())
    private var hPx = dp(opts.heightDp.coerceAtLeast(opts.minHeightDp).toFloat())
    private var xPx = Int.MIN_VALUE
    private var yPx = Int.MIN_VALUE
    private val barH = dp(34f)
    private val radius = dp(18f).toFloat()

    init {
        root.clipToOutline = true
        root.isClickable = true
        root.elevation = dp(10f).toFloat()
        root.background = GradientDrawable().apply {
            cornerRadius = radius
            colors = intArrayOf(withAlpha(navy, 0.94f), withAlpha(deep, 0.96f))
            orientation = GradientDrawable.Orientation.TOP_BOTTOM
            setStroke(dp(1.2f), withAlpha(accent, 0.55f))
        }
        root.alpha = opts.opacity.coerceIn(0.2f, 1f)

        //barra de título
        bar.orientation = LinearLayout.HORIZONTAL
        bar.gravity = Gravity.CENTER_VERTICAL
        bar.setPadding(dp(8f), 0, dp(6f), 0)
        bar.background = GradientDrawable().apply {
            cornerRadius = radius
            setColor(withAlpha(accent, 0.10f))
        }
        val icon = opts.icon ?: fallbackIcon
        iconView.apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            clipToOutline = true
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(withAlpha(accent, 0.25f)) }
            if (icon != null) setImageBitmap(icon)
        }
        bar.addView(iconView, LinearLayout.LayoutParams(dp(20f), dp(20f)).apply { marginEnd = dp(8f) })
        titleView.apply {
            text = opts.title
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            paint.isFakeBoldText = true
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        bar.addView(titleView, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        if (opts.minimizable) bar.addView(minimizeBtn, LinearLayout.LayoutParams(dp(26f), dp(26f)).apply { marginStart = dp(4f) })
        if (opts.closable) bar.addView(closeBtn, LinearLayout.LayoutParams(dp(26f), dp(26f)).apply { marginStart = dp(4f) })
        minimizeBtn.setOnClickListener { guard { setMinimized(!minimized) } }
        closeBtn.setOnClickListener { guard { close() } }
        bar.setOnTouchListener { _, e -> dragTouch(e) }

        if (!opts.frameless) column.addView(bar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, barH))
        body.setPadding(dp(4f), dp(2f), dp(4f), dp(4f))
        column.addView(body, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        root.addView(column, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        if (opts.resizable) {
            root.addView(handle, FrameLayout.LayoutParams(dp(22f), dp(22f), Gravity.BOTTOM or Gravity.END).apply { setMargins(0, 0, dp(3f), dp(3f)) })
            handle.setOnTouchListener { _, e -> resizeTouch(e) }
        }
        restoreBounds()
    }

    private fun withAlpha(c: Int, a: Float) = Color.argb((a * 255).toInt().coerceIn(0, 255), Color.red(c), Color.green(c), Color.blue(c))

    private fun roundButton(glyph: String) = TextView(context).apply {
        text = glyph
        gravity = Gravity.CENTER
        setTextColor(frost)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
        paint.isFakeBoldText = true
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(withAlpha(accent, 0.14f))
            setStroke(dp(1f), withAlpha(accent, 0.45f))
        }
        isClickable = true
    }

    /** Alça de redimensionar: círculo com três tracinhos na diagonal. */
    private inner class ResizeHandle(ctx: Context) : View(ctx) {
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = withAlpha(accent, 0.22f) }
        private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = withAlpha(Color.WHITE, 0.8f); strokeWidth = dp(1.4f).toFloat(); strokeCap = Paint.Cap.ROUND
        }
        override fun onDraw(canvas: Canvas) {
            val r = width / 2f
            canvas.drawCircle(r, r, r, fill)
            for (k in 1..3) {
                val o = r * 0.32f * k
                canvas.drawLine(width - r * 0.45f - o * 0.2f, r + o * 0.55f - r * 0.3f, r + o * 0.55f - r * 0.3f, width - r * 0.45f - o * 0.2f, line)
            }
        }
    }

    // ------------------------------------------------------------------ posição e tamanho

    private val layerW get() = layer.width.takeIf { it > 0 } ?: resources.displayMetrics.widthPixels
    private val layerH get() = layer.height.takeIf { it > 0 } ?: resources.displayMetrics.heightPixels

    private fun clampAndApply() {
        val minW = dp(opts.minWidthDp.toFloat())
        val minH = dp(opts.minHeightDp.toFloat())
        wPx = wPx.coerceIn(minW, maxOf(minW, layerW))
        hPx = hPx.coerceIn(minH, maxOf(minH, layerH))
        val shownH = if (minimized) barH else hPx
        if (xPx == Int.MIN_VALUE) xPx = (layerW - wPx) / 2
        if (yPx == Int.MIN_VALUE) yPx = (layerH - hPx) / 2
        xPx = xPx.coerceIn(0, maxOf(0, layerW - wPx))
        yPx = yPx.coerceIn(0, maxOf(0, layerH - shownH))
        val lp = (root.layoutParams as? FrameLayout.LayoutParams) ?: FrameLayout.LayoutParams(wPx, shownH, Gravity.TOP or Gravity.START)
        lp.width = wPx
        lp.height = shownH
        lp.gravity = Gravity.TOP or Gravity.START
        lp.leftMargin = xPx
        lp.topMargin = yPx
        root.layoutParams = lp
    }

    private fun prefs() = context.getSharedPreferences("cryo_cmod_windows", Context.MODE_PRIVATE)
    private val key get() = "$modId/${opts.id}"

    private fun restoreBounds() {
        if (opts.xDp != CryoWindowOptions.CENTER) xPx = dp(opts.xDp.toFloat())
        if (opts.yDp != CryoWindowOptions.CENTER) yPx = dp(opts.yDp.toFloat())
        if (!opts.rememberBounds) return
        val saved = prefs().getString(key, null)?.split(',')?.mapNotNull { it.toFloatOrNull() } ?: return
        if (saved.size < 5) return
        xPx = dp(saved[0]); yPx = dp(saved[1]); wPx = dp(saved[2]); hPx = dp(saved[3])
        minimized = saved[4] > 0.5f
        applyMinimized()
    }

    private fun saveBounds() {
        if (!opts.rememberBounds || closed) return
        val d = density
        runCatching {
            prefs().edit().putString(key, "${xPx / d},${yPx / d},${wPx / d},${hPx / d},${if (minimized) 1 else 0}").apply()
        }
    }

    /** Coloca a janela na camada (ou traz para frente se já estiver). */
    fun attach() {
        if (closed) return
        if (root.parent == null) {
            layer.addView(root, FrameLayout.LayoutParams(wPx, hPx, Gravity.TOP or Gravity.START))
        }
        if (layer.width == 0) layer.post { clampAndApply() } else clampAndApply()
        hiddenByMod = false
        applyVisibility()
        root.bringToFront()
    }

    // ------------------------------------------------------------------ toques

    private var downRawX = 0f
    private var downRawY = 0f
    private var startX = 0
    private var startY = 0
    private var startW = 0
    private var startH = 0
    private var dragging = false

    private fun dragTouch(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downRawX = e.rawX; downRawY = e.rawY; startX = xPx; startY = yPx; dragging = true
                root.bringToFront()
            }
            MotionEvent.ACTION_MOVE -> if (dragging) {
                xPx = startX + (e.rawX - downRawX).toInt()
                yPx = startY + (e.rawY - downRawY).toInt()
                clampAndApply()
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> if (dragging) {
                dragging = false
                saveBounds()
            }
        }
        return true
    }

    private fun resizeTouch(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downRawX = e.rawX; downRawY = e.rawY; startW = wPx; startH = hPx
                root.parent?.requestDisallowInterceptTouchEvent(true)
            }
            MotionEvent.ACTION_MOVE -> {
                wPx = startW + (e.rawX - downRawX).toInt()
                hPx = startH + (e.rawY - downRawY).toInt()
                clampAndApply()
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> saveBounds()
        }
        return true
    }

    override fun startDrag(downEvent: MotionEvent) {
        downRawX = downEvent.rawX; downRawY = downEvent.rawY; startX = xPx; startY = yPx; dragging = true
        root.bringToFront()
    }

    // ------------------------------------------------------------------ CryoGameWindow

    override fun getId(): String = opts.id

    fun titleText(): String = titleView.text?.toString().orEmpty()

    override fun setContent(view: View) {
        (view.parent as? ViewGroup)?.removeView(view)
        body.removeAllViews()
        body.addView(view, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        content = view
    }

    override fun getContent(): View? = content

    override fun setTitle(title: CharSequence?) {
        titleView.text = title ?: ""
    }

    override fun show() {
        if (closed) return
        attach()
    }

    override fun hide() {
        hiddenByMod = true
        applyVisibility()
    }

    override fun isShowing(): Boolean = !closed && root.parent != null && !hiddenByMod

    override fun close() {
        if (closed) return
        saveBounds()
        closed = true
        (root.parent as? ViewGroup)?.removeView(root)
        closeListener?.let { l -> guard { l.run() } }
        onClosed(this)
    }

    override fun isClosed(): Boolean = closed

    private fun applyMinimized() {
        body.visibility = if (minimized) View.GONE else View.VISIBLE
        handle.visibility = if (minimized || !opts.resizable) View.GONE else View.VISIBLE
        minimizeBtn.text = if (minimized) "+" else "–"
    }

    override fun setMinimized(minimized: Boolean) {
        if (opts.frameless) return
        this.minimized = minimized
        applyMinimized()
        if (root.parent != null) clampAndApply()
        saveBounds()
    }

    override fun isMinimized(): Boolean = minimized

    override fun setSize(widthDp: Int, heightDp: Int) {
        wPx = dp(widthDp.toFloat()); hPx = dp(heightDp.toFloat())
        if (root.parent != null) clampAndApply()
    }

    override fun setPosition(xDp: Int, yDp: Int) {
        xPx = dp(xDp.toFloat()); yPx = dp(yDp.toFloat())
        if (root.parent != null) clampAndApply()
    }

    override fun setOpacity(opacity: Float) {
        root.alpha = opacity.coerceIn(0.2f, 1f)
    }

    override fun bringToFront() {
        root.bringToFront()
    }

    override fun setOnCloseListener(listener: Runnable?) {
        closeListener = listener
    }

    /** Fecha sem chamar o mod (jogo saindo / mod parado). */
    fun destroy() {
        if (closed) return
        saveBounds()
        closed = true
        (root.parent as? ViewGroup)?.removeView(root)
    }

    /** Mostra/esconde a janela junto com o resto do mod (sem mudar o estado dela). */
    fun setSuppressed(suppressed: Boolean) {
        if (closed) return
        this.suppressed = suppressed
        applyVisibility()
    }
}
