#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FLAVOR="universal"
FEEDBACK_ENDPOINT="${GMT_FEEDBACK_ENDPOINT:-https://goldenmountaintoken.vercel.app/api/feedback}"
UPDATE_ENDPOINT="${GMT_UPDATE_ENDPOINT:-https://goldenmountaintoken.vercel.app/api/update}"
RELEASE_REPO="${GMT_RELEASE_REPO:-jacolee17/GoldenMountainToken}"

while [ $# -gt 0 ]; do
  case "$1" in
    --flavor)
      FLAVOR="${2:-universal}"
      shift 2
      ;;
    --flavor=*)
      FLAVOR="${1#*=}"
      shift
      ;;
    --feedback-endpoint)
      FEEDBACK_ENDPOINT="${2:-}"
      shift 2
      ;;
    --feedback-endpoint=*)
      FEEDBACK_ENDPOINT="${1#*=}"
      shift
      ;;
    --update-endpoint)
      UPDATE_ENDPOINT="${2:-}"
      shift 2
      ;;
    --update-endpoint=*)
      UPDATE_ENDPOINT="${1#*=}"
      shift
      ;;
    *)
      shift
      ;;
  esac
done

APP_NAME="AntigravityFSD"
APP_BUNDLE="$ROOT/build/${APP_NAME}.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"

case "$FLAVOR" in
  universal)   DISPLAY_NAME="Golden Mountain · Multi-Agent" ;;
  antigravity) DISPLAY_NAME="Golden Mountain · Antigravity" ;;
  claude)      DISPLAY_NAME="Golden Mountain · Claude Code" ;;
  codex)       DISPLAY_NAME="Golden Mountain · Codex" ;;
  grok)        DISPLAY_NAME="Golden Mountain · Grok" ;;
  workbuddy)   DISPLAY_NAME="Golden Mountain · WorkBuddy" ;;
  muse)        DISPLAY_NAME="Golden Mountain · Muse" ;;
  doubao)      DISPLAY_NAME="Golden Mountain · 豆包工作" ;;
  *)           DISPLAY_NAME="Golden Mountain (${FLAVOR})" ;;
esac

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "[1/4] Compiling Swift 6 native binary (macOS 14-27+, flavor=${FLAVOR})..."
swiftc \
  -O \
  -target arm64-apple-macosx14.0 \
  -parse-as-library \
  -framework AppKit \
  -framework SwiftUI \
  -framework Combine \
  -framework Foundation \
  -framework ImageIO \
  -framework AVFoundation \
  -framework CoreMedia \
  "$ROOT/Sources/Localization.swift" \
  "$ROOT/Sources/Models.swift" \
  "$ROOT/Sources/QuotaEngine.swift" \
  "$ROOT/Sources/UpdateManager.swift" \
  "$ROOT/Sources/DialViewModel.swift" \
  "$ROOT/Sources/MountainPeakGeometry.swift" \
  "$ROOT/Sources/MountainThemePalette.swift" \
  "$ROOT/Sources/MountainViews.swift" \
  "$ROOT/Sources/ExpandedHUDView.swift" \
  "$ROOT/Sources/UpdateView.swift" \
  "$ROOT/Sources/FeedbackView.swift" \
  "$ROOT/Sources/DesktopWindowController.swift" \
  "$ROOT/Sources/AppMain.swift" \
  -o "$MACOS_DIR/$APP_NAME"

echo "[2/4] Bundling 11 Famous Peaks RGBA assets & Multi-Agent Hub scripts..."
if [ -d "$ROOT/Resources" ]; then
  cp -f "$ROOT/Resources/"* "$RESOURCES_DIR/"
fi
for script in agent-hub-sync.py agent-statusline-bridge.py connect-agents.py agy-live-sync.py agy-statusline-bridge.sh; do
  if [ -f "$ROOT/Scripts/$script" ]; then
    cp -f "$ROOT/Scripts/$script" "$RESOURCES_DIR/$script"
    chmod +x "$RESOURCES_DIR/$script"
  fi
done

echo "[3/4] Writing Info.plist (GMTAEditionFlavor=${FLAVOR})..."
cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>en</string>
    <string>zh-Hans</string>
    <string>zh-Hant</string>
  </array>
  <key>CFBundleExecutable</key>
  <string>AntigravityFSD</string>
  <key>CFBundleIdentifier</key>
  <string>com.antigravity.fsd.dial</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Golden Mountain</string>
  <key>CFBundleDisplayName</key>
  <string>${DISPLAY_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.1.0</string>
  <key>CFBundleVersion</key>
  <string>6</string>
  <key>GMTAEditionFlavor</key>
  <string>${FLAVOR}</string>
  <key>GMTFeedbackEndpoint</key>
  <string>${FEEDBACK_ENDPOINT}</string>
  <key>GMTUpdateEndpoint</key>
  <string>${UPDATE_ENDPOINT}</string>
  <key>GMTReleaseRepo</key>
  <string>${RELEASE_REPO}</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

echo "[4/4] Ad-hoc signing app bundle..."
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Built: $APP_BUNDLE (flavor=${FLAVOR})"
