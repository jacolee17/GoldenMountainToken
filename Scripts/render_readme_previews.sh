#!/usr/bin/env bash
set -euo pipefail

# Build the native macOS app and render 100% authentic SwiftUI + AppKit README galleries
# composited over distinct native macOS version wallpapers discovered on your Mac
# into ./docs/previews/ (gallery_8_art_styles.png, gallery_optics_showcase.png, gallery_11_famous_peaks.png).
#
# Usage:
#   ./Scripts/render_readme_previews.sh
#   ./Scripts/render_readme_previews.sh ./docs/previews
#   ./Scripts/render_readme_previews.sh --list-wallpapers
#   ./Scripts/render_readme_previews.sh --wallpapers "/System/Library/Desktop Pictures/Sequoia.heic,/System/Library/Desktop Pictures/Sonoma.heic,/System/Library/Desktop Pictures/Ventura Graphic.heic"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_ROOT/docs/previews"
LIST_ONLY=0
LANG_VAL="zh"
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --list-wallpapers)
      LIST_ONLY=1
      shift
      ;;
    --lang)
      LANG_VAL="${2:-zh}"
      shift 2
      ;;
    --wallpapers|--wallpaper)
      EXTRA_ARGS+=("$1" "${2:-}")
      shift 2
      ;;
    --*)
      EXTRA_ARGS+=("$1")
      shift
      ;;
    *)
      OUT_DIR="$1"
      shift
      ;;
  esac
done

"$REPO_ROOT/Scripts/build.sh"

APP_BIN=""
if [[ -x "$REPO_ROOT/build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD" ]]; then
  APP_BIN="$REPO_ROOT/build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD"
elif [[ -x "$REPO_ROOT/build/GoldenToken.app/Contents/MacOS/GoldenToken" ]]; then
  APP_BIN="$REPO_ROOT/build/GoldenToken.app/Contents/MacOS/GoldenToken"
else
  echo "ERROR: Built macOS app binary not found under $REPO_ROOT/build/" >&2
  exit 1
fi

if [[ "$LIST_ONLY" -eq 1 ]]; then
  "$APP_BIN" --list-wallpapers
  exit 0
fi

echo "==> Rendering authentic macOS SwiftUI README galleries over native macOS wallpapers into $OUT_DIR ..."
if [[ ${#EXTRA_ARGS[@]} -gt 0 ]]; then
  "$APP_BIN" --lang "$LANG_VAL" "${EXTRA_ARGS[@]}" --render-readme-previews "$OUT_DIR"
else
  "$APP_BIN" --lang "$LANG_VAL" --render-readme-previews "$OUT_DIR"
fi
echo "==> Done! Inspect $OUT_DIR/gallery_*.png and commit/push when ready."
