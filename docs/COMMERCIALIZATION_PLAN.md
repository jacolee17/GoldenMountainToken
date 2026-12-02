# 算力群峰 · GoldenToken 商业化执行计划

> **品牌定义**：中文名 **「算力群峰」** / 英文名 **「GoldenToken」**（全面移除历史 `FSD` 与 `AntigravityFSD` 命名）。  
> **核心策略**：**Day 1 即开启商业化收费** + **Non-MAS（不上 Mac App Store，Apple Developer ID 公证直发）** + **独立私有商业/发布仓物理隔离（绝不覆盖现有公开仓与分支）** + **Freemium 一次买断（定价与切分先按草案推进，发售前最终拍板）**。

---

## 1. 品牌重塑与去 `FSD` 规范

为避免历史工程名与第三方品牌耦合、消除公证与后续商标风险，新商业版本统一使用 **「算力群峰 · GoldenToken」** 品牌标识体系：

| 维度 | 当前仓库旧标识 | 商业版统一标识（不含 `FSD`） | 兼容说明 |
|---|---|---|---|
| **中文产品名** | 日照金山 | **算力群峰**（副标题可保留「日照金山 · 桌面 AI 算力群峰」） | 官网、小红书、爱发电主品牌 |
| **英文产品名** | GoldenMountainToken / AntigravityFSD | **GoldenToken** | 海外官网、Homebrew、Product Hunt、Setapp |
| **macOS App 名称** | `AntigravityFSD.app` | **`GoldenToken.app`** | 彻底去除 `FSD` 与 `Antigravity` |
| **Bundle Identifier** | `com.antigravity.fsd.dial` | **`com.goldentoken.app`**（可按最终域名反写调整） | 必须在首次公证前定死，避免 Sparkle 升级断链 |
| **配置与合流目录** | `~/.config/agy-fsd-dial/` | **`~/.config/goldentoken/`** | 首次启动自动检测并无损迁移旧目录配置 |
| **LaunchAgent Labels** | `com.antigravity.alpenglow.*` | **`com.goldentoken.app`** / **`com.goldentoken.sync`** | 卸载脚本同步清理新旧 Label |
| **Homebrew Cask** | — | `brew install --cask jacolee17/tap/goldentoken` | 达标后 PR 至官方 `homebrew-cask`（`goldentoken`） |

---

## 2. 仓库隔离与发行架构（严禁覆盖现有仓与分支）

由于采取 **Day 1 即收费** 策略，且必须严格保护现有公开仓库（`jacolee17/GoldenMountainToken`）及其历史分支不被覆盖，采用 **「三仓职责分离」** 架构：

```mermaid
flowchart LR
    subgraph Legacy["1. 现有公开仓 (零覆盖 / 保持原样)"]
        R0["jacolee17/GoldenMountainToken\n保持现有分支与提交原样不动\n绝不 force-push 或覆写历史"]
    end

    subgraph Private["2. 新建私有商业与发布仓 (Private)"]
        R1["jacolee17/GoldenToken-Release (Private)\n• 去 FSD 品牌重构与双语 UI\n• Free/Pro 权益闸口与 License 验签\n• Pro 高清山峰资产与唐卡/液态玻璃\n• 签名公证 CI 与 Sparkle 私钥"]
    end

    subgraph PublicDist["3. 公开纯二进制分发层 (不含商业源码)"]
        D1["公开纯二进制 Release 仓 / Cloudflare R2\n仅托管已签名公证的 GoldenToken.dmg\n与 Sparkle appcast.xml"]
        D2["jacolee17/homebrew-tap\n仅维护 Casks/goldentoken.rb 与 SHA256"]
        D3["独立官网单页\nCloudflare Pages / Vercel"]
    end

    R0 -. "单向独立导出基线\n(不回推、不覆盖原仓)" .-> R1
    R1 -->|"GitHub Actions 自动签名公证\n仅上传纯净 .dmg 产物"| D1
    R1 -->|"自动更新 Cask 版本与 SHA256"| D2
    D1 --> D3
    D2 --> D3
```

### 2.1 Open-Core 信任背书设计
由于桌面小部件需要读取用户本机 `~/.claude/settings.json`、`~/.codex/sessions/` 等文件，为在 Day 1 收费的同时赢得开发者信任：
- **采集层脚本可公开可审计**：将 `agent-hub-sync.py`、`agent-statusline-bridge.py`、`connect-agents.py` 等本地读取与桥接脚本保持明文可审（并在官网提供独立安全审计说明页：0 遥测上传、无监听端口、修改配置前自动备份 `.bak`）；
- **商业客户端与 Pro 资产私有托管**：客户端二进制、License 校验逻辑、Pro 专属 4 层 RGBA 抠图资产与签名流水线全部留在 **新建的私有仓** 内维护，公开发行的 `.dmg` 严禁携带 `source_backup/`。

---

## 3. 为什么坚持 Non-MAS（不上 Mac App Store）

Mac App Store 强制要求 **App Sandbox（沙盒）**，会直接卡死 **GoldenToken** 的核心产品能力：
- 禁止自动读写 `~/.claude/settings.json`、`~/.gemini/antigravity-cli/settings.json`、`~/.codebuddy/settings.json` 与 `~/.codex/sessions/`；
- 禁止调用本机外部 CLI（`agy`、`codexbar`、`usage`、`scutil --proxy`）；
- 禁止注册 `~/Library/LaunchAgents` 实现 90 秒 0-Token 后台同步；
- 涉及多家第三方 AI 工具集成，极易被 App Store 审核拒审或下架。

因此，全面对标 **Raycast、OrbStack、CodexBar、Stats、Rectangle** 等头部 macOS 工具，坚持 **Apple Developer ID 签名 + `notarytool` 公证直发**。

---

## 4. 商业模式、权益切分与定价体系（暂定草案 · TBD）

> [!NOTE]
> 以下 Free/Pro 切分与价格为 **当前基准草案（暂未最终定稿）**，在 Day 1 上线前可根据内测反馈与早鸟策略微调。

### 4.1 核心变现策略
- **Day 1 即带收费闭环上线**：采用 **「Free 免费基础版 + Pro 一次买断（One-Time Purchase）」**，迎合 AI 重度用户对「反订阅疲劳」的心理偏好。
- **中期叠加 Setapp 分成**：待公证版稳定运行后同步申请 **Setapp**，获取欧美高净值 macOS 订阅用户的增量分成收入。

### 4.2 Free vs Pro 权益切分矩阵（暂定草案）

| 功能模块 | Free 免费版 | Pro 买断版 | 转化设计逻辑 |
|---|---|---|---|
| **多 Agent 数据接入** | 全部 5 大平台（Antigravity / Claude Code / Codex / Grok / WorkBuddy）完整支持 | 全部支持 + 未来新平台优先适配 | 保证核心工具价值不阉割，建立零门槛口碑 |
| **世界名峰** | 2 座：**梅里雪山**、**富士山** | 全部 **6 座名峰**（+ 珠穆朗玛、马特洪峰、贡嘎雪山、波拥措央迈勇）+ v1.x 后续新增名峰 | 央迈勇、珠峰、贡嘎作为强视觉转化钩子 |
| **视觉预设主题** | 2 套：`A 雕塑玻璃`、`B 写实实景` | 全部 **5 套**（解锁 **`D 原生液态玻璃`**、**`E 藏式唐卡`**、`C 东方山水`） | 将最具社交传播力的液态玻璃与唐卡作为核心卖点 |
| **四维混搭 & 透明度** | 预设固定搭配 | 外框 × 画风 × 空山 × 天象自由混搭 + 液态玻璃透明度连续调节 | 满足 Mac 桌搭与审美定制需求 |
| **桌面山峰数量** | 1 座山峰（支持一键切换平台） | **群山模式**（同时放置 2–6 座独立山峰，分别绑定不同 Agent 算力池） | 精准命中同时订阅多款 AI 工具的重度付费人群 |
| **试穿预览机制（建议）** | 点击锁定名峰/唐卡/液态玻璃可「10 秒实时预览」 | 永久解锁 | 降低决策门槛，所见即所得提升 Pro 转化率 |

### 4.3 国内外双轨定价（暂定草案 · PPP 购买力平价）

| 档位 | 海外（Lemon Squeezy） | 国内（爱发电 / 面包多） | 授权与权益 |
|---|---|---|---|
| **Early Bird 早鸟买断** | **\$9.9**（首发限前 200 席 / 48h） | **¥39** | 2 台 Mac 激活，v1.x 全版本免费更新 |
| **Pro 个人买断（标准）** | **\$14.9** | **¥68** | 2 台 Mac 激活，v1.x 全版本免费更新，支持换机反激活 |
| **Pro Studio（多机/团队）** | **\$29** | **¥138** | 5 台 Mac 激活 |
| **创作者赞助档（可选）** | **\$39** | **¥128** | 含 Studio 权益 + 官网致谢墙 + 优先许愿新名峰 |

*后续可探讨的备选调整项（待定）*：
1. 是否提供「纯 Pro 付费买断（7 天全功能免费试用 + 到期转 Free 或锁定）」替代永久 Free 模式；
2. 买断包含「1 年更新（之后可永久使用旧版）」还是「v1.x 全周期更新」。

---

## 5. 分发渠道与 GTM 增长矩阵

| 优先级 | 渠道 | 核心定位 | 落地动作 |
|---|---|---|---|
| **P0** | **独立官网单页（`goldentoken.*`）** | 品牌主阵地 + 支付转化中枢 | 托管于 Cloudflare Pages（免费）；首屏放 60fps「日照金山 → 极夜空山 / 液态玻璃 / 唐卡」动效演示 + 一键下载 `.dmg` + `brew` 命令 + Buy Pro 按钮。 |
| **P0** | **公开纯二进制 Release + 自建 Homebrew Tap** | 开发者主安装管道 | `brew install --cask jacolee17/tap/goldentoken`；Star/装机达标后提 PR 进官方 `homebrew-cask`。 |
| **P0** | **Lemon Squeezy + 爱发电/面包多** | Day 1 全球收款与发码 | Lemon Squeezy 作海外 MoR 自动代扣全球 VAT 并提供原生 License Key API；爱发电/面包多承接国内微信/支付宝自动发货。 |
| **P1** | **高传播视觉社区冷启动** | 零广告费精准拉新 | **国内**：小红书（15 秒桌搭与唐卡/液态玻璃实录）、V2EX「分享创造」、即刻、少数派、B 站；**海外**：X（Build in Public 动图）、Reddit（`r/macapps`、`r/ClaudeCode`、`r/codex`、`r/google_antigravity`）、Product Hunt（配合早鸟价冲榜）。 |
| **P2** | **AI Agent 插件生态** | 利用 `--flavor` 专版低成本截流 | 基于 [MARKETPLACE_ARCHITECTURE.md](./MARKETPLACE_ARCHITECTURE.md)，将轻量 `statusLine` 桥接器上架 Claude Code 插件市场 / Awesome Claude Code / Awesome Codex / WorkBuddy 生态，引导一键安装 `GoldenToken`。 |
| **P2** | **Setapp & macOS 目录站** | 欧美高净值长尾增量 | 公证稳定后提交 **Setapp**、MacMenuBar.app、MacUpdate。 |

---

## 6. 商业化前必改工程清单（在新建私有仓执行）

对照当前公开仓库代码（[`build.sh`](../Scripts/build.sh)、[`package_release.sh`](../Scripts/package_release.sh)、[`Models.swift`](../Sources/Models.swift)），在私有仓完成 Day 1 上线前必须落地以下 **7 项工程任务**：

1. **私有商业仓初始化（零覆盖原仓）**：创建独立私有仓库并导入当前代码基线，彻底断开对现有 `GoldenMountainToken` 仓的 push 关联。
2. **品牌与标识符去 `FSD` 重构**：将 [`build.sh`](../Scripts/build.sh) 与源码中的所有 `AntigravityFSD`、`FSD`、`com.antigravity.fsd.dial`、`agy-fsd-dial` 替换为 **GoldenToken** / `com.goldentoken.app` / `~/.config/goldentoken/`（同时保留旧目录只读迁移兼容）。
3. **纯净发布模式（`--clean`）**：重构 [`package_release.sh`](../Scripts/package_release.sh)，彻底剥离 `source_backup/`，禁止读取构建机 `$HOME` 下的个人 `config.json`，输出纯净脱敏的 `.dmg` 安装镜像。
4. **Apple Developer ID 签名 + 公证 + Sparkle 2**：接入 Apple Developer Program（\$99/年），实现 `codesign`（Hardened Runtime）+ `xcrun notarytool` 公证 + `stapler` 装订 + **Sparkle 2**（EdDSA 自动更新），消灭 Gatekeeper 警告弹窗。
5. **中英双语本地化（`zh-Hans` / `en`）**：抽离 [`Models.swift`](../Sources/Models.swift) 与 HUD 面板中的所有中文硬编码字符串，确保海外英文系统原生显示地道英文（**算力群峰** / **GoldenToken** 自动适配语言）。
6. **轻量离线优先 License 激活模块**：对接 Lemon Squeezy License API（兼容爱发电兑换码映射），首次激活校验并加密写入 macOS Keychain，支持离线长期运行与换机反激活，在 UI 中挂载 Free/Pro 权益闸口与升级弹窗。
7. **GitHub Actions 全自动发布流水线**：在私有仓配置 `macos-15` Runner，推送 `v*` Tag 自动编译、签名、公证、制作 `.dmg`、推送纯二进制到公开下载源、更新 `appcast.xml` 与 `homebrew-tap` Cask。

---

## 7. Day 1 即收费的三阶段执行路线图

```mermaid
flowchart TD
    P0["Phase 0: 私有仓建基与商业化就绪 (Day -14 ~ Day -1, 投入 ~\$111)"]
    P1["Phase 1: Day 1 首发即收费与冷启动 (Week 1 ~ Week 4)"]
    P2["Phase 2: 生态扩量与 Setapp 复利增长 (Month 2 ~ Month 6)"]

    P0 -->|"公证 .dmg + License 闭环 + 官网支付跑通"| P1
    P1 -->|"首月 100+ 付费 / 回本 10x+ / 确定最终定价"| P2
```

### Phase 0：私有仓建基与商业化就绪（约 2 周 · 固定投入 ~\$111）
- 开通 Apple Developer（\$99/年）+ 购置 `GoldenToken` 域名（~\$12/年）+ 开通 Lemon Squeezy 与爱发电商品页；
- 建立私有商业仓，完成第 6 节全部 7 项工程改造（去 `FSD`、双语、公证 `.dmg`、Sparkle、License 闸口、自动发布）；
- 部署独立官网单页并录制 3 条 15 秒高清动效素材（央迈勇日照进程、液态玻璃滑块、藏式唐卡）。

### Phase 1：Day 1 首发即变现（第 1 个月）
- **Day 1 同步发布**：官网 + 公开纯二进制 Release + `brew install --cask jacolee17/tap/goldentoken` + Lemon Squeezy / 爱发电早鸟买断同步上线；
- **多社区集中引爆**：Product Hunt（48h 早鸟价）、小红书（桌搭/唐卡/液态玻璃短视频）、V2EX、即刻、少数派、X、Reddit（`r/macapps`、`r/ClaudeCode`、`r/codex`）；
- **目标 KPI**：首月下载 ≥ 2,500，Free → Pro 转化率 3%–6%，付费人数 100–200 人，首月净收入 **\$1,000–\$2,500**（上线即覆盖全年成本 10 倍以上），并根据首月数据最终锁定定价与权益边界。

### Phase 2：生态扩量与复利增长（第 2–6 个月）
- 提 PR 进入官方 `homebrew-cask`；
- 在 Claude Code / WorkBuddy / Codex 社区发布轻量 `statusLine` 插件包（利用 `--flavor` 导流）；
- 申请入驻 **Setapp** 获取欧美订阅被动分成；
- 持续迭代新数据源（Cursor / Copilot / Windsurf）与新世界名峰（南迦巴瓦、四姑娘山、多洛米蒂等），上线「一键生成桌搭日照分享卡」驱动自然裂变。

---

## 8. 成本结构与 6 个月财务测算（按暂定草案）

### 8.1 固定成本（极轻资产）
- Apple Developer Program：**\$99 / 年**
- 独立域名：**~\$12 / 年**
- Cloudflare Pages / GitHub Releases / R2 免费额度：**\$0**
- 支付通道固定月费：**\$0**（Lemon Squeezy 5% + \$0.50/笔；爱发电 ~6%/笔）
- **合计固定年成本约 \$111**，卖出约 **11 份 Pro** 即可完全回本。

### 8.2 6 个月营收情景预测（按混合均价 \$11.5、扣通道费后净单价 ~\$10.6 测算）

| 情景 | 6 个月累计下载 | Free→Pro 转化率 | 付费人数 | 直售净收入 | Setapp 分成（后 3 月） | 6 个月总净利 |
|---|---|---|---|---|---|---|
| **保守情景** | 3,000 | 3.0% | 90 | \$954 | \$0 | **~\$843** |
| **基准情景（目标）** | 12,000 | 4.5% | 540 | \$5,724 | \$900 | **~\$6,513** |
| **乐观情景（爆款出圈）** | 35,000 | 5.5% | 1,925 | \$20,405 | \$3,500 | **~\$23,794** |

---

## 9. 核心风险与预案

| 风险 | 应对方案 |
|---|---|
| **第三方 Agent 协议升级失效** | Provider 独立时间戳隔离容错 + 采集脚本开源便于社区协作 + Sparkle 2 快速推送热修复版本。 |
| **隐私安全质疑** | 官网明示「0 遥测、无端口监听、修改前自动 `.bak` 备份、采集脚本完全开源可审计」。 |
| **盗版与破解** | 采用温和在线激活 + 本地 Keychain 缓存，不搞伤及正版体验的重 DRM；靠高频新名峰与新 Agent 适配赢取正版转化。 |
| **单人排障客服负担** | 应用内提供「一键导出脱敏诊断信息（`connect-agents.py --status`）」按钮，大幅降低排障沟通成本。 |
