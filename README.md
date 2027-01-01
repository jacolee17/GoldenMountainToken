# GoldenMountainToken · 日照金山（macOS 桌面多 Agent 算力群峰）

**简体中文** | [繁體中文](README.zh-Hant.md) | [English](README.en.md)

一款纯原生 **Swift 6 + SwiftUI + AppKit** 打造的 macOS 桌面级 **AI Agent 算力余额艺术小部件**（支持 **Antigravity / Claude Code / Codex / Grok / WorkBuddy** 多平台统一接入、每座山峰独立绑定与一键切换）。

将 AI 额度（`5H` 冲刺配额 / `1W` 周总额度）映射为雪山的真实昼夜光影进程：**100% 满额时呈「日照金山」晨光，随额度消耗金色日照线沿山脊与镜湖倒影缓缓退去，0% 耗尽时化作真实天文月相与星空下的极夜空山**。

---

## 视觉画廊（竖版画卡）

### 八大艺术画风 × 十一座世界名峰（竖版画卡 · A 实景 → H 琉璃莫奈）
![8 Curated Art Styles](docs/previews/gallery_8_art_styles.png)

### 琉璃莫奈（折射 / 反射 / 通透）× 齐白石写意昼夜光影 × 真实天文月相
![Optical Glass & Qi Baishi Showcase](docs/previews/gallery_optics_showcase.png)

### 十一座世界名峰全景（竖版画卡 · 含国王峰专属粉调日照、圣湖对称倒影与格聂孤松）
![11 World-Famous Peaks](docs/previews/gallery_11_famous_peaks.png)

### macOS 27 Golden Gate · 八大画风 × 五峰完整 100 → 0 昼夜光影实效
> 背景壁纸：**macOS 27 Golden Gate Sunset** · 五座名峰（**国王峰 / 央迈勇 / 格聂神山 / 贡嘎雪山 / 马特洪峰**）各自完整呈现 `100% → 75% → 50% → 25% → 0%` 昼夜光影进程 · **C 玻璃 `21/33/23`**、**H 琉璃 `37/57/10`**

#### A 实景 · Photorealistic Alpenglow
![A 实景 100→0](docs/previews/golden_gate_100_to_0_A_photo.jpg)

#### B 莫奈 · Impressionist × Liquid Glass
![B 莫奈 100→0](docs/previews/golden_gate_100_to_0_B_monet.jpg)

#### C 纯液态玻璃 · Native Liquid Glass（21/33/23）
![C 纯液态玻璃 21/33/23 100→0](docs/previews/golden_gate_100_to_0_C_glass.jpg)

#### D 藏式唐卡 · Karma Gadri Fractal
![D 藏式唐卡 100→0](docs/previews/golden_gate_100_to_0_D_thangka.jpg)

#### E 浮世绘 · Hokusai Fractal Print
![E 浮世绘 100→0](docs/previews/golden_gate_100_to_0_E_ukiyoe.jpg)

#### F 齐白石 · Qi Baishi Xieyi Scroll
![F 齐白石 100→0](docs/previews/golden_gate_100_to_0_F_inkwash.jpg)

#### G 宋代工笔 · Song Mineral Silk
![G 宋代工笔 100→0](docs/previews/golden_gate_100_to_0_G_gongbi.jpg)

#### H 琉璃莫奈 · Blown-Crystal Prism（37/57/10）
![H 琉璃莫奈 37/57/10 100→0](docs/previews/golden_gate_100_to_0_H_prism.jpg)

---

## 八大艺术画风（A–H 预设 × 自由混搭）

| 编号与画风 | 视觉与光学特性 |
|---|---|
| **`A 实景`** | 4 层像素对齐 RGBA 写实雪山素材（`golden` / `cold` / `void` / `ridge`），真实日照分界线、圣湖对称倒影、国王峰专属粉金日照与格聂一棵树前景过渡。 |
| **`B 莫奈`** | 莫奈印象派笔触（吉维尼 / 鲁昂色调）叠加 macOS 原生硬件液态玻璃，呈现柔和紫蓝暮光与印象派清晨透光氛围。 |
| **`C 玻璃`** | 纯原生 macOS 26/27 **控制中心风格深色通透液态玻璃**（`NSGlassEffectView` `.clear ↔ .regular` 无跳变连续插值，macOS 14–15 自动降级），支持 **磨砂雾度 / 折射棱镜 / 深色基底** 三维精调；以 5 通道 **Vibrant 厚玻璃立体刻痕** 构筑三层空间纵深——**真实平滑主天际线 + 峰顶纵深骨脊 + 叠层近山折线（配柔暗景深过渡）**，镜湖名峰更有原生倒影光痕，在极简克制中呈现立体的山体空间纵深。 |
| **`D 唐卡`** | 噶玛嘎孜（Karma Gadri）藏式重彩矿物颜料 × 分形祥云描金：纯净无日轮的深青金石夜空、手绘泥金卷草分形微丝与三阶递归藏式祥云浪卷（镜湖名峰更有湖岸祥云与金峰倒影），支持日照金山 / 石青暮色 / 描金黑唐（暗夜中细金卷草泛光）三态实时光学重光照，配双道古金画卡描边。 |
| **`E 浮世绘`** | 葛饰北斋分形浪涛 × 江户木版画（贝洛蓝天顶、柿红渐变 `Bokashi`、通透细框与和纸肌理），叠加实时日出与月夜光效。 |
| **`F 齐白石`** | **齐白石《山水十二条屏》/《借山图》写意风格**：花青、赭石、朱砂大块平涂，配金石焦墨飞白、大点苔、粗笔松树、宣纸大留白与极简渔舟/孤松，并采用保色昼夜光影（松烟月夜仍留花青冷韵与克制暗朱砂）与竖式朱文闲章。 |
| **`G 工笔`** | 宋代青绿金碧工笔古熟绢山水：石青石绿矿彩、24K 泥金晨光与古绢质感。 |
| **`H 琉璃莫奈`** | 晚期莫奈极繁印象派笔触融合 **逐像素吹制琉璃光学引擎**：凸面笔触微透镜法线、Snell/Cauchy R/G/B 色散折射、Beer-Lambert 高通透彩色玻璃透射（彩色内部低至 `0.38` 透明透出桌面壁纸，高光棱线抬升至 `0.98`）、全昼夜三态内部全反射（TIR）彩光焦散、双反向弯曲镜面 Fresnel 反光与实时三通道色散光斑。 |

> 所有画风均支持与 **3 种外框**（圆角方块 / 圆形视窗 / 竖版画卡）、**3 种空山形态**（冷霜暗雪 / 镂空山骨 / 黑曜剪影）、**3 种天象**（高原星空 / 旭日弯月 / 纯净无扰）自由混搭。

---

## 核心特性

| 维度 | 说明 |
|---|---|
| **11 座世界名峰 · 111 张精制 RGBA 素材** | **梅里雪山**（卡瓦格博 `6740m`）、**富士山**（`3776m`）、**珠穆朗玛峰**（北坡 `8849m`）、**马特洪峰**（`4478m`）、**贡嘎雪山**（蜀山之王 `7556m`）、**央迈勇**（波拥措 `5958m`）、**国王峰**（普拉喜琼 `6530m` · 专属粉调日照金山）、**珠穆朗卓**（措学仁玛三峰镜湖 `7804m`）、**措学仁玛**（喜马拉雅东坡全景镜湖 `4980m`）、**珠东措**（珠峰东坡康雄壁镜湖 `8848m`）、**格聂神山**（泽巴一棵树 `6175m`）。 |
| **真实天文月相与高精「清影」月面** | 内置天文历法引擎（`LunarEphemeris`），根据实时日期精确计算盈亏月相与天穹轨迹，配合细腻月海纹理与柔和月晕。 |
| **每座山峰独立绑定 Agent 平台** | 支持在桌面同时摆放多座山峰，**切换单座山的 `AGENT PLATFORM` 仅影响该小部件自身**，互不干扰；内置展开面板切换条与顶部菜单栏子菜单，带实时绿点状态指示。 |
| **推送与无感自动更新** | 内置后台自动更新检测与版本推送机制（[`UpdateManager.swift`](Sources/UpdateManager.swift)、[`push_update.sh`](Scripts/push_update.sh)）：有新版本时所有桌面山峰中央浮现纯 SwiftUI 液态玻璃 **「更新」** 按钮；点击任意一座后其余山峰自动置灰锁定，后台无感下载替换并在原桌面坐标无缝重启恢复。 |
| **背景自适应光融大字** | `5h` / `1w` 前缀标签随上方天空色调动态融合变色；纯液态玻璃与琉璃模式下自动切换高通透微光字效，保证清晰度且不遮挡山体构图。 |
| **一键无痛接入（0-Token）** | 点击 **「一键接入」**（[`connect-agents.py`](Scripts/connect-agents.py)），自动扫描本机 `CodexBar` / `usage-cli` / `Claude Code` / `Codex` / `WorkBuddy` / `agy` CLI，无损挂接 `statusLine` 桥接（保留用户原有配置并自动生成 `.gmt.bak` 备份），自动继承 macOS 系统代理（`scutil --proxy`），缓存额度支持最长 7 天容灾回退。 |
| **多语言热切换（简体 / 繁體 / English）** | 完整三语界面（[`Localization.swift`](Sources/Localization.swift)），默认跟随系统语言，支持展开面板底部与菜单栏实时切换（无需重启），支持 `--lang zh\|zh-Hant\|en` 启动参数。 |
| **macOS 14–27+ 兼容与低功耗优化** | 绕过 macOS 27 SDK `@State` 宏插件限制，仅凭独立 Command Line Tools 即可编译；采用 64-bit 解析 SDF + `erfc` + IGN 抖动零马赛克阴影、自适应 `TimelineView` 节流、静态玻璃图层缓存、合并文件监控与懒加载 `NSMenu`，日常待机极低 CPU/GPU 占用。 |
| **工程控制论状态机** | 内置「快刹慢松」非对称阻尼控制律（[`QuotaEngine.swift`](Sources/QuotaEngine.swift)），按 Provider 独立判定新鲜度，某一家 Agent 闲置不会连累其他山峰休眠。 |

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

# 编译、打包并安装（自动配置开机自启 + 90 秒后台同步 + 自动扫描接入本机 Agent）
./Scripts/package_release.sh
./dist/AntigravityAlpenglow-macOS/install.sh
```

### 一键拉取最新版本并更新（zsh，自动继承 macOS 系统代理）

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
│   ├── Models.swift                  # 11 座名峰 / 8 大画风 / 每山独立平台配置与多格式配额解析
│   ├── QuotaEngine.swift             # 非对称阻尼控制律与本地 JSONL 事件日志（无端口监听）
│   ├── DialViewModel.swift           # 多桌面实例状态中心、独立平台与语言切换、一键接入与合并文件监听
│   ├── MountainPeakGeometry.swift    # 11 座名峰矢量山脊、圣湖倒影、国王峰冰川、玻璃刻痕与格聂一棵树几何
│   ├── MountainThemePalette.swift    # 8 大画风连续昼夜色板、唐卡/齐白石保色重光照与琉璃莫奈逐像素折射/反射引擎
│   ├── MountainViews.swift           # 实景/莫奈/液态玻璃/唐卡/浮世绘/齐白石/工笔/琉璃渲染器、真实月相与 SDF 阴影
│   ├── ExpandedHUDView.swift         # 主题昼夜联动控制座舱（平台切换、8 画风与 3 维玻璃滑杆工作台）
│   ├── UpdateManager.swift           # 后台自动更新轮询、全山同步锁定与静默原位下载替换引擎
│   ├── UpdateView.swift              # 小组件中央纯 SwiftUI 液态玻璃「更新」按钮与进度反馈 UI
│   ├── FeedbackView.swift            # 原生意见反馈面板（应用内一键直发 GitHub Issue，不跳转浏览器）
│   ├── DesktopWindowController.swift # 非激活贴壁纸 NSPanel、原坐标快照恢复、macOS 27 拖拽兜底与懒加载菜单栏
│   └── AppMain.swift                 # 应用入口、单实例锁、--lang 语言覆盖与竖版画卡离屏画廊渲染
├── Resources/                        # 111 张精制 RGBA 素材（11 座名峰 × 写实 4 层 + 6 大艺术底图含分形唐卡）+ peaks_meta.json
├── api/
│   ├── feedback.js                   # Vercel Serverless 反馈中转（零密钥泄露，终端用户免登录直发 GitHub Issue）
│   └── update.js                     # Vercel Serverless 版本更新检查与推送中转端点
├── public/
│   └── update-manifest.json          # 最新版本推送清单（版本号、多语更新说明与下载校验信息）
├── Scripts/
│   ├── build.sh                      # swiftc 原生构建（支持 --flavor / --feedback-endpoint）+ 打包 .app + ad-hoc 签名
│   ├── package_release.sh            # 一键生成通用/平台专版迁移与分发压缩包（三语安装引导）
│   ├── push_update.sh                # 一键向已装机用户推送新版本更新（支持本地预览与正式发布）
│   ├── render_readme_previews.sh     # 一键用 macOS 原生 SwiftUI 在风景壁纸上渲染竖版画卡 README 画廊
│   ├── fetch_macos_scenic_wallpapers.py # 拉取并缓存 Apple 官方风景类 macOS 壁纸供原生画廊背景使用
│   ├── agent-hub-sync.py             # 多 Agent 统一合流同步器（CodexBar / Codex / AGY / 系统代理继承）
│   ├── agent-statusline-bridge.py    # 通用 statusLine stdin 桥接器（AGY / Claude Code / WorkBuddy）
│   ├── connect-agents.py             # 一键扫描与无损接入向导
│   ├── agy-live-sync.py              # 向后兼容同步入口
│   ├── agy-statusline-bridge.sh      # 向后兼容 Antigravity statusLine 包装脚本
│   └── prepare_mountain_assets.py    # 雪山 4 层 RGBA 天空抠图与山脊线提取工具
└── docs/
    ├── MARKETPLACE_ARCHITECTURE.md   # 多平台协议与 Marketplace 分发架构说明
    └── previews/                     # 高清竖版画卡视觉预览画廊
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

# 一键用 macOS 原生 SwiftUI 渲染真实效果 README 预览图直出到 docs/previews/
./Scripts/render_readme_previews.sh

# 离屏渲染全套高清预览画廊（支持叠加 --lang en / --lang zh）
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --render-previews ./artifacts/previews
```
