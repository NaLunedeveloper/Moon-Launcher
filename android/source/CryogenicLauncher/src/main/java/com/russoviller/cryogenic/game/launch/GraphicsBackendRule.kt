package com.russoviller.cryogenic.game.launch

import com.russoviller.cryogenic.game.version.installed.GraphicsApi
import com.russoviller.cryogenic.utils.device.normalizeMcVersion
import java.io.File

/**
 * Minecraft 26.4 mudou duas coisas na API gráfica:
 * - "Default" (preferredGraphicsBackend:"default") passou a ser "Prefer Vulkan";
 * - um datafix (OptionsForceDefaultGraphicsApiFix, versão de dados 5117) troca o valor salvo por "default"
 *   em todo options.txt mais antigo (ou sem "version", como o criado pelo Launcher).
 *
 * Com "Padrão (OpenGL)" no Launcher, o jogo acabaria no Vulkan sem ninguém pedir. Esta regra mantém o OpenGL:
 * "default" vira "opengl" no options.txt e, na partida em que o datafix ainda vai rodar, o jogo recebe
 * `--graphicsBackend opengl`. Quem escolher "Prefer Vulkan" dentro do jogo continua no Vulkan.
 */
object GraphicsBackendRule {
    const val OPTION = "preferredGraphicsBackend"
    /** Versão de dados do OptionsForceDefaultGraphicsApiFix. */
    const val FORCE_DEFAULT_FIX_DATA_VERSION = 5117

    /** 26.4 ou mais nova (snapshots, pre e rc da 26.4 incluídos). */
    fun defaultMeansVulkan(mcVersion: String?): Boolean {
        val parts = normalizeMcVersion(mcVersion ?: return false).split('.')
        val major = parts.getOrNull(0)?.toIntOrNull() ?: return false
        val minor = parts.getOrNull(1)?.takeWhile { it.isDigit() }?.toIntOrNull() ?: 0
        return major > 26 || (major == 26 && minor >= 4)
    }

    /** Valor para gravar no options.txt, ou null para manter o que já está lá. */
    fun optionValue(api: GraphicsApi, mcVersion: String?, current: String?): String? = when (api) {
        GraphicsApi.DEFAULT -> if (current == null) api.option else null
        GraphicsApi.DEFAULT_OPENGL ->
            if (current == null || (defaultMeansVulkan(mcVersion) && current.trim().trim('"') == "default")) api.option
            else null
        else -> api.option
    }

    /** Argumentos extras do jogo para esta partida (só quando o datafix ainda vai rodar). */
    fun forcedArgs(api: GraphicsApi, mcVersion: String?, optionsFile: File): List<String> {
        if (api != GraphicsApi.DEFAULT_OPENGL || !defaultMeansVulkan(mcVersion)) return emptyList()
        val dataVersion = runCatching {
            optionsFile.takeIf { it.isFile }?.useLines { lines ->
                lines.firstOrNull { it.startsWith("version:") }
            }?.substringAfter(':')?.trim()?.toIntOrNull()
        }.getOrNull()
        return if (dataVersion == null || dataVersion < FORCE_DEFAULT_FIX_DATA_VERSION) listOf("--graphicsBackend", "opengl")
        else emptyList()
    }
}
