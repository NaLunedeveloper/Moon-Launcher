package com.russoviller.cryogenic.game.secondary

import com.google.gson.Gson
import com.russoviller.cryogenic.game.account.Account
import com.russoviller.cryogenic.game.account.AccountType
import com.russoviller.cryogenic.game.account.AccountsManager
import com.russoviller.cryogenic.path.PathManager
import com.russoviller.cryogenic.setting.AllSettings
import java.io.File

/**
 * Contas da tela secundária.
 *
 * O jogo secundário nunca usa a conta do jogo principal (dois jogos com a mesma conta derrubam um ao
 * outro nos servidores). A pessoa escolhe outra conta do Launcher ou cria uma só para a tela
 * secundária (offline ou outra Microsoft); essas ficam num arquivo próprio e não aparecem na lista
 * de contas do Launcher.
 */
object SecondaryAccounts {
    private val gson = Gson()
    private val file: File get() = File(PathManager.DIR_FILES_PRIVATE, "secondary_accounts.json")

    @Volatile private var cache: List<Account>? = null

    /** Contas criadas só para a tela secundária. */
    @Synchronized
    fun own(): List<Account> {
        cache?.let { return it }
        val list = runCatching {
            if (!file.isFile) emptyList()
            else gson.fromJson(file.readText(), Array<Account>::class.java)?.toList().orEmpty()
        }.getOrDefault(emptyList()).filter { it.username.isNotBlank() }
        cache = list
        return list
    }

    @Synchronized
    private fun write(list: List<Account>) {
        cache = list
        runCatching {
            val tmp = File(file.parentFile, file.name + ".tmp")
            tmp.writeText(gson.toJson(list.toTypedArray()))
            if (!tmp.renameTo(file)) {
                file.writeText(gson.toJson(list.toTypedArray()))
                tmp.delete()
            }
        }
    }

    /** É a mesma pessoa/jogador da conta principal? (mesma conta, mesmo perfil ou mesmo nome) */
    fun isSameAsMain(account: Account, main: Account?): Boolean {
        if (main == null) return false
        return account.uniqueUUID == main.uniqueUUID ||
            account.profileId.equals(main.profileId, ignoreCase = true) ||
            account.username.equals(main.username, ignoreCase = true)
    }

    /** Contas que a tela secundária pode usar: as próprias + as do Launcher, menos a principal. */
    fun candidates(main: Account?): List<Account> {
        val launcher = runCatching { AccountsManager.accountsFlow.value }.getOrDefault(emptyList())
        val ownList = own()
        return (ownList + launcher.filter { l -> ownList.none { it.uniqueUUID == l.uniqueUUID } })
            .filterNot { isSameAsMain(it, main) }
    }

    fun isOwn(account: Account): Boolean = own().any { it.uniqueUUID == account.uniqueUUID }

    /** Conta escolhida (null = nenhuma válida: o botão de iniciar fica bloqueado). */
    fun selected(main: Account?): Account? {
        val id = AllSettings.cryoSecondaryAccount.getValue()
        if (id.isBlank()) return null
        return candidates(main).firstOrNull { it.uniqueUUID == id }
    }

    fun select(account: Account) {
        AllSettings.cryoSecondaryAccount.save(account.uniqueUUID)
    }

    enum class OfflineResult { OK, EMPTY, INVALID, SAME_AS_MAIN, EXISTS }

    private val nameRegex = Regex("^[A-Za-z0-9_]{3,16}$")

    /** Cria uma conta offline só da tela secundária (nome no padrão do Minecraft: 3 a 16, letras/números/_). */
    fun addOffline(name: String, main: Account?): Pair<OfflineResult, Account?> {
        val clean = name.trim()
        if (clean.isEmpty()) return OfflineResult.EMPTY to null
        if (!nameRegex.matches(clean)) return OfflineResult.INVALID to null
        val account = Account(username = clean, accountType = AccountType.LOCAL.tag)
        if (isSameAsMain(account, main)) return OfflineResult.SAME_AS_MAIN to null
        if (own().any { it.username.equals(clean, ignoreCase = true) }) return OfflineResult.EXISTS to null
        write(own() + account)
        select(account)
        return OfflineResult.OK to account
    }

    /** Guarda uma conta Microsoft logada só para a tela secundária (substitui a do mesmo perfil). */
    fun addMicrosoft(account: Account): Boolean {
        val list = own().filterNot { it.profileId.equals(account.profileId, ignoreCase = true) }
        write(list + account)
        select(account)
        return true
    }

    /** Atualiza (ex.: token renovado) uma conta própria. Contas do Launcher não são mexidas aqui. */
    fun update(account: Account) {
        val list = own()
        if (list.none { it.uniqueUUID == account.uniqueUUID }) return
        write(list.map { if (it.uniqueUUID == account.uniqueUUID) account else it })
    }

    fun remove(account: Account) {
        write(own().filterNot { it.uniqueUUID == account.uniqueUUID })
        if (AllSettings.cryoSecondaryAccount.getValue() == account.uniqueUUID) {
            AllSettings.cryoSecondaryAccount.save("")
        }
    }
}
