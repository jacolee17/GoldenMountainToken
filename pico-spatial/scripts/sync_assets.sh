#!/usr/bin/env bash
set -euo pipefail

# Syncs the 110 aligned 768x768 RGBA mountain PNGs + peaks_meta.json from ../Resources
# into app/src/main/assets/ (gitignored inside pico-spatial/.gitignore).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SRC_DIR="$(cd "$PROJECT_DIR/../Resources" && pwd)"
DEST_ASSETS="$PROJECT_DIR/app/src/main/assets"
DEST_PEAKS="$DEST_ASSETS/peaks"

mkdir -p "$DEST_PEAKS"

if [[ ! -f "$SRC_DIR/peaks_meta.json" ]]; then
  echo "ERROR: Missing $SRC_DIR/peaks_meta.json" >&2
  exit 1
fi

cp -f "$SRC_DIR/peaks_meta.json" "$DEST_ASSETS/peaks_meta.json"

count=0
for png in "$SRC_DIR"/*.png; do
  [[ -e "$png" ]] || continue
  base="$(basename "$png")"
  # Prefer hardlink when on same filesystem to avoid duplicating 65MB on disk; fall back to copy.
  if ln -f "$png" "$DEST_PEAKS/$base" 2>/dev/null; then
    :
  else
    cp -f "$png" "$DEST_PEAKS/$base"
  fi
  count=$((count + 1))
done

echo "Synced $count PNG assets and peaks_meta.json into $DEST_ASSETS"
