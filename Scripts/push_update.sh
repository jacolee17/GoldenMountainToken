#!/usr/bin/env bash
# Push an update notification & release payload to Golden Mountain / GoldenToken users.
#
# Examples:
#   # 1. Push a new release manifest (users receive the center Liquid Glass "更新" button automatically):
#   ./Scripts/push_update.sh \
#     --version 1.2.0 --build 10 \
#     --notes-zh "新增三层纵深液态玻璃山体、优化月相质感与一键自动更新" \
#     --notes-en "Added 3-tier sculpted Liquid Glass depth lines and one-click updater"
#
#   # 2. Build package, upload to GitHub Releases, and auto-fill download URL + SHA256 into manifest:
#   ./Scripts/push_update.sh --version 1.2.0 --build 10 --package --publish-github \
#     --notes-zh "全新版本发布"
#
#   # 3. Preview the Liquid Glass "更新" button immediately on your local Mac desktop (zero git changes):
#   ./Scripts/push_update.sh --local-preview --version 1.9.9 --notes-zh "本地测试推送更新效果"
#
#   # 4. Clear local preview override:
#   ./Scripts/push_update.sh --clear-preview
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFEST_PATH="$ROOT/public/update-manifest.json"

# Detect OSS vs Pro repo automatically
if [ -f "$ROOT/Sources/LicenseManager.swift" ]; then
  EDITION="pro"
  DEFAULT_REPO="jacolee17/goldentoken-releases"
  CFG_DIR="$HOME/.config/goldentoken"
  DEFAULT_TITLE_PREFIX="算力群峰 Pro"
  DEFAULT_TITLE_EN_PREFIX="GoldenToken Pro"
else
  EDITION="oss"
  DEFAULT_REPO="jacolee17/GoldenMountainToken"
  CFG_DIR="$HOME/.config/agy-fsd-dial"
  DEFAULT_TITLE_PREFIX="日照金山"
  DEFAULT_TITLE_EN_PREFIX="Golden Mountain"
fi

VERSION=""
BUILD_NUM=""
NOTES_ZH=""
NOTES_ZH_HANT=""
NOTES_EN=""
TITLE_ZH=""
TITLE_EN=""
DOWNLOAD_URL=""
DMG_URL=""
RELEASE_URL=""
SHA256=""
PUSH_ID=""
MANDATORY=0
FORCE_MANIFEST=0
SHOW_BADGE=1
DISABLE_PUSH=0
DO_PACKAGE=0
DO_PUBLISH_GH=0
DO_BUMP_BUILD=0
LOCAL_PREVIEW=0
CLEAR_PREVIEW=0
REPO="$DEFAULT_REPO"

while [ $# -gt 0 ]; do
  case "$1" in
    --edition)        EDITION="${2:-$EDITION}"; shift 2 ;;
    --repo)           REPO="${2:-$REPO}"; shift 2 ;;
    --version)        VERSION="${2:-}"; shift 2 ;;
    --build)          BUILD_NUM="${2:-}"; shift 2 ;;
    --title-zh)       TITLE_ZH="${2:-}"; shift 2 ;;
    --title-en)       TITLE_EN="${2:-}"; shift 2 ;;
    --notes-zh)       NOTES_ZH="${2:-}"; shift 2 ;;
    --notes-zh-hant)  NOTES_ZH_HANT="${2:-}"; shift 2 ;;
    --notes-en)       NOTES_EN="${2:-}"; shift 2 ;;
    --download-url)   DOWNLOAD_URL="${2:-}"; shift 2 ;;
    --dmg-url)        DMG_URL="${2:-}"; shift 2 ;;
    --release-url)    RELEASE_URL="${2:-}"; shift 2 ;;
    --sha256)         SHA256="${2:-}"; shift 2 ;;
    --push-id)        PUSH_ID="${2:-}"; shift 2 ;;
    --mandatory)      MANDATORY=1; shift ;;
    --force-manifest) FORCE_MANIFEST=1; shift ;;
    --hide-badge)     SHOW_BADGE=0; shift ;;
    --disable)        DISABLE_PUSH=1; shift ;;
    --bump-build)     DO_BUMP_BUILD=1; shift ;;
    --package)        DO_PACKAGE=1; shift ;;
    --publish-github) DO_PUBLISH_GH=1; shift ;;
    --local-preview)  LOCAL_PREVIEW=1; shift ;;
    --clear-preview)  CLEAR_PREVIEW=1; shift ;;
    -h|--help)
      sed -n '2,22p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 1
      ;;
  esac
done

PREVIEW_FILE="$CFG_DIR/update_preview.json"

if [ "$CLEAR_PREVIEW" = "1" ]; then
  rm -f "$PREVIEW_FILE"
  echo "✅ Cleared local update preview: $PREVIEW_FILE"
  exit 0
fi

if [ "$DISABLE_PUSH" = "1" ]; then
  python3 - "$MANIFEST_PATH" "$EDITION" <<'PY'
import json, sys
path, edition = sys.argv[1], sys.argv[2]
with open(path, "r", encoding="utf-8") as f:
    doc = json.load(f)
doc.setdefault("channels", {}).setdefault(edition, {})["enabled"] = False
with open(path, "w", encoding="utf-8") as f:
    json.dump(doc, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY
  echo "⏸  Disabled update push for channel=${EDITION} in $MANIFEST_PATH"
  exit 0
fi

if [ -z "$VERSION" ]; then
  if [ "$LOCAL_PREVIEW" = "1" ]; then
    VERSION="1.9.9"
  else
    echo "Error: --version <X.Y.Z> is required (e.g. --version 1.2.0)" >&2
    exit 1
  fi
fi

VERSION="${VERSION#v}"
VERSION="${VERSION#V}"
PUBLISHED_AT="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
[ -z "$PUSH_ID" ] && PUSH_ID="v${VERSION}-$(date -u +"%Y%m%d%H%M")"
[ -z "$TITLE_ZH" ] && TITLE_ZH="${DEFAULT_TITLE_PREFIX} v${VERSION}"
[ -z "$TITLE_EN" ] && TITLE_EN="${DEFAULT_TITLE_EN_PREFIX} v${VERSION}"
[ -z "$NOTES_ZH" ] && NOTES_ZH="全新版本 v${VERSION} 已发布，带来体验优化与问题修复。"
[ -z "$NOTES_ZH_HANT" ] && NOTES_ZH_HANT="$NOTES_ZH"
[ -z "$NOTES_EN" ] && NOTES_EN="Version v${VERSION} is now available with polish and improvements."
[ -z "$RELEASE_URL" ] && RELEASE_URL="https://github.com/${REPO}/releases/tag/v${VERSION}"

if [ "$LOCAL_PREVIEW" = "1" ]; then
  mkdir -p "$CFG_DIR"
  python3 - "$PREVIEW_FILE" "$VERSION" "${BUILD_NUM:-999}" "$PUBLISHED_AT" \
    "$TITLE_ZH" "$TITLE_EN" "$NOTES_ZH" "$NOTES_ZH_HANT" "$NOTES_EN" \
    "$DOWNLOAD_URL" "$DMG_URL" "$RELEASE_URL" "$SHA256" "$MANDATORY" "$SHOW_BADGE" "$PUSH_ID" <<'PY'
import json, sys
(dst, ver, bnum, pub, t_zh, t_en, n_zh, n_zh_hant, n_en, dl, dmg, rel, sha, mand, badge, pid) = sys.argv[1:]
payload = {
    "ok": True,
    "enabled": True,
    "latestVersion": ver,
    "latestBuild": int(bnum) if bnum.isdigit() else 999,
    "publishedAt": pub,
    "title": t_zh,
    "titleZhHant": t_zh,
    "titleEn": t_en,
    "notesZh": n_zh,
    "notesZhHant": n_zh_hant,
    "notesEn": n_en,
    "downloadUrl": dl,
    "dmgUrl": dmg,
    "releaseUrl": rel,
    "sha256": sha,
    "mandatory": mand == "1",
    "showWidgetBadge": badge == "1",
    "pushId": pid,
    "source": "local_preview",
}
with open(dst, "w", encoding="utf-8") as f:
    json.dump(payload, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY
  echo "✨ Local update preview written to: $PREVIEW_FILE"
  echo "   Click '检查更新' in the Menu Bar or Studio HUD (or relaunch the app) to see the center Liquid Glass 「更新」 button immediately!"
  echo "   Clear anytime with: ./Scripts/push_update.sh --clear-preview"
  exit 0
fi

if [ "$DO_BUMP_BUILD" = "1" ]; then
  python3 - "$ROOT/Scripts/build.sh" "$VERSION" "${BUILD_NUM:-}" "$EDITION" <<'PY'
import re, sys
path, ver, bnum, edition = sys.argv[1:]
with open(path, "r", encoding="utf-8") as f:
    text = f.read()
if edition == "pro":
    text = re.sub(r'APP_VERSION="\$\{GT_VERSION:-[^"]+\}"', f'APP_VERSION="${{GT_VERSION:-{ver}}}"', text, count=1)
    if bnum.isdigit():
        text = re.sub(r'BUILD_NUMBER="\$\{GT_BUILD_NUMBER:-[^"]+\}"', f'BUILD_NUMBER="${{GT_BUILD_NUMBER:-{bnum}}}"', text, count=1)
else:
    text = re.sub(r'(<key>CFBundleShortVersionString</key>\s*<string>)[^<]+(</string>)', rf'\g<1>{ver}\g<2>', text, count=1)
    if bnum.isdigit():
        text = re.sub(r'(<key>CFBundleVersion</key>\s*<string>)[^<]+(</string>)', rf'\g<1>{bnum}\g<2>', text, count=1)
with open(path, "w", encoding="utf-8") as f:
    f.write(text)
PY
  echo "✅ Bumped version defaults in Scripts/build.sh -> v${VERSION}"
fi

ZIP_FILE=""
DMG_FILE=""
if [ "$DO_PACKAGE" = "1" ]; then
  if [ "$EDITION" = "pro" ]; then
    "$ROOT/Scripts/package_release.sh" --version "$VERSION" ${BUILD_NUM:+--build-number "$BUILD_NUM"} --dmg
    ZIP_FILE="$(ls "$ROOT"/dist/GoldenToken-"${VERSION}"-macOS-*.zip 2>/dev/null | head -n 1 || true)"
    DMG_FILE="$(ls "$ROOT"/dist/GoldenToken-"${VERSION}"-macOS-*.dmg 2>/dev/null | head -n 1 || true)"
  else
    "$ROOT/Scripts/package_release.sh"
    ZIP_FILE="$ROOT/dist/AntigravityAlpenglow-macOS.zip"
  fi
  if [ -n "$ZIP_FILE" ] && [ -f "$ZIP_FILE" ] && [ -z "$SHA256" ]; then
    SHA256="$(shasum -a 256 "$ZIP_FILE" | awk '{print $1}')"
    echo "✅ Computed ZIP SHA-256: $SHA256"
  fi
fi

if [ "$DO_PUBLISH_GH" = "1" ]; then
  TAG="v${VERSION}"
  ASSETS=()
  [ -n "$ZIP_FILE" ] && [ -f "$ZIP_FILE" ] && ASSETS+=("$ZIP_FILE")
  [ -n "$DMG_FILE" ] && [ -f "$DMG_FILE" ] && ASSETS+=("$DMG_FILE")
  if [ -n "$ZIP_FILE" ] && [ -f "${ZIP_FILE}.sha256" ]; then ASSETS+=("${ZIP_FILE}.sha256"); fi
  if [ -n "$DMG_FILE" ] && [ -f "${DMG_FILE}.sha256" ]; then ASSETS+=("${DMG_FILE}.sha256"); fi

  NOTES_BODY="$(printf "## %s\n\n%s\n\n---\n\n%s\n" "$TITLE_ZH" "$NOTES_ZH" "$NOTES_EN")"
  if [ -n "$SHA256" ]; then
    NOTES_BODY="$(printf "%s\n### SHA-256\n\`%s\`\n" "$NOTES_BODY" "$SHA256")"
  fi

  if gh release view "$TAG" -R "$REPO" >/dev/null 2>&1; then
    [ "${#ASSETS[@]}" -gt 0 ] && gh release upload "$TAG" "${ASSETS[@]}" --clobber -R "$REPO"
    printf '%s' "$NOTES_BODY" | gh release edit "$TAG" --title "$TITLE_ZH" --notes-file - -R "$REPO"
  else
    printf '%s' "$NOTES_BODY" | gh release create "$TAG" "${ASSETS[@]}" --title "$TITLE_ZH" --notes-file - -R "$REPO"
  fi

  if [ -n "$ZIP_FILE" ] && [ -f "$ZIP_FILE" ] && [ -z "$DOWNLOAD_URL" ]; then
    DOWNLOAD_URL="https://github.com/${REPO}/releases/download/${TAG}/$(basename "$ZIP_FILE")"
  fi
  if [ -n "$DMG_FILE" ] && [ -f "$DMG_FILE" ] && [ -z "$DMG_URL" ]; then
    DMG_URL="https://github.com/${REPO}/releases/download/${TAG}/$(basename "$DMG_FILE")"
  fi
  echo "✅ Published GitHub Release ${TAG} on ${REPO}"
fi

python3 - "$MANIFEST_PATH" "$EDITION" "$VERSION" "${BUILD_NUM:-}" "$PUBLISHED_AT" \
  "$TITLE_ZH" "$TITLE_EN" "$NOTES_ZH" "$NOTES_ZH_HANT" "$NOTES_EN" \
  "$DOWNLOAD_URL" "$DMG_URL" "$RELEASE_URL" "$SHA256" "$MANDATORY" "$FORCE_MANIFEST" "$SHOW_BADGE" "$PUSH_ID" <<'PY'
import json, os, sys
(path, edition, ver, bnum, pub, t_zh, t_en, n_zh, n_zh_hant, n_en,
 dl, dmg, rel, sha, mand, force_m, badge, pid) = sys.argv[1:]

if os.path.exists(path):
    with open(path, "r", encoding="utf-8") as f:
        doc = json.load(f)
else:
    doc = {"schemaVersion": 1, "channels": {}}

channels = doc.setdefault("channels", {})
prev = channels.get(edition, {})
prev_build = int(prev.get("latestBuild") or 0)
next_build = int(bnum) if bnum.isdigit() else max(prev_build + 1, 1)

channels[edition] = {
    "enabled": True,
    "forceManifest": force_m == "1",
    "latestVersion": ver,
    "latestBuild": next_build,
    "publishedAt": pub,
    "title": t_zh,
    "titleZhHant": t_zh,
    "titleEn": t_en,
    "notesZh": n_zh,
    "notesZhHant": n_zh_hant,
    "notesEn": n_en,
    "downloadUrl": dl,
    "dmgUrl": dmg,
    "releaseUrl": rel,
    "sha256": sha,
    "mandatory": mand == "1",
    "showWidgetBadge": badge == "1",
    "pushId": pid,
}

with open(path, "w", encoding="utf-8") as f:
    json.dump(doc, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(f"✅ Updated {path} [{edition}] -> v{ver} (build {next_build}, pushId={pid})")
PY

echo ""
echo "Next step to push to all users:"
echo "  1. Commit & push public/update-manifest.json to main (Vercel auto-deploys /api/update within ~30s)"
echo "  2. Or hot-push immediately by setting Vercel env var UPDATE_MANIFEST_JSON"
