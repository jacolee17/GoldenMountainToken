import SwiftUI
import AppKit

// macOS 27 SDK defines @State as a macro whose SwiftUIMacros plugin only ships with full Xcode.
// Aliasing the underlying property wrapper keeps builds working with standalone Command Line Tools
// across both older (macOS 14-26) and newer (macOS 27+) SDKs.
private typealias ViewState<Value> = SwiftUI.State<Value>

// MARK: - Unified Composable Mix-and-Match Mountain Widget View
// Supports ANY combination of:
//   7 Famous Peaks (Meili / Fuji / Everest / Matterhorn / Gongga / Jambeyang / King's Peak)
// × 3 Frame Shapes (Squircle / Circle / Tall Card)
// × 5 Render Styles (Sculpted Glass / Cinematic Photo / Eastern Shan-Shui / Pure Liquid Glass / Tibetan Thangka)
// × 3 Empty Upper Styles (Frosted Snow / Hollow Wireframe / Obsidian Void)
// × 3 Celestial Accents (Starry Sky / Sun & Moon / Minimal)
// × 2 Hero Metrics (5H Sprint / 1W Weekly)

struct ComposableMountainWidgetView: View {
    @ObservedObject var hub: TelemetryHub
    let widgetId: String
    var staticPhase: Double? = nil
    @ViewState private var isHovering = false

    var body: some View {
        let widget = hub.widgetConfig(for: widgetId)
        let dims = widget.style.frameShape.compactSize
        let size = CGSize(width: dims.width, height: dims.height)

        let shadowCornerRadius: CGFloat = (widget.style.frameShape == .circle) ? (size.width * 0.5) : (widget.style.frameShape == .squircle ? 40 : 32)
        let shadowStrength: Double = widget.style.renderStyle == .liquidGlass ? (0.48 + 0.42 * widget.style.glassOpacity) : 1.0

        Group {
            if let fixed = staticPhase {
                renderCard(widget: widget, phase: fixed)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { tl in
                    renderCard(widget: widget, phase: tl.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .overlay(hoverControlsOverlay(widget: widget))
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.18)) { isHovering = hovering }
        }
        .onTapGesture {
            hub.toggleExpanded(for: widgetId)
        }
        .background(
            RetinaSmoothShadowView(
                cardSize: size,
                cornerRadius: shadowCornerRadius,
                isCircle: widget.style.frameShape == .circle,
                strength: shadowStrength,
                padding: 46
            )
            .allowsHitTesting(false)
        )
    }

    @ViewBuilder
    private func renderCard(widget: WidgetInstanceConfig, phase: Double) -> some View {
        let tel = hub.telemetry(for: widgetId)
        let isLost = tel.driveState == .signalLost
        let frac = isLost ? 0.0 : hub.heroFraction(for: widgetId)
        let secFrac = isLost ? 0.0 : hub.secondaryFraction(for: widgetId)
        let tokens = MountainSkinTokens(style: widget.style, daylight: frac)
        let pct = TelemetryHub.formatDisplayPercent(frac)
        let groupCode = hub.activeGroup(for: widgetId)?.shortCode ?? "GEMINI"
        let resetStr = hub.activeResetCountdown(for: widgetId)
        let shape = widget.style.frameShape
        let isPreview = (staticPhase != nil)

        let shapeCornerRadius: CGFloat = (shape == .circle) ? 123 : (shape == .squircle ? 40 : 32)
        let content = ZStack {
            // 0. True macOS 26 Native NSGlassEffectView Hardware Liquid Glass Lens (Preset D!)
            if tokens.isPureLiquidGlass {
                LiquidGlassBackdropLayer(
                    isOffscreenPreview: isPreview,
                    daylight: frac,
                    glassOpacity: tokens.glassDensity,
                    cornerRadius: shapeCornerRadius
                )
            }

            // 1. Sky + Celestial Layer (shared across all shapes & peaks!)
            SkyAndCelestialLayer(
                style: widget.style,
                fraction: frac,
                tokens: tokens,
                phase: phase
            )

            // 2. Mountain Mask + Sunlight Fill Layer (Photo / Liquid Glass / Thangka / Vector Glass / Shan-Shui!)
            if widget.style.renderStyle == .cinematicPhoto {
                PhotorealisticMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            } else if widget.style.renderStyle == .liquidGlass {
                LiquidGlassMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    glassOpacity: tokens.glassDensity,
                    phase: phase
                )
            } else if widget.style.renderStyle == .thangka {
                ThangkaMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            } else {
                VectorMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            }

            // 3. Light-Blended Liquid Glass Hero Typography (Tap directly on "5h·99" to flip 5h <-> 1w!)
            HeroTypographyOverlay(
                widget: widget,
                fraction: frac,
                secondaryFraction: secFrac,
                percentText: isLost ? "--" : "\(pct)%",
                groupCode: groupCode,
                resetText: resetStr,
                sourceBadge: hub.config.sourceMode.badgeText,
                tokens: tokens,
                onToggleWindow: {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        hub.togglePrimaryWindow(for: widgetId)
                    }
                }
            )
        }

        let isLG = tokens.isPureLiquidGlass
        let isThangka = tokens.isThangka
        let thangkaGold = Color(red: 0.94, green: 0.78, blue: 0.38)

        switch shape {
        case .circle:
            content
                .clipShape(Circle())
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: isThangka
                                ? [thangkaGold.opacity(0.75), Color(red: 0.72, green: 0.48, blue: 0.18).opacity(0.45), thangkaGold.opacity(0.72)]
                                : (isLG
                                    ? [Color.white.opacity(0.68), Color.white.opacity(0.14), tokens.brightHighlight.opacity(frac < 0.05 ? 0.30 : 0.48), Color.white.opacity(0.38)]
                                    : [Color.white.opacity(0.32), Color.white.opacity(0.10), tokens.primaryAccent.opacity(frac < 0.05 ? 0.34 : 0.55), Color.white.opacity(0.12)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isThangka ? 1.8 : (isLG ? 1.6 : 2.1)
                    )
                )
                .overlay(
                    Circle()
                        .inset(by: isThangka ? 4.5 : 1.5)
                        .strokeBorder(isThangka ? thangkaGold.opacity(0.38) : Color.white.opacity(isLG ? 0.16 : 0.0), lineWidth: 0.7)
                )

        case .squircle:
            let rr = RoundedRectangle(cornerRadius: 40, style: .continuous)
            content
                .clipShape(rr)
                .overlay(
                    rr.strokeBorder(
                        LinearGradient(
                            colors: isThangka
                                ? [thangkaGold.opacity(0.75), Color(red: 0.70, green: 0.45, blue: 0.18).opacity(0.42), thangkaGold.opacity(0.68)]
                                : (isLG
                                    ? [Color.white.opacity(0.72), Color.white.opacity(0.16), tokens.brightHighlight.opacity(frac < 0.05 ? 0.24 : 0.42), Color.white.opacity(0.40)]
                                    : [Color.white.opacity(0.36), Color.white.opacity(0.10), tokens.primaryAccent.opacity(0.24), Color.white.opacity(0.14)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isThangka ? 1.6 : (isLG ? 1.5 : 1.25)
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: isThangka ? 35.5 : 38.5, style: .continuous)
                        .inset(by: isThangka ? 4.5 : 1.5)
                        .strokeBorder(isThangka ? thangkaGold.opacity(0.36) : Color.white.opacity(isLG ? 0.16 : 0.0), lineWidth: 0.7)
                )

        case .tallCard:
            let rr = RoundedRectangle(cornerRadius: 32, style: .continuous)
            content
                .clipShape(rr)
                .overlay(
                    rr.strokeBorder(
                        LinearGradient(
                            colors: isThangka
                                ? [thangkaGold.opacity(0.78), Color(red: 0.68, green: 0.44, blue: 0.18).opacity(0.42), thangkaGold.opacity(0.72)]
                                : (isLG
                                    ? [Color.white.opacity(0.70), Color.white.opacity(0.16), Color.white.opacity(0.38)]
                                    : [Color.white.opacity(0.26), Color.white.opacity(0.06)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isThangka ? 1.6 : (isLG ? 1.4 : 0.95)
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 27.5, style: .continuous)
                        .inset(by: 4.5)
                        .strokeBorder(isThangka ? thangkaGold.opacity(0.36) : .clear, lineWidth: 0.7)
                )
        }
    }

    @ViewBuilder
    private func hoverControlsOverlay(widget: WidgetInstanceConfig) -> some View {
        if isHovering {
            let isCircle = widget.style.frameShape == .circle
            VStack {
                HStack(spacing: 5) {
                    // Quick cycle 5 famous peaks (5h/1w is now tapped directly on the hero text!)
                    Button(action: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                            hub.cyclePeak(for: widgetId)
                        }
                    }) {
                        Image(systemName: "mountain.2.fill")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.black.opacity(0.54)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.helpSwitchPeak(current: widget.style.peak.localizedName, next: widget.style.peak.next.localizedName))

                    Spacer()

                    Button(action: { hub.toggleWindowLayer(for: widgetId) }) {
                        Image(systemName: widget.windowLayer == .floatingTop ? "pin.fill" : "pin")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.black.opacity(0.62)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .help(widget.windowLayer == .floatingTop ? L10n.helpPinToDesktop : L10n.helpFloatOnTop)

                    Button(action: {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            hub.toggleExpanded(for: widgetId)
                        }
                    }) {
                        Image(systemName: hub.expandedWidgetId == widgetId ? "chevron.left" : "slider.horizontal.3")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.black.opacity(0.62)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.helpToggleStudio)
                }
                .padding(.horizontal, isCircle ? 30 : 12)
                .padding(.top, isCircle ? 20 : 10)
                Spacer()
            }
            .transition(.opacity)
        }
    }
}

// MARK: - Layer 1: Dynamic Sky & Celestial Accents (Starry / Sun&Moon / Minimal)

struct SkyAndCelestialLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let tokens: MountainSkinTokens
    let phase: Double

    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)

            // Continuous Dawn -> Dusk -> Midnight Sky
            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [tokens.skyTop, tokens.skyMid, tokens.skyHorizon]),
                    startPoint: CGPoint(x: size.width * 0.5, y: 0),
                    endPoint: CGPoint(x: size.width * 0.5, y: size.height * 0.92)
                )
            )

            // Warm alpenglow aura behind summit when balance > 35%
            // In Liquid Glass mode, scale aura by glassDensity so 0% stays crystal-clear with zero haze!
            let glassAuraScale: Double = tokens.isPureLiquidGlass ? (tokens.glassDensity * 0.72) : 1.0
            if fraction > 0.35 && glassAuraScale > 0.01 {
                let auraAlpha = min(1.0, (fraction - 0.35) / 0.65) * 0.62 * glassAuraScale
                let center = CGPoint(x: size.width * (tokens.isPinkAlpenglow ? 0.49 : 0.50), y: size.height * 0.50)
                let auraColors: [Color] = tokens.isPinkAlpenglow
                    ? [
                        Color(red: 1.0, green: 0.84, blue: 0.78).opacity(auraAlpha),
                        Color(red: 0.98, green: 0.56, blue: 0.66).opacity(auraAlpha * 0.38),
                        .clear
                    ]
                    : [
                        Color(red: 1.0, green: 0.89, blue: 0.62).opacity(auraAlpha),
                        Color(red: 1.0, green: 0.68, blue: 0.30).opacity(auraAlpha * 0.32),
                        .clear
                    ]
                ctx.fill(
                    Path(rect),
                    with: .radialGradient(
                        Gradient(colors: auraColors),
                        center: center,
                        startRadius: 4,
                        endRadius: size.width * 0.52
                    )
                )
            }

            switch style.celestialStyle {
            case .starrySky:
                if fraction > 0.12 && fraction < 0.78 {
                    drawSeamlessClouds(ctx: &ctx, size: size, fraction: fraction, phase: phase)
                }
                if tokens.starOpacity > 0.01 {
                    let mwCenter = CGPoint(x: size.width * 0.52, y: size.height * 0.24)
                    ctx.fill(
                        Path(rect),
                        with: .radialGradient(
                            Gradient(colors: [
                                Color(red: 0.48, green: 0.64, blue: 0.92).opacity(0.22 * tokens.starOpacity),
                                Color(red: 0.32, green: 0.46, blue: 0.72).opacity(0.08 * tokens.starOpacity),
                                .clear
                            ]),
                            center: mwCenter,
                            startRadius: 4,
                            endRadius: size.width * 0.44
                        )
                    )
                    drawStarfield(ctx: &ctx, size: size, opacity: tokens.starOpacity, phase: phase, maxYRatio: 0.56, seedOffset: 29)
                }

            case .sunAndMoon:
                // Rising Golden Sun Disc behind summit when >55%
                if fraction > 0.55 {
                    let sunT = (fraction - 0.55) / 0.45
                    let sunR = size.width * 0.135
                    let sunCenter = CGPoint(x: size.width * 0.50, y: size.height * (0.47 - 0.055 * sunT))
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: sunCenter.x - sunR, y: sunCenter.y - sunR, width: sunR * 2, height: sunR * 2)),
                        with: .linearGradient(
                            Gradient(colors: tokens.isPinkAlpenglow
                                ? [
                                    Color(red: 1.0, green: 0.92, blue: 0.84).opacity(0.92 * sunT),
                                    Color(red: 0.98, green: 0.66, blue: 0.68).opacity(0.68 * sunT)
                                ]
                                : [
                                    Color(red: 1.0, green: 0.95, blue: 0.76).opacity(0.92 * sunT),
                                    Color(red: 0.96, green: 0.78, blue: 0.44).opacity(0.65 * sunT)
                                ]),
                            startPoint: CGPoint(x: sunCenter.x, y: sunCenter.y - sunR),
                            endPoint: CGPoint(x: sunCenter.x, y: sunCenter.y + sunR)
                        )
                    )
                }
                // Crisp Silver Crescent Moon & Geometric Sparkle Stars at night
                if tokens.starOpacity > 0.02 {
                    drawStarfield(ctx: &ctx, size: size, opacity: tokens.starOpacity, phase: phase, maxYRatio: 0.52, seedOffset: 73, sparkleStars: true)
                    drawCrescentMoon(
                        ctx: &ctx,
                        center: CGPoint(x: size.width * 0.24, y: size.height * 0.37),
                        radius: 6.8,
                        opacity: tokens.starOpacity * 0.92,
                        skyColor: tokens.skyMid
                    )
                }

            case .minimal:
                break
            }
        }
    }
}

// MARK: - Layer 2A: Photorealistic Mountain Mask Layer (Works for ALL 7 Peaks + All 3 Empty Styles!)

struct PhotorealisticMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    var body: some View {
        let assets = MountainAssetRegistry.shared.assets(for: style.peak)
        // Gently lower very tall spires (Matterhorn/Gongga) inside tall cards so hero text always breathes in clean sky
        let yPushRatio: Double = (style.frameShape == .tallCard) ? 0.14 : (assets.peakTopNormalized < 0.30 ? 0.08 : 0.0)
        let effectivePeakTop = min(0.65, assets.peakTopNormalized + yPushRatio)

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let yOffset = h * yPushRatio
            let fillY = h * (1.0 - fraction * (1.0 - effectivePeakTop))
            let coldVisibility = min(1.0, fraction / 0.14)

            ZStack {
                // Upper Empty / Unlit Mountain Appearance (Honors Mix-and-Match EmptyPeakStyle!)
                switch style.emptyStyle {
                case .frostedSnow:
                    if let voidImg = assets.voidSilhouette {
                        Image(nsImage: voidImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    }
                    if let coldImg = assets.cold, coldVisibility > 0.01 {
                        Image(nsImage: coldImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(coldVisibility)
                    }

                case .obsidianVoid:
                    if let voidImg = assets.voidSilhouette {
                        Image(nsImage: voidImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    }

                case .hollowWire:
                    if let voidImg = assets.voidSilhouette {
                        Image(nsImage: voidImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(0.26)
                    }
                }

                // Lower Filled Golden Alpenglow Snow Mountain — strictly clipped to [fillY ... bottom]
                if let goldImg = assets.golden, fraction > 0.005 {
                    Image(nsImage: goldImg)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(width: w, height: h).offset(y: yOffset).clipped()
                        .mask(
                            VStack(spacing: 0) {
                                Color.clear.frame(height: max(0, fillY))
                                Color.white
                            }
                            .frame(width: w, height: h)
                        )
                }

                // Crisp Icy Moonlight Mountain Ridge Rim
                if let ridgeImg = assets.ridgeOutline {
                    let baseRim: Double = (style.emptyStyle == .hollowWire)
                        ? (fraction < 0.985 ? 0.94 : 0.0)
                        : (fraction < 0.78 ? min(1.0, (0.78 - fraction) / 0.78) * 0.92 : 0.0)
                    if baseRim > 0.01 {
                        Image(nsImage: ridgeImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .mask(
                                VStack(spacing: 0) {
                                    Color.white.frame(height: min(h, fillY + 2))
                                    Color.clear
                                }
                                .frame(width: w, height: h)
                            )
                            .opacity(baseRim)
                    }
                }

                // Whisper-subtle horizontal sunlight terminator line
                if fraction > 0.015 && fraction < 0.985 {
                    Canvas { ctx, size in
                        drawGoldenLightBlade(ctx: &ctx, size: size, y: fillY, intensity: 0.30)
                    }
                    .frame(width: w, height: h)
                }

                // Subtle Dawn Base Mist Wash (rose-pink alpenglow for King's Peak, golden dawn for other peaks)
                if fraction > 0.25 {
                    let mistAlpha = min(1.0, (fraction - 0.25) / 0.75) * (style.peak.isPinkAlpenglow ? 0.28 : 0.34)
                    let mistTone = style.peak.isPinkAlpenglow
                        ? Color(red: 1.0, green: 0.74, blue: 0.78)
                        : Color(red: 1.0, green: 0.85, blue: 0.56)
                    LinearGradient(
                        colors: [.clear, mistTone.opacity(mistAlpha)],
                        startPoint: UnitPoint(x: 0.5, y: 0.76),
                        endPoint: UnitPoint(x: 0.5, y: 1.0)
                    )
                    .frame(width: w, height: h)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }
}

// MARK: - Layer 2B: Vector Sculpted Glass / Eastern Shan-Shui Layer (All 7 Famous Peaks!)

struct VectorMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    var body: some View {
        let profile = FamousPeakGeometryCatalog.profile(for: style.peak)
        let isShanShui = (style.renderStyle == .easternShanShui)

        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            let mountainPath = profile.silhouettePath(in: size)
            let fillY = size.height * (1.0 - fraction * (1.0 - profile.peakTopRatio))

            // 1. Upper Empty / Unlit Zone (honors EmptyPeakStyle!)
            switch style.emptyStyle {
            case .frostedSnow:
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)
                    let coldPresence = min(1.0, fraction / 0.16)
                    if coldPresence > 0.01 {
                        drawVectorFacets(ctx: &layer, size: size, profile: profile, warm: false, isShanShui: isShanShui, daylight: fraction, alpha: coldPresence)
                        layer.fill(Path(rect), with: .color(Color(red: 0.04, green: 0.06, blue: 0.11).opacity((1.0 - coldPresence) * 0.88)))
                    } else {
                        layer.fill(Path(rect), with: .color(Color(red: 0.045, green: 0.055, blue: 0.085)))
                    }
                }

            case .obsidianVoid:
                ctx.fill(mountainPath, with: .color(Color(red: 0.035, green: 0.045, blue: 0.075)))

            case .hollowWire:
                // Empty negative space showing dusk/night sky through the mountain peak!
                if fraction < 0.01 {
                    ctx.fill(mountainPath, with: .color(Color(red: 0.015, green: 0.025, blue: 0.048).opacity(0.72)))
                }
            }

            // 2. Lower Filled Golden Alpenglow Region inside Mountain Mask
            if fraction > 0.005 {
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)
                    let fillRect = CGRect(x: 0, y: fillY, width: size.width, height: max(0, size.height - fillY))
                    layer.clip(to: Path(fillRect))
                    drawVectorFacets(ctx: &layer, size: size, profile: profile, warm: true, isShanShui: isShanShui, daylight: fraction, alpha: 1.0)
                }
            }

            // 3. Mountain Contour & Wireframe Ribs (especially striking in HollowWire & 0% Night!)
            if style.emptyStyle == .hollowWire && fraction < 0.985 {
                let wireAlpha = 0.48 + (1.0 - fraction) * 0.44
                ctx.drawLayer { layer in
                    let emptyRect = CGRect(x: 0, y: 0, width: size.width, height: min(size.height, fillY + 2))
                    layer.clip(to: Path(emptyRect))
                    layer.fill(mountainPath, with: .color(Color.black.opacity(0.14 + (1.0 - fraction) * 0.24)))
                    let strokeColor = RGBColor.daylight3(
                        night: RGBColor(r: 0.74, g: 0.82, b: 0.94),
                        dusk:  RGBColor(r: 0.94, g: 0.88, b: 0.76),
                        dawn:  RGBColor(r: 1.00, g: 0.95, b: 0.82),
                        level: fraction
                    )
                    layer.stroke(mountainPath, with: .color(strokeColor.opacity(wireAlpha)), style: StrokeStyle(lineWidth: 1.25, lineJoin: .round))
                    for rib in profile.ridgeLines {
                        var rp = Path()
                        rp.move(to: CGPoint(x: rib[0].0 * size.width, y: rib[0].1 * size.height))
                        for pt in rib.dropFirst() {
                            rp.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
                        }
                        layer.stroke(rp, with: .color(strokeColor.opacity(wireAlpha * 0.55)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round, lineJoin: .round))
                    }
                }
            } else {
                let contourAlpha = 0.18 + (1.0 - fraction) * 0.58
                ctx.stroke(
                    mountainPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(red: 0.82, green: 0.90, blue: 1.0).opacity(contourAlpha),
                            Color(red: 0.58, green: 0.72, blue: 0.90).opacity(contourAlpha * 0.45),
                            .clear
                        ]),
                        startPoint: CGPoint(x: size.width * 0.5, y: size.height * profile.peakTopRatio),
                        endPoint: CGPoint(x: size.width * 0.5, y: size.height * 0.92)
                    ),
                    style: StrokeStyle(lineWidth: fraction < 0.05 ? 1.45 : 1.0, lineJoin: .round)
                )
            }

            // 4. Whisper-subtle Horizontal Sunlight Terminator Line
            if fraction > 0.015 && fraction < 0.985 {
                drawGoldenLightBlade(ctx: &ctx, size: size, y: fillY, intensity: 0.28)
            }

            // 5. Render-Style Base Mist Accent
            if isShanShui {
                let mistShift = sin(phase * 0.28) * 6.0
                let bandColor = fraction < 0.15 ? Color.white.opacity(0.14) : Color.white.opacity(0.38)
                let band1 = CGRect(x: -10 + mistShift, y: size.height * 0.835, width: size.width * 0.78, height: 3.2)
                let band2 = CGRect(x: size.width * 0.24 - mistShift, y: size.height * 0.880, width: size.width * 0.82, height: 3.2)
                ctx.fill(Path(band1), with: .linearGradient(Gradient(colors: [bandColor, bandColor.opacity(0.55), .clear]), startPoint: CGPoint(x: band1.minX, y: band1.midY), endPoint: CGPoint(x: band1.maxX, y: band1.midY)))
                ctx.fill(Path(band2), with: .linearGradient(Gradient(colors: [.clear, bandColor.opacity(0.55), bandColor]), startPoint: CGPoint(x: band2.minX, y: band2.midY), endPoint: CGPoint(x: band2.maxX, y: band2.midY)))
            } else if fraction > 0.08 {
                let mistStrength = min(1.0, (fraction - 0.08) / 0.85)
                let drift = sin(phase * 0.35) * 9.0
                let mistColor = style.peak.isPinkAlpenglow
                    ? RGBColor.daylight3(
                        night: RGBColor(r: 0.18, g: 0.15, b: 0.28),
                        dusk:  RGBColor(r: 0.88, g: 0.52, b: 0.62),
                        dawn:  RGBColor(r: 1.00, g: 0.78, b: 0.80),
                        level: fraction
                    )
                    : RGBColor.daylight3(
                        night: RGBColor(r: 0.16, g: 0.19, b: 0.28),
                        dusk:  RGBColor(r: 0.82, g: 0.58, b: 0.34),
                        dawn:  RGBColor(r: 1.00, g: 0.88, b: 0.64),
                        level: fraction
                    )
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [.clear, mistColor.opacity(0.22 * mistStrength), mistColor.opacity(0.64 * mistStrength)]),
                        startPoint: CGPoint(x: size.width * 0.5, y: size.height * 0.68),
                        endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                    )
                )
                for i in 0..<3 {
                    let cx = size.width * (0.20 + 0.30 * Double(i)) + drift * (i % 2 == 0 ? 1 : -1)
                    let cy = size.height * (0.97 + 0.02 * Double(i % 2))
                    ctx.fill(
                        Path(rect),
                        with: .radialGradient(
                            Gradient(colors: [mistColor.opacity(0.42 * mistStrength), mistColor.opacity(0.12 * mistStrength), .clear]),
                            center: CGPoint(x: cx, y: cy),
                            startRadius: 4,
                            endRadius: size.width * 0.42
                        )
                    )
                }
            }
        }
    }

    private func drawVectorFacets(
        ctx: inout GraphicsContext,
        size: CGSize,
        profile: PeakVectorProfile,
        warm: Bool,
        isShanShui: Bool,
        daylight: Double,
        alpha: Double
    ) {
        for f in profile.facets {
            var p = Path()
            p.move(to: CGPoint(x: f.pts[0].0 * size.width, y: f.pts[0].1 * size.height))
            for pt in f.pts.dropFirst() {
                p.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
            }
            p.closeSubpath()
            let col: Color
            if !warm {
                col = f.coldGlass.opacity(alpha)
            } else if isShanShui {
                col = RGBColor.lerp(f.shanShuiDusk, f.shanShuiDawn, t: daylight).color.opacity(alpha)
            } else {
                col = f.warmGlass.opacity(alpha)
            }
            ctx.fill(p, with: .color(col))
        }

        if !isShanShui {
            for r in profile.ridgeLines {
                var rp = Path()
                rp.move(to: CGPoint(x: r[0].0 * size.width, y: r[0].1 * size.height))
                for pt in r.dropFirst() {
                    rp.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
                }
                let c = warm ? Color(red: 1.0, green: 0.96, blue: 0.80).opacity(0.58 * alpha) : Color.white.opacity(0.24 * alpha)
                ctx.stroke(rp, with: .color(c), style: StrokeStyle(lineWidth: 0.95, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

// MARK: - Zero-Mosaic Full-Resolution Retina 32-Bit Float Gaussian Shadow + IGN Sub-LSB Dither
// Replaces SwiftUI's downsampled per-frame .shadow(radius: 22) which causes blocky mosaic artifacts on transparent macOS windows!

final class RetinaSmoothShadowCache {
    static let shared = RetinaSmoothShadowCache()

    private struct Key: Hashable {
        let w: Int
        let h: Int
        let r: Int
        let isCircle: Bool
        let strengthBucket: Int
        let padding: Int
    }

    private var cache: [Key: NSImage] = [:]

    func shadowImage(cardSize: CGSize, cornerRadius: CGFloat, isCircle: Bool, strength: Double, padding: CGFloat) -> NSImage {
        let qStrength = Int((min(max(strength, 0.15), 1.2) * 20.0).rounded())
        let key = Key(
            w: Int(cardSize.width.rounded()),
            h: Int(cardSize.height.rounded()),
            r: Int(cornerRadius.rounded()),
            isCircle: isCircle,
            strengthBucket: qStrength,
            padding: Int(padding.rounded())
        )
        if let existing = cache[key] { return existing }

        let img = renderFloatDitheredShadow(
            cardW: CGFloat(key.w),
            cardH: CGFloat(key.h),
            radius: CGFloat(key.r),
            isCircle: isCircle,
            strength: Double(qStrength) / 20.0,
            padding: CGFloat(key.padding)
        )
        if cache.count > 48 { cache.removeAll() }
        cache[key] = img
        return img
    }

    private static func roundedRectSDF(px: Double, py: Double, cx: Double, cy: Double, halfW: Double, halfH: Double, r: Double) -> Double {
        let bx = max(0.0, halfW - r)
        let by = max(0.0, halfH - r)
        let qx = abs(px - cx) - bx
        let qy = abs(py - cy) - by
        return hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r
    }

    private func renderFloatDitheredShadow(
        cardW: CGFloat,
        cardH: CGFloat,
        radius: CGFloat,
        isCircle: Bool,
        strength: Double,
        padding: CGFloat
    ) -> NSImage {
        let scale = 2.0
        let totalW = Double(cardW + padding * 2)
        let totalH = Double(cardH + padding * 2)
        let pxW = max(1, Int((totalW * scale).rounded()))
        let pxH = max(1, Int((totalH * scale).rounded()))

        let cx = totalW * 0.5
        let cy = totalH * 0.5
        let halfW = Double(cardW) * 0.5
        let halfH = Double(cardH) * 0.5
        let effectiveR = isCircle ? min(halfW, halfH) : min(Double(radius), min(halfW, halfH))

        let invAmb = 1.0 / (13.5 * 1.41421356237)
        let invCon = 1.0 / (3.8 * 1.41421356237)

        // Pure 64-bit analytical SDF + Gaussian erfc dual-layer shadow + IGN sub-LSB dither:
        // ZERO CoreAnimation downsampled mosaic, ZERO 8-bit banding, ZERO interior bleed on 0% Liquid Glass!
        var outBytes = [UInt8](repeating: 0, count: pxW * pxH * 4)

        for y in 0..<pxH {
            let py = (Double(y) + 0.5) / scale // CGImage row 0 = top -> downward shadow offset is +dy
            let fy = Double(y)
            let rowBase = y * pxW * 4
            for x in 0..<pxW {
                let px = (Double(x) + 0.5) / scale

                let dCard = Self.roundedRectSDF(px: px, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                if dCard <= 0.0 { continue }

                // Layer 1: Wide velvety ambient lift (offset +9.5pt down, sigma 13.5pt)
                let dAmb = Self.roundedRectSDF(
                    px: px, py: py - 9.5, cx: cx, cy: cy,
                    halfW: max(1.0, halfW - 2.0), halfH: max(1.0, halfH - 2.0), r: max(1.0, effectiveR - 2.0)
                )
                let aAmb = 0.28 * strength * 0.5 * erfc(dAmb * invAmb)

                // Layer 2: Crisp grounded contact shadow (offset +2.5pt down, sigma 3.8pt)
                let dCon = Self.roundedRectSDF(
                    px: px, py: py - 2.5, cx: cx, cy: cy,
                    halfW: max(1.0, halfW - 0.5), halfH: max(1.0, halfH - 0.5), r: max(1.0, effectiveR - 0.5)
                )
                let aCon = 0.24 * strength * 0.5 * erfc(dCon * invCon)

                let edgeMask = min(max(dCard / 0.8, 0.0), 1.0)
                let combined = (1.0 - (1.0 - aAmb) * (1.0 - aCon)) * edgeMask
                if !combined.isFinite || combined <= 0.0002 { continue }
                let clamped = min(max(combined, 0.0), 1.0)

                // Jimenez Interleaved Gradient Noise sub-LSB dither (eliminates 8-bit banding completely)
                let n1 = 0.06711056 * Double(x) + 0.00583715 * fy
                let f1 = n1 - floor(n1)
                let n2 = 52.9829189 * f1
                let ign = (n2 - floor(n2)) - 0.5

                let qa = min(max(Int((clamped * 255.0 + ign * 0.85).rounded()), 0), 255)
                outBytes[rowBase + x * 4 + 3] = UInt8(qa)
            }
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        let data = Data(outBytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let cgImg = CGImage(
                width: pxW,
                height: pxH,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: pxW * 4,
                space: cs,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            return NSImage(size: NSSize(width: totalW, height: totalH))
        }
        return NSImage(cgImage: cgImg, size: NSSize(width: totalW, height: totalH))
    }
}

struct RetinaSmoothShadowView: View {
    let cardSize: CGSize
    let cornerRadius: CGFloat
    let isCircle: Bool
    let strength: Double
    let padding: CGFloat

    var body: some View {
        let img = RetinaSmoothShadowCache.shared.shadowImage(
            cardSize: cardSize,
            cornerRadius: cornerRadius,
            isCircle: isCircle,
            strength: strength,
            padding: padding
        )
        Image(nsImage: img)
            .interpolation(.high)
            .frame(width: cardSize.width + padding * 2, height: cardSize.height + padding * 2)
    }
}

// MARK: - Authentic macOS 26/27 Native NSGlassEffectView (Continuous Zero-Jump Crossfade: .clear -> .regular, macOS 14-15 fallback!)

@available(macOS 26.0, *)
struct SingleNSGlassView: NSViewRepresentable {
    let style: NSGlassEffectView.Style
    var cornerRadius: CGFloat
    var tintColor: NSColor

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        view.style = style
        view.cornerRadius = cornerRadius
        view.tintColor = tintColor
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        if nsView.style != style { nsView.style = style }
        if nsView.cornerRadius != cornerRadius { nsView.cornerRadius = cornerRadius }
        nsView.tintColor = tintColor
    }
}

struct LegacyVisualEffectGlass: NSViewRepresentable {
    var cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.layer?.cornerRadius = cornerRadius
    }
}

struct NativeMacOSLiquidGlass: View {
    var cornerRadius: CGFloat
    var glassOpacity: Double // 0.00 (100% .clear optical lens) ... 1.00 (100% .regular frosted)
    var daylight: Double

    var body: some View {
        let g = min(max(glassOpacity, 0.0), 1.0)
        // Two-stage continuous optical curve:
        // 0% -> 35%: .clear glass ramps smoothly from ultra-naked water-drop crystal (0.28) to full .clear (1.0)
        // 28% -> 100%: .regular frosted glass smoothly crossfades in (0.0 -> 1.0) with ZERO jump!
        let clearOpacity = min(1.0, 0.28 + (g / 0.35) * 0.72)
        let regT = min(max((g - 0.28) / 0.72, 0.0), 1.0)
        let regularBlend = regT * regT * (3.0 - 2.0 * regT)

        let clearTint: NSColor = (daylight < 0.10)
            ? NSColor(srgbRed: 0.04, green: 0.06, blue: 0.14, alpha: CGFloat(0.14 * (1.0 - regularBlend)))
            : .clear

        let regularTint: NSColor = {
            if daylight < 0.10 {
                return NSColor(srgbRed: 0.04, green: 0.06, blue: 0.14, alpha: CGFloat(0.24 + 0.42 * g))
            } else if daylight < 0.55 {
                return NSColor(srgbRed: 0.24, green: 0.22, blue: 0.36, alpha: CGFloat(0.32 * regT))
            } else {
                return NSColor(srgbRed: 0.96, green: 0.84, blue: 0.62, alpha: CGFloat(0.24 * regT))
            }
        }()

        if #available(macOS 26.0, *) {
            ZStack {
                SingleNSGlassView(style: .clear, cornerRadius: cornerRadius, tintColor: clearTint)
                    .opacity(clearOpacity)

                SingleNSGlassView(style: .regular, cornerRadius: cornerRadius, tintColor: regularTint)
                    .opacity(regularBlend)
            }
        } else {
            LegacyVisualEffectGlass(cornerRadius: cornerRadius)
                .opacity(0.25 + 0.70 * g)
        }
    }
}

struct LiquidGlassBackdropLayer: View {
    let isOffscreenPreview: Bool
    let daylight: Double
    let glassOpacity: Double // 0.00 (ultra-clear water-drop crystal) ... 1.00 (dense frosted glass)
    var cornerRadius: CGFloat = 40

    var body: some View {
        let g = min(max(glassOpacity, 0.00), 1.00)
        ZStack {
            if isOffscreenPreview {
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.24 * g),
                        Color.white.opacity(0.10 * g),
                        Color.white.opacity(0.20 * g)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                NativeMacOSLiquidGlass(
                    cornerRadius: cornerRadius,
                    glassOpacity: g,
                    daylight: daylight
                )
            }

            // Whisper-light optical curvature catchlight (scales down cleanly to ~0.03 at 0% clear!)
            LinearGradient(
                colors: [
                    Color.white.opacity(0.03 + 0.14 * g),
                    .clear,
                    Color.white.opacity(0.015 + 0.06 * g)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - Layer 2C: Pure macOS Liquid Glass Crystal Mountain Vessel (Preset D — All 7 Famous Peaks!)

struct LiquidGlassMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let glassOpacity: Double
    let phase: Double

    var body: some View {
        let profile = FamousPeakGeometryCatalog.profile(for: style.peak)
        let g = min(max(glassOpacity, 0.10), 1.00)
        let isPink = style.peak.isPinkAlpenglow

        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            let mountainPath = profile.silhouettePath(in: size)
            let fillY = size.height * (1.0 - fraction * (1.0 - profile.peakTopRatio))

            // 1. Empty / Unfilled Crystal Mountain Cavity
            ctx.drawLayer { layer in
                layer.clip(to: mountainPath)
                switch style.emptyStyle {
                case .frostedSnow:
                    let frostTint = isPink
                        ? Color(red: 0.94, green: 0.88, blue: 0.98)
                        : Color(red: 0.86, green: 0.93, blue: 1.0)
                    for (idx, f) in profile.facets.enumerated() {
                        let p = facetPath(f.pts, in: size)
                        let base = (fraction < 0.05) ? (0.03 + 0.025 * Double(idx % 3)) : (0.05 + 0.05 * Double(idx % 3))
                        layer.fill(p, with: .color(frostTint.opacity(base * (0.45 + 0.95 * g))))
                    }
                case .obsidianVoid:
                    layer.fill(Path(rect), with: .color(Color(red: 0.03, green: 0.05, blue: 0.09).opacity(0.22 + 0.42 * g)))
                case .hollowWire:
                    layer.fill(Path(rect), with: .color(Color.white.opacity(0.02)))
                }
            }

            // 2. Filled Lower Crystal Zone: Translucent Molten Liquid Gold (or Rose-Gold Pink Alpenglow for King's Peak) refracting INSIDE the glass mountain!
            if fraction > 0.005 {
                let fillScale = 0.52 + 0.48 * g
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)
                    let fillRect = CGRect(x: 0, y: fillY, width: size.width, height: max(0, size.height - fillY))
                    layer.clip(to: Path(fillRect))

                    let moltenColors: [Color] = isPink
                        ? [
                            Color(red: 1.00, green: 0.90, blue: 0.58).opacity(0.78 * fillScale),
                            Color(red: 1.00, green: 0.66, blue: 0.74).opacity(0.68 * fillScale),
                            Color(red: 0.72, green: 0.44, blue: 0.66).opacity(0.56 * fillScale)
                        ]
                        : [
                            Color(red: 1.00, green: 0.90, blue: 0.56).opacity(0.76 * fillScale),
                            Color(red: 0.98, green: 0.72, blue: 0.28).opacity(0.64 * fillScale),
                            Color(red: 0.88, green: 0.48, blue: 0.18).opacity(0.54 * fillScale)
                        ]

                    layer.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(colors: moltenColors),
                            startPoint: CGPoint(x: size.width * 0.5, y: fillY),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )

                    for (idx, f) in profile.facets.dropFirst().enumerated() {
                        let p = facetPath(f.pts, in: size)
                        let isLit = (idx % 2 == 0)
                        let col: Color
                        if isPink {
                            if idx == 0 {
                                col = Color(red: 1.00, green: 0.92, blue: 0.60).opacity(0.42 * fillScale)
                            } else if idx == 2 || idx == 4 {
                                col = Color(red: 1.00, green: 0.78, blue: 0.84).opacity(0.40 * fillScale)
                            } else if idx == 5 {
                                col = Color(red: 0.60, green: 0.64, blue: 0.88).opacity(0.30 * fillScale)
                            } else {
                                col = isLit
                                    ? Color(red: 1.00, green: 0.84, blue: 0.74).opacity(0.34 * fillScale)
                                    : Color(red: 0.92, green: 0.56, blue: 0.62).opacity(0.28 * fillScale)
                            }
                        } else {
                            col = isLit
                                ? Color(red: 1.00, green: 0.96, blue: 0.78).opacity(0.38 * fillScale)
                                : Color(red: 0.94, green: 0.58, blue: 0.20).opacity(0.30 * fillScale)
                        }
                        layer.fill(p, with: .color(col))
                    }

                    let drift = sin(phase * 0.35) * 10.0
                    let baseGlow = isPink
                        ? Color(red: 1.00, green: 0.78, blue: 0.86).opacity(0.36 * fillScale)
                        : Color(red: 1.0, green: 0.95, blue: 0.78).opacity(0.34 * fillScale)
                    layer.fill(
                        Path(rect),
                        with: .radialGradient(
                            Gradient(colors: [baseGlow, .clear]),
                            center: CGPoint(x: size.width * 0.52 + drift, y: size.height * 0.88),
                            startRadius: 4,
                            endRadius: size.width * 0.48
                        )
                    )
                }
            }

            // 3. Refractive Specular Crystal Ridge Edges & Silhouette Contour
            let rimCol = RGBColor.daylight3(
                night: RGBColor(r: 0.76, g: 0.86, b: 1.00),
                dusk:  isPink ? RGBColor(r: 0.98, g: 0.82, b: 0.88) : RGBColor(r: 0.96, g: 0.92, b: 0.86),
                dawn:  isPink ? RGBColor(r: 1.00, g: 0.90, b: 0.88) : RGBColor(r: 1.00, g: 0.97, b: 0.90),
                level: fraction
            )
            ctx.stroke(
                mountainPath,
                with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.72), rimCol.opacity(0.34), Color.white.opacity(0.10)]),
                    startPoint: CGPoint(x: size.width * 0.45, y: size.height * profile.peakTopRatio),
                    endPoint: CGPoint(x: size.width * 0.55, y: size.height * 0.96)
                ),
                style: StrokeStyle(lineWidth: 1.15, lineJoin: .round)
            )
            for rib in profile.ridgeLines {
                var rp = Path()
                rp.move(to: CGPoint(x: rib[0].0 * size.width, y: rib[0].1 * size.height))
                for pt in rib.dropFirst() {
                    rp.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
                }
                ctx.stroke(rp, with: .color(Color.white.opacity(0.30)), style: StrokeStyle(lineWidth: 0.75, lineCap: .round, lineJoin: .round))
            }

            if fraction > 0.015 && fraction < 0.985 {
                drawGoldenLightBlade(ctx: &ctx, size: size, y: fillY, intensity: 0.28)
            }
        }
    }

    private func facetPath(_ pts: [(Double, Double)], in size: CGSize) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: pts[0].0 * size.width, y: pts[0].1 * size.height))
        for pt in pts.dropFirst() {
            p.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Layer 2D: Tibetan Thangka (唐卡 — 100% 金唐重彩 -> 0% 黑金唐卡 "黑唐")

struct ThangkaMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let antiqueGold = Color(red: 0.96, green: 0.82, blue: 0.44)
    private let burnishedGold = Color(red: 0.85, green: 0.65, blue: 0.24)
    private let cinnabar = Color(red: 0.70, green: 0.20, blue: 0.16)
    private let malachite = Color(red: 0.13, green: 0.44, blue: 0.37)

    var body: some View {
        let profile = FamousPeakGeometryCatalog.profile(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow

        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)
            let mountainPath = profile.silhouettePath(in: size)
            let fillY = size.height * (1.0 - fraction * (1.0 - profile.peakTopRatio))
            let haloXRatio: Double = (style.peak == .yangmaiyong) ? 0.55 : (isPink ? 0.49 : 0.50)
            let haloCenter = CGPoint(x: size.width * haloXRatio, y: size.height * (profile.peakTopRatio + 0.08))

            // 1. Sacred Solar Mandala Halo (佛光同心日轮 + 24 道金芒, fades gracefully into night)
            if fraction > 0.18 {
                let haloAlpha = min(1.0, (fraction - 0.18) / 0.82)
                let outerR = size.width * 0.27
                let innerR = size.width * 0.19

                // Soft sacred golden aura behind summit (blended with Tibetan lotus-coral glow for King's Peak)
                ctx.fill(
                    Path(rect),
                    with: .radialGradient(
                        Gradient(colors: isPink ? [
                            Color(red: 1.00, green: 0.88, blue: 0.50).opacity(0.44 * haloAlpha),
                            Color(red: 0.94, green: 0.50, blue: 0.58).opacity(0.24 * haloAlpha),
                            .clear
                        ] : [
                            Color(red: 1.0, green: 0.86, blue: 0.46).opacity(0.42 * haloAlpha),
                            Color(red: 0.86, green: 0.42, blue: 0.18).opacity(0.18 * haloAlpha),
                            .clear
                        ]),
                        center: haloCenter,
                        startRadius: 4,
                        endRadius: size.width * 0.44
                    )
                )

                // Concentric Thangka mandala rings
                for (r, w, op) in [(outerR, 0.9, 0.46), (innerR, 0.65, 0.34)] {
                    let ringRect = CGRect(x: haloCenter.x - r, y: haloCenter.y - r, width: r * 2, height: r * 2)
                    ctx.stroke(Path(ellipseIn: ringRect), with: .color(antiqueGold.opacity(op * haloAlpha)), lineWidth: w)
                }

                // 24 fine radiating golden dharma sun-rays (slow meditative drift)
                let slowRot = phase * 0.03
                for i in 0..<24 {
                    let angle = (Double(i) / 24.0) * .pi * 2.0 + slowRot
                    let r0 = innerR + 2.0
                    let r1 = outerR + (i % 2 == 0 ? 5.0 : 1.5)
                    var ray = Path()
                    ray.move(to: CGPoint(x: haloCenter.x + cos(angle) * r0, y: haloCenter.y + sin(angle) * r0))
                    ray.addLine(to: CGPoint(x: haloCenter.x + cos(angle) * r1, y: haloCenter.y + sin(angle) * r1))
                    ctx.stroke(ray, with: .color(antiqueGold.opacity(0.32 * haloAlpha)), lineWidth: 0.65)
                }
            }

            // 2. Tibetan Auspicious Swirling Cloud Scrolls (藏式金线祥云) in upper sky corners
            let cloudAlpha = 0.24 + fraction * 0.36
            drawTibetanCloudScroll(ctx: &ctx, origin: CGPoint(x: size.width * 0.16, y: size.height * 0.36), scale: 0.78, flip: false, color: antiqueGold.opacity(cloudAlpha))
            drawTibetanCloudScroll(ctx: &ctx, origin: CGPoint(x: size.width * 0.84, y: size.height * 0.39), scale: 0.72, flip: true, color: antiqueGold.opacity(cloudAlpha))

            // 3. Unfilled Upper Mountain Zone (黑金唐卡 Nag-thang!)
            switch style.emptyStyle {
            case .frostedSnow:
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)
                    let slatePresence = min(1.0, fraction / 0.18)
                    layer.fill(Path(rect), with: .color(Color(red: 0.05, green: 0.07, blue: 0.14).opacity(0.85)))
                    if slatePresence > 0.01 {
                        for (idx, f) in profile.facets.dropFirst().enumerated() {
                            let c = (idx % 2 == 0) ? Color(red: 0.12, green: 0.17, blue: 0.28) : Color(red: 0.08, green: 0.12, blue: 0.22)
                            layer.fill(facetPath(f.pts, in: size), with: .color(c.opacity(slatePresence)))
                        }
                    }
                }
            case .obsidianVoid:
                ctx.fill(mountainPath, with: .color(Color(red: 0.025, green: 0.025, blue: 0.042)))
            case .hollowWire:
                // Authentic Nag-thang (Black-Ground Gold-Line Thangka) deep ink hollow silhouette
                ctx.fill(mountainPath, with: .color(Color(red: 0.025, green: 0.025, blue: 0.040).opacity(0.58 + (1.0 - fraction) * 0.34)))
            }

            // 4. Filled Lower Mountain Zone: Rich Mineral Pigment + 24K Gold-Leaf Thangka Mountain!
            if fraction > 0.005 {
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)
                    let fillRect = CGRect(x: 0, y: fillY, width: size.width, height: max(0, size.height - fillY))
                    layer.clip(to: Path(fillRect))

                    // Deep cinnabar-ochre (or lotus-coral rose for King's Peak) mineral underpainting
                    layer.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(colors: isPink ? [
                                Color(red: 0.98, green: 0.84, blue: 0.44),
                                Color(red: 0.88, green: 0.44, blue: 0.52),
                                Color(red: 0.34, green: 0.18, blue: 0.34)
                            ] : [
                                Color(red: 0.96, green: 0.78, blue: 0.36),
                                Color(red: 0.80, green: 0.34, blue: 0.18),
                                Color(red: 0.44, green: 0.14, blue: 0.13)
                            ]),
                            startPoint: CGPoint(x: size.width * 0.5, y: size.height * profile.peakTopRatio),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )

                    // Authentic Thangka mineral pigment facets: 24K Gold, Cinnabar Red, Malachite Green, Warm Amber
                    let thangkaPalette: [Color] = [
                        Color(red: 0.99, green: 0.88, blue: 0.50), // 24K Gold Leaf Peak
                        cinnabar,                                 // Mineral Cinnabar (朱砂)
                        Color(red: 0.90, green: 0.58, blue: 0.20),// Orpiment Amber (雄黄)
                        malachite,                                // Malachite Green (石绿)
                        Color(red: 0.95, green: 0.74, blue: 0.30),// Burnished Gold
                        Color(red: 0.58, green: 0.18, blue: 0.16) // Deep Lacquer Crimson
                    ]
                    for (idx, f) in profile.facets.dropFirst().enumerated() {
                        let p = facetPath(f.pts, in: size)
                        let col: Color
                        if style.peak == .yangmaiyong && idx == 5 {
                            // Boyongcuo sacred turquoise-lapis alpine mirror lake
                            col = Color(red: 0.09, green: 0.27, blue: 0.36)
                        } else if style.peak == .yangmaiyong && idx == 6 {
                            // Golden inverted reflection shimmer of Jambeyang on Boyongcuo
                            col = Color(red: 0.94, green: 0.76, blue: 0.44).opacity(0.78)
                        } else if isPink {
                            // King's Peak Lotus-Pink & 24K Gold Thangka mineral pigments (莲粉金唐)
                            switch idx {
                            case 0: col = Color(red: 1.00, green: 0.88, blue: 0.48) // 24K Gold Leaf Summit Crest
                            case 1: col = Color(red: 0.92, green: 0.54, blue: 0.50) // Coral-Cinnabar Rose Granite Wall
                            case 2: col = Color(red: 0.98, green: 0.70, blue: 0.76) // Lotus-Pink Snow Tooth Face (莲粉)
                            case 3: col = Color(red: 0.96, green: 0.76, blue: 0.42) // Burnished Gold Satellite Peak
                            case 4: col = Color(red: 0.96, green: 0.62, blue: 0.70) // Sakura-Lotus Upper Snow Basin
                            case 5: col = Color(red: 0.24, green: 0.30, blue: 0.52) // Mineral Lapis Qulonggamu Glacier (青金石冰川)
                            default: col = Color(red: 0.74, green: 0.32, blue: 0.36) // Deep Mineral Rose-Crimson Ridge
                            }
                        } else {
                            col = thangkaPalette[idx % thangkaPalette.count]
                        }
                        layer.fill(p, with: .color(col.opacity(0.92)))
                        // Fine 24K gold-ink outline around EVERY mineral facet (signature Thangka filigree!)
                        layer.stroke(p, with: .color(antiqueGold.opacity(0.70)), style: StrokeStyle(lineWidth: 0.85, lineJoin: .round))
                    }

                    // Rhythmic Tibetan golden wave/lotus foothills at the very base
                    drawThangkaBaseWaves(ctx: &layer, size: size, color: antiqueGold.opacity(0.52))
                }
            }

            // 5. Exquisite 24K Gold-Ink Contour & Internal Ridge Filigree (shines brightly on both Gold & Black Thangka!)
            let goldLineAlpha = 0.62 + (1.0 - fraction) * 0.30
            ctx.stroke(
                mountainPath,
                with: .linearGradient(
                    Gradient(colors: [antiqueGold.opacity(goldLineAlpha), burnishedGold.opacity(goldLineAlpha * 0.72), antiqueGold.opacity(goldLineAlpha * 0.40)]),
                    startPoint: CGPoint(x: size.width * 0.5, y: size.height * profile.peakTopRatio),
                    endPoint: CGPoint(x: size.width * 0.5, y: size.height * 0.96)
                ),
                style: StrokeStyle(lineWidth: 1.3, lineJoin: .round)
            )
            for rib in profile.ridgeLines {
                var rp = Path()
                rp.move(to: CGPoint(x: rib[0].0 * size.width, y: rib[0].1 * size.height))
                for pt in rib.dropFirst() {
                    rp.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
                }
                ctx.stroke(rp, with: .color(antiqueGold.opacity(goldLineAlpha * 0.65)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round))
            }

            // 6. Whisper-subtle Horizontal Gold Terminator Line
            if fraction > 0.015 && fraction < 0.985 {
                drawGoldenLightBlade(ctx: &ctx, size: size, y: fillY, intensity: 0.28)
            }
        }
    }

    private func facetPath(_ pts: [(Double, Double)], in size: CGSize) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: pts[0].0 * size.width, y: pts[0].1 * size.height))
        for pt in pts.dropFirst() {
            p.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
        }
        p.closeSubpath()
        return p
    }

    private func drawTibetanCloudScroll(ctx: inout GraphicsContext, origin: CGPoint, scale: CGFloat, flip: Bool, color: Color) {
        let sx: CGFloat = flip ? -scale : scale
        let sy: CGFloat = scale
        var p = Path()
        p.move(to: CGPoint(x: origin.x - 18 * sx, y: origin.y + 4 * sy))
        p.addCurve(
            to: CGPoint(x: origin.x + 2 * sx, y: origin.y - 5 * sy),
            control1: CGPoint(x: origin.x - 16 * sx, y: origin.y - 6 * sy),
            control2: CGPoint(x: origin.x - 4 * sx, y: origin.y - 8 * sy)
        )
        p.addCurve(
            to: CGPoint(x: origin.x + 18 * sx, y: origin.y + 2 * sy),
            control1: CGPoint(x: origin.x + 10 * sx, y: origin.y - 3 * sy),
            control2: CGPoint(x: origin.x + 16 * sx, y: origin.y - 2 * sy)
        )
        // Iconic Tibetan inner swirl curl
        p.addCurve(
            to: CGPoint(x: origin.x + 7 * sx, y: origin.y + 4 * sy),
            control1: CGPoint(x: origin.x + 19 * sx, y: origin.y + 6 * sy),
            control2: CGPoint(x: origin.x + 11 * sx, y: origin.y + 7 * sy)
        )
        ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: 0.9, lineCap: .round, lineJoin: .round))
    }

    private func drawThangkaBaseWaves(ctx: inout GraphicsContext, size: CGSize, color: Color) {
        // Two rows of delicate Tibetan overlapping golden mountain-sea scales at the base
        for row in 0..<2 {
            let y = size.height * (0.915 + Double(row) * 0.045)
            let r: CGFloat = 14
            let step: CGFloat = 24
            let offset: CGFloat = (row % 2 == 0) ? 0 : 12
            var x: CGFloat = -12 + offset
            while x < size.width + 24 {
                var arc = Path()
                arc.addArc(center: CGPoint(x: x, y: y + r), radius: r, startAngle: .degrees(205), endAngle: .degrees(335), clockwise: false)
                ctx.stroke(arc, with: .color(color), lineWidth: 0.75)
                x += step
            }
        }
    }
}

// MARK: - Layer 3: Light-Fused Liquid Glass + Vibrancy Hero Typography
// Window tag ("5h" / "1w") carries noticeably richer daylight/moonlight color tint than the airy crystal numeral!

struct LiquidGlassSplitHeroText: View {
    let windowTag: String
    let numberText: String
    let fontSize: CGFloat
    let weight: Font.Weight
    let tracking: CGFloat
    let prefixTint: Color     // high-chroma, lower-luminance tint for 5h / 1w
    let skyTint: Color
    let warmLight: Color
    let isDimmed: Bool

    var body: some View {
        let numAlpha: Double = isDimmed ? 0.44 : 0.68
        let tagAlpha: Double = isDimmed ? 0.52 : 0.64

        HStack(spacing: 0) {
            // 1. Subdued-Luminance, High-Tint Window Tag ("5h" / "1w")
            // Intentionally darker/quieter than the hero numeral, with richer saturated tint
            ZStack {
                Text(windowTag)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundColor(prefixTint.opacity(isDimmed ? 0.14 : 0.20))
                    .blur(radius: 3.5)

                Text(windowTag)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                prefixTint.opacity(tagAlpha),
                                prefixTint.opacity(tagAlpha * 0.78)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }

            // 2. Whisper-soft middle dot separator
            Text("·")
                .font(.system(size: fontSize, weight: weight, design: .rounded))
                .tracking(tracking)
                .foregroundColor(prefixTint.opacity(isDimmed ? 0.26 : 0.36))

            // 3. Luminous Liquid Glass Hero Numeral (brighter luminance, lighter tint — clear visual priority)
            ZStack {
                Text(numberText)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .monospacedDigit()
                    .foregroundColor(warmLight.opacity(isDimmed ? 0.14 : 0.26))
                    .blur(radius: 5.0)
                    .blendMode(.plusLighter)

                Text(numberText)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .monospacedDigit()
                    .foregroundColor(Color.black.opacity(0.08))
                    .blur(radius: 2.8)
                    .offset(y: 0.7)

                Text(numberText)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(numAlpha * 0.96),
                                skyTint.opacity(numAlpha * 0.42),
                                Color.white.opacity(numAlpha * 0.84)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Text(numberText)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .monospacedDigit()
                    .foregroundColor(Color.white.opacity(isDimmed ? 0.18 : 0.32))
                    .blendMode(.plusLighter)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

struct VibrantGlassCaption: View {
    let text: String
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    let tracking: CGFloat
    let opacity: Double
    let lightTint: Color

    var body: some View {
        ZStack {
            Text(text)
                .font(.system(size: size, weight: weight, design: design))
                .tracking(tracking)
                .foregroundColor(lightTint.opacity(opacity * 0.45))
                .blur(radius: 2.5)
                .blendMode(.plusLighter)
            Text(text)
                .font(.system(size: size, weight: weight, design: design))
                .tracking(tracking)
                .foregroundColor(Color.white.opacity(opacity * 0.78))
            Text(text)
                .font(.system(size: size, weight: weight, design: design))
                .tracking(tracking)
                .foregroundColor(Color.white.opacity(opacity * 0.34))
                .blendMode(.plusLighter)
        }
    }
}

struct HeroTypographyOverlay: View {
    let widget: WidgetInstanceConfig
    let fraction: Double
    let secondaryFraction: Double
    let percentText: String
    let groupCode: String
    let resetText: String
    let sourceBadge: String
    let tokens: MountainSkinTokens
    let onToggleWindow: () -> Void

    var body: some View {
        let windowTagLower = widget.primaryWindow.shortTag.lowercased()
        let numericOnly = percentText.replacingOccurrences(of: "%", with: "")

        VStack(alignment: .center, spacing: 0) {
            VStack(alignment: .center, spacing: 5) {
                // Tap directly on "5h·99" / "1w·72" to toggle 5h <-> 1w!
                Button(action: onToggleWindow) {
                    LiquidGlassSplitHeroText(
                        windowTag: windowTagLower,
                        numberText: numericOnly,
                        fontSize: widget.style.frameShape == .tallCard ? 30 : 29,
                        weight: .light,
                        tracking: 4.8,
                        prefixTint: tokens.deepPrefixTint,
                        skyTint: tokens.skyHorizon,
                        warmLight: tokens.brightHighlight,
                        isDimmed: fraction < 0.05
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L10n.helpToggleMetricWindow)

                if fraction < 0.02 {
                    VibrantGlassCaption(
                        text: L10n.countdownToDawn(resetText),
                        size: 8.6,
                        weight: .regular,
                        design: .rounded,
                        tracking: 2.0,
                        opacity: 0.44,
                        lightTint: tokens.brightHighlight
                    )
                } else {
                    HStack(spacing: 5) {
                        VibrantGlassCaption(
                            text: "\(groupCode) · \(resetText)",
                            size: 8.6,
                            weight: .medium,
                            design: .rounded,
                            tracking: 1.8,
                            opacity: 0.52,
                            lightTint: tokens.brightHighlight
                        )
                        if sourceBadge == "DEMO" {
                            Text("DEMO")
                                .font(.system(size: 6.6, weight: .medium, design: .monospaced))
                                .tracking(0.8)
                                .foregroundColor(tokens.brightHighlight.opacity(0.62))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(0.06))
                                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
                                )
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 14)
            .padding(.top, widget.style.frameShape == .squircle ? 20 : (widget.style.frameShape == .circle ? 28 : 24))

            Spacer()

            if fraction < 0.02 && widget.style.frameShape == .circle {
                VibrantGlassCaption(
                    text: widget.style.peak.localizedName,
                    size: 8.8,
                    weight: .regular,
                    design: .rounded,
                    tracking: 2.4,
                    opacity: 0.36,
                    lightTint: tokens.brightHighlight
                )
                .padding(.bottom, 18)
            }
        }
    }
}

// MARK: - Shared Atmospheric Canvas Primitives

private func drawGoldenLightBlade(ctx: inout GraphicsContext, size: CGSize, y: Double, intensity: Double) {
    // Ultra-subtle alpine sunlight terminator (whisper-soft ambient transition, never harsh/laser-like)
    let auraRect = CGRect(x: 0, y: y - 4.5, width: size.width, height: 9)
    ctx.fill(
        Path(auraRect),
        with: .linearGradient(
            Gradient(colors: [
                .clear,
                Color(red: 1.0, green: 0.84, blue: 0.48).opacity(0.18 * intensity),
                Color(red: 1.0, green: 0.92, blue: 0.68).opacity(0.28 * intensity),
                Color(red: 1.0, green: 0.84, blue: 0.48).opacity(0.18 * intensity),
                .clear
            ]),
            startPoint: CGPoint(x: size.width * 0.5, y: y - 4.5),
            endPoint: CGPoint(x: size.width * 0.5, y: y + 4.5)
        )
    )
    var line = Path()
    line.move(to: CGPoint(x: 0, y: y))
    line.addLine(to: CGPoint(x: size.width, y: y))
    ctx.stroke(
        line,
        with: .linearGradient(
            Gradient(colors: [
                .clear,
                Color(red: 1.0, green: 0.90, blue: 0.66).opacity(0.45 * intensity),
                Color(red: 1.0, green: 0.95, blue: 0.80).opacity(0.72 * intensity),
                Color(red: 1.0, green: 0.90, blue: 0.66).opacity(0.45 * intensity),
                .clear
            ]),
            startPoint: CGPoint(x: 0, y: y),
            endPoint: CGPoint(x: size.width, y: y)
        ),
        lineWidth: 0.75
    )
}

private func drawStarfield(
    ctx: inout GraphicsContext,
    size: CGSize,
    opacity: Double,
    phase: Double,
    maxYRatio: Double,
    seedOffset: Int,
    sparkleStars: Bool = false
) {
    let count = sparkleStars ? 14 : 38
    for i in 0..<count {
        let h1 = sin(Double(i + seedOffset) * 12.9898) * 43758.5453
        let h2 = sin(Double(i + seedOffset) * 78.233) * 24634.6345
        let h3 = sin(Double(i + seedOffset) * 39.425) * 18291.3211
        let nx = h1 - floor(h1)
        let ny = (h2 - floor(h2)) * maxYRatio
        let nr = h3 - floor(h3)

        let twinkle = 0.55 + 0.45 * sin(phase * (1.2 + nr * 1.8) + Double(i))
        let starAlpha = opacity * (0.35 + 0.65 * nr) * twinkle
        let x = nx * size.width
        let y = ny * size.height

        if sparkleStars && i % 5 == 0 {
            let arm = 3.2 + nr * 2.0
            var cross = Path()
            cross.move(to: CGPoint(x: x - arm, y: y))
            cross.addLine(to: CGPoint(x: x + arm, y: y))
            cross.move(to: CGPoint(x: x, y: y - arm))
            cross.addLine(to: CGPoint(x: x, y: y + arm))
            ctx.stroke(cross, with: .color(Color.white.opacity(starAlpha)), lineWidth: 0.8)
            ctx.fill(Path(ellipseIn: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)), with: .color(Color.white.opacity(starAlpha)))
        } else {
            let r = 0.6 + nr * 1.1
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color.white.opacity(starAlpha)))
        }
    }
}

private func drawSeamlessClouds(ctx: inout GraphicsContext, size: CGSize, fraction: Double, phase: Double) {
    let cloudVis: Double = (fraction < 0.15) ? (fraction / 0.15 * 0.18) : (fraction < 0.75 ? 0.22 : max(0, (1.0 - fraction) / 0.25 * 0.14))
    guard cloudVis > 0.01 else { return }
    let rect = CGRect(origin: .zero, size: size)
    let drift = sin(phase * 0.18) * 10.0
    let cColor = Color(red: 0.62, green: 0.58, blue: 0.74).opacity(cloudVis)
    let puffs: [(Double, Double, Double)] = [(0.76, 0.26, 0.36), (0.26, 0.34, 0.32), (0.64, 0.42, 0.30)]
    for (idx, p) in puffs.enumerated() {
        let cx = p.0 * size.width + (idx % 2 == 0 ? drift : -drift * 0.7)
        let cy = p.1 * size.height
        ctx.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [cColor, cColor.opacity(0.32), .clear]),
                center: CGPoint(x: cx, y: cy),
                startRadius: 2,
                endRadius: p.2 * size.width
            )
        )
    }
}

private func drawCrescentMoon(ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, opacity: Double, skyColor: Color) {
    let moonRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    ctx.fill(Path(ellipseIn: moonRect), with: .color(Color(red: 0.86, green: 0.90, blue: 0.98).opacity(opacity)))
    let cutoutRect = CGRect(x: center.x - radius * 0.58, y: center.y - radius * 1.15, width: radius * 1.9, height: radius * 1.9)
    ctx.fill(Path(ellipseIn: cutoutRect), with: .color(skyColor))
}
