#!/usr/bin/env bash
set -euo pipefail

# Build the native macOS app and render 100% authentic SwiftUI + AppKit README galleries
# directly into ./docs/previews/ (gallery_8_art_styles.png, gallery_optics_showcase.png, gallery_11_famous_peaks.png).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="${1:-$REPO_ROOT/docs/previews}"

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

echo "==> Rendering authentic macOS SwiftUI README galleries into $OUT_DIR ..."
"$APP_BIN" --lang zh --render-readme-previews "$OUT_DIR"
echo "==> Done! Inspect $OUT_DIR/gallery_*.png and commit/push when ready."
