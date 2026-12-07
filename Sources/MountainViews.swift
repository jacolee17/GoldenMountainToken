import SwiftUI
import AppKit

// macOS 27 SDK defines @State as a macro whose SwiftUIMacros plugin only ships with full Xcode.
// Aliasing the underlying property wrapper keeps builds working with standalone Command Line Tools
// across both older (macOS 14-26) and newer (macOS 27+) SDKs.
private typealias ViewState<Value> = SwiftUI.State<Value>

// MARK: - Unified Composable Mix-and-Match Mountain Widget View
// Supports ANY combination of:
//   11 Famous Peaks (Meili / Fuji / Everest / Matterhorn / Gongga / Jambeyang / King's Peak / Kula Kangri / Chomo Lonzo / Tsho Shurima / Zhudong Co)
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
        let cardSize = CGSize(width: shape.compactSize.width, height: shape.compactSize.height)
        let isLG = tokens.isPureLiquidGlass
        let isThangka = tokens.isThangka
        let thangkaGold = Color(red: 0.94, green: 0.78, blue: 0.38)

        let foregroundContent = ZStack {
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

        if isLG {
            // Native macOS 26/27 Liquid Glass composition:
            // Keep NSGlassEffectView UNCLIPPED in `.background` so WindowServer renders its full continuous-curve
            // edge refraction & native bezel, clip only the inner sky/mountain/text layers, and finish with
            // the macOS 27 analytical SDF optical rim (darkened separation edge + sharper overhead/corner speculars).
            ZStack {
                LiquidGlassBackdropLayer(
                    isOffscreenPreview: isPreview,
                    daylight: frac,
                    glassOpacity: tokens.glassDensity,
                    cornerRadius: shapeCornerRadius,
                    isCircle: shape == .circle,
                    isPink: tokens.isPinkAlpenglow
                )

                Group {
                    if shape == .circle {
                        foregroundContent.clipShape(Circle())
                    } else {
                        foregroundContent.clipShape(RoundedRectangle(cornerRadius: shapeCornerRadius, style: .continuous))
                    }
                }

                LiquidGlassOpticalRimView(
                    cardSize: cardSize,
                    cornerRadius: shapeCornerRadius,
                    isCircle: shape == .circle,
                    isPink: tokens.isPinkAlpenglow,
                    isNight: frac < 0.08,
                    isOffscreenPreview: isPreview,
                    isHovering: isHovering
                )
                .allowsHitTesting(false)
            }
        } else {
            switch shape {
            case .circle:
                foregroundContent
                    .clipShape(Circle())
                    .overlay(
                        Circle().strokeBorder(
                            LinearGradient(
                                colors: isThangka
                                    ? [thangkaGold.opacity(0.75), Color(red: 0.72, green: 0.48, blue: 0.18).opacity(0.45), thangkaGold.opacity(0.72)]
                                    : [Color.white.opacity(0.32), Color.white.opacity(0.10), tokens.primaryAccent.opacity(frac < 0.05 ? 0.34 : 0.55), Color.white.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? 1.8 : 2.1
                        )
                    )
                    .overlay(
                        Circle()
                            .inset(by: 4.5)
                            .strokeBorder(isThangka ? thangkaGold.opacity(0.38) : .clear, lineWidth: 0.7)
                    )

            case .squircle:
                let rr = RoundedRectangle(cornerRadius: 40, style: .continuous)
                foregroundContent
                    .clipShape(rr)
                    .overlay(
                        rr.strokeBorder(
                            LinearGradient(
                                colors: isThangka
                                    ? [thangkaGold.opacity(0.75), Color(red: 0.70, green: 0.45, blue: 0.18).opacity(0.42), thangkaGold.opacity(0.68)]
                                    : [Color.white.opacity(0.36), Color.white.opacity(0.10), tokens.primaryAccent.opacity(0.24), Color.white.opacity(0.14)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? 1.6 : 1.25
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 35.5, style: .continuous)
                            .inset(by: 4.5)
                            .strokeBorder(isThangka ? thangkaGold.opacity(0.36) : .clear, lineWidth: 0.7)
                    )

            case .tallCard:
                let rr = RoundedRectangle(cornerRadius: 32, style: .continuous)
                foregroundContent
                    .clipShape(rr)
                    .overlay(
                        rr.strokeBorder(
                            LinearGradient(
                                colors: isThangka
                                    ? [thangkaGold.opacity(0.78), Color(red: 0.68, green: 0.44, blue: 0.18).opacity(0.42), thangkaGold.opacity(0.72)]
                                    : [Color.white.opacity(0.26), Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? 1.6 : 0.95
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 27.5, style: .continuous)
                            .inset(by: 4.5)
                            .strokeBorder(isThangka ? thangkaGold.opacity(0.36) : .clear, lineWidth: 0.7)
                    )
            }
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
                // Luminous Rising Alpine Sun behind summit when >55% (warm corona + feathered limb, zero flat gray disc)
                if fraction > 0.55 {
                    let glassSunScale: Double = tokens.isPureLiquidGlass ? (0.45 + 0.55 * tokens.glassDensity) : 1.0
                    drawRisingAlpineSun(
                        ctx: &ctx,
                        size: size,
                        fraction: fraction,
                        isPink: tokens.isPinkAlpenglow,
                        isThangka: tokens.isThangka,
                        intensityScale: glassSunScale
                    )
                }
                // Delicate High-Altitude Crescent Moon & Pinpoint Alpine Stars at night (zero opaque sky-color cutout!)
                if tokens.starOpacity > 0.02 {
                    let moonCenter = CGPoint(x: size.width * 0.21, y: size.height * 0.335)
                    let moonRadius: CGFloat = 3.7
                    drawStarfield(
                        ctx: &ctx,
                        size: size,
                        opacity: tokens.starOpacity,
                        phase: phase,
                        maxYRatio: 0.48,
                        seedOffset: 73,
                        sparkleStars: true,
                        avoidCenter: moonCenter,
                        avoidRadius: moonRadius * 4.0
                    )
                    drawCrescentMoon(
                        ctx: &ctx,
                        center: moonCenter,
                        radius: moonRadius,
                        opacity: tokens.starOpacity * 0.90
                    )
                }

            case .minimal:
                break
            }
        }
    }
}

// MARK: - Layer 2A: Photorealistic Mountain Mask Layer (Works for ALL 11 Peaks + All 3 Empty Styles!)

struct PhotorealisticMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    var body: some View {
        let assets = MountainAssetRegistry.shared.assets(for: style.peak)
        // Gently lower ultra-tall spires (e.g. Matterhorn) inside compact cards while keeping prominent Kawagarbo & Gongga tall
        let yPushRatio: Double = (style.frameShape == .tallCard) ? 0.14 : (assets.peakTopNormalized < 0.275 ? 0.08 : 0.0)
        let effectivePeakTop = min(0.65, assets.peakTopNormalized + yPushRatio)
        let mirrorMetrics = style.peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = min(0.95, (mirrorMetrics?.shoreNorm ?? 0.654) + yPushRatio)
        let snowBaseNorm: Double? = mirrorMetrics?.snowBaseNorm.map { min(shoreNorm, $0 + yPushRatio) }
        let reflBottomNorm: Double? = mirrorMetrics?.reflBottomNorm.map { min(0.99, $0 + yPushRatio) }

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let yOffset = h * yPushRatio
            let coldVisibility = min(1.0, fraction / 0.14)
            let warmStops = alpenglowMaskStops(
                fraction: fraction,
                effectivePeakTop: effectivePeakTop,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                snowBaseNorm: snowBaseNorm,
                reflBottomNorm: reflBottomNorm,
                inverted: false
            )
            let unlitStops = alpenglowMaskStops(
                fraction: fraction,
                effectivePeakTop: effectivePeakTop,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                snowBaseNorm: snowBaseNorm,
                reflBottomNorm: reflBottomNorm,
                inverted: true
            )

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

                // Golden Alpenglow Snow Mountain — smooth atmospheric cubic dissolve ("渐渐消隐")
                // and symmetric Boyongcuo / Pumo Yumco mirror-lake reflection for Yangmaiyong & Kula Kangri!
                if let goldImg = assets.golden, fraction > 0.005 {
                    Image(nsImage: goldImg)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(width: w, height: h).offset(y: yOffset).clipped()
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: warmStops),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: w, height: h)
                        )
                }

                // Crisp Icy Moonlight Mountain Ridge Rim fading smoothly over the unlit upper peaks
                if let ridgeImg = assets.ridgeOutline {
                    let baseRim: Double = (style.emptyStyle == .hollowWire)
                        ? (fraction < 0.985 ? 0.94 : 0.0)
                        : (fraction < 0.85 ? min(1.0, (0.85 - fraction) / 0.85) * 0.88 : 0.0)
                    if baseRim > 0.01 {
                        Image(nsImage: ridgeImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: unlitStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(width: w, height: h)
                            )
                            .opacity(baseRim)
                    }
                }

                // Optional whisper-subtle horizontal sunlight terminator line
                if style.showLightBlade && fraction > 0.015 && fraction < 0.985 {
                    Canvas { ctx, size in
                        drawAlpenglowTerminator(
                            ctx: &ctx,
                            size: size,
                            fraction: fraction,
                            effectivePeakTop: effectivePeakTop,
                            isMirrorLake: isMirrorLake,
                            shoreNorm: shoreNorm,
                            snowBaseNorm: snowBaseNorm,
                            reflBottomNorm: reflBottomNorm,
                            intensity: 0.30
                        )
                    }
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }
}

// MARK: - Layer 2B: Vector Sculpted Glass / Eastern Shan-Shui Layer (All 11 Famous Peaks!)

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
            let mirrorMetrics = style.peak.mirrorLakeMetrics
            let isMirrorLake = (mirrorMetrics != nil)
            let shoreNorm = mirrorMetrics?.shoreNorm ?? 0.654
            let snowBaseNorm = mirrorMetrics?.snowBaseNorm
            let reflBottomNorm = mirrorMetrics?.reflBottomNorm
            let warmStops = alpenglowMaskStops(
                fraction: fraction,
                effectivePeakTop: profile.peakTopRatio,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                snowBaseNorm: snowBaseNorm,
                reflBottomNorm: reflBottomNorm,
                inverted: false
            )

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

            // 2. Filled Golden Alpenglow Region — smooth gradual dissolve ("渐渐消隐") & mirror-lake sync
            if fraction > 0.005 {
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)
                    drawVectorFacets(ctx: &layer, size: size, profile: profile, warm: true, isShanShui: isShanShui, daylight: fraction, alpha: 1.0)
                    layer.blendMode = .destinationIn
                    layer.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: warmStops),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )
                }
            }

            // 3. Mountain Contour & Wireframe Ribs (especially striking in HollowWire & 0% Night!)
            if style.emptyStyle == .hollowWire && fraction < 0.985 {
                let wireAlpha = 0.48 + (1.0 - fraction) * 0.44
                let unlitStops = alpenglowMaskStops(
                    fraction: fraction,
                    effectivePeakTop: profile.peakTopRatio,
                    isMirrorLake: isMirrorLake,
                    shoreNorm: shoreNorm,
                    snowBaseNorm: snowBaseNorm,
                    reflBottomNorm: reflBottomNorm,
                    inverted: true
                )
                ctx.drawLayer { layer in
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
                    layer.blendMode = .destinationIn
                    layer.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: unlitStops),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )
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

            // 4. Optional Whisper-Subtle Horizontal Sunlight Terminator Line
            if style.showLightBlade {
                drawAlpenglowTerminator(
                    ctx: &ctx,
                    size: size,
                    fraction: fraction,
                    effectivePeakTop: profile.peakTopRatio,
                    isMirrorLake: isMirrorLake,
                    shoreNorm: shoreNorm,
                    snowBaseNorm: snowBaseNorm,
                    reflBottomNorm: reflBottomNorm,
                    intensity: 0.28
                )
            }

            // 5. Render-Style Base Mist Accent (cool twilight mist for Meili/Gongga, clean mirror lake for sacred-lake peaks)
            if isShanShui {
                let mistShift = sin(phase * 0.28) * 6.0
                let bandColor = fraction < 0.15 ? Color.white.opacity(0.14) : Color.white.opacity(0.38)
                let band1 = CGRect(x: -10 + mistShift, y: size.height * 0.835, width: size.width * 0.78, height: 3.2)
                let band2 = CGRect(x: size.width * 0.24 - mistShift, y: size.height * 0.880, width: size.width * 0.82, height: 3.2)
                ctx.fill(Path(band1), with: .linearGradient(Gradient(colors: [bandColor, bandColor.opacity(0.55), .clear]), startPoint: CGPoint(x: band1.minX, y: band1.midY), endPoint: CGPoint(x: band1.maxX, y: band1.midY)))
                ctx.fill(Path(band2), with: .linearGradient(Gradient(colors: [.clear, bandColor.opacity(0.55), bandColor]), startPoint: CGPoint(x: band2.minX, y: band2.midY), endPoint: CGPoint(x: band2.maxX, y: band2.midY)))
            } else if fraction > 0.08 && !isMirrorLake {
                let mistStrength = min(1.0, (fraction - 0.08) / 0.85)
                let drift = sin(phase * 0.35) * 9.0
                let isCoolMistPeak = (style.peak == .meili || style.peak == .gongga)
                let mistColor: Color
                if isCoolMistPeak {
                    mistColor = Color(red: 0.72, green: 0.80, blue: 0.90)
                } else if style.peak.isPinkAlpenglow {
                    mistColor = RGBColor.daylight3(
                        night: RGBColor(r: 0.18, g: 0.15, b: 0.28),
                        dusk:  RGBColor(r: 0.88, g: 0.52, b: 0.62),
                        dawn:  RGBColor(r: 1.00, g: 0.78, b: 0.80),
                        level: fraction
                    )
                } else {
                    mistColor = RGBColor.daylight3(
                        night: RGBColor(r: 0.16, g: 0.19, b: 0.28),
                        dusk:  RGBColor(r: 0.82, g: 0.58, b: 0.34),
                        dawn:  RGBColor(r: 1.00, g: 0.88, b: 0.64),
                        level: fraction
                    )
                }
                let mistAlphaScale = isCoolMistPeak ? 0.52 : 1.0
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [.clear, mistColor.opacity(0.22 * mistStrength * mistAlphaScale), mistColor.opacity(0.64 * mistStrength * mistAlphaScale)]),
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
                            Gradient(colors: [mistColor.opacity(0.42 * mistStrength * mistAlphaScale), mistColor.opacity(0.12 * mistStrength * mistAlphaScale), .clear]),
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

// MARK: - Authentic macOS 26/27 Native NSGlassEffectView (Full-Strength .clear Optical Lensing -> .regular Crossfade, macOS 14-15 Fallback)

@available(macOS 26.0, *)
struct SingleNSGlassView: NSViewRepresentable {
    let style: NSGlassEffectView.Style
    var cornerRadius: CGFloat
    var tintColor: NSColor?

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        view.style = style
        view.cornerRadius = cornerRadius
        view.tintColor = tintColor
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        if nsView.style != style { nsView.style = style }
        if abs(nsView.cornerRadius - cornerRadius) > 0.25 { nsView.cornerRadius = cornerRadius }
        if !Self.colorsMatch(nsView.tintColor, tintColor) {
            nsView.tintColor = tintColor
        }
    }

    private static func colorsMatch(_ lhs: NSColor?, _ rhs: NSColor?) -> Bool {
        if lhs == nil && rhs == nil { return true }
        guard let a = lhs?.usingColorSpace(.sRGB), let b = rhs?.usingColorSpace(.sRGB) else {
            return lhs == rhs
        }
        return abs(a.redComponent - b.redComponent) < 0.008
            && abs(a.greenComponent - b.greenComponent) < 0.008
            && abs(a.blueComponent - b.blueComponent) < 0.008
            && abs(a.alphaComponent - b.alphaComponent) < 0.008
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
    var glassOpacity: Double // 0.00 (100% .clear macOS 27 optical lens) ... 1.00 (100% .regular frosted)
    var daylight: Double
    var isPink: Bool = false

    var body: some View {
        let g = min(max(glassOpacity, 0.0), 1.0)
        // macOS 27 Golden Gate optical curve:
        // Keep base `.clear` NSGlassEffectView at FULL opacity (1.0) across the entire slider so
        // WindowServer renders 100% native hardware wallpaper refraction, darkened outer separation edge,
        // and brighter adaptive specular highlights even at 0% ultra-clear!
        // Smoothly crossfade `.regular` diffusion on top as glassOpacity increases (0.20 -> 1.00).
        let regT = min(max((g - 0.20) / 0.80, 0.0), 1.0)
        let regularBlend = regT * regT * (3.0 - 2.0 * regT)

        let clearTint: NSColor? = (daylight < 0.08)
            ? NSColor(srgbRed: 0.04, green: 0.06, blue: 0.14, alpha: CGFloat(0.10 * (1.0 - regularBlend)))
            : nil

        let regularTint: NSColor? = {
            guard regularBlend > 0.01 else { return nil }
            if daylight < 0.08 {
                return NSColor(srgbRed: 0.04, green: 0.06, blue: 0.14, alpha: CGFloat(0.20 + 0.34 * g))
            } else if daylight < 0.55 {
                return isPink
                    ? NSColor(srgbRed: 0.26, green: 0.20, blue: 0.36, alpha: CGFloat(0.22 * regT))
                    : NSColor(srgbRed: 0.20, green: 0.22, blue: 0.34, alpha: CGFloat(0.22 * regT))
            } else {
                return isPink
                    ? NSColor(srgbRed: 0.94, green: 0.76, blue: 0.84, alpha: CGFloat(0.16 * regT))
                    : NSColor(srgbRed: 0.96, green: 0.84, blue: 0.66, alpha: CGFloat(0.16 * regT))
            }
        }()

        if #available(macOS 26.0, *) {
            ZStack {
                SingleNSGlassView(style: .clear, cornerRadius: cornerRadius, tintColor: clearTint)

                if regularBlend > 0.005 {
                    SingleNSGlassView(style: .regular, cornerRadius: cornerRadius, tintColor: regularTint)
                        .opacity(regularBlend)
                }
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
    let glassOpacity: Double // 0.00 (ultra-clear macOS 27 optical lens) ... 1.00 (dense frosted glass)
    var cornerRadius: CGFloat = 40
    var isCircle: Bool = false
    var isPink: Bool = false

    var body: some View {
        let g = min(max(glassOpacity, 0.00), 1.00)
        ZStack {
            if isOffscreenPreview {
                let previewFill = LinearGradient(
                    colors: [
                        Color.white.opacity(0.06 + 0.20 * g),
                        Color.white.opacity(0.02 + 0.09 * g),
                        Color.white.opacity(0.05 + 0.16 * g)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                if isCircle {
                    previewFill.clipShape(Circle())
                } else {
                    previewFill.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            } else {
                NativeMacOSLiquidGlass(
                    cornerRadius: cornerRadius,
                    glassOpacity: g,
                    daylight: daylight,
                    isPink: isPink
                )
            }

            // Delicate overhead vertical dome sheen matching macOS 27's sharper vertical light angle
            // (vanishes cleanly near 0% clear so hardware refraction stays crystal-sharp).
            if g > 0.04 {
                let sheen = LinearGradient(
                    colors: [
                        Color.white.opacity(0.09 * g),
                        .clear,
                        Color.white.opacity(0.03 * g)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                if isCircle {
                    sheen.clipShape(Circle())
                } else {
                    sheen.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            }
        }
    }
}

// MARK: - macOS 27 (Golden Gate) Analytical SDF Optical Liquid Glass Rim Cache
// Renders a razor-thin Retina @2x optical hairline driven by true SDF surface-normal curvature atan2(ny, nx):
//   1. Ultra-fine darkened outer separation hairline (~0.35pt — crisp depth separation on light & dark wallpapers)
//   2. Razor-crisp overhead (-90°) + diagonal corner (-135° / +45°) specular hairline (~0.75pt), tapering near-invisible on straight sides
//   3. Subtle micro-Fresnel tint whisper tightly hugging the hairline (no thick double-ring stacking on native NSGlassEffectView)
//   4. Strictly zero alpha inside the card (> 2.4pt on macOS 26/27, > 3.8pt fallback) so hardware glass stays sleek & pure!

final class LiquidGlassOpticalRimCache {
    static let shared = LiquidGlassOpticalRimCache()

    private struct Key: Hashable {
        let w: Int
        let h: Int
        let r: Int
        let isCircle: Bool
        let isPink: Bool
        let isNight: Bool
        let nativeGlass: Bool
    }

    private var cache: [Key: NSImage] = [:]

    func rimImage(
        cardSize: CGSize,
        cornerRadius: CGFloat,
        isCircle: Bool,
        isPink: Bool,
        isNight: Bool,
        nativeGlass: Bool
    ) -> NSImage {
        let key = Key(
            w: max(16, Int(cardSize.width.rounded())),
            h: max(16, Int(cardSize.height.rounded())),
            r: max(2, Int(cornerRadius.rounded())),
            isCircle: isCircle,
            isPink: isPink,
            isNight: isNight,
            nativeGlass: nativeGlass
        )
        if let existing = cache[key] { return existing }

        let img = renderOpticalRim(
            cardW: CGFloat(key.w),
            cardH: CGFloat(key.h),
            radius: CGFloat(key.r),
            isCircle: isCircle,
            isPink: isPink,
            isNight: isNight,
            nativeGlass: nativeGlass
        )
        if cache.count > 64 { cache.removeAll() }
        cache[key] = img
        return img
    }

    @inline(__always)
    private static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    @inline(__always)
    private static func roundedRectSDF(px: Double, py: Double, cx: Double, cy: Double, halfW: Double, halfH: Double, r: Double) -> Double {
        let bx = max(0.0, halfW - r)
        let by = max(0.0, halfH - r)
        let qx = abs(px - cx) - bx
        let qy = abs(py - cy) - by
        return hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r
    }

    private func renderOpticalRim(
        cardW: CGFloat,
        cardH: CGFloat,
        radius: CGFloat,
        isCircle: Bool,
        isPink: Bool,
        isNight: Bool,
        nativeGlass: Bool
    ) -> NSImage {
        let scale = 2.0
        let totalW = Double(cardW)
        let totalH = Double(cardH)
        let pxW = max(1, Int((totalW * scale).rounded()))
        let pxH = max(1, Int((totalH * scale).rounded()))

        let cx = totalW * 0.5
        let cy = totalH * 0.5
        let halfW = totalW * 0.5
        let halfH = totalH * 0.5
        let effectiveR = isCircle ? min(halfW, halfH) : min(Double(radius), min(halfW, halfH))

        // On live macOS 26/27, NSGlassEffectView already draws the real hardware refractive bevel.
        // Keep our SDF optical finish razor-thin (~0.8pt hairline + subtle 0.4pt outer separation dark edge)
        // so it sharpens macOS 27's specular corners without ever feeling thick or heavy!
        let specularBoost: Double = isNight ? 0.82 : 1.00
        let maxInwardPt: Double = nativeGlass ? 2.4 : 3.8

        var outBytes = [UInt8](repeating: 0, count: pxW * pxH * 4)

        for y in 0..<pxH {
            let py = (Double(y) + 0.5) / scale
            let fy = Double(y)
            let rowBase = y * pxW * 4
            for x in 0..<pxW {
                let px = (Double(x) + 0.5) / scale
                let d = Self.roundedRectSDF(px: px, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                if d > 0.55 || d < -maxInwardPt { continue }

                let inward = -d

                // True outward surface normal via finite-difference SDF gradient
                let eps = 0.35
                let gx = Self.roundedRectSDF(px: px + eps, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                       - Self.roundedRectSDF(px: px - eps, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                let gy = Self.roundedRectSDF(px: px, py: py + eps, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                       - Self.roundedRectSDF(px: px, py: py - eps, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                let gl = hypot(gx, gy) + 1e-6
                let nx = gx / gl
                let ny = gy / gl
                // CGImage y=0 is top: top = -90°, TL = -135°, BR = +45°, bottom = +90°
                let ang = atan2(ny, nx)

                func lobe(_ deg: Double, _ power: Double) -> Double {
                    let c = max(0.0, cos(ang - deg * (.pi / 180.0)))
                    return pow(c, power)
                }

                // Tight macOS 27 corner + overhead specular lobes; straight side walls fade almost invisible (~0.04)
                let lobeTop = lobe(-90.0, 5.2)
                let lobeTL  = lobe(-135.0, 5.4)
                let lobeBR  = lobe(45.0, 5.8)
                let lobeBot = lobe(90.0, 6.2)
                let lobeTR  = lobe(-42.0, 8.0)
                let lobeBL  = lobe(138.0, 8.0)

                let upperEnergy = min(1.0, lobeTL * 0.88 + lobeTop * 0.44)
                let lowerEnergy = min(1.0, lobeBR * 0.74 + lobeBot * 0.28)
                let specEnv = min(1.0, 0.04 + upperEnergy * 0.94 + lowerEnergy * 0.72 + lobeTR * 0.10 + lobeBL * 0.08)

                var rAcc = 0.0
                var gAcc = 0.0
                var bAcc = 0.0
                var aAcc = 0.0

                func blendOver(_ cr: Double, _ cg: Double, _ cb: Double, _ alphaIn: Double) {
                    let a = min(max(alphaIn, 0.0), 1.0)
                    if a <= 0.0005 { return }
                    let outA = a + aAcc * (1.0 - a)
                    if outA > 1e-5 {
                        rAcc = (cr * a + rAcc * aAcc * (1.0 - a)) / outA
                        gAcc = (cg * a + gAcc * aAcc * (1.0 - a)) / outA
                        bAcc = (cb * a + bAcc * aAcc * (1.0 - a)) / outA
                        aAcc = outA
                    }
                }

                // 1) Whisper-thin inner glass glow ONLY in non-native fallback / offscreen preview (never stacks on macOS 26/27!)
                if !nativeGlass && inward >= 0.7 && inward <= 3.6 {
                    let menProf = Self.smoothstep(0.7, 1.3, inward) * pow(1.0 - Self.smoothstep(1.3, 3.6, inward), 1.8)
                    let menA = menProf * (0.02 + 0.16 * upperEnergy + 0.12 * lowerEnergy) * specularBoost
                    let wWarm = lowerEnergy / (upperEnergy + lowerEnergy + 0.01)
                    let mr = 0.92 * (1.0 - wWarm) + 1.00 * wWarm
                    let mg = 0.97 * (1.0 - wWarm) + (isPink ? 0.86 : 0.91) * wWarm
                    let mb = 1.00 * (1.0 - wWarm) + (isPink ? 0.92 : 0.80) * wWarm
                    blendOver(mr, mg, mb, menA)
                }

                // 2) Micro-Fresnel tint whisper tightly hugging the hairline (0.55 .. 1.65pt inward)
                if inward >= 0.55 && inward <= 1.75 {
                    let dispProf = Self.smoothstep(0.55, 0.95, inward) * (1.0 - Self.smoothstep(1.05, 1.75, inward))
                    let dispScale = nativeGlass ? 0.18 : 0.26
                    if upperEnergy > 0.14 {
                        blendOver(0.62, 0.90, 1.00, dispProf * upperEnergy * dispScale)
                    }
                    if lowerEnergy > 0.14 {
                        if isPink {
                            blendOver(1.00, 0.76, 0.85, dispProf * lowerEnergy * dispScale)
                        } else {
                            blendOver(1.00, 0.86, 0.68, dispProf * lowerEnergy * dispScale)
                        }
                    }
                }

                // 3) Razor-thin macOS 27 Specular Hairline (0.20 .. 1.05pt inward — crisp ~0.75pt peak at corners!)
                if inward >= 0.18 && inward <= 1.20 {
                    let peakW = 0.56 + 0.28 * max(upperEnergy, lowerEnergy)
                    let rimProf = Self.smoothstep(0.18, 0.42, inward) * (1.0 - Self.smoothstep(peakW * 0.70, peakW + 0.22, inward))
                    let rimA = rimProf * specEnv * (nativeGlass ? 0.78 : 0.94) * specularBoost
                    blendOver(1.0, 1.0, 1.0, rimA)
                }

                // 4) Ultra-fine macOS 27 Darkened Outer Separation Hairline (-0.25 .. +0.35pt at exact boundary)
                if inward >= -0.28 && inward <= 0.36 {
                    let outProf = Self.smoothstep(-0.28, 0.02, inward) * (1.0 - Self.smoothstep(0.12, 0.36, inward))
                    let edgeDarkA = outProf * (nativeGlass ? (isNight ? 0.28 : 0.22) : (isNight ? 0.38 : 0.30))
                    blendOver(0.02, 0.035, 0.08, edgeDarkA)
                }

                if aAcc <= 0.001 { continue }

                // Interleaved Gradient Noise sub-LSB dither + premultiplied RGBA write
                let n1 = 0.06711056 * Double(x) + 0.00583715 * fy
                let f1 = n1 - floor(n1)
                let n2 = 52.9829189 * f1
                let ign = (n2 - floor(n2)) - 0.5

                let qa = min(max(Int((aAcc * 255.0 + ign * 0.75).rounded()), 0), 255)
                if qa == 0 { continue }
                let premulR = min(max(Int((rAcc * aAcc * 255.0 + ign * 0.5).rounded()), 0), qa)
                let premulG = min(max(Int((gAcc * aAcc * 255.0 + ign * 0.5).rounded()), 0), qa)
                let premulB = min(max(Int((bAcc * aAcc * 255.0 + ign * 0.5).rounded()), 0), qa)

                outBytes[rowBase + x * 4 + 0] = UInt8(premulR)
                outBytes[rowBase + x * 4 + 1] = UInt8(premulG)
                outBytes[rowBase + x * 4 + 2] = UInt8(premulB)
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

struct LiquidGlassOpticalRimView: View {
    let cardSize: CGSize
    let cornerRadius: CGFloat
    let isCircle: Bool
    let isPink: Bool
    let isNight: Bool
    let isOffscreenPreview: Bool
    var isHovering: Bool = false

    private var hasNativeGlass: Bool {
        if isOffscreenPreview { return false }
        if #available(macOS 26.0, *) { return true }
        return false
    }

    var body: some View {
        let img = LiquidGlassOpticalRimCache.shared.rimImage(
            cardSize: cardSize,
            cornerRadius: cornerRadius,
            isCircle: isCircle,
            isPink: isPink,
            isNight: isNight,
            nativeGlass: hasNativeGlass
        )
        let hoverOpacity: Double = hasNativeGlass ? (isHovering ? 0.80 : 0.56) : 1.00
        Image(nsImage: img)
            .interpolation(.high)
            .frame(width: cardSize.width, height: cardSize.height)
            .opacity(hoverOpacity)
            .animation(.easeOut(duration: 0.18), value: isHovering)
    }
}

// MARK: - Layer 2C: Pure macOS Liquid Glass Crystal Mountain Vessel (Preset D — All 11 Famous Peaks!)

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
            let mirrorMetrics = style.peak.mirrorLakeMetrics
            let isMirrorLake = (mirrorMetrics != nil)
            let shoreNorm = mirrorMetrics?.shoreNorm ?? 0.654
            let snowBaseNorm = mirrorMetrics?.snowBaseNorm
            let reflBottomNorm = mirrorMetrics?.reflBottomNorm
            let warmStops = alpenglowMaskStops(
                fraction: fraction,
                effectivePeakTop: profile.peakTopRatio,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                snowBaseNorm: snowBaseNorm,
                reflBottomNorm: reflBottomNorm,
                inverted: false
            )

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

            // 2. Filled Crystal Zone: Translucent Molten Liquid Gold refracting INSIDE the glass mountain
            //    with silky gradual fade-out ("渐渐消隐") & Boyongcuo / Pumo Yumco mirror-lake sync!
            if fraction > 0.005 {
                let fillScale = 0.52 + 0.48 * g
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)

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
                            startPoint: CGPoint(x: size.width * 0.5, y: size.height * profile.peakTopRatio),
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

                    layer.blendMode = .destinationIn
                    layer.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: warmStops),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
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

            if style.showLightBlade {
                drawAlpenglowTerminator(
                    ctx: &ctx,
                    size: size,
                    fraction: fraction,
                    effectivePeakTop: profile.peakTopRatio,
                    isMirrorLake: isMirrorLake,
                    shoreNorm: shoreNorm,
                    snowBaseNorm: snowBaseNorm,
                    reflBottomNorm: reflBottomNorm,
                    intensity: 0.28
                )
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
            let mirrorMetrics = style.peak.mirrorLakeMetrics
            let isMirrorLake = (mirrorMetrics != nil)
            let shoreNorm = mirrorMetrics?.shoreNorm ?? 0.654
            let snowBaseNorm = mirrorMetrics?.snowBaseNorm
            let reflBottomNorm = mirrorMetrics?.reflBottomNorm
            let warmStops = alpenglowMaskStops(
                fraction: fraction,
                effectivePeakTop: profile.peakTopRatio,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                snowBaseNorm: snowBaseNorm,
                reflBottomNorm: reflBottomNorm,
                inverted: false
            )
            let haloXRatio: Double
            switch style.peak {
            case .kulagangri:  haloXRatio = 0.78
            case .zhudongco:   haloXRatio = 0.76
            case .cuoxuerenma: haloXRatio = 0.52
            case .chomolonzo:  haloXRatio = 0.50
            case .yangmaiyong: haloXRatio = 0.55
            case .kingspeak:   haloXRatio = 0.49
            default:           haloXRatio = 0.50
            }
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

            // 4. Filled Lower Mountain Zone: Rich Mineral Pigment + 24K Gold-Leaf Thangka Mountain
            //    with silky gradual fade-out ("渐渐消隐") & Boyongcuo / Pumo Yumco mirror-lake sync!
            if fraction > 0.005 {
                ctx.drawLayer { layer in
                    layer.clip(to: mountainPath)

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
                        if isMirrorLake && idx == 5 {
                            // Sacred turquoise-lapis alpine mirror lake (Boyongcuo / Pumo Yumco / Tsho Shurima / Zhudong Co)
                            col = (style.peak == .yangmaiyong)
                                ? Color(red: 0.09, green: 0.27, blue: 0.36)
                                : Color(red: 0.08, green: 0.22, blue: 0.42)
                        } else if isMirrorLake && idx == 6 {
                            // Golden reflection shimmer on sacred alpine mirror lake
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

                    layer.blendMode = .destinationIn
                    layer.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: warmStops),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )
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

            // 6. Optional Whisper-Subtle Horizontal Gold Terminator Line
            if style.showLightBlade {
                drawAlpenglowTerminator(
                    ctx: &ctx,
                    size: size,
                    fraction: fraction,
                    effectivePeakTop: profile.peakTopRatio,
                    isMirrorLake: isMirrorLake,
                    shoreNorm: shoreNorm,
                    snowBaseNorm: snowBaseNorm,
                    reflBottomNorm: reflBottomNorm,
                    intensity: 0.28
                )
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

private func alpenglowSmoothstep(_ u: Double) -> Double {
    let t = max(0.0, min(1.0, u))
    return t * t * (3.0 - 2.0 * t)
}

/// Multi-stop cubic Hermite opacity mask for natural gradual alpenglow fade-out ("渐渐消隐").
/// When `isMirrorLake` is true (Yangmaiyong / 波拥措 & Kula Kangri / 普莫雍措), mirrors the transition
/// around `shoreNorm` so both the real snow peaks and their alpine lake reflection fade in optical lockstep.
/// Optional `snowBaseNorm` / `reflBottomNorm` map quota directly across the sunlit snow-wall band when dark
/// plateau foothills sit between the snowline and shoreline (Kula Kangri).
private func alpenglowMaskStops(
    fraction: Double,
    effectivePeakTop: Double,
    isMirrorLake: Bool,
    shoreNorm: Double = 0.654,
    snowBaseNorm: Double? = nil,
    reflBottomNorm: Double? = nil,
    inverted: Bool = false
) -> [Gradient.Stop] {
    let steps = 36
    let clampedFrac = max(0.0, min(1.0, fraction))
    let edgeTaper = min(1.0, min(clampedFrac, 1.0 - clampedFrac) / 0.14)
    let lowFade = (snowBaseNorm != nil) ? min(1.0, clampedFrac / 0.14) : 1.0
    var stops: [Gradient.Stop] = []
    stops.reserveCapacity(steps + 1)

    for i in 0...steps {
        let y = Double(i) / Double(steps)
        let warmAlpha: Double
        if clampedFrac <= 0.002 {
            warmAlpha = 0.0
        } else if clampedFrac >= 0.998 || (edgeTaper <= 0.001 && lowFade >= 0.999) {
            warmAlpha = clampedFrac >= 0.5 ? 1.0 : 0.0
        } else if isMirrorLake {
            let mtnBase = snowBaseNorm ?? shoreNorm
            let spanMtn = max(0.05, mtnBase - effectivePeakTop)
            let spanRefl = max(0.05, (reflBottomNorm ?? (shoreNorm + spanMtn)) - shoreNorm)
            let mtnFillY = mtnBase - clampedFrac * spanMtn
            let reflFillY = shoreNorm + clampedFrac * spanRefl
            let fadeMtn = max(0.004, spanMtn * (snowBaseNorm != nil ? 0.28 : 0.24) * edgeTaper)
            let fadeRefl = max(0.004, spanRefl * (snowBaseNorm != nil ? 0.26 : 0.24) * edgeTaper)
            if y <= shoreNorm {
                warmAlpha = alpenglowSmoothstep((y - (mtnFillY - fadeMtn)) / (2.0 * fadeMtn)) * lowFade
            } else {
                warmAlpha = alpenglowSmoothstep(((reflFillY + fadeRefl) - y) / (2.0 * fadeRefl)) * lowFade
            }
        } else {
            let fillNorm = 1.0 - clampedFrac * (1.0 - effectivePeakTop)
            let fadeUp = 0.125 * edgeTaper
            let fadeDown = 0.105 * edgeTaper
            let yTop = fillNorm - fadeUp
            let yBot = fillNorm + fadeDown
            warmAlpha = alpenglowSmoothstep((y - yTop) / max(0.004, yBot - yTop))
        }

        let finalAlpha: Double
        if inverted {
            finalAlpha = (isMirrorLake && y > shoreNorm) ? 0.0 : (1.0 - warmAlpha)
        } else {
            finalAlpha = warmAlpha
        }
        stops.append(Gradient.Stop(color: Color.white.opacity(finalAlpha), location: CGFloat(y)))
    }
    return stops
}

private func drawAlpenglowTerminator(
    ctx: inout GraphicsContext,
    size: CGSize,
    fraction: Double,
    effectivePeakTop: Double,
    isMirrorLake: Bool,
    shoreNorm: Double = 0.654,
    snowBaseNorm: Double? = nil,
    reflBottomNorm: Double? = nil,
    intensity: Double
) {
    guard fraction > 0.015 && fraction < 0.985 else { return }
    let edgeFade = min(1.0, min(fraction - 0.015, 0.985 - fraction) / 0.035)
    let effIntensity = intensity * edgeFade
    guard effIntensity > 0.005 else { return }

    if isMirrorLake {
        let mtnBase = snowBaseNorm ?? shoreNorm
        let spanMtn = max(0.05, mtnBase - effectivePeakTop)
        let spanRefl = max(0.05, (reflBottomNorm ?? (shoreNorm + spanMtn)) - shoreNorm)
        let mtnFillY = size.height * (mtnBase - fraction * spanMtn)
        let reflFillY = size.height * (shoreNorm + fraction * spanRefl)
        drawGoldenLightBlade(ctx: &ctx, size: size, y: mtnFillY, intensity: effIntensity)
        if reflFillY < size.height - 2.0 {
            drawGoldenLightBlade(ctx: &ctx, size: size, y: reflFillY, intensity: effIntensity * (snowBaseNorm != nil ? 0.50 : 0.62))
        }
    } else {
        let fillY = size.height * (1.0 - fraction * (1.0 - effectivePeakTop))
        drawGoldenLightBlade(ctx: &ctx, size: size, y: fillY, intensity: effIntensity)
    }
}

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
    sparkleStars: Bool = false,
    avoidCenter: CGPoint? = nil,
    avoidRadius: CGFloat = 0
) {
    let count = sparkleStars ? 20 : 38
    for i in 0..<count {
        let h1 = sin(Double(i + seedOffset) * 12.9898) * 43758.5453
        let h2 = sin(Double(i + seedOffset) * 78.233) * 24634.6345
        let h3 = sin(Double(i + seedOffset) * 39.425) * 18291.3211
        let nx = h1 - floor(h1)
        let ny = (h2 - floor(h2)) * maxYRatio
        let nr = h3 - floor(h3)

        let x = CGFloat(nx) * size.width
        let y = CGFloat(ny) * size.height
        if let avoid = avoidCenter, hypot(x - avoid.x, y - avoid.y) < avoidRadius {
            continue
        }

        let twinkle = 0.55 + 0.45 * sin(phase * (1.2 + nr * 1.8) + Double(i))
        let starAlpha = opacity * (0.35 + 0.65 * nr) * twinkle

        if sparkleStars && i % 6 == 0 {
            // Subtle astronomical airy glow + whisper-fine tapered diffraction glint (replaces cartoon + crosses)
            let haloR = CGFloat(2.4 + nr * 1.1)
            let haloRect = CGRect(x: x - haloR, y: y - haloR, width: haloR * 2, height: haloR * 2)
            ctx.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(
                    Gradient(colors: [
                        Color(red: 0.86, green: 0.92, blue: 1.00).opacity(starAlpha * 0.30),
                        .clear
                    ]),
                    center: CGPoint(x: x, y: y),
                    startRadius: 0,
                    endRadius: haloR
                )
            )
            let arm = CGFloat(2.0 + nr * 1.0)
            let glintGrad = Gradient(colors: [.clear, Color(red: 0.95, green: 0.97, blue: 1.00).opacity(starAlpha * 0.44), .clear])
            var hLine = Path()
            hLine.move(to: CGPoint(x: x - arm, y: y))
            hLine.addLine(to: CGPoint(x: x + arm, y: y))
            ctx.stroke(hLine, with: .linearGradient(glintGrad, startPoint: CGPoint(x: x - arm, y: y), endPoint: CGPoint(x: x + arm, y: y)), lineWidth: 0.5)
            var vLine = Path()
            vLine.move(to: CGPoint(x: x, y: y - arm))
            vLine.addLine(to: CGPoint(x: x, y: y + arm))
            ctx.stroke(vLine, with: .linearGradient(glintGrad, startPoint: CGPoint(x: x, y: y - arm), endPoint: CGPoint(x: x, y: y + arm)), lineWidth: 0.5)
            let r = CGFloat(0.65 + nr * 0.35)
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(red: 0.98, green: 0.99, blue: 1.00).opacity(starAlpha * 0.92)))
        } else {
            let r = CGFloat(sparkleStars ? (0.45 + nr * 0.65) : (0.6 + nr * 1.1))
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(red: 0.93, green: 0.96, blue: 1.00).opacity(starAlpha * (sparkleStars ? 0.84 : 1.0))))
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

/// Realistic high-altitude alpine rising sun with smooth additive-luminance atmospheric corona
/// and soft-feathered solar limb (replaces giant flat hard-edged disc that turned dull gray at 60–85%).
private func drawRisingAlpineSun(
    ctx: inout GraphicsContext,
    size: CGSize,
    fraction: Double,
    isPink: Bool,
    isThangka: Bool,
    intensityScale: Double = 1.0
) {
    guard fraction > 0.55, intensityScale > 0.01 else { return }
    let sunT = max(0.0, min(1.0, (fraction - 0.55) / 0.45))
    let sunR = size.width * (isThangka ? 0.084 : 0.068)
    let sunCenter = CGPoint(x: size.width * 0.50, y: size.height * CGFloat(0.445 - 0.042 * sunT))

    let coronaR = sunR * 3.8
    let coronaRect = CGRect(x: sunCenter.x - coronaR, y: sunCenter.y - coronaR, width: coronaR * 2, height: coronaR * 2)
    let coreR = sunR * 1.15
    let coreRect = CGRect(x: sunCenter.x - coreR, y: sunCenter.y - coreR, width: coreR * 2, height: coreR * 2)

    // 1. Smooth zero-ring atmospheric golden corona (.plusLighter keeps 60–85% dawn warm & radiant!)
    var glowCtx = ctx
    glowCtx.blendMode = .plusLighter
    let bloomAlpha = 0.46 * sunT * intensityScale
    let coronaStops: [Gradient.Stop] = isPink
        ? [
            .init(color: Color(red: 1.00, green: 0.86, blue: 0.82).opacity(bloomAlpha), location: 0.00),
            .init(color: Color(red: 0.98, green: 0.64, blue: 0.68).opacity(bloomAlpha * 0.42), location: 0.28),
            .init(color: Color(red: 0.95, green: 0.50, blue: 0.60).opacity(bloomAlpha * 0.11), location: 0.60),
            .init(color: Color(red: 0.92, green: 0.44, blue: 0.56).opacity(bloomAlpha * 0.015), location: 0.84),
            .init(color: .clear, location: 1.00)
        ]
        : [
            .init(color: Color(red: 1.00, green: 0.90, blue: 0.66).opacity(bloomAlpha), location: 0.00),
            .init(color: Color(red: 1.00, green: 0.77, blue: 0.40).opacity(bloomAlpha * 0.42), location: 0.28),
            .init(color: Color(red: 0.98, green: 0.62, blue: 0.26).opacity(bloomAlpha * 0.11), location: 0.60),
            .init(color: Color(red: 0.94, green: 0.52, blue: 0.20).opacity(bloomAlpha * 0.015), location: 0.84),
            .init(color: .clear, location: 1.00)
        ]
    glowCtx.fill(
        Path(ellipseIn: coronaRect),
        with: .radialGradient(
            Gradient(stops: coronaStops),
            center: sunCenter,
            startRadius: 0,
            endRadius: coronaR
        )
    )

    // 2. Feathered luminous solar disc + incandescent inner core highlight
    let coreAlpha = 0.74 * pow(sunT, 0.72) * intensityScale
    let coreStops: [Gradient.Stop] = isPink
        ? [
            .init(color: Color(red: 1.00, green: 0.97, blue: 0.94).opacity(coreAlpha), location: 0.00),
            .init(color: Color(red: 1.00, green: 0.92, blue: 0.86).opacity(coreAlpha * 0.92), location: 0.56),
            .init(color: Color(red: 0.99, green: 0.74, blue: 0.74).opacity(coreAlpha * 0.44), location: 0.80),
            .init(color: .clear, location: 1.00)
        ]
        : [
            .init(color: Color(red: 1.00, green: 0.98, blue: 0.90).opacity(coreAlpha), location: 0.00),
            .init(color: Color(red: 1.00, green: 0.93, blue: 0.72).opacity(coreAlpha * 0.92), location: 0.56),
            .init(color: Color(red: 0.98, green: 0.79, blue: 0.45).opacity(coreAlpha * 0.44), location: 0.80),
            .init(color: .clear, location: 1.00)
        ]
    ctx.fill(
        Path(ellipseIn: coreRect),
        with: .radialGradient(
            Gradient(stops: coreStops),
            center: sunCenter,
            startRadius: 0,
            endRadius: coreR
        )
    )
    glowCtx.fill(
        Path(ellipseIn: coreRect),
        with: .radialGradient(
            Gradient(stops: [
                .init(color: Color(red: 1.00, green: 0.98, blue: 0.92).opacity(0.32 * sunT * intensityScale), location: 0.00),
                .init(color: Color(red: 1.00, green: 0.92, blue: 0.74).opacity(0.14 * sunT * intensityScale), location: 0.62),
                .init(color: .clear, location: 1.00)
            ]),
            center: sunCenter,
            startRadius: 0,
            endRadius: coreR
        )
    )
}

/// Photorealistic slender alpine crescent moon with whisper-soft lunar halo, subtle earthshine ("新月抱旧月"),
/// directional 3D warm-ivory lunar shading, and feathered `.destinationOut` terminator — zero opaque sky-color cutout!
private func drawCrescentMoon(ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, opacity: Double) {
    guard opacity > 0.01 else { return }
    let moonRect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)

    // 1. Whisper-soft atmospheric lunar halo biased gently toward the sunlit lower-left limb
    let haloCenter = CGPoint(x: center.x - radius * 0.22, y: center.y + radius * 0.16)
    let outerHaloR = radius * 4.2
    let outerHaloRect = CGRect(x: haloCenter.x - outerHaloR, y: haloCenter.y - outerHaloR, width: outerHaloR * 2, height: outerHaloR * 2)
    ctx.fill(
        Path(ellipseIn: outerHaloRect),
        with: .radialGradient(
            Gradient(stops: [
                .init(color: Color(red: 0.82, green: 0.89, blue: 0.99).opacity(0.11 * opacity), location: 0.00),
                .init(color: Color(red: 0.76, green: 0.85, blue: 0.98).opacity(0.055 * opacity), location: 0.30),
                .init(color: Color(red: 0.68, green: 0.79, blue: 0.95).opacity(0.014 * opacity), location: 0.65),
                .init(color: .clear, location: 1.00)
            ]),
            center: haloCenter,
            startRadius: 0,
            endRadius: outerHaloR
        )
    )

    let innerHaloR = radius * 1.85
    let innerHaloRect = CGRect(x: haloCenter.x - innerHaloR, y: haloCenter.y - innerHaloR, width: innerHaloR * 2, height: innerHaloR * 2)
    ctx.fill(
        Path(ellipseIn: innerHaloRect),
        with: .radialGradient(
            Gradient(stops: [
                .init(color: Color(red: 0.98, green: 0.97, blue: 0.94).opacity(0.17 * opacity), location: 0.00),
                .init(color: Color(red: 0.90, green: 0.93, blue: 0.99).opacity(0.055 * opacity), location: 0.52),
                .init(color: .clear, location: 1.00)
            ]),
            center: haloCenter,
            startRadius: 0,
            endRadius: innerHaloR
        )
    )

    // 2. Ultra-faint Earthshine ("新月抱旧月" / da Vinci glow) — completely transparent on twilight & Liquid Glass
    ctx.fill(
        Path(ellipseIn: moonRect),
        with: .color(Color(red: 0.62, green: 0.70, blue: 0.84).opacity(0.048 * opacity))
    )

    // 3. True alpha-composited 3D slender crescent carved cleanly via feathered `.destinationOut`
    ctx.drawLayer { layer in
        // Sunlit lunar sphere: warm pearl-ivory outer limb -> soft cool silver approaching terminator
        layer.fill(
            Path(ellipseIn: moonRect),
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 1.00, green: 0.985, blue: 0.945).opacity(opacity),
                    Color(red: 0.76, green: 0.83, blue: 0.93).opacity(opacity * 0.84)
                ]),
                startPoint: CGPoint(x: center.x - radius, y: center.y + radius * 0.75),
                endPoint: CGPoint(x: center.x + radius, y: center.y - radius * 0.75)
            )
        )

        // Carve dark lunar hemisphere with a soft-feathered terminator while keeping outer limb crisp
        layer.blendMode = .destinationOut
        let shadowCenter = CGPoint(x: center.x + radius * 0.38, y: center.y - radius * 0.30)
        let shadowR = radius * 1.03
        let shadowRect = CGRect(x: shadowCenter.x - shadowR, y: shadowCenter.y - shadowR, width: shadowR * 2, height: shadowR * 2)
        layer.fill(
            Path(ellipseIn: shadowRect),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: .white, location: 0.00),
                    .init(color: .white, location: 0.76),
                    .init(color: Color.white.opacity(0.62), location: 0.88),
                    .init(color: Color.white.opacity(0.16), location: 0.95),
                    .init(color: .clear, location: 1.00)
                ]),
                center: shadowCenter,
                startRadius: 0,
                endRadius: shadowR
            )
        )
    }
}

