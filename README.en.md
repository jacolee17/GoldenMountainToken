# GoldenMountainToken · Alpenglow Desktop Peaks (macOS Multi-Agent Quota Widget)

[简体中文](README.md) | [繁體中文](README.zh-Hant.md) | **English**

A pure native **Swift 6 + SwiftUI + AppKit** macOS desktop art widget for monitoring **AI Agent quota balances** — supporting **Antigravity / Claude Code / Codex / Grok / WorkBuddy** with unified sync, per-mountain platform binding, and one-click switching.

Maps your AI quota (`5H` sprint quota / `1W` weekly pool) onto sunlit snow-capped peaks: **at 100% full quota, golden alpenglow illuminates the summit and alpine mirror lakes; as quota drains, sunlight recedes along the ridge until 0% reveals a starlit polar-night peak beneath the real astronomical lunar phase**.

---

## Visual Gallery (Tall Card Edition)

### 8 Curated Art Styles × 11 World-Famous Peaks (Tall Card · `A Photo` → `H Prism Monet`)
![8 Curated Art Styles](docs/previews/gallery_8_art_styles.png)

### Blown-Crystal Prism Monet (Refraction / Reflection / Translucency) × Qi Baishi Ink-and-Color × Real Astronomical Moon
![Optical Glass & Qi Baishi Showcase](docs/previews/gallery_optics_showcase.png)

### 11 World-Famous Peaks Panorama (Tall Card · Pink-Gold King's Peak, Sacred Alpine Mirror Lakes & Genyen Lone Tree)
![11 World-Famous Peaks](docs/previews/gallery_11_famous_peaks.png)

### macOS 27 Golden Gate · Full 100 → 0 Lighting Progression (All 8 Art Styles × 5 Peaks)
> Wallpaper: **macOS 27 Golden Gate Sunset** · Every peak (**King's Peak / Yangmaiyong / Mt. Genyen / Mt. Gongga / Matterhorn**) renders its own complete `100% → 75% → 50% → 25% → 0%` progression · **C Glass `21/33/23`** · **H Prism Monet `37/57/10`**

#### A Photo · Photorealistic Alpenglow
![A Photo 100→0](docs/previews/golden_gate_100_to_0_A_photo.jpg)

#### B Monet · Impressionist × Liquid Glass
![B Monet 100→0](docs/previews/golden_gate_100_to_0_B_monet.jpg)

#### C Glass · Native Liquid Glass (`21/33/23`)
![C Glass 21/33/23 100→0](docs/previews/golden_gate_100_to_0_C_glass.jpg)

#### D Thangka · Karma Gadri Fractal
![D Thangka 100→0](docs/previews/golden_gate_100_to_0_D_thangka.jpg)

#### E Ukiyo-e · Hokusai Fractal Print
![E Ukiyo-e 100→0](docs/previews/golden_gate_100_to_0_E_ukiyoe.jpg)

#### F Qi Baishi · Qi Baishi Xieyi Scroll
![F Qi Baishi 100→0](docs/previews/golden_gate_100_to_0_F_inkwash.jpg)

#### G Gongbi · Song Mineral Silk
![G Gongbi 100→0](docs/previews/golden_gate_100_to_0_G_gongbi.jpg)

#### H Prism Monet · Blown-Crystal Prism (`37/57/10`)
![H Prism Monet 37/57/10 100→0](docs/previews/golden_gate_100_to_0_H_prism.jpg)

---

## 8 Curated Art Styles (`A`–`H` Presets × Orthogonal Mix Studio)

| Preset | Visual & Optical Craft |
|---|---|
| **`A Photo`** | 4-layer pixel-aligned photorealistic RGBA mountain assets (`golden` / `cold` / `void` / `ridge`) with physical sunrise terminator, symmetrical mirror-lake reflections, signature pink-gold alpenglow on King's Peak, and Genyen Lone Tree meadow lighting. |
| **`B Monet`** | Claude Monet Impressionist broken-color impasto (Giverny / Rouen palette) layered with native macOS hardware Liquid Glass for luminous periwinkle twilight and sunlit dawn atmosphere. |
| **`C Glass`** | Pure Control-Center-style native macOS 26/27 **Hardware Liquid Glass** (`NSGlassEffectView` `.clear ↔ .regular` seamless crossfade; graceful fallback on macOS 14–15) with **triple optical sliders** (`Frost` / `Refraction` / `Darkness`). Uses a 5-pass **Vibrant carved-glass depth engine** to sculpt three purposeful spatial tiers — **authentic smoothed primary skyline + descending geological summit arêtes + overlapping foreground ridge sweeps with soft receding depth veils** (plus subtle inverted skyline reflection echoes on mirror-lake peaks) — delivering true 3D alpine depth with zero clutter. |
| **`D Thangka`** | Karma Gadri Tibetan mineral-pigment paintings fused with traditional fractal filigree & cloud swirls: pure halo-free deep royal lapis sky, hand-drawn antique-gold Tibetan ruyi-scroll filigree along gilded ridges and malachite slopes, and multi-scale recursive auspicious cloud curls (with shoreline wave curls framing mirror-lake peaks), driven by real-time Daylight → Azurite Twilight → Nag-thang Black-Gold relighting inside a double antique-gold frame. |
| **`E Ukiyo-e`** | Hokusai-inspired Edo woodblock fractal prints (Prussian blue zenith, persimmon `Bokashi` horizon, sheer woodblock frame & Washi fiber) paired with real-time sunrise and lunar relighting. |
| **`F Qi Baishi`** | **Master Qi Baishi (*Twelve Screens of Landscape* / *Borrowed Mountain Album*)** bold Xieyi ink-and-color scrolls — simplified flat Flower-Blue (`花青`), Burnt Ochre (`赭石`), and Cinnabar (`朱砂`) washes carved with blunt pitch-black seal-script dry-brush strokes (`焦墨飞白`), vast untouched Xuan paper (`大留白`), blunt pines & moss dots, minimalist skiff/lone pine, pigment-preserving Dawn → Moonlit Night relighting, and a vertical vermilion scholar seal. |
| **`G Gongbi`** | Imperial Song Dynasty mineral blue-green silk painting (`青绿金碧工笔`) featuring azurite & malachite pigments, 24K mud-gold dawn glaze, and antique silk texture. |
| **`H Prism Monet`** | Ultra-Impressionist late-Monet impasto driven by a **per-pixel blown-crystal stained-glass optical engine**: convex lenslet brushstroke normals, Snell/Cauchy R/G/B chromatic dispersion, high-translucency Beer-Lambert crystal alpha (`0.38..0.98`, transmitting live desktop wallpaper directly through colored glass facets while specular crests lift cleanly to `0.98`), all-mode internal TIR jewel caustics, dual counter-curved Fresnel mirror reflections, and real-time 3-band dispersion & caustic spill onto surrounding Liquid Glass. |

> Freely combine any style with **3 Frame Shapes** (`Squircle` / `Circle` / `Tall Card`), **3 Empty-Peak Modes** (`Frosted` / `Wireframe` / `Obsidian`), and **3 Celestial Accents** (`Starry Sky` / `Sun & Moon` / `Minimal`).

---

## Core Features

| Feature | Details |
|---|---|
| **11 World-Famous Peaks · 111 Bespoke RGBA Assets** | **Meili Snow Mtn** (Kawagarbo `6740m`), **Mt. Fuji** (`3776m`), **Mt. Everest** (North Face `8849m`), **Matterhorn** (`4478m`), **Mt. Gongga** (Minya Konka `7556m`), **Jambeyang** (Boyongcuo `5958m`), **King's Peak** (Phola Kyung `6530m` · signature pink-gold alpenglow), **Chomo Lonzo** (Tsho Shurima 3-peak mirror lake `7804m`), **Tsho Shurima** (Himalaya East panorama mirror `4980m`), **Zhudong Co** (Everest Kangshung East Face mirror `8848m`), and **Mt. Genyen** (Zeba Lone Tree `6175m`). |
| **Real Astronomical Lunar Phase** | Built-in `LunarEphemeris` computes exact real-time waxing/waning phase silhouette and sky arc position with high-resolution procedural lunar maria texture and soft corona. |
| **Per-Widget Independent Platform Binding** | Place multiple mountains on your desktop — switching **`AGENT PLATFORM`** on one mountain affects only that widget without changing other peaks; accessible from both the expanded HUD and the top menu bar with live green status dots. |
| **Push & Silent In-Place Auto-Update** | Built-in background update polling and push-release pipeline ([`UpdateManager.swift`](Sources/UpdateManager.swift), [`push_update.sh`](Scripts/push_update.sh)): when a new release is pushed, every desktop mountain surfaces a centered pure SwiftUI Liquid Glass **Update** pill; clicking one grays out and locks sibling peaks, silently downloads and installs in the background, and relaunches every peak at its exact original desktop coordinates. |
| **Sky-Harmonic Adaptive Typography** | `5h` / `1w` prefix tags dynamically harmonize with the upper sky hue across painted styles and switch to crisp translucent crystal tinting on Liquid Glass & Prism Monet. |
| **One-Click Auto-Connect (0-Token)** | Click **Auto-Connect** ([`connect-agents.py`](Scripts/connect-agents.py)) to scan installed `CodexBar` / `usage-cli` / `Claude Code` / `Codex` / `WorkBuddy` / `agy` CLIs, safely attach `statusLine` hooks without overwriting custom hooks (creates `.gmt.bak` backup), inherit macOS system proxy settings (`scutil --proxy`), and preserve up to 7-day cached quota resilience. |
| **Trilingual UI (简体 / 繁體 / English)** | Complete runtime localization ([`Localization.swift`](Sources/Localization.swift)) that follows macOS system language by default and switches live (**Auto / 简体 / 繁體 / EN**) without restart, plus `--lang zh\|zh-Hant\|en` CLI launch flags. |
| **macOS 14–27+ Compatibility & Low Idle Footprint** | Bypasses macOS 27 SDK `@State` macro plugin requirements so standalone Command Line Tools compile without full Xcode; features 64-bit analytical SDF + `erfc` + IGN zero-mosaic shadows, adaptive `TimelineView` throttling, static glass pass caching, coalesced file watching, and lazy `NSMenu` construction. |
| **Cybernetic Control State Machine** | Asymmetric fast-brake / slow-release damping control law ([`QuotaEngine.swift`](Sources/QuotaEngine.swift)) with per-provider freshness tracking so an idle agent never puts other peaks to sleep. |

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

# Build, package, and install (sets up login auto-start + 90s background sync + auto-connects local agents)
./Scripts/package_release.sh
./dist/AntigravityAlpenglow-macOS/install.sh
```

### One-Line Pull & Update (zsh, auto-inherits macOS system proxy)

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
│   ├── Models.swift                  # 11 Peaks / 8 Art Styles / per-widget platform & quota parser
│   ├── QuotaEngine.swift             # Asymmetric damping control law & local JSONL event logger
│   ├── DialViewModel.swift           # Multi-widget state hub, independent platform & language switcher, coalesced watcher
│   ├── MountainPeakGeometry.swift    # 11 peak silhouettes, sacred mirror lakes, carved glass traces & Genyen Lone Tree
│   ├── MountainThemePalette.swift    # 8-style continuous palettes, Thangka/Qi Baishi relight & Prism Monet optical glass engine
│   ├── MountainViews.swift           # Photo/Monet/Liquid Glass/Thangka/Ukiyo-e/Qi Baishi/Gongbi/Prism renderers, lunar phase & SDF shadows
│   ├── ExpandedHUDView.swift         # Daylight-synced control cockpit (Platform, 8-style Mix Studio, 3-axis Glass sliders)
│   ├── UpdateManager.swift           # Background auto-update poller, multi-peak lock & silent in-place installer
│   ├── UpdateView.swift              # Centered pure SwiftUI Liquid Glass "Update" pill & live progress UI
│   ├── FeedbackView.swift            # Native in-app feedback sheet (one-click GitHub Issue submission, no redirects)
│   ├── DesktopWindowController.swift # Non-activating desktop NSPanel, origin snapshot restore, macOS 27 drag fallback & lazy menu bar
│   └── AppMain.swift                 # App entry point, single-instance lock, --lang override & Tall Card gallery renderer
├── Resources/                        # 111 bespoke RGBA artworks (11 peaks × 4 photo layers + 6 art bases incl. Fractal Thangka) + peaks_meta.json
├── api/
│   ├── feedback.js                   # Vercel Serverless relay (creates GitHub Issues without client tokens)
│   └── update.js                     # Vercel Serverless push-update manifest & release relay endpoint
├── public/
│   └── update-manifest.json          # Push-update manifest (version, trilingual release notes & asset metadata)
├── Scripts/
│   ├── build.sh                      # Native swiftc build (--flavor / --feedback-endpoint) + .app + ad-hoc signing
│   ├── package_release.sh            # Trilingual universal / platform-edition release packager
│   ├── push_update.sh                # One-command release pusher (supports local preview & live push)
│   ├── render_readme_previews.sh     # Native macOS SwiftUI Tall Card README gallery renderer over scenic wallpapers
│   ├── fetch_macos_scenic_wallpapers.py # Fetches and caches official Apple scenic macOS wallpapers for gallery backdrops
│   ├── agent-hub-sync.py             # Unified multi-agent quota aggregator with system proxy inheritance
│   ├── agent-statusline-bridge.py    # Universal statusLine stdin bridge (AGY / Claude Code / WorkBuddy)
│   ├── connect-agents.py             # One-click non-intrusive agent scanner & hook installer
│   ├── agy-live-sync.py              # Backwards-compatible sync entry point
│   ├── agy-statusline-bridge.sh      # Backwards-compatible Antigravity statusLine wrapper
│   └── prepare_mountain_assets.py    # 4-layer RGBA mountain cutout & ridge extraction pipeline
└── docs/
    ├── MARKETPLACE_ARCHITECTURE.md   # Multi-platform protocol & marketplace architecture
    └── previews/                     # High-DPI Tall Card visual preview gallery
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

# Render 100% authentic macOS SwiftUI README preview galleries directly into docs/previews/
./Scripts/render_readme_previews.sh

# Render full offscreen HD preview gallery (supports --lang en / --lang zh)
./build/AntigravityFSD.app/Contents/MacOS/AntigravityFSD --lang en --render-previews ./artifacts/previews
```
