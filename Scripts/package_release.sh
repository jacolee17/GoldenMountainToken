#!/usr/bin/env bash
# Package GoldenMountainToken (日照金山) Desktop Widget for Universal or Platform-Specific Marketplace distribution.
# Usage:
#   ./Scripts/package_release.sh                         # Default universal multi-agent edition
#   ./Scripts/package_release.sh --flavor claude         # Claude Code edition
#   ./Scripts/package_release.sh --flavor codex          # Codex edition
#   ./Scripts/package_release.sh --flavor workbuddy      # WorkBuddy / CodeBuddy edition
#   ./Scripts/package_release.sh --flavor muse           # Meta Muse / Muse Code edition
#   ./Scripts/package_release.sh --flavor doubao         # ByteDance Doubao Work (豆包工作) edition
#   ./Scripts/package_release.sh --flavor antigravity    # Antigravity edition
#   ./Scripts/package_release.sh --flavor grok           # Grok edition
#   ./Scripts/package_release.sh --feedback-endpoint https://<worker>.workers.dev
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FLAVOR="universal"
FEEDBACK_ENDPOINT="${GMT_FEEDBACK_ENDPOINT:-https://goldenmountaintoken.vercel.app/api/feedback}"
UPDATE_ENDPOINT="${GMT_UPDATE_ENDPOINT:-https://goldenmountaintoken.vercel.app/api/update}"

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

DIST_DIR="$ROOT/dist"
if [ "$FLAVOR" = "universal" ]; then
  PKG_NAME="AntigravityAlpenglow-macOS"
else
  PKG_NAME="GoldenMountain-${FLAVOR}-macOS"
fi
STAGE="$DIST_DIR/$PKG_NAME"
ZIP_PATH="$DIST_DIR/${PKG_NAME}.zip"

echo "=== [1/5] Building portable AntigravityFSD.app (flavor=${FLAVOR}) ==="
BUILD_ARGS=(--flavor "$FLAVOR")
if [ -n "$FEEDBACK_ENDPOINT" ]; then
  BUILD_ARGS+=(--feedback-endpoint "$FEEDBACK_ENDPOINT")
fi
if [ -n "$UPDATE_ENDPOINT" ]; then
  BUILD_ARGS+=(--update-endpoint "$UPDATE_ENDPOINT")
fi
"$ROOT/Scripts/build.sh" "${BUILD_ARGS[@]}"

echo "=== [2/5] Preparing staging directory: $STAGE ==="
rm -rf "$STAGE" "$ZIP_PATH"
mkdir -p "$STAGE/source_backup/Scripts"

cp -R "$ROOT/build/AntigravityFSD.app" "$STAGE/AntigravityFSD.app"
cp -R "$ROOT/Sources" "$STAGE/source_backup/Sources"
cp -f "$ROOT/Scripts/build.sh" \
      "$ROOT/Scripts/agent-hub-sync.py" \
      "$ROOT/Scripts/agent-statusline-bridge.py" \
      "$ROOT/Scripts/connect-agents.py" \
      "$ROOT/Scripts/agy-live-sync.py" \
      "$ROOT/Scripts/agy-statusline-bridge.sh" \
      "$STAGE/source_backup/Scripts/"
chmod +x "$STAGE/source_backup/Scripts/"*

echo "=== [3/5] Exporting sanitized starter_config.json ==="
python3 - "$HOME/.config/agy-fsd-dial/config.json" "$STAGE/starter_config.json" "$FLAVOR" <<'PY'
import json, os, sys

src, dst, flavor = sys.argv[1], sys.argv[2], sys.argv[3]
default_group = "gemini" if flavor in ("universal", "antigravity") else flavor
if os.path.exists(src):
    with open(src, "r", encoding="utf-8") as f:
        cfg = json.load(f)
else:
    cfg = {
        "sourceMode": "live_file",
        "filterMode": "fsd_cybernetic",
        "selectedGroupId": default_group,
        "pollIntervalSeconds": 10,
        "staleThresholdSeconds": 604800,
        "showMenuBarIcon": True,
    }

cfg["sourceMode"] = "live_file"
cfg["snapshotFilePath"] = "__HOME__/.config/agy-fsd-dial/quota_snapshot.json"
with open(dst, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
PY

echo "=== [4/5] Generating install.sh, Install.command, uninstall.sh & README.md ==="

cat > "$STAGE/install.sh" <<INSTALL_HEADER
#!/usr/bin/env bash
set -euo pipefail
FLAVOR="${FLAVOR}"
INSTALL_HEADER

cat >> "$STAGE/install.sh" <<'INSTALL_EOF'
PKG_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_SRC="$PKG_DIR/AntigravityFSD.app"
APP_DST="/Applications/AntigravityFSD.app"
CFG_DIR="$HOME/.config/agy-fsd-dial"
PROVIDERS_DIR="$CFG_DIR/providers"
LOG_DIR="$CFG_DIR/logs"
LAUNCH_DIR="$HOME/Library/LaunchAgents"
UID_NUM="$(id -u)"

SYS_LOCALE="$(defaults read -g AppleLanguages 2>/dev/null | head -n 2 | tr -d ' ",()\n' || true)"
if [ -z "$SYS_LOCALE" ]; then
  SYS_LOCALE="${LC_ALL:-${LANG:-en_US}}"
fi
LANG_CODE="en"
case "$SYS_LOCALE" in
  zh-Hant*|zh_Hant*|zh-TW*|zh_TW*|zh-HK*|zh_HK*|zh-MO*|zh_MO*|ZH-HANT*|ZH_TW*|ZH_HK*) LANG_CODE="zh-Hant" ;;
  zh*|ZH*) LANG_CODE="zh-Hans" ;;
esac

msg() {
  case "$LANG_CODE" in
    zh-Hans) echo "$1" ;;
    zh-Hant) echo "$2" ;;
    *)       echo "$3" ;;
  esac
}

msg "🏔  开始安装 日照金山 桌面算力小部件 (flavor=${FLAVOR})..." \
    "🏔  開始安裝 日照金山 桌面算力小工具 (flavor=${FLAVOR})..." \
    "🏔  Installing Golden Mountain Desktop Widget (flavor=${FLAVOR})..."

# 1. Stop any running instance & unload old LaunchAgents cleanly before replacing binary
APP_PLIST="$LAUNCH_DIR/com.antigravity.alpenglow.app.plist"
SYNC_PLIST="$LAUNCH_DIR/com.antigravity.alpenglow.sync.plist"
launchctl bootout "gui/${UID_NUM}" "$APP_PLIST" 2>/dev/null || true
launchctl bootout "gui/${UID_NUM}" "$SYNC_PLIST" 2>/dev/null || true
pkill -x AntigravityFSD 2>/dev/null || true
for _ in 1 2 3 4 5; do
  pgrep -x AntigravityFSD >/dev/null 2>&1 || break
  sleep 0.2
done

# 2. Install .app into /Applications (fallback to ~/Applications if /Applications is not writable)
if [ -w "/Applications" ]; then
  rm -rf "$APP_DST"
  cp -R "$APP_SRC" "$APP_DST"
else
  mkdir -p "$HOME/Applications"
  APP_DST="$HOME/Applications/AntigravityFSD.app"
  rm -rf "$APP_DST"
  cp -R "$APP_SRC" "$APP_DST"
fi

# Strip macOS AirDrop/download quarantine flag & ad-hoc sign cleanly
xattr -dr com.apple.quarantine "$APP_DST" 2>/dev/null || true
codesign --force --deep --sign - "$APP_DST" >/dev/null 2>&1 || true
msg "✅ [1/5] 已安装应用: $APP_DST" \
    "✅ [1/5] 已安裝應用程式: $APP_DST" \
    "✅ [1/5] Installed app: $APP_DST"

# 3. Deploy multi-agent hub & statusLine bridge scripts
mkdir -p "$CFG_DIR" "$PROVIDERS_DIR" "$LOG_DIR" "$LAUNCH_DIR"
for script in agent-hub-sync.py agent-statusline-bridge.py connect-agents.py agy-live-sync.py agy-statusline-bridge.sh; do
  if [ -f "$APP_DST/Contents/Resources/$script" ]; then
    cp -f "$APP_DST/Contents/Resources/$script" "$CFG_DIR/$script"
    chmod +x "$CFG_DIR/$script"
  fi
done
msg "✅ [2/5] 已部署多 Agent 合流桥接脚本: $CFG_DIR" \
    "✅ [2/5] 已部署多 Agent 合流橋接腳本: $CFG_DIR" \
    "✅ [2/5] Deployed multi-agent sync & bridge scripts: $CFG_DIR"

# 4. Seed starter_config.json only if user has no config.json yet (rebind $HOME automatically)
if [ ! -f "$CFG_DIR/config.json" ] && [ -f "$PKG_DIR/starter_config.json" ]; then
  python3 - "$PKG_DIR/starter_config.json" "$CFG_DIR/config.json" "$HOME" <<'PY'
import json, sys

src, dst, home = sys.argv[1], sys.argv[2], sys.argv[3]
with open(src, "r", encoding="utf-8") as f:
    cfg = json.load(f)
cfg["snapshotFilePath"] = f"{home}/.config/agy-fsd-dial/quota_snapshot.json"
with open(dst, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
PY
  msg "✅ [3/5] 已导入预设山峰布局与配置: $CFG_DIR/config.json" \
      "✅ [3/5] 已匯入預設山峰版面與設定: $CFG_DIR/config.json" \
      "✅ [3/5] Imported starter layout & config: $CFG_DIR/config.json"
else
  msg "ℹ️  [3/5] 保留本机已有配置: $CFG_DIR/config.json" \
      "ℹ️  [3/5] 保留本機既有設定: $CFG_DIR/config.json" \
      "ℹ️  [3/5] Preserved existing config: $CFG_DIR/config.json"
fi

# 5. Auto-detect installed agents & safely attach non-intrusive statusLine hooks
msg "🔌 [4/5] 正在自动检测并接入本机已安装的 Agent (flavor=${FLAVOR})..." \
    "🔌 [4/5] 正在自動偵測並接入本機已安裝的 Agent (flavor=${FLAVOR})..." \
    "🔌 [4/5] Scanning and connecting installed agents (flavor=${FLAVOR})..."
/usr/bin/python3 "$CFG_DIR/connect-agents.py" --apply --flavor "$FLAVOR" || true

# 6. Install & load LaunchAgents (login auto-start + 90s 0-token background multi-agent sync)
cat > "$APP_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.antigravity.alpenglow.app</string>
  <key>ProgramArguments</key>
  <array>
    <string>${APP_DST}/Contents/MacOS/AntigravityFSD</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
</dict>
</plist>
PLIST

cat > "$SYNC_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.antigravity.alpenglow.sync</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/python3</string>
    <string>${CFG_DIR}/agent-hub-sync.py</string>
    <string>--flavor</string>
    <string>${FLAVOR}</string>
  </array>
  <key>StartInterval</key>
  <integer>90</integer>
  <key>RunAtLoad</key>
  <true/>
  <key>StandardOutPath</key>
  <string>${LOG_DIR}/sync.stdout.log</string>
  <key>StandardErrorPath</key>
  <string>${LOG_DIR}/sync.stderr.log</string>
</dict>
</plist>
PLIST

launchctl bootstrap "gui/${UID_NUM}" "$SYNC_PLIST" 2>/dev/null || launchctl load -w "$SYNC_PLIST" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "$APP_PLIST" 2>/dev/null || launchctl load -w "$APP_PLIST" 2>/dev/null || true
msg "✅ [5/5] 已配置开机自启 + 90 秒后台静默多源同步" \
    "✅ [5/5] 已設定開機自動啟動 + 90 秒背景靜默多源同步" \
    "✅ [5/5] Configured login auto-start + 90s background multi-source sync"

# 7. Only open manually if LaunchAgent did not already start a single instance
sleep 0.4
if ! pgrep -x AntigravityFSD >/dev/null 2>&1; then
  open "$APP_DST"
fi
echo ""
msg "🎉 安装完成！「日照金山」桌面小部件已启动到你的桌面。" \
    "🎉 安裝完成！「日照金山」桌面小工具已啟動至您的桌面。" \
    "🎉 Installation complete! Golden Mountain widget is now running on your desktop."
INSTALL_EOF

chmod +x "$STAGE/install.sh"

cat > "$STAGE/Install.command" <<'CMD_EOF'
#!/usr/bin/env bash
cd "$(dirname "$0")"
./install.sh
echo ""
SYS_LOCALE="$(defaults read -g AppleLanguages 2>/dev/null | head -n 2 | tr -d ' ",()\n' || true)"
case "${SYS_LOCALE:-${LANG:-en_US}}" in
  zh-Hant*|zh_Hant*|zh-TW*|zh_TW*|zh-HK*|zh_HK*|zh-MO*|zh_MO*|ZH-HANT*|ZH_TW*|ZH_HK*)
    read -n 1 -s -r -p "按任意鍵關閉此視窗..." ;;
  zh*|ZH*)
    read -n 1 -s -r -p "按任意键关闭此窗口..." ;;
  *)
    read -n 1 -s -r -p "Press any key to close this window..." ;;
esac
echo ""
CMD_EOF
chmod +x "$STAGE/Install.command"

cat > "$STAGE/uninstall.sh" <<'UNINSTALL_EOF'
#!/usr/bin/env bash
set -euo pipefail

UID_NUM="$(id -u)"
LAUNCH_DIR="$HOME/Library/LaunchAgents"
SYS_LOCALE="$(defaults read -g AppleLanguages 2>/dev/null | head -n 2 | tr -d ' ",()\n' || true)"
LANG_CODE="en"
case "${SYS_LOCALE:-${LANG:-en_US}}" in
  zh-Hant*|zh_Hant*|zh-TW*|zh_TW*|zh-HK*|zh_HK*|zh-MO*|zh_MO*|ZH-HANT*|ZH_TW*|ZH_HK*) LANG_CODE="zh-Hant" ;;
  zh*|ZH*) LANG_CODE="zh-Hans" ;;
esac

case "$LANG_CODE" in
  zh-Hans) echo "🧹 正在卸载 日照金山 桌面算力小部件..." ;;
  zh-Hant) echo "🧹 正在解除安裝 日照金山 桌面算力小工具..." ;;
  *)       echo "🧹 Uninstalling Golden Mountain Desktop Widget..." ;;
esac
pkill -x AntigravityFSD 2>/dev/null || true

for plist in com.antigravity.alpenglow.app.plist com.antigravity.alpenglow.sync.plist; do
  if [ -f "$LAUNCH_DIR/$plist" ]; then
    launchctl bootout "gui/${UID_NUM}" "$LAUNCH_DIR/$plist" 2>/dev/null || launchctl unload "$LAUNCH_DIR/$plist" 2>/dev/null || true
    rm -f "$LAUNCH_DIR/$plist"
  fi
done

rm -rf "/Applications/AntigravityFSD.app" "$HOME/Applications/AntigravityFSD.app"
case "$LANG_CODE" in
  zh-Hans) echo "✅ 已移除应用与开机自启任务。（个人配置保留在 ~/.config/agy-fsd-dial，如需彻底清空可手动删除该目录）" ;;
  zh-Hant) echo "✅ 已移除應用程式與開機自動啟動任務。（個人設定保留於 ~/.config/agy-fsd-dial，如需徹底清空請手動刪除該目錄）" ;;
  *)       echo "✅ Removed app and LaunchAgents. (Personal config preserved in ~/.config/agy-fsd-dial; delete it manually to reset.)" ;;
esac
UNINSTALL_EOF
chmod +x "$STAGE/uninstall.sh"

cat > "$STAGE/README.md" <<README_EOF
# Golden Mountain · 日照金山 (${FLAVOR})

Supports **Apple Silicon (M1/M2/M3/M4)** on macOS 14–27+ with built-in **简体中文 / 繁體中文 / English** localization (auto-detects system language, switchable anytime in the HUD or menu bar).
Supports **Antigravity / Claude Code / Codex / Grok / WorkBuddy (CodeBuddy Code) / Muse / 豆包工作 (Doubao Work)** multi-agent quotas side-by-side — each desktop peak binds independently to an agent pool.

## Quick Install / 一键安装 / 一鍵安裝
Double-click **\`Install.command\`** (or run in Terminal / 双击或终端执行 / 雙擊或終端機執行):
\`\`\`bash
./install.sh
\`\`\`

The installer automatically detects installed agents (CodexBar / Magpie / Claude Code / Codex / WorkBuddy / Muse / Doubao / Antigravity CLI), attaches non-intrusive statusLine hooks, and launches the desktop widget.

---

支持 **Apple Silicon (M1/M2/M3/M4)** 的 macOS 14–27+，内置 **简体中文 / 繁體中文 / English** 多语言适配（默认跟随系统语言，可在展开面板底部或顶部菜单栏随时切换）。
支援 **Apple Silicon (M1/M2/M3/M4)** 的 macOS 14–27+，內建 **簡體中文 / 繁體中文 / English** 多語言適配（預設跟隨系統語言，可在展開面板底部或頂部選單列隨時切換）。
README_EOF

echo "=== [5/5] Creating macOS zip archive: $ZIP_PATH ==="
ditto -c -k --sequesterRsrc --keepParent "$STAGE" "$ZIP_PATH"

echo ""
echo "📦 Package Ready! (flavor=${FLAVOR})"
echo "📝 Feedback -> GitHub Issue Relay: ${FEEDBACK_ENDPOINT}"
ls -lh "$ZIP_PATH"
du -sh "$STAGE"
