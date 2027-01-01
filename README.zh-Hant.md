# GoldenMountainToken · 日照金山（macOS 桌面多 Agent 算力群峰）

[简体中文](README.md) | **繁體中文** | [English](README.en.md)

一款純原生 **Swift 6 + SwiftUI + AppKit** 打造的 macOS 桌面級 **AI Agent 算力餘額藝術小工具**（支援 **Antigravity / Claude Code / Codex / Grok / WorkBuddy** 多平台統一接入、每座山峰獨立綁定與一鍵切換）。

將 AI 額度（`5H` 衝刺配額 / `1W` 週總額度）映射為雪山的真實晝夜光影進程：**100% 滿額時呈「日照金山」晨光，隨額度消耗金色日照線沿山脊與鏡湖倒影緩緩退去，0% 耗盡時化作真實天文月相與星空下的極夜空山**。

---

## 視覺畫廊（豎版畫卡）

### 八大藝術畫風 × 十一座世界名峰（豎版畫卡 · A 實景 → H 琉璃莫內）
![8 Curated Art Styles](docs/previews/gallery_8_art_styles.png)

### 琉璃莫內（折射 / 反射 / 通透）× 齊白石寫意晝夜光影 × 真實天文月相
![Optical Glass & Qi Baishi Showcase](docs/previews/gallery_optics_showcase.png)

### 十一座世界名峰全景（豎版畫卡 · 含國王峰專屬粉調日照、聖湖對稱倒影與格聶孤松）
![11 World-Famous Peaks](docs/previews/gallery_11_famous_peaks.png)

### macOS 27 Golden Gate · 八大畫風 × 五峰完整 100 → 0 晝夜光影實效
> 背景桌布：**macOS 27 Golden Gate Sunset** · 五座名峰（**國王峰 / 央邁勇 / 格聶神山 / 貢嘎雪山 / 馬特洪峰**）各自完整呈現 `100% → 75% → 50% → 25% → 0%` 晝夜光影進程 · **C 玻璃 `21/33/23`**、**H 琉璃 `37/57/10`**

#### A 實景 · Photorealistic Alpenglow
![A 實景 100→0](docs/previews/golden_gate_100_to_0_A_photo.jpg)

#### B 莫內 · Impressionist × Liquid Glass
![B 莫內 100→0](docs/previews/golden_gate_100_to_0_B_monet.jpg)

#### C 純液態玻璃 · Native Liquid Glass（21/33/23）
![C 純液態玻璃 21/33/23 100→0](docs/previews/golden_gate_100_to_0_C_glass.jpg)

#### D 藏式唐卡 · Karma Gadri Fractal
![D 藏式唐卡 100→0](docs/previews/golden_gate_100_to_0_D_thangka.jpg)

#### E 浮世繪 · Hokusai Fractal Print
![E 浮世繪 100→0](docs/previews/golden_gate_100_to_0_E_ukiyoe.jpg)

#### F 齊白石 · Qi Baishi Xieyi Scroll
![F 齊白石 100→0](docs/previews/golden_gate_100_to_0_F_inkwash.jpg)

#### G 宋代工筆 · Song Mineral Silk
![G 宋代工筆 100→0](docs/previews/golden_gate_100_to_0_G_gongbi.jpg)

#### H 琉璃莫內 · Blown-Crystal Prism（37/57/10）
![H 琉璃莫內 37/57/10 100→0](docs/previews/golden_gate_100_to_0_H_prism.jpg)

---

## 八大藝術畫風（A–H 預設 × 自由混搭）

| 編號與畫風 | 視覺與光學特性 |
|---|---|
| **`A 實景`** | 4 層像素對齊 RGBA 寫實雪山素材（`golden` / `cold` / `void` / `ridge`），真實日照分界線、聖湖對稱倒影、國王峰專屬粉金日照與格聶一棵樹前景過渡。 |
| **`B 莫內`** | 莫內印象派筆觸（吉維尼 / 魯昂色調）疊加 macOS 原生硬體液態玻璃，呈現柔和紫藍暮光與印象派清晨透光氛圍。 |
| **`C 玻璃`** | 純原生 macOS 26/27 **控制中心風格深色通透液態玻璃**（`NSGlassEffectView` `.clear ↔ .regular` 無跳變連續插值，macOS 14–15 自動降級），支援 **磨砂霧度 / 折射稜鏡 / 深色基底** 三維精調；以 5 通道 **Vibrant 厚玻璃立體刻痕** 構築三層空間縱深——**真實平滑主天際線 + 峰頂縱深骨脊 + 疊層近山折線（配柔暗景深過渡）**，鏡湖名峰更有原生倒影光痕，在極簡克制中呈現立體的山體空間縱深。 |
| **`D 唐卡`** | 噶瑪嘎孜（Karma Gadri）藏式重彩礦物顏料 × 分形祥雲描金：純淨無日輪的深青金石夜空、手繪泥金卷草分形微絲與三階遞歸藏式祥雲浪卷（鏡湖名峰更有湖岸祥雲與金峰倒影），支援日照金山 / 石青暮色 / 描金黑唐（暗夜中細金卷草泛光）三態即時光學重光照，配雙道古金畫卡描邊。 |
| **`E 浮世繪`** | 葛飾北齋分形浪濤 × 江戶木版畫（貝洛藍天頂、柿紅漸層 `Bokashi`、通透細框與和紙肌理），疊加即時日出與月夜光效。 |
| **`F 齊白石`** | **齊白石《山水十二條屏》/《借山圖》寫意風格**：花青、赭石、硃砂大塊平塗，配金石焦墨飛白、大點苔、粗筆松樹、宣紙大留白與極簡漁舟/孤松，並採用保色晝夜光影（松煙月夜仍留花青冷韻與克制暗硃砂）與豎式朱文閒章。 |
| **`G 工筆`** | 宋代青綠金碧工筆古熟絹山水：石青石綠礦彩、24K 泥金晨光與古絹質感。 |
| **`H 琉璃莫內`** | 晚期莫內極繁印象派筆觸融合 **逐像素吹製琉璃光學引擎**：凸面筆觸微透鏡法線、Snell/Cauchy R/G/B 色散折射、Beer-Lambert 高通透彩色玻璃透射（彩色內部低至 `0.38` 透明透出桌面桌布，高光稜線抬升至 `0.98`）、全晝夜三態內部全反射（TIR）彩光焦散、雙反向彎曲鏡面 Fresnel 反光與即時三通道色散光斑。 |

> 所有畫風均支援與 **3 種外框**（圓角方塊 / 圓形視窗 / 豎版畫卡）、**3 種空山形態**（冷霜暗雪 / 鏤空山骨 / 黑曜剪影）、**3 種天象**（高原星空 / 旭日彎月 / 純淨無擾）自由混搭。

---

## 核心特性

| 維度 | 說明 |
|---|---|
| **11 座世界名峰 · 111 張精製 RGBA 素材** | **梅里雪山**（卡瓦格博 `6740m`）、**富士山**（`3776m`）、**珠穆朗瑪**（北坡 `8849m`）、**馬特洪峰**（`4478m`）、**貢嘎雪山**（蜀山之王 `7556m`）、**央邁勇**（波擁措 `5958m`）、**國王峰**（普拉喜瓊 `6530m` · 專屬粉調日照金山）、**珠穆朗卓**（措學仁瑪三峰鏡湖 `7804m`）、**措學仁瑪**（喜馬拉雅東坡全景鏡湖 `4980m`）、**珠東措**（珠峰東坡康雄壁鏡湖 `8848m`）、**格聶神山**（澤巴一棵樹 `6175m`）。 |
| **真實天文月相與高精「清影」月面** | 內建天文曆法引擎（`LunarEphemeris`），依即時日期精確計算盈虧月相與天穹軌跡，搭配細膩月海紋理與柔和月暈。 |
| **每座山峰獨立綁定 Agent 平台** | 支援在桌面同時擺放多座山峰，**切換單座山的 `AGENT PLATFORM` 僅影響該小工具自身**，互不干擾；內建展開面板切換列與頂部選單列子選單，附即時綠點狀態指示。 |
| **推播與無感自動更新** | 內建背景自動更新偵測與版本推播機制（[`UpdateManager.swift`](Sources/UpdateManager.swift)、[`push_update.sh`](Scripts/push_update.sh)）：有新版本時所有桌面山峰中央浮現純 SwiftUI 液態玻璃 **「更新」** 按鈕；點擊任一座後其餘山峰自動反灰鎖定，背景無感下載替換並於原桌面座標無縫重啟恢復。 |
| **背景自適應光融大字** | `5h` / `1w` 前綴標籤隨上方天空色調動態融合變色；純液態玻璃與琉璃模式下自動切換高通透微光字效，確保清晰度且不遮擋山體構圖。 |
| **一鍵無痛接入（0-Token）** | 點擊 **「一鍵接入」**（[`connect-agents.py`](Scripts/connect-agents.py)），自動掃描本機 `CodexBar` / `usage-cli` / `Claude Code` / `Codex` / `WorkBuddy` / `agy` CLI，無損掛接 `statusLine` 橋接（保留使用者原有設定並自動建立 `.gmt.bak` 備份），自動繼承 macOS 系統代理（`scutil --proxy`），快取額度支援最長 7 天容災回退。 |
| **多語言熱切換（简体 / 繁體 / English）** | 完整三語介面（[`Localization.swift`](Sources/Localization.swift)），預設跟隨系統語言，支援展開面板底部與選單列即時切換（無需重啟），支援 `--lang zh\|zh-Hant\|en` 啟動參數。 |
| **macOS 14–27+ 相容與低功耗最佳化** | 繞過 macOS 27 SDK `@State` 巨集外掛限制，僅憑獨立 Command Line Tools 即可編譯；採用 64-bit 解析 SDF + `erfc` + IGN 抖動零馬賽克陰影、自適應 `TimelineView` 節流、靜態玻璃圖層快取、合併檔案監控與延遲載入 `NSMenu`，日常待機極低 CPU/GPU 佔用。 |
| **工程控制論狀態機** | 內建「快煞慢鬆」非對稱阻尼控制律（[`QuotaEngine.swift`](Sources/QuotaEngine.swift)），按 Provider 獨立判定新鮮度，單一 Agent 閒置不會連累其他山峰休眠。 |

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

# 編譯、打包並安裝（自動設定開機自動啟動 + 90 秒背景同步 + 自動掃描接入本機 Agent）
./Scripts/package_release.sh
./dist/AntigravityAlpenglow-macOS/install.sh
```

### 一鍵拉取最新版本並更新（zsh，自動繼承 macOS 系統代理）

```zsh
PROXY="$(python3 -c '
import re, subprocess
out = subprocess.check_output(["scutil", "--proxy"], text=True)
def g(k):
    m = re.search(r"\b" + k + r"\s*:\s*(\S+)", out)
    return m.group(1) if m else ""
if g("HTTPSEnable") == "1" and g("HTTPSProxy") and g("HTTPSPort"):
    print("http://" + g("HTTPSProxy") + ":" + g("HTTPSPort"))
elif g("HTTPEnable") == "1" and g("HTTPProxy") and g("HTTPPort"):
    print("http://" + g("HTTPProxy") + ":" + g("HTTPPort"))
elif g("SOCKSEnable") == "1" and g("SOCKSProxy") and g("SOCKSPort"):
    print("socks5h://" + g("SOCKSProxy") + ":" + g("SOCKSPort"))
')"
if [ -n "$PROXY" ]; then
  git -c http.version=HTTP/1.1 -c "http.proxy=$PROXY" -c "https.proxy=$PROXY" pull --rebase --autostash origin main
else
  git -c http.version=HTTP/1.1 pull --rebase --autostash origin main
fi && \
./Scripts/package_release.sh && \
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
│   ├── Models.swift                  # 11 座名峰 / 8 大畫風 / 每山獨立平台設定與多格式配額解析
│   ├── QuotaEngine.swift             # 非對稱阻尼控制律與本機 JSONL 事件日誌（無埠監聽）
│   ├── DialViewModel.swift           # 多桌面執行個體狀態中心、獨立平台與語言切換、一鍵接入與合併檔案監聽
│   ├── MountainPeakGeometry.swift    # 11 座名峰向量山脊、聖湖倒影、國王峰冰川、玻璃刻痕與格聶一棵樹幾何
│   ├── MountainThemePalette.swift    # 8 大畫風連續晝夜色板、唐卡/齊白石保色重光照與琉璃莫內逐像素折射/反射引擎
│   ├── MountainViews.swift           # 實景/莫內/液態玻璃/唐卡/浮世繪/齊白石/工筆/琉璃渲染器、真實月相與 SDF 陰影
│   ├── ExpandedHUDView.swift         # 主題晝夜聯動控制座艙（平台切換、8 畫風與 3 維玻璃滑桿工作台）
│   ├── UpdateManager.swift           # 背景自動更新輪詢、全山同步鎖定與靜默原位下載替換引擎
│   ├── UpdateView.swift              # 小工具中央純 SwiftUI 液態玻璃「更新」按鈕與進度回饋 UI
│   ├── FeedbackView.swift            # 原生意見回饋視窗（應用內一鍵直發 GitHub Issue，不跳轉瀏覽器）
│   ├── DesktopWindowController.swift # 非啟用貼桌布 NSPanel、原座標快照恢復、macOS 27 拖曳兜底與延遲載入選單列
│   └── AppMain.swift                 # 應用進入點、單實例鎖、--lang 語言覆蓋與豎版畫卡離屏畫廊渲染
├── Resources/                        # 111 張精製 RGBA 素材（11 座名峰 × 寫實 4 層 + 6 大藝術底圖含分形唐卡）+ peaks_meta.json
├── api/
│   ├── feedback.js                   # Vercel Serverless 回饋中繼（無金鑰外洩，終端使用者免登入直發 GitHub Issue）
│   └── update.js                     # Vercel Serverless 版本更新檢查與推播中繼端點
├── public/
│   └── update-manifest.json          # 最新版本推播清單（版本號、多語更新說明與下載校驗資訊）
├── Scripts/
│   ├── build.sh                      # swiftc 原生建置（支援 --flavor / --feedback-endpoint）+ 打包 .app + ad-hoc 簽章
│   ├── package_release.sh            # 一鍵產生通用/平台專版遷移與分發壓縮包（三語安裝引導）
│   ├── push_update.sh                # 一鍵向已安裝使用者推播新版本更新（支援本機預覽與正式發布）
│   ├── render_readme_previews.sh     # 一鍵以 macOS 原生 SwiftUI 於風景桌布上渲染豎版畫卡 README 畫廊
│   ├── fetch_macos_scenic_wallpapers.py # 拉取並快取 Apple 官方風景類 macOS 桌布供原生畫廊背景使用
│   ├── agent-hub-sync.py             # 多 Agent 統一合流同步器（CodexBar / Codex / AGY / 系統代理繼承）
│   ├── agent-statusline-bridge.py    # 通用 statusLine stdin 橋接器（AGY / Claude Code / WorkBuddy）
│   ├── connect-agents.py             # 一鍵掃描與無損接入精靈
│   ├── agy-live-sync.py              # 向後相容同步入口
│   ├── agy-statusline-bridge.sh      # 向後相容 Antigravity statusLine 包裝腳本
│   └── prepare_mountain_assets.py    # 雪山 4 層 RGBA 天空去背與山脊線提取工具
└── docs/
    ├── MARKETPLACE_ARCHITECTURE.md   # 多平台協定與 Marketplace 分發架構說明
    └── previews/                     # 高解析度豎版畫卡視覺預覽畫廊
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

# 一鍵以 macOS 原生 SwiftUI 渲染真實效果 README 預覽圖直出到 docs/previews/
./Scripts/render_readme_previews.sh

# 離屏渲染全套高解析度預覽畫廊（支援搭配 --lang zh-Hant / zh / en）
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --render-previews ./artifacts/previews
```
