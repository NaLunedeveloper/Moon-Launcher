package com.russoviller.cryogenic.components

import android.content.Context
import com.russoviller.cryogenic.path.PathManager
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.util.zip.CRC32

/**
 * Confere, byte a byte, os arquivos de um componente já extraído com os do APK.
 *
 * O arquivo "version" só diz qual pacote foi extraído, não se os arquivos estão inteiros: um .jar
 * corrompido ou cortado no armazenamento (ex.: MioLibPatcher.jar) passava na verificação e o Java
 * fechava ao abrir o jogo ("ClassNotFoundException: com.mio.libpatcher.MainAgent" ao carregar o
 * -javaagent). Usado só nos componentes pequenos que o jogo carrega como agente/classpath.
 */
object ComponentIntegrity {
    /** Arquivos diferentes do APK (caminho relativo), vazio = tudo certo. */
    fun damagedFiles(context: Context, component: Components): List<String> {
        val am = context.assets
        val root = File(PathManager.DIR_COMPONENTS, component.component)
        val out = ArrayList<String>()
        fun walk(assetPath: String, rel: String) {
            val children = am.list(assetPath).orEmpty()
            for (child in children) {
                val childAsset = "$assetPath/$child"
                val childRel = if (rel.isEmpty()) child else "$rel/$child"
                val assetStream = try { am.open(childAsset) } catch (_: IOException) { null }
                if (assetStream == null) {
                    walk(childAsset, childRel)
                    continue
                }
                val file = File(root, childRel)
                val (assetCrc, assetLen) = assetStream.use { crcOf(it) }
                if (!file.isFile || file.length() != assetLen) {
                    out += childRel
                    continue
                }
                val fileCrc = runCatching { file.inputStream().use { crcOf(it).first } }.getOrNull()
                if (fileCrc != assetCrc) out += childRel
            }
        }
        walk(component.assetsDir, "")
        return out
    }

    private fun crcOf(input: InputStream): Pair<Long, Long> {
        val crc = CRC32()
        val buf = ByteArray(64 * 1024)
        var total = 0L
        while (true) {
            val n = input.read(buf)
            if (n < 0) break
            crc.update(buf, 0, n)
            total += n
        }
        return crc.value to total
    }
}
