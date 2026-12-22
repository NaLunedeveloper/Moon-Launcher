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
    anchor = "import com.movtery.zalithlauncher.feature.log.Logging\n"
    if anchor not in text:
        raise SystemExit("Cannot find import block in AccountUtils.kt")
    text = text.replace(anchor, "import com.movtery.zalithlauncher.feature.login.OtherLoginApi\n" + anchor, 1)
if "import com.movtery.zalithlauncher.task.TaskExecutors" not in text:
    anchor = "import com.movtery.zalithlauncher.task.Task\n"
    if anchor not in text:
        raise SystemExit("Cannot find Task import in AccountUtils.kt")
    text = text.replace(anchor, anchor + "import com.movtery.zalithlauncher.task.TaskExecutors\n", 1)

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
            val moonUrl = "https://moon-launcher-website-main.layero.app/api/yggdrasil/"
            if (entries.none { it.baseUrl?.trimEnd('/') == moonUrl.trimEnd('/') }) {
                val moonServer = Server().apply {
                    baseUrl = moonUrl
                    serverName = "Moon Account"
                    register = "https://moon-launcher-website-main.layero.app/account/"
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


python3 - "$JAVA/ui/activity/MoonAccountActivity.kt" "$MODULE/src/main/res/layout/settings_fragment_experimental.xml" "$JAVA/ui/fragment/settings/ExperimentalSettingsFragment.kt" <<'PY'
from pathlib import Path
import sys

activity_path, layout_path, settings_path = map(Path, sys.argv[1:4])

# Keep the account, Moon Settings and Catalog pages inside the launcher WebView.
activity = activity_path.read_text(encoding="utf-8")
if 'const val PAGE_MOON_SETTINGS = "settings"' not in activity:
    anchor = '        const val PAGE_ACCOUNT = "account"\n'
    if anchor not in activity:
        raise SystemExit("Cannot locate MoonAccountActivity page constants")
    activity = activity.replace(
        anchor,
        anchor + '        const val PAGE_MOON_SETTINGS = "settings"\n        const val PAGE_CATALOG = "catalog"\n',
        1
    )

old_title = '            text = if (requestedPage == PAGE_ADMIN) "MOON  /  ADMIN" else "MOON  /  ACCOUNT"'
new_title = '''            text = when (requestedPage) {
                PAGE_ADMIN -> "MOON  /  ADMIN"
                PAGE_MOON_SETTINGS -> "MOON  /  SETTINGS"
                PAGE_CATALOG -> "MOON  /  CATALOG"
                else -> "MOON  /  ACCOUNT"
            }'''
if old_title in activity:
    activity = activity.replace(old_title, new_title, 1)
elif new_title not in activity:
    raise SystemExit("Cannot locate Moon Account activity title")

old_page = '        } else {\n            showWeb("/account/")\n        }'
new_page = '        } else {\n            showWeb(when (requestedPage) { PAGE_MOON_SETTINGS -> "/moon-settings/"; PAGE_CATALOG -> "/catalog/"; else -> "/account/" })\n        }'
if old_page in activity:
    activity = activity.replace(old_page, new_page, 1)
elif 'showWeb(when (requestedPage)' not in activity:
    raise SystemExit("Cannot locate Moon Account activity page selection")
activity_path.write_text(activity, encoding="utf-8")

# Place both Moon pages inside Settings -> Experimental, not in the general settings list.
layout = layout_path.read_text(encoding="utf-8")
if 'android:id="@+id/moonSettingsLayout"' not in layout:
    marker = '''            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

        </androidx.appcompat.widget.LinearLayoutCompat>

        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/support_category"'''
    section = '''            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonSettingsLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">

                <TextView
                    android:id="@+id/moonSettingsTitle"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Moon Settings"
                    android:textColor="@color/black_or_white" />

                <TextView
                    android:id="@+id/moonSettingsSummary"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_below="@+id/moonSettingsTitle"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Параметры Moon Account, оформления и работы сервисов Moon." />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

            <com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout
                android:id="@+id/moonCatalogLayout"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:background="?android:attr/selectableItemBackground"
                android:padding="@dimen/_12sdp">

                <TextView
                    android:id="@+id/moonCatalogTitle"
                    android:layout_width="wrap_content"
                    android:layout_height="wrap_content"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Moon Catalog"
                    android:textColor="@color/black_or_white" />

                <TextView
                    android:id="@+id/moonCatalogSummary"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_below="@+id/moonCatalogTitle"
                    android:layout_alignParentStart="true"
                    android:layout_alignParentEnd="true"
                    android:text="Сборки, моды, ресурс-паки, шейдеры, раскладки и пресеты." />
            </com.movtery.zalithlauncher.ui.layout.AnimRelativeLayout>

        </androidx.appcompat.widget.LinearLayoutCompat>

        <androidx.appcompat.widget.LinearLayoutCompat
            android:id="@+id/support_category"'''
    if layout.count(marker) != 1:
        raise SystemExit("Cannot safely locate the Experimental settings insertion point")
    layout = layout.replace(marker, section, 1)
layout_path.write_text(layout, encoding="utf-8")

settings = settings_path.read_text(encoding="utf-8")
if "import android.content.Intent" not in settings:
    settings = settings.replace("import android.os.Bundle\n", "import android.content.Intent\nimport android.os.Bundle\n", 1)
if "import com.movtery.zalithlauncher.ui.activity.MoonAccountActivity" not in settings:
    anchor = "import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.SeekBarSettingsWrapper\n"
    if anchor not in settings:
        raise SystemExit("Cannot locate Experimental Settings imports")
    settings = settings.replace(anchor, anchor + "import com.movtery.zalithlauncher.ui.activity.MoonAccountActivity\n", 1)
if "import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.BaseSettingsWrapper" not in settings:
    anchor = "import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.SeekBarSettingsWrapper\n"
    settings = settings.replace(anchor, "import com.movtery.zalithlauncher.ui.fragment.settings.wrapper.BaseSettingsWrapper\n" + anchor, 1)

calls = '''        BaseSettingsWrapper(context, binding.moonSettingsLayout) {
            context.startActivity(
                Intent(context, MoonAccountActivity::class.java)
                    .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_MOON_SETTINGS)
            )
        }

        BaseSettingsWrapper(context, binding.moonCatalogLayout) {
            context.startActivity(
                Intent(context, MoonAccountActivity::class.java)
                    .putExtra(MoonAccountActivity.EXTRA_PAGE, MoonAccountActivity.PAGE_CATALOG)
            )
        }
'''
if "binding.moonSettingsLayout" not in settings:
    anchor = "        val context = requireContext()\n"
    if anchor not in settings:
        raise SystemExit("Cannot locate Experimental Settings initialization")
    settings = settings.replace(anchor, anchor + "\n" + calls, 1)
settings_path.write_text(settings, encoding="utf-8")
print("Moon Settings and Moon Catalog are embedded in Settings -> Experimental.")
PY

echo "Moon Account is now a selectable in-game Yggdrasil account."
