/*
 * Zalith Launcher 2
 * Copyright (C) 2025-2026 MovTery <movtery228@qq.com> and contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
 * See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/gpl-3.0.txt>.
 */

package com.russoviller.cryogenic.game.launch

import androidx.collection.ArrayMap
import com.russoviller.cryogenic.BuildConfig
import com.russoviller.cryogenic.BuildKeys
import com.russoviller.cryogenic.bridge.LoggerBridge
import com.russoviller.cryogenic.game.account.Account
import com.russoviller.cryogenic.game.account.cape.CapeYggdrasilProxy
import com.russoviller.cryogenic.game.account.isAuthServerAccount
import com.russoviller.cryogenic.game.account.isMicrosoftAccount
import com.russoviller.cryogenic.game.account.isLocalAccount
import com.russoviller.cryogenic.game.account.offline.OfflineYggdrasilServer
import com.russoviller.cryogenic.game.multirt.Runtime
import com.russoviller.cryogenic.game.path.getAssetsHome
import com.russoviller.cryogenic.game.path.getLibrariesHome
import com.russoviller.cryogenic.game.plugin.natives.NativePluginManager
import com.russoviller.cryogenic.game.version.download.artifactToPath
import com.russoviller.cryogenic.game.version.download.filterLibrary
import com.russoviller.cryogenic.game.version.download.getLibraryReplacement
import com.russoviller.cryogenic.game.version.installed.Version
import com.russoviller.cryogenic.game.version.installed.VersionInfo
import com.russoviller.cryogenic.game.versioninfo.models.GameManifest
import com.russoviller.cryogenic.path.LibPath
import com.russoviller.cryogenic.path.PathManager
import com.russoviller.cryogenic.ui.screens.content.elements.QuickPlay
import com.russoviller.cryogenic.utils.file.child
import com.russoviller.cryogenic.utils.logging.Logger
import com.russoviller.cryogenic.utils.network.ServerAddress
import com.russoviller.cryogenic.utils.string.insertJSONValueList
import com.russoviller.cryogenic.utils.string.isEmptyOrBlank
import com.russoviller.cryogenic.utils.string.isLowerTo
import com.russoviller.cryogenic.utils.string.isNotEmptyOrBlank
import com.russoviller.cryogenic.utils.string.splitPreservingQuotes
import com.russoviller.cryogenic.utils.string.toUnicodeEscaped
import java.io.File

private const val TAG = "LaunchArgs"

class LaunchArgs(
    private val runtimeLibraryPath: String,
    private val account: Account,
    private val offlineServer: OfflineYggdrasilServer,
    private val gameDirPath: File,
    private val version: Version,
    private val clientJar: File,
    private val gameManifest: GameManifest,
    private val lwjglVersion: Int,
    private val runtime: Runtime,
    private val readAssetsFile: (path: String) -> String,
    private val getCacioJavaArgs: (isJava8: Boolean) -> List<String>,
    private val onCapeProxyStarted: (CapeYggdrasilProxy) -> Unit = {}
) {
    fun getAllArgs(): List<String> {
        val argsList: MutableList<String> = ArrayList()

        argsList.addAll(getJavaArgs())
        argsList.addAll(getMinecraftJVMArgs())
        argsList.addAll(NativePluginManager.getJVMEnv())

        if (runtime.javaVersion > 8) {
            argsList.add("--add-exports")
            val pkg: String = gameManifest.mainClass.substring(0, gameManifest.mainClass.lastIndexOf("."))
            argsList.add("$pkg/$pkg=ALL-UNNAMED")
        }

        argsList.add("mio.Wrapper")
        argsList.add(gameManifest.mainClass)
        argsList.addAll(getMinecraftClientArgs())

        version.getVersionInfo()?.let { info ->
            val quickPlay = version.quickPlaySingle
            if (quickPlay != null) {
                when (quickPlay) {
                    is QuickPlay.Save -> {
                        if (quickPlay.saveName.isEmptyOrBlank()) return@let

                        if (info.quickPlay.isQuickPlaySingleplayer) {
                            //将不受支持的字符转换为Unicode
                            val saveName = quickPlay.saveName.toUnicodeEscaped()
                            argsList.apply {
                                add("--quickPlaySingleplayer")
                                add(saveName)
                            }
                        } else {
                            val msg = "Quick Play for singleplayer is not supported and has been skipped."
                            LoggerBridge.append(msg)
                            Logger.warning(TAG, msg)
                        }
                    }
                    is QuickPlay.Server -> {
                        argsList.addQuickPlayServer(
                            address = quickPlay.serverAddress,
                            quickPlay = info.quickPlay
                        )
                    }
                }
            } else {
                version.getServerIp()?.let { address ->
                    argsList.addQuickPlayServer(
                        address = address,
                        quickPlay = info.quickPlay
                    )
                }
            }
        }

        //26.4+: na partida em que o datafix do options.txt troca a API por "default" (Vulkan), segura o OpenGL
        argsList.addAll(
            GraphicsBackendRule.forcedArgs(
                version.getGraphicsApi(),
                version.getVersionInfo()?.minecraftVersion,
                File(gameDirPath, "options.txt")
            )
        )

        //追加版本配置的游戏参数，置于参数列表末尾
        argsList.addAll(version.getGameArgs().splitPreservingQuotes())

        return argsList
    }

    private fun MutableList<String>.addQuickPlayServer(
        address: String,
        quickPlay: VersionInfo.QuickPlay
    ) {
        runCatching {
            ServerAddress.parse(address)
        }.onFailure {
            val msg = "Unable to resolve the server address: $address. The automatic server join feature is unavailable."
            LoggerBridge.append(msg)
            Logger.warning(TAG, msg, it)
        }.getOrNull()?.let { parsed ->
            val args = if (quickPlay.isQuickPlayMultiplayer) {
                val port = if (parsed.port < 0) {
                    ServerAddress.DEFAULT_PORT
                } else {
                    parsed.port
                }

                listOf(
                    "--quickPlayMultiplayer",
                    "${parsed.getASCIIHost()}:$port"
                )
            } else {
                val port = parsed.port.takeIf { it >= 0 } ?: ServerAddress.DEFAULT_PORT
                listOf("--server", parsed.getASCIIHost(), "--port", port.toString())
            }

            addAll(args)
        }
    }

    /**
     * 组装 LWJGL 组件 classpath
     * 版本 >= 3.4.1 -> 使用 3.4.1 组件；否则使用 3.3.3 组件。
     * LWJGL2 时代（版本 <= 299）额外加入 lwjgl-lwjglx.jar 桥接层。
     * lwjgl.jar 核心优先 -> merged-modules -> 其余模块。
     */
    private fun getLWJGL3ClassPath(): String {
        val versionDir = lwjglVersionDir(lwjglVersion)
        val dir = File(PathManager.DIR_COMPONENTS, "lwjgl/$versionDir")
        val isLwjgl2 = lwjglVersion in 1..299
        return dir.listFiles { file -> file.name.endsWith(".jar") }
            ?.sortedBy { file -> lwjglJarOrder(file.name, versionDir, isLwjgl2) }
            ?.filter { file -> isLwjgl2 || file.name != "lwjgl-lwjglx.jar" }
            ?.joinToString(":") { it.absolutePath }
            ?: ""
    }

    private fun lwjglJarOrder(name: String, versionDir: String, isLwjgl2: Boolean): Int = when (name) {
        "lwjgl.jar" -> 0
        "lwjgl-$versionDir-merged-modules.jar" -> 1
        "lwjgl-lwjglx.jar" -> 3 // 桥接层放最后，仅 LWJGL2 使用
        else -> 2
    }

    private fun startCapeProxy(upstream: CapeYggdrasilProxy.Upstream): CapeYggdrasilProxy? {
        val override = account.getCapeOverrideFile()
        if (!override.exists()) return null
        val bytes = runCatching { override.readBytes() }.getOrNull()?.takeIf { it.isNotEmpty() } ?: return null
        val skin = runCatching { account.getSkinFile().takeIf { it.exists() }?.readBytes() }.getOrNull()
        val proxy = CapeYggdrasilProxy.create(upstream, account.profileId, bytes, skin)
        if (proxy == null) {
            val msg = "Failed to start launcher cape proxy, launching without the selected cape"
            LoggerBridge.append(msg)
            Logger.warning(TAG, msg)
            return null
        }
        onCapeProxyStarted(proxy)
        val msg = "Using launcher cape proxy on ${proxy.apiRoot()}"
        LoggerBridge.append(msg)
        Logger.info(TAG, msg)
        return proxy
    }

    private fun proxyCapeAgentArg(proxy: CapeYggdrasilProxy): String? {
        val cape = proxy.capeUrl() ?: return null
        return capeAgentArg(cape, proxy.skinUrl(), account.skinModelType == com.russoviller.cryogenic.game.account.wardrobe.SkinModelType.ALEX, proxy.privateKeyBase64())
    }

    /**
     * Capa do launcher em servidores: o servidor manda as texturas do jogador (com a capa da conta
     * Microsoft, ou nenhuma); o CryoCapeAgent troca a capa só do próprio jogador, do lado do cliente.
     * A configuração vai num arquivo privado (a chave assina as texturas para o authlib-injector).
     */
    private fun capeAgentArg(capeUrl: String, skinUrl: String?, slim: Boolean, privateKey: String): String? {
        if (!LibPath.CRYO_CAPE_AGENT.exists()) return null
        return runCatching {
            val name = account.username
            val offlineUuid = java.util.UUID.nameUUIDFromBytes("OfflinePlayer:$name".toByteArray(Charsets.UTF_8)).toString().replace("-", "")
            val props = java.util.Properties().apply {
                setProperty("names", name)
                setProperty("uuids", listOf(account.profileId.replace("-", ""), offlineUuid).joinToString(","))
                setProperty("cape", capeUrl)
                setProperty("skin", skinUrl.orEmpty())
                setProperty("slim", slim.toString())
                setProperty("key", privateKey)
            }
            val file = File(PathManager.DIR_CACHE, "cryo_cape_agent.properties")
            file.parentFile?.mkdirs()
            file.writer(Charsets.UTF_8).use { props.store(it, null) }
            file.setReadable(false, false); file.setReadable(true, true)
            LoggerBridge.append("Using launcher cape on servers (CryoCapeAgent)")
            "-javaagent:${LibPath.CRYO_CAPE_AGENT.absolutePath}=${file.absolutePath}"
        }.onFailure { e -> Logger.warning(TAG, "CryoCapeAgent disabled", e) }.getOrNull()
    }

    private fun getJavaArgs(): List<String> {
        val argsList: MutableList<String> = ArrayList()

        if (account.isLocalAccount()) {
            if (account.hasSkinFile || account.getCapeFile().exists()) {
                offlineServer.start()
                offlineServer.addCharacter(account)
                //if/else (não "?.let {} ?: run {}"): sem capa o let devolvia null, caía no "run",
                //desligava o servidor e o authlib-injector fechava o jogo (Connection refused)
                val port = offlineServer.getPort()
                if (port != null) {
                    val msg = "Using offline Yggdrasil server on port $port"
                    LoggerBridge.append(msg)
                    Logger.info(TAG, msg)
                    argsList.add("-javaagent:${LibPath.AUTHLIB_INJECTOR.absolutePath}=http://127.0.0.1:$port")
                    argsList.add("-Dauthlibinjector.side=client")
                    offlineServer.agentTextures(account)?.takeIf { it.capeUrl != null }?.let { t ->
                        capeAgentArg(t.capeUrl!!, t.skinUrl, t.slim, t.privateKeyBase64)?.let(argsList::add)
                    }
                } else run {
                    //无法获取端口号，说明服务器未成功启动
                    val msg = "Failed to start offline Yggdrasil server!"
                    LoggerBridge.append(msg)
                    Logger.warning(TAG, msg)
                    //本次启动将被忽略，为避免浪费性能，关停服务器
                    offlineServer.stop()
                }
            }
        } else if (account.isAuthServerAccount()) {
            if (account.otherBaseUrl!!.contains("auth.mc-user.com")) {
                argsList.add("-javaagent:${LibPath.NIDE_8_AUTH.absolutePath}=${account.otherBaseUrl!!.replace("https://auth.mc-user.com:233/", "")}")
                argsList.add("-Dnide8auth.client=true")
            } else {
                val proxy = startCapeProxy(CapeYggdrasilProxy.Upstream.Custom(account.otherBaseUrl!!))
                if (proxy != null) {
                    argsList.add("-javaagent:${LibPath.AUTHLIB_INJECTOR.absolutePath}=${proxy.apiRoot()}")
                    proxy.upstreamPublicKey?.takeIf { LibPath.CRYO_KEY_AGENT.exists() }?.let { key ->
                        argsList.add("-javaagent:${LibPath.CRYO_KEY_AGENT.absolutePath}=$key")
                    }
                    proxyCapeAgentArg(proxy)?.let(argsList::add)
                } else {
                    argsList.add("-javaagent:${LibPath.AUTHLIB_INJECTOR.absolutePath}=${account.otherBaseUrl}")
                }
                argsList.add("-Dauthlibinjector.side=client")
            }
        } else if (account.isMicrosoftAccount()) {
            startCapeProxy(CapeYggdrasilProxy.Upstream.Mojang)?.let { proxy ->
                argsList.add("-javaagent:${LibPath.AUTHLIB_INJECTOR.absolutePath}=${proxy.apiRoot()}")
                argsList.add("-Dauthlibinjector.side=client")
                argsList.add("-Dauthlibinjector.noShowServerName")
                proxyCapeAgentArg(proxy)?.let(argsList::add)
            }
        }

        argsList.addAll(getCacioJavaArgs(runtime.javaVersion == 8))

        //MioLibPatcher 需作为 JVM 选项注册在 cacio agent 之后、-cp 之前
        if (MioPatcherGuard.isDisabled()) {
            //a partida anterior fechou ao carregar o agente neste aparelho: abre sem ele
            LoggerBridge.appendInfo("MioLibPatcher: disabled on this device (the previous launch failed to load com.mio.libpatcher.MainAgent)")
        } else {
            argsList.add("-javaagent:${LibPath.MIO_LIB_PATCHER.absolutePath}")
        }

        val configFilePath = version.getVersionPath().child("log4j2.xml")
        if (!configFilePath.exists()) {
            val is7 = (version.getVersionInfo()?.minecraftVersion ?: "0.0").isLowerTo("1.12")
            runCatching {
                val content = if (is7) {
                    readAssetsFile("components/log4j-1.7.xml")
                } else {
                    readAssetsFile("components/log4j-1.12.xml")
                }
                configFilePath.writeText(content)
            }.onFailure {
                Logger.warning(TAG, "Failed to write fallback Log4j configuration autonomously!", it)
            }
        }
        argsList.add("-Dlog4j.configurationFile=${configFilePath.absolutePath}")
        argsList.add("-Dminecraft.client.jar=${clientJar.absolutePath}")
        argsList.add("-Dminecraft.launcher.brand=${BuildKeys.LAUNCHER_NAME}")
        argsList.add("-Dminecraft.launcher.version=${BuildConfig.VERSION_NAME}")

        return argsList
    }

    private fun getMinecraftJVMArgs(): Array<String> {
//        // Parse Forge 1.17+ additional JVM Arguments
//        if (versionInfo.inheritsFrom == null || versionInfo.arguments == null || versionInfo.arguments.jvm == null) {
//            return emptyArray()
//        }

        val varArgMap: MutableMap<String, String> = android.util.ArrayMap()
        val launchClassPath = buildList {
            add(getLWJGL3ClassPath())
            add(LibPath.MIO_LAUNCH_WRAPPER.absolutePath)
            putLaunchClassPath(gameManifest)
            //o jar do agente também no -cp (no fim, igual ao que o Java faria sozinho): em alguns
            //aparelhos o Java não acha a classe só pelo -javaagent e fecha ao abrir o jogo
            if (!MioPatcherGuard.isDisabled()) add(LibPath.MIO_LIB_PATCHER.absolutePath)
        }.joinToString(":")
        var hasClasspath = false //是否已经在jvm参数中包含 ${classpath} 配置

        varArgMap["classpath_separator"] = ":"
        varArgMap["library_directory"] = getLibrariesHome(version.getGameHome())
        varArgMap["version_name"] = gameManifest.id
        varArgMap["natives_directory"] = runtimeLibraryPath
        setLauncherInfo(varArgMap)

        fun Any.processJvmArg(): String? = (this as? String)?.let { argument ->
            if (argument.startsWith("-Djava.library.path=")) {
                //26.2+ Mojang 更改到了具体的路径，需要手动重定向
                return@let $$"-Djava.library.path=${natives_directory}"
            }
            when {
                argument.startsWith("-DignoreList=") -> {
                    "$argument,${version.getVersionName()}.jar"
                }
                argument.contains("-Dio.netty.native.workdir") ||
                argument.contains("-Djna.tmpdir") ||
                argument.contains("-Dorg.lwjgl.system.SharedLibraryExtractPath") -> {
                    //使用一个可读的目录
                    argument.replace($$"${natives_directory}", PathManager.DIR_CACHE.absolutePath)
                }
                argument == $$"${classpath}" -> {
                    hasClasspath = true
                    launchClassPath
                }
                else -> argument
            }
        }

        val jvmArgs = gameManifest.arguments?.jvm
            ?.mapNotNull { it.processJvmArg() }
            ?.toTypedArray()
            ?: emptyArray()

        val replacedArgs = insertJSONValueList(jvmArgs, varArgMap)
        return if (hasClasspath) {
            replacedArgs
        } else {
            //不包含 ${classpath} 配置，则需要手动添加
            replacedArgs + arrayOf("-cp", launchClassPath)
        }
    }

    /**
     * [Modified from PojavLauncher](https://github.com/PojavLauncherTeam/PojavLauncher/blob/a6f3fc0/app_pojavlauncher/src/main/java/net/kdt/pojavlaunch/Tools.java#L572-L592)
     */
    private fun MutableList<String>.putLaunchClassPath(gameManifest: GameManifest) {
        val classpath: Array<String> = generateLibClasspath(gameManifest)

        for (jarFile in classpath) {
            val jarFileObj = File(jarFile)
            if (!jarFileObj.exists()) {
                Logger.debug(TAG, "Ignored non-exists file: $jarFile")
                continue
            }
            add(jarFile)
        }
        if (clientJar.exists()) {
            add(clientJar.absolutePath)
        }
    }

    /**
     * [Modified from PojavLauncher](https://github.com/PojavLauncherTeam/PojavLauncher/blob/a6f3fc0/app_pojavlauncher/src/main/java/net/kdt/pojavlaunch/Tools.java#L871-L882)
     */
    private fun generateLibClasspath(gameManifest: GameManifest): Array<String> {
        val libSortFix = LibSortFix()
        val libs = LinkedHashMap<GameManifest.Library, String>()

        for (libItem in gameManifest.libraries) {
            if (!(GameManifest.Rule.checkRules(libItem.rules) && !libItem.isNative)) continue
            val path = libItem.progressLibrary() ?: continue
            with(libSortFix) {
                libs.insertLib(libItem, getLibrariesHome(version.getGameHome()) + "/" + path)
            }
        }

        return libs.values.toTypedArray<String>()
    }


    /**
     * @return 库相对路径
     */
    private fun GameManifest.Library.progressLibrary(): String? {
        if (filterLibrary()) return null

        var path = artifactToPath(this)

        val versionSegment = name.split(":").getOrNull(2) ?: return path
        val versionParts = versionSegment.split(".")

        getLibraryReplacement(name, versionParts)?.let { replacement ->
            Logger.debug(TAG, "Library ${this.name} has been changed to version ${replacement.newName.split(":").last()}")
            path = replacement.newPath
        }

        return path
    }

    private fun getMinecraftClientArgs(): Array<String> {
        val varArgMap: MutableMap<String, String> = ArrayMap()
        varArgMap["auth_session"] = account.accessToken
        varArgMap["auth_access_token"] = account.accessToken
        varArgMap["auth_player_name"] = account.username
        varArgMap["auth_uuid"] = account.profileId.replace("-", "")
        varArgMap["auth_xuid"] = account.xUid ?: ""
        varArgMap["assets_root"] = getAssetsHome(version.getGameHome())
        varArgMap["assets_index_name"] = gameManifest.assetIndex.id
        varArgMap["game_assets"] = getAssetsHome(version.getGameHome())
        varArgMap["game_directory"] = gameDirPath.absolutePath
        varArgMap["user_properties"] = "{}"
        varArgMap["user_type"] = "msa"
        varArgMap["version_name"] = gameManifest.id

        setLauncherInfo(varArgMap)

        val minecraftArgs: MutableList<String> = ArrayList()
        gameManifest.arguments?.apply {
            // Support Minecraft 1.13+
            game.forEach { if (it is String) minecraftArgs.add(it) }
        }

        return insertJSONValueList(
            splitAndFilterEmpty(
                gameManifest.minecraftArguments ?:
                minecraftArgs.toTypedArray().joinToString(" ")
            ), varArgMap
        )
    }

    private fun setLauncherInfo(verArgMap: MutableMap<String, String>) {
        verArgMap["launcher_name"] = BuildKeys.LAUNCHER_NAME
        verArgMap["launcher_version"] = BuildConfig.VERSION_NAME
        verArgMap["version_type"] = version.getCustomInfo()
            .takeIf { it.isNotEmptyOrBlank() }
            ?: gameManifest.type
    }

    private fun splitAndFilterEmpty(arg: String): Array<String> {
        val list: MutableList<String> = ArrayList()
        arg.split(" ").forEach {
            if (it.isNotEmpty()) list.add(it)
        }
        return list.toTypedArray()
    }
}

/**
 * 从版本清单中探测要求的 LWJGL 主版本
 * 解析 `org.lwjgl:lwjgl:X.Y.Z` / `org.lwjgl.lwjgl:lwjgl:X.Y.Z` 坐标，
 * 返回去掉句点后的整数（如 3.3.3→333、3.4.1→341、2.9.9→299）
 * @return 无法确定时返回 0（默认按 LWJGL3 处理）
 */
fun detectLwjglVersion(manifest: GameManifest): Int {
    for (lib in manifest.libraries) {
        val name = lib.name ?: continue
        val versionPrefix = when {
            name.startsWith("org.lwjgl.lwjgl:lwjgl:") -> "org.lwjgl.lwjgl:lwjgl:"
            name.startsWith("org.lwjgl:lwjgl:") -> "org.lwjgl:lwjgl:"
            else -> continue
        }
        val intVersion = name.substring(versionPrefix.length)
            .takeWhile { it.isDigit() || it == '.' }
            .filter { it != '.' }
            .toIntOrNull()
        if (intVersion != null && intVersion in 200..999) return intVersion
    }
    return 0
}

/**
 * LWJGL 版本整数 -> 组件目录名。
 * 版本 >= 3.4.1 -> 3.4.1 组件；否则（含 LWJGL2 桥接场景）-> 3.3.3 组件
 */
fun lwjglVersionDir(lwjglVersion: Int): String = if (lwjglVersion >= 341) "3.4.1" else "3.3.3"

fun lwjglMinimumJava(lwjglVersion: Int): Int = if (lwjglVersionDir(lwjglVersion) == "3.4.1") 17 else 8
