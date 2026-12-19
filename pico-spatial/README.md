# GoldenMountainSpatial（日照金山 · PICO Space Pro / PICO OS 6）

本目录是 [GoldenMountainToken](../) 的 **PICO Space Pro（PICO OS 6）** 原生空间应用骨架，采用 **PICO Spatial SDK 6.3.4（Kotlin + Spatial UI + ECS + ShaderGraphMaterial）**。

---

## 核心特性与已定案架构

1. **Shared Space 常态卡片**（`Volumetric WindowContainer`）
   - 默认启动为体积窗口卡片（[PeakCardWindow.kt](app/src/main/java/com/jacolee/goldenmountain/spatial/ui/PeakCardWindow.kt)），复用仓库根目录 `../Resources/` 的 **11 座名峰 × 110 张对齐 RGBA PNG**（通过 `scripts/sync_assets.sh` 同步，不重复提交进 git）。
   - 支持 **8 大画风（A 实景 → H 琉璃莫奈）**、**3 种外框**、**`5H`/`1W` 切换** 与 **「快刹慢松」非对称阻尼**（[QuotaEngine.kt](app/src/main/java/com/jacolee/goldenmountain/spatial/data/QuotaEngine.kt)）。
2. **Full Space 沉浸模式 + 羽化 Portal + 2.5D 弧面多层穹顶**
   - 点击 **「沉浸展开」** 打开 `Stage`（`Progressive` 沉浸度 `0 → 100`），同时保留悬浮控制面板（[ImmersiveHudPanel.kt](app/src/main/java/com/jacolee/goldenmountain/spatial/ui/ImmersiveHudPanel.kt)）。
   - 针对官方限制 **「`OpacityControllerComponent` 对 `PortalMaterial` 不生效」**，采用：
     - `PortalComponent` + `PortalWorldComponent`（真视差窗口）
     - 前置环形网格 `FeatheredMistRim`（`ShaderGraphMaterial` 噪声径向羽化，配方见 [editor-asset/README.md](editor-asset/README.md)）
     - `ParticleComponent` 云雪粒子 + `AmbientAudioComponent` 高原风声
   - 第一版 Portal 内景观采用 **[`CurvedDomeGeometry`](app/src/main/java/com/jacolee/goldenmountain/spatial/spatial/CurvedDomeGeometry.kt)** 生成的 **4 层弧面视差穹顶**（`ridge` / `golden` / `cold` / `void`）。
3. **双层渐进增强玻璃（Tier 1 + Tier 2 VST）**
   - **Tier 1（默认 · 零权限 · 模拟器可用）**：`Modifier.backgroundMaterial()` + `Vibrant` 系统级毛玻璃模糊真实 VST + `SceneCaptureComponent` / `RenderTexture` 驱动 `ShaderGraphMaterial` 折射色散 + Stage VST-IBL 环境反射。
   - **Tier 2（真机可选 · SpatialML SecureMR）**：[SpatialMLVstGlassPipeline.kt](app/src/main/java/com/jacolee/goldenmountain/spatial/spatial/SpatialMLVstGlassPipeline.kt) 预留 `384×384` `RectifiedVstAccessOperator` 低频模糊色场管线（原始房间画面不出沙箱），由 `-PenableSpatialMlVst=true` 控制。
4. **数据通道（第一版默认 DEMO，预留 Mac 一键配对）**
   - 默认运行 [DemoQuotaSimulator.kt](app/src/main/java/com/jacolee/goldenmountain/spatial/data/DemoQuotaSimulator.kt)（含昼夜巡游 / 日照满额 / 暮色预警 / 黑曜极夜 4 种场景，覆盖 AGY / Claude Code / Codex / Grok / WorkBuddy 五大平台）。
   - 已内置 **[tools/pico-bridge-server.py](tools/pico-bridge-server.py)** 与 **[MacBridgeClient.kt](app/src/main/java/com/jacolee/goldenmountain/spatial/data/MacBridgeClient.kt)**（mDNS `_goldenmountain._tcp.` 自动发现 + 6 位配对码 + Bearer Token，绝不向头显传输任何 OAuth Token / API Key）。

---

## 在 Apple Silicon Mac 上用 `pico-cli` 启动

> PICO Emulator 与 PICO Spatial Editor 官方支持 **macOS 14+（M1 Pro 及以上）** 与 **Windows 10/11（≥8GB 显存）**，不支持 Linux。

```bash
cd pico-spatial

# 1. 安装与初始化 pico-cli（要求 Node.js >= 20）
npm install -g @picoxr/pico-cli
./scripts/pico_dev.sh setup
./scripts/pico_dev.sh configure

# 2. 同步 110 张山峰 RGBA 素材并构建 debug APK（默认 skipEditorAsset=true）
./scripts/pico_dev.sh build

# 3. 启动 PICO Emulator（或 USB/Wi-Fi 连接 PICO Space Pro 真机）
./scripts/pico_dev.sh emulator-start

# 4. 安装、启动并监控崩溃
./scripts/pico_dev.sh run
# 抓空间截图 / 性能采样
./scripts/pico_dev.sh screenshot ./shot.png
./scripts/pico_dev.sh perf
```

### 启用 Spatial Editor 材质包（`FeatheredMistRim` & `PrismMonetGlass`）
1. 运行 `./scripts/pico_dev.sh editor-start`，按 [editor-asset/README.md](editor-asset/README.md) 节点配方搭建两个 `ShaderGraphMaterial`。
2. 将 `gradle.properties` 中 `skipEditorAsset=true` 改为 `false`。
3. 重新构建并校验 `.bundle`：
   ```bash
   ./scripts/pico_dev.sh build
   ./scripts/pico_dev.sh verify-bundle
   ```

### 联调 Mac Bridge（可选，替代 DEMO）
```bash
# 演示数据测试配对流程
./scripts/pico_dev.sh bridge-demo

# 或读取 Mac 本机 agent-hub-sync.py 输出的 ~/.config/agy-fsd-dial/quota_snapshot.json
./scripts/pico_dev.sh bridge
```

---

## 在 Mac 上首次编译前需通过 `pico-dev-knowledge` MCP 核对的 `TODO(pico-sdk-verify)`

因当前云端 Linux 环境未安装 PICO Spatial SDK Maven 制品库与模拟器，以下 SDK 内部精确构造函数/参数签名已标注 `// TODO(pico-sdk-verify)`，在 Mac 上跑完 `pico-cli setup` 后让 AI Agent 查 `pico-dev-knowledge` MCP 一次性对齐即可：

- `GoldenMountainApplication.kt`：`launch(::mainApp)` 扩展函数包名。
- `Main.kt`：`WindowContainer(id, form)` 默认尺寸、`Stage` `StageStyle.Progressive` / `openStage` / `closeStage` 精确参数。
- `PortalStageScene.kt`：`PortalComponent`（6.2.8+ 自定义 clipping / crossing 平面）、`PortalWorldComponent`、`PortalCrossableComponent`、`RawMesh`、`ShaderGraphMaterial`、`DrawOrderGroupComponent`、`ParticleComponent`、`AmbientAudioComponent`。
- `PeakCardWindow.kt`：`Modifier.backgroundMaterial(...)`（6.2.8+ `highlight` 参数）与 `Vibrant.Dark`。
- `SpatialMLVstGlassPipeline.kt`：真机启用 `-PenableSpatialMlVst=true` 时接入 `SpatialMLInstance` / `SpatialMLSession` 并取消注释 `AndroidManifest.xml` 中 `CAMERA` 与 `SPATIAL_DATA` 权限。
