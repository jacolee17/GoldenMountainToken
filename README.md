# GoldenMountainToken · 日照金山（macOS 桌面多 Agent 算力群峰）

**简体中文** | [繁體中文](README.zh-Hant.md) | [English](README.en.md)

一款纯原生 **Swift 6 + SwiftUI + AppKit** 打造的 macOS 桌面级 **AI Agent 算力余额小部件**（支持 **Antigravity / Claude Code / Codex / Grok / WorkBuddy** 多平台统一接入与一键切换）。

将 AI 额度（`5H` 冲刺配额 / `1W` 周总额度）映射为雪山的日照进程：**100% 满额时呈「日照金山」晨光，随额度消耗金色日照线沿山脊缓缓退去，0% 耗尽时化作星空下的极夜空山轮廓**。

---

## 视觉预览

### 波拥措视角 · 央迈勇（实景日照 / 暮光 / 极夜轮廓 / 藏式唐卡）
![Boyongcuo Jambeyang](docs/previews/gallery_yangmaiyong_boyongcuo.png)

### macOS 26/27 原生硬件液态玻璃（0% 极透 ↔ 100% 磨砂无跳变平滑渐变）
![Native macOS Liquid Glass](docs/previews/gallery_D_glass_opacity.png)

### 十一座世界名峰 × 藏式唐卡 / 雕塑玻璃 / 东方山水混搭
![Famous Peaks Mix](docs/previews/gallery_5_famous_peaks_mix.png)
![Tibetan Thangka Preset](docs/previews/gallery_preset_E_thangka.png)

---

## 核心特性

| 维度 | 说明 |
|---|---|
| **多语言适配（简体 / 繁體 / English）** | 内置完整**简体中文、繁體中文 & 英文**界面（[`Localization.swift`](Sources/Localization.swift)）：默认自动跟随 macOS 系统语言，支持在展开面板底部或顶部菜单栏实时切换 **自动 / 简体 / 繁體 / EN**（无需重启），同时支持 `--lang zh\|zh-Hant\|en` 启动参数与三语安装脚本。 |
| **多 Agent 平台自由切换** | 内置 **`AGENT PLATFORM`** 展开面板切换条 + **macOS 顶部菜单栏切换子菜单**，支持 **全部 / Antigravity (AGY) / Claude Code / Codex / Grok / WorkBuddy**，带实时绿点状态指示；支持桌面多座山峰各自绑定不同 Agent 池。 |
| **一键无痛接入（0-Token）** | 点击面板或菜单栏中的 **「一键接入」**（[`connect-agents.py`](Scripts/connect-agents.py)），自动扫描本机已安装的 `CodexBar` / `usage-cli` / `Claude Code` / `Codex` / `WorkBuddy` / `agy` CLI，无损挂接 `statusLine` 桥接（不覆盖用户原有自定义 `statusLine`，自动生成 `.gmt.bak` 备份），并自动继承 macOS 系统代理（`scutil --proxy`）。 |
| **11 座世界名峰** | **梅里雪山**（卡瓦格博 `6740m`）、**富士山**（`3776m`）、**珠穆朗玛峰**（北坡 `8849m`）、**马特洪峰**（`4478m`）、**贡嘎雪山**（二层山东坡 `7556m`）、**央迈勇**（波拥措 `5958m`）、**国王峰**（普拉喜琼 `6530m` · 专属粉调日照金山）、**珠穆朗卓**（措学仁玛三峰镜湖 `7804m`）、**措学仁玛**（喜马拉雅东坡 100° 全景镜湖 `4980m`）、**珠东措**（珠峰东坡康雄壁 + 洛子峰镜湖 `8848m`）、**格聂神山**（泽巴一棵树三穹古冰帽 `6175m`）——每座均配备 4 层像素对齐 RGBA 写实素材与手绘多面体矢量山脊。 |
| **5 套精选预设 × 4 维混搭** | `A 雕塑玻璃` / `B 写实实景` / `C 东方山水` / `D 纯液态玻璃`（原生 `NSGlassEffectView` `.clear ↔ .regular` 连续插值，macOS 14–15 自动优雅降级）/ `E 藏式唐卡`（满额金唐 → 0% 黑金唐卡）。支持外框、画风、空山、天象四维自由混搭。 |
| **macOS 14–27+ 原生兼容** | 绕过 macOS 27 SDK `@State` 宏插件限制，无需完整版 Xcode、仅凭独立 Command Line Tools 即可编译；内置原生优先拖拽兜底，解决 macOS 27 `NSHostingView` 无法拖拽问题。 |
| **零马赛克解析级阴影** | 采用 64-bit 解析 SDF + `erfc` 双层高斯核 + IGN 亚像素抖动缓存阴影，彻底消除 SwiftUI 透明窗口降采样阴影马赛克与色带，且在 0% 纯液态玻璃下内部完全透明零发灰。 |
| **工程控制论状态机** | 内置「快刹慢松」非对称阻尼控制律（`QuotaEngine.swift`），按 Provider 独立判定新鲜度，某一家 Agent 闲置不会连累其他山峰休眠。 |

---

## 多 Agent 平台接入方式

| 平台 | 自动数据通道 | 说明 |
|---|---|---|
| **Antigravity (AGY)** | 官方 `agy` CLI `statusLine` 推流（兼容 `< 2.34` 旧版桌面端） | 终端执行 `agy` 完成一次 Google OAuth 登录即可自动同步；后台自动继承 macOS 系统代理，并仅在 AGY 平台下展示 `AI CREDITS` 余量。 |
| **Claude Code** | 官方 `statusLine` Hook（`~/.claude/settings.json`） / `CodexBar` / `usage-cli` | 点击「一键接入」自动挂接，直接读取 `rate_limits.five_hour` 与 `seven_day`。 |
| **Codex** | 本地 rollout 日志直读（`~/.codex/sessions/**/rollout-*.jsonl`） / `CodexBar` | 零网络、零额外登录即可直接读取 `5h/7d` 限额。 |
| **Grok** | `CodexBar`（`codexbar usage --provider grok --format json`） / `usage-cli` | 安装并启用 `CodexBar` 后自动合流。 |
| **WorkBuddy（腾讯 CodeBuddy Code）** | 官方 `statusLine` Hook（`~/.codebuddy/settings.json`） | 点击「一键接入」自动挂接，支持 `rate_limits`/`quota` 并兜底会话上下文余量。 |

详细协议与 Marketplace 分发方案见 [`docs/MARKETPLACE_ARCHITECTURE.md`](docs/MARKETPLACE_ARCHITECTURE.md)。

---

## 快速构建与安装

环境要求：Apple Silicon Mac（`arm64`），macOS 14.0–27+（macOS 26/27 自动启用原生硬件液态玻璃），Xcode Command Line Tools（`swiftc`）。

```bash
git clone https://github.com/jacolee17/GoldenMountainToken.git
cd GoldenMountainToken

# 1. 编译并打包安装（自动配置开机自启 + 90 秒后台同步 + 自动扫描接入本机 Agent）
./Scripts/package_release.sh
./dist/AntigravityAlpenglow-macOS/install.sh
```

### 按特定平台打包专版（Marketplace Editions）

```bash
./Scripts/package_release.sh                      # 通用全能版（默认）
./Scripts/package_release.sh --flavor antigravity # Antigravity 专版
./Scripts/package_release.sh --flavor claude      # Claude Code 专版
./Scripts/package_release.sh --flavor codex       # Codex 专版
./Scripts/package_release.sh --flavor workbuddy   # WorkBuddy 专版
./Scripts/package_release.sh --flavor grok        # Grok 专版

# 如需替换默认 GitHub Issue 反馈中转地址（默认内置 Vercel /api/feedback，开箱即用）：
./Scripts/package_release.sh --feedback-endpoint https://<your-project>.vercel.app/api/feedback
```

把生成的 `dist/*.zip` 传到另一台 MacBook 解压后，双击 **`Install.command`**（或终端执行 `./install.sh`）即可自动完成：
1. 安装 `AntigravityFSD.app` 到 `/Applications/` 并清除 macOS 隔离属性 + 重签；
2. 部署 `~/.config/agy-fsd-dial/` 多 Agent 合流脚本并执行 `connect-agents.py --apply` 无损挂接本机已装 Agent；
3. 注册开机自启与 90 秒 0-Token 后台同步 `LaunchAgent` 并立即启动桌面小部件。

---

## 项目结构

```text
GoldenMountainToken/
├── Sources/
│   ├── Localization.swift            # 三语适配引擎（简体中文 / 繁體中文 / English + 跟随系统热切换）
│   ├── Models.swift                  # 11 座名峰 / 多平台 Flavor / 多格式配额解析器与每池独立时间戳
│   ├── QuotaEngine.swift             # 非对称阻尼控制律与本地 JSONL 事件日志（无端口监听）
│   ├── DialViewModel.swift           # 多桌面实例状态中心、平台与语言切换、一键接入与文件监听
│   ├── MountainPeakGeometry.swift    # 11 座名峰手绘多面体矢量山脊、圣湖倒影、国王峰冰川与格聂一棵树几何
│   ├── MountainThemePalette.swift    # 0% 极夜 -> 50% 暮光 -> 100% 晨光（含国王峰专属粉调日照）连续色板
│   ├── MountainViews.swift           # 写实/矢量/液态玻璃/唐卡渲染引擎、64-bit SDF 阴影与光融大字
│   ├── ExpandedHUDView.swift         # 主题昼夜联动控制座舱（含平台切换、混搭工作台与语言切换）
│   ├── FeedbackView.swift            # 原生意见反馈面板（应用内一键直发 GitHub Issue，不跳转浏览器）
│   ├── DesktopWindowController.swift # 非激活贴壁纸 NSPanel、macOS 27 拖拽兜底与菜单栏平台/语言切换
│   └── AppMain.swift                 # 应用入口、单实例锁、--lang 语言覆盖与画廊离屏渲染
├── Resources/                        # 11 座名峰 4 层 RGBA 抠图素材 + peaks_meta.json
├── api/
│   └── feedback.js                   # Vercel Serverless 反馈中转（零密钥泄露，终端用户免登录直发 GitHub Issue）
├── Scripts/
│   ├── build.sh                      # swiftc 原生构建（支持 --flavor / --feedback-endpoint）+ 打包 .app + ad-hoc 签名
│   ├── package_release.sh            # 一键生成通用/平台专版迁移与分发压缩包（三语安装引导）
│   ├── agent-hub-sync.py             # 多 Agent 统一合流同步器（CodexBar / Codex / AGY / 系统代理继承）
│   ├── agent-statusline-bridge.py    # 通用 statusLine stdin 桥接器（AGY / Claude Code / WorkBuddy）
│   ├── connect-agents.py             # 一键扫描与无损接入向导
│   ├── agy-live-sync.py              # 向后兼容同步入口
│   ├── agy-statusline-bridge.sh      # 向后兼容 Antigravity statusLine 包装脚本
│   └── prepare_mountain_assets.py    # 雪山 4 层 RGBA 天空抠图与山脊线提取工具
└── docs/
    ├── MARKETPLACE_ARCHITECTURE.md   # 多平台协议与 Marketplace 分发架构说明
    └── previews/                     # 高清视觉预览画廊
```

## 常用命令行模式

```bash
# 查看本机检测到的所有 Agent 连接状态
/usr/bin/python3 ./Scripts/connect-agents.py --status

# 手动一键接入并立即同步
/usr/bin/python3 ./Scripts/connect-agents.py --apply

# 指定界面语言启动（强制简体中文 / 繁體中文 / 英文，默认跟随系统）
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang zh
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang zh-Hant
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang en

# 运行控制律离线回归验证实验
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --run-experiment ./artifacts/exp_check

# 离屏渲染全套高清预览画廊（支持叠加 --lang en / --lang zh）
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --render-previews ./artifacts/previews
```
