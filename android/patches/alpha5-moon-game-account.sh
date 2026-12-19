#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"

test -s "$JAVA/feature/accounts/AccountUtils.kt"
test -s "$JAVA/feature/accounts/OtherLoginHelper.kt"
test -s "$JAVA/ui/fragment/AccountFragment.kt"

python3 - "$JAVA/feature/accounts/AccountUtils.kt" "$JAVA/feature/accounts/OtherLoginHelper.kt" "$JAVA/ui/fragment/AccountFragment.kt" <<'PY'
from pathlib import Path
import sys

account_utils = Path(sys.argv[1])
other_helper = Path(sys.argv[2])
account_fragment = Path(sys.argv[3])

# Moon game accounts use the existing Authlib-Injector/Yggdrasil account type.
# Do not persist the account password in MinecraftAccount JSON. Renew the
# short-lived game token using the saved refreshable Yggdrasil access token.
text = account_utils.read_text(encoding="utf-8")
if "import com.movtery.zalithlauncher.feature.login.OtherLoginApi" not in text:
    anchor = "import com.movtery.zalithlauncher.feature.accounts.OtherLoginHelper\n"
    if anchor not in text:
        raise SystemExit("Cannot find OtherLoginHelper import in AccountUtils.kt")
    text = text.replace(anchor, anchor + "import com.movtery.zalithlauncher.feature.login.OtherLoginApi\n", 1)

start = text.find("        fun otherLogin(")
end = text.find("        @JvmStatic\n        fun isOtherLoginAccount", start)
if start < 0 or end < 0:
    raise SystemExit("Cannot safely locate AccountUtils.otherLogin()")
replacement = """        fun otherLogin(context: Context, account: MinecraftAccount, doneListener: DoneListener, errorListener: ErrorListener) {
            fun clearProgress() = ProgressLayout.clearProgress(ProgressLayout.LOGIN_ACCOUNT)

            if (account.accountType == "Moon Account" && account.otherPassword.isNullOrEmpty()) {
                Task.runTask {
                    OtherLoginApi.setBaseUrl(account.otherBaseUrl)
                    OtherLoginApi.refresh(context, account, true, object : OtherLoginApi.Listener {
                        override fun onSuccess(authResult: com.movtery.zalithlauncher.feature.login.AuthResult) {
                            account.accessToken = authResult.accessToken
                            account.clientToken = authResult.clientToken
                            try {
                                account.save()
                                account.updateOtherSkin()
                                TaskExecutors.runInUIThread {
                                    clearProgress()
                                    doneListener.onLoginDone(account)
                                }
                            } catch (error: Exception) {
                                TaskExecutors.runInUIThread {
                                    clearProgress()
                                    errorListener.onLoginError(RuntimeException(error.message))
                                }
                            }
                        }

                        override fun onFailed(error: String) {
                            TaskExecutors.runInUIThread {
                                clearProgress()
                                errorListener.onLoginError(RuntimeException(error))
                            }
                        }
                    })
                }.beforeStart(TaskExecutors.getAndroidUI()) {
                    ProgressLayout.setProgress(ProgressLayout.LOGIN_ACCOUNT, 0, R.string.account_login_start)
                }.onThrowable { error ->
                    TaskExecutors.runInUIThread {
                        clearProgress()
                        errorListener.onLoginError(RuntimeException(error.message))
                    }
                }.execute()
                return
            }

            Task.runTask {
                OtherLoginHelper(account.otherBaseUrl, account.accountType, account.otherAccount, account.otherPassword,
                    object : OtherLoginHelper.OnLoginListener {
                        override fun onLoading() {
                            ProgressLayout.setProgress(ProgressLayout.LOGIN_ACCOUNT, 0, R.string.account_login_start)
                        }

                        override fun unLoading() {}

                        override fun onSuccess(account: MinecraftAccount) {
                            account.save()
                            clearProgress()
                            doneListener.onLoginDone(account)
                        }

                        override fun onFailed(error: String) {
                            clearProgress()
                            errorListener.onLoginError(RuntimeException(error))
                            ProgressLayout.clearProgress(ProgressLayout.LOGIN_ACCOUNT)
                        }
                    }).justLogin(context, account)
            }.onThrowable { error ->
                errorListener.onLoginError(RuntimeException(error.message))
            }.execute()
        }

"""
text = text[:start] + replacement + text[end:]
account_utils.write_text(text, encoding="utf-8")

text = other_helper.read_text(encoding="utf-8")
old = "            this.otherPassword = password\n"
new = '            this.otherPassword = if (serverName == "Moon Account") "" else password\n'
if old not in text:
    if new not in text:
        raise SystemExit("Cannot find password persistence line in OtherLoginHelper.kt")
else:
    text = text.replace(old, new, 1)
other_helper.write_text(text, encoding="utf-8")

text = account_fragment.read_text(encoding="utf-8")
anchor = "    private fun refreshOtherServer() {\n"
helper = """    private fun ensureMoonYggdrasilServer() {
        runCatching {
            val config = if (mOtherServerConfigFile.exists()) {
                Tools.GLOBAL_GSON.fromJson(
                    Tools.read(mOtherServerConfigFile.absolutePath),
                    Servers::class.java
                )
            } else null
            val safeConfig = config ?: Servers().apply { server = ArrayList() }
            val entries = (safeConfig.server ?: emptyList()).toMutableList()
            val moonUrl = "https://moon-launcher.pages.dev/api/yggdrasil/"
            if (entries.none { it.baseUrl?.trimEnd('/') == moonUrl.trimEnd('/') }) {
                val moonServer = Server().apply {
                    baseUrl = moonUrl
                    serverName = "Moon Account"
                    register = "https://moon-launcher.pages.dev/account/"
                }
                entries.add(0, moonServer)
            }
            safeConfig.server = entries
            mOtherServerConfig = safeConfig
            Tools.write(
                mOtherServerConfigFile.absolutePath,
                Tools.GLOBAL_GSON.toJson(safeConfig, Servers::class.java)
            )
        }.onFailure { error ->
            Logging.e("Moon Account", "Could not register the built-in Moon Yggdrasil server.", error)
        }
    }

"""
if "private fun ensureMoonYggdrasilServer()" not in text:
    if text.count(anchor) != 1:
        raise SystemExit("Cannot locate AccountFragment.refreshOtherServer()")
    text = text.replace(anchor, helper + anchor, 1)

needle = "    private fun refreshOtherServer() {\n        Task.runTask {\n            mOtherServerList.clear()\n"
if needle in text:
    text = text.replace(
        needle,
        "    private fun refreshOtherServer() {\n        Task.runTask {\n            ensureMoonYggdrasilServer()\n            mOtherServerList.clear()\n",
        1
    )
elif "            ensureMoonYggdrasilServer()\n            mOtherServerList.clear()" not in text:
    raise SystemExit("Cannot insert Moon Yggdrasil initialization into refreshOtherServer()")
account_fragment.write_text(text, encoding="utf-8")
print("Moon Yggdrasil account provider and token-only refresh integrated.")
PY

echo "Moon Account is now a selectable in-game Yggdrasil account."
