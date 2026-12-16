package com.russoviller.cryogenic.cmod

import android.os.Handler
import android.os.Looper
import com.russoviller.cryogenic.utils.logging.Logger
import java.util.concurrent.ConcurrentHashMap

/**
 * Proteção contra erros dos CryoMods fora da API (ex.: um listener de View, um BroadcastReceiver
 * ou um runOnUiThread do próprio mod). Sem ela, uma exceção dessas fecha o processo inteiro
 * (o jogo ou o Launcher), e em alguns celulares o mod falha onde em outros não falha.
 *
 * Só erros com código do mod na pilha são segurados; qualquer outro erro segue o caminho normal.
 * O mod que falhou é desligado (com o erro no log dele) para o erro não se repetir a cada quadro.
 */
internal object CmodCrashShield {
    private const val TAG = "CryoMods/Shield"
    /** prefixo de pacote (com ponto no fim) -> id do mod */
    private val prefixes = ConcurrentHashMap<String, String>()
    @Volatile private var installed = false
    @Volatile private var onModCrash: ((String, Throwable) -> Unit)? = null

    private val RESERVED = listOf(
        "com.russoviller.cryogenic.", "android.", "androidx.", "java.", "javax.", "kotlin.", "kotlinx.",
        "dalvik.", "com.android.", "sun.", "org.json.", "org.xml.", "org.w3c."
    )

    /** Liga o pacote das classes principais do mod ao id dele. */
    fun register(modId: String, vararg classNames: String?) {
        for (name in classNames) {
            val pkg = name?.substringBeforeLast('.', "")?.takeIf { it.isNotEmpty() } ?: continue
            val prefix = "$pkg."
            if (RESERVED.any { prefix.startsWith(it) || it.startsWith(prefix) }) continue
            prefixes[prefix] = modId
        }
    }

    fun unregister(modId: String) {
        prefixes.entries.removeIf { it.value == modId }
    }

    /** Id do mod cujo código está na pilha do erro (ou numa das causas), ou null. */
    fun modOf(error: Throwable): String? {
        if (prefixes.isEmpty()) return null
        var t: Throwable? = error
        var depth = 0
        while (t != null && depth++ < 12) {
            for (frame in t.stackTrace) {
                val cls = frame.className
                for ((prefix, id) in prefixes) if (cls.startsWith(prefix)) return id
            }
            t = t.cause?.takeIf { it !== t }
        }
        return null
    }

    /**
     * Instala a proteção no processo atual (uma vez). [handler] desliga o mod que falhou.
     * Deve ser chamado na thread principal.
     */
    fun install(handler: (modId: String, error: Throwable) -> Unit) {
        onModCrash = handler
        if (installed) return
        installed = true
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        //threads criadas pelo mod: o erro fica no mod, a thread termina e o processo continua
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            val id = if (thread !== Looper.getMainLooper().thread) modOf(error) else null
            if (id != null) report(id, error) else previous?.uncaughtException(thread, error)
        }
        //thread principal: o laço de mensagens continua depois de um erro do mod
        Handler(Looper.getMainLooper()).post {
            while (true) {
                try {
                    Looper.loop()
                    return@post
                } catch (error: Throwable) {
                    val id = modOf(error) ?: throw error
                    report(id, error)
                }
            }
        }
    }

    private fun report(modId: String, error: Throwable) {
        Logger.error(TAG, "CryoMod $modId crashed and was stopped", error)
        runCatching { onModCrash?.invoke(modId, error) }
        unregister(modId)
    }
}
