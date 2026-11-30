#!/usr/bin/env bash
# Package Antigravity 日照金山 (Alpenglow) Desktop Widget for effortless migration to another MacBook.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT/dist"
PKG_NAME="AntigravityAlpenglow-macOS"
STAGE="$DIST_DIR/$PKG_NAME"
ZIP_PATH="$DIST_DIR/${PKG_NAME}.zip"

echo "=== [1/5] Building portable AntigravityFSD.app ==="
"$ROOT/Scripts/build.sh"

echo "=== [2/5] Preparing staging directory: $STAGE ==="
rm -rf "$STAGE" "$ZIP_PATH"
mkdir -p "$STAGE/source_backup/Scripts"

cp -R "$ROOT/build/AntigravityFSD.app" "$STAGE/AntigravityFSD.app"
cp -R "$ROOT/Sources" "$STAGE/source_backup/Sources"
cp -f "$ROOT/Scripts/build.sh" "$ROOT/Scripts/agy-live-sync.py" "$ROOT/Scripts/agy-statusline-bridge.sh" "$STAGE/source_backup/Scripts/"
chmod +x "$STAGE/source_backup/Scripts/"*

echo "=== [3/5] Exporting sanitized starter_config.json ==="
python3 - "$HOME/.config/agy-fsd-dial/config.json" "$STAGE/starter_config.json" <<'PY'
import json, os, sys

src, dst = sys.argv[1], sys.argv[2]
if os.path.exists(src):
    with open(src, "r", encoding="utf-8") as f:
        cfg = json.load(f)
else:
    cfg = {
        "sourceMode": "live_file",
        "filterMode": "fsd_cybernetic",
        "selectedGroupId": "gemini",
        "pollIntervalSeconds": 10,
        "staleThresholdSeconds": 21600,
        "showMenuBarIcon": True,
    }

cfg["sourceMode"] = "live_file"
cfg["snapshotFilePath"] = "__HOME__/.config/agy-fsd-dial/quota_snapshot.json"
with open(dst, "w", encoding="utf-8") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
PY

echo "=== [4/5] Generating install.sh, Install.command, uninstall.sh & README.md ==="

cat > "$STAGE/install.sh" <<'INSTALL_EOF'
#!/usr/bin/env bash
set -euo pipefail

PKG_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_SRC="$PKG_DIR/AntigravityFSD.app"
APP_DST="/Applications/AntigravityFSD.app"
CFG_DIR="$HOME/.config/agy-fsd-dial"
LOG_DIR="$CFG_DIR/logs"
AGY_SETTINGS_DIR="$HOME/.gemini/antigravity-cli"
AGY_SETTINGS="$AGY_SETTINGS_DIR/settings.json"
LAUNCH_DIR="$HOME/Library/LaunchAgents"
UID_NUM="$(id -u)"

echo "🏔  开始安装 Antigravity 日照金山算力桌面小部件..."

# 1. Stop any running instance
pkill -x AntigravityFSD 2>/dev/null || true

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
echo "✅ [1/5] 已安装应用: $APP_DST"

# 3. Install official agy statusLine bridge & 0-token sync helper
mkdir -p "$CFG_DIR" "$LOG_DIR" "$AGY_SETTINGS_DIR" "$LAUNCH_DIR"
cp -f "$APP_DST/Contents/Resources/agy-statusline-bridge.sh" "$CFG_DIR/agy-statusline-bridge.sh"
cp -f "$APP_DST/Contents/Resources/agy-live-sync.py" "$CFG_DIR/agy-live-sync.py"
chmod +x "$CFG_DIR/agy-statusline-bridge.sh" "$CFG_DIR/agy-live-sync.py"
echo "✅ [2/5] 已部署实时同步桥接脚本: $CFG_DIR"

# 4. Safely merge statusLine hook into ~/.gemini/antigravity-cli/settings.json
python3 - "$AGY_SETTINGS" <<'PY'
import json, os, sys

path = sys.argv[1]
data = {}
if os.path.exists(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, dict):
                data = loaded
    except Exception:
        data = {}

data["statusLine"] = {
    "type": "command",
    "command": "~/.config/agy-fsd-dial/agy-statusline-bridge.sh",
    "enabled": True,
    "stack_with_default": True,
}
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
os.replace(tmp, path)
PY
echo "✅ [3/5] 已写入 Antigravity CLI statusLine 配置: $AGY_SETTINGS"

# 5. Seed starter_config.json only if user has no config.json yet (rebind $HOME automatically)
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
  echo "✅ [4/5] 已导入预设山峰布局与配置: $CFG_DIR/config.json"
else
  echo "ℹ️  [4/5] 保留本机已有配置: $CFG_DIR/config.json"
fi

# 6. Install & load LaunchAgents (login auto-start + 90s 0-token background sync)
APP_PLIST="$LAUNCH_DIR/com.antigravity.alpenglow.app.plist"
SYNC_PLIST="$LAUNCH_DIR/com.antigravity.alpenglow.sync.plist"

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
    <string>${CFG_DIR}/agy-live-sync.py</string>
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

launchctl bootout "gui/${UID_NUM}" "$APP_PLIST" 2>/dev/null || true
launchctl bootout "gui/${UID_NUM}" "$SYNC_PLIST" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "$SYNC_PLIST" 2>/dev/null || launchctl load -w "$SYNC_PLIST" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "$APP_PLIST" 2>/dev/null || launchctl load -w "$APP_PLIST" 2>/dev/null || true
echo "✅ [5/5] 已配置开机自启 + 90 秒后台静默实时同步"

# 7. Check agy CLI & run an immediate live sync if available
AGY_FOUND=""
for cand in "$HOME/.local/bin/agy" "$(command -v agy 2>/dev/null || true)" "/opt/homebrew/bin/agy" "/usr/local/bin/agy" "/Applications/Antigravity.app/Contents/Resources/app/bin/agy"; do
  if [ -n "$cand" ] && [ -x "$cand" ]; then
    AGY_FOUND="$cand"
    break
  fi
done

if [ -n "$AGY_FOUND" ]; then
  echo "🔄 检测到官方 agy CLI ($AGY_FOUND)，正在拉取首帧实时额度（~3秒）..."
  if /usr/bin/python3 "$CFG_DIR/agy-live-sync.py"; then
    echo "🌄 实时额度同步成功！"
  else
    echo "⚠️  同步未立即返回配额，请确认本机 Antigravity 已登录账号（登录后 90 秒内会自动点亮）。"
  fi
else
  echo ""
  echo "⚠️  未检测到官方 agy CLI（不影响小部件启动，但 LIVE 实时数据需要安装 agy CLI）："
  echo "   请在新 Mac 的 Antigravity 中安装 agy CLI（或在终端执行官方安装命令）并登录账号。"
  echo "   装好 agy CLI 后无需重装小部件，后台 LaunchAgent 会在 90 秒内自动拉取实时额度！"
fi

# 8. Launch widget immediately
open "$APP_DST"
echo ""
echo "🎉 安装完成！「日照金山」桌面小部件已启动到你的桌面。"
INSTALL_EOF

chmod +x "$STAGE/install.sh"

cat > "$STAGE/Install.command" <<'CMD_EOF'
#!/usr/bin/env bash
cd "$(dirname "$0")"
./install.sh
echo ""
read -n 1 -s -r -p "按任意键关闭此窗口..."
echo ""
CMD_EOF
chmod +x "$STAGE/Install.command"

cat > "$STAGE/uninstall.sh" <<'UNINSTALL_EOF'
#!/usr/bin/env bash
set -euo pipefail

UID_NUM="$(id -u)"
LAUNCH_DIR="$HOME/Library/LaunchAgents"

echo "🧹 正在卸载 Antigravity 日照金山算力桌面小部件..."
pkill -x AntigravityFSD 2>/dev/null || true

for plist in com.antigravity.alpenglow.app.plist com.antigravity.alpenglow.sync.plist; do
  if [ -f "$LAUNCH_DIR/$plist" ]; then
    launchctl bootout "gui/${UID_NUM}" "$LAUNCH_DIR/$plist" 2>/dev/null || launchctl unload "$LAUNCH_DIR/$plist" 2>/dev/null || true
    rm -f "$LAUNCH_DIR/$plist"
  fi
done

rm -rf "/Applications/AntigravityFSD.app" "$HOME/Applications/AntigravityFSD.app"
echo "✅ 已移除应用与开机自启任务。（个人配置保留在 ~/.config/agy-fsd-dial，如需彻底清空可手动删除该目录）"
UNINSTALL_EOF
chmod +x "$STAGE/uninstall.sh"

cat > "$STAGE/README.md" <<'README_EOF'
# Antigravity 日照金山 · 桌面算力小部件迁移包

支持 **Apple Silicon (M1/M2/M3/M4)** 的 macOS 14+（在 **macOS 26 / 27** 上自动启用原生硬件 `NSGlassEffectView` 液态玻璃，macOS 14–15 自动优雅降级为磨砂玻璃）。

包含 6 座名峰完整素材（梅里 / 富士 / 珠峰 / 马特洪峰 / 贡嘎 / 波拥措央迈勇）、5 套精选风格（雕塑玻璃 / 写实实景 / 东方山水 / 纯液态玻璃 / 藏式唐卡）、多山峰桌面同屏、点击 `5h / 1w` 直切以及 0-Token 全自动实时额度同步。

---

## 新 MacBook 三步迁移

1. **拷贝解压**：把 `AntigravityAlpenglow-macOS.zip` 通过隔空投送（AirDrop）/ iCloud / U 盘传到新 MacBook 并双击解压。
2. **一键安装**：
   - 双击文件夹里的 **`Install.command`**，或在终端运行：
     ```bash
     cd ~/Downloads/AntigravityAlpenglow-macOS
     ./install.sh
     ```
   - 脚本会自动完成：
     - 安装 `AntigravityFSD.app` 到 `/Applications/` 并自动清除 macOS 隔离属性（避免“已损坏”弹窗）
     - 写入 `~/.gemini/antigravity-cli/settings.json` 官方 `statusLine` 桥接（安全合并，不覆盖原有配置）
     - 自动导入你当前的桌面山峰预设布局（并重绑到新 Mac 的 `$HOME`）
     - 注册开机自启 + 每 90 秒 0-Token 静默同步 LaunchAgent 并立即启动桌面小部件
3. **确认 `agy` CLI 已登录**：
   - 如果新 Mac 已经装好并登录了 Antigravity 与 `agy` CLI，安装完 **3 秒内即显示实时余量**。
   - 如果新 Mac 还没装 `agy` CLI，先在 Antigravity 里开启/安装 CLI 并登录，之后无需重装小部件，90 秒内会自动点亮 `LIVE`。

---

## 卸载
```bash
./uninstall.sh
```

## 源码备份
`source_backup/` 内保留了全部 Swift 源码与构建脚本，后续想在新 Mac 上让 Antigravity 继续二次迭代，直接把 `source_backup/` 当项目目录打开即可。
README_EOF

echo "=== [5/5] Creating macOS zip archive: $ZIP_PATH ==="
ditto -c -k --sequesterRsrc --keepParent "$STAGE" "$ZIP_PATH"

echo ""
echo "📦 Package Ready!"
ls -lh "$ZIP_PATH"
du -sh "$STAGE"
