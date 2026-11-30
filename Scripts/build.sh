#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="AntigravityFSD"
APP_BUNDLE="$ROOT/build/${APP_NAME}.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "[1/4] Compiling Swift 6 native binary (macOS 14+ with native macOS 26 Liquid Glass)..."
swiftc \
  -O \
  -target arm64-apple-macosx14.0 \
  -parse-as-library \
  -framework AppKit \
  -framework SwiftUI \
  -framework Combine \
  -framework Foundation \
  "$ROOT/Sources/Models.swift" \
  "$ROOT/Sources/QuotaEngine.swift" \
  "$ROOT/Sources/DialViewModel.swift" \
  "$ROOT/Sources/MountainPeakGeometry.swift" \
  "$ROOT/Sources/MountainThemePalette.swift" \
  "$ROOT/Sources/MountainViews.swift" \
  "$ROOT/Sources/ExpandedHUDView.swift" \
  "$ROOT/Sources/DesktopWindowController.swift" \
  "$ROOT/Sources/AppMain.swift" \
  -o "$MACOS_DIR/$APP_NAME"

echo "[2/4] Bundling 6 Famous Peaks RGBA assets & live sync scripts..."
if [ -d "$ROOT/Resources" ]; then
  cp -f "$ROOT/Resources/"* "$RESOURCES_DIR/"
fi
cp -f "$ROOT/Scripts/agy-live-sync.py" "$RESOURCES_DIR/agy-live-sync.py"
cp -f "$ROOT/Scripts/agy-statusline-bridge.sh" "$RESOURCES_DIR/agy-statusline-bridge.sh"
chmod +x "$RESOURCES_DIR/agy-live-sync.py" "$RESOURCES_DIR/agy-statusline-bridge.sh"

echo "[3/4] Writing Info.plist..."
cat > "$APP_BUNDLE/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>AntigravityFSD</string>
  <key>CFBundleIdentifier</key>
  <string>com.antigravity.fsd.dial</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Antigravity FSD</string>
  <key>CFBundleDisplayName</key>
  <string>Antigravity FSD Dial</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

echo "[3/3] Ad-hoc signing app bundle..."
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Built: $APP_BUNDLE"
