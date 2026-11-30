# GoldenMountainToken · 日照金山（macOS 桌面算力群峰）

一款纯原生 **Swift 6 + SwiftUI + AppKit** 打造的 macOS 桌面级 **Google Antigravity 算力余额小部件**。

将 AI 额度（`5H` 冲刺配额 / `1W` 周总额度）映射为雪山的日照进程：**100% 满额时呈「日照金山」晨光，随额度消耗金色日照线沿山脊缓缓退去，0% 耗尽时化作星空下的极夜空山轮廓**。

---

## 视觉预览

### 波拥措视角 · 央迈勇（实景日照 / 暮光 / 极夜轮廓 / 藏式唐卡）
![Boyongcuo Jambeyang](docs/previews/gallery_yangmaiyong_boyongcuo.png)

### macOS 26/27 原生硬件液态玻璃（0% 极透 ↔ 100% 磨砂无跳变平滑渐变）
![Native macOS Liquid Glass](docs/previews/gallery_D_glass_opacity.png)

### 六座世界名峰 × 藏式唐卡 / 雕塑玻璃 / 东方山水混搭
![Famous Peaks Mix](docs/previews/gallery_5_famous_peaks_mix.png)
![Tibetan Thangka Preset](docs/previews/gallery_preset_E_thangka.png)

---

## 核心特性

| 维度 | 说明 |
|---|---|
| **6 座世界名峰** | **梅里雪山**（卡瓦格博 `6740m`）、**富士山**（`3776m`）、**珠穆朗玛峰**（`8849m`）、**马特洪峰**（`4478m`）、**贡嘎雪山**（`7556m`）、**央迈勇**（波拥措视角 `5958m`）——每座均配备 4 层像素对齐 RGBA 写实素材与手绘多面体矢量山脊。 |
| **5 套精选预设 × 4 维混搭** | `A 雕塑玻璃` / `B 写实实景` / `C 东方山水` / `D 纯液态玻璃`（原生 `NSGlassEffectView` `.clear ↔ .regular` 连续插值，macOS 14–15 自动优雅降级）/ `E 藏式唐卡`（满额金唐 → 0% 黑金唐卡）。支持外框、画风、空山、天象四维自由混搭。 |
| **极简直觉交互** | 居中宽字距 `5h · 99` / `1w · 76` 融入背景天光，**直接点击大字切换 `5h ↔ 1w`**；支持桌面放置多座独立山峰（`+ 加一座山`）、每座独立调节 `DEMO` 昼夜预览、隐藏顶部菜单栏图标、贴壁纸层 / 置顶悬浮一键切换。 |
| **零马赛克解析级阴影** | 采用 64-bit 解析 SDF + `erfc` 双层高斯核 + IGN 亚像素抖动缓存阴影，彻底消除 SwiftUI 透明窗口降采样阴影马赛克与色带，且在 0% 纯液态玻璃下内部完全透明零发灰。 |
| **0-Token 实时自动同步** | 复用官方 `agy` CLI `statusLine` 协议，后台 `LaunchAgent` 每 90 秒静默同步真实额度（`--force` 一键强刷、面板直显已连账号与真实快照时间戳）。 |
| **工程控制论状态机** | 内置「快刹慢松」非对称阻尼控制律（`QuotaEngine.swift`），真下跌/重置瞬时响应，微抖动平滑过滤，本地 JSONL 零端口监听观测日志。 |

---

## 快速构建与运行

环境要求：Apple Silicon Mac（`arm64`），macOS 14.0+（macOS 26/27 自动启用原生硬件液态玻璃），Xcode Command Line Tools（`swiftc`）。

```bash
git clone https://github.com/jacolee17/GoldenMountainToken.git
cd GoldenMountainToken

# 1. 编译原生 .app
./Scripts/build.sh
open build/AntigravityFSD.app
```

---

## 打包 & 一键迁移到另一台 MacBook

```bash
# 生成自包含迁移包 dist/AntigravityAlpenglow-macOS.zip（含 Install.command / LaunchAgent / 源码备份）
./Scripts/package_release.sh
```

把生成的 `AntigravityAlpenglow-macOS.zip` 传到另一台 MacBook 解压后，双击 **`Install.command`**（或终端执行 `./install.sh`）即可自动完成：
1. 安装 `AntigravityFSD.app` 到 `/Applications/` 并清除 macOS 隔离属性 + 重签；
2. 部署 `~/.config/agy-fsd-dial/` 桥接脚本并安全合并 `~/.gemini/antigravity-cli/settings.json`；
3. 注册开机自启与 90 秒 0-Token 后台同步 `LaunchAgent` 并立即启动桌面小部件。

---

## 项目结构

```text
GoldenMountainToken/
├── Sources/
│   ├── Models.swift                  # 名峰 / 混搭维度 / 多格式配额解析器 (statusLine / Summary / Legacy)
│   ├── QuotaEngine.swift             # 非对称阻尼控制律与本地 JSONL 事件日志（无端口监听）
│   ├── DialViewModel.swift           # 多桌面实例状态中心、文件监听与 agy --force 实时同步
│   ├── MountainPeakGeometry.swift    # 6 座名峰手绘多面体矢量山脊与波拥措湖面几何
│   ├── MountainThemePalette.swift    # 0% 极夜 -> 50% 暮光 -> 100% 晨光连续三段色板与资源注册
│   ├── MountainViews.swift           # 写实/矢量/液态玻璃/唐卡渲染引擎、64-bit SDF 阴影与光融大字
│   ├── ExpandedHUDView.swift         # 与主题昼夜联动的独立悬浮控制座舱
│   ├── DesktopWindowController.swift # 非激活贴壁纸 NSPanel 与多山峰窗口管理
│   └── AppMain.swift                 # 应用入口、控制律验证实验 (--run-experiment) 与画廊离屏渲染
├── Resources/                        # 6 座名峰 4 层 RGBA 抠图素材 + peaks_meta.json
├── Scripts/
│   ├── build.sh                      # swiftc 原生构建 + 打包 .app + ad-hoc 签名
│   ├── package_release.sh            # 一键生成跨 MacBook 独立迁移压缩包
│   ├── agy-live-sync.py              # 0-Token、防卡死官方 agy CLI 实时同步守护脚本
│   ├── agy-statusline-bridge.sh      # 官方 statusLine JSON 桥接过滤器
│   └── prepare_mountain_assets.py    # 雪山 4 层 RGBA 天空抠图与山脊线提取工具
└── docs/previews/                    # 高清视觉预览画廊
```

## 常用命令行模式

```bash
# 运行控制律离线回归验证实验
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --run-experiment ./artifacts/exp_check

# 离屏渲染全套高清预览画廊
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --render-previews ./artifacts/previews
```
