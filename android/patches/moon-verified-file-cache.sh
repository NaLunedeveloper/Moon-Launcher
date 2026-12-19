#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/android/source/ZalithLauncher/src/main/java/net/kdt/pojavlaunch/tasks/MinecraftDownloader.java"
test -s "$FILE" || { echo "MinecraftDownloader.java is missing." >&2; exit 1; }

python3 - "$FILE" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

imports = [
    "import java.io.FileInputStream;",
    "import java.io.FileOutputStream;",
    "import java.nio.charset.StandardCharsets;",
    "import java.security.MessageDigest;",
    "import java.util.Locale;",
    "import java.util.Properties;",
]
anchor = "import java.io.File;\n"
if not all(line in text for line in imports):
    if text.count(anchor) != 1:
        raise SystemExit("Cannot safely locate MinecraftDownloader import block.")
    text = text.replace(anchor, anchor + "\n".join(line for line in imports if line not in text) + "\n", 1)

cache_class = r'''
    /**
     * Fast-path cache for files whose SHA-1 was already checked successfully.
     *
     * A cache hit requires the expected remote SHA-1, local file length and mtime
     * to match the last successful verification. Any changed/unknown file falls
     * back to the original full SHA-1 verification and download behavior.
     *
     * This cache is an optimization, not a replacement for the manifest hash:
     * files with changed metadata are always re-hashed before being reused.
     */
    private static final class MoonVerifiedFileCache {
        private static final String CACHE_NAME = ".moon_verified_files_v1.properties";
        private static Properties entries;
        private static File cacheFile;
        private static boolean dirty;

        private static synchronized void load() {
            if (entries != null) return;
            entries = new Properties();
            try {
                cacheFile = new File(ProfilePathHome.getLibrariesHome(), CACHE_NAME);
                File parent = cacheFile.getParentFile();
                if (parent != null && !parent.exists()) parent.mkdirs();
                if (cacheFile.isFile() && cacheFile.canRead()) {
                    try (FileInputStream input = new FileInputStream(cacheFile)) {
                        entries.load(input);
                    }
                }
            } catch (Exception error) {
                // A missing or corrupt performance cache must never block game launch.
                entries.clear();
                Logging.i("MoonVerifiedCache", "Ignoring unreadable verification cache: " + error.getMessage());
            }
        }

        private static boolean validSha1(String value) {
            return value != null && value.matches("(?i)[0-9a-f]{40}");
        }

        private static String key(File file) {
            try {
                byte[] digest = MessageDigest.getInstance("SHA-256")
                        .digest(file.getAbsolutePath().getBytes(StandardCharsets.UTF_8));
                StringBuilder result = new StringBuilder(digest.length * 2);
                for (byte value : digest) result.append(String.format(Locale.ROOT, "%02x", value & 0xff));
                return result.toString();
            } catch (Exception error) {
                return null;
            }
        }

        private static String value(File file, String sha1) {
            return sha1.toLowerCase(Locale.ROOT) + ":" + file.length() + ":" + file.lastModified();
        }

        static synchronized boolean isVerified(File file, String expectedSha1) {
            if (file == null || !file.isFile() || !file.canRead() ||
                    file.lastModified() <= 0 || !validSha1(expectedSha1)) return false;
            load();
            String cacheKey = key(file);
            return cacheKey != null && value(file, expectedSha1).equals(entries.getProperty(cacheKey));
        }

        static synchronized void markVerified(File file, String expectedSha1) {
            if (file == null || !file.isFile() || !file.canRead() ||
                    file.lastModified() <= 0 || !validSha1(expectedSha1)) return;
            load();
            String cacheKey = key(file);
            if (cacheKey == null) return;
            String value = value(file, expectedSha1);
            if (!value.equals(entries.getProperty(cacheKey))) {
                entries.setProperty(cacheKey, value);
                dirty = true;
            }
        }

        static synchronized void invalidate(File file) {
            if (file == null) return;
            load();
            String cacheKey = key(file);
            if (cacheKey != null && entries.remove(cacheKey) != null) dirty = true;
        }

        static synchronized void flush() {
            if (entries == null || !dirty) return;
            load();
            try {
                File parent = cacheFile.getParentFile();
                if (parent != null && !parent.exists() && !parent.mkdirs() && !parent.isDirectory()) return;
                try (FileOutputStream output = new FileOutputStream(cacheFile, false)) {
                    entries.store(output, "Moon Launcher locally verified Minecraft files");
                    output.flush();
                    dirty = false;
                }
            } catch (Exception error) {
                // The next launch will simply perform the regular SHA-1 checks.
                Logging.i("MoonVerifiedCache", "Could not save verification cache: " + error.getMessage());
            }
        }
    }

'''
anchor_class = "    private final class DownloaderTask implements Runnable, Tools.DownloaderFeedback {\n"
if "private static final class MoonVerifiedFileCache" not in text:
    if text.count(anchor_class) != 1:
        raise SystemExit("Cannot safely locate DownloaderTask class insertion point.")
    text = text.replace(anchor_class, cache_class + anchor_class, 1)

old_verify = '''        private void verifyFileSha1() throws Exception {
            if(mTargetPath.isFile() && mTargetPath.canRead() && Tools.compareSHA1(mTargetPath, mTargetSha1)) {
                finishWithoutDownloading();
            } else {
                // Rely on the download function to throw an IOE in case if the file is not
                // writable/not a file/etc...
                downloadFile();
            }
        }
'''
new_verify = '''        private void verifyFileSha1() throws Exception {
            if (MoonVerifiedFileCache.isVerified(mTargetPath, mTargetSha1)) {
                finishWithoutDownloading();
                return;
            }

            if (mTargetPath.isFile() && mTargetPath.canRead() &&
                    Tools.compareSHA1(mTargetPath, mTargetSha1)) {
                MoonVerifiedFileCache.markVerified(mTargetPath, mTargetSha1);
                finishWithoutDownloading();
            } else {
                MoonVerifiedFileCache.invalidate(mTargetPath);
                // Rely on the download function to throw an IOE in case if the file is not
                // writable/not a file/etc...
                downloadFile();
            }
        }
'''
if old_verify in text:
    text = text.replace(old_verify, new_verify, 1)
elif new_verify not in text:
    raise SystemExit("Cannot safely patch DownloaderTask SHA-1 fast path.")

old_download = '''        private void downloadFile() throws Exception {
            try {
                DownloadUtils.ensureSha1(mTargetPath, mTargetSha1, () -> {
                    DownloadMirror.downloadFileMirrored(mDownloadClass, mTargetUrl, mTargetPath,
                            getLocalBuffer(), this);
                    return null;
                });
            }catch (Exception e) {
                if(!mSkipIfFailed) throw e;
            }
            mProcessedFileCounter.incrementAndGet();
        }
'''
new_download = '''        private void downloadFile() throws Exception {
            boolean verificationCompleted = false;
            try {
                DownloadUtils.ensureSha1(mTargetPath, mTargetSha1, () -> {
                    DownloadMirror.downloadFileMirrored(mDownloadClass, mTargetUrl, mTargetPath,
                            getLocalBuffer(), this);
                    return null;
                });
                verificationCompleted = true;
            }catch (Exception e) {
                if(!mSkipIfFailed) throw e;
            }
            if (verificationCompleted && Tools.isValidString(mTargetSha1) &&
                    mTargetPath.isFile() && mTargetPath.canRead()) {
                // ensureSha1 returned only after a successful checksum/download.
                MoonVerifiedFileCache.markVerified(mTargetPath, mTargetSha1);
            }
            mProcessedFileCounter.incrementAndGet();
        }
'''
if old_download in text:
    text = text.replace(old_download, new_download, 1)
elif new_download not in text:
    raise SystemExit("Cannot safely patch download completion cache update.")

old_finally = '''        }catch (InterruptedException e) {
            // Interrupted while waiting, which means that the download was cancelled.
            // Kill all downloading threads immediately, and ignore any exceptions thrown by them
            downloaderPool.shutdownNow();
        }
'''
new_finally = '''        }catch (InterruptedException e) {
            // Interrupted while waiting, which means that the download was cancelled.
            // Kill all downloading threads immediately, and ignore any exceptions thrown by them
            downloaderPool.shutdownNow();
        } finally {
            MoonVerifiedFileCache.flush();
        }
'''
if old_finally in text:
    text = text.replace(old_finally, new_finally, 1)
elif new_finally not in text:
    raise SystemExit("Cannot safely add verification cache flush.")

path.write_text(text, encoding="utf-8")
print("Moon verified-file cache installed in MinecraftDownloader.")
PY

grep -Fq 'MoonVerifiedFileCache.isVerified' "$FILE"
grep -Fq 'MoonVerifiedFileCache.markVerified' "$FILE"
grep -Fq 'MoonVerifiedFileCache.flush()' "$FILE"
echo "Verified-file fast path checks passed."
