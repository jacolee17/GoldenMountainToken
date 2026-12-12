import SwiftUI
import AppKit
import QuartzCore

// macOS 27 SDK defines @State as a macro whose SwiftUIMacros plugin only ships with full Xcode.
// Aliasing the underlying property wrapper keeps builds working with standalone Command Line Tools
// across both older (macOS 14-26) and newer (macOS 27+) SDKs.
private typealias ViewState<Value> = SwiftUI.State<Value>

// MARK: - Unified Composable Mix-and-Match Mountain Widget View
// Supports ANY combination of:
//   11 Famous Peaks (Meili / Fuji / Everest / Matterhorn / Gongga / Jambeyang / King's Peak / Chomo Lonzo / Tsho Shurima / Zhudong Co / Mt. Genyen)
// × 3 Frame Shapes (Squircle / Circle / Tall Card)
// × 5 Render Styles (Sculpted Glass / Cinematic Photo / Eastern Shan-Shui / Pure Liquid Glass / Tibetan Thangka)
// × 3 Empty Upper Styles (Frosted Snow / Hollow Wireframe / Obsidian Void)
// × 3 Celestial Accents (Starry Sky / Sun & Moon / Minimal)
// × 2 Hero Metrics (5H Sprint / 1W Weekly)

private struct CardHitShape: Shape {
    let isCircle: Bool
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        if isCircle {
            return Circle().path(in: rect)
        }
        return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect)
    }
}

struct ComposableMountainWidgetView: View {
    @ObservedObject var hub: TelemetryHub
    let widgetId: String
    var staticPhase: Double? = nil
    var lunarPhaseOverride: Double? = nil
    @ViewState private var isHovering = false

    var body: some View {
        let widget = hub.widgetConfig(for: widgetId)
        let dims = widget.style.frameShape.compactSize
        let size = CGSize(width: dims.width, height: dims.height)

        let shadowCornerRadius: CGFloat = (widget.style.frameShape == .circle) ? (size.width * 0.5) : (widget.style.frameShape == .squircle ? 40 : 32)
        let shadowStrength: Double = widget.style.renderStyle == .liquidGlass ? 0.72 : 1.0
        let hitShape = CardHitShape(isCircle: widget.style.frameShape == .circle, cornerRadius: shadowCornerRadius)

        renderCard(widget: widget)
            .frame(width: size.width, height: size.height)
            .contentShape(hitShape)
            .onTapGesture {
                hub.toggleExpanded(for: widgetId)
            }
            .overlay(hoverControlsOverlay(widget: widget))
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.18)) { isHovering = hovering }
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

    private func animationSchedule(
        widget: WidgetInstanceConfig,
        fraction: Double,
        tokens: MountainSkinTokens
    ) -> (interval: Double, paused: Bool) {
        let style = widget.style
        // 1. Twinkling alpine starfield uses 15fps for silky sinusoidal shimmer (0.5Hz sine waves)
        let drawsTwinklingStars: Bool = {
            switch style.celestialStyle {
            case .starrySky:
                return tokens.starOpacity > 0.01
            case .sunAndMoon:
                return !tokens.isPureLiquidGlass && tokens.starOpacity > 0.02
            case .minimal:
                return false
            }
        }()
        if drawsTwinklingStars {
            return (1.0 / 15.0, false)
        }

        // 2. Gentle ambient sine drifts (clouds / mist / light pour / caustic shimmer, <= 3pt/s)
        //    stay sub-pixel smooth at 8fps while cutting idle GPU/CPU load by ~73% vs 30fps.
        let drawsClouds = (style.celestialStyle == .starrySky)
            && !tokens.isPureLiquidGlass
            && fraction > 0.12 && fraction < 0.78
        let drawsGlassLightPour = (style.celestialStyle == .sunAndMoon) && tokens.isPureLiquidGlass
        let drawsAnimatedMountain: Bool = {
            switch style.renderStyle {
            case .cinematicPhoto:
                return false
            case .liquidGlass, .thangka, .ukiyoE:
                return fraction > 0.005
            case .sculptedGlass, .easternShanShui:
                return true
            }
        }()
        if drawsClouds || drawsGlassLightPour || drawsAnimatedMountain {
            return (1.0 / 8.0, false)
        }

        // 3. Astronomical twilight moon with no faster animations: refresh once per minute (29.5-day cycle)
        if style.celestialStyle == .sunAndMoon && !tokens.isPureLiquidGlass && fraction < 0.52 {
            return (60.0, false)
        }

        // 4. Completely static scene (e.g. daytime Cinematic Photo / minimal empty Glass): 0 FPS idle
        return (60.0, true)
    }

    private func animatedSceneLayers(
        widget: WidgetInstanceConfig,
        frac: Double,
        tokens: MountainSkinTokens,
        phase: Double,
        date: Date
    ) -> some View {
        ZStack {
            // 1. Sky + Celestial Layer (shared across all shapes & peaks!)
            SkyAndCelestialLayer(
                style: widget.style,
                fraction: frac,
                tokens: tokens,
                phase: phase,
                date: date,
                lunarPhaseOverride: lunarPhaseOverride
            )

            // 2. Mountain Mask + Sunlight Fill Layer (Photo / Liquid Glass / Zaojing Thangka / Ukiyo-e / Vector Glass / Shan-Shui!)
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
                    glassRefraction: tokens.glassRefraction,
                    phase: phase
                )
            } else if widget.style.renderStyle == .thangka {
                ThangkaMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            } else if widget.style.renderStyle == .ukiyoE {
                UkiyoEMountainLayer(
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
        }
    }

    @ViewBuilder
    private func renderCard(widget: WidgetInstanceConfig) -> some View {
        let tel = hub.telemetry(for: widgetId)
        let isLost = tel.driveState == .signalLost
        let frac = isLost ? 0.0 : hub.heroFraction(for: widgetId)
        let secFrac = isLost ? 0.0 : hub.secondaryFraction(for: widgetId)
        let tokens = MountainSkinTokens(style: widget.style, daylight: frac)
        let pct = TelemetryHub.formatDisplayPercent(frac)
        let groupCode = hub.activeGroup(for: widgetId)?.shortCode ?? hub.platform(for: widgetId).defaultGroupCode
        let resetStr = hub.activeResetCountdown(for: widgetId)
        let shape = widget.style.frameShape
        let isPreview = (staticPhase != nil)
        let schedule = animationSchedule(widget: widget, fraction: frac, tokens: tokens)

        let shapeCornerRadius: CGFloat = (shape == .circle) ? 123 : (shape == .squircle ? 40 : 32)
        let cardSize = CGSize(width: shape.compactSize.width, height: shape.compactSize.height)
        let isLG = tokens.isPureLiquidGlass
        let isThangka = tokens.isThangka
        let isUkiyoE = tokens.isUkiyoE
        let thangkaOuterCols: [Color] = isThangka ? thangkaOuterBorderColors(for: tokens.thangkaStyle) : []
        let thangkaInnerCols: [Color] = isThangka
            ? thangkaInnerBorderColors(for: tokens.thangkaStyle)
            : (isUkiyoE ? [Color(red: 0.94, green: 0.90, blue: 0.80).opacity(0.24), Color(red: 0.14, green: 0.24, blue: 0.36).opacity(0.26)] : [Color.clear])
        let thangkaOuterW: CGFloat = thangkaOuterBorderWidth(for: tokens.thangkaStyle, isHUD: false)
        let thangkaInnerW: CGFloat = isThangka ? thangkaInnerBorderWidth(for: tokens.thangkaStyle) : (isUkiyoE ? 0.65 : 0.0)
        let ukiyoEOuterCols: [Color] = [
            Color(red: 0.16, green: 0.20, blue: 0.26).opacity(0.88),
            Color(red: 0.10, green: 0.14, blue: 0.20).opacity(0.92),
            Color(red: 0.22, green: 0.24, blue: 0.28).opacity(0.85)
        ]
        let showZaojingFrets: Bool = isThangka && (tokens.thangkaStyle == .brocadeWave || frac < 0.22)

        let foregroundContent = ZStack {
            if let fixed = staticPhase {
                animatedSceneLayers(widget: widget, frac: frac, tokens: tokens, phase: fixed, date: Date())
            } else {
                TimelineView(.animation(minimumInterval: schedule.interval, paused: schedule.paused)) { tl in
                    animatedSceneLayers(
                        widget: widget,
                        frac: frac,
                        tokens: tokens,
                        phase: tl.date.timeIntervalSinceReferenceDate,
                        date: tl.date
                    )
                }
            }

            // 3. Light-Blended Liquid Glass Hero Typography (outside TimelineView — never re-diffed on animation ticks!)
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
            // Native macOS 26/27 Control Center Dark Translucent Liquid Glass composition:
            // Keep NSGlassEffectView UNCLIPPED in `.background` so WindowServer renders its full continuous-curve
            // edge refraction & native bezel, clip only the inner dark obsidian veil/etched mountain/text layers,
            // overlay Retina @2x analytical SDF thick-glass celestial edge reflection & edge diffusion (Sun & Moon),
            // and finish with the refraction-responsive analytical SDF optical rim shared by ExpandedMountainHUDView.
            ZStack {
                LiquidGlassBackdropLayer(
                    isOffscreenPreview: isPreview,
                    daylight: frac,
                    glassOpacity: tokens.glassDensity,
                    glassRefraction: tokens.glassRefraction,
                    glassDarkness: tokens.glassDarkness,
                    cornerRadius: shapeCornerRadius,
                    isCircle: shape == .circle,
                    isPink: tokens.isPinkAlpenglow
                )
                .allowsHitTesting(false)

                Group {
                    if shape == .circle {
                        foregroundContent.clipShape(Circle())
                    } else {
                        foregroundContent.clipShape(RoundedRectangle(cornerRadius: shapeCornerRadius, style: .continuous))
                    }
                }

                if widget.style.celestialStyle == .sunAndMoon {
                    LiquidGlassCelestialEdgeView(
                        cardSize: cardSize,
                        cornerRadius: shapeCornerRadius,
                        isCircle: shape == .circle,
                        isPink: tokens.isPinkAlpenglow,
                        fraction: frac,
                        lunar: lunarPhaseOverride.map { LunarPhaseState(cycleFraction: $0) } ?? LunarEphemeris.state(for: Date()),
                        glassOpacity: tokens.glassDensity,
                        glassRefraction: tokens.glassRefraction
                    )
                    .allowsHitTesting(false)
                }

                LiquidGlassOpticalRimView(
                    cardSize: cardSize,
                    cornerRadius: shapeCornerRadius,
                    isCircle: shape == .circle,
                    isPink: tokens.isPinkAlpenglow,
                    isNight: frac < 0.08,
                    isOffscreenPreview: isPreview,
                    isHovering: false,
                    refraction: tokens.glassRefraction,
                    intensityScale: (widget.style.celestialStyle == .sunAndMoon) ? 0.45 : 1.0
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
                                    ? thangkaOuterCols
                                    : (isUkiyoE
                                        ? ukiyoEOuterCols
                                        : [Color.white.opacity(0.32), Color.white.opacity(0.10), tokens.primaryAccent.opacity(frac < 0.05 ? 0.34 : 0.55), Color.white.opacity(0.12)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? (thangkaOuterW + 0.10) : (isUkiyoE ? 2.2 : 2.1)
                        )
                    )
                    .overlay(
                        Circle()
                            .inset(by: isUkiyoE ? 3.0 : 4.5)
                            .strokeBorder(
                                LinearGradient(
                                    colors: thangkaInnerCols,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: thangkaInnerW
                            )
                    )
                    .overlay(
                        Group {
                            if showZaojingFrets {
                                ThangkaCornerFretOverlay(cornerRadius: shapeCornerRadius, isCircle: true, daylight: frac)
                                    .allowsHitTesting(false)
                            }
                        }
                    )

            case .squircle:
                let rr = RoundedRectangle(cornerRadius: 40, style: .continuous)
                foregroundContent
                    .clipShape(rr)
                    .overlay(
                        rr.strokeBorder(
                            LinearGradient(
                                colors: isThangka
                                    ? thangkaOuterCols
                                    : (isUkiyoE
                                        ? ukiyoEOuterCols
                                        : [Color.white.opacity(0.36), Color.white.opacity(0.10), tokens.primaryAccent.opacity(0.24), Color.white.opacity(0.14)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? thangkaOuterW : (isUkiyoE ? 2.2 : 1.25)
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: isUkiyoE ? 37.0 : 35.5, style: .continuous)
                            .inset(by: isUkiyoE ? 3.0 : 4.5)
                            .strokeBorder(
                                LinearGradient(
                                    colors: thangkaInnerCols,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: thangkaInnerW
                            )
                    )
                    .overlay(
                        Group {
                            if showZaojingFrets {
                                ThangkaCornerFretOverlay(cornerRadius: 40, isCircle: false, daylight: frac)
                                    .allowsHitTesting(false)
                            }
                        }
                    )

            case .tallCard:
                let rr = RoundedRectangle(cornerRadius: 32, style: .continuous)
                foregroundContent
                    .clipShape(rr)
                    .overlay(
                        rr.strokeBorder(
                            LinearGradient(
                                colors: isThangka
                                    ? thangkaOuterCols
                                    : (isUkiyoE
                                        ? ukiyoEOuterCols
                                        : [Color.white.opacity(0.26), Color.white.opacity(0.06)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? thangkaOuterW : (isUkiyoE ? 2.0 : 0.95)
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: isUkiyoE ? 29.0 : 27.5, style: .continuous)
                            .inset(by: isUkiyoE ? 3.0 : 4.5)
                            .strokeBorder(
                                LinearGradient(
                                    colors: thangkaInnerCols,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: thangkaInnerW
                            )
                    )
                    .overlay(
                        Group {
                            if showZaojingFrets {
                                ThangkaCornerFretOverlay(cornerRadius: 32, isCircle: false, daylight: frac)
                                    .allowsHitTesting(false)
                            }
                        }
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
    var date: Date = Date()
    var lunarPhaseOverride: Double? = nil

    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size)

            if tokens.isPureLiquidGlass {
                // Exact Menu-matched diagonal smoky-crystal glass veil (identical to ExpandedMountainHUDView):
                // zero milky sky fog and zero radial haze so WindowServer NSGlassEffectView refraction stays 100% consistent!
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [tokens.panelBgTop, tokens.panelBgBottom]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )
            } else {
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
                if fraction > 0.35 {
                    let auraAlpha = min(1.0, (fraction - 0.35) / 0.65) * 0.62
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
            }

            switch style.celestialStyle {
            case .starrySky:
                if !tokens.isPureLiquidGlass && fraction > 0.12 && fraction < 0.78 {
                    drawSeamlessClouds(ctx: &ctx, size: size, fraction: fraction, phase: phase)
                }
                if tokens.starOpacity > 0.01 {
                    if !tokens.isPureLiquidGlass {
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
                    }
                    drawStarfield(ctx: &ctx, size: size, opacity: tokens.starOpacity, phase: phase, maxYRatio: 0.56, seedOffset: 29)
                }

            case .sunAndMoon:
                let lunarState: LunarPhaseState = {
                    if let overrideCycle = lunarPhaseOverride {
                        return LunarPhaseState(cycleFraction: overrideCycle)
                    }
                    return LunarEphemeris.state(for: date)
                }()

                if tokens.isPureLiquidGlass {
                    // Pure Liquid Glass Sun & Moon mode: diffuse sunlight or real-lunar-phase moonlight
                    // penetrating and scattering softly through the translucent glass volume (no disc, no arc).
                    drawLiquidGlassCelestialLightPour(
                        ctx: &ctx,
                        size: size,
                        fraction: fraction,
                        lunar: lunarState,
                        frameShape: style.frameShape,
                        glassOpacity: tokens.glassDensity,
                        isPink: tokens.isPinkAlpenglow,
                        phase: phase
                    )
                } else {
                    // Luminous Rising Alpine Sun behind summit when >55% (warm corona + feathered limb, zero flat gray disc)
                    if fraction > 0.55 {
                        let sunScale: Double = (tokens.isThangka && tokens.thangkaStyle == .brocadeWave)
                            ? 0.22
                            : (tokens.isUkiyoE ? 0.55 : 1.0)
                        drawRisingAlpineSun(
                            ctx: &ctx,
                            size: size,
                            fraction: fraction,
                            isPink: tokens.isPinkAlpenglow,
                            isThangka: tokens.isThangka,
                            intensityScale: sunScale
                        )
                    }
                    // Real Astronomical Phase Moon (crisp nearside maria texture + phase-driven sky arc) & Alpine Stars
                    let twilightMoon = (fraction < 0.52) ? pow((0.52 - fraction) / 0.52, 1.35) * 0.72 : 0.0
                    let moonOpacity = max(tokens.starOpacity, twilightMoon) * 0.96
                    if moonOpacity > 0.015 || tokens.starOpacity > 0.02 {
                        let moonRadius = min(size.width, size.height) * 0.039
                        let moonCenter = lunarSkyPosition(
                            lunar: lunarState,
                            style: style,
                            size: size,
                            moonRadius: moonRadius
                        )
                        if tokens.starOpacity > 0.02 {
                            drawStarfield(
                                ctx: &ctx,
                                size: size,
                                opacity: tokens.starOpacity,
                                phase: phase,
                                maxYRatio: 0.48,
                                seedOffset: 73,
                                sparkleStars: true,
                                avoidCenter: moonCenter,
                                avoidRadius: moonRadius * 2.5
                            )
                        }
                        if moonOpacity > 0.015 {
                            drawRealPhaseMoon(
                                ctx: &ctx,
                                lunar: lunarState,
                                center: moonCenter,
                                radius: moonRadius,
                                opacity: moonOpacity,
                                haloScale: 1.0
                            )
                        }
                    }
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
        let rawSnowBase = mirrorMetrics?.snowBaseNorm ?? style.peak.foregroundSnowBaseNorm
        let snowBaseNorm: Double? = rawSnowBase.map { min(isMirrorLake ? shoreNorm : 0.96, $0 + yPushRatio) }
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
                // and symmetric mirror-lake reflection for Boyongcuo / Tsho Shurima / Zhudong Co peaks!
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
            let snowBaseNorm = mirrorMetrics?.snowBaseNorm ?? style.peak.foregroundSnowBaseNorm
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

            // 5. Render-Style Base Mist Accent (cool twilight mist for Meili/Gongga, clean foreground for sacred lakes & Genyen meadow)
            if isShanShui {
                let mistShift = sin(phase * 0.28) * 6.0
                let bandColor = fraction < 0.15 ? Color.white.opacity(0.14) : Color.white.opacity(0.38)
                let band1 = CGRect(x: -10 + mistShift, y: size.height * 0.835, width: size.width * 0.78, height: 3.2)
                let band2 = CGRect(x: size.width * 0.24 - mistShift, y: size.height * 0.880, width: size.width * 0.82, height: 3.2)
                ctx.fill(Path(band1), with: .linearGradient(Gradient(colors: [bandColor, bandColor.opacity(0.55), .clear]), startPoint: CGPoint(x: band1.minX, y: band1.midY), endPoint: CGPoint(x: band1.maxX, y: band1.midY)))
                ctx.fill(Path(band2), with: .linearGradient(Gradient(colors: [.clear, bandColor.opacity(0.55), bandColor]), startPoint: CGPoint(x: band2.minX, y: band2.midY), endPoint: CGPoint(x: band2.maxX, y: band2.midY)))
            } else if fraction > 0.08 && !isMirrorLake && style.peak != .genyen {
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

// MARK: - Authentic macOS 26/27 Control Center Dark Translucent Liquid Glass + Live GPU Optical Refraction Tuner

struct ControlCenterGlassTuning: Equatable {
    var frost: Double       // 0.0 (crystal clear) ... 1.0 (velvety frost)
    var refraction: Double  // 0.0 (flat pane) ... 0.5 (Control Center native) ... 1.0 (strong liquid lensing & dispersion)

    static let controlCenterDefault = ControlCenterGlassTuning(
        frost: 0.32,
        refraction: 0.65
    )
}

@available(macOS 26.0, *)
struct SingleNSGlassView: NSViewRepresentable {
    var cornerRadius: CGFloat
    var tuning: ControlCenterGlassTuning

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        // Lock Control Center dark translucent appearance regardless of system Light/Dark mode
        view.appearance = NSAppearance(named: .darkAqua)
        // Apply native Control Center glass variant (8) BEFORE cornerRadius so radius survives sublayer rebuilds
        let variantSel = NSSelectorFromString("set_variant:")
        if view.responds(to: variantSel) {
            let setVariant = unsafeBitCast(
                view.method(for: variantSel),
                to: (@convention(c) (AnyObject, Selector, Int) -> Void).self
            )
            setVariant(view, variantSel, 8) // NSGlassEffectViewStyle.ControlCenter
        } else {
            view.style = .clear
        }
        view.cornerRadius = cornerRadius
        // Keep tintColor permanently nil — mutating NSGlassEffectView.tintColor during slider drags
        // triggers asynchronous AppKit backdrop/filter sublayer rebuilds that strobe/flicker!
        // Dark obsidian base depth is rendered smoothly at 60fps by the GPU-composited panelBgTop/Bottom veil.
        view.tintColor = nil
        context.coordinator.attach(to: view, tuning: tuning)
        Task { @MainActor [weak view, weak coordinator = context.coordinator] in
            if let window = view?.window {
                let sel = NSSelectorFromString("_sendForcedWindowChangedKeyState")
                if window.responds(to: sel) {
                    _ = window.perform(sel)
                }
            }
            coordinator?.syncWatchdogAndApply(forceReapply: true, scheduleBurst: true)
        }
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        if nsView.appearance?.name != .darkAqua {
            nsView.appearance = NSAppearance(named: .darkAqua)
        }
        let radiusChanged = abs(nsView.cornerRadius - cornerRadius) > 0.25
        if radiusChanged {
            nsView.cornerRadius = cornerRadius
        }
        context.coordinator.update(view: nsView, tuning: tuning, forceReapply: radiusChanged)
        if radiusChanged {
            Task { @MainActor [weak coordinator = context.coordinator] in
                coordinator?.syncWatchdogAndApply(forceReapply: true, scheduleBurst: true)
            }
        }
    }

    static func dismantleNSView(_ nsView: NSGlassEffectView, coordinator: Coordinator) {
        coordinator.detach()
    }

    /// Runtime-guarded Core Animation optical tuner for macOS 26/27 `CABackdropLayer` glass filters.
    /// Captures Apple's untouched native Control Center defaults ONCE (write-once per layer slot,
    /// per view role, and process-wide) ONLY after the view is attached to a window with real laid-out
    /// bounds and non-zero optical scalars — eliminating baseline self-poisoning (zero-lock, decay,
    /// and exponential runaway when Core Animation or AppKit clones `CAFilter` objects).
    /// Applies slider drags synchronously at 60–120fps and uses event-driven settle bursts + a 1Hz
    /// hardware-coalesced watchdog timer instead of a continuous 15Hz VSync CADisplayLink.
    @MainActor
    final class Coordinator: NSObject {
        private enum FilterRole: Hashable {
            case glassBg
            case glassFg
        }

        private struct FilterSlotKey: Hashable {
            let layerID: ObjectIdentifier
            let role: FilterRole
            let slotIndex: Int
        }

        /// Process-wide immutable Apple Control Center Variant-8 baseline captured ONCE from the
        /// first untouched, laid-out NSGlassEffectView before any mutation has ever run.
        private static var processPristineDefaults: [FilterRole: [String: Double]] = [:]

        private weak var glassView: NSGlassEffectView?
        private weak var boundWindow: NSWindow?
        private var watchdogTimer: Timer?
        private var burstTimer: Timer?
        private var burstRemaining: Int = 0
        private var screenObserver: NSObjectProtocol?
        private var wakeObserver: NSObjectProtocol?
        private var spaceObserver: NSObjectProtocol?
        private var tuning: ControlCenterGlassTuning = .controlCenterDefault

        /// Write-once untouched baselines keyed by `(CALayer identity, role, slotIndex)` — immune to
        /// `CAFilter` copy/`ObjectIdentifier` churn when `layer.filters` is reassigned or rebuilt.
        private var slotBaselines: [FilterSlotKey: [String: Double]] = [:]
        /// Write-once untouched baseline per role for this `NSGlassEffectView` — survives full sublayer
        /// replacement so a cloned mutated filter can never overwrite the native Apple baseline.
        private var roleBaselines: [FilterRole: [String: Double]] = [:]
        private var captureAttempts: [FilterRole: Int] = [:]
        private var hasAppliedOnce: Bool = false

        private static let bgScalarKeys: [String] = [
            "inputBlurRadius",
            "inputBlurOpacity0", "inputBlurOpacity1", "inputBlurOpacity2", "inputBlurOpacity3", "inputBlurOpacity4",
            "inputInnerRefractionAmount", "inputInnerRefractionHeight",
            "inputOuterRefractionAmount", "inputOuterRefractionHeight",
            "inputRefractionOpacity",
            "inputBleedAmount", "inputBleedHeight", "inputBleedOpacity",
            "inputFaceColorMatrixSaturation"
        ]

        private static let fgScalarKeys: [String] = [
            "inputRefractionAmount", "inputRefractionHeight",
            "inputAberrationAmount", "inputAberrationHeight",
            "inputEdgeOpacityStart", "inputEdgeOpacityEnd"
        ]

        private static let heightScalarKeys: Set<String> = [
            "inputInnerRefractionHeight",
            "inputOuterRefractionHeight",
            "inputBleedHeight",
            "inputRefractionHeight",
            "inputAberrationHeight"
        ]

        func attach(to view: NSGlassEffectView, tuning: ControlCenterGlassTuning) {
            detach()
            self.glassView = view
            self.tuning = tuning
            installWorkspaceObservers()
            syncWatchdogAndApply(forceReapply: true, scheduleBurst: true)
        }

        func update(view: NSGlassEffectView, tuning: ControlCenterGlassTuning, forceReapply: Bool = false) {
            if self.glassView !== view {
                attach(to: view, tuning: tuning)
                return
            }
            let changed = (self.tuning != tuning)
            if changed {
                self.tuning = tuning
            }
            syncWatchdogAndApply(
                forceReapply: changed || forceReapply || !hasAppliedOnce,
                scheduleBurst: forceReapply || !hasAppliedOnce
            )
        }

        func syncWatchdogAndApply(forceReapply: Bool, scheduleBurst: Bool) {
            guard let view = glassView else {
                detach()
                return
            }
            ensureWatchdogTimer()
            if let win = view.window {
                if boundWindow !== win {
                    rebindWindowObserver(to: win)
                }
                if forceReapply || !hasAppliedOnce {
                    applyTuningNow()
                }
                if scheduleBurst || !hasAppliedOnce {
                    startSettleBurst(ticks: 6)
                }
            } else {
                // View is not yet inside an NSWindow (normal during makeNSView); poll briefly at 80ms
                // until attached without capturing pre-layout zero scalars.
                startSettleBurst(ticks: 15)
            }
        }

        private func installWorkspaceObservers() {
            let wsCenter = NSWorkspace.shared.notificationCenter
            wakeObserver = wsCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncWatchdogAndApply(forceReapply: true, scheduleBurst: true)
                }
            }
            spaceObserver = wsCenter.addObserver(
                forName: NSWorkspace.activeSpaceDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncWatchdogAndApply(forceReapply: true, scheduleBurst: true)
                }
            }
        }

        private func rebindWindowObserver(to window: NSWindow) {
            if let obs = screenObserver {
                NotificationCenter.default.removeObserver(obs)
                screenObserver = nil
            }
            boundWindow = window
            screenObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeScreenNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncWatchdogAndApply(forceReapply: true, scheduleBurst: true)
                }
            }
        }

        private func ensureWatchdogTimer() {
            guard watchdogTimer == nil else { return }
            let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleWatchdogTick()
                }
            }
            timer.tolerance = 0.25
            RunLoop.main.add(timer, forMode: .common)
            watchdogTimer = timer
        }

        private func startSettleBurst(ticks: Int) {
            burstRemaining = max(burstRemaining, ticks)
            guard burstTimer == nil else { return }
            let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleBurstTick()
                }
            }
            timer.tolerance = 0.02
            RunLoop.main.add(timer, forMode: .common)
            burstTimer = timer
        }

        private func handleBurstTick() {
            guard let view = glassView else {
                detach()
                return
            }
            if let win = view.window {
                if boundWindow !== win {
                    rebindWindowObserver(to: win)
                }
                applyTuningNow()
            }
            burstRemaining -= 1
            if burstRemaining <= 0 {
                burstTimer?.invalidate()
                burstTimer = nil
            }
        }

        private func handleWatchdogTick() {
            guard let view = glassView else {
                detach()
                return
            }
            guard let win = view.window else { return }
            if boundWindow !== win {
                rebindWindowObserver(to: win)
            }
            guard !view.isHiddenOrHasHiddenAncestor,
                  view.bounds.width >= 4,
                  view.bounds.height >= 4 else { return }
            applyTuningNow()
        }

        func detach() {
            burstTimer?.invalidate()
            burstTimer = nil
            burstRemaining = 0
            watchdogTimer?.invalidate()
            watchdogTimer = nil
            if let obs = screenObserver {
                NotificationCenter.default.removeObserver(obs)
                screenObserver = nil
            }
            let wsCenter = NSWorkspace.shared.notificationCenter
            if let obs = wakeObserver {
                wsCenter.removeObserver(obs)
                wakeObserver = nil
            }
            if let obs = spaceObserver {
                wsCenter.removeObserver(obs)
                spaceObserver = nil
            }
            boundWindow = nil
            glassView = nil
            slotBaselines.removeAll()
            roleBaselines.removeAll()
            captureAttempts.removeAll()
            hasAppliedOnce = false
        }

        func applyTuningNow() {
            guard let view = glassView,
                  view.window != nil,
                  !view.isHiddenOrHasHiddenAncestor,
                  view.bounds.width >= 4,
                  view.bounds.height >= 4,
                  let rootLayer = view.layer else { return }
            var seenSlots = Set<FilterSlotKey>()
            var appliedAny = false
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            walkAndTune(rootLayer, depth: 0, seenSlots: &seenSlots, appliedAny: &appliedAny)
            CATransaction.commit()
            if appliedAny {
                hasAppliedOnce = true
            }
            if slotBaselines.count > 24 && !seenSlots.isEmpty {
                slotBaselines = slotBaselines.filter { seenSlots.contains($0.key) }
            }
        }

        private static func hasUntouchedOpticalSignal(
            _ values: [String: Double],
            role: FilterRole,
            keySet: Set<String>
        ) -> Bool {
            switch role {
            case .glassBg:
                let blurKeys = [
                    "inputBlurRadius",
                    "inputBlurOpacity0", "inputBlurOpacity1", "inputBlurOpacity2", "inputBlurOpacity3", "inputBlurOpacity4"
                ]
                let refractKeys = ["inputInnerRefractionAmount", "inputOuterRefractionAmount", "inputRefractionOpacity"]
                let hasBlurKeys = blurKeys.contains { keySet.contains($0) }
                let hasRefractKeys = refractKeys.contains { keySet.contains($0) }
                let blurOK = !hasBlurKeys || blurKeys.contains { abs(values[$0] ?? 0.0) > 1e-4 }
                let refractOK = !hasRefractKeys || refractKeys.contains { abs(values[$0] ?? 0.0) > 1e-4 }
                return blurOK && refractOK
            case .glassFg:
                let fgKeys = ["inputRefractionAmount", "inputAberrationAmount", "inputEdgeOpacityStart", "inputEdgeOpacityEnd"]
                return fgKeys.contains { abs(values[$0] ?? 0.0) > 1e-4 }
            }
        }

        private static func looksMutatedComparedToPristine(
            _ captured: [String: Double],
            pristine: [String: Double]
        ) -> Bool {
            for (k, pVal) in pristine {
                guard abs(pVal) > 0.01, let cVal = captured[k] else { continue }
                if abs(cVal) < 1e-4 { return true }
                if cVal * pVal < 0.0 { return true }
                let ratio = abs(cVal / pVal)
                let (minR, maxR): (Double, Double) = heightScalarKeys.contains(k) ? (0.45, 2.20) : (0.65, 1.55)
                if ratio < minR || ratio > maxR {
                    return true
                }
            }
            return false
        }

        private func resolveBaseline(
            obj: AnyObject,
            role: FilterRole,
            slotKey: FilterSlotKey,
            keySet: Set<String>
        ) -> [String: Double]? {
            // 1. Fast path: already captured untouched baseline for this exact CALayer + role slot.
            if let existing = slotBaselines[slotKey], !existing.isEmpty {
                return existing
            }
            // 2. Once this NSGlassEffectView has captured its untouched role baseline, NEVER re-read
            //    a potentially mutated cloned CAFilter; reuse the write-once immutable baseline.
            if let roleBase = roleBaselines[role], !roleBase.isEmpty {
                slotBaselines[slotKey] = roleBase
                return roleBase
            }

            // 3. First-time capture on a laid-out, untouched NSGlassEffectView filter.
            let allowlist = (role == .glassBg) ? Self.bgScalarKeys : Self.fgScalarKeys
            var captured: [String: Double] = [:]
            for key in allowlist where keySet.contains(key) {
                if let num = obj.value(forKey: key) as? NSNumber {
                    let v = num.doubleValue
                    if v.isFinite {
                        captured[key] = v
                    }
                }
            }
            guard !captured.isEmpty else {
                return Self.processPristineDefaults[role]
            }

            let attempts = (captureAttempts[role] ?? 0) + 1
            captureAttempts[role] = attempts

            let hasSignal = Self.hasUntouchedOpticalSignal(captured, role: role, keySet: keySet)
            if !hasSignal && attempts < 10 {
                return nil
            }

            let finalBase: [String: Double]
            if let pristine = Self.processPristineDefaults[role], !pristine.isEmpty {
                if !hasSignal || Self.looksMutatedComparedToPristine(captured, pristine: pristine) {
                    finalBase = pristine
                } else {
                    finalBase = captured
                }
            } else {
                finalBase = captured
                if hasSignal {
                    Self.processPristineDefaults[role] = captured
                }
            }

            slotBaselines[slotKey] = finalBase
            roleBaselines[role] = finalBase
            return finalBase
        }

        private func walkAndTune(
            _ layer: CALayer,
            depth: Int,
            seenSlots: inout Set<FilterSlotKey>,
            appliedAny: inout Bool
        ) {
            guard depth < 12 else { return }
            if let filters = layer.filters, !filters.isEmpty {
                let inputKeysSel = NSSelectorFromString("inputKeys")
                let nameSel = NSSelectorFromString("name")

                // Only use KVC `filters.<name>.<key>` when `name` is unique and KVC-safe on this layer.
                var nameCounts: [String: Int] = [:]
                for filter in filters {
                    let obj = filter as AnyObject
                    if obj.responds(to: nameSel), let n = obj.value(forKey: "name") as? String, !n.isEmpty {
                        nameCounts[n, default: 0] += 1
                    }
                }

                var needsReassign = false
                var keyPathSyncedUpdates: [(Int, String, NSNumber)] = []
                var roleIndices: [FilterRole: Int] = [:]

                let f = min(max(tuning.frost, 0.0), 1.0)
                let r = min(max(tuning.refraction, 0.0), 1.0)

                // Crisp Control Center translucency curve:
                // 0% -> 1.2pt razor-clear; 32% default -> 4.8pt Control Center; 100% -> 18.0pt velvety dark frost
                let targetBlurRadius = 1.2 + pow(f, 1.35) * 16.8
                // Flatten macOS 26/27's 5 milky progressive blur bands at low frost; re-introduce smoothly above 15%
                let blurBandScale = pow(max(0.0, (f - 0.15) / 0.85), 1.4)
                // Baseline-relative optical thick-glass refraction curves:
                // 0% -> 0.0x flat; 65% default -> ~2.06x lens distortion & 1.67x bevel height; 100% -> 3.40x deep crystal prism
                let refractMult = (r < 0.01) ? 0.0 : (0.22 + 2.20 * r + 0.98 * r * r)
                let heightMult = (r < 0.01) ? 0.15 : (0.45 + 1.65 * r + 0.35 * r * r)

                for (filterIdx, filter) in filters.enumerated() {
                    let obj = filter as AnyObject
                    guard obj.responds(to: inputKeysSel),
                          let keys = obj.value(forKey: "inputKeys") as? [String],
                          !keys.isEmpty else { continue }
                    let keySet = Set(keys)
                    let isGlassBg = keySet.contains("inputBlurOpacity0")
                        || keySet.contains("inputInnerRefractionAmount")
                        || keySet.contains("inputOuterRefractionAmount")
                    let isGlassFg = !isGlassBg && (
                        keySet.contains("inputAberrationAmount")
                        || (keySet.contains("inputRefractionAmount") && keySet.contains("inputEdgeStart"))
                    )
                    guard isGlassBg || isGlassFg else { continue }

                    let role: FilterRole = isGlassBg ? .glassBg : .glassFg
                    let slotIdx = roleIndices[role, default: 0]
                    roleIndices[role] = slotIdx + 1
                    let slotKey = FilterSlotKey(layerID: ObjectIdentifier(layer), role: role, slotIndex: slotIdx)
                    seenSlots.insert(slotKey)

                    guard let base = resolveBaseline(obj: obj, role: role, slotKey: slotKey, keySet: keySet),
                          !base.isEmpty else { continue }
                    appliedAny = true

                    var targets: [(String, Double)] = []
                    if isGlassBg {
                        if base["inputBlurRadius"] != nil {
                            targets.append(("inputBlurRadius", targetBlurRadius))
                        }
                        for band in 0...4 {
                            let k = "inputBlurOpacity\(band)"
                            if let b = base[k] {
                                targets.append((k, b * blurBandScale))
                            }
                        }
                        if let b = base["inputInnerRefractionAmount"] {
                            targets.append(("inputInnerRefractionAmount", b * refractMult))
                        }
                        if let b = base["inputOuterRefractionAmount"] {
                            targets.append(("inputOuterRefractionAmount", b * refractMult))
                        }
                        if let b = base["inputInnerRefractionHeight"] {
                            targets.append(("inputInnerRefractionHeight", b * heightMult))
                        }
                        if let b = base["inputOuterRefractionHeight"] {
                            targets.append(("inputOuterRefractionHeight", b * heightMult))
                        }
                        if let b = base["inputRefractionOpacity"] {
                            let v = (r < 0.01) ? 0.0 : min(1.0, b * (0.78 + 0.72 * r))
                            targets.append(("inputRefractionOpacity", v))
                        }
                        if let b = base["inputBleedAmount"] {
                            let v = (r < 0.01) ? 0.0 : b * (0.45 + 1.75 * r)
                            targets.append(("inputBleedAmount", v))
                        }
                        if let b = base["inputBleedHeight"] {
                            targets.append(("inputBleedHeight", b * heightMult))
                        }
                        if let b = base["inputBleedOpacity"] {
                            let v = (r < 0.01) ? 0.0 : min(1.0, b * (0.48 + 1.15 * r))
                            targets.append(("inputBleedOpacity", v))
                        }
                        if let b = base["inputFaceColorMatrixSaturation"] {
                            let v = max(0.65, b * (0.98 + 0.28 * r))
                            targets.append(("inputFaceColorMatrixSaturation", v))
                        }
                    } else {
                        if let b = base["inputRefractionAmount"] {
                            targets.append(("inputRefractionAmount", b * refractMult))
                        }
                        if let b = base["inputRefractionHeight"] {
                            targets.append(("inputRefractionHeight", b * heightMult))
                        }
                        if let b = base["inputAberrationAmount"] {
                            let v = (r < 0.02) ? 0.0 : b * (0.55 + 2.55 * r)
                            targets.append(("inputAberrationAmount", v))
                        }
                        if let b = base["inputAberrationHeight"] {
                            let v = (r < 0.02) ? 0.0 : b * heightMult
                            targets.append(("inputAberrationHeight", v))
                        }
                        if let b = base["inputEdgeOpacityStart"] {
                            targets.append(("inputEdgeOpacityStart", min(1.0, b * (0.62 + 0.95 * r))))
                        }
                        if let b = base["inputEdgeOpacityEnd"] {
                            targets.append(("inputEdgeOpacityEnd", min(1.0, b * (0.62 + 0.95 * r))))
                        }
                    }

                    // Collect only keys that genuinely differ from target (tight tolerance for small scalars).
                    var dirtyTargets: [(String, Double, Double)] = []
                    for (key, target) in targets {
                        let tol = max(0.0005, abs(target) * 0.005)
                        let current = (obj.value(forKey: key) as? NSNumber)?.doubleValue
                        if current == nil || abs(current! - target) > tol {
                            dirtyTargets.append((key, target, tol))
                        }
                    }
                    guard !dirtyTargets.isEmpty else { continue }

                    let filterName = obj.responds(to: nameSel) ? ((obj.value(forKey: "name") as? String) ?? "") : ""
                    let canUseKeyPath = !filterName.isEmpty
                        && !filterName.contains(".")
                        && !filterName.contains("@")
                        && nameCounts[filterName] == 1

                    if canUseKeyPath {
                        for (key, target, _) in dirtyTargets {
                            layer.setValue(NSNumber(value: target), forKeyPath: "filters.\(filterName).\(key)")
                        }
                        // Verify against the layer's live post-mutation filter array (NOT the pre-mutation `obj` snapshot!)
                        let liveFilterObj: AnyObject? = {
                            guard let live = layer.filters, filterIdx < live.count else { return nil }
                            return live[filterIdx] as AnyObject
                        }()
                        for (key, target, tol) in dirtyTargets {
                            let num = NSNumber(value: target)
                            let after = (liveFilterObj?.value(forKey: key) as? NSNumber)?.doubleValue
                            if after == nil || abs(after! - target) > max(0.002, tol * 2.0) {
                                obj.setValue(num, forKey: key)
                                needsReassign = true
                            } else {
                                keyPathSyncedUpdates.append((filterIdx, key, num))
                            }
                        }
                    } else {
                        for (key, target, _) in dirtyTargets {
                            obj.setValue(NSNumber(value: target), forKey: key)
                        }
                        needsReassign = true
                    }
                }

                if needsReassign {
                    // Preserve any sibling filter updates applied via keyPath before reassigning `layer.filters`
                    for (idx, key, num) in keyPathSyncedUpdates where idx < filters.count {
                        (filters[idx] as AnyObject).setValue(num, forKey: key)
                    }
                    layer.filters = filters
                }
            }

            if let subs = layer.sublayers {
                for sub in subs {
                    walkAndTune(sub, depth: depth + 1, seenSlots: &seenSlots, appliedAny: &appliedAny)
                }
            }
        }
    }
}

struct LegacyVisualEffectGlass: NSViewRepresentable {
    var cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.appearance = NSAppearance(named: .darkAqua)
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.appearance?.name != .darkAqua {
            nsView.appearance = NSAppearance(named: .darkAqua)
        }
        nsView.layer?.cornerRadius = cornerRadius
    }
}

struct NativeMacOSLiquidGlass: View {
    var cornerRadius: CGFloat
    var glassOpacity: Double
    var glassRefraction: Double = 0.65
    var glassDarkness: Double = 0.42
    var daylight: Double
    var isPink: Bool = false

    var body: some View {
        let f = min(max(glassOpacity, 0.0), 1.0)
        let r = min(max(glassRefraction, 0.0), 1.0)
        let d = min(max(glassDarkness, 0.0), 1.0)
        let tuning = ControlCenterGlassTuning(frost: f, refraction: r)

        if #available(macOS 26.0, *) {
            // Single native Control Center dark translucent glass view with real-time GPU optical filter tuning
            SingleNSGlassView(
                cornerRadius: cornerRadius,
                tuning: tuning
            )
        } else {
            LegacyVisualEffectGlass(cornerRadius: cornerRadius)
                .opacity(min(1.0, 0.28 + 0.50 * f + 0.22 * d))
        }
    }
}

struct LiquidGlassBackdropLayer: View {
    let isOffscreenPreview: Bool
    let daylight: Double
    let glassOpacity: Double
    var glassRefraction: Double = 0.65
    var glassDarkness: Double = 0.42
    var cornerRadius: CGFloat = 40
    var isCircle: Bool = false
    var isPink: Bool = false

    private var usesNativeGlass: Bool {
        if isOffscreenPreview { return false }
        if #available(macOS 26.0, *) { return true }
        return false
    }

    var body: some View {
        let f = min(max(glassOpacity, 0.00), 1.00)
        let r = min(max(glassRefraction, 0.00), 1.00)
        let d = min(max(glassDarkness, 0.00), 1.00)
        ZStack {
            if isOffscreenPreview {
                let previewFill = LinearGradient(
                    colors: [
                        Color(.sRGB, red: 0.05, green: 0.07, blue: 0.12, opacity: 0.24 + 0.34 * d + 0.16 * f),
                        Color(.sRGB, red: 0.03, green: 0.045, blue: 0.085, opacity: 0.28 + 0.38 * d + 0.14 * f),
                        Color(.sRGB, red: 0.04, green: 0.06, blue: 0.11, opacity: 0.32 + 0.36 * d + 0.16 * f)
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
                    glassOpacity: f,
                    glassRefraction: r,
                    glassDarkness: d,
                    daylight: daylight,
                    isPink: isPink
                )
            }

            // Delicate overhead sheen ONLY for offscreen preview / legacy macOS 14-15 fallback;
            // live macOS 26/27 NSGlassEffectView supplies its own pure hardware optical lighting.
            if !usesNativeGlass && (f > 0.04 || r > 0.10) {
                let sheen = LinearGradient(
                    colors: [
                        Color.white.opacity(0.05 + 0.08 * r),
                        .clear,
                        Color.white.opacity(0.02 + 0.04 * f)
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
        let refractionBucket: Int
    }

    private var cache: [Key: NSImage] = [:]

    func rimImage(
        cardSize: CGSize,
        cornerRadius: CGFloat,
        isCircle: Bool,
        isPink: Bool,
        isNight: Bool,
        nativeGlass: Bool,
        refraction: Double = 0.65
    ) -> NSImage {
        let rClamped = min(max(refraction, 0.0), 1.0)
        let bucket = Int((rClamped * 20.0).rounded())
        let key = Key(
            w: max(16, Int(cardSize.width.rounded())),
            h: max(16, Int(cardSize.height.rounded())),
            r: max(2, Int(cornerRadius.rounded())),
            isCircle: isCircle,
            isPink: isPink,
            isNight: isNight,
            nativeGlass: nativeGlass,
            refractionBucket: bucket
        )
        if let existing = cache[key] { return existing }

        let img = renderOpticalRim(
            cardW: CGFloat(key.w),
            cardH: CGFloat(key.h),
            radius: CGFloat(key.r),
            isCircle: isCircle,
            isPink: isPink,
            isNight: isNight,
            nativeGlass: nativeGlass,
            refraction: Double(bucket) / 20.0
        )
        if cache.count > 96 { cache.removeAll() }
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
        nativeGlass: Bool,
        refraction: Double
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

                // 2) Micro-Fresnel dispersion whisper tightly hugging the hairline (0.55 .. 1.75pt inward), scaled by refraction
                let rOpt = min(max(refraction, 0.0), 1.0)
                if rOpt > 0.01 && inward >= 0.55 && inward <= 1.75 {
                    let dispProf = Self.smoothstep(0.55, 0.95, inward) * (1.0 - Self.smoothstep(1.05, 1.75, inward))
                    let dispScale = (nativeGlass ? 0.34 : 0.44) * rOpt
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

                // 3) Razor-thin macOS 27 Specular Hairline (0.18 .. 1.20pt inward — scales cleanly with refraction)
                if inward >= 0.18 && inward <= 1.20 {
                    let peakW = 0.56 + 0.28 * max(upperEnergy, lowerEnergy)
                    let rimProf = Self.smoothstep(0.18, 0.42, inward) * (1.0 - Self.smoothstep(peakW * 0.70, peakW + 0.22, inward))
                    let rimStrength = nativeGlass ? (0.42 + 0.56 * rOpt) : (0.58 + 0.42 * rOpt)
                    let rimA = rimProf * specEnv * rimStrength * specularBoost
                    blendOver(1.0, 1.0, 1.0, rimA)
                }

                // 4) Ultra-fine macOS 27 Darkened Outer Separation Hairline (-0.28 .. +0.36pt at exact boundary)
                if inward >= -0.28 && inward <= 0.36 {
                    let outProf = Self.smoothstep(-0.28, 0.02, inward) * (1.0 - Self.smoothstep(0.12, 0.36, inward))
                    let edgeDarkA = outProf * (nativeGlass ? (isNight ? 0.30 : 0.24) : (isNight ? 0.40 : 0.32))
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
    var refraction: Double = 0.65
    var intensityScale: Double = 1.0

    private var hasNativeGlass: Bool {
        if isOffscreenPreview { return false }
        if #available(macOS 26.0, *) { return true }
        return false
    }

    var body: some View {
        let r = min(max(refraction, 0.0), 1.0)
        let img = LiquidGlassOpticalRimCache.shared.rimImage(
            cardSize: cardSize,
            cornerRadius: cornerRadius,
            isCircle: isCircle,
            isPink: isPink,
            isNight: isNight,
            nativeGlass: hasNativeGlass,
            refraction: r
        )
        let baseOpacity: Double = (hasNativeGlass ? (0.34 + 0.42 * r) : (0.72 + 0.28 * r)) * intensityScale
        let hoverOpacity: Double = isHovering ? min(1.0, baseOpacity + 0.22) : baseOpacity
        Image(nsImage: img)
            .interpolation(.high)
            .frame(width: cardSize.width, height: cardSize.height)
            .opacity(hoverOpacity)
            .animation(.easeOut(duration: 0.18), value: isHovering)
    }
}

// MARK: - Analytical SDF Thick-Glass Optical Edge Refraction, Dark Bevel Trough & Prismatic Caustics
// Dual-buffer Retina @2x physical optical model for distant overhead Sun & real-lunar-phase Moon light
// refracting through a thick (~8-12mm) beveled crystal slab:
//   Buffer 1 (`depth`, normal blend):
//     - Outer glass-cut edge + deep dark refractive glass-thickness bevel trough (1.0 .. wallCenter - 1.15pt)
//       giving unmistakable 3D physical glass slab depth & contrast against the refracted caustics.
//   Buffer 2 (`light`, restrained screen + chroma anchor):
//     1. Distant directional sunlight / real-lunar-phase azimuth light vectors (parallel rays -> strong curved-corner refraction)
//     2. Knife-sharp Fresnel outer chamfer glint (0.16 .. 1.30pt) focused around curved corners
//     3. Prominent 3-channel Cauchy prismatic dispersive inner caustic wall (~3.6 .. 6.0pt inward, scaling with glassRefraction):
//        warm amber-gold outer fringe | razor crystal caustic focal ridge | cool cyan-aqua inner dispersion fringe
//     4. Side-wall grazing light-pipe & continuous inner thickness conduit
//     5. Bottom-bevel Total Internal Reflection (TIR) caustic arc with INVERTED spectral dispersion on opposite lower corners
//     6. Restrained frost-coupled subsurface edge diffuse bleed (cleanly behind the inner caustic wall — never over-bright)

final class LiquidGlassCelestialEdgeCache {
    static let shared = LiquidGlassCelestialEdgeCache()

    struct EdgePair {
        let depth: NSImage
        let light: NSImage
    }

    private struct Key: Hashable {
        let w: Int
        let h: Int
        let r: Int
        let isCircle: Bool
        let isPink: Bool
        let sunBucket: Int
        let moonBucket: Int
        let moonAzBucket: Int
        let frostBucket: Int
        let refractBucket: Int
    }

    private var cache: [Key: EdgePair] = [:]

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

    private static func makeImage(from bytes: [UInt8], pxW: Int, pxH: Int, totalW: Double, totalH: Double) -> NSImage {
        let cs = CGColorSpaceCreateDeviceRGB()
        let data = Data(bytes)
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

    func edgePair(
        cardSize: CGSize,
        cornerRadius: CGFloat,
        isCircle: Bool,
        isPink: Bool,
        fraction: Double,
        lunar: LunarPhaseState,
        glassOpacity: Double,
        glassRefraction: Double
    ) -> EdgePair {
        let sunW = Self.smoothstep(0.24, 0.86, fraction)
        let phaseLum = 0.56 + 0.44 * pow(lunar.illumination, 0.72)
        let moonW = min(max(Self.smoothstep(0.66, 0.08, fraction) * phaseLum, 0.0), 1.0)
        let u = 1.0 - 2.0 * lunar.cycleFraction
        let moonAz = sin(u * Double.pi * 0.5)

        let fClamped = min(max(glassOpacity, 0.0), 1.0)
        let rClamped = min(max(glassRefraction, 0.0), 1.0)

        let sunB = Int((sunW * 16.0).rounded())
        let moonB = Int((moonW * 16.0).rounded())
        let moonAzB = Int((moonAz * 6.0).rounded())
        let frostB = Int((fClamped * 10.0).rounded())
        let refractB = Int((rClamped * 10.0).rounded())

        let key = Key(
            w: max(16, Int(cardSize.width.rounded())),
            h: max(16, Int(cardSize.height.rounded())),
            r: max(1, Int(cornerRadius.rounded())),
            isCircle: isCircle,
            isPink: isPink,
            sunBucket: sunB,
            moonBucket: moonB,
            moonAzBucket: moonAzB,
            frostBucket: frostB,
            refractBucket: refractB
        )
        if let existing = cache[key] { return existing }

        let pair = renderCelestialEdge(
            cardW: CGFloat(key.w),
            cardH: CGFloat(key.h),
            radius: CGFloat(key.r),
            isCircle: isCircle,
            isPink: isPink,
            sunWeight: Double(sunB) / 16.0,
            moonWeight: Double(moonB) / 16.0,
            moonAzimuth: Double(moonAzB) / 6.0,
            frost: Double(frostB) / 10.0,
            refraction: Double(refractB) / 10.0
        )
        if cache.count > 40 { cache.removeAll() }
        cache[key] = pair
        return pair
    }

    private func renderCelestialEdge(
        cardW: CGFloat,
        cardH: CGFloat,
        radius: CGFloat,
        isCircle: Bool,
        isPink: Bool,
        sunWeight: Double,
        moonWeight: Double,
        moonAzimuth: Double,
        frost: Double,
        refraction: Double
    ) -> EdgePair {
        let scale = 2.0
        let totalW = Double(cardW)
        let totalH = Double(cardH)
        let pxW = max(1, Int((totalW * scale).rounded()))
        let pxH = max(1, Int((totalH * scale).rounded()))

        if sunWeight <= 0.005 && moonWeight <= 0.005 {
            let empty = NSImage(size: NSSize(width: totalW, height: totalH))
            return EdgePair(depth: empty, light: empty)
        }

        let cx = totalW * 0.5
        let cy = totalH * 0.5
        let halfW = totalW * 0.5
        let halfH = totalH * 0.5
        let effectiveR = isCircle ? min(halfW, halfH) : min(Double(radius), min(halfW, halfH))

        let fOpt = min(max(frost, 0.0), 1.0)
        let rOpt = min(max(refraction, 0.0), 1.0)
        let maxDepth = min(20.0, min(halfW, halfH) * 0.45)

        // Thick-glass bevel geometry driven directly by glassRefraction slider:
        // wallCenter: ~3.6pt (flat) -> ~5.16pt (default 65%) -> ~6.0pt (100% deep crystal prism)
        let wallCenter = 3.60 + 2.40 * rOpt
        let disp = 0.65 + 0.90 * rOpt
        let prismScale = (rOpt < 0.01) ? 0.0 : (0.14 + 0.86 * rOpt)
        let troughEnd = wallCenter - 1.15
        let scatterDepth = 5.6 + 6.6 * fOpt
        let sideScatterDepth = 3.2 + 2.8 * fOpt
        let botScatterDepth = 3.4 + 3.0 * fOpt

        // Distant directional light vectors (parallel rays from overhead Sun / real-lunar-phase Moon)
        let sunTiltX = -0.18 + 0.10 * sunWeight
        let sunLen = hypot(sunTiltX, -1.0)
        let sunLx = sunTiltX / sunLen
        let sunLy = -1.0 / sunLen

        let moonTiltX = 0.44 * moonAzimuth
        let moonLen = hypot(moonTiltX, -1.0)
        let moonLx = moonTiltX / moonLen
        let moonLy = -1.0 / moonLen

        // Optical dispersion palettes
        let sunSpec: (Double, Double, Double) = isPink ? (1.00, 0.96, 0.96) : (1.00, 0.98, 0.91)
        let sunCore: (Double, Double, Double) = isPink ? (1.00, 0.94, 0.93) : (1.00, 0.96, 0.86)
        let sunWarm: (Double, Double, Double) = isPink ? (1.00, 0.56, 0.72) : (1.00, 0.66, 0.22)
        let sunCool: (Double, Double, Double) = isPink ? (0.48, 0.84, 1.00) : (0.38, 0.86, 1.00)
        let sunDiff: (Double, Double, Double) = isPink ? (0.98, 0.68, 0.76) : (0.99, 0.77, 0.34)

        let moonSpec: (Double, Double, Double) = (0.95, 0.98, 1.00)
        let moonCore: (Double, Double, Double) = (0.92, 0.97, 1.00)
        let moonWarm: (Double, Double, Double) = (0.76, 0.92, 1.00)
        let moonCool: (Double, Double, Double) = (0.38, 0.62, 1.00)
        let moonDiff: (Double, Double, Double) = (0.54, 0.76, 1.00)

        var depthBytes = [UInt8](repeating: 0, count: pxW * pxH * 4)
        var lightBytes = [UInt8](repeating: 0, count: pxW * pxH * 4)
        let totalLightW = min(1.0, sunWeight + moonWeight)

        for y in 0..<pxH {
            let py = (Double(y) + 0.5) / scale
            let pyNorm = py / totalH
            let fy = Double(y)
            let rowBase = y * pxW * 4
            for x in 0..<pxW {
                let px = (Double(x) + 0.5) / scale
                let d = Self.roundedRectSDF(px: px, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                if d > 0.38 || d < -maxDepth { continue }

                let insideMask = 1.0 - Self.smoothstep(-0.15, 0.35, d)
                if insideMask <= 0.001 { continue }
                let inward = max(0.0, -d)

                // Exact outward surface normal via finite-difference SDF gradient
                let eps = 0.35
                let gx = Self.roundedRectSDF(px: px + eps, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                       - Self.roundedRectSDF(px: px - eps, py: py, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                let gy = Self.roundedRectSDF(px: px, py: py + eps, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                       - Self.roundedRectSDF(px: px, py: py - eps, cx: cx, cy: cy, halfW: halfW, halfH: halfH, r: effectiveR)
                let gl = hypot(gx, gy) + 1e-6
                let nx = gx / gl
                let ny = gy / gl

                // Corner curvature lens concentration (peaks at 45°/135° curved corners on rounded rects)
                let cornerCurv = isCircle ? 0.0 : pow(min(1.0, 2.0 * abs(nx) * abs(ny)), 1.20)

                // --- BUFFER 1: Physical Thick-Glass Refractive Depth Trough & Outer Glass Cut ---
                var darkA = 0.0
                if inward <= 0.44 {
                    let cutProf = Self.smoothstep(-0.18, 0.08, inward) * (1.0 - Self.smoothstep(0.18, 0.44, inward))
                    darkA = max(darkA, cutProf * 0.28 * insideMask)
                }
                if prismScale > 0.01 && inward >= 0.95 && inward <= troughEnd + 1.05 {
                    let tProf = Self.smoothstep(0.95, 1.70, inward) * (1.0 - Self.smoothstep(troughEnd - 0.35, troughEnd + 1.00, inward))
                    let tGeom = isCircle ? (0.48 + 0.52 * abs(ny)) : (0.36 + 0.64 * max(abs(ny), cornerCurv))
                    let troughA = tProf * tGeom * (0.20 + 0.24 * rOpt) * prismScale * (0.55 + 0.45 * totalLightW) * insideMask
                    darkA = max(darkA, troughA)
                }

                // --- BUFFER 2: High-Contrast Fresnel Specular, Prismatic Caustics & Restrained Edge Diffusion ---
                var rAcc = 0.0
                var gAcc = 0.0
                var bAcc = 0.0
                var aAcc = 0.0

                func blendLight(_ cr: Double, _ cg: Double, _ cb: Double, _ alphaIn: Double) {
                    let a = min(max(alphaIn * insideMask, 0.0), 1.0)
                    if a <= 0.0005 { return }
                    let outA = a + aAcc * (1.0 - a)
                    if outA > 1e-5 {
                        rAcc = (cr * a + rAcc * aAcc * (1.0 - a)) / outA
                        gAcc = (cg * a + gAcc * aAcc * (1.0 - a)) / outA
                        bAcc = (cb * a + bAcc * aAcc * (1.0 - a)) / outA
                        aAcc = outA
                    }
                }

                func accumulateRefraction(
                    lx: Double,
                    ly: Double,
                    weight: Double,
                    spec: (Double, Double, Double),
                    core: (Double, Double, Double),
                    warm: (Double, Double, Double),
                    cool: (Double, Double, Double),
                    diff: (Double, Double, Double)
                ) {
                    let ndotl = nx * lx + ny * ly
                    let facingEntry = max(0.0, ndotl)
                    let facingTIR = max(0.0, -ndotl)
                    let oblique = isCircle ? pow(min(1.0, abs(nx * ly - ny * lx) * 1.15), 1.35) : cornerCurv
                    let lensFocus = 0.38 + 0.62 * oblique

                    // 1) Knife-sharp Fresnel Outer Entry Chamfer Specular (0.16 .. 1.30pt)
                    if facingEntry > 0.08 && inward >= 0.16 && inward <= 1.32 {
                        let bevelProf = Self.smoothstep(0.16, 0.42, inward) * (1.0 - Self.smoothstep(0.70, 1.30, inward))
                        let specA = bevelProf * pow(facingEntry, 1.55) * (0.58 + 0.42 * lensFocus) * weight * (0.34 + 0.24 * rOpt)
                        if specA > 0.001 {
                            blendLight(spec.0, spec.1, spec.2, specA)
                        }
                    }

                    // 2) Prominent 3-Channel Cauchy Prismatic Inner Caustic Wall (~3.6 .. 6.0pt inward)
                    if prismScale > 0.01 && facingEntry > 0.08 && inward >= wallCenter - 2.60 && inward <= wallCenter + 2.80 {
                        let cGain = pow(facingEntry, 1.25) * (0.45 + 0.55 * lensFocus) * weight * prismScale
                        // Long-wavelength warm dispersion band (bends less -> outer side of inner bevel)
                        let dwR = (inward - (wallCenter - 0.76 * disp)) / 0.68
                        let aR = exp(-(dwR * dwR)) * cGain * (0.18 + 0.26 * rOpt)
                        if aR > 0.001 {
                            blendLight(warm.0, warm.1, warm.2, aR)
                        }
                        // Short-wavelength cool optical dispersion band (bends more -> inner side of inner bevel)
                        let dwB = (inward - (wallCenter + 0.82 * disp)) / 0.76
                        let aB = exp(-(dwB * dwB)) * cGain * (0.16 + 0.24 * rOpt)
                        if aB > 0.001 {
                            blendLight(cool.0, cool.1, cool.2, aB)
                        }
                        // Focused crystal caustic focal line
                        let dwC = (inward - wallCenter) / 0.52
                        let aC = exp(-(dwC * dwC)) * cGain * (0.30 + 0.34 * rOpt)
                        if aC > 0.001 {
                            blendLight(core.0, core.1, core.2, aC)
                        }
                    }

                    // 3) Side-Wall Grazing Light-Pipe & Continuous Inner Thickness Conduit (|nx| > 0.25)
                    let absNx = abs(nx)
                    if absNx > 0.25 && inward >= 0.18 && inward <= 10.5 {
                        // Light-facing vertical wall catches slightly stronger grazing pipe reflection
                        let sideBias = 0.68 + 0.32 * max(0.0, nx * lx + 0.5)
                        let sideFacing = pow(absNx, 1.85) * Self.smoothstep(0.95, 0.08, pyNorm) * sideBias
                        if sideFacing > 0.005 {
                            if inward <= 1.35 {
                                let sideRim = Self.smoothstep(0.18, 0.46, inward) * (1.0 - Self.smoothstep(0.75, 1.32, inward))
                                let aS = sideRim * sideFacing * weight * (0.14 + 0.14 * rOpt)
                                if aS > 0.001 {
                                    blendLight(spec.0, spec.1, spec.2, aS)
                                }
                            }
                            let sideWall = wallCenter * 0.90
                            if prismScale > 0.01 && inward >= sideWall - 1.80 && inward <= sideWall + 2.00 {
                                let dwSW = (inward - sideWall) / 0.65
                                let aSW = exp(-(dwSW * dwSW)) * sideFacing * weight * prismScale * (0.10 + 0.16 * rOpt)
                                if aSW > 0.001 {
                                    blendLight(core.0, core.1, core.2, aSW)
                                }
                                let dwSB = (inward - (sideWall + 0.72 * disp)) / 0.75
                                let aSB = exp(-(dwSB * dwSB)) * sideFacing * weight * prismScale * (0.06 + 0.10 * rOpt)
                                if aSB > 0.001 {
                                    blendLight(cool.0, cool.1, cool.2, aSB)
                                }
                            }
                            if inward >= 2.60 {
                                let sideDiff = Self.smoothstep(2.60, 4.80, inward)
                                    * exp(-max(0.0, inward - 4.20) / sideScatterDepth)
                                    * (1.0 - Self.smoothstep(7.8, 10.5, inward))
                                let aSD = sideDiff * sideFacing * weight * (0.04 + 0.04 * fOpt)
                                if aSD > 0.001 {
                                    blendLight(diff.0, diff.1, diff.2, aSD)
                                }
                            }
                        }
                    }

                    // 4) Bottom-Bevel Total Internal Reflection (TIR) Caustic Arc & INVERTED Prismatic Dispersion
                    if facingTIR > 0.12 && pyNorm > 0.42 && inward >= 0.18 && inward <= 12.0 {
                        let tirMask = pow(facingTIR, 1.45) * Self.smoothstep(0.42, 0.85, pyNorm) * (0.46 + 0.54 * lensFocus) * weight
                        if inward <= 1.38 {
                            let tirRim = Self.smoothstep(0.18, 0.46, inward) * (1.0 - Self.smoothstep(0.74, 1.34, inward))
                            let aTR = tirRim * tirMask * (0.24 + 0.22 * rOpt)
                            if aTR > 0.001 {
                                blendLight(spec.0, spec.1, spec.2, aTR)
                            }
                        }
                        let botWall = wallCenter * 0.90
                        if prismScale > 0.01 && inward >= botWall - 2.40 && inward <= botWall + 2.60 {
                            // Inverted spectral dispersion at TIR exit: cool cyan outer -> crystal core -> warm amber inner
                            let dwTB = (inward - (botWall - 0.72 * disp)) / 0.68
                            let aTB = exp(-(dwTB * dwTB)) * tirMask * prismScale * (0.14 + 0.20 * rOpt)
                            if aTB > 0.001 {
                                blendLight(cool.0, cool.1, cool.2, aTB)
                            }
                            let dwTR = (inward - (botWall + 0.76 * disp)) / 0.72
                            let aTR = exp(-(dwTR * dwTR)) * tirMask * prismScale * (0.16 + 0.22 * rOpt)
                            if aTR > 0.001 {
                                blendLight(warm.0, warm.1, warm.2, aTR)
                            }
                            let dwTC = (inward - botWall) / 0.54
                            let aTC = exp(-(dwTC * dwTC)) * tirMask * prismScale * (0.24 + 0.28 * rOpt)
                            if aTC > 0.001 {
                                blendLight(core.0, core.1, core.2, aTC)
                            }
                        }
                        if inward >= 3.00 {
                            let tirDiff = Self.smoothstep(3.00, 5.40, inward)
                                * exp(-max(0.0, inward - 4.60) / botScatterDepth)
                                * (1.0 - Self.smoothstep(9.0, 12.0, inward))
                            let aTD = tirDiff * tirMask * (0.05 + 0.05 * fOpt)
                            if aTD > 0.001 {
                                blendLight(diff.0, diff.1, diff.2, aTD)
                            }
                        }
                    }

                    // 5) Restrained Top & Upper-Shoulder Subsurface Edge Diffuse Bleed (cleanly behind inner caustic wall)
                    if facingEntry > 0.08 && inward >= 3.00 && pyNorm < 0.56 {
                        let enterProf = Self.smoothstep(3.00, 5.80, inward)
                            * exp(-max(0.0, inward - 5.00) / scatterDepth)
                            * (1.0 - Self.smoothstep(14.0, 18.5, inward))
                        let edgeDiffA = enterProf * pow(facingEntry, 1.2) * Self.smoothstep(0.56, 0.04, pyNorm) * weight * (0.075 + 0.085 * fOpt)
                        if edgeDiffA > 0.001 {
                            blendLight(diff.0, diff.1, diff.2, edgeDiffA)
                        }
                    }
                }

                if sunWeight > 0.005 {
                    accumulateRefraction(
                        lx: sunLx, ly: sunLy, weight: sunWeight,
                        spec: sunSpec, core: sunCore, warm: sunWarm, cool: sunCool, diff: sunDiff
                    )
                }
                if moonWeight > 0.005 {
                    accumulateRefraction(
                        lx: moonLx, ly: moonLy, weight: moonWeight,
                        spec: moonSpec, core: moonCore, warm: moonWarm, cool: moonCool, diff: moonDiff
                    )
                }

                // Shared Interleaved Gradient Noise sub-LSB dither (zero 8-bit banding)
                let n1 = 0.06711056 * Double(x) + 0.00583715 * fy
                let f1 = n1 - floor(n1)
                let n2 = 52.9829189 * f1
                let ign = (n2 - floor(n2)) - 0.5

                if darkA > 0.001 {
                    let da = min(max(Int((darkA * 255.0 + ign * 0.65).rounded()), 0), 255)
                    if da > 0 {
                        depthBytes[rowBase + x * 4 + 0] = UInt8(min(da, Int((0.015 * Double(da)).rounded())))
                        depthBytes[rowBase + x * 4 + 1] = UInt8(min(da, Int((0.024 * Double(da)).rounded())))
                        depthBytes[rowBase + x * 4 + 2] = UInt8(min(da, Int((0.052 * Double(da)).rounded())))
                        depthBytes[rowBase + x * 4 + 3] = UInt8(da)
                    }
                }

                if aAcc > 0.001 {
                    let qa = min(max(Int((aAcc * 255.0 + ign * 0.75).rounded()), 0), 255)
                    if qa > 0 {
                        let premulR = min(max(Int((rAcc * aAcc * 255.0 + ign * 0.5).rounded()), 0), qa)
                        let premulG = min(max(Int((gAcc * aAcc * 255.0 + ign * 0.5).rounded()), 0), qa)
                        let premulB = min(max(Int((bAcc * aAcc * 255.0 + ign * 0.5).rounded()), 0), qa)
                        lightBytes[rowBase + x * 4 + 0] = UInt8(premulR)
                        lightBytes[rowBase + x * 4 + 1] = UInt8(premulG)
                        lightBytes[rowBase + x * 4 + 2] = UInt8(premulB)
                        lightBytes[rowBase + x * 4 + 3] = UInt8(qa)
                    }
                }
            }
        }

        return EdgePair(
            depth: Self.makeImage(from: depthBytes, pxW: pxW, pxH: pxH, totalW: totalW, totalH: totalH),
            light: Self.makeImage(from: lightBytes, pxW: pxW, pxH: pxH, totalW: totalW, totalH: totalH)
        )
    }
}

struct LiquidGlassCelestialEdgeView: View {
    let cardSize: CGSize
    let cornerRadius: CGFloat
    let isCircle: Bool
    let isPink: Bool
    let fraction: Double
    let lunar: LunarPhaseState
    let glassOpacity: Double
    let glassRefraction: Double

    var body: some View {
        let pair = LiquidGlassCelestialEdgeCache.shared.edgePair(
            cardSize: cardSize,
            cornerRadius: cornerRadius,
            isCircle: isCircle,
            isPink: isPink,
            fraction: fraction,
            lunar: lunar,
            glassOpacity: glassOpacity,
            glassRefraction: glassRefraction
        )
        ZStack {
            // 1. Physical thick-glass dark refractive bevel trough & outer glass cut
            Image(nsImage: pair.depth)
                .interpolation(.high)
                .frame(width: cardSize.width, height: cardSize.height)
            // 2. Whisper normal chroma anchor so warm amber / cyan dispersion holds on bright wallpapers
            Image(nsImage: pair.light)
                .interpolation(.high)
                .frame(width: cardSize.width, height: cardSize.height)
                .opacity(0.18)
            // 3. Crisp screen-blended Fresnel bevel glint, 3-band Cauchy prismatic caustics & TIR bounce
            Image(nsImage: pair.light)
                .interpolation(.high)
                .frame(width: cardSize.width, height: cardSize.height)
                .blendMode(.screen)
                .opacity(0.76)
        }
    }
}

// MARK: - Layer 2C: Vibrant Multi-Blend-Mode Carved Liquid Glass Mountain ("厚玻璃活力刻痕" — All 11 Famous Peaks!)
// Splits physical optical carving into 5 view-level SwiftUI blend layers composited directly onto live NSGlassEffectView:
//   1. .plusDarker  (Linear Burn)  — Deep rear parallax shadow, thick-glass bevel trough & crisp V-groove cut
//   2. .overlay     (Contrast)     — Sculpted crystal facets & beveled contour relief amplifying backdrop hues
//   3. .colorDodge  (Caustic Lens) — Sunlit internal refraction, Cauchy prism dispersion & focused caustic crest
//   4. .plusLighter (Light Vibrant)— Luminous front specular hairline, recessed inner wall & micro-Fresnel catch
//   5. .normal      (Whisper)      — Delicate chroma/hairline anchor guaranteeing legibility on pure #000 and #FFF

struct LiquidGlassMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let glassOpacity: Double
    var glassRefraction: Double = 0.65
    let phase: Double

    private enum VibrantPass: Equatable {
        case darkDepth
        case contrastRelief
        case causticDodge
        case specularVibrant
        case chromaAnchor
    }

    private struct StaticPassView: View, Equatable {
        let pass: VibrantPass
        let style: WidgetStyleMix
        let fraction: Double
        let glassOpacity: Double
        let glassRefraction: Double

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.pass == rhs.pass
                && lhs.style == rhs.style
                && abs(lhs.fraction - rhs.fraction) < 0.0005
                && abs(lhs.glassOpacity - rhs.glassOpacity) < 0.0005
                && abs(lhs.glassRefraction - rhs.glassRefraction) < 0.0005
        }

        var body: some View {
            let host = LiquidGlassMountainLayer(
                style: style,
                fraction: fraction,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                phase: 0
            )
            let profile = FamousPeakGeometryCatalog.profile(for: style.peak)
            let g = min(max(glassOpacity, 0.00), 1.00)
            let rNorm = min(max(glassRefraction, 0.00), 1.00)
            let rBoost = 0.74 + 0.42 * rNorm
            let isPink = style.peak.isPinkAlpenglow
            host.vibrantPassCanvas(pass, profile: profile, g: g, rNorm: rNorm, rBoost: rBoost, isPink: isPink)
        }
    }

    private struct TraceGeometry {
        let rect: CGRect
        let size: CGSize
        let mountainPath: Path
        let skylinePath: Path
        let skyShadowPath: Path
        let skyMidPath: Path
        let skyInnerPath: Path
        let skyWarmDispPath: Path?
        let skyCoolDispPath: Path?
        let ribEntries: [(Path, [CGPoint], Path, [CGPoint], Path, [CGPoint], Path, [CGPoint])]
        let loneTreePath: Path?
        let wallDepth: CGFloat
        let ribDepth: CGFloat
        let isMirrorLake: Bool
        let shoreNorm: Double
        let snowBaseNorm: Double?
        let reflBottomNorm: Double?
        let warmStops: [Gradient.Stop]
        let coolStops: [Gradient.Stop]
    }

    var body: some View {
        let profile = FamousPeakGeometryCatalog.profile(for: style.peak)
        let g = min(max(glassOpacity, 0.00), 1.00)
        let rNorm = min(max(glassRefraction, 0.00), 1.00)
        let rBoost = 0.74 + 0.42 * rNorm
        let isPink = style.peak.isPinkAlpenglow

        ZStack {
            // 1. Dark Vibrancy (Linear Burn): carved glass thickness trough & rear depth shadow (static wrt `phase`)
            StaticPassView(pass: .darkDepth, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
                .blendMode(.plusDarker)

            // 2. Contrast Vibrancy (Overlay): sculpted prism facets & beveled glass contour (static wrt `phase`)
            StaticPassView(pass: .contrastRelief, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
                .blendMode(.overlay)

            // 3. Refractive Caustic Focus (Color Dodge): the ONLY pass with live ambient shimmer (`phase`)
            vibrantPassCanvas(.causticDodge, profile: profile, g: g, rNorm: rNorm, rBoost: rBoost, isPink: isPink)
                .blendMode(.colorDodge)

            // 4. Light Vibrancy (Linear Dodge / Plus Lighter): razor front specular & micro-Fresnel (static wrt `phase`)
            StaticPassView(pass: .specularVibrant, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
                .blendMode(.plusLighter)

            // 5. Whisper Chroma Anchor (Normal): subtle golden/silver quota cue & hairline anchor (static wrt `phase`)
            StaticPassView(pass: .chromaAnchor, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
        }
    }

    private func vibrantPassCanvas(
        _ pass: VibrantPass,
        profile: PeakVectorProfile,
        g: Double,
        rNorm: Double,
        rBoost: Double,
        isPink: Bool
    ) -> some View {
        Canvas { ctx, size in
            let geom = buildGeometry(profile: profile, size: size, rNorm: rNorm)
            switch pass {
            case .darkDepth:
                drawDarkDepthPass(ctx: &ctx, profile: profile, geom: geom, g: g, rNorm: rNorm, isPink: isPink)
            case .contrastRelief:
                drawContrastReliefPass(ctx: &ctx, profile: profile, geom: geom, g: g, rBoost: rBoost, isPink: isPink)
            case .causticDodge:
                drawCausticDodgePass(ctx: &ctx, profile: profile, geom: geom, g: g, rNorm: rNorm, rBoost: rBoost, isPink: isPink)
            case .specularVibrant:
                drawSpecularVibrantPass(ctx: &ctx, profile: profile, geom: geom, isPink: isPink)
            case .chromaAnchor:
                drawChromaAnchorPass(ctx: &ctx, profile: profile, geom: geom, g: g, rBoost: rBoost, isPink: isPink)
            }
        }
    }

    private func buildGeometry(profile: PeakVectorProfile, size: CGSize, rNorm: Double) -> TraceGeometry {
        let rect = CGRect(origin: .zero, size: size)
        let mountainPath = profile.silhouettePath(in: size)
        let skylinePath = profile.skylinePath(in: size)
        let skylinePts = profile.skylinePoints(in: size)

        let sizeScale = min(1.0, max(0.72, Double(min(size.width, size.height)) / 165.0))
        let wallDepth = CGFloat((2.4 + 2.4 * rNorm) * sizeScale)
        let ribDepth = wallDepth * 0.56

        let skyShadowPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth * 1.18))
        let skyMidPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth * 0.48))
        let skyInnerPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth))

        let skyWarmDispPath: Path?
        let skyCoolDispPath: Path?
        if rNorm > 0.08 {
            let dispSpread = CGFloat((0.45 + 0.42 * rNorm) * sizeScale)
            skyWarmDispPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: max(0.8, wallDepth - dispSpread)))
            skyCoolDispPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth + dispSpread * 1.15))
        } else {
            skyWarmDispPath = nil
            skyCoolDispPath = nil
        }

        let ribEntries: [(Path, [CGPoint], Path, [CGPoint], Path, [CGPoint], Path, [CGPoint])] = profile.ridgeLines.compactMap { rib in
            guard rib.count >= 2 else { return nil }
            let pts = rib.map { CGPoint(x: $0.0 * size.width, y: $0.1 * size.height) }
            let shPts = offsetRibPoints(pts, depth: ribDepth * 1.18)
            let midPts = offsetRibPoints(pts, depth: ribDepth * 0.48)
            let inPts = offsetRibPoints(pts, depth: ribDepth)
            return (
                polylinePath(pts), pts,
                polylinePath(shPts), shPts,
                polylinePath(midPts), midPts,
                polylinePath(inPts), inPts
            )
        }

        let loneTreePath: Path? = (style.peak == .genyen && profile.facets.count >= 8)
            ? facetPath(profile.facets[7].pts, in: size)
            : nil

        let mirrorMetrics = style.peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = mirrorMetrics?.shoreNorm ?? 0.654
        let snowBaseNorm = mirrorMetrics?.snowBaseNorm ?? style.peak.foregroundSnowBaseNorm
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
        let coolStops = alpenglowMaskStops(
            fraction: fraction,
            effectivePeakTop: profile.peakTopRatio,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            snowBaseNorm: snowBaseNorm,
            reflBottomNorm: reflBottomNorm,
            inverted: true
        )

        return TraceGeometry(
            rect: rect,
            size: size,
            mountainPath: mountainPath,
            skylinePath: skylinePath,
            skyShadowPath: skyShadowPath,
            skyMidPath: skyMidPath,
            skyInnerPath: skyInnerPath,
            skyWarmDispPath: skyWarmDispPath,
            skyCoolDispPath: skyCoolDispPath,
            ribEntries: ribEntries,
            loneTreePath: loneTreePath,
            wallDepth: wallDepth,
            ribDepth: ribDepth,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            snowBaseNorm: snowBaseNorm,
            reflBottomNorm: reflBottomNorm,
            warmStops: warmStops,
            coolStops: coolStops
        )
    }

    private func drawQuotaSplit(
        ctx: inout GraphicsContext,
        geom: TraceGeometry,
        draw: (inout GraphicsContext, Bool) -> Void
    ) {
        if fraction < 0.995 {
            ctx.drawLayer { layer in
                draw(&layer, false)
                if fraction > 0.005 {
                    layer.blendMode = .destinationIn
                    layer.fill(
                        Path(geom.rect),
                        with: .linearGradient(
                            Gradient(stops: geom.coolStops),
                            startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                        )
                    )
                }
            }
        }
        if fraction > 0.005 {
            ctx.drawLayer { layer in
                draw(&layer, true)
                layer.blendMode = .destinationIn
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: geom.warmStops),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }
    }

    // MARK: Pass 1 — Dark Vibrancy (.plusDarker / Linear Burn)
    private func drawDarkDepthPass(
        ctx: inout GraphicsContext,
        profile: PeakVectorProfile,
        geom: TraceGeometry,
        g: Double,
        rNorm: Double,
        isPink: Bool
    ) {
        // Optional obsidian-void mountain cavity deepens underlying wallpaper hues richly instead of flat gray
        if style.emptyStyle == .obsidianVoid {
            ctx.drawLayer { body in
                body.clip(to: geom.mountainPath)
                body.fill(Path(geom.rect), with: .color(Color(red: 0.03, green: 0.06, blue: 0.14).opacity(0.14 + 0.16 * g)))
            }
        }

        drawQuotaSplit(ctx: &ctx, geom: geom) { layer, isWarm in
            let grooveCol: Color = isWarm
                ? (isPink ? Color(red: 0.16, green: 0.05, blue: 0.11) : Color(red: 0.14, green: 0.08, blue: 0.03))
                : Color(red: 0.04, green: 0.09, blue: 0.22)

            // 1A. Deep rear-plane optical parallax shadow cast onto the back face of the glass slab
            var depthShadow = layer
            depthShadow.clip(to: geom.mountainPath)
            depthShadow.addFilter(.blur(radius: 2.5))
            depthShadow.drawLayer { dCtx in
                dCtx.stroke(
                    geom.skyShadowPath,
                    with: skylineShading(grooveCol, profile: profile, size: geom.size, edgeAlpha: 0.08, crownAlpha: 0.22),
                    style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                )
                for (_, _, shPath, shPts, _, _, _, _) in geom.ribEntries {
                    dCtx.stroke(
                        shPath,
                        with: ribShading(grooveCol, pts: shPts, size: geom.size, peakAlpha: 0.16),
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // 1B. Thick-glass refractive bevel wall trough (perpendicular inward extrusion between front & inner wall)
            var troughCtx = layer
            troughCtx.clip(to: geom.mountainPath)
            troughCtx.addFilter(.blur(radius: 0.85))
            troughCtx.drawLayer { tCtx in
                let wallAlpha = (isWarm ? 0.19 : 0.17) + 0.08 * rNorm
                tCtx.stroke(
                    geom.skyMidPath,
                    with: skylineShading(grooveCol, profile: profile, size: geom.size, edgeAlpha: 0.09, crownAlpha: wallAlpha),
                    style: StrokeStyle(lineWidth: max(2.1, geom.wallDepth * 0.80), lineCap: .round, lineJoin: .round)
                )
                let ribWallAlpha = (isWarm ? 0.14 : 0.12) + 0.05 * rNorm
                for (_, _, _, _, midPath, midPts, _, _) in geom.ribEntries {
                    tCtx.stroke(
                        midPath,
                        with: ribShading(grooveCol, pts: midPts, size: geom.size, peakAlpha: ribWallAlpha),
                        style: StrokeStyle(lineWidth: max(1.25, geom.ribDepth * 0.70), lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // 1C. Crisp front V-groove cut edge (+0.44pt, +0.60pt) — carves unmistakable relief even on pure white windows
            var vCutCtx = layer
            vCutCtx.translateBy(x: 0.44, y: 0.60)
            vCutCtx.stroke(
                geom.skylinePath,
                with: skylineShading(grooveCol, profile: profile, size: geom.size, edgeAlpha: 0.13, crownAlpha: isWarm ? 0.30 : 0.28),
                style: StrokeStyle(lineWidth: 1.08, lineCap: .round, lineJoin: .round)
            )
            for (rp, pts, _, _, _, _, _, _) in geom.ribEntries {
                vCutCtx.stroke(
                    rp,
                    with: ribShading(grooveCol, pts: pts, size: geom.size, peakAlpha: 0.21),
                    style: StrokeStyle(lineWidth: 0.74, lineCap: .round, lineJoin: .round)
                )
            }
            if let tree = geom.loneTreePath {
                vCutCtx.stroke(tree, with: .color(grooveCol.opacity(0.22)), style: StrokeStyle(lineWidth: 0.72, lineJoin: .round))
            }
        }
    }

    // MARK: Pass 2 — Contrast Vibrancy (.overlay)
    private func drawContrastReliefPass(
        ctx: inout GraphicsContext,
        profile: PeakVectorProfile,
        geom: TraceGeometry,
        g: Double,
        rBoost: Double,
        isPink: Bool
    ) {
        // 2A. Sculpted frosted-crystal facets modulating live wallpaper contrast like cut prism planes
        if style.emptyStyle == .frostedSnow {
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                let frostScale = 0.62 + 0.38 * g
                let frostTint = isPink
                    ? Color(red: 0.96, green: 0.92, blue: 0.99)
                    : Color(red: 0.92, green: 0.96, blue: 1.00)
                for (idx, f) in profile.facets.enumerated() {
                    let p = facetPath(f.pts, in: geom.size)
                    let facetAlpha: Double
                    if idx == 0 {
                        facetAlpha = 0.055 * frostScale
                    } else if style.peak == .genyen && idx == 7 {
                        facetAlpha = 0.11 * frostScale
                    } else {
                        facetAlpha = (idx % 2 == 0 ? 0.125 : 0.042) * frostScale
                    }
                    layer.fill(p, with: .color(frostTint.opacity(facetAlpha)))
                }
                layer.blendMode = .destinationIn
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: .white, location: 0.00),
                            .init(color: .white, location: 0.56),
                            .init(color: Color.white.opacity(0.38), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }

        // 2B. Sunlit golden / lotus-pink vibrant crystal facet tint
        if fraction > 0.005 {
            let isHollow = (style.emptyStyle == .hollowWire)
            let causticScale = (isHollow ? (0.30 + 0.14 * g) : (0.64 + 0.42 * g)) * rBoost
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                let facetCount = profile.facets.count
                for (idx, f) in profile.facets.enumerated() {
                    let p = facetPath(f.pts, in: geom.size)
                    let col: Color
                    if idx == 0 {
                        col = isPink
                            ? Color(red: 1.00, green: 0.80, blue: 0.88).opacity(0.08 * causticScale)
                            : Color(red: 1.00, green: 0.84, blue: 0.48).opacity(0.08 * causticScale)
                    } else if style.peak == .genyen && idx == 6 {
                        col = Color(red: 0.36, green: 0.72, blue: 0.44).opacity(0.11 * causticScale)
                    } else if style.peak == .genyen && idx == 7 {
                        col = Color(red: 0.16, green: 0.38, blue: 0.24).opacity(0.16 * causticScale)
                    } else if geom.isMirrorLake && idx == facetCount - 2 {
                        col = Color(red: 0.24, green: 0.46, blue: 0.74).opacity(0.07 * causticScale)
                    } else if geom.isMirrorLake && idx == facetCount - 1 {
                        col = Color(red: 1.00, green: 0.86, blue: 0.52).opacity(0.16 * causticScale)
                    } else if isPink {
                        let isLitPlane = (idx % 2 == 1)
                        col = isLitPlane
                            ? Color(red: 1.00, green: 0.86, blue: 0.76).opacity(0.20 * causticScale)
                            : Color(red: 0.96, green: 0.66, blue: 0.78).opacity(0.08 * causticScale)
                    } else {
                        let isLitPlane = (idx % 2 == 0)
                        col = isLitPlane
                            ? Color(red: 1.00, green: 0.88, blue: 0.54).opacity(0.19 * causticScale)
                            : Color(red: 0.96, green: 0.68, blue: 0.28).opacity(0.07 * causticScale)
                    }
                    layer.fill(p, with: .color(col))
                }
                layer.blendMode = .destinationIn
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: geom.warmStops),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }

        // 2C. Vibrant beveled ridge & recessed inner-wall contrast sheen
        drawQuotaSplit(ctx: &ctx, geom: geom) { layer, isWarm in
            let ovCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.88, blue: 0.93) : Color(red: 1.00, green: 0.90, blue: 0.64))
                : Color(red: 0.86, green: 0.94, blue: 1.00)

            var innerOv = layer
            innerOv.clip(to: geom.mountainPath)
            innerOv.addFilter(.blur(radius: 0.55))
            innerOv.drawLayer { iCtx in
                iCtx.stroke(
                    geom.skyInnerPath,
                    with: skylineShading(ovCol, profile: profile, size: geom.size, edgeAlpha: 0.08, crownAlpha: isWarm ? 0.20 : 0.16),
                    style: StrokeStyle(lineWidth: 1.15, lineCap: .round, lineJoin: .round)
                )
                for (_, _, _, _, _, _, inPath, inPts) in geom.ribEntries {
                    iCtx.stroke(
                        inPath,
                        with: ribShading(ovCol, pts: inPts, size: geom.size, peakAlpha: isWarm ? 0.14 : 0.11),
                        style: StrokeStyle(lineWidth: 0.72, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            var frontOv = layer
            frontOv.translateBy(x: -0.20, y: -0.30)
            frontOv.stroke(
                geom.skylinePath,
                with: skylineShading(ovCol, profile: profile, size: geom.size, edgeAlpha: 0.12, crownAlpha: isWarm ? 0.25 : 0.20),
                style: StrokeStyle(lineWidth: 1.10, lineCap: .round, lineJoin: .round)
            )
            for (rp, pts, _, _, _, _, _, _) in geom.ribEntries {
                frontOv.stroke(
                    rp,
                    with: ribShading(ovCol, pts: pts, size: geom.size, peakAlpha: isWarm ? 0.18 : 0.14),
                    style: StrokeStyle(lineWidth: 0.75, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    // MARK: Pass 3 — Refractive Caustic Lens Focusing (.colorDodge)
    private func drawCausticDodgePass(
        ctx: inout GraphicsContext,
        profile: PeakVectorProfile,
        geom: TraceGeometry,
        g: Double,
        rNorm: Double,
        rBoost: Double,
        isPink: Bool
    ) {
        // 3A. Sunlit edge-lit internal crystal caustic focusing live wallpaper light beneath the carved skyline
        if fraction > 0.005 {
            let isHollow = (style.emptyStyle == .hollowWire)
            let causticScale = (isHollow ? (0.24 + 0.12 * g) : (0.48 + 0.36 * g)) * rBoost
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)

                var edgeGlow = layer
                edgeGlow.addFilter(.blur(radius: 5.2))
                edgeGlow.translateBy(x: 0, y: 2.0)
                let edgeGlowCol = isPink
                    ? Color(red: 1.00, green: 0.78, blue: 0.86).opacity(0.22 * (0.65 + 0.35 * g))
                    : Color(red: 1.00, green: 0.82, blue: 0.42).opacity(0.20 * (0.65 + 0.35 * g))
                edgeGlow.stroke(
                    geom.skylinePath,
                    with: .color(edgeGlowCol),
                    style: StrokeStyle(lineWidth: 6.2, lineCap: .round, lineJoin: .round)
                )

                let drift = sin(phase * 0.35) * 9.0
                let shimmerCol = isPink
                    ? Color(red: 1.00, green: 0.82, blue: 0.88).opacity(0.085 * causticScale)
                    : Color(red: 1.00, green: 0.90, blue: 0.64).opacity(0.080 * causticScale)
                layer.fill(
                    Path(geom.rect),
                    with: .radialGradient(
                        Gradient(colors: [shimmerCol, .clear]),
                        center: CGPoint(x: geom.size.width * 0.50 + drift, y: geom.size.height * max(0.55, profile.peakTopRatio + 0.28)),
                        startRadius: 4,
                        endRadius: geom.size.width * 0.44
                    )
                )

                layer.blendMode = .destinationIn
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: geom.warmStops),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }

        // 3B. Carved inner-wall optical caustic, Cauchy prism micro-dispersion & front groove halo
        drawQuotaSplit(ctx: &ctx, geom: geom) { layer, isWarm in
            let dodgeCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.74, blue: 0.86) : Color(red: 1.00, green: 0.80, blue: 0.38))
                : Color(red: 0.60, green: 0.86, blue: 1.00)
            let warmPrismCol: Color = isPink
                ? Color(red: 1.00, green: 0.62, blue: 0.78)
                : Color(red: 1.00, green: 0.72, blue: 0.26)
            let coolPrismCol = Color(red: 0.40, green: 0.84, blue: 1.00)

            // Cauchy chromatic dispersion along the deep recessed glass wall
            if let warmPath = geom.skyWarmDispPath, let coolPath = geom.skyCoolDispPath {
                var warmDisp = layer
                warmDisp.clip(to: geom.mountainPath)
                warmDisp.addFilter(.blur(radius: 0.42))
                warmDisp.stroke(
                    warmPath,
                    with: skylineShading(warmPrismCol, profile: profile, size: geom.size, edgeAlpha: 0.05, crownAlpha: 0.12 + 0.14 * rNorm),
                    style: StrokeStyle(lineWidth: 0.88, lineCap: .round, lineJoin: .round)
                )

                var coolDisp = layer
                coolDisp.clip(to: geom.mountainPath)
                coolDisp.addFilter(.blur(radius: 0.45))
                coolDisp.stroke(
                    coolPath,
                    with: skylineShading(coolPrismCol, profile: profile, size: geom.size, edgeAlpha: 0.05, crownAlpha: 0.10 + 0.14 * rNorm),
                    style: StrokeStyle(lineWidth: 0.88, lineCap: .round, lineJoin: .round)
                )
            }

            // Recessed inner-glass wall caustic focal ridge
            var innerDodge = layer
            innerDodge.clip(to: geom.mountainPath)
            innerDodge.addFilter(.blur(radius: 0.50))
            innerDodge.drawLayer { iCtx in
                iCtx.stroke(
                    geom.skyInnerPath,
                    with: skylineShading(dodgeCol, profile: profile, size: geom.size, edgeAlpha: 0.07, crownAlpha: isWarm ? 0.20 : 0.16),
                    style: StrokeStyle(lineWidth: 1.02, lineCap: .round, lineJoin: .round)
                )
                for (_, _, _, _, _, _, inPath, inPts) in geom.ribEntries {
                    iCtx.stroke(
                        inPath,
                        with: ribShading(dodgeCol, pts: inPts, size: geom.size, peakAlpha: isWarm ? 0.14 : 0.11),
                        style: StrokeStyle(lineWidth: 0.68, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // Soft optical caustic scatter halo along the front carved groove
            var haloDodge = layer
            haloDodge.addFilter(.blur(radius: 2.2))
            haloDodge.drawLayer { hCtx in
                let haloAlpha: Double = isWarm ? 0.22 : 0.15
                hCtx.stroke(
                    geom.skylinePath,
                    with: skylineShading(dodgeCol, profile: profile, size: geom.size, edgeAlpha: haloAlpha * 0.36, crownAlpha: haloAlpha),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
                for (rp, pts, _, _, _, _, _, _) in geom.ribEntries {
                    hCtx.stroke(
                        rp,
                        with: ribShading(dodgeCol, pts: pts, size: geom.size, peakAlpha: haloAlpha * 0.62),
                        style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // Focused front crest lens highlight
            var frontDodge = layer
            frontDodge.translateBy(x: -0.24, y: -0.34)
            frontDodge.stroke(
                geom.skylinePath,
                with: skylineShading(dodgeCol, profile: profile, size: geom.size, edgeAlpha: 0.08, crownAlpha: isWarm ? 0.18 : 0.14),
                style: StrokeStyle(lineWidth: 0.90, lineCap: .round, lineJoin: .round)
            )
        }
    }

    // MARK: Pass 4 — Light Vibrancy (.plusLighter / Linear Dodge)
    private func drawSpecularVibrantPass(
        ctx: inout GraphicsContext,
        profile: PeakVectorProfile,
        geom: TraceGeometry,
        isPink: Bool
    ) {
        drawQuotaSplit(ctx: &ctx, geom: geom) { layer, isWarm in
            let innerCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.86, blue: 0.92) : Color(red: 1.00, green: 0.90, blue: 0.64))
                : Color(red: 0.80, green: 0.92, blue: 1.00)
            let fresnelCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.72, blue: 0.84) : Color(red: 1.00, green: 0.78, blue: 0.34))
                : Color(red: 0.56, green: 0.88, blue: 1.00)
            let specSkyCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.94, blue: 0.96) : Color(red: 1.00, green: 0.96, blue: 0.82))
                : Color(red: 0.94, green: 0.98, blue: 1.00)
            let specRibCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.88, blue: 0.92) : Color(red: 1.00, green: 0.93, blue: 0.74))
                : Color(red: 0.90, green: 0.96, blue: 1.00)

            // 4A. Recessed inner-glass wall luminous catch-light (keeps 3D depth glowing even over pure black)
            var innerLight = layer
            innerLight.clip(to: geom.mountainPath)
            innerLight.addFilter(.blur(radius: 0.50))
            innerLight.drawLayer { iCtx in
                iCtx.stroke(
                    geom.skyInnerPath,
                    with: skylineShading(innerCol, profile: profile, size: geom.size, edgeAlpha: 0.07, crownAlpha: isWarm ? 0.22 : 0.18),
                    style: StrokeStyle(lineWidth: 0.96, lineCap: .round, lineJoin: .round)
                )
                for (_, _, _, _, _, _, inPath, inPts) in geom.ribEntries {
                    iCtx.stroke(
                        inPath,
                        with: ribShading(innerCol, pts: inPts, size: geom.size, peakAlpha: isWarm ? 0.15 : 0.12),
                        style: StrokeStyle(lineWidth: 0.66, lineCap: .round, lineJoin: .round)
                    )
                }
                if let tree = geom.loneTreePath {
                    var treeDepth = iCtx
                    treeDepth.translateBy(x: 0.7, y: 1.2)
                    treeDepth.stroke(tree, with: .color(innerCol.opacity(isWarm ? 0.15 : 0.11)), style: StrokeStyle(lineWidth: 0.56, lineJoin: .round))
                }
            }

            // 4B. Front micro-Fresnel refraction whisper (+0.18pt, +0.26pt)
            var fresnelCtx = layer
            fresnelCtx.translateBy(x: 0.18, y: 0.26)
            let fAlpha: Double = isWarm ? 0.26 : 0.18
            fresnelCtx.stroke(
                geom.skylinePath,
                with: skylineShading(fresnelCol, profile: profile, size: geom.size, edgeAlpha: fAlpha * 0.35, crownAlpha: fAlpha),
                style: StrokeStyle(lineWidth: 0.86, lineCap: .round, lineJoin: .round)
            )

            // 4C. Razor-sharp front-surface vibrant specular crest (-0.24pt, -0.34pt)
            var specCtx = layer
            specCtx.translateBy(x: -0.24, y: -0.34)
            specCtx.stroke(
                geom.skylinePath,
                with: skylineShading(specSkyCol, profile: profile, size: geom.size, edgeAlpha: isWarm ? 0.20 : 0.16, crownAlpha: isWarm ? 0.44 : 0.36),
                style: StrokeStyle(lineWidth: 0.94, lineCap: .round, lineJoin: .round)
            )
            for (rp, pts, _, _, _, _, _, _) in geom.ribEntries {
                specCtx.stroke(
                    rp,
                    with: ribShading(specRibCol, pts: pts, size: geom.size, peakAlpha: isWarm ? 0.34 : 0.28),
                    style: StrokeStyle(lineWidth: 0.68, lineCap: .round, lineJoin: .round)
                )
            }
            if let tree = geom.loneTreePath {
                specCtx.stroke(tree, with: .color(specRibCol.opacity(isWarm ? 0.30 : 0.24)), style: StrokeStyle(lineWidth: 0.60, lineJoin: .round))
            }

            // 4D. Mirror-lake vibrant water-ripple traces + micro glass-depth echo
            if geom.isMirrorLake {
                let rippleYs = [geom.shoreNorm + 0.055, geom.shoreNorm + 0.125, geom.shoreNorm + 0.205]
                for (i, ry) in rippleYs.enumerated() where ry < 0.95 {
                    let halfSpan = (0.34 - Double(i) * 0.06) * geom.size.width
                    let cx = geom.size.width * 0.5
                    let y = geom.size.height * ry
                    var rp = Path()
                    rp.move(to: CGPoint(x: cx - halfSpan, y: y))
                    rp.addLine(to: CGPoint(x: cx + halfSpan, y: y))
                    let ripA = (isWarm ? 0.22 : 0.15) * (1.0 - Double(i) * 0.25)

                    var ripEcho = layer
                    ripEcho.translateBy(x: 0, y: 1.4)
                    ripEcho.stroke(
                        rp,
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: innerCol.opacity(ripA * 0.36), location: 0.5),
                                .init(color: .clear, location: 1.0)
                            ]),
                            startPoint: CGPoint(x: cx - halfSpan, y: y),
                            endPoint: CGPoint(x: cx + halfSpan, y: y)
                        ),
                        style: StrokeStyle(lineWidth: 0.60, lineCap: .round)
                    )

                    layer.stroke(
                        rp,
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: specRibCol.opacity(ripA), location: 0.5),
                                .init(color: .clear, location: 1.0)
                            ]),
                            startPoint: CGPoint(x: cx - halfSpan, y: y),
                            endPoint: CGPoint(x: cx + halfSpan, y: y)
                        ),
                        style: StrokeStyle(lineWidth: 0.64, lineCap: .round)
                    )
                }
            }
        }

        if style.showLightBlade {
            drawAlpenglowTerminator(
                ctx: &ctx,
                size: geom.size,
                fraction: fraction,
                effectivePeakTop: profile.peakTopRatio,
                isMirrorLake: geom.isMirrorLake,
                shoreNorm: geom.shoreNorm,
                snowBaseNorm: geom.snowBaseNorm,
                reflBottomNorm: geom.reflBottomNorm,
                intensity: 0.20
            )
        }
    }

    // MARK: Pass 5 — Whisper Chroma & Legibility Anchor (.normal)
    private func drawChromaAnchorPass(
        ctx: inout GraphicsContext,
        profile: PeakVectorProfile,
        geom: TraceGeometry,
        g: Double,
        rBoost: Double,
        isPink: Bool
    ) {
        // Ultra-sheer facet chroma whisper so quota fill reads even on pure #000 and #FFF
        if style.emptyStyle == .frostedSnow {
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                let frostScale = 0.50 + 0.30 * g
                let frostTint = isPink
                    ? Color(red: 0.96, green: 0.92, blue: 0.99)
                    : Color(red: 0.92, green: 0.96, blue: 1.00)
                for (idx, f) in profile.facets.enumerated() {
                    let p = facetPath(f.pts, in: geom.size)
                    let a = (idx == 0 ? 0.012 : (idx % 2 == 0 ? 0.022 : 0.008)) * frostScale
                    layer.fill(p, with: .color(frostTint.opacity(a)))
                }
            }
        }

        if fraction > 0.005 {
            let isHollow = (style.emptyStyle == .hollowWire)
            let anchorScale = (isHollow ? (0.10 + 0.06 * g) : (0.18 + 0.16 * g)) * rBoost
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                let facetCount = profile.facets.count
                for (idx, f) in profile.facets.enumerated() {
                    let p = facetPath(f.pts, in: geom.size)
                    let col: Color
                    if idx == 0 {
                        col = isPink
                            ? Color(red: 1.00, green: 0.80, blue: 0.88).opacity(0.04 * anchorScale)
                            : Color(red: 1.00, green: 0.84, blue: 0.48).opacity(0.04 * anchorScale)
                    } else if geom.isMirrorLake && idx == facetCount - 1 {
                        col = Color(red: 1.00, green: 0.86, blue: 0.52).opacity(0.10 * anchorScale)
                    } else if isPink {
                        col = Color(red: 1.00, green: 0.84, blue: 0.80).opacity((idx % 2 == 1 ? 0.11 : 0.04) * anchorScale)
                    } else {
                        col = Color(red: 1.00, green: 0.88, blue: 0.54).opacity((idx % 2 == 0 ? 0.11 : 0.035) * anchorScale)
                    }
                    layer.fill(p, with: .color(col))
                }
                layer.blendMode = .destinationIn
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: geom.warmStops),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }

        // Whisper structural hairline crest & faint inner-wall anchor
        drawQuotaSplit(ctx: &ctx, geom: geom) { layer, isWarm in
            let anchorCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.90, blue: 0.93) : Color(red: 1.00, green: 0.92, blue: 0.72))
                : Color(red: 0.90, green: 0.96, blue: 1.00)

            var innerAnchor = layer
            innerAnchor.clip(to: geom.mountainPath)
            innerAnchor.stroke(
                geom.skyInnerPath,
                with: skylineShading(anchorCol, profile: profile, size: geom.size, edgeAlpha: 0.03, crownAlpha: isWarm ? 0.08 : 0.06),
                style: StrokeStyle(lineWidth: 0.80, lineCap: .round, lineJoin: .round)
            )

            var frontAnchor = layer
            frontAnchor.translateBy(x: -0.24, y: -0.34)
            frontAnchor.stroke(
                geom.skylinePath,
                with: skylineShading(anchorCol, profile: profile, size: geom.size, edgeAlpha: isWarm ? 0.10 : 0.08, crownAlpha: isWarm ? 0.24 : 0.18),
                style: StrokeStyle(lineWidth: 0.80, lineCap: .round, lineJoin: .round)
            )
            for (rp, pts, _, _, _, _, _, _) in geom.ribEntries {
                frontAnchor.stroke(
                    rp,
                    with: ribShading(anchorCol, pts: pts, size: geom.size, peakAlpha: isWarm ? 0.18 : 0.14),
                    style: StrokeStyle(lineWidth: 0.62, lineCap: .round, lineJoin: .round)
                )
            }
            if let tree = geom.loneTreePath {
                frontAnchor.stroke(tree, with: .color(anchorCol.opacity(isWarm ? 0.18 : 0.14)), style: StrokeStyle(lineWidth: 0.56, lineJoin: .round))
            }
        }
    }

    // MARK: Shading & Inward Normal-Extrusion Geometry Helpers

    private func skylineShading(_ col: Color, profile: PeakVectorProfile, size: CGSize, edgeAlpha: Double, crownAlpha: Double) -> GraphicsContext.Shading {
        .linearGradient(
            Gradient(stops: [
                .init(color: col.opacity(edgeAlpha), location: 0.00),
                .init(color: col.opacity(crownAlpha), location: 0.28),
                .init(color: col.opacity(crownAlpha), location: 0.72),
                .init(color: col.opacity(edgeAlpha), location: 1.00)
            ]),
            startPoint: CGPoint(x: 0, y: size.height * profile.peakTopRatio),
            endPoint: CGPoint(x: size.width, y: size.height * profile.peakTopRatio)
        )
    }

    private func ribShading(_ col: Color, pts: [CGPoint], size: CGSize, peakAlpha: Double) -> GraphicsContext.Shading {
        guard let first = pts.first, let last = pts.last else { return .color(col.opacity(peakAlpha)) }
        let isHorizontal = abs(first.y - last.y) < size.height * 0.045 && abs(first.x - last.x) > size.width * 0.35
        if isHorizontal {
            return .linearGradient(
                Gradient(stops: [
                    .init(color: col.opacity(0.0), location: 0.00),
                    .init(color: col.opacity(peakAlpha * 0.82), location: 0.20),
                    .init(color: col.opacity(peakAlpha * 0.82), location: 0.80),
                    .init(color: col.opacity(0.0), location: 1.00)
                ]),
                startPoint: first,
                endPoint: last
            )
        }
        return .linearGradient(
            Gradient(stops: [
                .init(color: col.opacity(peakAlpha), location: 0.00),
                .init(color: col.opacity(peakAlpha * 0.58), location: 0.55),
                .init(color: col.opacity(0.0), location: 1.00)
            ]),
            startPoint: first,
            endPoint: last
        )
    }

    private func polylinePath(_ pts: [CGPoint]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: first)
        for pt in pts.dropFirst() {
            p.addLine(to: pt)
        }
        return p
    }

    /// Computes exact miter-clamped inward normal extrusion of an open left-to-right skyline polyline into the mountain body.
    private func offsetSkylinePoints(_ pts: [CGPoint], inwardDepth: CGFloat) -> [CGPoint] {
        let count = pts.count
        guard count >= 2 else { return pts }
        var segNormals: [CGPoint] = []
        segNormals.reserveCapacity(count - 1)
        for i in 0..<(count - 1) {
            let dx = pts[i + 1].x - pts[i].x
            let dy = pts[i + 1].y - pts[i].y
            let len = hypot(dx, dy)
            if len < 1e-5 {
                segNormals.append(CGPoint(x: 0, y: 1))
            } else {
                segNormals.append(CGPoint(x: -dy / len, y: dx / len))
            }
        }
        var out: [CGPoint] = []
        out.reserveCapacity(count)
        for i in 0..<count {
            let nx: CGFloat
            let ny: CGFloat
            let miterScale: CGFloat
            if i == 0 {
                nx = segNormals[0].x
                ny = segNormals[0].y
                miterScale = 1.0
            } else if i == count - 1 {
                nx = segNormals[count - 2].x
                ny = segNormals[count - 2].y
                miterScale = 1.0
            } else {
                let n0 = segNormals[i - 1]
                let n1 = segNormals[i]
                let ax = n0.x + n1.x
                let ay = n0.y + n1.y
                let al = hypot(ax, ay)
                if al < 1e-5 {
                    nx = n0.x
                    ny = n0.y
                    miterScale = 1.0
                } else {
                    nx = ax / al
                    ny = ay / al
                    let dot = nx * n0.x + ny * n0.y
                    miterScale = min(1.55, 1.0 / max(0.45, dot))
                }
            }
            out.append(CGPoint(x: pts[i].x + nx * inwardDepth * miterScale, y: pts[i].y + ny * inwardDepth * miterScale))
        }
        return out
    }

    /// Computes consistent downward-inward perpendicular glass-depth offset for internal sculpted ridge ribs.
    private func offsetRibPoints(_ pts: [CGPoint], depth: CGFloat) -> [CGPoint] {
        let count = pts.count
        guard count >= 2 else { return pts }
        var segNormals: [CGPoint] = []
        segNormals.reserveCapacity(count - 1)
        for i in 0..<(count - 1) {
            let dx = pts[i + 1].x - pts[i].x
            let dy = pts[i + 1].y - pts[i].y
            let len = hypot(dx, dy)
            if len < 1e-5 {
                segNormals.append(CGPoint(x: 0, y: 1))
            } else {
                var nx = -dy / len
                var ny = dx / len
                if ny < -0.08 || (abs(ny) <= 0.08 && nx < 0) {
                    nx = -nx
                    ny = -ny
                }
                segNormals.append(CGPoint(x: nx, y: ny))
            }
        }
        var out: [CGPoint] = []
        out.reserveCapacity(count)
        for i in 0..<count {
            let nx: CGFloat
            let ny: CGFloat
            let miterScale: CGFloat
            if i == 0 {
                nx = segNormals[0].x
                ny = segNormals[0].y
                miterScale = 1.0
            } else if i == count - 1 {
                nx = segNormals[count - 2].x
                ny = segNormals[count - 2].y
                miterScale = 1.0
            } else {
                let n0 = segNormals[i - 1]
                let n1 = segNormals[i]
                let ax = n0.x + n1.x
                let ay = n0.y + n1.y
                let al = hypot(ax, ay)
                if al < 1e-5 {
                    nx = n0.x
                    ny = n0.y
                    miterScale = 1.0
                } else {
                    nx = ax / al
                    ny = ay / al
                    let dot = nx * n0.x + ny * n0.y
                    miterScale = min(1.45, 1.0 / max(0.45, dot))
                }
            }
            out.append(CGPoint(x: pts[i].x + nx * depth * miterScale, y: pts[i].y + ny * depth * miterScale))
        }
        return out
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

// MARK: - Layer 2D: Tibetan Thangka — Zaojing Caisson Mandala × V1 Gold-Filigree Schools
//   1. .karmaGadri ("藻井金唐 · 盛彩"): Polychrome Dunhuang/Tibetan Zaojing caisson ceiling (recessed cinnabar-
//      lapis key-fret coffer + corner lotus canopies with swaying 24K pearl tassels + 3-tier Bezier ogee lotus
//      mandala behind the summit) paired with V1 mineral-jewel gold-filigree mountains and curling Tibetan waves.
//   2. .royalLapis ("坛城青金 · 暮色"): Sacred temple sapphire-lapis Zaojing dome, luminous lapis & 24K gold
//      mandala + recessed key-fret coffer, deep azurite-gold V1 mountain, and scrolling lapis-gold waves.
//   3. .brocadeWave ("描金黑唐 · 藻井描金"): Always-on pitch-obsidian temple lacquer ("黑地描金") where the Zaojing
//      coffer, lotus canopies, bead tassels, 3-tier mandala, mountain contours, and base wave scrolls gleam purely
//      in razor-sharp 24K mud-gold engraving (with burnished gold leaf illuminating the sunlit peak by quota).
//   Modes 1 & 2 dissolve smoothly below 22% quota into contemplative Nag-thang (极夜黑唐 · 藻井描金).

func thangkaOuterBorderColors(for sub: ThangkaSubStyle) -> [Color] {
    switch sub {
    case .karmaGadri:
        return [
            Color(red: 0.96, green: 0.81, blue: 0.40).opacity(0.92),
            Color(red: 0.78, green: 0.59, blue: 0.24).opacity(0.78),
            Color(red: 0.96, green: 0.80, blue: 0.39).opacity(0.90)
        ]
    case .royalLapis:
        return [
            Color(red: 0.97, green: 0.84, blue: 0.46).opacity(0.90),
            Color(red: 0.64, green: 0.52, blue: 0.28).opacity(0.76),
            Color(red: 0.97, green: 0.84, blue: 0.45).opacity(0.88)
        ]
    case .brocadeWave:
        return [
            Color(red: 0.95, green: 0.79, blue: 0.36).opacity(0.94),
            Color(red: 0.66, green: 0.50, blue: 0.18).opacity(0.80),
            Color(red: 0.95, green: 0.79, blue: 0.36).opacity(0.92)
        ]
    }
}

func thangkaOuterBorderWidth(for sub: ThangkaSubStyle, isHUD: Bool) -> CGFloat {
    switch sub {
    case .karmaGadri:  return isHUD ? 1.50 : 1.72
    case .royalLapis:  return isHUD ? 1.55 : 1.72
    case .brocadeWave: return isHUD ? 1.65 : 1.82
    }
}

func thangkaInnerBorderColors(for sub: ThangkaSubStyle) -> [Color] {
    switch sub {
    case .karmaGadri:
        return [
            Color(red: 0.78, green: 0.21, blue: 0.19).opacity(0.68),
            Color(red: 0.95, green: 0.80, blue: 0.40).opacity(0.42),
            Color(red: 0.78, green: 0.21, blue: 0.19).opacity(0.65)
        ]
    case .royalLapis:
        return [
            Color(red: 0.95, green: 0.81, blue: 0.42).opacity(0.56),
            Color(red: 0.22, green: 0.40, blue: 0.74).opacity(0.54),
            Color(red: 0.95, green: 0.81, blue: 0.42).opacity(0.52)
        ]
    case .brocadeWave:
        return [
            Color(red: 0.92, green: 0.76, blue: 0.34).opacity(0.54),
            Color(red: 0.62, green: 0.46, blue: 0.16).opacity(0.32),
            Color(red: 0.92, green: 0.76, blue: 0.34).opacity(0.52)
        ]
    }
}

func thangkaInnerBorderWidth(for sub: ThangkaSubStyle) -> CGFloat {
    switch sub {
    case .karmaGadri:  return 0.72
    case .royalLapis:  return 0.72
    case .brocadeWave: return 0.74
    }
}

/// Delicate arc-hugging 24K mud-gold Tibetan Zaojing corner fret ornaments ("藻井四角回纹")
/// for obsidian Nag-thang cards, low-quota nocturnal Thangka cards, and Thangka HUD panels.
struct ThangkaCornerFretOverlay: View {
    let cornerRadius: CGFloat
    let isCircle: Bool
    let daylight: Double

    var body: some View {
        Canvas { ctx, size in
            let strength = 0.70 + 0.28 * min(1.0, max(0.0, daylight))
            let gold = Color(red: 0.96, green: 0.81, blue: 0.38).opacity(0.86 * strength)
            let warmGold = Color(red: 0.82, green: 0.63, blue: 0.24).opacity(0.66 * strength)

            if isCircle {
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                let r = min(size.width, size.height) * 0.5 - 7.8
                let cardinals: [Double] = [0.0, .pi * 0.5, .pi, .pi * 1.5]
                for ang in cardinals {
                    let pt = CGPoint(x: cx + r * CGFloat(cos(ang)), y: cy + r * CGFloat(sin(ang)))
                    let tx = CGFloat(-sin(ang))
                    let ty = CGFloat(cos(ang))
                    let rx = CGFloat(cos(ang))
                    let ry = CGFloat(sin(ang))

                    var diamond = Path()
                    diamond.move(to: CGPoint(x: pt.x + rx * 2.4, y: pt.y + ry * 2.4))
                    diamond.addLine(to: CGPoint(x: pt.x + tx * 2.4, y: pt.y + ty * 2.4))
                    diamond.addLine(to: CGPoint(x: pt.x - rx * 2.4, y: pt.y - ry * 2.4))
                    diamond.addLine(to: CGPoint(x: pt.x - tx * 2.4, y: pt.y - ty * 2.4))
                    diamond.closeSubpath()
                    ctx.fill(diamond, with: .color(warmGold.opacity(0.35)))
                    ctx.stroke(diamond, with: .color(gold), lineWidth: 0.72)

                    for sgn in [-1.0, 1.0] {
                        let bPt = CGPoint(
                            x: pt.x + tx * CGFloat(sgn * 5.2),
                            y: pt.y + ty * CGFloat(sgn * 5.2)
                        )
                        let bead = CGRect(x: bPt.x - 1.1, y: bPt.y - 1.1, width: 2.2, height: 2.2)
                        ctx.fill(Path(ellipseIn: bead), with: .color(gold))
                    }
                }
                return
            }

            let r = min(cornerRadius, min(size.width, size.height) * 0.42)
            let rOuter = max(6.0, r - 6.6)
            let rInner = max(3.5, rOuter - 3.6)
            let halfSpan: Double = 0.30
            let stepSpan: Double = 0.14

            let corners: [(CGPoint, Double)] = [
                (CGPoint(x: r, y: r), -.pi * 0.75),                        // top-left
                (CGPoint(x: size.width - r, y: r), -.pi * 0.25),           // top-right
                (CGPoint(x: size.width - r, y: size.height - r), .pi * 0.25),  // bottom-right
                (CGPoint(x: r, y: size.height - r), .pi * 0.75)            // bottom-left
            ]

            for (center, midAng) in corners {
                func polar(_ radius: CGFloat, _ ang: Double) -> CGPoint {
                    CGPoint(
                        x: center.x + radius * CGFloat(cos(ang)),
                        y: center.y + radius * CGFloat(sin(ang))
                    )
                }

                // Stepped 24K mud-gold Tibetan Zaojing key-fret hugging the exact corner arc curvature
                var fret = Path()
                fret.move(to: polar(rOuter, midAng - halfSpan))
                fret.addLine(to: polar(rOuter, midAng - stepSpan))
                fret.addLine(to: polar(rInner, midAng - stepSpan))
                fret.addLine(to: polar(rInner, midAng + stepSpan))
                fret.addLine(to: polar(rOuter, midAng + stepSpan))
                fret.addLine(to: polar(rOuter, midAng + halfSpan))
                ctx.stroke(
                    fret,
                    with: .color(gold),
                    style: StrokeStyle(lineWidth: 0.90, lineCap: .round, lineJoin: .round)
                )

                // Inner antique-gold companion hook & flanking corner pearls
                let rMid = (rOuter + rInner) * 0.5
                var goldHook = Path()
                goldHook.move(to: polar(rMid, midAng - stepSpan * 0.70))
                goldHook.addLine(to: polar(rOuter - 0.8, midAng))
                goldHook.addLine(to: polar(rMid, midAng + stepSpan * 0.70))
                ctx.stroke(
                    goldHook,
                    with: .color(warmGold),
                    style: StrokeStyle(lineWidth: 0.65, lineCap: .round, lineJoin: .round)
                )

                for ang in [midAng - halfSpan - 0.07, midAng + halfSpan + 0.07] {
                    let bp = polar(rOuter, ang)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: bp.x - 1.0, y: bp.y - 1.0, width: 2.0, height: 2.0)),
                        with: .color(gold)
                    )
                }
            }
        }
    }
}

struct ThangkaMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let pearlGold = Color(red: 1.00, green: 0.94, blue: 0.72)
    private let silkGold = Color(red: 0.94, green: 0.81, blue: 0.44)
    private let antiqueGold = Color(red: 0.96, green: 0.80, blue: 0.36)
    private let warmOchreGold = Color(red: 0.80, green: 0.60, blue: 0.24)
    private let tibetanCinnabar = Color(red: 0.76, green: 0.20, blue: 0.17)
    private let mineralMalachite = Color(red: 0.18, green: 0.48, blue: 0.40)
    private let royalLapis = Color(red: 0.11, green: 0.23, blue: 0.46)
    private let obsidianLacquer = Color(red: 0.018, green: 0.016, blue: 0.013)

    var body: some View {
        let assets = MountainAssetRegistry.shared.assets(for: style.peak)
        let artwork = MountainAssetRegistry.shared.thangkaArtwork(for: style.peak, subStyle: style.thangkaStyle)
        let isPink = style.peak.isPinkAlpenglow
        let sub = style.thangkaStyle
        let isNagStyle = (sub == .brocadeWave)

        // Align 1:1 with PhotorealisticMountainLayer framing so every real peak sits in majestic balance
        let yPushRatio: Double = (style.frameShape == .tallCard) ? 0.14 : (assets.peakTopNormalized < 0.275 ? 0.08 : 0.0)
        let effectivePeakTop = min(0.65, assets.peakTopNormalized + yPushRatio)
        let mirrorMetrics = style.peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = min(0.95, (mirrorMetrics?.shoreNorm ?? 0.654) + yPushRatio)
        let rawSnowBase = mirrorMetrics?.snowBaseNorm ?? style.peak.foregroundSnowBaseNorm
        let snowBaseNorm: Double? = rawSnowBase.map { min(isMirrorLake ? shoreNorm : 0.96, $0 + yPushRatio) }
        let reflBottomNorm: Double? = mirrorMetrics?.reflBottomNorm.map { min(0.99, $0 + yPushRatio) }

        let warmStops = alpenglowMaskStops(
            fraction: fraction,
            effectivePeakTop: effectivePeakTop,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            snowBaseNorm: snowBaseNorm,
            reflBottomNorm: reflBottomNorm,
            inverted: false
        )

        // Measured real summit X positions from the 11 high-res alpine assets
        let haloXRatio: CGFloat = {
            switch style.peak {
            case .meili:       return 0.505
            case .gongga:      return 0.500
            case .everest:     return 0.519
            case .fuji:        return 0.533
            case .matterhorn:  return 0.474
            case .genyen:      return 0.480
            case .yangmaiyong: return 0.530
            case .kingspeak:   return 0.500
            case .chomolonzo:  return 0.500
            case .cuoxuerenma: return 0.520
            case .zhudongco:   return 0.761
            }
        }()

        let daylightMix = min(1.0, max(0.0, fraction))
        // Smooth nocturnal Nag-thang ("极夜黑唐 · 藻井描金") transition below 22% quota (or always-on in .brocadeWave)
        let nightMix = min(1.0, max(0.0, (0.22 - daylightMix) / 0.22))
        let nagMix = isNagStyle ? 1.0 : nightMix
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.08) / 0.72))
        let lunarLightMix = min(1.0, max(0.0, (0.58 - daylightMix) / 0.48))
        let lightBreath = 0.92 + 0.08 * sin(phase * 0.65)
        let activeSnowBase: Double = isMirrorLake ? shoreNorm : (snowBaseNorm ?? 0.94)
        let termCutNorm = min(activeSnowBase, max(effectivePeakTop, effectivePeakTop + max(0.08, activeSnowBase - effectivePeakTop) * daylightMix))
        let reflBottom = reflBottomNorm ?? min(0.96, shoreNorm + (shoreNorm - effectivePeakTop))
        let reflCutNorm = min(reflBottom, max(shoreNorm, reflBottom - max(0.08, reflBottom - shoreNorm) * daylightMix))
        let terminatorStrength: Double = (daylightMix > 0.06 && daylightMix < 0.94)
            ? min(1.0, (daylightMix - 0.06) / 0.14) * min(1.0, (0.94 - daylightMix) / 0.14)
            : 0.0

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let yOffset = h * yPushRatio
            let minDim = min(w, h)
            let fillSpan = max(w, h)
            let haloX = min(w * 0.80, max(w * 0.20, w * 0.5 + (haloXRatio - 0.5) * fillSpan))
            let haloCenter = CGPoint(x: haloX, y: h * CGFloat(effectivePeakTop + 0.105))
            let haloUnitX: CGFloat = haloX / max(CGFloat(1), w)
            let peakTopCG: CGFloat = CGFloat(effectivePeakTop)

            ZStack {
                // 1. Back Layer: Recessed Dunhuang/Tibetan Zaojing Caisson Ceiling Coffer + 3-Tier Bezier Ogee Lotus Mandala
                Canvas { ctx, size in
                    drawZaojingCaissonArchitecture(
                        ctx: &ctx,
                        size: size,
                        isCircle: style.frameShape == .circle,
                        sub: sub,
                        daylightMix: daylightMix,
                        nagMix: nagMix,
                        phase: phase
                    )
                    drawThangkaZaojingMandala(
                        ctx: &ctx,
                        size: size,
                        center: haloCenter,
                        minDim: minDim,
                        sub: sub,
                        isPink: isPink,
                        daylightMix: daylightMix,
                        nagMix: nagMix,
                        phase: phase
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Unlit / Shadowed V1 Mineral-Jewel or Pitch-Obsidian 24K Gold-Engraved Mountain Base
                if isNagStyle {
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    }
                } else {
                    switch style.emptyStyle {
                    case .frostedSnow:
                        if let twImg = artwork.twilight {
                            Image(nsImage: twImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                                .opacity(1.0 - 0.82 * nightMix)
                        }
                        if let nightImg = artwork.night, nightMix > 0.01 {
                            Image(nsImage: nightImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                                .opacity(nightMix * 0.92)
                        }

                    case .obsidianVoid:
                        if let voidImg = assets.voidSilhouette {
                            Image(nsImage: voidImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                        }
                        if let nightImg = artwork.night {
                            Image(nsImage: nightImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                                .opacity(0.68)
                        }

                    case .hollowWire:
                        // V1 Lapis/Malachite shadowed slopes dissolving cleanly into pitch-black 24K gold engraving below 22%
                        if let twImg = artwork.twilight, nightMix < 0.98 {
                            Image(nsImage: twImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                                .opacity(1.0 - nightMix * 0.96)
                        }
                        if let nightImg = artwork.night, nightMix > 0.01 {
                            Image(nsImage: nightImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                                .opacity(nightMix)
                        }
                    }
                }

                // 3. Lit Daylight V1 Mineral-Jewel / Burnished 24K Gold-Leaf Peak (smooth alpenglow & mirror-lake mask!)
                if let litImg = artwork.lit, fraction > 0.005 {
                    Image(nsImage: litImg)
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

                // 3.5. Dynamic Real-Time Optical Lighting Layer (masked to mountain alpha BEFORE blendMode!)
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink
                        ? Color(red: 1.00, green: 0.70, blue: 0.68)
                        : Color(red: 1.00, green: 0.85, blue: 0.42)
                    let sunEdge = isPink
                        ? Color(red: 0.98, green: 0.54, blue: 0.52)
                        : Color(red: 0.98, green: 0.66, blue: 0.22)
                    let styleGain: Double = isNagStyle ? 0.86 : (sub == .royalLapis ? 1.10 : 1.0)

                    ZStack {
                        // (A) Living Temple Sunlight Alpenglow Wash across the sunlit snow face
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.32 * sunLightMix * lightBreath * styleGain), location: 0.00),
                                    .init(color: sunEdge.opacity(0.16 * sunLightMix * lightBreath * styleGain), location: 0.46),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.04),
                                startRadius: 2,
                                endRadius: minDim * 0.56
                            )
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: warmStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }

                        // (B) Moving Alpenglow Terminator Scatter Band tracking exact quota sunlight boundary
                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: thangkaTerminatorStops(
                                    center: termCutNorm,
                                    isPink: isPink,
                                    strength: (isNagStyle ? 0.20 : 0.26) * terminatorStrength * lightBreath
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: thangkaTerminatorStops(
                                        center: reflCutNorm,
                                        isPink: isPink,
                                        strength: (isNagStyle ? 0.13 : 0.17) * terminatorStrength * lightBreath
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        // (C) Cool Silvery Lunar Grazing Light at Twilight & Deep Night
                        if lunarLightMix > 0.01 && !isNagStyle {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.45)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: Color(red: 0.72, green: 0.84, blue: 1.00).opacity(0.22 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: Color(red: 0.42, green: 0.60, blue: 0.90).opacity(0.10 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.78, y: peakTopCG + 0.05),
                                startRadius: 4,
                                endRadius: minDim * 0.56
                            )
                        }
                    }
                    .frame(width: w, height: h)
                    .mask(
                        Image(nsImage: mtnMask)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)

                    // (D) Additive Upper-Crest Burnished 24K Gold Summit Halo Wrap
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: pearlGold.opacity((isNagStyle ? 0.24 : 0.19) * sunLightMix * lightBreath), location: 0.00),
                                .init(color: sunCore.opacity((isNagStyle ? 0.11 : 0.09) * sunLightMix * lightBreath), location: 0.48),
                                .init(color: .clear, location: 1.00)
                            ]),
                            center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.01),
                            startRadius: 1,
                            endRadius: minDim * 0.30
                        )
                        .frame(width: w, height: h)
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: warmStops),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: w, height: h)
                        )
                        .mask(
                            Image(nsImage: mtnMask)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                        )
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                    }

                    // (E) V1 Living 24K Mud-Gold Ridge Candlelight Shimmer (elevates gold filigree & Nag-thang engraving!)
                    if let ridgeImg = assets.ridgeOutline {
                        let ridgeStrength = (0.16 + 0.22 * nagMix + 0.14 * sunLightMix) * lightBreath
                        LinearGradient(
                            gradient: Gradient(stops: [
                                .init(color: pearlGold.opacity(ridgeStrength), location: 0.00),
                                .init(color: antiqueGold.opacity(ridgeStrength * 0.85), location: 0.55),
                                .init(color: warmOchreGold.opacity(ridgeStrength * 0.45), location: 1.00)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: w, height: h)
                        .mask(
                            Image(nsImage: ridgeImg)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                        )
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                    }
                }

                // 4. Foreground Layer: Curling Tibetan Sea Waves ("藏式卷浪 · 描金黑浪") + Optional Terminator
                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)

                    if !isMirrorLake && style.peak != .genyen {
                        // Grounded lower-valley depth framing bottom telemetry cleanly
                        let valleyTint = isNagStyle
                            ? obsidianLacquer
                            : (sub == .royalLapis ? Color(red: 0.03, green: 0.09, blue: 0.18) : Color(red: 0.03, green: 0.11, blue: 0.15))
                        ctx.fill(
                            Path(rect),
                            with: .linearGradient(
                                Gradient(stops: [
                                    .init(color: .clear, location: 0.78),
                                    .init(color: valleyTint.opacity(0.38), location: 0.91),
                                    .init(color: (isNagStyle ? obsidianLacquer : Color(red: 0.02, green: 0.06, blue: 0.12)).opacity(0.66), location: 1.00)
                                ]),
                                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                            )
                        )

                        drawThangkaBaseWaves(
                            ctx: &ctx,
                            size: size,
                            sub: sub,
                            daylightMix: daylightMix,
                            nagMix: nagMix,
                            phase: phase
                        )
                    }

                    if style.showLightBlade && fraction > 0.015 && fraction < 0.985 {
                        drawAlpenglowTerminator(
                            ctx: &ctx,
                            size: size,
                            fraction: fraction,
                            effectivePeakTop: effectivePeakTop,
                            isMirrorLake: isMirrorLake,
                            shoreNorm: shoreNorm,
                            snowBaseNorm: snowBaseNorm,
                            reflBottomNorm: reflBottomNorm,
                            intensity: 0.22
                        )
                    }
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }

    private func thangkaTerminatorStops(center: Double, isPink: Bool, strength: Double) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.068
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.38)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.38)
        let bandColor = isPink
            ? Color(red: 1.00, green: 0.62, blue: 0.64)
            : Color(red: 1.00, green: 0.76, blue: 0.30)
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: bandColor.opacity(strength * 0.55), location: midLo),
            .init(color: pearlGold.opacity(strength), location: c),
            .init(color: bandColor.opacity(strength * 0.45), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    // MARK: - Zaojing Caisson Ceiling Architecture ("敦煌/藏式藻井回纹方格 · 四角莲华华盖 · 璎珞流苏")
    // Carefully keeps the top-center HeroTypographyOverlay zone (x in [0.22, 0.78], y < 0.30) open & tranquil!

    private func drawZaojingCaissonArchitecture(
        ctx: inout GraphicsContext,
        size: CGSize,
        isCircle: Bool,
        sub: ThangkaSubStyle,
        daylightMix: Double,
        nagMix: Double,
        phase: Double
    ) {
        let w = size.width
        let h = size.height
        let minDim = min(w, h)
        let colorMix = 1.0 - nagMix
        let goldBreath = 0.88 + 0.12 * sin(phase * 0.55)
        let sway = CGFloat(sin(phase * 0.65)) * 1.4

        let goldBright = antiqueGold.opacity((0.76 + 0.16 * nagMix) * goldBreath)
        let goldFine = silkGold.opacity((0.52 + 0.24 * nagMix) * goldBreath)
        let cofferFill: Color = {
            if sub == .royalLapis {
                return Color(red: 0.10, green: 0.20, blue: 0.42).opacity(0.42 * colorMix)
            }
            return tibetanCinnabar.opacity(0.46 * colorMix)
        }()
        let cofferLapisAccent = royalLapis.opacity(0.36 * colorMix)

        if isCircle {
            // Circular Zaojing ceiling ring + subtle upper pearl swags flanking top-center typography
            let center = CGPoint(x: w * 0.5, y: h * 0.5)
            let rOuter = minDim * 0.458
            let rInner = minDim * 0.418

            if colorMix > 0.04 {
                var band = Path()
                band.addArc(center: center, radius: (rOuter + rInner) * 0.5, startAngle: .degrees(196), endAngle: .degrees(344), clockwise: false)
                ctx.stroke(band, with: .color(cofferFill), style: StrokeStyle(lineWidth: rOuter - rInner, lineCap: .butt))
            }

            // Concentric 24K gold ceiling rails framing upper vault
            for r in [rOuter, rInner] {
                var rail = Path()
                rail.addArc(center: center, radius: r, startAngle: .degrees(172), endAngle: .degrees(368), clockwise: false)
                ctx.stroke(rail, with: .color(goldFine), lineWidth: 0.72)
            }

            // Rhythmic radial key-fret spokes & pearl beads along flanking arcs (skipping direct top-center behind text)
            let steps = 28
            for i in 0..<steps {
                let deg = 175.0 + Double(i) * (190.0 / Double(steps - 1))
                if deg > 246.0 && deg < 294.0 { continue } // preserve open dark zenith behind "5h 92%"
                let rad = deg * .pi / 180.0
                let p0 = CGPoint(x: center.x + rInner * CGFloat(cos(rad)), y: center.y + rInner * CGFloat(sin(rad)))
                let p1 = CGPoint(x: center.x + rOuter * CGFloat(cos(rad)), y: center.y + rOuter * CGFloat(sin(rad)))
                var spoke = Path()
                spoke.move(to: p0)
                spoke.addLine(to: p1)
                ctx.stroke(spoke, with: .color(goldBright.opacity(0.70)), lineWidth: 0.62)
                if i % 2 == 0 {
                    let rm = (rInner + rOuter) * 0.5
                    let bp = CGPoint(x: center.x + rm * CGFloat(cos(rad)), y: center.y + rm * CGFloat(sin(rad)))
                    ctx.fill(Path(ellipseIn: CGRect(x: bp.x - 1.0, y: bp.y - 1.0, width: 2.0, height: 2.0)), with: .color(pearlGold.opacity(0.78)))
                }
            }

            // Flanking 24K gold pearl tassels at upper-left & upper-right vault shoulders
            for side in [-1.0, 1.0] {
                let anchorAng = (side < 0 ? 212.0 : 328.0) * .pi / 180.0
                let anchor = CGPoint(
                    x: center.x + rInner * CGFloat(cos(anchorAng)),
                    y: center.y + rInner * CGFloat(sin(anchorAng))
                )
                drawZaojingPearlTassel(ctx: &ctx, anchor: anchor, length: minDim * 0.105, sway: sway * CGFloat(side), gold: goldBright, accent: tibetanCinnabar.opacity(0.80 * colorMix))
            }
            return
        }

        // Rectangular / Squircle / TallCard Recessed Zaojing Coffer Rails (Left & Right Vertical Pilasters)
        let insetX: CGFloat = minDim * 0.036
        let railW: CGFloat = minDim * 0.068
        let yTop: CGFloat = h * 0.215
        let yBot: CGFloat = h * 0.585

        for side in [-1.0, 1.0] {
            let xOuter = side < 0 ? insetX : (w - insetX)
            let xInner = side < 0 ? (insetX + railW) : (w - insetX - railW)
            let xLeft = min(xOuter, xInner)

            // Recessed architectural pilaster bay fill (cinnabar lacquer in Gold Zaojing, royal lapis in Mandala, pure black in Nag-thang)
            if colorMix > 0.03 {
                let bayRect = CGRect(x: xLeft, y: yTop, width: railW, height: yBot - yTop)
                ctx.fill(
                    Path(bayRect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: cofferFill, location: 0.00),
                            .init(color: cofferLapisAccent, location: 0.55),
                            .init(color: .clear, location: 1.00)
                        ]),
                        startPoint: CGPoint(x: xLeft, y: yTop),
                        endPoint: CGPoint(x: xLeft, y: yBot)
                    )
                )
            }

            // Vertical outer & inner gold architectural framing rails
            var railLines = Path()
            railLines.move(to: CGPoint(x: xOuter, y: yTop))
            railLines.addLine(to: CGPoint(x: xOuter, y: yBot))
            railLines.move(to: CGPoint(x: xInner, y: yTop))
            railLines.addLine(to: CGPoint(x: xInner, y: yBot))
            ctx.stroke(
                railLines,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: goldBright.opacity(0.88), location: 0.00),
                        .init(color: goldFine.opacity(0.70), location: 0.62),
                        .init(color: .clear, location: 1.00)
                    ]),
                    startPoint: CGPoint(x: xOuter, y: yTop),
                    endPoint: CGPoint(x: xOuter, y: yBot)
                ),
                style: StrokeStyle(lineWidth: 0.80, lineCap: .round)
            )

            // Stepped Tibetan Key-Fret ("回字纹") geometry inside each vertical coffer pilaster
            let stepCount = 4
            let cellH = (yBot - yTop) / CGFloat(stepCount)
            let inwardDir: CGFloat = (side < 0) ? 1.0 : -1.0
            let fretPad = railW * 0.18
            let xA = xOuter + inwardDir * fretPad
            let xB = xInner - inwardDir * fretPad
            let xM = (xA + xB) * 0.5

            for k in 0..<stepCount {
                let cy0 = yTop + CGFloat(k) * cellH + cellH * 0.10
                let cy1 = yTop + CGFloat(k + 1) * cellH - cellH * 0.10
                let cyM = (cy0 + cy1) * 0.5
                let fade = max(0.18, 1.0 - Double(k) * 0.24)

                var fret = Path()
                fret.move(to: CGPoint(x: xA, y: cy0))
                fret.addLine(to: CGPoint(x: xB, y: cy0))
                fret.addLine(to: CGPoint(x: xB, y: cy1))
                fret.addLine(to: CGPoint(x: xA, y: cy1))
                fret.addLine(to: CGPoint(x: xA, y: cy0 + (cy1 - cy0) * 0.34))
                fret.addLine(to: CGPoint(x: xM, y: cy0 + (cy1 - cy0) * 0.34))
                fret.addLine(to: CGPoint(x: xM, y: cyM + (cy1 - cy0) * 0.16))
                ctx.stroke(
                    fret,
                    with: .color(goldBright.opacity(0.78 * fade)),
                    style: StrokeStyle(lineWidth: 0.72, lineCap: .square, lineJoin: .miter)
                )
            }

            // Symmetrical Quartered Lotus Corner Canopies ("四角莲华华盖") tucked strictly into top-left & top-right corners
            // (radius <= 0.135 * minDim guarantees total separation from top-center HeroTypographyOverlay!)
            let cornerOrigin = CGPoint(x: side < 0 ? insetX : (w - insetX), y: insetX)
            let canopyR = minDim * 0.138
            let startDeg: Double = side < 0 ? 4.0 : 94.0
            let endDeg: Double = side < 0 ? 86.0 : 176.0
            let petalCount = 5
            let stepDeg = (endDeg - startDeg) / Double(petalCount)

            // Inner malachite/lapis canopy disc
            if colorMix > 0.03 {
                var disc = Path()
                disc.move(to: cornerOrigin)
                disc.addArc(center: cornerOrigin, radius: canopyR * 0.56, startAngle: .degrees(startDeg - 4), endAngle: .degrees(endDeg + 4), clockwise: false)
                disc.closeSubpath()
                let coreFill = (sub == .royalLapis)
                    ? royalLapis.opacity(0.75 * colorMix)
                    : mineralMalachite.opacity(0.78 * colorMix)
                ctx.fill(disc, with: .color(coreFill))
            }

            // Sculpted canopy lotus petals radiating from the corner
            for p in 0..<petalCount {
                let a0 = (startDeg + Double(p) * stepDeg) * .pi / 180.0
                let a1 = (startDeg + Double(p + 1) * stepDeg) * .pi / 180.0
                let aMid = (a0 + a1) * 0.5
                let petal = makeOgeeLotusPetal(
                    center: cornerOrigin,
                    rInner: canopyR * 0.44,
                    rOuter: canopyR,
                    angleStart: a0,
                    angleEnd: a1,
                    angleMid: aMid
                )
                if colorMix > 0.03 {
                    let pColor: Color = {
                        if sub == .royalLapis {
                            return (p % 2 == 0) ? tibetanCinnabar.opacity(0.76 * colorMix) : royalLapis.opacity(0.84 * colorMix)
                        }
                        return (p % 2 == 0) ? tibetanCinnabar.opacity(0.82 * colorMix) : mineralMalachite.opacity(0.78 * colorMix)
                    }()
                    ctx.fill(petal, with: .color(pColor))
                }
                ctx.stroke(petal, with: .color(goldBright.opacity(0.88)), style: StrokeStyle(lineWidth: 0.72, lineJoin: .round))
            }

            // Outer 24K gold scalloped pearl rim hugging the corner canopy
            var rimArc = Path()
            rimArc.addArc(center: cornerOrigin, radius: canopyR * 1.07, startAngle: .degrees(startDeg - 2), endAngle: .degrees(endDeg + 2), clockwise: false)
            ctx.stroke(rimArc, with: .color(goldFine.opacity(0.85)), lineWidth: 0.68)

            // Two delicate swaying 24K gold bead tassels ("璎珞珠帘") suspended beneath each corner canopy
            let tasselAngles: [(Double, CGFloat)] = (side < 0)
                ? [(66.0, minDim * 0.115), (36.0, minDim * 0.082)]
                : [(114.0, minDim * 0.115), (144.0, minDim * 0.082)]
            for (deg, len) in tasselAngles {
                let rad = deg * .pi / 180.0
                let anchor = CGPoint(
                    x: cornerOrigin.x + canopyR * 1.07 * CGFloat(cos(rad)),
                    y: cornerOrigin.y + canopyR * 1.07 * CGFloat(sin(rad))
                )
                drawZaojingPearlTassel(
                    ctx: &ctx,
                    anchor: anchor,
                    length: len,
                    sway: sway * CGFloat(side),
                    gold: goldBright,
                    accent: tibetanCinnabar.opacity(0.84 * colorMix)
                )
            }
        }
    }

    private func drawZaojingPearlTassel(
        ctx: inout GraphicsContext,
        anchor: CGPoint,
        length: CGFloat,
        sway: CGFloat,
        gold: Color,
        accent: Color
    ) {
        let endPt = CGPoint(x: anchor.x + sway, y: anchor.y + length)
        let ctrlPt = CGPoint(x: anchor.x + sway * 0.35, y: anchor.y + length * 0.55)
        var cord = Path()
        cord.move(to: anchor)
        cord.addQuadCurve(to: endPt, control: ctrlPt)
        ctx.stroke(cord, with: .color(gold.opacity(0.78)), style: StrokeStyle(lineWidth: 0.58, lineCap: .round))

        // Tiny gold beads along the tassel cord
        let beadFracs: [CGFloat] = [0.22, 0.46, 0.70, 0.96]
        for (idx, t) in beadFracs.enumerated() {
            let mt = 1.0 - t
            let bx = mt * mt * anchor.x + 2.0 * mt * t * ctrlPt.x + t * t * endPt.x
            let by = mt * mt * anchor.y + 2.0 * mt * t * ctrlPt.y + t * t * endPt.y
            let r: CGFloat = (idx == beadFracs.count - 1) ? 1.55 : 0.95
            ctx.fill(Path(ellipseIn: CGRect(x: bx - r, y: by - r, width: r * 2, height: r * 2)), with: .color(gold))
        }
        // Subtle cinnabar jewel bell droplet at the tassel tip (when polychrome)
        let bellRect = CGRect(x: endPt.x - 1.3, y: endPt.y + 1.2, width: 2.6, height: 3.4)
        ctx.fill(Path(ellipseIn: bellRect), with: .color(accent))
        ctx.stroke(Path(ellipseIn: bellRect), with: .color(gold.opacity(0.85)), lineWidth: 0.45)
    }

    // MARK: - 3-Tier Bezier Ogee Lotus-Petal Zaojing Mandala ("三层仰莲藻井坛城")

    private func makeOgeeLotusPetal(
        center: CGPoint,
        rInner: CGFloat,
        rOuter: CGFloat,
        angleStart: Double,
        angleEnd: Double,
        angleMid: Double
    ) -> Path {
        let halfSpan = (angleEnd - angleStart) * 0.5
        let shoulderR = rInner + (rOuter - rInner) * 0.62
        let shoulderSpread = halfSpan * 0.94
        let tipPinch = halfSpan * 0.18

        func pt(_ r: CGFloat, _ a: Double) -> CGPoint {
            CGPoint(x: center.x + r * CGFloat(cos(a)), y: center.y + r * CGFloat(sin(a)))
        }

        var path = Path()
        path.move(to: pt(rInner, angleStart))
        path.addCurve(
            to: pt(rOuter, angleMid),
            control1: pt(shoulderR, angleMid - shoulderSpread),
            control2: pt(rOuter * 0.92, angleMid - tipPinch)
        )
        path.addCurve(
            to: pt(rInner, angleEnd),
            control1: pt(rOuter * 0.92, angleMid + tipPinch),
            control2: pt(shoulderR, angleMid + shoulderSpread)
        )
        path.closeSubpath()
        return path
    }

    private func drawThangkaZaojingMandala(
        ctx: inout GraphicsContext,
        size: CGSize,
        center: CGPoint,
        minDim: CGFloat,
        sub: ThangkaSubStyle,
        isPink: Bool,
        daylightMix: Double,
        nagMix: Double,
        phase: Double
    ) {
        let colorMix = 1.0 - nagMix
        let breath = 0.92 + 0.08 * sin(phase * 0.55)
        let outerR = minDim * 0.365
        let slowRot = phase * 0.022

        let goldLine = antiqueGold.opacity((0.86 * colorMix + 0.92 * nagMix) * breath)
        let goldHair = silkGold.opacity((0.58 * colorMix + 0.68 * nagMix) * breath)

        // 1. Sacred Solar Orb behind the Summit (radiates warmly with quota, hushed in Nag-thang)
        let sunMix = min(1.0, max(0.0, (daylightMix - 0.14) / 0.72))
        let orbR = outerR * 0.34
        let coreCol = isPink
            ? Color(red: 1.00, green: 0.72, blue: 0.70)
            : Color(red: 1.00, green: 0.89, blue: 0.52)
        let haloCol = isPink
            ? Color(red: 0.96, green: 0.44, blue: 0.48)
            : Color(red: 0.95, green: 0.64, blue: 0.20)

        let orbAlpha = colorMix * (0.28 + 0.64 * sunMix) + nagMix * (0.08 + 0.24 * sunMix)
        ctx.fill(
            Path(ellipseIn: CGRect(x: center.x - outerR * 1.18, y: center.y - outerR * 1.18, width: outerR * 2.36, height: outerR * 2.36)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: coreCol.opacity(0.68 * orbAlpha * breath), location: 0.00),
                    .init(color: haloCol.opacity(0.30 * orbAlpha * breath), location: 0.36),
                    .init(color: .clear, location: 1.00)
                ]),
                center: center,
                startRadius: 1,
                endRadius: outerR * 1.18
            )
        )

        // Inner sanctuary disc fill (deep obsidian in Nag-thang, luminous sunrise orb in Gold Zaojing, royal sapphire in Mandala)
        let discRect = CGRect(x: center.x - orbR, y: center.y - orbR, width: orbR * 2, height: orbR * 2)
        if colorMix > 0.03 {
            let discColors: [Color] = (sub == .royalLapis)
                ? [coreCol.opacity(0.55 * sunMix * colorMix + 0.12), royalLapis.opacity(0.84 * colorMix)]
                : [pearlGold.opacity((0.38 + 0.56 * sunMix) * colorMix), haloCol.opacity((0.28 + 0.42 * sunMix) * colorMix)]
            ctx.fill(
                Path(ellipseIn: discRect),
                with: .radialGradient(
                    Gradient(colors: discColors),
                    center: center,
                    startRadius: 1,
                    endRadius: orbR
                )
            )
        } else {
            ctx.fill(Path(ellipseIn: discRect), with: .color(obsidianLacquer.opacity(0.75)))
        }

        // 2. Three Concentric Staggered Tiers of Sculpted Ogee Lotus Petals (Outer -> Middle -> Inner for proper overlap!)
        struct LotusTier {
            let count: Int
            let rInner: CGFloat
            let rOuter: CGFloat
            let angleOffset: Double
            let fillGoldZaojing: Color
            let fillRoyalLapis: Color
            let strokeW: CGFloat
        }

        let tiers: [LotusTier] = [
            // Tier 3 (Outermost crown — 20 malachite/lapis lotus petals)
            LotusTier(
                count: 20,
                rInner: outerR * 0.68,
                rOuter: outerR * 0.94,
                angleOffset: slowRot * 0.5,
                fillGoldZaojing: mineralMalachite.opacity(0.74 * colorMix),
                fillRoyalLapis: royalLapis.opacity(0.78 * colorMix),
                strokeW: 0.72
            ),
            // Tier 2 (Middle imperial ring — 16 rich Tibetan cinnabar lotus petals)
            LotusTier(
                count: 16,
                rInner: outerR * 0.44,
                rOuter: outerR * 0.71,
                angleOffset: -slowRot * 0.35 + (.pi / 16.0),
                fillGoldZaojing: tibetanCinnabar.opacity(0.84 * colorMix),
                fillRoyalLapis: Color(red: 0.64, green: 0.19, blue: 0.22).opacity(0.78 * colorMix),
                strokeW: 0.78
            ),
            // Tier 1 (Innermost jewel ring — 12 luminous turquoise/gold petals framing the summit orb)
            LotusTier(
                count: 12,
                rInner: outerR * 0.27,
                rOuter: outerR * 0.48,
                angleOffset: slowRot * 0.25,
                fillGoldZaojing: Color(red: 0.18, green: 0.54, blue: 0.52).opacity(0.84 * colorMix),
                fillRoyalLapis: Color(red: 0.16, green: 0.36, blue: 0.64).opacity(0.84 * colorMix),
                strokeW: 0.80
            )
        ]

        // Softly attenuate petals that drift up into the top-center typography band so "5h 92%" stays crystal-clear
        let textZoneBottomY = size.height * 0.275

        for tier in tiers {
            let step = (2.0 * .pi) / Double(tier.count)
            let fillCol = (sub == .royalLapis) ? tier.fillRoyalLapis : tier.fillGoldZaojing
            for i in 0..<tier.count {
                let a0 = tier.angleOffset + Double(i) * step
                let a1 = a0 + step
                let aMid = (a0 + a1) * 0.5
                let tipY = center.y + tier.rOuter * CGFloat(sin(aMid))
                let tipX = center.x + tier.rOuter * CGFloat(cos(aMid))
                let inTextBand = (tipY < textZoneBottomY) && (tipX > size.width * 0.22) && (tipX < size.width * 0.78)
                let textClearFade: Double = inTextBand
                    ? max(0.36, Double(tipY / max(1.0, textZoneBottomY)))
                    : 1.0

                let petal = makeOgeeLotusPetal(
                    center: center,
                    rInner: tier.rInner,
                    rOuter: tier.rOuter,
                    angleStart: a0,
                    angleEnd: a1,
                    angleMid: aMid
                )

                if colorMix > 0.03 {
                    ctx.fill(petal, with: .color(fillCol.opacity(textClearFade)))
                } else {
                    ctx.fill(petal, with: .color(obsidianLacquer.opacity(0.60 * textClearFade)))
                }

                // Crisp 24K mud-gold contour outline
                ctx.stroke(
                    petal,
                    with: .color(goldLine.opacity(textClearFade)),
                    style: StrokeStyle(lineWidth: tier.strokeW, lineJoin: .round)
                )

                // Nested inner lotus vein arch (the hallmark of authentic painted Zaojing & black-gold Nag-thang!)
                let innerVein = makeOgeeLotusPetal(
                    center: center,
                    rInner: tier.rInner + (tier.rOuter - tier.rInner) * 0.14,
                    rOuter: tier.rInner + (tier.rOuter - tier.rInner) * 0.72,
                    angleStart: a0 + step * 0.16,
                    angleEnd: a1 - step * 0.16,
                    angleMid: aMid
                )
                ctx.stroke(
                    innerVein,
                    with: .color(goldHair.opacity(0.82 * textClearFade)),
                    style: StrokeStyle(lineWidth: 0.48, lineJoin: .round)
                )
            }

            // Concentric gold divider ring anchoring each lotus tier
            let ringRect = CGRect(x: center.x - tier.rInner, y: center.y - tier.rInner, width: tier.rInner * 2, height: tier.rInner * 2)
            ctx.stroke(Path(ellipseIn: ringRect), with: .color(goldLine.opacity(0.84)), lineWidth: 0.76)
        }

        // 3. Outer Sacred 24K Mud-Gold Pearl-Bead Halo Ring ("联珠金环")
        let ringRadii: [(CGFloat, CGFloat, Double)] = [
            (outerR * 0.945, 0.86, 0.92),
            (outerR * 1.005, 0.70, 0.76)
        ]
        for (rad, lw, op) in ringRadii {
            let rr = CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2)
            ctx.stroke(Path(ellipseIn: rr), with: .color(goldLine.opacity(op)), lineWidth: lw)
        }

        let pearlCount = 48
        let pearlR = outerR * 0.975
        for i in 0..<pearlCount {
            let ang = Double(i) * (2.0 * .pi / Double(pearlCount)) + slowRot * 0.25
            let px = center.x + pearlR * CGFloat(cos(ang))
            let py = center.y + pearlR * CGFloat(sin(ang))
            let inTextBand = (py < textZoneBottomY) && (px > size.width * 0.22) && (px < size.width * 0.78)
            let pFade: Double = inTextBand ? 0.48 : 1.0
            let dotR: CGFloat = (i % 4 == 0) ? 1.25 : 0.82
            ctx.fill(
                Path(ellipseIn: CGRect(x: px - dotR, y: py - dotR, width: dotR * 2, height: dotR * 2)),
                with: .color(pearlGold.opacity(0.86 * pFade * breath))
            )
        }
    }

    // MARK: - Foreground Curling Tibetan Sea Waves ("藏式卷浪 · 描金黑浪")

    private func drawThangkaBaseWaves(
        ctx: inout GraphicsContext,
        size: CGSize,
        sub: ThangkaSubStyle,
        daylightMix: Double,
        nagMix: Double,
        phase: Double
    ) {
        let colorMix = 1.0 - nagMix
        let sway = CGFloat(sin(phase * 0.42)) * 1.8
        let goldBreath = 0.86 + 0.14 * sin(phase * 0.65)
        let goldStroke = antiqueGold.opacity((0.86 * colorMix + 0.92 * nagMix) * goldBreath)
        let goldSecondary = silkGold.opacity((0.62 * colorMix + 0.72 * nagMix) * goldBreath)

        let bodyFill: Color = {
            if sub == .royalLapis {
                return Color(red: 0.07, green: 0.19, blue: 0.36).opacity(0.88 * colorMix)
            }
            return Color(red: 0.08, green: 0.28, blue: 0.34).opacity(0.88 * colorMix)
        }()
        let foamHighlight = Color(red: 0.76, green: 0.89, blue: 0.84).opacity(0.52 * colorMix)

        // Left & right symmetrical curling Tibetan corner wave scrolls (center stays calm & clear!)
        for side in [-1.0, 1.0] {
            func wpt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
                let x = (side < 0) ? (size.width * nx + sway) : (size.width * (1.0 - nx) - sway)
                return CGPoint(x: x, y: size.height * ny)
            }

            // Primary curling wave mass
            var waveBody = Path()
            waveBody.move(to: wpt(-0.02, 1.02))
            waveBody.addLine(to: wpt(-0.02, 0.885))
            waveBody.addCurve(to: wpt(0.145, 0.842), control1: wpt(0.035, 0.858), control2: wpt(0.098, 0.832))
            waveBody.addCurve(to: wpt(0.190, 0.902), control1: wpt(0.196, 0.852), control2: wpt(0.208, 0.886))
            waveBody.addCurve(to: wpt(0.135, 0.905), control1: wpt(0.172, 0.916), control2: wpt(0.148, 0.916))
            waveBody.addCurve(to: wpt(0.320, 0.942), control1: wpt(0.205, 0.898), control2: wpt(0.268, 0.912))
            waveBody.addCurve(to: wpt(0.415, 1.02), control1: wpt(0.370, 0.968), control2: wpt(0.398, 0.996))
            waveBody.closeSubpath()

            if colorMix > 0.03 {
                ctx.fill(
                    waveBody,
                    with: .linearGradient(
                        Gradient(colors: [bodyFill, Color(red: 0.03, green: 0.10, blue: 0.18).opacity(0.92 * colorMix)]),
                        startPoint: CGPoint(x: size.width * 0.5, y: size.height * 0.84),
                        endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                    )
                )
            } else {
                ctx.fill(waveBody, with: .color(obsidianLacquer.opacity(0.92)))
            }

            // Primary crest outline with inward Tibetan scroll spiral
            var crest = Path()
            crest.move(to: wpt(-0.01, 0.885))
            crest.addCurve(to: wpt(0.145, 0.842), control1: wpt(0.035, 0.858), control2: wpt(0.098, 0.832))
            crest.addCurve(to: wpt(0.190, 0.902), control1: wpt(0.196, 0.852), control2: wpt(0.208, 0.886))
            crest.addCurve(to: wpt(0.138, 0.898), control1: wpt(0.172, 0.916), control2: wpt(0.146, 0.912))
            crest.addCurve(to: wpt(0.155, 0.875), control1: wpt(0.132, 0.884), control2: wpt(0.144, 0.872))

            // Secondary lower wave curl framing the corner base
            var lowerCurl = Path()
            lowerCurl.move(to: wpt(0.04, 0.945))
            lowerCurl.addCurve(to: wpt(0.245, 0.920), control1: wpt(0.12, 0.908), control2: wpt(0.195, 0.892))
            lowerCurl.addCurve(to: wpt(0.278, 0.960), control1: wpt(0.285, 0.934), control2: wpt(0.292, 0.952))
            lowerCurl.addCurve(to: wpt(0.236, 0.958), control1: wpt(0.264, 0.970), control2: wpt(0.244, 0.968))

            // Flowing inner water contour lines
            var sweepA = Path()
            sweepA.move(to: wpt(0.00, 0.968))
            sweepA.addCurve(to: wpt(0.41, 0.990), control1: wpt(0.15, 0.948), control2: wpt(0.29, 0.982))

            var sweepB = Path()
            sweepB.move(to: wpt(0.02, 0.922))
            sweepB.addCurve(to: wpt(0.14, 0.874), control1: wpt(0.06, 0.895), control2: wpt(0.10, 0.876))

            if colorMix > 0.04 {
                ctx.stroke(crest, with: .color(foamHighlight), style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
            }
            ctx.stroke(crest, with: .color(goldStroke), style: StrokeStyle(lineWidth: 0.95, lineCap: .round, lineJoin: .round))
            ctx.stroke(lowerCurl, with: .color(goldStroke.opacity(0.88)), style: StrokeStyle(lineWidth: 0.78, lineCap: .round, lineJoin: .round))
            ctx.stroke(sweepA, with: .color(goldSecondary), style: StrokeStyle(lineWidth: 0.62, lineCap: .round))
            ctx.stroke(sweepB, with: .color(goldSecondary.opacity(0.75)), style: StrokeStyle(lineWidth: 0.56, lineCap: .round))

            // Tiny stylized 24K gold water-spray beads above the wave curl
            let sprayPts: [(CGFloat, CGFloat, CGFloat)] = [
                (0.18, 0.832, 1.15),
                (0.22, 0.862, 0.90),
                (0.28, 0.898, 0.85)
            ]
            for (sx, sy, sr) in sprayPts {
                let p = wpt(sx, sy)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: p.x - sr, y: p.y - sr, width: sr * 2, height: sr * 2)),
                    with: .color(pearlGold.opacity((0.68 * colorMix + 0.80 * nagMix) * goldBreath))
                )
            }
        }
    }
}

// MARK: - Layer 2E: Edo Ukiyo-e Woodblock Print ("浮世绘 · 传统木版画")
// Evolved directly from the 11 stylized flat-washed outline artworks:
//   - Upper-sky horizontal Bokashi ("ぼかし") ink shading + Mulberry Washi paper fibers + Suyari-gasumi ("すやり霞") mist
//   - Nishiki-e / Red-Fuji dawn vermilion-persimmon sunlight + Berō-ai Prussian blue shadows + crisp Sumi-e ink keyblock
//   - Smooth dissolution below 28% quota into contemplative Ai-zuri-e ("蓝摺绘") monochrome Prussian-blue moonlit night
//   - Hokusai Great Wave corner foam crests ("神奈川巨浪浪花") & carved vermilion Hanko artist seal ("落款红印 · 金山")

struct UkiyoEMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let beroAiDark = Color(red: 0.08, green: 0.18, blue: 0.30)
    private let beroAiMid = Color(red: 0.15, green: 0.31, blue: 0.45)
    private let washiIvory = Color(red: 0.96, green: 0.92, blue: 0.82)
    private let redFujiVermilion = Color(red: 0.88, green: 0.34, blue: 0.22)
    private let dawnApricot = Color(red: 0.96, green: 0.62, blue: 0.38)
    private let hankoVermilion = Color(red: 0.78, green: 0.21, blue: 0.16)
    private let sumiInk = Color(red: 0.10, green: 0.13, blue: 0.17)

    var body: some View {
        let assets = MountainAssetRegistry.shared.assets(for: style.peak)
        let artwork = MountainAssetRegistry.shared.ukiyoEArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow

        let yPushRatio: Double = (style.frameShape == .tallCard) ? 0.14 : (assets.peakTopNormalized < 0.275 ? 0.08 : 0.0)
        let effectivePeakTop = min(0.65, assets.peakTopNormalized + yPushRatio)
        let mirrorMetrics = style.peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = min(0.95, (mirrorMetrics?.shoreNorm ?? 0.654) + yPushRatio)
        let rawSnowBase = mirrorMetrics?.snowBaseNorm ?? style.peak.foregroundSnowBaseNorm
        let snowBaseNorm: Double? = rawSnowBase.map { min(isMirrorLake ? shoreNorm : 0.96, $0 + yPushRatio) }
        let reflBottomNorm: Double? = mirrorMetrics?.reflBottomNorm.map { min(0.99, $0 + yPushRatio) }

        let warmStops = alpenglowMaskStops(
            fraction: fraction,
            effectivePeakTop: effectivePeakTop,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            snowBaseNorm: snowBaseNorm,
            reflBottomNorm: reflBottomNorm,
            inverted: false
        )

        let haloXRatio: CGFloat = {
            switch style.peak {
            case .meili:       return 0.505
            case .gongga:      return 0.500
            case .everest:     return 0.519
            case .fuji:        return 0.533
            case .matterhorn:  return 0.474
            case .genyen:      return 0.480
            case .yangmaiyong: return 0.530
            case .kingspeak:   return 0.500
            case .chomolonzo:  return 0.500
            case .cuoxuerenma: return 0.520
            case .zhudongco:   return 0.761
            }
        }()

        let daylightMix = min(1.0, max(0.0, fraction))
        // Smooth transition into Edo Ai-zuri-e ("蓝摺绘") monochrome Prussian blue below 28%
        let aiZuriMix = min(1.0, max(0.0, (0.28 - daylightMix) / 0.28))
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.10) / 0.70))
        let lunarLightMix = min(1.0, max(0.0, (0.55 - daylightMix) / 0.45))
        let lightBreath = 0.94 + 0.06 * sin(phase * 0.52)
        let activeSnowBase: Double = isMirrorLake ? shoreNorm : (snowBaseNorm ?? 0.94)
        let termCutNorm = min(activeSnowBase, max(effectivePeakTop, effectivePeakTop + max(0.08, activeSnowBase - effectivePeakTop) * daylightMix))
        let reflBottom = reflBottomNorm ?? min(0.96, shoreNorm + (shoreNorm - effectivePeakTop))
        let reflCutNorm = min(reflBottom, max(shoreNorm, reflBottom - max(0.08, reflBottom - shoreNorm) * daylightMix))
        let terminatorStrength: Double = (daylightMix > 0.06 && daylightMix < 0.94)
            ? min(1.0, (daylightMix - 0.06) / 0.14) * min(1.0, (0.94 - daylightMix) / 0.14)
            : 0.0

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let yOffset = h * yPushRatio
            let minDim = min(w, h)
            let fillSpan = max(w, h)
            let haloX = min(w * 0.80, max(w * 0.20, w * 0.5 + (haloXRatio - 0.5) * fillSpan))
            let haloUnitX: CGFloat = haloX / max(CGFloat(1), w)
            let peakTopCG: CGFloat = CGFloat(effectivePeakTop)

            ZStack {
                // 1. Back Layer: Woodblock Sky Bokashi Ink Wipe, Mulberry Washi Paper Grain & Suyari-gasumi Trailing Mist
                Canvas { ctx, size in
                    drawUkiyoESkyBokashiAndMist(
                        ctx: &ctx,
                        size: size,
                        isPink: isPink,
                        isFuji: style.peak == .fuji,
                        daylightMix: daylightMix,
                        aiZuriMix: aiZuriMix,
                        phase: phase
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Shadowed / Twilight Woodblock & Ai-zuri-e Monochrome Prussian-Blue Night Base
                switch style.emptyStyle {
                case .frostedSnow:
                    if let twImg = artwork.twilight {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(1.0 - 0.65 * aiZuriMix)
                    }
                    if let nightImg = artwork.night, aiZuriMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(aiZuriMix * 0.82)
                    }

                case .obsidianVoid:
                    if let voidImg = assets.voidSilhouette {
                        Image(nsImage: voidImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    }
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(0.62)
                    }

                case .hollowWire:
                    if let twImg = artwork.twilight, aiZuriMix < 0.98 {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(1.0 - aiZuriMix * 0.92)
                    }
                    if let nightImg = artwork.night, aiZuriMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(aiZuriMix)
                    }
                }

                // 3. Sunlit Nishiki-e / Red-Fuji Woodblock Mountain (smooth alpenglow & mirror-lake reveal!)
                if let litImg = artwork.lit, fraction > 0.005 {
                    Image(nsImage: litImg)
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

                // 3.5. Dynamic Mountain-Alpha-Masked Woodblock Sunlight & Ai-zuri-e Moonlight Wash
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink
                        ? Color(red: 1.00, green: 0.66, blue: 0.58)
                        : Color(red: 1.00, green: 0.72, blue: 0.42)
                    let sunEdge = redFujiVermilion

                    ZStack {
                        // (A) Warm Persimmon-Vermilion Woodblock Dawn Glow across the sunlit summit
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.28 * sunLightMix * lightBreath), location: 0.00),
                                    .init(color: sunEdge.opacity(0.15 * sunLightMix * lightBreath), location: 0.48),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.05),
                                startRadius: 2,
                                endRadius: minDim * 0.56
                            )
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: warmStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }

                        // (B) Soft Woodblock Dawn Terminator Scatter Band
                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: ukiyoETerminatorStops(
                                    center: termCutNorm,
                                    strength: 0.22 * terminatorStrength * lightBreath
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: ukiyoETerminatorStops(
                                        center: reflCutNorm,
                                        strength: 0.14 * terminatorStrength * lightBreath
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        // (C) Cool Silvery Ai-zuri-e Moonlight Glint across snowy facets at dusk/night
                        if lunarLightMix > 0.01 {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.42)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: Color(red: 0.76, green: 0.87, blue: 0.98).opacity(0.22 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: Color(red: 0.42, green: 0.62, blue: 0.84).opacity(0.10 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.76, y: peakTopCG + 0.04),
                                startRadius: 4,
                                endRadius: minDim * 0.58
                            )
                        }
                    }
                    .frame(width: w, height: h)
                    .mask(
                        Image(nsImage: mtnMask)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)

                    // (D) Subtle Washi-Ivory Summit Daylight Highlight
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: washiIvory.opacity(0.15 * sunLightMix * lightBreath), location: 0.00),
                                .init(color: dawnApricot.opacity(0.08 * sunLightMix * lightBreath), location: 0.48),
                                .init(color: .clear, location: 1.00)
                            ]),
                            center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.01),
                            startRadius: 1,
                            endRadius: minDim * 0.28
                        )
                        .frame(width: w, height: h)
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: warmStops),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: w, height: h)
                        )
                        .mask(
                            Image(nsImage: mtnMask)
                                .resizable().aspectRatio(contentMode: .fill)
                                .frame(width: w, height: h).offset(y: yOffset).clipped()
                        )
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                    }
                }

                // 4. Foreground Layer: Hokusai Great Wave Corner Crests ("神奈川巨浪浪花"), Washi Sheet Unifier, & Vermilion Hanko Seal
                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)

                    if !isMirrorLake && style.peak != .genyen {
                        // Tranquil indigo-ink base darkening so bottom typography stays effortless to read
                        ctx.fill(
                            Path(rect),
                            with: .linearGradient(
                                Gradient(stops: [
                                    .init(color: .clear, location: 0.78),
                                    .init(color: beroAiDark.opacity(0.40), location: 0.91),
                                    .init(color: Color(red: 0.04, green: 0.09, blue: 0.16).opacity(0.66), location: 1.00)
                                ]),
                                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                            )
                        )

                        drawHokusaiCornerWaves(
                            ctx: &ctx,
                            size: size,
                            daylightMix: daylightMix,
                            aiZuriMix: aiZuriMix,
                            phase: phase
                        )
                    }

                    // Delicate unifying Mulberry Washi paper horizontal tooth across full woodblock sheet
                    drawWashiPaperGrain(ctx: &ctx, size: size, aiZuriMix: aiZuriMix)

                    // Carved Vermilion Hanko Artist Stamp ("落款红印 · 金山") in lower-right corner
                    drawUkiyoEHankoSeal(
                        ctx: &ctx,
                        size: size,
                        isCircle: style.frameShape == .circle,
                        aiZuriMix: aiZuriMix
                    )

                    if style.showLightBlade && fraction > 0.015 && fraction < 0.985 {
                        drawAlpenglowTerminator(
                            ctx: &ctx,
                            size: size,
                            fraction: fraction,
                            effectivePeakTop: effectivePeakTop,
                            isMirrorLake: isMirrorLake,
                            shoreNorm: shoreNorm,
                            snowBaseNorm: snowBaseNorm,
                            reflBottomNorm: reflBottomNorm,
                            intensity: 0.20
                        )
                    }
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }

    private func ukiyoETerminatorStops(center: Double, strength: Double) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.065
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.36)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.36)
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: dawnApricot.opacity(strength * 0.58), location: midLo),
            .init(color: washiIvory.opacity(strength), location: c),
            .init(color: redFujiVermilion.opacity(strength * 0.44), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    // MARK: - Edo Woodblock Sky Bokashi Wipe & Suyari-gasumi ("すやり霞") Trailing Mist Clouds

    private func drawUkiyoESkyBokashiAndMist(
        ctx: inout GraphicsContext,
        size: CGSize,
        isPink: Bool,
        isFuji: Bool,
        daylightMix: Double,
        aiZuriMix: Double,
        phase: Double
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let colorMix = 1.0 - aiZuriMix

        // Subtle translucent zenith Bokashi ("ぼかし") hand-wiped woodblock ink gradient (keeps moon & stars visible!)
        let zenithInk: Color = {
            if aiZuriMix > 0.65 {
                return Color(red: 0.03, green: 0.09, blue: 0.18).opacity(0.32)
            }
            if isFuji {
                return beroAiDark.opacity(0.36 * colorMix + 0.24 * aiZuriMix)
            }
            return (isPink ? Color(red: 0.62, green: 0.24, blue: 0.24) : Color(red: 0.72, green: 0.31, blue: 0.22))
                .opacity(0.24 * colorMix * min(1.0, daylightMix * 1.4))
        }()

        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: zenithInk, location: 0.00),
                    .init(color: zenithInk.opacity(0.35), location: 0.18),
                    .init(color: .clear, location: 0.36),
                    .init(color: washiIvory.opacity(0.14 * colorMix * min(1.0, daylightMix * 1.3)), location: 0.56),
                    .init(color: .clear, location: 0.74)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )

        // Stylized Edo Suyari-gasumi ("すやり霞") flat-ended horizontal cloud fingers flanking the mountain
        // Positioned strictly in the mid-sky (y in [0.33, 0.50]) so HeroTypographyOverlay remains pristine!
        let drift = CGFloat(sin(phase * 0.24)) * 4.0
        let mistFill = colorMix > 0.25
            ? washiIvory.opacity(0.20 * colorMix + 0.08 * aiZuriMix)
            : Color(red: 0.52, green: 0.68, blue: 0.84).opacity(0.18)
        let mistOutline = colorMix > 0.25
            ? Color(red: 0.42, green: 0.36, blue: 0.30).opacity(0.16 * colorMix)
            : Color(red: 0.20, green: 0.36, blue: 0.54).opacity(0.24)

        struct GasumiBand {
            let x0: CGFloat
            let x1: CGFloat
            let y: CGFloat
            let thickness: CGFloat
            let driftSign: CGFloat
        }

        let bands: [GasumiBand] = [
            GasumiBand(x0: -0.04, x1: 0.31, y: 0.355, thickness: 0.026, driftSign: 1.0),
            GasumiBand(x0: 0.68, x1: 1.04, y: 0.390, thickness: 0.024, driftSign: -0.85),
            GasumiBand(x0: 0.74, x1: 1.04, y: 0.468, thickness: 0.020, driftSign: -0.55)
        ]

        for band in bands {
            let yMid = size.height * band.y
            let hHalf = size.height * band.thickness * 0.5
            let xStart = size.width * band.x0 + drift * band.driftSign
            let xEnd = size.width * band.x1 + drift * band.driftSign
            let barRect = CGRect(x: min(xStart, xEnd), y: yMid - hHalf, width: abs(xEnd - xStart), height: hHalf * 2)
            let p = Path(roundedRect: barRect, cornerRadius: hHalf)
            ctx.fill(p, with: .color(mistFill))
            ctx.stroke(p, with: .color(mistOutline), lineWidth: 0.55)
        }
    }

    private func drawWashiPaperGrain(
        ctx: inout GraphicsContext,
        size: CGSize,
        aiZuriMix: Double
    ) {
        // Deterministic subtle horizontal handmade mulberry-paper ("和纸") fibers
        let lineCount = 26
        let tint = aiZuriMix > 0.5
            ? Color(red: 0.72, green: 0.84, blue: 0.96).opacity(0.032)
            : washiIvory.opacity(0.042)
        for i in 0..<lineCount {
            let seed = Double(i * 37 + 13)
            let y = size.height * CGFloat((Double(i) + 0.5) / Double(lineCount))
            let x0 = size.width * CGFloat(0.04 + 0.16 * (sin(seed) * 0.5 + 0.5))
            let segW = size.width * CGFloat(0.28 + 0.48 * (cos(seed * 1.37) * 0.5 + 0.5))
            var fiber = Path()
            fiber.move(to: CGPoint(x: x0, y: y))
            fiber.addLine(to: CGPoint(x: min(size.width * 0.96, x0 + segW), y: y + CGFloat(sin(seed * 2.1)) * 0.6))
            ctx.stroke(fiber, with: .color(tint), lineWidth: 0.5)
        }
    }

    // MARK: - Hokusai Great Wave Corner Foam Crests ("神奈川巨浪浪花")

    private func drawHokusaiCornerWaves(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        aiZuriMix: Double,
        phase: Double
    ) {
        let sway = CGFloat(sin(phase * 0.46)) * 2.0
        let foamCol = washiIvory.opacity(0.92 - 0.14 * aiZuriMix)
        let inkCol = sumiInk.opacity(0.84)
        let deepBlue = beroAiDark.opacity(0.94)
        let midBlue = beroAiMid.opacity(0.88 - 0.12 * aiZuriMix)
        let foamAccent = Color(red: 0.72, green: 0.84, blue: 0.90).opacity(0.68)

        for side in [-1.0, 1.0] {
            let isLeft = (side < 0)
            func wpt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
                let x = isLeft ? (size.width * nx + sway) : (size.width * (1.0 - nx) - sway)
                return CGPoint(x: x, y: size.height * ny)
            }

            // Sweeping Berō-ai Prussian blue wave swell
            let crestPeakY: CGFloat = isLeft ? 0.835 : 0.858
            var swell = Path()
            swell.move(to: wpt(-0.02, 1.02))
            swell.addLine(to: wpt(-0.02, 0.885))
            swell.addCurve(to: wpt(0.165, crestPeakY), control1: wpt(0.045, 0.855), control2: wpt(0.112, crestPeakY - 0.010))
            swell.addCurve(to: wpt(0.245, 0.915), control1: wpt(0.220, crestPeakY + 0.015), control2: wpt(0.250, 0.878))
            swell.addCurve(to: wpt(0.395, 0.972), control1: wpt(0.285, 0.948), control2: wpt(0.345, 0.955))
            swell.addLine(to: wpt(0.430, 1.02))
            swell.closeSubpath()

            ctx.fill(
                swell,
                with: .linearGradient(
                    Gradient(colors: [midBlue, deepBlue]),
                    startPoint: CGPoint(x: size.width * 0.5, y: size.height * crestPeakY),
                    endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                )
            )
            ctx.stroke(swell, with: .color(inkCol), style: StrokeStyle(lineWidth: 0.95, lineJoin: .round))

            // Nested inner Berō-ai & pale-foam woodblock striation bands inside the wave body
            for k in 0..<3 {
                let off = CGFloat(k) * 0.028
                var stria = Path()
                stria.move(to: wpt(0.00, 0.915 + off))
                stria.addCurve(
                    to: wpt(0.26 - off * 0.8, 0.955 + off * 0.6),
                    control1: wpt(0.09, 0.885 + off),
                    control2: wpt(0.18, 0.915 + off * 0.8)
                )
                ctx.stroke(
                    stria,
                    with: .color(k == 1 ? foamAccent : inkCol.opacity(0.68)),
                    style: StrokeStyle(lineWidth: k == 1 ? 1.15 : 0.72, lineCap: .round)
                )
            }

            // Iconic Hokusai curling white foam cap with claw-like tendrils ("爪状浪花")
            var foamCap = Path()
            foamCap.move(to: wpt(0.055, crestPeakY + 0.032))
            foamCap.addCurve(to: wpt(0.165, crestPeakY - 0.006), control1: wpt(0.095, crestPeakY + 0.004), control2: wpt(0.132, crestPeakY - 0.012))
            // Claw 1
            foamCap.addCurve(to: wpt(0.228, crestPeakY + 0.018), control1: wpt(0.198, crestPeakY - 0.006), control2: wpt(0.224, crestPeakY + 0.002))
            foamCap.addCurve(to: wpt(0.194, crestPeakY + 0.036), control1: wpt(0.220, crestPeakY + 0.030), control2: wpt(0.205, crestPeakY + 0.032))
            // Claw 2
            foamCap.addCurve(to: wpt(0.246, crestPeakY + 0.062), control1: wpt(0.222, crestPeakY + 0.038), control2: wpt(0.244, crestPeakY + 0.048))
            foamCap.addCurve(to: wpt(0.182, crestPeakY + 0.066), control1: wpt(0.226, crestPeakY + 0.072), control2: wpt(0.200, crestPeakY + 0.072))
            // Tuck back into wave ridge
            foamCap.addCurve(to: wpt(0.055, crestPeakY + 0.032), control1: wpt(0.140, crestPeakY + 0.042), control2: wpt(0.095, crestPeakY + 0.038))
            foamCap.closeSubpath()

            ctx.fill(foamCap, with: .color(foamCol))
            ctx.stroke(foamCap, with: .color(inkCol), style: StrokeStyle(lineWidth: 0.78, lineCap: .round, lineJoin: .round))

            // Scattered Hokusai white-foam spray beads leaping off the crest
            let droplets: [(CGFloat, CGFloat, CGFloat)] = [
                (0.222, crestPeakY - 0.018, 1.35),
                (0.258, crestPeakY + 0.006, 1.05),
                (0.278, crestPeakY + 0.036, 0.90),
                (0.190, crestPeakY - 0.028, 0.95),
                (0.296, crestPeakY + 0.074, 0.85)
            ]
            for (dx, dy, dr) in droplets {
                let p = wpt(dx, dy)
                let bead = CGRect(x: p.x - dr, y: p.y - dr, width: dr * 2, height: dr * 2)
                ctx.fill(Path(ellipseIn: bead), with: .color(foamCol))
                ctx.stroke(Path(ellipseIn: bead), with: .color(inkCol.opacity(0.60)), lineWidth: 0.35)
            }
        }
    }

    // MARK: - Carved Vermilion Hanko Artist Stamp ("落款红印 · 金山")

    private func drawUkiyoEHankoSeal(
        ctx: inout GraphicsContext,
        size: CGSize,
        isCircle: Bool,
        aiZuriMix: Double
    ) {
        let minDim = min(size.width, size.height)
        let sealSize = max(13.0, min(18.5, minDim * 0.068))
        let center: CGPoint = isCircle
            ? CGPoint(x: size.width * 0.785, y: size.height * 0.785)
            : CGPoint(x: size.width - sealSize * 0.95 - 10.0, y: size.height - sealSize * 0.95 - 10.0)

        let rect = CGRect(
            x: center.x - sealSize * 0.5,
            y: center.y - sealSize * 0.5,
            width: sealSize,
            height: sealSize
        )
        let sealOpacity = 0.86 - 0.22 * aiZuriMix
        let sealPath = Path(roundedRect: rect, cornerRadius: 2.2)

        // Vermilion woodblock ink stamp body
        ctx.fill(sealPath, with: .color(hankoVermilion.opacity(sealOpacity)))
        ctx.stroke(sealPath, with: .color(Color(red: 0.48, green: 0.10, blue: 0.08).opacity(0.65 * sealOpacity)), lineWidth: 0.65)

        // Inner carved white seal border
        let inner = rect.insetBy(dx: 1.9, dy: 1.9)
        ctx.stroke(
            Path(roundedRect: inner, cornerRadius: 1.0),
            with: .color(washiIvory.opacity(0.84 * sealOpacity)),
            lineWidth: 0.68
        )

        // Stylized carved Tensho seal-script geometry ("山" crest + twin gold-beam bars evoking "金山")
        let u = inner.width
        let x0 = inner.minX
        let y0 = inner.minY
        var glyph = Path()
        // Upper "山" (Mountain) seal strokes
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + u * 0.16))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.50, y: y0 + u * 0.54))
        glyph.move(to: CGPoint(x: x0 + u * 0.24, y: y0 + u * 0.28))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.24, y: y0 + u * 0.54))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.76, y: y0 + u * 0.54))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.76, y: y0 + u * 0.28))
        // Lower "金" horizontal seal bars
        glyph.move(to: CGPoint(x: x0 + u * 0.22, y: y0 + u * 0.70))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.78, y: y0 + u * 0.70))
        glyph.move(to: CGPoint(x: x0 + u * 0.30, y: y0 + u * 0.84))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.70, y: y0 + u * 0.84))

        ctx.stroke(
            glyph,
            with: .color(washiIvory.opacity(0.88 * sealOpacity)),
            style: StrokeStyle(lineWidth: 0.85, lineCap: .square, lineJoin: .miter)
        )
    }
}

// MARK: - Layer 3: Light-Fused Liquid Glass + Vibrancy Hero Typography
// Window tag ("5h" / "1w") shines as bright crystal on Liquid Glass and adapts harmonically to the upper sky hue in rendered modes!

struct LiquidGlassSplitHeroText: View {
    let windowTag: String
    let numberText: String
    let fontSize: CGFloat
    let weight: Font.Weight
    let tracking: CGFloat
    let prefixTint: Color     // background-adaptive sky-harmonic tint (or luminous crystal tint on Liquid Glass)
    let skyTint: Color
    let warmLight: Color
    let isDimmed: Bool
    var isPureLiquidGlass: Bool = false

    var body: some View {
        let numAlpha: Double = isDimmed ? 0.44 : 0.68
        let tagAlpha: Double = isPureLiquidGlass
            ? (isDimmed ? 0.44 : 0.60)
            : (isDimmed ? 0.44 : 0.62)
        let tagBottomFactor: Double = 0.80
        let tagHaloAlpha: Double = isPureLiquidGlass
            ? (isDimmed ? 0.06 : 0.11)
            : (isDimmed ? 0.05 : 0.09)
        let tagSpecularAlpha: Double = isPureLiquidGlass
            ? (isDimmed ? 0.06 : 0.12)
            : (isDimmed ? 0.04 : 0.08)
        let tagShadowAlpha: Double = isPureLiquidGlass ? 0.10 : 0.07
        let dotAlpha: Double = isPureLiquidGlass
            ? (isDimmed ? 0.34 : 0.48)
            : (isDimmed ? 0.30 : 0.44)

        HStack(spacing: 0) {
            // 1. Adaptive / Luminous Crystal Window Tag ("5h" / "1w")
            // Bright frosted-crystal readability on Liquid Glass; sky-harmonized tint on rendered backgrounds
            ZStack {
                Text(windowTag)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundColor(prefixTint.opacity(tagHaloAlpha))
                    .blur(radius: isPureLiquidGlass ? 4.2 : 3.6)
                    .blendMode(.plusLighter)

                Text(windowTag)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundColor(Color.black.opacity(tagShadowAlpha))
                    .blur(radius: 2.6)
                    .offset(y: 0.7)

                Text(windowTag)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                prefixTint.opacity(tagAlpha),
                                prefixTint.opacity(tagAlpha * tagBottomFactor)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Text(windowTag)
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundColor(prefixTint.opacity(tagSpecularAlpha))
                    .blendMode(.plusLighter)
            }

            // 2. Balanced middle dot separator
            ZStack {
                Text("·")
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundColor(Color.black.opacity(tagShadowAlpha * 0.8))
                    .blur(radius: 2.2)
                    .offset(y: 0.6)

                Text("·")
                    .font(.system(size: fontSize, weight: weight, design: .rounded))
                    .tracking(tracking)
                    .foregroundColor(prefixTint.opacity(dotAlpha))
            }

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
                        isDimmed: fraction < 0.05,
                        isPureLiquidGlass: tokens.isPureLiquidGlass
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
/// When `isMirrorLake` is true (Yangmaiyong / Chomo Lonzo / Tsho Shurima / Zhudong Co), mirrors the transition
/// around `shoreNorm` so both the real snow peaks and their alpine lake reflection fade in optical lockstep.
/// Optional `snowBaseNorm` / `reflBottomNorm` map quota directly across the sunlit snow-wall band when dark
/// moraine foothills or an emerald alpine meadow (Mount Genyen Lone Tree) sit below the snowline.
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
        } else if let snowBase = snowBaseNorm {
            let spanSnow = max(0.05, snowBase - effectivePeakTop)
            let fillY = snowBase - clampedFrac * spanSnow
            let fadeBand = max(0.006, spanSnow * 0.25 * edgeTaper)
            let snowWa = alpenglowSmoothstep((y - (fillY - fadeBand)) / (2.0 * fadeBand)) * lowFade
            let meadowWarm = min(1.0, max(0.0, pow(clampedFrac, 0.72) * lowFade))
            if y <= snowBase - 0.015 {
                warmAlpha = snowWa
            } else if y >= snowBase + 0.035 {
                warmAlpha = meadowWarm
            } else {
                let tb = alpenglowSmoothstep((y - (snowBase - 0.015)) / 0.050)
                warmAlpha = snowWa * (1.0 - tb) + meadowWarm * tb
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
        let baseNorm = snowBaseNorm ?? 1.0
        let span = max(0.05, baseNorm - effectivePeakTop)
        let fillY = size.height * (baseNorm - fraction * span)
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

/// Renders overhead sunlight (warm golden / lotus-pink) and real-lunar-phase moonlight (silvery-cerulean)
/// diffusely scattering and penetrating INTO Pure Liquid Glass — zero floating sun/moon discs, zero curved
/// top light arc, and zero harsh striped rays. Couples scattering intensity naturally to `glassOpacity` (frost).
private func drawLiquidGlassCelestialLightPour(
    ctx: inout GraphicsContext,
    size: CGSize,
    fraction: Double,
    lunar: LunarPhaseState,
    frameShape: FrameShapeStyle,
    glassOpacity: Double,
    isPink: Bool,
    phase: Double
) {
    @inline(__always)
    func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    let sunWeight = smoothstep(0.24, 0.86, fraction)
    let moonWeight = smoothstep(0.66, 0.08, fraction)
    let rect = CGRect(origin: .zero, size: size)
    let w = size.width
    let h = size.height
    let frostScatter = 0.78 + 0.42 * min(max(glassOpacity, 0.0), 1.0)

    struct PlumeSpec {
        let cxTop: Double
        let cxBot: Double
        let topHalfW: Double
        let botHalfW: Double
        let depth: Double
        let alpha: Double
    }

    func renderDiffuseScatter(
        srcXNorm: Double,
        weight: Double,
        core: Color,
        mid: Color,
        deep: Color,
        isMoon: Bool
    ) {
        guard weight > 0.005 else { return }
        let srcX = w * CGFloat(srcXNorm)
        let endX = w * CGFloat(0.5 + (0.5 - srcXNorm) * 0.40)
        let scatterGain = weight * frostScatter

        // 1. Deep Subsurface Chromatic Body (Normal blend)
        // Virtual source sits high above the glass (y = -0.34*h) with wide horizontal stretch (1.42x)
        // so light penetrates smoothly through the upper/mid glass volume with ZERO top curved arc.
        let originY = -h * 0.34
        let scatterR = max(w, h) * 1.12
        ctx.drawLayer { layer in
            layer.translateBy(x: srcX, y: originY)
            layer.scaleBy(x: 1.42, y: 1.0)
            let fieldRect = CGRect(x: -w * 1.25, y: 0, width: w * 2.50, height: h * 1.50)
            let bodyA = (isMoon ? 0.042 : 0.052) * scatterGain
            layer.fill(
                Path(fieldRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: core.opacity(bodyA * 0.55), location: 0.00),
                        .init(color: mid.opacity(bodyA), location: 0.36),
                        .init(color: deep.opacity(bodyA * 0.48), location: 0.64),
                        .init(color: deep.opacity(bodyA * 0.10), location: 0.86),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: .zero,
                    startRadius: 0,
                    endRadius: scatterR
                )
            )
        }

        // 2. Internal Volumetric Diffuse Plumes (26pt & 19pt heavy Gaussian subsurface scattering)
        // Wide overlapping light clouds drifting softly through the glass thickness (no sharp god-ray lines).
        let slant: Double = isMoon ? (srcXNorm >= 0.50 ? -0.18 : 0.18) : (0.50 - srcXNorm) * 0.55
        let broadPlumes: [PlumeSpec] = isMoon
            ? [
                PlumeSpec(cxTop: -0.16, cxBot: -0.24 + slant, topHalfW: 0.12, botHalfW: 0.28, depth: 0.76, alpha: 0.22),
                PlumeSpec(cxTop:  0.00, cxBot:  0.00 + slant, topHalfW: 0.16, botHalfW: 0.34, depth: 0.86, alpha: 0.28),
                PlumeSpec(cxTop:  0.16, cxBot:  0.24 + slant, topHalfW: 0.12, botHalfW: 0.28, depth: 0.74, alpha: 0.21)
            ]
            : [
                PlumeSpec(cxTop: -0.18, cxBot: -0.28 + slant, topHalfW: 0.13, botHalfW: 0.30, depth: 0.78, alpha: 0.24),
                PlumeSpec(cxTop:  0.00, cxBot:  0.00 + slant, topHalfW: 0.18, botHalfW: 0.36, depth: 0.88, alpha: 0.30),
                PlumeSpec(cxTop:  0.18, cxBot:  0.28 + slant, topHalfW: 0.13, botHalfW: 0.30, depth: 0.76, alpha: 0.23)
            ]

        let innerPlumes: [PlumeSpec] = [
            PlumeSpec(cxTop: -0.07, cxBot: -0.11 + slant, topHalfW: 0.08, botHalfW: 0.20, depth: 0.64, alpha: 0.20),
            PlumeSpec(cxTop:  0.06, cxBot:  0.10 + slant, topHalfW: 0.09, botHalfW: 0.22, depth: 0.68, alpha: 0.22)
        ]

        func drawDiffusePlumes(
            into target: inout GraphicsContext,
            specs: [PlumeSpec],
            color: Color,
            blurRadius: CGFloat,
            intensityScale: Double,
            fadeEndY: CGFloat
        ) {
            target.drawLayer { layer in
                layer.drawLayer { blurLayer in
                    blurLayer.addFilter(.blur(radius: blurRadius))
                    for (idx, pSpec) in specs.enumerated() {
                        let breathe = 0.92 + 0.08 * sin(phase * 0.24 + Double(idx) * 1.5 + (isMoon ? 1.0 : 0.0))
                        let drift = sin(phase * 0.14 + Double(idx) * 1.3) * 0.012
                        let tx = w * CGFloat(srcXNorm + pSpec.cxTop + drift * 0.5)
                        let bx = w * CGFloat(srcXNorm + pSpec.cxBot + drift)
                        let tw = w * CGFloat(pSpec.topHalfW)
                        let bw = w * CGFloat(pSpec.botHalfW)
                        let y0: CGFloat = -h * 0.16
                        let y1 = h * CGFloat(pSpec.depth)

                        var path = Path()
                        path.move(to: CGPoint(x: tx - tw, y: y0))
                        path.addLine(to: CGPoint(x: tx + tw, y: y0))
                        path.addQuadCurve(
                            to: CGPoint(x: bx + bw, y: y1),
                            control: CGPoint(x: (tx + bx) * 0.5 + (tw + bw) * 0.56, y: (y0 + y1) * 0.52)
                        )
                        path.addLine(to: CGPoint(x: bx - bw, y: y1))
                        path.addQuadCurve(
                            to: CGPoint(x: tx - tw, y: y0),
                            control: CGPoint(x: (tx + bx) * 0.5 - (tw + bw) * 0.56, y: (y0 + y1) * 0.52)
                        )
                        path.closeSubpath()

                        blurLayer.fill(path, with: .color(color.opacity(pSpec.alpha * scatterGain * breathe * intensityScale)))
                    }
                }
                // Keep y = 0 restrained so the dark refractive bevel trough & prismatic caustic rim stay crisp
                layer.blendMode = .destinationIn
                layer.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.white.opacity(0.48), location: 0.00),
                            .init(color: Color.white.opacity(0.95), location: 0.20),
                            .init(color: Color.white.opacity(0.55), location: 0.48),
                            .init(color: Color.white.opacity(0.18), location: 0.74),
                            .init(color: .clear, location: 1.00)
                        ]),
                        startPoint: CGPoint(x: w * 0.5, y: 0),
                        endPoint: CGPoint(x: w * 0.5, y: h * fadeEndY)
                    )
                )
            }
        }

        // Restrained screen-blended volumetric scatter inside the smoky glass body (no .plusLighter blowout)
        var scrCtx = ctx
        scrCtx.blendMode = .screen
        drawDiffusePlumes(into: &scrCtx, specs: broadPlumes, color: mid, blurRadius: 28.0, intensityScale: isMoon ? 0.19 : 0.21, fadeEndY: 0.86)
        drawDiffusePlumes(into: &scrCtx, specs: innerPlumes, color: core, blurRadius: 22.0, intensityScale: isMoon ? 0.12 : 0.14, fadeEndY: 0.72)

        // 3. Subtle soft-light glass material coupling so dark obsidian glass & etched peak catch restrained ambient light
        var softCtx = ctx
        softCtx.blendMode = .softLight
        let softA = (isMoon ? 0.055 : 0.070) * scatterGain
        softCtx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: core.opacity(softA * 0.65), location: 0.00),
                    .init(color: mid.opacity(softA * 0.90), location: 0.20),
                    .init(color: mid.opacity(softA * 0.44), location: 0.50),
                    .init(color: deep.opacity(softA * 0.12), location: 0.78),
                    .init(color: .clear, location: 1.00)
                ]),
                startPoint: CGPoint(x: srcX, y: 0),
                endPoint: CGPoint(x: endX, y: h * 0.80)
            )
        )
    }

    if sunWeight > 0.005 {
        let sunX = 0.43 + 0.03 * sunWeight + sin(phase * 0.15) * 0.008
        if isPink {
            renderDiffuseScatter(
                srcXNorm: sunX,
                weight: sunWeight,
                core: Color(red: 1.00, green: 0.93, blue: 0.92),
                mid: Color(red: 0.99, green: 0.69, blue: 0.77),
                deep: Color(red: 0.92, green: 0.46, blue: 0.62),
                isMoon: false
            )
        } else {
            renderDiffuseScatter(
                srcXNorm: sunX,
                weight: sunWeight,
                core: Color(red: 1.00, green: 0.95, blue: 0.80),
                mid: Color(red: 0.99, green: 0.77, blue: 0.34),
                deep: Color(red: 0.94, green: 0.56, blue: 0.18),
                isMoon: false
            )
        }
    }

    if moonWeight > 0.005 {
        // Real astronomical lunar azimuth & illumination gently steer the subsurface moonlight diffusion
        let u = 1.0 - 2.0 * lunar.cycleFraction
        let spread = (frameShape == .circle) ? 0.14 : 0.19
        let moonX = 0.50 + spread * sin(u * Double.pi * 0.5) + sin(phase * 0.13) * 0.008
        let phaseLum = 0.56 + 0.44 * pow(lunar.illumination, 0.72)
        renderDiffuseScatter(
            srcXNorm: moonX,
            weight: moonWeight * phaseLum,
            core: Color(red: 0.90, green: 0.95, blue: 1.00),
            mid: Color(red: 0.54, green: 0.76, blue: 1.00),
            deep: Color(red: 0.32, green: 0.52, blue: 0.90),
            isMoon: true
        )
    }
}

// MARK: - Real Astronomical Lunar Phase Ephemeris, Nearside Textured Disc Cache & Sky Arc

struct LunarPhaseState: Equatable {
    /// Synodic cycle fraction in [0, 1): 0.00 = New (朔), 0.25 = First Quarter (上弦), 0.50 = Full (望), 0.75 = Last Quarter (下弦).
    let cycleFraction: Double
    /// Illuminated fraction of the lunar disc in [0, 1].
    let illumination: Double
    /// True during waxing half (0 <= cycle < 0.5, right limb sunlit in Northern Hemisphere).
    let isWaxing: Bool
    /// Lunar age in synodic days [0, 29.53).
    let ageDays: Double

    init(cycleFraction raw: Double) {
        var c = raw.truncatingRemainder(dividingBy: 1.0)
        if c < 0 { c += 1.0 }
        self.cycleFraction = c
        self.illumination = 0.5 * (1.0 - cos(2.0 * .pi * c))
        self.isWaxing = c < 0.5
        self.ageDays = c * 29.530588853
    }
}

/// Pure-Foundation Meeus astronomical lunar elongation ephemeris (Chapters 47/48, <0.08° accuracy across centuries).
enum LunarEphemeris {
    static func state(for date: Date) -> LunarPhaseState {
        let jd = date.timeIntervalSince1970 / 86400.0 + 2440587.5
        let t = (jd - 2451545.0) / 36525.0
        let t2 = t * t
        let t3 = t2 * t
        let t4 = t3 * t

        // Mean elongation (D), solar mean anomaly (M), lunar mean anomaly (Mp), argument of latitude (F) in degrees
        let dDeg  = 297.8501921 + 445267.1114034 * t - 0.0018819 * t2 + t3 / 545868.0 - t4 / 113065000.0
        let mDeg  = 357.5291092 + 35999.0502909 * t  - 0.0001536 * t2 + t3 / 24490000.0
        let mpDeg = 134.9633964 + 477198.8675055 * t + 0.0087414 * t2 + t3 / 69699.0  - t4 / 14712000.0
        let fDeg  = 93.2720950  + 483202.0175233 * t - 0.0036539 * t2 - t3 / 3526000.0 + t4 / 863310000.0

        let toRad = Double.pi / 180.0
        let dr  = dDeg * toRad
        let mr  = mDeg * toRad
        let mpr = mpDeg * toRad
        let fr  = fDeg * toRad

        // Major periodic longitude perturbations of the Moon
        let dLMoon =
            6.288774 * sin(mpr)
            + 1.274027 * sin(2.0 * dr - mpr)
            + 0.658314 * sin(2.0 * dr)
            + 0.213618 * sin(2.0 * mpr)
            - 0.185116 * sin(mr)
            - 0.114332 * sin(2.0 * fr)
            + 0.058793 * sin(2.0 * dr - 2.0 * mpr)
            + 0.057066 * sin(2.0 * dr - mr - mpr)
            + 0.053322 * sin(2.0 * dr + mpr)
            + 0.045758 * sin(2.0 * dr - mr)

        // Solar equation of center
        let dLSun = 1.914602 * sin(mr) + 0.019993 * sin(2.0 * mr)

        var elongation = (dDeg + dLMoon - dLSun).truncatingRemainder(dividingBy: 360.0)
        if elongation < 0 { elongation += 360.0 }
        return LunarPhaseState(cycleFraction: elongation / 360.0)
    }
}

/// Retina-cached 3D spherical lunar disc synthesizer with authentic nearside lunar maria ("清影"),
/// powdery highland regolith, photographic ray craters (Tycho / Copernicus / Aristarchus / Proclus),
/// grazing terminator relief, Lommel-Seeliger lunar scattering, mid-latitude parallactic tilt,
/// and translucent earthshine ("新月抱旧月") safe over Liquid Glass!
final class RealisticLunarDiscCache {
    static let shared = RealisticLunarDiscCache()

    private struct MareSpec {
        let lon: Double
        let lat: Double
        let rx: Double
        let ry: Double
        let rotDeg: Double
        let depth: Double
    }

    private struct RayCraterSpec {
        let lon: Double
        let lat: Double
        let coreR: Double
        let coreBright: Double
        let rayLen: Double
        let rayStrength: Double
        let seed: Double
    }

    private struct TopoCraterSpec {
        let lon: Double
        let lat: Double
        let radius: Double
    }

    private static let maria: [MareSpec] = [
        .init(lon: -44.0, lat:  16.0, rx: 26.0, ry: 30.0, rotDeg: -16.0, depth: 0.72), // Oceanus Procellarum N
        .init(lon: -37.0, lat:  -8.0, rx: 20.0, ry: 21.0, rotDeg:  12.0, depth: 0.66), // Oceanus Procellarum S
        .init(lon: -18.0, lat:  33.0, rx: 23.0, ry: 19.5, rotDeg:  -8.0, depth: 0.80), // Mare Imbrium
        .init(lon:  18.0, lat:  27.0, rx: 14.5, ry: 13.5, rotDeg:   6.0, depth: 0.82), // Mare Serenitatis
        .init(lon:  31.0, lat:   8.0, rx: 16.5, ry: 14.5, rotDeg: -14.0, depth: 0.90), // Mare Tranquillitatis
        .init(lon:  51.0, lat:  -7.0, rx: 11.5, ry: 15.5, rotDeg:  14.0, depth: 0.78), // Mare Fecunditatis
        .init(lon:  59.0, lat:  17.0, rx:  9.2, ry:  7.6, rotDeg:  10.0, depth: 0.92), // Mare Crisium
        .init(lon:  34.0, lat: -15.0, rx:  8.8, ry:  8.5, rotDeg:   0.0, depth: 0.76), // Mare Nectaris
        .init(lon:   3.0, lat:  12.0, rx: 10.5, ry:  8.5, rotDeg: -10.0, depth: 0.58), // Mare Vaporum / Sinus Medii
        .init(lon: -16.0, lat: -21.0, rx: 15.5, ry: 12.5, rotDeg:  14.0, depth: 0.74), // Mare Nubium
        .init(lon: -39.0, lat: -24.0, rx:  9.5, ry:  9.0, rotDeg:   0.0, depth: 0.82), // Mare Humorum
        .init(lon:   1.0, lat:  56.0, rx: 30.0, ry:  5.8, rotDeg:  -3.0, depth: 0.65), // Mare Frigoris
        .init(lon: -66.0, lat:  -5.0, rx:  5.0, ry:  6.2, rotDeg:   0.0, depth: 0.88), // Grimaldi
        .init(lon:  -9.0, lat:  51.0, rx:  4.2, ry:  4.0, rotDeg:   0.0, depth: 0.76)  // Plato
    ]

    private static let rayCraters: [RayCraterSpec] = [
        .init(lon: -11.0, lat: -43.0, coreR: 3.2, coreBright: 0.22, rayLen: 48.0, rayStrength: 0.14, seed: 1.3), // Tycho
        .init(lon: -20.0, lat:  10.0, coreR: 3.6, coreBright: 0.19, rayLen: 26.0, rayStrength: 0.11, seed: 2.7), // Copernicus
        .init(lon: -38.0, lat:   8.0, coreR: 2.5, coreBright: 0.15, rayLen: 16.0, rayStrength: 0.08, seed: 4.1), // Kepler
        .init(lon: -47.0, lat:  24.0, coreR: 2.2, coreBright: 0.20, rayLen: 11.0, rayStrength: 0.07, seed: 5.5), // Aristarchus
        .init(lon:  47.0, lat:  16.0, coreR: 2.2, coreBright: 0.15, rayLen: 14.0, rayStrength: 0.07, seed: 3.4), // Proclus
        .init(lon:  61.0, lat:  -9.0, coreR: 2.8, coreBright: 0.12, rayLen: 12.0, rayStrength: 0.05, seed: 6.2)  // Langrenus
    ]

    private static let topoCraters: [TopoCraterSpec] = [
        .init(lon: -11.0, lat: -43.0, radius: 5.0), .init(lon: -20.0, lat:  10.0, radius: 5.2),
        .init(lon: -14.0, lat: -58.0, radius: 8.0), .init(lon:  -2.0, lat:  -9.0, radius: 5.5),
        .init(lon:  26.0, lat: -11.0, radius: 4.4), .init(lon:  60.0, lat: -25.0, radius: 5.2),
        .init(lon:  38.0, lat:  38.0, radius: 4.8), .init(lon: -31.0, lat:  45.0, radius: 5.5),
        .init(lon:  20.0, lat: -48.0, radius: 6.2), .init(lon:  42.0, lat: -42.0, radius: 5.4),
        .init(lon: -28.0, lat: -34.0, radius: 4.2), .init(lon:   6.0, lat: -32.0, radius: 5.0),
        .init(lon:  52.0, lat:  38.0, radius: 4.8), .init(lon: -52.0, lat: -40.0, radius: 5.6),
        .init(lon:  -4.0, lat: -20.0, radius: 4.8), .init(lon:  14.0, lat: -26.0, radius: 4.6),
        .init(lon:  30.0, lat: -30.0, radius: 4.5), .init(lon: -22.0, lat: -46.0, radius: 5.4),
        .init(lon:  12.0, lat:  44.0, radius: 4.4), .init(lon: -36.0, lat:  34.0, radius: 4.6),
        .init(lon:  45.0, lat:   2.0, radius: 3.8), .init(lon: -48.0, lat: -16.0, radius: 4.5),
        .init(lon:  64.0, lat:   4.0, radius: 4.2), .init(lon: -60.0, lat:  18.0, radius: 4.4)
    ]

    private var cache: [Int: NSImage] = [:]

    /// Returns a crisp Retina `NSImage` for the given lunar cycle fraction (quantized to 1° = 360 steps).
    func discImage(for lunar: LunarPhaseState) -> NSImage {
        let bucket = Int((lunar.cycleFraction * 360.0).rounded()) % 360
        if let existing = cache[bucket] { return existing }
        let quantizedCycle = Double(bucket) / 360.0
        let img = renderLunarDisc(cycleFraction: quantizedCycle)
        if cache.count > 24 { cache.removeAll() }
        cache[bucket] = img
        return img
    }

    @inline(__always)
    private static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    @inline(__always)
    private static func hash2(_ ix: Double, _ iy: Double) -> Double {
        let n = sin(ix * 127.1 + iy * 311.7) * 43758.5453123
        return n - floor(n)
    }

    @inline(__always)
    private static func vnoise(_ x: Double, _ y: Double) -> Double {
        let ix = floor(x)
        let iy = floor(y)
        let fx = x - ix
        let fy = y - iy
        let ux = fx * fx * (3.0 - 2.0 * fx)
        let uy = fy * fy * (3.0 - 2.0 * fy)
        let a = hash2(ix, iy)
        let b = hash2(ix + 1.0, iy)
        let c = hash2(ix, iy + 1.0)
        let d = hash2(ix + 1.0, iy + 1.0)
        return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy
    }

    private static func fbm(_ x: Double, _ y: Double, octaves: Int) -> Double {
        var val = 0.0
        var amp = 0.5
        var freq = 1.0
        for _ in 0..<octaves {
            val += amp * vnoise(x * freq, y * freq)
            freq *= 2.07
            amp *= 0.5
        }
        return val
    }

    private static func sampleLunarSurface(lon: Double, lat: Double) -> (albedo: Double, height: Double) {
        let w1 = (fbm(lon * 0.042 + 3.1, lat * 0.042 + 7.4, octaves: 3) - 0.5) * 16.0
        let w2 = (fbm(lon * 0.042 + 19.7, lat * 0.042 - 5.2, octaves: 3) - 0.5) * 16.0
        let w3 = (fbm(lon * 0.13 - 4.4, lat * 0.13 + 9.1, octaves: 2) - 0.5) * 4.5
        let w4 = (fbm(lon * 0.13 + 12.8, lat * 0.13 - 8.3, octaves: 2) - 0.5) * 4.5
        let wl = lon + w1 + w3
        let wb = lat + w2 + w4

        var mare = 0.0
        let toRad = Double.pi / 180.0
        for spec in maria {
            let dl = wl - spec.lon
            let db = wb - spec.lat
            let rad = spec.rotDeg * toRad
            let c = cos(rad)
            let s = sin(rad)
            let x = (dl * c - db * s) / spec.rx
            let y = (dl * s + db * c) / spec.ry
            let d = hypot(x, y)
            if d < 1.35 {
                let m = (1.0 - smoothstep(0.42, 1.18, d)) * spec.depth
                mare = 1.0 - (1.0 - mare) * (1.0 - m * 0.85)
            }
        }
        mare = min(1.0, mare * 1.12)

        // Multi-scale lunar regolith & mottled highland terrain
        let nMacro = fbm(lon * 0.065 + 5.2, lat * 0.065 - 2.9, octaves: 4)
        let nMed   = fbm(lon * 0.16 + 11.3, lat * 0.16 - 4.7, octaves: 4)
        let nFine  = fbm(lon * 0.38 - 8.2,  lat * 0.38 + 13.5, octaves: 3)
        let nMicro = vnoise(lon * 0.64 + 6.7, lat * 0.64 - 11.4)
        let rawRidge = 1.0 - abs(vnoise(lon * 0.19 + 2.1, lat * 0.19 - 6.3) * 2.0 - 1.0)
        let ridge = rawRidge * rawRidge

        var albedo = 0.90 - mare * 0.54
        albedo += (nMacro - 0.5) * 0.18
        albedo += (nMed - 0.5) * (mare < 0.4 ? 0.20 : 0.15)
        albedo += (nFine - 0.5) * 0.12
        albedo += (nMicro - 0.5) * 0.07

        // Bright Montes Apenninus & Montes Caucasus highland ranges framing Mare Imbrium & Serenitatis
        let apDist = hypot((lon + 3.0) / 13.0, (lat - 19.0) / 6.5)
        albedo += (1.0 - smoothstep(0.3, 1.1, apDist)) * 0.12 * (0.5 + 0.5 * ridge)
        let caucDist = hypot((lon - 8.5) / 5.5, (lat - 35.0) / 8.5)
        albedo += (1.0 - smoothstep(0.35, 1.1, caucDist)) * 0.10 * (0.5 + 0.5 * ridge)
        if lat < -26.0 {
            let southT = smoothstep(-26.0, -65.0, lat)
            albedo += southT * (0.06 + 0.08 * (ridge - 0.35))
        }

        var height = (1.0 - mare) * 0.48 + nMed * 0.28 + nFine * 0.22 + (1.0 - mare) * ridge * 0.16

        // Topographic craters (sculpt grazing relief along the terminator without fake painted rings)
        for cr in topoCraters {
            let dist = hypot(lon - cr.lon, lat - cr.lat)
            if dist < cr.radius * 1.6 {
                let rn = dist / cr.radius
                if rn < 0.85 {
                    let u = rn / 0.85
                    let bowl = 1.0 - u * u
                    height -= bowl * 0.30
                    albedo -= bowl * 0.035
                }
                let dr = rn - 0.96
                let rim = exp(-(dr * dr) / (2.0 * 0.20 * 0.20))
                height += rim * 0.18
            }
        }

        // Delicate powdery ray craters (Tycho, Copernicus, Kepler, Aristarchus, Proclus, Langrenus)
        for rc in rayCraters {
            let dl = lon - rc.lon
            let db = lat - rc.lat
            let dist = hypot(dl, db)
            if dist < rc.coreR * 2.5 {
                let u = dist / rc.coreR
                albedo += exp(-(u * u) * 1.1) * rc.coreBright
            }
            if dist > rc.coreR * 0.4 && dist < rc.rayLen {
                let ang = atan2(db, dl)
                let ray1 = max(0.0, sin(ang * 5.0 + rc.seed) * cos(ang * 3.0 - rc.seed * 0.7))
                let ray2 = max(0.0, sin(ang * 11.0 - rc.seed * 1.9))
                let rays = pow(ray1, 3.2) * 0.75 + pow(ray2, 5.0) * 0.35
                let fall = pow(1.0 - smoothstep(rc.coreR * 0.5, rc.rayLen, dist), 1.4)
                albedo += rays * fall * rc.rayStrength
            }
        }

        return (min(max(albedo, 0.22), 1.04), height)
    }

    private func renderLunarDisc(cycleFraction: Double) -> NSImage {
        let sizePx = 160
        let cx = Double(sizePx) * 0.5
        let cy = Double(sizePx) * 0.5
        let discR = Double(sizePx) * 0.45

        let phi = 2.0 * Double.pi * cycleFraction
        let lx = sin(phi)
        let lz = -cos(phi)
        let illum = 0.5 * (1.0 - cos(phi))

        // Mid-latitude Northern Hemisphere parallactic tilt (~±19° at crescent/quarter, upright at full)
        let tilt = 0.33 * sin(phi)
        let ct = cos(tilt)
        let st = sin(tilt)

        let total = sizePx * sizePx
        var albedoGrid = [Double](repeating: 0.0, count: total)
        var heightGrid = [Double](repeating: 0.0, count: total)
        var validGrid  = [Bool](repeating: false, count: total)
        var sxGrid     = [Double](repeating: 0.0, count: total)
        var syGrid     = [Double](repeating: 0.0, count: total)
        var szGrid     = [Double](repeating: 0.0, count: total)
        var edgeGrid   = [Double](repeating: 0.0, count: total)

        let radToDeg = 180.0 / Double.pi
        for iy in 0..<sizePx {
            let ny = (cy - (Double(iy) + 0.5)) / discR
            let row = iy * sizePx
            for ix in 0..<sizePx {
                let nx = ((Double(ix) + 0.5) - cx) / discR
                let r = hypot(nx, ny)
                if r > 1.0 + 1.5 / discR { continue }
                let rc = min(r, 0.9995)
                let scale = r > 1e-6 ? (rc / r) : 1.0
                let rx = nx * scale
                let ry = ny * scale
                let sx = rx * ct - ry * st
                let sy = rx * st + ry * ct
                let sz = sqrt(max(0.0, 1.0 - sx * sx - sy * sy))
                let lat = asin(min(max(sy, -1.0), 1.0)) * radToDeg
                let lon = atan2(sx, sz) * radToDeg
                let sample = Self.sampleLunarSurface(lon: lon, lat: lat)
                let idx = row + ix
                albedoGrid[idx] = sample.albedo
                heightGrid[idx] = sample.height
                validGrid[idx]  = true
                sxGrid[idx]     = sx
                syGrid[idx]     = sy
                szGrid[idx]     = sz
                edgeGrid[idx]   = min(max((1.0 - r) / (1.3 / discR), 0.0), 1.0)
            }
        }

        // Whisper-delicate translucent earthshine ("新月抱旧月") + crisp sliver lift for thin crescents
        let earthshineBase = 0.018 + 0.050 * pow(1.0 - illum, 1.75)
        let crescentSparkle = (illum < 0.22) ? (1.0 + 0.08 * (1.0 - illum / 0.22)) : 1.0

        var outBytes = [UInt8](repeating: 0, count: total * 4)
        for iy in 1..<(sizePx - 1) {
            let row = iy * sizePx
            let fy = Double(iy)
            for ix in 1..<(sizePx - 1) {
                let idx = row + ix
                if !validGrid[idx] { continue }
                let edgeA = edgeGrid[idx]
                if edgeA <= 0.001 { continue }

                let sx = sxGrid[idx]
                let sy = syGrid[idx]
                let sz = szGrid[idx]
                let alb = albedoGrid[idx]

                // Finite-difference crater bump normal confined smoothly to grazing terminator band
                let dhx = (heightGrid[idx + 1] - heightGrid[idx - 1]) * 0.5
                let dhy = (heightGrid[idx - sizePx] - heightGrid[idx + sizePx]) * 0.5
                let gx = dhx * ct - dhy * st
                let gy = dhx * st + dhy * ct
                let bumpK = 0.62
                var bx = sx - gx * bumpK
                var by = sy - gy * bumpK
                var bz = sz
                let blen = sqrt(bx * bx + by * by + bz * bz) + 1e-6
                bx /= blen; by /= blen; bz /= blen

                let ndotlMacro = sx * lx + sz * lz
                let ndotlBump  = bx * lx + bz * lz
                let reliefEnv = Self.smoothstep(-0.04, 0.06, ndotlMacro) * (1.0 - Self.smoothstep(0.10, 0.58, ndotlMacro))
                let ndotl = ndotlMacro + (ndotlBump - ndotlMacro) * (0.68 * reliefEnv)

                // Lommel-Seeliger lunar reflectance: luminous crisp sunlit outer limb + textured terminator
                let mu0 = max(0.0, ndotl)
                let mu  = max(0.14, sz)
                let ls  = (mu0 / (mu0 + 0.34 * mu)) * 1.16
                let termMask = Self.smoothstep(-0.035, 0.11, ndotl) * Self.smoothstep(-0.08, 0.03, ndotlMacro)
                let lit = min(1.0, ls) * termMask
                let limb = 0.90 + 0.10 * pow(sz, 0.30)

                // "清影" cool crystalline lunar silver highlands vs clear slate-indigo maria
                let tAlb = min(max((alb - 0.25) / 0.72, 0.0), 1.0)
                let tContrast = (tAlb * tAlb * (3.0 - 2.0 * tAlb)) * 0.45 + tAlb * 0.55
                let mr = 0.36 + 0.62 * tContrast
                let mg = 0.45 + 0.54 * tContrast
                let mb = 0.62 + 0.38 * tContrast

                let termCool = Self.smoothstep(0.0, 0.24, max(0.0, ndotlMacro))
                let litR = mr * (0.85 + 0.15 * termCool) * limb
                let litG = mg * (0.91 + 0.09 * termCool) * limb
                let litB = mb * (0.97 + 0.03 * termCool) * limb

                // Gossamer silver rim whisper on exact New Moon ("朔月微光")
                var rimHint = 0.0
                if illum < 0.025 {
                    let rimRing = Self.smoothstep(0.85, 0.98, hypot(sx, sy))
                    rimHint = rimRing * (1.0 - illum / 0.025) * 0.20
                }

                let esAlpha = earthshineBase * (0.48 + 0.52 * tContrast) + rimHint
                let esR = 0.55 + 0.18 * tContrast
                let esG = 0.66 + 0.17 * tContrast
                let esB = 0.86 + 0.10 * tContrast

                let sunA = min(1.0, termMask * (0.28 + 0.72 * min(1.0, ls * 1.12)))
                let outA = max(sunA, esAlpha) * edgeA
                if outA <= 0.001 { continue }

                let wSun = min(max(sunA / max(outA / edgeA, 1e-5), 0.0), 1.0)
                let boost = (0.93 + 0.12 * lit) * (1.0 + (crescentSparkle - 1.0) * wSun)
                let rCol = min(1.0, (litR * wSun + esR * (1.0 - wSun)) * boost)
                let gCol = min(1.0, (litG * wSun + esG * (1.0 - wSun)) * boost)
                let bCol = min(1.0, (litB * wSun + esB * (1.0 - wSun)) * boost)

                // Sub-LSB IGN dither + premultiplied RGBA write
                let n1 = 0.06711056 * Double(ix) + 0.00583715 * fy
                let f1 = n1 - floor(n1)
                let n2 = 52.9829189 * f1
                let ign = (n2 - floor(n2)) - 0.5

                let qa = min(max(Int((outA * 255.0 + ign * 0.75).rounded()), 0), 255)
                if qa == 0 { continue }
                let premulR = min(max(Int((rCol * outA * 255.0 + ign * 0.5).rounded()), 0), qa)
                let premulG = min(max(Int((gCol * outA * 255.0 + ign * 0.5).rounded()), 0), qa)
                let premulB = min(max(Int((bCol * outA * 255.0 + ign * 0.5).rounded()), 0), qa)

                let byteOffset = idx * 4
                outBytes[byteOffset + 0] = UInt8(premulR)
                outBytes[byteOffset + 1] = UInt8(premulG)
                outBytes[byteOffset + 2] = UInt8(premulB)
                outBytes[byteOffset + 3] = UInt8(qa)
            }
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        let data = Data(outBytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let cgImg = CGImage(
                width: sizePx,
                height: sizePx,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: sizePx * 4,
                space: cs,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            return NSImage(size: NSSize(width: 80, height: 80))
        }
        return NSImage(cgImage: cgImg, size: NSSize(width: 80, height: 80))
    }
}

/// Computes the moon's unobstructed sky position driven directly by real lunar phase ("上上上西西，下下下东东"):
/// - Waxing (`0 < phase < 0.5`): western (right) sky, ascending toward high culmination
/// - Full (`phase = 0.5`): highest culmination (centered over open-crown peaks like Mt. Fuji / Tsho Shurima / Tall Cards,
///   or cleanly crowning the high sky beside steep central spires like Meili / Gongga / Zhudong Co)
/// - Waning (`0.5 < phase < 1.0`): eastern (left) sky, descending toward pre-dawn horizon
/// Always clears both `HeroTypographyOverlay` and the active peak's exact skyline ridge.
private func lunarSkyPosition(
    lunar: LunarPhaseState,
    style: WidgetStyleMix,
    size: CGSize,
    moonRadius: CGFloat
) -> CGPoint {
    let w = max(1.0, Double(size.width))
    let h = max(1.0, Double(size.height))
    let rx = Double(moonRadius) / w
    let ry = Double(moonRadius) / h
    let shape = style.frameShape

    let profile = FamousPeakGeometryCatalog.profile(for: style.peak)
    let photoYPush: Double
    if style.renderStyle == .cinematicPhoto || style.renderStyle == .thangka || style.renderStyle == .ukiyoE {
        let metaTop = MountainAssetRegistry.shared.assets(for: style.peak).peakTopNormalized
        photoYPush = (shape == .tallCard) ? 0.14 : (metaTop < 0.275 ? 0.08 : 0.0)
    } else {
        photoYPush = 0.0
    }

    let subBottom: Double = (shape == .circle) ? 0.322 : (shape == .tallCard ? 0.278 : 0.300)
    let textHalfW: Double = (shape == .tallCard ? 0.215 : 0.205) + rx * 1.15

    let centerRidge = profile.minRidgeY(fromX: 0.50 - rx * 1.4, toX: 0.50 + rx * 1.4) + photoYPush
    let gapTop = subBottom + ry * 1.20
    let gapBot = centerRidge - ry * 1.25
    let canCulminateCenter = (gapBot >= gapTop)

    // u = +1 at New Moon (West / Right) -> 0 at Full Moon (South / High) -> -1 at New Moon (East / Left)
    let u = 1.0 - 2.0 * lunar.cycleFraction
    let alt = cos(u * Double.pi * 0.5)

    var xNorm: Double
    var yNorm: Double

    if canCulminateCenter {
        xNorm = 0.50 + 0.34 * sin(u * Double.pi * 0.5)
        let yCenter = min(max(gapTop + (gapBot - gapTop) * 0.42, gapTop), gapBot)
        let yHorizon = min(0.415, yCenter + 0.065)
        yNorm = yHorizon - (yHorizon - yCenter) * pow(max(0.0, alt), 0.85)
    } else {
        let side: Double = (u >= 0.0) ? 1.0 : -1.0
        let au = abs(u)
        let xHigh = 0.50 + side * max(textHalfW + 0.012, 0.245)
        let xLow  = 0.50 + side * (shape != .tallCard ? 0.340 : 0.355)
        xNorm = xHigh + (xLow - xHigh) * pow(au, 0.82)
        let yHigh: Double = (shape == .circle) ? 0.222 : (shape == .squircle ? 0.185 : 0.175)
        let yLow = 0.365
        yNorm = yHigh + (yLow - yHigh) * pow(au, 1.08)
    }

    // Clamp cleanly above this peak's actual local ridge (e.g. Everest East right summit on Zhudong Co)
    let localRidge = profile.minRidgeY(fromX: xNorm - rx * 1.1, toX: xNorm + rx * 1.1) + photoYPush
    let maxY = localRidge - ry * 1.35
    if yNorm > maxY {
        yNorm = max(shape == .circle ? 0.215 : 0.165, maxY)
    }

    // Keep comfortably inside circular frame boundary
    if shape == .circle {
        let dx = xNorm - 0.5
        let dy = yNorm - 0.5
        let dist = hypot(dx, dy)
        let maxR = 0.50 - max(rx, ry) * 1.55 - 0.025
        if dist > maxR && dist > 1e-6 {
            xNorm = 0.5 + dx * (maxR / dist)
            yNorm = 0.5 + dy * (maxR / dist)
        }
    }

    return CGPoint(x: size.width * xNorm, y: size.height * yNorm)
}

/// Renders the real astronomical phase textured moon with restrained cool-silver atmospheric "清辉" halo
/// and Retina-cached nearside lunar surface detail.
private func drawRealPhaseMoon(
    ctx: inout GraphicsContext,
    lunar: LunarPhaseState,
    center: CGPoint,
    radius: CGFloat,
    opacity: Double,
    haloScale: Double = 1.0
) {
    guard opacity > 0.01 else { return }
    let illum = lunar.illumination
    let phi = 2.0 * Double.pi * lunar.cycleFraction

    // 1. Restrained, clear cool-silver atmospheric lunar halo biased gently toward the sunlit limb
    let haloBiasX = CGFloat(sin(phi)) * radius * 0.20
    let haloBiasY = CGFloat(abs(sin(phi))) * radius * 0.08
    let haloCenter = CGPoint(x: center.x + haloBiasX, y: center.y + haloBiasY)
    let haloStrength = (0.28 + 0.72 * pow(illum, 0.72)) * opacity * haloScale

    let outerHaloR = radius * (2.6 + 1.0 * CGFloat(illum))
    let outerHaloRect = CGRect(x: haloCenter.x - outerHaloR, y: haloCenter.y - outerHaloR, width: outerHaloR * 2, height: outerHaloR * 2)
    ctx.fill(
        Path(ellipseIn: outerHaloRect),
        with: .radialGradient(
            Gradient(stops: [
                .init(color: Color(red: 0.78, green: 0.88, blue: 1.00).opacity(0.11 * haloStrength), location: 0.00),
                .init(color: Color(red: 0.72, green: 0.84, blue: 0.99).opacity(0.048 * haloStrength), location: 0.34),
                .init(color: Color(red: 0.66, green: 0.79, blue: 0.96).opacity(0.012 * haloStrength), location: 0.68),
                .init(color: .clear, location: 1.00)
            ]),
            center: haloCenter,
            startRadius: 0,
            endRadius: outerHaloR
        )
    )

    let innerHaloR = radius * 1.52
    let innerHaloRect = CGRect(x: haloCenter.x - innerHaloR, y: haloCenter.y - innerHaloR, width: innerHaloR * 2, height: innerHaloR * 2)
    ctx.fill(
        Path(ellipseIn: innerHaloRect),
        with: .radialGradient(
            Gradient(stops: [
                .init(color: Color(red: 0.95, green: 0.97, blue: 1.00).opacity(0.15 * haloStrength), location: 0.00),
                .init(color: Color(red: 0.86, green: 0.92, blue: 1.00).opacity(0.045 * haloStrength), location: 0.56),
                .init(color: .clear, location: 1.00)
            ]),
            center: haloCenter,
            startRadius: 0,
            endRadius: innerHaloR
        )
    )

    // 2. High-DPI cached 3D lunar disc (discR = 0.45 * imageWidth -> draw rect = radius / 0.45 * 2)
    let drawHalf = radius / 0.45
    let drawRect = CGRect(x: center.x - drawHalf, y: center.y - drawHalf, width: drawHalf * 2, height: drawHalf * 2)
    let discImg = RealisticLunarDiscCache.shared.discImage(for: lunar)
    var moonCtx = ctx
    moonCtx.opacity = opacity
    let resolved = moonCtx.resolve(Image(nsImage: discImg))
    moonCtx.draw(resolved, in: drawRect)
}

