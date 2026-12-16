package com.russoviller.cryogenic.utils

import android.content.Context

/**
 * Mensagens rápidas (Toast) do Launcher: desligadas. O RussoViller pediu para não aparecer mais
 * nenhuma mensagem desse tipo; todas as chamadas passam por aqui e não mostram nada.
 */
object CryoToast {
    class Silent {
        fun show() {}
        fun cancel() {}
        fun setGravity(gravity: Int, xOffset: Int, yOffset: Int) {}
        fun setText(text: CharSequence?) {}
        fun setText(resId: Int) {}
        fun setDuration(duration: Int) {}
    }

    private val silent = Silent()

    @JvmStatic
    fun makeText(context: Context?, text: CharSequence?, duration: Int): Silent = silent

    @JvmStatic
    fun makeText(context: Context?, resId: Int, duration: Int): Silent = silent
}
