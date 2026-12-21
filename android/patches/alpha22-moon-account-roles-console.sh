#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
SESSION="$MODULE/src/main/java/com/movtery/zalithlauncher/account/MoonAccountSession.kt"
ACTIVITY="$MODULE/src/main/java/com/movtery/zalithlauncher/ui/activity/MoonAccountActivity.kt"
PROPERTIES="$MODULE/gradle.properties"

for file in "$SESSION" "$ACTIVITY" "$PROPERTIES"; do
  test -s "$file" || { echo "Required Moon Account source missing: $file" >&2; exit 1; }
done

python3 - "$SESSION" "$ACTIVITY" "$PROPERTIES" <<'PY'
from pathlib import Path
import sys

session_path, activity_path, properties_path = map(Path, sys.argv[1:4])
session = session_path.read_text(encoding="utf-8")
activity = activity_path.read_text(encoding="utf-8")
properties = properties_path.read_text(encoding="utf-8")

def replace_once(source, old, new, label):
    count = source.count(old)
    if count == 0:
        if new in source:
            return source
        raise SystemExit(f"Could not locate {label}.")
    if count != 1:
        raise SystemExit(f"Expected one {label}; found {count}.")
    return source.replace(old, new, 1)

remote_method = '''    fun executeAdminCommand(
        context: Context,
        command: String,
        callback: (String?, String?) -> Unit
    ) {
        val accountToken = token(context)
        if (accountToken.isNullOrBlank()) {
            main.post { callback(null, "Сначала войди в Moon Account.") }
            return
        }
        val payload = JSONObject().put("command", command.take(800))
        val request = Request.Builder()
            .url(BASE_URL + "/api/admin/console")
            .header("Authorization", "Bearer " + accountToken)
            .header("Accept", "application/json")
            .post(payload.toString().toRequestBody("application/json; charset=utf-8".toMediaType()))
            .build()

        client.newCall(request).enqueue(object : Callback {
            override fun onFailure(call: Call, error: IOException) {
                main.post { callback(null, error.message ?: "Нет связи с сервером Moon Account.") }
            }

            override fun onResponse(call: Call, response: Response) {
                val result = response.use {
                    val body = it.body?.string().orEmpty()
                    val json = runCatching { JSONObject(body) }.getOrElse { JSONObject() }
                    if (!it.isSuccessful || !json.optBoolean("ok")) {
                        Pair(null, json.optString("message").ifBlank {
                            json.optString("error").ifBlank { "Команда отклонена сервером (HTTP " + it.code + ")." }
                        })
                    } else {
                        val lines = json.optJSONArray("output")
                        val output = if (lines == null) "" else buildString {
                            for (index in 0 until lines.length()) {
                                if (isNotEmpty()) append("\\n")
                                append(lines.optString(index))
                            }
                        }
                        Pair(output.ifBlank { "Команда выполнена." }, null)
                    }
                }
                main.post { callback(result.first, result.second) }
            }
        })
    }

'''
session = replace_once(
    session,
    '    fun linkMinecraftProfile(\n',
    remote_method + '    fun linkMinecraftProfile(\n',
    "Moon Account server console method"
)

new_execute = '''    private fun executeRemoteCommand(command: String) {
        appendOutput("Передаём команду серверу Moon Account…")
        MoonAccountSession.executeAdminCommand(this, command) { output, error ->
            if (isFinishing || isDestroyed) return@executeAdminCommand
            appendOutput(output ?: ("Ошибка: " + (error ?: "Команда не выполнена.")))
        }
    }

    private fun executeCommand() {
        val command = commandInput.text.toString().trim()
        commandInput.setText("")
        if (command.isEmpty()) return
        if (!adminMode) {
            appendOutput("Нет прав администратора.")
            return
        }
        appendOutput("moon@admin:~$ " + command)
        val normalized = if (command.startsWith("/")) command else "/" + command
        when (normalized.substringBefore(" ").lowercase()) {
            // These commands are executed by the Moon Account API, never simulated locally.
            "/help", "/whoami", "/status", "/users", "/user", "/sessions",
            "/role", "/ban", "/unban", "/reset-login", "/revoke-sessions",
            "/announce", "/clear-announcement", "/audit", "/catalog-queue" ->
                executeRemoteCommand(normalized)

            "/refresh" -> MoonAccountSession.refreshAdminAccess(this) { allowed ->
                appendOutput(if (allowed) "Сервер подтвердил доступ к консоли." else "Сервер не подтвердил права. Консоль закрыта.")
                if (!allowed) {
                    adminMode = false
                    tabs.visibility = View.GONE
                    consoleView.visibility = View.GONE
                    showWeb("/account/")
                }
            }

            "/version" -> appendOutput("Moon Launcher " + BuildConfig.VERSION_NAME + " · " + BuildConfig.APPLICATION_ID)
            "/device" -> appendOutput(
                "Android " + Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")\\nABI: " + Build.SUPPORTED_ABIS.joinToString()
            )
            "/panel" -> openPanelTab(null)
            "/news" -> openPanelTab("newsForm")
            "/catalog" -> openPanelTab("catalogForm")
            "/release" -> openPanelTab("releaseForm")
            "/versions" -> openPanelTab("versionsForm")
            "/moderation", "/catalog-queue-ui" -> openPanelTab("catalogQueuePanel")
            "/account" -> showWeb("/account/")
            "/clear" -> consoleText.text = ""
            "/logout" -> {
                MoonAccountSession.logout(this)
                adminMode = false
                tabs.visibility = View.GONE
                consoleView.visibility = View.GONE
                appendOutput("Сеанс завершён.")
                showWeb("/account/")
            }
            else -> executeRemoteCommand(normalized)
        }
    }

'''
start = activity.find('    private fun executeCommand() {')
end = activity.find('    private fun appendOutput(message: String)', start)
if start < 0 or end < 0:
    raise SystemExit("Could not locate Android console command dispatcher.")
activity = activity[:start] + new_execute + activity[end:]

activity = replace_once(
    activity,
    '        appendOutput("Moon Admin Console готова. Введи /help для списка команд.")',
    '''        MoonAccountSession.fetchProfile(this) { user ->
            val role = user?.optString("role_label").orEmpty().ifBlank { "сотрудник Moon" }
            appendOutput("Moon Admin Console готова.\\nАккаунт: " +
                user?.optString("username").orEmpty() + "\\nРоль: " + role +
                "\\nВведи /help для списка команд сервера.")
        }''',
    "console welcome role"
)

activity = activity.replace(
    'text = "Права администратора подтверждены сервером.\\n"',
    'text = "Права Moon Account подтверждены сервером.\\nКоманды выполняются через защищённый API.\\n"'
)

session_path.write_text(session, encoding="utf-8")
activity_path.write_text(activity, encoding="utf-8")

def set_property(source, key, value):
    import re
    pattern = rf"^{re.escape(key)}=.*$"
    updated, count = re.subn(pattern, f"{key}={value}", source, flags=re.MULTILINE)
    if count != 1:
        raise SystemExit(f"Expected one Gradle property {key}; found {count}.")
    return updated

properties = set_property(properties, "launcher_version_code", "1073")
properties = set_property(properties, "launcher_version_name", "0.6.1")
properties_path.write_text(properties, encoding="utf-8")
print("Moon Account console commands now execute on the server.")
print("Role-aware /help, /whoami, /role, /users, /ban, /audit and moderation queue are wired.")
print("Version set to 0.6.1 (build 1073).")
PY

echo "Moon Account role and console patch applied."
