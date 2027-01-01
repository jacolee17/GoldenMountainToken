#!/usr/bin/env bash
set -euo pipefail

# Build the native macOS app and render all 8 art styles from 100% -> 75% -> 50% -> 25% -> 0%
# over Apple's macOS 27 Golden Gate wallpaper using real SwiftUI + NSGlassEffectView:
#   100% 国王峰 (King's Peak) -> 75% 央迈勇 (Yangmaiyong) -> 50% 格聂神山 (Genyen)
#   -> 25% 贡嘎雪山 (Gongga) -> 0% 马特洪峰 (Matterhorn)
#
# Usage:
#   ./Scripts/render_style_progression.sh
#   ./Scripts/render_style_progression.sh ./artifacts/golden_gate_100_to_0
#   ./Scripts/render_style_progression.sh --list-wallpapers
#   ./Scripts/render_style_progression.sh --wallpaper "/path/to/GoldenGateSunset.mov"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_ROOT/artifacts/golden_gate_100_to_0"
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

echo "==> Rendering 8 art styles (100% -> 0%) over macOS 27 Golden Gate wallpaper into $OUT_DIR ..."
if [[ ${#EXTRA_ARGS[@]} -gt 0 ]]; then
  "$APP_BIN" --lang "$LANG_VAL" "${EXTRA_ARGS[@]}" --render-style-progression "$OUT_DIR"
else
  "$APP_BIN" --lang "$LANG_VAL" --render-style-progression "$OUT_DIR"
fi
echo "==> Done! Inspect $OUT_DIR/golden_gate_100_to_0_*.png"
