# `editor-asset` — PICO Spatial Editor 材质与场景包

本模块用于在 macOS / Windows 上通过 **PICO Spatial Editor 6.3.x** 制作并打包 `editor-asset.bundle`，供 `app` 模块通过 `asset://editor-asset.bundle` 加载。

在尚未安装 Spatial Editor 的环境中（例如 Linux CI），`gradle.properties` 默认设置 `skipEditorAsset=true`，会跳过本模块编译，`app` 将自动使用程序化材质回退渲染。

## 在 Mac 上启用

1. 用 `pico-cli editor install -y` 安装 Spatial Editor 6.3.x。
2. 启动可视化编辑器：
   ```bash
   pico-cli editor start --project editor-asset/src/main/res3d/GoldenMountain --no-headless
   ```
3. 将 `gradle.properties` 中的 `skipEditorAsset` 改为 `false`，然后构建：
   ```bash
   ./gradlew assembleDebug
   pico-cli app bundle verify app/build/outputs/apk/debug/app-debug.apk --expected-bundle assets/editor-asset.bundle
   ```

## 需在 Spatial Editor 中搭建的两个核心 `ShaderGraphMaterial`

### 1. `FeatheredMistRim`（羽化 Portal 雾环）
> 原因：官方已确认 `OpacityControllerComponent` 对 `PortalMaterial` 不生效，因此用一圈位于 Portal 开口前方（`DrawOrderGroupComponent` 排序靠前）的环形网格承载噪声羽化雾环。

推荐节点连线（节点名均来自 PICO Spatial Editor 官方文档）：
- `Texture Coordinates` → 减去 `(0.5, 0.5)` → `Magnitude`（得到径向距离 `r`）
- `Noise 2D` / `Fractal Noise 3D`（叠加 `Time * 0.08` 做缓慢流云扰动）→ `Remap` 至 `[-0.08, +0.08]`，加到 `r` 上
- 内缘渐变：`Smooth Step(edge0 = 0.28, edge1 = 0.36, x = r_warped)`
- 外缘羽化：`One Minus(Smooth Step(edge0 = 0.39, edge1 = 0.50, x = r_warped))`
- 两者相乘得到 `ringAlpha`；再与 `Fresnel Effect`（基于 `Camera Position` 与 `View Direction`）混合，斜视时边缘更柔和
- 暴露可调参数：`RimColor`（`Color3`，随画风/日照金山色温动态更新）、`ExpansionFade`（`Float`，展开至 Full Space 过程中由 `1.0 → 0.0`）
- 输出到 `Unlit Surface`（`Base Color = RimColor`, `Opacity = ringAlpha * ExpansionFade`）

### 2. `PrismMonetGlass`（琉璃莫奈 / 液态玻璃材质）
- `Normal Map`（或由画风笔触生成的凹凸法线贴图）→ 微透镜法线扰动
- `Refract`（分别使用 `IOR = 1.48 / 1.50 / 1.53` 模拟 Cauchy R/G/B 色散）采样 `SceneCaptureComponent` 输出的 `RenderTexture`（山体内部背景）
- Beer-Lambert 透射着色：`Multiply`（`Color3` 染色 × 指数衰减透明度）
- `Reflect` + `Fresnel Effect` 叠合真实房间 VST 驱动的 IBL 环境高光
- Tier 2 真机增强开关：接入 `SpatialML` 沙箱输出的低频模糊 VST 动态纹理作为 `BaseColorTexture` 漫透射色场
- 输出到 `PBR Surface`（`Roughness = 0.08..0.42` 对应磨砂雾度参数）
