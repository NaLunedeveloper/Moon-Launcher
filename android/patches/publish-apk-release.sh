#!/usr/bin/env bash
set -Eeuo pipefail

: "${GH_TOKEN:?GitHub Actions token is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}"
: "${GITHUB_SHA:?GITHUB_SHA is not set}"

PROPERTIES="android/source/ZalithLauncher/gradle.properties"
VERSION_NAME="$(sed -n 's/^launcher_version_name=//p' "$PROPERTIES")"
VERSION_CODE="$(sed -n 's/^launcher_version_code=//p' "$PROPERTIES")"
[[ -n "$VERSION_NAME" && -n "$VERSION_CODE" ]]
[[ "$VERSION_NAME" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9.-]+)?$ ]]

TAG="v${VERSION_NAME}"
TITLE="Moon Launcher ${VERSION_NAME} — Android APK"
COMMIT_TITLE="$(git log -1 --pretty=%s)"
NOTES="Moon Launcher ${VERSION_NAME} (build ${VERSION_CODE}). ${COMMIT_TITLE}. Android APK for ARM64 devices. Every APK is attached to this GitHub Release and appears automatically in the official Moon Launcher website release archive."
API="https://api.github.com/repos/${GITHUB_REPOSITORY}"

mkdir -p release-assets
find android/source/ZalithLauncher/build/outputs/apk/debug -maxdepth 1 -type f -name '*.apk' -exec cp -t release-assets/ {} +
mapfile -t APK_FILES < <(find release-assets -maxdepth 1 -type f -name '*.apk' -print | sort)
(( ${#APK_FILES[@]} > 0 ))

PRERELEASE=false
if [[ "$VERSION_NAME" =~ (alpha|beta|rc) ]]; then PRERELEASE=true; fi

AUTH_HEADER="Authorization: Bearer $GH_TOKEN"
ACCEPT_HEADER="Accept: application/vnd.github+json"
API_VERSION_HEADER="X-GitHub-Api-Version: 2022-11-28"

# Create the release if it does not exist; otherwise refresh its metadata.
if RELEASE_JSON="$(curl -fsS --retry 3 -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" -H "$API_VERSION_HEADER" "$API/releases/tags/$TAG")"; then
  RELEASE_ID="$(jq -r '.id' <<< "$RELEASE_JSON")"
  PATCH_BODY="$(jq -n --arg name "$TITLE" --arg body "$NOTES" --argjson prerelease "$PRERELEASE" '{name:$name,body:$body,prerelease:$prerelease}')"
  curl -fsS --retry 3 -X PATCH -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" -H "$API_VERSION_HEADER" -H 'Content-Type: application/json' --data "$PATCH_BODY" "$API/releases/$RELEASE_ID" >/dev/null
  RELEASE_JSON="$(curl -fsS --retry 3 -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" -H "$API_VERSION_HEADER" "$API/releases/$RELEASE_ID")"
else
  CREATE_BODY="$(jq -n --arg tag "$TAG" --arg target "$GITHUB_SHA" --arg name "$TITLE" --arg body "$NOTES" --argjson prerelease "$PRERELEASE" '{tag_name:$tag,target_commitish:$target,name:$name,body:$body,draft:false,prerelease:$prerelease}')"
  RELEASE_JSON="$(curl -fsS --retry 3 -X POST -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" -H "$API_VERSION_HEADER" -H 'Content-Type: application/json' --data "$CREATE_BODY" "$API/releases")"
  RELEASE_ID="$(jq -r '.id' <<< "$RELEASE_JSON")"
fi

UPLOAD_URL="$(jq -r '.upload_url' <<< "$RELEASE_JSON" | sed 's/{.*$//')"
test -n "$UPLOAD_URL"

# Replace same-named assets on a workflow rerun, then attach every APK.
for APK in "${APK_FILES[@]}"; do
  ASSET_NAME="$(basename "$APK")"
  ASSET_ID="$(jq -r --arg name "$ASSET_NAME" '.assets[]? | select(.name == $name) | .id' <<< "$RELEASE_JSON" | head -n 1)"
  if [[ -n "$ASSET_ID" ]]; then
    curl -fsS --retry 3 -X DELETE -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" -H "$API_VERSION_HEADER" "$API/releases/$RELEASE_ID/assets/$ASSET_ID" >/dev/null
  fi
  ENCODED_NAME="$(jq -rn --arg name "$ASSET_NAME" '$name | @uri')"
  curl -fsS --retry 3 --retry-all-errors --max-time 600 -X POST \
    -H "$AUTH_HEADER" -H "$ACCEPT_HEADER" -H "$API_VERSION_HEADER" \
    -H 'Content-Type: application/octet-stream' \
    --data-binary "@$APK" "$UPLOAD_URL?name=$ENCODED_NAME" >/dev/null
  echo "Published APK asset: $ASSET_NAME"
done

echo "Published $TAG with ${#APK_FILES[@]} APK asset(s)."
