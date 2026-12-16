#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE="$ROOT/android/source"
MODULE="$SOURCE/CryogenicLauncher"
BUILD_FILE="$MODULE/build.gradle.kts"

if [[ ! -f "$SOURCE/gradlew" || ! -f "$BUILD_FILE" ]]; then
  echo "Android source is not imported yet. Run Actions → Import Android Launcher Source." >&2
  exit 1
fi

python3 - "$BUILD_FILE" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
old = 'val cryogenicApplicationId = "com.russoviller.cryogenic"'
new = 'val cryogenicApplicationId = "com.nalune.moonlauncher"'
if new in text:
    pass
elif old in text:
    text = text.replace(old, new, 1)
else:
    raise SystemExit("Could not safely locate the upstream applicationId declaration.")
path.write_text(text, encoding="utf-8")
PY

cat > "$MODULE/gradle.properties" <<'EOF'
launcher_name=MoonLauncher
launcher_app_name=Moon Launcher
launcher_short_name=MOON
url_home=https://moon-launcher.pages.dev
launcher_version_code=1000
launcher_version_name=1.0.0-dev
default_store_password=debug-placeholder
default_key_password=debug-placeholder
EOF

if [[ -n "${OAUTH_CLIENT_ID:-}" ]]; then
  printf 'oauth_client_id=%s\n' "$OAUTH_CLIENT_ID" >> "$MODULE/gradle.properties"
fi

grep -Fq 'val cryogenicApplicationId = "com.nalune.moonlauncher"' "$BUILD_FILE"
grep -Fq 'launcher_app_name=Moon Launcher' "$MODULE/gradle.properties"
echo "Moon Launcher build identity prepared."
