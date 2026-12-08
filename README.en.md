# GoldenMountainToken · Alpenglow Desktop Peaks (macOS Multi-Agent Quota Widget)

[简体中文](README.md) | [繁體中文](README.zh-Hant.md) | **English**

A pure native **Swift 6 + SwiftUI + AppKit** macOS desktop widget for monitoring **AI Agent quota balances** — supporting **Antigravity / Claude Code / Codex / Grok / WorkBuddy** with unified sync and one-click switching.

Maps your AI quota (`5H` sprint quota / `1W` weekly pool) onto sunlit snow-capped peaks: **at 100% full quota, golden alpenglow illuminates the summit; as quota drains, the sunlight recedes down the ridge until 0% reveals a starlit polar-night silhouette**.

---

## Visual Previews

### Boyongcuo View · Jambeyang (Photorealistic Alpenglow / Twilight / Polar Night / Tibetan Thangka)
![Boyongcuo Jambeyang](docs/previews/gallery_yangmaiyong_boyongcuo.png)

### Native macOS 26/27 Hardware Liquid Glass (0% Ultra-Clear ↔ 100% Frosted Crossfade)
![Native macOS Liquid Glass](docs/previews/gallery_D_glass_opacity.png)

### Eleven World-Famous Peaks × Tibetan Thangka / Sculpted Glass / Eastern Shan-Shui Mix
![Famous Peaks Mix](docs/previews/gallery_5_famous_peaks_mix.png)
![Tibetan Thangka Preset](docs/previews/gallery_preset_E_thangka.png)

---

## Core Features

| Feature | Details |
|---|---|
| **Multi-Language UI (简体 / 繁體 / English)** | Built-in **Simplified Chinese, Traditional Chinese & English** localization (`Sources/Localization.swift`). Automatically follows macOS system language by default, and supports instant live switching (**Auto / 简体 / 繁體 / EN**) from the expanded HUD footer or the top menu bar — plus optional `--lang zh\|zh-Hant\|en` CLI launch flag. |
| **Multi-Agent Platform Switching** | Built-in **`AGENT PLATFORM`** switcher in the expanded HUD + **macOS menu bar submenu**, supporting **All Platforms / Antigravity (AGY) / Claude Code / Codex / Grok / WorkBuddy** with live status dots. Place multiple peaks on your desktop, each bound to a different agent pool. |
| **One-Click Auto-Connect (0-Token)** | Click **Auto-Connect** ([`connect-agents.py`](Scripts/connect-agents.py)) in the HUD or menu bar to scan installed `CodexBar` / `usage-cli` / `Claude Code` / `Codex` / `WorkBuddy` / `agy` CLIs, safely attach `statusLine` hooks without overwriting custom hooks (creates `.gmt.bak` backup), and inherit macOS system proxy settings (`scutil --proxy`). |
| **11 World-Famous Peaks** | **Meili Snow Mtn** (Kawagarbo `6740m`), **Mt. Fuji** (`3776m`), **Mt. Everest** (North Face `8849m`), **Matterhorn** (`4478m`), **Mt. Gongga** (East Face `7556m`), **Jambeyang** (Boyongcuo `5958m`), **King's Peak** (Phola Kyung `6530m` · signature pink-gold alpenglow), **Chomo Lonzo** (Tsho Shurima 3-peak mirror lake `7804m`), **Tsho Shurima** (Himalaya East 100° panoramic mirror `4980m`), **Zhudong Co** (Everest Kangshung East Face & Lhotse mirror `8848m`), and **Mt. Genyen** (Zeba Lone Tree 3-dome ice cap `6175m`) — each with 4-layer pixel-aligned RGBA textures and hand-crafted faceted vector ridges. |
| **5 Curated Presets × 4-Axis Mix** | `A Sculpt` / `B Photo` / `C Ink` / `D Glass` (native `NSGlassEffectView` `.clear ↔ .regular` continuous crossfade, graceful fallback on macOS 14–15) / `E Thangka` (Gold Thangka → 0% Black-Gold Nag-thang). Freely mix Frame, Style, Empty Peak, and Sky accents. |
| **macOS 14–27+ Native Compatibility** | Bypasses macOS 27 SDK `@State` macro plugin requirements so standalone Command Line Tools compile without full Xcode; includes native-first window drag fallback for macOS 27 `NSHostingView`. |
| **Zero-Mosaic Analytical Shadows** | 64-bit analytical SDF + dual-layer `erfc` Gaussian kernels + Interleaved Gradient Noise (IGN) sub-LSB dithering eliminate SwiftUI transparent-window shadow mosaic and banding, keeping 0% Liquid Glass crystal-clear inside. |
| **Cybernetic Control State Machine** | Asymmetric fast-brake / slow-release damping control law (`QuotaEngine.swift`) with per-provider freshness tracking so an idle agent never puts other peaks to sleep. |

---

## Multi-Agent Data Channels

| Platform | Automatic Data Channel | Notes |
|---|---|---|
| **Antigravity (AGY)** | Official `agy` CLI `statusLine` stream (compatible with `< 2.34` desktop) | Run `agy` in Terminal once for Google OAuth sign-in; automatically inherits macOS system proxy and displays `AI CREDITS` balance when AGY is active. |
| **Claude Code** | Official `statusLine` Hook (`~/.claude/settings.json`) / `CodexBar` / `usage-cli` | Click **Auto-Connect** to attach automatically and read `rate_limits.five_hour` & `seven_day`. |
| **Codex** | Direct local rollout log reader (`~/.codex/sessions/**/rollout-*.jsonl`) / `CodexBar` | Zero-network, zero-login reading of `5h/7d` limits directly from local logs. |
| **Grok** | `CodexBar` (`codexbar usage --provider grok --format json`) / `usage-cli` | Automatically merged once `CodexBar` is installed and enabled. |
| **WorkBuddy (Tencent CodeBuddy Code)** | Official `statusLine` Hook (`~/.codebuddy/settings.json`) | Click **Auto-Connect** to attach automatically; supports `rate_limits`/`quota` with session context fallback. |

See [`docs/MARKETPLACE_ARCHITECTURE.md`](docs/MARKETPLACE_ARCHITECTURE.md) for protocol and marketplace distribution details.

---

## Quick Build & Install

Requirements: Apple Silicon Mac (`arm64`), macOS 14.0–27+ (native hardware Liquid Glass enabled automatically on macOS 26/27), Xcode Command Line Tools (`swiftc`).

```bash
git clone https://github.com/jacolee17/GoldenMountainToken.git
cd GoldenMountainToken

# 1. Build, package, and install (sets up login auto-start + 90s background sync + auto-connects local agents)
./Scripts/package_release.sh
./dist/AntigravityAlpenglow-macOS/install.sh
```

### Build Platform-Specific Editions (Marketplace Flavors)

```bash
./Scripts/package_release.sh                      # Universal Multi-Agent Edition (default)
./Scripts/package_release.sh --flavor antigravity # Antigravity Edition
./Scripts/package_release.sh --flavor claude      # Claude Code Edition
./Scripts/package_release.sh --flavor codex       # Codex Edition
./Scripts/package_release.sh --flavor workbuddy   # WorkBuddy Edition
./Scripts/package_release.sh --flavor grok        # Grok Edition

# Override the built-in Vercel GitHub Issue relay endpoint (optional; built-in default works out of the box)
./Scripts/package_release.sh --feedback-endpoint https://<your-project>.vercel.app/api/feedback
```

Unzip the generated `dist/*.zip` on another Mac and double-click **`Install.command`** (or run `./install.sh`) to automatically:
1. Install `AntigravityFSD.app` into `/Applications/`, strip quarantine flags, and ad-hoc sign;
2. Deploy multi-agent hub scripts into `~/.config/agy-fsd-dial/` and run `connect-agents.py --apply`;
3. Register login auto-start and 90-second 0-token background sync `LaunchAgent`s and launch the widget immediately.

---

## Project Structure

```text
GoldenMountainToken/
├── Sources/
│   ├── Localization.swift            # Trilingual (简体中文 / 繁體中文 / English) runtime localization
│   ├── Models.swift                  # 11 Peaks / Multi-Platform Flavors / Multi-schema quota parser & config
│   ├── QuotaEngine.swift             # Asymmetric damping control law & local JSONL event logger
│   ├── DialViewModel.swift           # Multi-widget state hub, platform & language switcher, file watcher
│   ├── MountainPeakGeometry.swift    # 11 hand-crafted faceted vector peak silhouettes, sacred mirror lakes, glacier & Genyen Lone Tree
│   ├── MountainThemePalette.swift    # Continuous 0% Polar Night -> 50% Dusk -> 100% Alpenglow (incl. pink-gold King's Peak)
│   ├── MountainViews.swift           # Photo/Vector/Liquid Glass/Thangka renderers, 64-bit SDF shadows
│   ├── ExpandedHUDView.swift         # Daylight-synced control cockpit (Platform, Mix Studio, Language)
│   ├── FeedbackView.swift            # Native in-app feedback sheet (one-click GitHub Issue submission, no redirects)
│   ├── DesktopWindowController.swift # Non-activating desktop NSPanel, macOS 27 drag fallback & menu bar
│   └── AppMain.swift                 # App entry point, single-instance lock, --lang override & preview renderer
├── Resources/                        # 11 Famous Peaks 4-layer RGBA textures + peaks_meta.json
├── api/
│   └── feedback.js                   # Vercel Serverless relay (creates GitHub Issues without client tokens)
├── Scripts/
│   ├── build.sh                      # Native swiftc build (--flavor / --feedback-endpoint) + .app + ad-hoc signing
│   ├── package_release.sh            # Trilingual universal / platform-edition release packager
│   ├── agent-hub-sync.py             # Unified multi-agent quota aggregator with system proxy inheritance
│   ├── agent-statusline-bridge.py    # Universal statusLine stdin bridge (AGY / Claude Code / WorkBuddy)
│   ├── connect-agents.py             # One-click non-intrusive agent scanner & hook installer
│   ├── agy-live-sync.py              # Backwards-compatible sync entry point
│   ├── agy-statusline-bridge.sh      # Backwards-compatible Antigravity statusLine wrapper
│   └── prepare_mountain_assets.py    # 4-layer RGBA mountain cutout & ridge extraction pipeline
└── docs/
    ├── MARKETPLACE_ARCHITECTURE.md   # Multi-platform protocol & marketplace architecture
    └── previews/                     # High-DPI preview gallery
```

## Common CLI Commands

```bash
# Inspect detected local agents and hook status
/usr/bin/python3 ./Scripts/connect-agents.py --status

# Run one-click auto-connect and sync immediately
/usr/bin/python3 ./Scripts/connect-agents.py --apply

# Launch the app forced to English, Simplified Chinese, or Traditional Chinese
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang en
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang zh
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang zh-Hant

# Run offline control-law regression experiments
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --run-experiment ./artifacts/exp_check

# Render offscreen HD preview gallery (supports --lang en / --lang zh)
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang en --render-previews ./artifacts/previews
```
