#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/android/source/ZalithLauncher"
JAVA="$MODULE/src/main/java/com/movtery/zalithlauncher"
FRAGMENT="$JAVA/ui/fragment/AccountFragment.kt"

python3 - "$FRAGMENT" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

imports = [
    "import android.content.Context",
    "import java.io.DataOutputStream",
    "import java.net.HttpURLConnection",
    "import java.net.URL",
    "import java.util.UUID",
]
anchor = "import android.annotation.SuppressLint\n"
if not all(line in text for line in imports):
    if anchor not in text:
        raise SystemExit("Cannot locate AccountFragment imports.")
    text = text.replace(anchor, anchor + "\n".join(line for line in imports if line not in text) + "\n", 1)

old_call = "                    saveSkinFromGallery(resolver, selectedUri, targetUuid)"
new_call = '''                    val selectedAccount = AccountsManager.allAccounts.firstOrNull {
                        it.uniqueUUID == targetUuid
                    } ?: error("Игровой аккаунт больше не найден.")
                    val appContext = requireContext().applicationContext
                    saveSkinFromGallery(appContext, resolver, selectedUri, selectedAccount)'''
if old_call in text:
    text = text.replace(old_call, new_call, 1)
elif "saveSkinFromGallery(appContext, resolver, selectedUri, selectedAccount)" not in text:
    raise SystemExit("Cannot locate skin gallery callback.")

start = text.find("    private fun saveSkinFromGallery(")
end = text.find("    private fun localLogin()", start)
if start < 0 or end < 0:
    raise SystemExit("Cannot safely locate saveSkinFromGallery() method.")

method = r'''    private fun saveSkinFromGallery(
        context: Context,
        resolver: android.content.ContentResolver,
        uri: Uri,
        account: MinecraftAccount
    ) {
        val bytes = resolver.openInputStream(uri)?.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            var total = 0
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                total += count
                require(total <= 128 * 1024) { "PNG-скин должен быть не больше 128 КБ." }
                output.write(buffer, 0, count)
            }
            output.toByteArray()
        } ?: error("Не удалось прочитать выбранный PNG-файл.")

        require(
            bytes.size >= 24 &&
                bytes[0] == 0x89.toByte() &&
                bytes[1] == 0x50.toByte() &&
                bytes[2] == 0x4E.toByte() &&
                bytes[3] == 0x47.toByte()
        ) { "Выбери изображение в формате PNG." }

        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        require(options.outWidth == 64 && options.outHeight == 64) {
            "Размер скина Minecraft должен быть 64 × 64 пикселя."
        }

        val validationBitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            ?: error("PNG-файл повреждён или не поддерживается.")
        validationBitmap.recycle()

        fun writeAtomically(destination: File) {
            val parent = destination.parentFile ?: error("Не удалось определить папку скинов.")
            if (!parent.exists() && !parent.mkdirs()) error("Не удалось создать папку для скинов.")
            val temporary = File(parent, destination.name + ".tmp")
            temporary.writeBytes(bytes)
            if (destination.exists() && !destination.delete()) {
                temporary.delete()
                error("Не удалось заменить предыдущий скин.")
            }
            if (!temporary.renameTo(destination)) {
                temporary.delete()
                error("Не удалось сохранить новый скин.")
            }
        }

        // Private copy feeds the large character preview in the Accounts panel.
        writeAtomically(File(context.getDir("moon_skins", Context.MODE_PRIVATE), account.uniqueUUID + ".png"))

        // The launcher's skin cache is also used by its in-game account/skin loader.
        writeAtomically(File(PathManager.DIR_USER_SKIN, account.uniqueUUID + ".png"))

        if (account.accountType != "Moon Account") {
            TaskExecutors.runInUIThread {
                Toast.makeText(
                    context,
                    "Скин сохранён локально. Для синхронизации с одиночным миром и серверами используй Moon Account.",
                    Toast.LENGTH_LONG
                ).show()
            }
            return
        }

        uploadSkinToMoon(account, bytes)
        TaskExecutors.runInUIThread {
            if (isAdded) {
                mAccountViewWrapper.refreshAccountInfo()
                mAccountAdapter.notifyDataSetChanged()
                Toast.makeText(
                    context,
                    "Скин загружен в Moon Account. Он доступен в одиночном мире и на серверах Moon Yggdrasil.",
                    Toast.LENGTH_LONG
                ).show()
            }
        }
    }

    private fun uploadSkinToMoon(account: MinecraftAccount, bytes: ByteArray) {
        val base = account.otherBaseUrl?.trimEnd('/')
            ?: error("Не найден адрес Moon Yggdrasil. Повтори вход в Moon Account.")

        val baseUrl = URL(base)
        require(
            baseUrl.protocol == "https" &&
                baseUrl.host.equals("moon-launcher.pages.dev", ignoreCase = true) &&
                baseUrl.path.trimEnd('/') == "/api/yggdrasil"
        ) { "Неизвестный адрес сервера авторизации Moon Account." }

        val accessToken = account.accessToken.orEmpty()
        require(accessToken.isNotBlank() && accessToken != "0") {
            "Токен Moon Account отсутствует. Обнови вход в аккаунт и попробуй снова."
        }

        val profileId = account.profileId.orEmpty().replace("-", "").lowercase()
        require(profileId.matches(Regex("^[a-f0-9]{32}$"))) { "Некорректный UUID профиля Moon Account." }

        val boundary = "----MoonSkin" + UUID.randomUUID().toString().replace("-", "")
        val prefix = (
            "--$boundary\r\n" +
                "Content-Disposition: form-data; name=\"model\"\r\n\r\n" +
                "\r\n" +
                "--$boundary\r\n" +
                "Content-Disposition: form-data; name=\"file\"; filename=\"skin.png\"\r\n" +
                "Content-Type: image/png\r\n\r\n"
            ).toByteArray(Charsets.UTF_8)
        val suffix = "\r\n--$boundary--\r\n".toByteArray(Charsets.UTF_8)

        val connection = (URL("$base/api/user/profile/$profileId/skin").openConnection() as HttpURLConnection).apply {
            requestMethod = "PUT"
            connectTimeout = 12_000
            readTimeout = 18_000
            doOutput = true
            useCaches = false
            setRequestProperty("Authorization", "Bearer $accessToken")
            setRequestProperty("Accept", "application/json")
            setRequestProperty("Content-Type", "multipart/form-data; boundary=$boundary")
            setFixedLengthStreamingMode(prefix.size + bytes.size + suffix.size)
        }

        try {
            DataOutputStream(connection.outputStream).use { output ->
                output.write(prefix)
                output.write(bytes)
                output.write(suffix)
                output.flush()
            }

            val status = connection.responseCode
            if (status !in 200..299) {
                val detail = (connection.errorStream ?: connection.inputStream)
                    ?.bufferedReader()
                    ?.use { it.readText().take(500) }
                    .orEmpty()
                val reason = when (status) {
                    401, 403 -> "Токен Moon Account устарел. Обнови вход в аккаунт."
                    404 -> "Сервер скинов Moon ещё не обновлён. Повтори попытку после обновления сайта."
                    else -> "Moon Yggdrasil вернул HTTP $status. $detail"
                }
                throw IllegalStateException(reason)
            }
        } finally {
            connection.disconnect()
        }
    }

'''
text = text[:start] + method + text[end:]
path.write_text(text, encoding="utf-8")
print("Moon Account skin uploads now use the authenticated Yggdrasil profile endpoint; local cache remains available.")
PY

echo "Moon Account player skin upload enabled for local worlds and Moon Yggdrasil servers."
