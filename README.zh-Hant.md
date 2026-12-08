# GoldenMountainToken · 日照金山（macOS 桌面多 Agent 算力群峰）

[简体中文](README.md) | **繁體中文** | [English](README.en.md)

一款純原生 **Swift 6 + SwiftUI + AppKit** 打造的 macOS 桌面級 **AI Agent 算力餘額小工具**（支援 **Antigravity / Claude Code / Codex / Grok / WorkBuddy** 多平台統一接入與一鍵切換）。

將 AI 額度（`5H` 衝刺配額 / `1W` 週總額度）映射為雪山的日照進程：**100% 滿額時呈「日照金山」晨光，隨額度消耗金色日照線沿山脊緩緩退去，0% 耗盡時化作星空下的極夜空山輪廓**。

---

## 視覺預覽

### 波擁措視角 · 央邁勇（實景日照 / 暮光 / 極夜輪廓 / 藏式唐卡）
![Boyongcuo Jambeyang](docs/previews/gallery_yangmaiyong_boyongcuo.png)

### macOS 26/27 原生硬體液態玻璃（0% 極透 ↔ 100% 磨砂無跳變平滑漸變）
![Native macOS Liquid Glass](docs/previews/gallery_D_glass_opacity.png)

### 十一座世界名峰 × 藏式唐卡 / 雕塑玻璃 / 東方山水混搭
![Famous Peaks Mix](docs/previews/gallery_5_famous_peaks_mix.png)
![Tibetan Thangka Preset](docs/previews/gallery_preset_E_thangka.png)

---

## 核心特性

| 維度 | 說明 |
|---|---|
| **多語言適配（简体 / 繁體 / English）** | 內建完整**簡體中文、繁體中文與英文**介面（[`Localization.swift`](Sources/Localization.swift)）：預設自動跟隨 macOS 系統語言，支援在展開面板底部或頂部選單列即時切換 **自動 / 简体 / 繁體 / EN**（無需重啟），同時支援 `--lang zh\|zh-Hant\|en` 啟動參數與三語安裝腳本。 |
| **多 Agent 平台自由切換** | 內建 **`AGENT PLATFORM`** 展開面板切換列 + **macOS 頂部選單列切換子選單**，支援 **全部 / Antigravity (AGY) / Claude Code / Codex / Grok / WorkBuddy**，附即時綠點狀態指示；支援桌面多座山峰各自綁定不同 Agent 池。 |
| **一鍵無痛接入（0-Token）** | 點擊面板或選單列中的 **「一鍵接入」**（[`connect-agents.py`](Scripts/connect-agents.py)），自動掃描本機已安裝的 `CodexBar` / `usage-cli` / `Claude Code` / `Codex` / `WorkBuddy` / `agy` CLI，無損掛接 `statusLine` 橋接（不覆蓋使用者原有自訂 `statusLine`，自動建立 `.gmt.bak` 備份），並自動繼承 macOS 系統代理（`scutil --proxy`）。 |
| **11 座世界名峰** | **梅里雪山**（卡瓦格博 `6740m`）、**富士山**（`3776m`）、**珠穆朗瑪**（北坡 `8849m`）、**馬特洪峰**（`4478m`）、**貢嘎雪山**（二層山東坡 `7556m`）、**央邁勇**（波擁措 `5958m`）、**國王峰**（普拉喜瓊 `6530m` · 專屬粉調日照金山）、**珠穆朗卓**（措學仁瑪三峰鏡湖 `7804m`）、**措學仁瑪**（喜馬拉雅東坡 100° 全景鏡湖 `4980m`）、**珠東措**（珠峰東坡康雄壁 + 洛子峰鏡湖 `8848m`）、**格聶神山**（澤巴一棵樹三穹古冰帽 `6175m`）——每座均配備 4 層像素對齊 RGBA 寫實素材與手繪多面體向量山脊。 |
| **5 套精選預設 × 4 維混搭** | `A 雕塑玻璃` / `B 寫實實景` / `C 東方山水` / `D 純液態玻璃`（原生 `NSGlassEffectView` `.clear ↔ .regular` 連續插值，macOS 14–15 自動優雅降級）/ `E 藏式唐卡`（滿額金唐 → 0% 黑金唐卡）。支援外框、畫風、空山、天象四維自由混搭。 |
| **macOS 14–27+ 原生相容** | 繞過 macOS 27 SDK `@State` 巨集外掛限制，無需完整版 Xcode、僅憑獨立 Command Line Tools 即可編譯；內建原生優先拖曳兜底，解決 macOS 27 `NSHostingView` 無法拖曳問題。 |
| **零馬賽克解析級陰影** | 採用 64-bit 解析 SDF + `erfc` 雙層高斯核 + IGN 亞像素抖動快取陰影，徹底消除 SwiftUI 透明視窗降採樣陰影馬賽克與色帶，且在 0% 純液態玻璃下內部完全透明零發灰。 |
| **工程控制論狀態機** | 內建「快煞慢鬆」非對稱阻尼控制律（`QuotaEngine.swift`），按 Provider 獨立判定新鮮度，單一 Agent 閒置不會連累其他山峰休眠。 |

---

## 多 Agent 平台接入方式

| 平台 | 自動資料通道 | 說明 |
|---|---|---|
| **Antigravity (AGY)** | 官方 `agy` CLI `statusLine` 推流（相容 `< 2.34` 舊版桌面端） | 終端機執行 `agy` 完成一次 Google OAuth 登入即可自動同步；背景自動繼承 macOS 系統代理，並僅在 AGY 平台下顯示 `AI CREDITS` 餘量。 |
| **Claude Code** | 官方 `statusLine` Hook（`~/.claude/settings.json`） / `CodexBar` / `usage-cli` | 點擊「一鍵接入」自動掛接，直接讀取 `rate_limits.five_hour` 與 `seven_day`。 |
| **Codex** | 本機 rollout 日誌直讀（`~/.codex/sessions/**/rollout-*.jsonl`） / `CodexBar` | 零網路、零額外登入即可直接讀取 `5h/7d` 限額。 |
| **Grok** | `CodexBar`（`codexbar usage --provider grok --format json`） / `usage-cli` | 安裝並啟用 `CodexBar` 後自動合流。 |
| **WorkBuddy（騰訊 CodeBuddy Code）** | 官方 `statusLine` Hook（`~/.codebuddy/settings.json`） | 點擊「一鍵接入」自動掛接，支援 `rate_limits`/`quota` 並兜底工作階段上下文餘量。 |

詳細協定與 Marketplace 分發方案見 [`docs/MARKETPLACE_ARCHITECTURE.md`](docs/MARKETPLACE_ARCHITECTURE.md)。

---

## 快速建置與安裝

環境需求：Apple Silicon Mac（`arm64`），macOS 14.0–27+（macOS 26/27 自動啟用原生硬體液態玻璃），Xcode Command Line Tools（`swiftc`）。

```bash
git clone https://github.com/jacolee17/GoldenMountainToken.git
cd GoldenMountainToken

# 1. 編譯並打包安裝（自動設定開機自動啟動 + 90 秒背景同步 + 自動掃描接入本機 Agent）
./Scripts/package_release.sh
./dist/AntigravityAlpenglow-macOS/install.sh
```

### 按特定平台打包專版（Marketplace Editions）

```bash
./Scripts/package_release.sh                      # 通用全能版（預設）
./Scripts/package_release.sh --flavor antigravity # Antigravity 專版
./Scripts/package_release.sh --flavor claude      # Claude Code 專版
./Scripts/package_release.sh --flavor codex       # Codex 專版
./Scripts/package_release.sh --flavor workbuddy   # WorkBuddy 專版
./Scripts/package_release.sh --flavor grok        # Grok 專版

# 如需替換預設 GitHub Issue 回饋中繼位址（預設內建 Vercel /api/feedback，開箱即用）：
./Scripts/package_release.sh --feedback-endpoint https://<your-project>.vercel.app/api/feedback
```

把產生的 `dist/*.zip` 傳到另一台 MacBook 解壓縮後，雙擊 **`Install.command`**（或於終端機執行 `./install.sh`）即可自動完成：
1. 安裝 `AntigravityFSD.app` 到 `/Applications/` 並清除 macOS 隔離屬性 + 重簽；
2. 部署 `~/.config/agy-fsd-dial/` 多 Agent 合流腳本並執行 `connect-agents.py --apply` 無損掛接本機已裝 Agent；
3. 註冊開機自動啟動與 90 秒 0-Token 背景同步 `LaunchAgent` 並立即啟動桌面小工具。

---

## 專案結構

```text
GoldenMountainToken/
├── Sources/
│   ├── Localization.swift            # 三語適配引擎（简体中文 / 繁體中文 / English + 跟隨系統熱切換）
│   ├── Models.swift                  # 11 座名峰 / 多平台 Flavor / 多格式配額解析器與每池獨立時間戳
│   ├── QuotaEngine.swift             # 非對稱阻尼控制律與本機 JSONL 事件日誌（無埠監聽）
│   ├── DialViewModel.swift           # 多桌面執行個體狀態中心、平台與語言切換、一鍵接入與檔案監聽
│   ├── MountainPeakGeometry.swift    # 11 座名峰手繪多面體向量山脊、聖湖倒影、國王峰冰川與格聶一棵樹幾何
│   ├── MountainThemePalette.swift    # 0% 極夜 -> 50% 暮光 -> 100% 晨光（含國王峰專屬粉調日照）連續色板
│   ├── MountainViews.swift           # 寫實/向量/液態玻璃/唐卡渲染引擎、64-bit SDF 陰影與光融大字
│   ├── ExpandedHUDView.swift         # 主題晝夜聯動控制座艙（含平台切換、混搭工作台與語言切換）
│   ├── FeedbackView.swift            # 原生意見回饋視窗（應用內一鍵直發 GitHub Issue，不跳轉瀏覽器）
│   ├── DesktopWindowController.swift # 非啟用貼桌布 NSPanel、macOS 27 拖曳兜底與選單列平台/語言切換
│   └── AppMain.swift                 # 應用進入點、單實例鎖、--lang 語言覆蓋與離屏畫廊渲染
├── Resources/                        # 11 座名峰 4 層 RGBA 去背素材 + peaks_meta.json
├── api/
│   └── feedback.js                   # Vercel Serverless 回饋中繼（無金鑰外洩，終端使用者免登入直發 GitHub Issue）
├── Scripts/
│   ├── build.sh                      # swiftc 原生建置（支援 --flavor / --feedback-endpoint）+ 打包 .app + ad-hoc 簽章
│   ├── package_release.sh            # 一鍵產生通用/平台專版遷移與分發壓縮包（三語安裝引導）
│   ├── agent-hub-sync.py             # 多 Agent 統一合流同步器（CodexBar / Codex / AGY / 系統代理繼承）
│   ├── agent-statusline-bridge.py    # 通用 statusLine stdin 橋接器（AGY / Claude Code / WorkBuddy）
│   ├── connect-agents.py             # 一鍵掃描與無損接入精靈
│   ├── agy-live-sync.py              # 向後相容同步入口
│   ├── agy-statusline-bridge.sh      # 向後相容 Antigravity statusLine 包裝腳本
│   └── prepare_mountain_assets.py    # 雪山 4 層 RGBA 天空去背與山脊線提取工具
└── docs/
    ├── MARKETPLACE_ARCHITECTURE.md   # 多平台協定與 Marketplace 分發架構說明
    └── previews/                     # 高解析度視覺預覽畫廊
```

## 常用指令列模式

```bash
# 檢視本機偵測到的所有 Agent 連線狀態
/usr/bin/python3 ./Scripts/connect-agents.py --status

# 手動一鍵接入並立即同步
/usr/bin/python3 ./Scripts/connect-agents.py --apply

# 指定介面語言啟動（強制繁體中文 / 簡體中文 / 英文，預設跟隨系統）
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang zh-Hant
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang zh
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang en

# 執行控制律離線回歸驗證實驗
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --run-experiment ./artifacts/exp_check

# 離屏渲染全套高解析度預覽畫廊（支援搭配 --lang zh-Hant / zh / en）
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --render-previews ./artifacts/previews
```
