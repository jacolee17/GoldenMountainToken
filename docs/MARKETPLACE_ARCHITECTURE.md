# Multi-Agent Hub & Marketplace Architecture

`GoldenMountainToken`（日照金山）通过 **「采集层与渲染层解耦 + 多源合流目录 + Flavor 构建」** 架构，支持同一套代码同时输出：

1. **Universal 全能版（默认）**：桌面多座雪山可分别绑定 Antigravity、Claude Code、Codex、Grok、WorkBuddy、Cursor、Copilot。
2. **平台专版（Platform-Specific Editions）**：面向特定平台的插件市场/应用市场构建轻量化专版（如 Claude Code 专版、Codex 专版、WorkBuddy 专版、Antigravity 专版、Grok 专版）。

---

## 1. 统一数据协议（Provider Hub）

所有数据源都只需往 `~/.config/agy-fsd-dial/providers/<provider>.json` 写入统一结构，由 `agent-hub-sync.py` / `agent-statusline-bridge.py` 原子合并为 `~/.config/agy-fsd-dial/quota_snapshot.json`：

```json
{
  "provider": "claude",
  "displayName": "Claude Code",
  "updatedAt": "2026-12-01T09:15:00Z",
  "accountEmail": "user@example.com",
  "planTier": "Max",
  "groups": [
    {
      "id": "claude",
      "provider": "claude",
      "displayName": "Claude Code",
      "updatedAt": "2026-12-01T09:15:00Z",
      "buckets": [
        { "bucketId": "claude-5h", "window": "5h", "remainingFraction": 0.765, "resetTime": "2026-12-01T14:00:00Z" },
        { "bucketId": "claude-7d", "window": "7d", "remainingFraction": 0.588, "resetTime": "2026-12-05T00:00:00Z" }
      ]
    }
  ]
}
```

### 容错隔离
- 每个 `ModelQuotaGroup` 独立携带 `updatedAt`：某个 Agent 长时间未用过期时，仅该座山峰休眠，不影响其他正在工作的山峰。
- 任意 Provider 失败或未安装时，合流器保留其他健康 Provider 的快照。

---

## 2. 各平台无痛接入策略

| 平台 / Agent | 接入通道 | 用户操作 | 备注 |
|---|---|---|---|
| **Claude Code** | 官方 `statusLine` Hook（`~/.claude/settings.json`）+ `CodexBar` / `usage-cli` | 点小部件「一键接入 Agent」或执行 `connect-agents.py --apply` | 优先吃 `rate_limits.five_hour` / `seven_day`，0-Token 零轮询 |
| **Codex** | 本地 rollout 日志（`~/.codex/sessions/**/rollout-*.jsonl`）+ `CodexBar` / `usage-cli` | 零配置自动读取 | 无需额外登录，直接解析 `rate_limits.primary/secondary` |
| **Grok** | `CodexBar`（`codexbar usage --provider grok --format json`）或 `usage-cli` | 安装并登录 CodexBar 即可自动合流 | 自动透传 5h/7d 窗口与重置倒计时 |
| **WorkBuddy / CodeBuddy Code** | 官方 `statusLine` Hook（`~/.codebuddy/settings.json`） | 点小部件「一键接入 Agent」 | 支持 `rate_limits`/`quota`，缺失时自动回退会话 `context_window` 余量 |
| **Antigravity** | 官方 `agy` CLI `statusLine` Hook + macOS 系统代理自动继承（`scutil --proxy`） | `agy` 完成一次 OAuth 登录后自动同步 | 自动兼容 `< 2.34` 旧版桌面端与 `2.34+` CLI 路径 |

---

## 3. 构建通用版与平台专版

```bash
# 通用全能版（自动发现本机全部已安装 Agent）
./Scripts/package_release.sh

# 平台专版（Info.plist 注入 GMTAEditionFlavor，LaunchAgent 与接入向导自动收敛到该平台）
./Scripts/package_release.sh --flavor claude
./Scripts/package_release.sh --flavor codex
./Scripts/package_release.sh --flavor workbuddy
./Scripts/package_release.sh --flavor antigravity
./Scripts/package_release.sh --flavor grok
```

---

## 4. 推向 Marketplace 的分发路径

1. **独立桌面端（Universal 版 / Homebrew Cask / GitHub Releases）**
   - 打包为 `AntigravityAlpenglow-macOS.zip` 或 DMG，用户安装后点击 HUD 中的「一键接入 Agent」即可自动挂接本机所有已装 Agent，**安全保留用户原有自定义 `statusLine`（不强行覆盖，修改前自动生成 `.gmt.bak` 备份）**。
2. **平台插件市场专版（Claude Code Plugin / WorkBuddy Plugin / Codex Companion）**
   - 插件包内只需携带轻量的 `statusLine` 桥接脚本（`agent-statusline-bridge.py`），把配额推到 `~/.config/agy-fsd-dial/providers/<platform>.json`；
   - 如果用户本机还没安装桌面小部件，首次运行时引导一键下载对应 `--flavor <platform>` 的 macOS 小部件安装包。
3. **上架前工程清单（macOS 正式分发）**
   - 使用 Apple Developer ID Application 证书签名 + `notarytool` 公证（消除 Gatekeeper 首次打开警告）；
   - 将 `build.sh` 的构建目标扩展为 Universal Binary（`arm64` + `x86_64` via `lipo`）以覆盖 Intel Mac（如需）。
