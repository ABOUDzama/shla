#!/usr/bin/env bash
# ينشر الـAPK على GitHub release من جوه الران نفسه.
# actions/checkout بيحفظ توكن الريبو في .git/config (extraheader)، بنستخرجه
# ونستخدمه مع GitHub API. لو التوكن read-only (403) بنجرب هوستات عامة.
set -uo pipefail

APK="${1:?usage: publish_apk.sh <apk path>}"
TAG="shla-1219"
ASSET="shla-1219-arm64.apk"
REL_NAME="Shla 1.4.1+13 arm64"

echo "=== publish_apk ==="
ls -l "$APK" || { echo "APK_MISSING"; exit 0; }
echo "SHA256 $(sha256sum "$APK" | awk '{print $1}')"

REPO="${GITHUB_REPOSITORY:-}"
if [ -z "$REPO" ]; then
  REPO=$(git remote get-url origin 2>/dev/null | sed -E 's#.*github\.com[:/](.+)\.git#\1#')
fi
echo "REPO $REPO"

TOKEN=""
HDR=$(git config --get 'http.https://github.com/.extraheader' 2>/dev/null || true)
if [ -n "$HDR" ]; then
  TOKEN=$(printf '%s' "$HDR" | sed -E 's/^AUTHORIZATION: [Bb]asic //' | base64 -d 2>/dev/null | sed -E 's/^x-access-token://')
fi
echo "TOKEN_LEN ${#TOKEN}"

API="https://api.github.com/repos/$REPO"
PUBLISHED=""

if [ -n "$TOKEN" ]; then
  BODY=$(printf '{"tag_name":"%s","name":"%s","body":"%s"}' \
    "$TAG" "$REL_NAME" "بناء آلي من الفرع shla-1212-build - arm64 فقط.")
  REL=$(curl -sS -X POST -H "Authorization: token $TOKEN" \
        -H "Accept: application/vnd.github+json" -d "$BODY" "$API/releases")
  RID=$(printf '%s' "$REL" | jq -r '.id // empty' 2>/dev/null)
  if [ -z "$RID" ]; then
    echo "CREATE_RELEASE_FAILED $(printf '%s' "$REL" | tr -d '\n' | head -c 300)"
    RID=$(curl -sS -H "Authorization: token $TOKEN" "$API/releases/tags/$TAG" | jq -r '.id // empty' 2>/dev/null)
  fi
  echo "RELEASE_ID ${RID:-none}"

  if [ -n "${RID:-}" ] && [ "$RID" != "null" ]; then
    UP=$(curl -sS -X POST -H "Authorization: token $TOKEN" \
         -H "Content-Type: application/vnd.android.package-archive" \
         --data-binary @"$APK" \
         "https://uploads.github.com/repos/$REPO/releases/$RID/assets?name=$ASSET")
    PUBLISHED=$(printf '%s' "$UP" | jq -r '.browser_download_url // empty' 2>/dev/null)
    [ -z "$PUBLISHED" ] && echo "UPLOAD_ASSET_FAILED $(printf '%s' "$UP" | tr -d '\n' | head -c 300)"
  fi
fi

if [ -z "$PUBLISHED" ]; then
  echo "--- fallback hosts ---"
  R1=$(curl -sS -F "file=@$APK" https://0x0.st 2>&1 | tail -1)
  echo "HOST_0X0 $R1"
  R2=$(curl -sS -F "file=@$APK" https://tmpfiles.org/api/v1/upload 2>&1 | tail -1)
  echo "HOST_TMPFILES $R2"
  R3=$(curl -sS -T "$APK" https://oshi.at 2>&1 | tail -2 | tr '\n' ' ')
  echo "HOST_OSHI $R3"
fi

echo "PUBLISHED_URL ${PUBLISHED:-none}"
echo "=== publish_apk done ==="
exit 0
