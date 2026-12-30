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
// × 8 Render Styles (Cinematic Photo / Monet × Liquid Glass / Pure Liquid Glass / Tibetan Thangka / Ukiyo-e / Chinese Ink-Wash / Song Gongbi / Prism Monet Colored Glass)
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
        let shadowStrength: Double = (widget.style.renderStyle == .liquidGlass || widget.style.renderStyle == .easternShanShui || widget.style.renderStyle == .monetPrism) ? 0.76 : 1.0
        let hitShape = CardHitShape(isCircle: widget.style.frameShape == .circle, cornerRadius: shadowCornerRadius)

        renderCard(widget: widget)
            .frame(width: size.width, height: size.height)
            .contentShape(hitShape)
            .onTapGesture {
                hub.toggleExpanded(for: widgetId)
            }
            .overlay(updatePromptOverlay(widget: widget))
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

    @ViewBuilder
    private func updatePromptOverlay(widget: WidgetInstanceConfig) -> some View {
        let shouldShow = (staticPhase == nil)
            && hub.updater.shouldShowWidgetPrompt
        Group {
            if shouldShow {
                let tel = hub.telemetry(for: widgetId)
                let frac = (tel.driveState == .signalLost) ? 0.0 : hub.heroFraction(for: widgetId)
                let tokens = MountainSkinTokens(style: widget.style, daylight: frac)
                VStack {
                    Spacer()
                    WidgetUpdateGlassButton(
                        updater: hub.updater,
                        widgetId: widgetId,
                        accentColor: tokens.primaryAccent,
                        highlightColor: tokens.brightHighlight,
                        onTapUpdate: {
                            hub.updater.startSilentWidgetUpdate(fromWidgetId: widgetId) {
                                hub.openUpdateSheet()
                            }
                        }
                    )
                    .offset(y: widget.style.frameShape == .tallCard ? 4 : 6)
                    Spacer()
                }
                .transition(.scale(scale: 0.90).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.22), value: shouldShow)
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
            case .liquidGlass, .thangka, .ukiyoE, .inkWash, .gongbi, .easternShanShui, .monetPrism:
                return fraction > 0.005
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

            // 2. Mountain Mask + Sunlight Fill Layer (Photo / Monet × Liquid Glass / Pure Liquid Glass / Thangka / Ukiyo-e / Ink-Wash / Song Gongbi / Prism Monet!)
            if widget.style.renderStyle == .cinematicPhoto {
                PhotorealisticMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            } else if widget.style.renderStyle == .easternShanShui {
                MonetGlassMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    glassOpacity: tokens.glassDensity,
                    glassRefraction: tokens.glassRefraction,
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
            } else if widget.style.renderStyle == .inkWash {
                InkWashMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            } else if widget.style.renderStyle == .gongbi {
                GongbiMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    phase: phase
                )
            } else if widget.style.renderStyle == .monetPrism {
                MonetPrismGlassMountainLayer(
                    style: widget.style,
                    fraction: frac,
                    glassOpacity: tokens.glassDensity,
                    glassRefraction: tokens.glassRefraction,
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
        let usesGlass = tokens.usesGlassSurface
        let isThangka = tokens.isThangka
        let isUkiyoE = tokens.isUkiyoE
        let isInkWash = tokens.isInkWash
        let isGongbi = tokens.isGongbi
        let thangkaGold = Color(red: 0.94, green: 0.78, blue: 0.38)
        let thangkaOuterCols: [Color] = [
            thangkaGold.opacity(0.75),
            Color(red: 0.72, green: 0.48, blue: 0.18).opacity(0.45),
            thangkaGold.opacity(0.72)
        ]
        // Sheer, translucent ("通透") luminous hairline rims for Ukiyo-e, Ink-Wash & Gongbi
        let ukiyoEOuterCols: [Color] = [
            Color(red: 0.96, green: 0.93, blue: 0.86).opacity(0.34),
            Color.white.opacity(0.08),
            tokens.primaryAccent.opacity(frac < 0.08 ? 0.24 : 0.30),
            Color(red: 0.62, green: 0.78, blue: 0.92).opacity(0.14)
        ]
        let inkWashOuterCols: [Color] = [
            Color(red: 0.96, green: 0.95, blue: 0.91).opacity(0.32),
            Color.white.opacity(0.08),
            Color(red: 0.82, green: 0.84, blue: 0.85).opacity(0.18),
            Color.white.opacity(0.10)
        ]
        let gongbiOuterCols: [Color] = [
            Color(red: 0.94, green: 0.84, blue: 0.56).opacity(0.42),
            Color.white.opacity(0.10),
            Color(red: 0.34, green: 0.68, blue: 0.64).opacity(0.28),
            Color(red: 0.94, green: 0.84, blue: 0.56).opacity(0.20)
        ]
        let innerBorderCols: [Color] = isThangka
            ? [thangkaGold.opacity(0.38), thangkaGold.opacity(0.32)]
            : [Color.clear]
        let innerBorderW: CGFloat = isThangka ? 0.70 : 0.0
        let innerBorderInset: CGFloat = 4.5
        let customOuterCols: [Color]? = {
            if isThangka { return thangkaOuterCols }
            if isUkiyoE { return ukiyoEOuterCols }
            if isInkWash { return inkWashOuterCols }
            if isGongbi { return gongbiOuterCols }
            return nil
        }()
        let isSheerArtRim = isUkiyoE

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

        if usesGlass {
            // Native macOS 26/27 Liquid Glass composition (shared by C Pure Liquid Glass & B Monet × Liquid Glass):
            // Keep NSGlassEffectView UNCLIPPED in `.background` so WindowServer renders its full continuous-curve
            // edge refraction & native bezel, clip inner artwork/sky/text layers, overlay Retina @2x analytical SDF
            // thick-glass celestial edge reflection & Cauchy prismatic caustics (Sun & Moon), and finish with the
            // refraction-responsive analytical SDF optical rim shared by ExpandedMountainHUDView.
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
                    .opacity(tokens.isMonetPrism ? 0.96 : (tokens.isMonet ? 0.88 : 1.0))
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
                    intensityScale: (widget.style.celestialStyle == .sunAndMoon)
                        ? (tokens.isMonetPrism ? 0.92 : (tokens.isMonet ? 0.72 : 0.45))
                        : (tokens.isMonetPrism ? 1.15 : 1.0)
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
                                colors: customOuterCols
                                    ?? [Color.white.opacity(0.32), Color.white.opacity(0.10), tokens.primaryAccent.opacity(frac < 0.05 ? 0.34 : 0.55), Color.white.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? 1.8 : (isSheerArtRim ? 1.10 : (isGongbi ? 1.20 : (isInkWash ? 1.05 : 2.1)))
                        )
                    )
                    .overlay(
                        Circle()
                            .inset(by: innerBorderInset)
                            .strokeBorder(
                                LinearGradient(
                                    colors: innerBorderCols,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: innerBorderW
                            )
                    )

            case .squircle:
                let rr = RoundedRectangle(cornerRadius: 40, style: .continuous)
                foregroundContent
                    .clipShape(rr)
                    .overlay(
                        rr.strokeBorder(
                            LinearGradient(
                                colors: customOuterCols
                                    ?? [Color.white.opacity(0.36), Color.white.opacity(0.10), tokens.primaryAccent.opacity(0.24), Color.white.opacity(0.14)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? 1.6 : (isSheerArtRim ? 1.05 : (isGongbi ? 1.15 : (isInkWash ? 1.00 : 1.25)))
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: max(12, 40 - innerBorderInset), style: .continuous)
                            .inset(by: innerBorderInset)
                            .strokeBorder(
                                LinearGradient(
                                    colors: innerBorderCols,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: innerBorderW
                            )
                    )

            case .tallCard:
                let rr = RoundedRectangle(cornerRadius: 32, style: .continuous)
                foregroundContent
                    .clipShape(rr)
                    .overlay(
                        rr.strokeBorder(
                            LinearGradient(
                                colors: customOuterCols
                                    ?? [Color.white.opacity(0.26), Color.white.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isThangka ? 1.6 : (isSheerArtRim ? 0.95 : (isGongbi ? 1.05 : (isInkWash ? 0.90 : 0.95)))
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: max(12, 32 - innerBorderInset), style: .continuous)
                            .inset(by: innerBorderInset)
                            .strokeBorder(
                                LinearGradient(
                                    colors: innerBorderCols,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: innerBorderW
                            )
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

                // Warm alpenglow aura behind summit when balance > 35% (Thangka draws its own refined concentric gold halo)
                if fraction > 0.35 && !tokens.isThangka {
                    let baseAura = min(1.0, (fraction - 0.35) / 0.65)
                    let auraAlpha = baseAura * (tokens.isInkWash ? 0.22 : (tokens.isMonetPrism ? 0.44 : 0.62))
                    let center = CGPoint(x: size.width * (tokens.isPinkAlpenglow ? 0.49 : 0.50), y: size.height * 0.50)
                    let auraColors: [Color] = tokens.isInkWash
                        ? (tokens.isPinkAlpenglow
                            ? [
                                Color(red: 0.99, green: 0.92, blue: 0.88).opacity(auraAlpha),
                                Color(red: 0.94, green: 0.76, blue: 0.74).opacity(auraAlpha * 0.40),
                                .clear
                            ]
                            : [
                                Color(red: 0.99, green: 0.95, blue: 0.85).opacity(auraAlpha),
                                Color(red: 0.94, green: 0.85, blue: 0.68).opacity(auraAlpha * 0.36),
                                .clear
                            ])
                        : (tokens.isPinkAlpenglow
                            ? [
                                Color(red: 1.0, green: 0.84, blue: 0.78).opacity(auraAlpha),
                                Color(red: 0.98, green: 0.56, blue: 0.66).opacity(auraAlpha * 0.38),
                                .clear
                            ]
                            : [
                                Color(red: 1.0, green: 0.89, blue: 0.62).opacity(auraAlpha),
                                Color(red: 1.0, green: 0.68, blue: 0.30).opacity(auraAlpha * 0.32),
                                .clear
                            ])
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
                    if tokens.isMonet {
                        // Subtle translucent glass-volume light diffusion behind Monet's sky (unifies with thick beveled glass rim!)
                        ctx.drawLayer { pourLayer in
                            pourLayer.opacity = tokens.isMonetPrism ? 0.66 : 0.44
                            drawLiquidGlassCelestialLightPour(
                                ctx: &pourLayer,
                                size: size,
                                fraction: fraction,
                                lunar: lunarState,
                                frameShape: style.frameShape,
                                glassOpacity: tokens.glassDensity,
                                isPink: tokens.isPinkAlpenglow,
                                phase: phase
                            )
                        }
                    }
                    // Luminous Rising Alpine Sun behind summit when >55% (Thangka uses its serene 3-ring golden halo instead)
                    if fraction > 0.55 && !tokens.isThangka {
                        let sunScale: Double = tokens.isInkWash ? 0.42 : (tokens.isMonet ? 0.66 : ((tokens.isUkiyoE || tokens.isGongbi) ? 0.56 : 1.0))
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

// MARK: - Layer 2C: Pure Liquid Glass — Clean Vibrant Carved-Glass Main Lines ("纯液态玻璃 · 主山脊刻痕" — All 11 Famous Peaks!)
// Preserves the beloved 5-pass multi-blend-mode carved-glass depth directly on live NSGlassEffectView (zero opaque glaze!),
// while stripping away all cluttered internal ribs, horizontal lake ripples, wireframe tree outlines & jagged low-poly facets.
// Uses each peak's authentic, peak-preserving smooth alpine skyline + at most 1 single graceful curved primary summit spine
// with aspect-preserving framing across Tall Card, Circle, and Squircle layouts:
//   1. .plusDarker  (Linear Burn)  — Deep rear parallax shadow, thick-glass bevel trough & crisp V-groove cut
//   2. .overlay     (Contrast)     — Ultra-sheer translucent glass interior whisper & beveled contour relief
//   3. .colorDodge  (Caustic Lens) — Edge-lit internal refraction, Cauchy prism dispersion & focused caustic crest
//   4. .plusLighter (Light Vibrant)— Luminous front specular hairline, recessed inner wall & micro-Fresnel catch
//   5. .normal      (Whisper)      — Delicate chroma/hairline anchor guaranteeing legibility on pure #000 and #FFF

private func liquidGlassVerticalShift(peakTopNormalized: Double, frameShape: FrameShapeStyle) -> Double {
    let targetMinTop: Double
    let maxShift: Double
    switch frameShape {
    case .tallCard:
        targetMinTop = 0.425
        maxShift = 0.18
    case .circle:
        targetMinTop = 0.395
        maxShift = 0.15
    case .squircle:
        targetMinTop = 0.375
        maxShift = 0.14
    }
    return min(maxShift, max(0.0, targetMinTop - peakTopNormalized))
}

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
            let mainline = FamousPeakGeometryCatalog.glassMainline(for: style.peak)
            let g = min(max(glassOpacity, 0.00), 1.00)
            let rNorm = min(max(glassRefraction, 0.00), 1.00)
            let rBoost = 0.74 + 0.42 * rNorm
            let isPink = style.peak.isPinkAlpenglow
            host.vibrantPassCanvas(pass, mainline: mainline, g: g, rNorm: rNorm, rBoost: rBoost, isPink: isPink)
        }
    }

    private struct DepthCurveEntry {
        let kind: GlassDepthCurve.Kind
        let weight: Double
        let frontPath: Path
        let frontPts: [CGPoint]
        let shadowPath: Path
        let shadowPts: [CGPoint]
        let midPath: Path
        let midPts: [CGPoint]
        let innerPath: Path
        let innerPts: [CGPoint]
        let veilPath: Path?
        let veilPts: [CGPoint]?
    }

    private struct TraceGeometry {
        let rect: CGRect
        let size: CGSize
        let effectivePeakTop: Double
        let mountainPath: Path
        let skylinePath: Path
        let skyShadowPath: Path
        let skyMidPath: Path
        let skyInnerPath: Path
        let skyWarmDispPath: Path?
        let skyCoolDispPath: Path?
        let depthSpines: [DepthCurveEntry]
        let mirrorEchoPath: Path?
        let mirrorEchoY: CGFloat
        let wallDepth: CGFloat
        let ribDepth: CGFloat
        let warmStops: [Gradient.Stop]
        let coolStops: [Gradient.Stop]
    }

    var body: some View {
        let mainline = FamousPeakGeometryCatalog.glassMainline(for: style.peak)
        let g = min(max(glassOpacity, 0.00), 1.00)
        let rNorm = min(max(glassRefraction, 0.00), 1.00)
        let rBoost = 0.74 + 0.42 * rNorm
        let isPink = style.peak.isPinkAlpenglow

        ZStack {
            // 1. Dark Vibrancy (Linear Burn): carved glass thickness trough & rear depth shadow (static wrt `phase`)
            StaticPassView(pass: .darkDepth, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
                .blendMode(.plusDarker)

            // 2. Contrast Vibrancy (Overlay): sheer translucent glass interior & beveled contour (static wrt `phase`)
            StaticPassView(pass: .contrastRelief, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
                .blendMode(.overlay)

            // 3. Refractive Caustic Focus (Color Dodge): the ONLY pass with live ambient shimmer (`phase`)
            vibrantPassCanvas(.causticDodge, mainline: mainline, g: g, rNorm: rNorm, rBoost: rBoost, isPink: isPink)
                .blendMode(.colorDodge)

            // 4. Light Vibrancy (Linear Dodge / Plus Lighter): razor front specular & micro-Fresnel (static wrt `phase`)
            StaticPassView(pass: .specularVibrant, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
                .blendMode(.plusLighter)

            // 5. Whisper Chroma Anchor (Normal): subtle golden/silver quota cue & hairline anchor (static wrt `phase`)
            StaticPassView(pass: .chromaAnchor, style: style, fraction: fraction, glassOpacity: g, glassRefraction: rNorm)
                .equatable()
        }
        .allowsHitTesting(false)
    }

    private func vibrantPassCanvas(
        _ pass: VibrantPass,
        mainline: GlassMainlineProfile,
        g: Double,
        rNorm: Double,
        rBoost: Double,
        isPink: Bool
    ) -> some View {
        Canvas { ctx, size in
            let geom = buildGeometry(mainline: mainline, size: size, rNorm: rNorm)
            switch pass {
            case .darkDepth:
                drawDarkDepthPass(ctx: &ctx, geom: geom, g: g, rNorm: rNorm, isPink: isPink)
            case .contrastRelief:
                drawContrastReliefPass(ctx: &ctx, geom: geom, g: g, rBoost: rBoost, isPink: isPink)
            case .causticDodge:
                drawCausticDodgePass(ctx: &ctx, geom: geom, g: g, rNorm: rNorm, rBoost: rBoost, isPink: isPink)
            case .specularVibrant:
                drawSpecularVibrantPass(ctx: &ctx, geom: geom, isPink: isPink)
            case .chromaAnchor:
                drawChromaAnchorPass(ctx: &ctx, geom: geom, g: g, rBoost: rBoost, isPink: isPink)
            }
        }
    }

    private func buildGeometry(mainline: GlassMainlineProfile, size: CGSize, rNorm: Double) -> TraceGeometry {
        let rect = CGRect(origin: .zero, size: size)
        let yPush = liquidGlassVerticalShift(peakTopNormalized: mainline.visiblePeakTop, frameShape: style.frameShape)
        let effectivePeakTop = min(0.65, mainline.visiblePeakTop + yPush)

        // Exact aspect-preserving square-to-card .fill mapping (zero stretching on Tall Card / Circle / Squircle!)
        let fillSide = max(size.width, size.height)
        let ox = (size.width - fillSide) * 0.5
        let oy = (size.height - fillSide) * 0.5 + size.height * CGFloat(yPush)

        func mapPt(_ pt: (Double, Double)) -> CGPoint {
            CGPoint(x: ox + CGFloat(pt.0) * fillSide, y: oy + CGFloat(pt.1) * fillSide)
        }

        let controlSkyPts = mainline.skyline.map(mapPt)
        let skylinePts = subdivideQuadSmooth(controlSkyPts, subdivisions: 4)
        let skylinePath = polylinePath(skylinePts)

        var mountainPath = Path()
        if let first = skylinePts.first, let last = skylinePts.last {
            mountainPath.move(to: CGPoint(x: -16, y: size.height + 16))
            mountainPath.addLine(to: CGPoint(x: -16, y: first.y))
            for pt in skylinePts {
                mountainPath.addLine(to: pt)
            }
            mountainPath.addLine(to: CGPoint(x: size.width + 16, y: last.y))
            mountainPath.addLine(to: CGPoint(x: size.width + 16, y: size.height + 16))
            mountainPath.closeSubpath()
        }

        let minDim = Double(min(size.width, size.height))
        let sizeScale = min(1.05, max(0.72, minDim / 172.0))
        let wallDepth = CGFloat((2.5 + 2.3 * rNorm) * sizeScale)
        let ribDepth = wallDepth * 0.54

        let skyShadowPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth * 1.18))
        let skyMidPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth * 0.48))
        let skyInnerPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth))

        let skyWarmDispPath: Path?
        let skyCoolDispPath: Path?
        if rNorm > 0.08 {
            let dispSpread = CGFloat((0.46 + 0.42 * rNorm) * sizeScale)
            skyWarmDispPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: max(0.8, wallDepth - dispSpread)))
            skyCoolDispPath = polylinePath(offsetSkylinePoints(skylinePts, inwardDepth: wallDepth + dispSpread * 1.15))
        } else {
            skyWarmDispPath = nil
            skyCoolDispPath = nil
        }

        var depthSpines: [DepthCurveEntry] = []
        depthSpines.reserveCapacity(mainline.depthCurves.count)
        let layerVeilDepth = max(4.2, wallDepth * 1.40)
        for curve in mainline.depthCurves {
            let p0 = mapPt(curve.p0)
            let p1 = mapPt(curve.control)
            let p2 = mapPt(curve.p2)
            let spPts = sampleQuadraticBezier(p0: p0, control: p1, p2: p2, steps: 20)
            let cDepth = ribDepth * CGFloat(0.68 + 0.42 * curve.weight)
            let shPts = offsetDepthCurvePoints(spPts, depth: cDepth * 1.18, kind: curve.kind)
            let midPts = offsetDepthCurvePoints(spPts, depth: cDepth * 0.48, kind: curve.kind)
            let inPts = offsetDepthCurvePoints(spPts, depth: cDepth, kind: curve.kind)
            let veilPath: Path?
            let veilPts: [CGPoint]?
            if curve.kind == .layer {
                let vPts = offsetDepthCurvePoints(spPts, depth: layerVeilDepth, kind: .layer)
                veilPath = polylinePath(vPts)
                veilPts = vPts
            } else {
                veilPath = nil
                veilPts = nil
            }
            depthSpines.append(DepthCurveEntry(
                kind: curve.kind,
                weight: curve.weight,
                frontPath: polylinePath(spPts),
                frontPts: spPts,
                shadowPath: polylinePath(shPts),
                shadowPts: shPts,
                midPath: polylinePath(midPts),
                midPts: midPts,
                innerPath: polylinePath(inPts),
                innerPts: inPts,
                veilPath: veilPath,
                veilPts: veilPts
            ))
        }

        let mirrorEchoPath: Path?
        let mirrorEchoY: CGFloat
        if let shoreNorm = mainline.mirrorShoreNorm {
            let shoreY = oy + CGFloat(shoreNorm) * fillSide
            let reflectedPts: [CGPoint] = skylinePts.map { pt in
                let h = max(0, shoreY - pt.y)
                return CGPoint(x: pt.x, y: shoreY + h * 0.72)
            }
            mirrorEchoPath = polylinePath(reflectedPts)
            mirrorEchoY = shoreY + CGFloat(max(0.08, shoreNorm - mainline.visiblePeakTop)) * fillSide * 0.42
        } else {
            mirrorEchoPath = nil
            mirrorEchoY = size.height * 0.78
        }

        // Smooth unified top-to-bottom quota dissolve across the etched glass mountain (zero lake stripe!)
        let warmStops = alpenglowMaskStops(
            fraction: fraction,
            effectivePeakTop: effectivePeakTop,
            isMirrorLake: false,
            shoreNorm: 0.92,
            snowBaseNorm: 0.92,
            reflBottomNorm: nil,
            inverted: false
        )
        let coolStops = alpenglowMaskStops(
            fraction: fraction,
            effectivePeakTop: effectivePeakTop,
            isMirrorLake: false,
            shoreNorm: 0.92,
            snowBaseNorm: 0.92,
            reflBottomNorm: nil,
            inverted: true
        )

        return TraceGeometry(
            rect: rect,
            size: size,
            effectivePeakTop: effectivePeakTop,
            mountainPath: mountainPath,
            skylinePath: skylinePath,
            skyShadowPath: skyShadowPath,
            skyMidPath: skyMidPath,
            skyInnerPath: skyInnerPath,
            skyWarmDispPath: skyWarmDispPath,
            skyCoolDispPath: skyCoolDispPath,
            depthSpines: depthSpines,
            mirrorEchoPath: mirrorEchoPath,
            mirrorEchoY: mirrorEchoY,
            wallDepth: wallDepth,
            ribDepth: ribDepth,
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
        geom: TraceGeometry,
        g: Double,
        rNorm: Double,
        isPink: Bool
    ) {
        if style.emptyStyle == .obsidianVoid {
            ctx.drawLayer { body in
                body.clip(to: geom.mountainPath)
                body.fill(
                    Path(geom.rect),
                    with: .color(Color(red: 0.03, green: 0.06, blue: 0.14).opacity(0.14 + 0.16 * g))
                )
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
                    with: skylineShading(grooveCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.08, crownAlpha: 0.22),
                    style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                )
                for sp in geom.depthSpines {
                    let lw = CGFloat(0.95 + 0.65 * sp.weight)
                    dCtx.stroke(
                        sp.shadowPath,
                        with: depthCurveShading(grooveCol, pts: sp.shadowPts, kind: sp.kind, peakAlpha: 0.16 * sp.weight),
                        style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // 1A-Layer. Soft downward receding depth shadow veil beneath overlapping foreground terrain ridges
            var layerVeil = layer
            layerVeil.clip(to: geom.mountainPath)
            layerVeil.addFilter(.blur(radius: 4.2))
            layerVeil.drawLayer { vCtx in
                let veilWidth = max(4.8, geom.wallDepth * 1.95)
                for sp in geom.depthSpines {
                    guard let vPath = sp.veilPath, let vPts = sp.veilPts else { continue }
                    vCtx.stroke(
                        vPath,
                        with: depthCurveShading(grooveCol, pts: vPts, kind: .layer, peakAlpha: 0.105 * sp.weight),
                        style: StrokeStyle(lineWidth: veilWidth, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // 1B. Thick-glass refractive bevel wall trough
            var troughCtx = layer
            troughCtx.clip(to: geom.mountainPath)
            troughCtx.addFilter(.blur(radius: 0.85))
            troughCtx.drawLayer { tCtx in
                let wallAlpha = (isWarm ? 0.19 : 0.17) + 0.08 * rNorm
                tCtx.stroke(
                    geom.skyMidPath,
                    with: skylineShading(grooveCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.09, crownAlpha: wallAlpha),
                    style: StrokeStyle(lineWidth: max(2.1, geom.wallDepth * 0.80), lineCap: .round, lineJoin: .round)
                )
                let ribWallBase: Double = (isWarm ? 0.15 : 0.13) + 0.05 * rNorm
                for sp in geom.depthSpines {
                    let lw = max(0.85, geom.ribDepth * CGFloat(0.46 + 0.30 * sp.weight))
                    tCtx.stroke(
                        sp.midPath,
                        with: depthCurveShading(grooveCol, pts: sp.midPts, kind: sp.kind, peakAlpha: ribWallBase * sp.weight),
                        style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // 1C. Crisp front V-groove cut edge (+0.44pt, +0.60pt)
            var vCutCtx = layer
            vCutCtx.translateBy(x: 0.44, y: 0.60)
            vCutCtx.stroke(
                geom.skylinePath,
                with: skylineShading(grooveCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.13, crownAlpha: isWarm ? 0.30 : 0.28),
                style: StrokeStyle(lineWidth: 1.08, lineCap: .round, lineJoin: .round)
            )
            var clippedVCut = layer
            clippedVCut.clip(to: geom.mountainPath)
            clippedVCut.translateBy(x: 0.44, y: 0.60)
            for sp in geom.depthSpines {
                let lw = CGFloat(0.52 + 0.30 * sp.weight)
                clippedVCut.stroke(
                    sp.frontPath,
                    with: depthCurveShading(grooveCol, pts: sp.frontPts, kind: sp.kind, peakAlpha: 0.21 * sp.weight),
                    style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    // MARK: Pass 2 — Contrast Vibrancy (.overlay)
    private func drawContrastReliefPass(
        ctx: inout GraphicsContext,
        geom: TraceGeometry,
        g: Double,
        rBoost: Double,
        isPink: Bool
    ) {
        // 2A. Ultra-sheer pure Liquid Glass frosted mountain veil (zero busy polygon patchwork, zero opaque glaze!)
        if style.emptyStyle == .frostedSnow {
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                let frostScale = 0.60 + 0.40 * g
                let frostTint = isPink
                    ? Color(red: 0.96, green: 0.92, blue: 0.99)
                    : Color(red: 0.92, green: 0.96, blue: 1.00)
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: frostTint.opacity(0.088 * frostScale), location: max(0.0, geom.effectivePeakTop - 0.04)),
                            .init(color: frostTint.opacity(0.062 * frostScale), location: 0.66),
                            .init(color: frostTint.opacity(0.022 * frostScale), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }

        // 2B. Sunlit golden / lotus-pink sheer vibrant alpenglow volume inside the glass silhouette
        if fraction > 0.005 {
            let isHollow = (style.emptyStyle == .hollowWire)
            let causticScale = (isHollow ? (0.28 + 0.14 * g) : (0.60 + 0.40 * g)) * rBoost
            let warmGlowCol = isPink
                ? Color(red: 1.00, green: 0.82, blue: 0.86)
                : Color(red: 1.00, green: 0.86, blue: 0.52)
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: warmGlowCol.opacity(0.145 * causticScale), location: max(0.0, geom.effectivePeakTop - 0.04)),
                            .init(color: warmGlowCol.opacity(0.095 * causticScale), location: 0.68),
                            .init(color: warmGlowCol.opacity(0.028 * causticScale), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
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

        // 2C. Vibrant beveled skyline & 3D structural depth curves recessed inner-wall contrast sheen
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
                    with: skylineShading(ovCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.08, crownAlpha: isWarm ? 0.20 : 0.16),
                    style: StrokeStyle(lineWidth: 1.15, lineCap: .round, lineJoin: .round)
                )
                let innerRibBase: Double = isWarm ? 0.15 : 0.12
                for sp in geom.depthSpines {
                    let lw = CGFloat(0.52 + 0.28 * sp.weight)
                    iCtx.stroke(
                        sp.innerPath,
                        with: depthCurveShading(ovCol, pts: sp.innerPts, kind: sp.kind, peakAlpha: innerRibBase * sp.weight),
                        style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            var frontOv = layer
            frontOv.translateBy(x: -0.20, y: -0.28)
            frontOv.stroke(
                geom.skylinePath,
                with: skylineShading(ovCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.10, crownAlpha: isWarm ? 0.24 : 0.18),
                style: StrokeStyle(lineWidth: 0.96, lineCap: .round, lineJoin: .round)
            )
            var clippedFrontOv = layer
            clippedFrontOv.clip(to: geom.mountainPath)
            clippedFrontOv.translateBy(x: -0.20, y: -0.28)
            let frontRibBase: Double = isWarm ? 0.19 : 0.14
            for sp in geom.depthSpines {
                let lw = CGFloat(0.54 + 0.28 * sp.weight)
                clippedFrontOv.stroke(
                    sp.frontPath,
                    with: depthCurveShading(ovCol, pts: sp.frontPts, kind: sp.kind, peakAlpha: frontRibBase * sp.weight),
                    style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    // MARK: Pass 3 — Refractive Caustic Lens Focusing (.colorDodge)
    private func drawCausticDodgePass(
        ctx: inout GraphicsContext,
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
                let shimmerCenter = CGPoint(
                    x: geom.size.width * 0.50 + CGFloat(drift),
                    y: geom.size.height * CGFloat(max(0.56, geom.effectivePeakTop + 0.24))
                )
                layer.fill(
                    Path(geom.rect),
                    with: .radialGradient(
                        Gradient(colors: [shimmerCol, .clear]),
                        center: shimmerCenter,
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
                    with: skylineShading(warmPrismCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.05, crownAlpha: 0.12 + 0.14 * rNorm),
                    style: StrokeStyle(lineWidth: 0.88, lineCap: .round, lineJoin: .round)
                )

                var coolDisp = layer
                coolDisp.clip(to: geom.mountainPath)
                coolDisp.addFilter(.blur(radius: 0.45))
                coolDisp.stroke(
                    coolPath,
                    with: skylineShading(coolPrismCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.05, crownAlpha: 0.10 + 0.14 * rNorm),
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
                    with: skylineShading(dodgeCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.07, crownAlpha: isWarm ? 0.20 : 0.16),
                    style: StrokeStyle(lineWidth: 1.02, lineCap: .round, lineJoin: .round)
                )
                let innerDodgeBase: Double = isWarm ? 0.14 : 0.11
                for sp in geom.depthSpines {
                    let lw = CGFloat(0.48 + 0.26 * sp.weight)
                    iCtx.stroke(
                        sp.innerPath,
                        with: depthCurveShading(dodgeCol, pts: sp.innerPts, kind: sp.kind, peakAlpha: innerDodgeBase * sp.weight),
                        style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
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
                    with: skylineShading(dodgeCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: haloAlpha * 0.36, crownAlpha: haloAlpha),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
            }

            var clippedHalo = layer
            clippedHalo.clip(to: geom.mountainPath)
            clippedHalo.addFilter(.blur(radius: 2.0))
            clippedHalo.drawLayer { hCtx in
                let haloAlpha: Double = isWarm ? 0.22 : 0.15
                for sp in geom.depthSpines {
                    let lw = CGFloat(1.05 + 0.65 * sp.weight)
                    hCtx.stroke(
                        sp.frontPath,
                        with: depthCurveShading(dodgeCol, pts: sp.frontPts, kind: sp.kind, peakAlpha: haloAlpha * 0.62 * sp.weight),
                        style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                    )
                }
                if let echoPath = geom.mirrorEchoPath {
                    hCtx.stroke(
                        echoPath,
                        with: mirrorEchoShading(dodgeCol, yRef: geom.mirrorEchoY, size: geom.size, peakAlpha: isWarm ? 0.15 : 0.11),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // Focused front crest lens highlight
            var frontDodge = layer
            frontDodge.translateBy(x: -0.24, y: -0.34)
            frontDodge.stroke(
                geom.skylinePath,
                with: skylineShading(dodgeCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.08, crownAlpha: isWarm ? 0.18 : 0.14),
                style: StrokeStyle(lineWidth: 0.90, lineCap: .round, lineJoin: .round)
            )
        }
    }

    // MARK: Pass 4 — Light Vibrancy (.plusLighter / Linear Dodge)
    private func drawSpecularVibrantPass(
        ctx: inout GraphicsContext,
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

            // 4A. Recessed inner-glass wall luminous catch-light & authentic mirror-lake reflection catch-light
            var innerLight = layer
            innerLight.clip(to: geom.mountainPath)
            innerLight.addFilter(.blur(radius: 0.52))
            innerLight.drawLayer { iCtx in
                iCtx.stroke(
                    geom.skyInnerPath,
                    with: skylineShading(innerCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.08, crownAlpha: isWarm ? 0.24 : 0.18),
                    style: StrokeStyle(lineWidth: 0.96, lineCap: .round, lineJoin: .round)
                )
                let innerRibBase: Double = isWarm ? 0.18 : 0.13
                for sp in geom.depthSpines {
                    let lw = CGFloat(0.48 + 0.24 * sp.weight)
                    iCtx.stroke(
                        sp.innerPath,
                        with: depthCurveShading(innerCol, pts: sp.innerPts, kind: sp.kind, peakAlpha: innerRibBase * sp.weight),
                        style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                    )
                }
                if let echoPath = geom.mirrorEchoPath {
                    iCtx.stroke(
                        echoPath,
                        with: mirrorEchoShading(innerCol, yRef: geom.mirrorEchoY, size: geom.size, peakAlpha: isWarm ? 0.24 : 0.18),
                        style: StrokeStyle(lineWidth: 0.92, lineCap: .round, lineJoin: .round)
                    )
                }
            }

            // 4B. Front micro-Fresnel refraction whisper (+0.18pt, +0.26pt)
            var fresnelCtx = layer
            fresnelCtx.translateBy(x: 0.18, y: 0.26)
            let fAlpha: Double = isWarm ? 0.26 : 0.18
            fresnelCtx.stroke(
                geom.skylinePath,
                with: skylineShading(fresnelCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: fAlpha * 0.35, crownAlpha: fAlpha),
                style: StrokeStyle(lineWidth: 0.86, lineCap: .round, lineJoin: .round)
            )

            // 4C. Razor-sharp front-surface vibrant specular crest (-0.24pt, -0.34pt)
            var specCtx = layer
            specCtx.translateBy(x: -0.24, y: -0.34)
            specCtx.stroke(
                geom.skylinePath,
                with: skylineShading(specSkyCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: isWarm ? 0.20 : 0.16, crownAlpha: isWarm ? 0.44 : 0.36),
                style: StrokeStyle(lineWidth: 0.96, lineCap: .round, lineJoin: .round)
            )
            var clippedSpec = layer
            clippedSpec.clip(to: geom.mountainPath)
            clippedSpec.translateBy(x: -0.24, y: -0.34)
            let specRibBase: Double = isWarm ? 0.35 : 0.28
            for sp in geom.depthSpines {
                let lw = CGFloat(0.52 + 0.28 * sp.weight)
                clippedSpec.stroke(
                    sp.frontPath,
                    with: depthCurveShading(specRibCol, pts: sp.frontPts, kind: sp.kind, peakAlpha: specRibBase * sp.weight),
                    style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    // MARK: Pass 5 — Whisper Chroma & Legibility Anchor (.normal)
    private func drawChromaAnchorPass(
        ctx: inout GraphicsContext,
        geom: TraceGeometry,
        g: Double,
        rBoost: Double,
        isPink: Bool
    ) {
        if style.emptyStyle == .frostedSnow {
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                let frostScale = 0.50 + 0.30 * g
                let frostTint = isPink
                    ? Color(red: 0.96, green: 0.92, blue: 0.99)
                    : Color(red: 0.92, green: 0.96, blue: 1.00)
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: frostTint.opacity(0.022 * frostScale), location: max(0.0, geom.effectivePeakTop - 0.04)),
                            .init(color: frostTint.opacity(0.012 * frostScale), location: 0.72),
                            .init(color: frostTint.opacity(0.004 * frostScale), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
                    )
                )
            }
        }

        if fraction > 0.005 {
            let isHollow = (style.emptyStyle == .hollowWire)
            let anchorScale = (isHollow ? (0.10 + 0.06 * g) : (0.18 + 0.15 * g)) * rBoost
            let warmAnchorCol = isPink
                ? Color(red: 1.00, green: 0.84, blue: 0.82)
                : Color(red: 1.00, green: 0.88, blue: 0.54)
            ctx.drawLayer { layer in
                layer.clip(to: geom.mountainPath)
                layer.fill(
                    Path(geom.rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: warmAnchorCol.opacity(0.095 * anchorScale), location: max(0.0, geom.effectivePeakTop - 0.04)),
                            .init(color: warmAnchorCol.opacity(0.055 * anchorScale), location: 0.72),
                            .init(color: warmAnchorCol.opacity(0.015 * anchorScale), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: geom.size.width * 0.5, y: 0),
                        endPoint: CGPoint(x: geom.size.width * 0.5, y: geom.size.height)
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

        // Whisper structural hairline crest, 3D depth anchors & faint mirror-lake echo anchor
        drawQuotaSplit(ctx: &ctx, geom: geom) { layer, isWarm in
            let anchorCol: Color = isWarm
                ? (isPink ? Color(red: 1.00, green: 0.90, blue: 0.93) : Color(red: 1.00, green: 0.92, blue: 0.72))
                : Color(red: 0.90, green: 0.96, blue: 1.00)

            var innerAnchor = layer
            innerAnchor.clip(to: geom.mountainPath)
            innerAnchor.stroke(
                geom.skyInnerPath,
                with: skylineShading(anchorCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: 0.03, crownAlpha: isWarm ? 0.08 : 0.06),
                style: StrokeStyle(lineWidth: 0.80, lineCap: .round, lineJoin: .round)
            )
            if let echoPath = geom.mirrorEchoPath {
                var echoAnchor = innerAnchor
                echoAnchor.addFilter(.blur(radius: 0.40))
                echoAnchor.stroke(
                    echoPath,
                    with: mirrorEchoShading(anchorCol, yRef: geom.mirrorEchoY, size: geom.size, peakAlpha: isWarm ? 0.09 : 0.07),
                    style: StrokeStyle(lineWidth: 0.72, lineCap: .round, lineJoin: .round)
                )
            }

            var frontAnchor = layer
            frontAnchor.translateBy(x: -0.24, y: -0.34)
            frontAnchor.stroke(
                geom.skylinePath,
                with: skylineShading(anchorCol, effectivePeakTop: geom.effectivePeakTop, size: geom.size, edgeAlpha: isWarm ? 0.10 : 0.08, crownAlpha: isWarm ? 0.24 : 0.18),
                style: StrokeStyle(lineWidth: 0.80, lineCap: .round, lineJoin: .round)
            )
            var clippedFrontAnchor = layer
            clippedFrontAnchor.clip(to: geom.mountainPath)
            clippedFrontAnchor.translateBy(x: -0.24, y: -0.34)
            let anchorRibBase: Double = isWarm ? 0.19 : 0.14
            for sp in geom.depthSpines {
                let lw = CGFloat(0.46 + 0.24 * sp.weight)
                clippedFrontAnchor.stroke(
                    sp.frontPath,
                    with: depthCurveShading(anchorCol, pts: sp.frontPts, kind: sp.kind, peakAlpha: anchorRibBase * sp.weight),
                    style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }

    // MARK: Shading & Smooth Normal-Extrusion Geometry Helpers

    private func skylineShading(_ col: Color, effectivePeakTop: Double, size: CGSize, edgeAlpha: Double, crownAlpha: Double) -> GraphicsContext.Shading {
        let yRef = size.height * CGFloat(effectivePeakTop)
        return .linearGradient(
            Gradient(stops: [
                .init(color: col.opacity(edgeAlpha), location: 0.00),
                .init(color: col.opacity(crownAlpha), location: 0.26),
                .init(color: col.opacity(crownAlpha), location: 0.74),
                .init(color: col.opacity(edgeAlpha), location: 1.00)
            ]),
            startPoint: CGPoint(x: 0, y: yRef),
            endPoint: CGPoint(x: size.width, y: yRef)
        )
    }

    private func depthCurveShading(
        _ col: Color,
        pts: [CGPoint],
        kind: GlassDepthCurve.Kind,
        peakAlpha: Double
    ) -> GraphicsContext.Shading {
        guard let first = pts.first, let last = pts.last else { return .color(col.opacity(peakAlpha)) }
        switch kind {
        case .arete:
            return .linearGradient(
                Gradient(stops: [
                    .init(color: col.opacity(peakAlpha), location: 0.00),
                    .init(color: col.opacity(peakAlpha * 0.56), location: 0.52),
                    .init(color: col.opacity(0.0), location: 1.00)
                ]),
                startPoint: first,
                endPoint: last
            )
        case .layer:
            return .linearGradient(
                Gradient(stops: [
                    .init(color: col.opacity(0.0), location: 0.00),
                    .init(color: col.opacity(peakAlpha), location: 0.22),
                    .init(color: col.opacity(peakAlpha), location: 0.78),
                    .init(color: col.opacity(0.0), location: 1.00)
                ]),
                startPoint: first,
                endPoint: last
            )
        }
    }

    private func mirrorEchoShading(_ col: Color, yRef: CGFloat, size: CGSize, peakAlpha: Double) -> GraphicsContext.Shading {
        return .linearGradient(
            Gradient(stops: [
                .init(color: col.opacity(0.0), location: 0.00),
                .init(color: col.opacity(peakAlpha), location: 0.22),
                .init(color: col.opacity(peakAlpha), location: 0.78),
                .init(color: col.opacity(0.0), location: 1.00)
            ]),
            startPoint: CGPoint(x: 0, y: yRef),
            endPoint: CGPoint(x: size.width, y: yRef)
        )
    }

    private func subdivideQuadSmooth(_ pts: [CGPoint], subdivisions: Int) -> [CGPoint] {
        guard pts.count >= 3 else { return pts }
        var out: [CGPoint] = [pts[0]]
        out.reserveCapacity(pts.count * subdivisions)
        var p0 = pts[0]
        let lastIdx = pts.count - 1
        for i in 1..<lastIdx {
            let c = pts[i]
            let p1: CGPoint
            if i < lastIdx - 1 {
                p1 = CGPoint(x: (pts[i].x + pts[i + 1].x) * 0.5, y: (pts[i].y + pts[i + 1].y) * 0.5)
            } else {
                p1 = pts[lastIdx]
            }
            for s in 1...subdivisions {
                let t = CGFloat(s) / CGFloat(subdivisions)
                let omt = 1.0 - t
                let w0 = omt * omt
                let w1 = 2.0 * omt * t
                let w2 = t * t
                out.append(CGPoint(
                    x: w0 * p0.x + w1 * c.x + w2 * p1.x,
                    y: w0 * p0.y + w1 * c.y + w2 * p1.y
                ))
            }
            p0 = p1
        }
        return out
    }

    private func sampleQuadraticBezier(p0: CGPoint, control: CGPoint, p2: CGPoint, steps: Int) -> [CGPoint] {
        var out: [CGPoint] = []
        out.reserveCapacity(steps + 1)
        for k in 0...steps {
            let t = CGFloat(k) / CGFloat(steps)
            let omt = 1.0 - t
            let w0 = omt * omt
            let w1 = 2.0 * omt * t
            let w2 = t * t
            out.append(CGPoint(
                x: w0 * p0.x + w1 * control.x + w2 * p2.x,
                y: w0 * p0.y + w1 * control.y + w2 * p2.y
            ))
        }
        return out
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
                    miterScale = min(1.50, 1.0 / max(0.45, dot))
                }
            }
            out.append(CGPoint(x: pts[i].x + nx * inwardDepth * miterScale, y: pts[i].y + ny * inwardDepth * miterScale))
        }
        return out
    }

    private func offsetDepthCurvePoints(_ pts: [CGPoint], depth: CGFloat, kind: GlassDepthCurve.Kind) -> [CGPoint] {
        let count = pts.count
        guard count >= 2, let first = pts.first, let last = pts.last else { return pts }
        // Determine a single consistent normal orientation per curve from its chord so curved S-ridges never flip mid-curve
        let cdx = last.x - first.x
        let cdy = last.y - first.y
        let cnx = -cdy
        let cny = cdx
        let orientSign: CGFloat
        switch kind {
        case .layer:
            // Foreground ridge bevels & receding depth veils always project downward into the nearer terrain plane
            orientSign = (cny < 0) ? -1.0 : 1.0
        case .arete:
            // Summit arêtes project away from top-left light (+0.65, +0.76) for consistent sculptural glass relief
            let lightDot = cnx * 0.65 + cny * 0.76
            orientSign = (lightDot < 0) ? -1.0 : 1.0
        }

        var segNormals: [CGPoint] = []
        segNormals.reserveCapacity(count - 1)
        for i in 0..<(count - 1) {
            let dx = pts[i + 1].x - pts[i].x
            let dy = pts[i + 1].y - pts[i].y
            let len = hypot(dx, dy)
            if len < 1e-5 {
                segNormals.append(CGPoint(x: 0, y: 1))
            } else {
                segNormals.append(CGPoint(x: orientSign * (-dy / len), y: orientSign * (dx / len)))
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
}

// MARK: - Layer 2D: Karma Gadri Tibetan Thangka ("藏式唐卡 · 噶玛嘎孜金唐 -> 黑唐描金")
// Features:
//   - Dedicated hand-painted 768x768 Karma Gadri mineral-pigment artworks (<peak>_thangka.png) for all 11 peaks
//   - Full-width bottom-anchored Tall Card framing so 100% of emerald foothills, golden pine groves, rivers & crimson rock remain intact
//   - Serene 3-ring antique-gold concentric halo & soft warm champagne summit glow over deep royal lapis indigo sky
//   - Real-time quota-driven relighting: full mineral daylight -> cool Azurite twilight -> Obsidian & 24K Gold-Ink Nag-thang night

private struct ThangkaPlacement {
    let side: CGFloat
    let topY: CGFloat
    let effectivePeakTop: Double
}

private func thangkaImagePlacement(
    in size: CGSize,
    peakTopNormalized: Double,
    frameShape: FrameShapeStyle
) -> ThangkaPlacement {
    let w = max(CGFloat(1), size.width)
    let h = max(CGFloat(1), size.height)
    if frameShape == .tallCard {
        // Fit full artwork width with 3% bleed, anchored cleanly to the bottom gold border
        let side = w * 1.03
        let topY = h - side
        let effTop = min(0.68, max(0.28, Double((topY + CGFloat(peakTopNormalized) * side) / h)))
        return ThangkaPlacement(side: side, topY: topY, effectivePeakTop: effTop)
    } else {
        let side = max(w, h)
        let targetMinTop: Double = (frameShape == .circle) ? 0.415 : 0.385
        let pushRatio = max(0.0, min(0.14, targetMinTop - peakTopNormalized))
        let topY = CGFloat(pushRatio) * h
        let effTop = min(0.66, max(0.28, Double((topY + CGFloat(peakTopNormalized) * side) / h)))
        return ThangkaPlacement(side: side, topY: topY, effectivePeakTop: effTop)
    }
}

private func thangkaVerticalShift(peakTopRatio: Double, frameShape: FrameShapeStyle) -> Double {
    let targetMinTop: Double
    switch frameShape {
    case .circle:   targetMinTop = 0.415
    case .tallCard: targetMinTop = 0.425
    case .squircle: targetMinTop = 0.385
    }
    return max(0.0, min(0.18, targetMinTop - peakTopRatio))
}

private func ukiyoEVerticalShift(peakTopNormalized: Double, frameShape: FrameShapeStyle) -> Double {
    let targetMinTop: Double
    switch frameShape {
    case .circle:   targetMinTop = 0.390
    case .tallCard: targetMinTop = 0.385
    case .squircle: targetMinTop = 0.350
    }
    let minShift: Double = (frameShape == .tallCard) ? 0.10 : 0.0
    return max(minShift, min(0.18, targetMinTop - peakTopNormalized))
}

struct ThangkaMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let antiqueGold = Color(red: 0.94, green: 0.78, blue: 0.40)
    private let champagneGlow = Color(red: 0.99, green: 0.92, blue: 0.72)

    var body: some View {
        let assets = MountainAssetRegistry.shared.assets(for: style.peak)
        let artwork = MountainAssetRegistry.shared.thangkaArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow
        let haloXRatio = thangkaHaloXRatio(for: style.peak)
        let daylightMix = min(1.0, max(0.0, fraction))
        let nightMix = min(1.0, max(0.0, (0.28 - daylightMix) / 0.28))
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.12) / 0.88))
        let lunarLightMix = min(1.0, max(0.0, (0.50 - daylightMix) / 0.45))
        let lightBreath = 0.95 + 0.05 * sin(phase * 0.45)

        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minDim = min(w, h)
            let place = thangkaImagePlacement(
                in: geo.size,
                peakTopNormalized: artwork.peakTopNormalized,
                frameShape: style.frameShape
            )
            let effectivePeakTop = place.effectivePeakTop

            let mirrorMetrics = style.peak.mirrorLakeMetrics
            let isMirrorLake = (mirrorMetrics != nil)
            let topFrac = Double(place.topY / max(CGFloat(1), h))
            let scaleFrac = Double(place.side / max(CGFloat(1), h))

            let shoreNorm = min(0.96, max(0.30, topFrac + (mirrorMetrics?.shoreNorm ?? 0.654) * scaleFrac))
            let rawSnowBase = mirrorMetrics?.snowBaseNorm ?? style.peak.foregroundSnowBaseNorm
            let snowBaseNorm: Double? = rawSnowBase.map {
                min(isMirrorLake ? shoreNorm : 0.97, topFrac + $0 * scaleFrac)
            }
            let reflBottomNorm: Double? = mirrorMetrics?.reflBottomNorm.map {
                min(0.99, topFrac + $0 * scaleFrac)
            }

            let warmStops = alpenglowMaskStops(
                fraction: fraction,
                effectivePeakTop: effectivePeakTop,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                snowBaseNorm: snowBaseNorm,
                reflBottomNorm: reflBottomNorm,
                inverted: false
            )

            let activeSnowBase: Double = isMirrorLake ? shoreNorm : (snowBaseNorm ?? 0.95)
            let termCutNorm = min(activeSnowBase, max(effectivePeakTop, effectivePeakTop + max(0.08, activeSnowBase - effectivePeakTop) * daylightMix))
            let reflBottom = reflBottomNorm ?? min(0.96, shoreNorm + (shoreNorm - effectivePeakTop))
            let reflCutNorm = min(reflBottom, max(shoreNorm, reflBottom - max(0.08, reflBottom - shoreNorm) * daylightMix))
            let terminatorStrength: Double = (daylightMix > 0.06 && daylightMix < 0.94)
                ? min(1.0, (daylightMix - 0.06) / 0.14) * min(1.0, (0.94 - daylightMix) / 0.14)
                : 0.0

            let haloX = min(w * 0.76, max(w * 0.24, w * haloXRatio))
            let haloUnitX = haloX / max(CGFloat(1), w)

            ZStack {
                // 1. Back Layer: Soft Champagne Summit Aura + 3 Razor-Thin Concentric Antique-Gold Halo Rings
                Canvas { ctx, size in
                    drawSacredConcentricHalo(
                        ctx: &ctx,
                        size: size,
                        haloX: haloX,
                        effectivePeakTop: effectivePeakTop,
                        isPink: isPink,
                        fraction: fraction,
                        phase: phase
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Shadowed / Unlit Base (Cool Azurite Twilight -> Obsidian-Gold Nag-thang Night)
                thangkaUnlitBaseLayer(
                    assets: assets,
                    artwork: artwork,
                    nightMix: nightMix,
                    place: place,
                    cardW: w,
                    cardH: h
                )

                // 3. Full-Resolution Hand-Painted Karma Gadri Mineral Artwork (alpenglow-masked by quota)
                if let litImg = artwork.lit, fraction > 0.005 {
                    placedThangkaImage(litImg, place: place, cardW: w, cardH: h)
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: warmStops),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: w, height: h)
                        )
                }

                // 4. Whisper-Subtle Real-Time Optical Lighting (strictly masked to mountain alpha so sky stays crystal pure)
                if let mtnMask = artwork.lit ?? artwork.twilight {
                    thangkaOpticalLightingOverlay(
                        mtnMask: mtnMask,
                        place: place,
                        cardW: w,
                        cardH: h,
                        minDim: minDim,
                        haloUnitX: haloUnitX,
                        effectivePeakTop: effectivePeakTop,
                        warmStops: warmStops,
                        isPink: isPink,
                        isMirrorLake: isMirrorLake,
                        sunLightMix: sunLightMix,
                        lunarLightMix: lunarLightMix,
                        terminatorStrength: terminatorStrength,
                        termCutNorm: termCutNorm,
                        reflCutNorm: reflCutNorm,
                        lightBreath: lightBreath
                    )
                }

                // 5. Optional Whisper-Subtle Horizontal Gold Terminator Line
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
                            intensity: 0.22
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

    private func thangkaHaloXRatio(for peak: FamousMountainPeak) -> CGFloat {
        switch peak {
        case .meili:       return 0.505
        case .gongga:      return 0.500
        case .everest:     return 0.515
        case .fuji:        return 0.535
        case .matterhorn:  return 0.474
        case .genyen:      return 0.470
        case .yangmaiyong: return 0.528
        case .kingspeak:   return 0.500
        case .chomolonzo:  return 0.500
        case .cuoxuerenma: return 0.515
        case .zhudongco:   return 0.720
        }
    }

    @ViewBuilder
    private func placedThangkaImage(_ img: NSImage, place: ThangkaPlacement, cardW: CGFloat, cardH: CGFloat) -> some View {
        Image(nsImage: img)
            .resizable()
            .interpolation(.high)
            .frame(width: place.side, height: place.side)
            .position(x: cardW * 0.5, y: place.topY + place.side * 0.5)
            .frame(width: cardW, height: cardH)
            .clipped()
    }

    @ViewBuilder
    private func thangkaUnlitBaseLayer(
        assets: PeakPhotoAssets,
        artwork: UkiyoEArtworkSet,
        nightMix: Double,
        place: ThangkaPlacement,
        cardW: CGFloat,
        cardH: CGFloat
    ) -> some View {
        switch style.emptyStyle {
        case .frostedSnow:
            if let twImg = artwork.twilight, nightMix < 0.98 {
                placedThangkaImage(twImg, place: place, cardW: cardW, cardH: cardH)
                    .opacity(1.0 - nightMix * 0.75)
            }
            if let nightImg = artwork.night, nightMix > 0.01 {
                placedThangkaImage(nightImg, place: place, cardW: cardW, cardH: cardH)
                    .opacity(nightMix)
            }

        case .hollowWire:
            if let twImg = artwork.twilight, nightMix < 0.95 {
                placedThangkaImage(twImg, place: place, cardW: cardW, cardH: cardH)
                    .opacity((1.0 - nightMix) * 0.52)
            }
            if let nightImg = artwork.night {
                placedThangkaImage(nightImg, place: place, cardW: cardW, cardH: cardH)
                    .opacity(0.62 + 0.38 * nightMix)
            }

        case .obsidianVoid:
            if let voidImg = assets.voidSilhouette {
                placedThangkaImage(voidImg, place: place, cardW: cardW, cardH: cardH)
            }
            if let nightImg = artwork.night {
                placedThangkaImage(nightImg, place: place, cardW: cardW, cardH: cardH)
                    .opacity(0.36)
            }
        }
    }

    @ViewBuilder
    private func thangkaOpticalLightingOverlay(
        mtnMask: NSImage,
        place: ThangkaPlacement,
        cardW: CGFloat,
        cardH: CGFloat,
        minDim: CGFloat,
        haloUnitX: CGFloat,
        effectivePeakTop: Double,
        warmStops: [Gradient.Stop],
        isPink: Bool,
        isMirrorLake: Bool,
        sunLightMix: Double,
        lunarLightMix: Double,
        terminatorStrength: Double,
        termCutNorm: Double,
        reflCutNorm: Double,
        lightBreath: Double
    ) -> some View {
        let sunCore = isPink
            ? Color(red: 1.00, green: 0.76, blue: 0.80)
            : Color(red: 1.00, green: 0.88, blue: 0.52)
        let sunEdge = isPink
            ? Color(red: 0.98, green: 0.56, blue: 0.64)
            : Color(red: 0.96, green: 0.72, blue: 0.28)
        let peakTopCG = CGFloat(effectivePeakTop)

        ZStack {
            if sunLightMix > 0.01 {
                RadialGradient(
                    gradient: Gradient(stops: [
                        .init(color: sunCore.opacity(0.14 * sunLightMix * lightBreath), location: 0.00),
                        .init(color: sunEdge.opacity(0.06 * sunLightMix * lightBreath), location: 0.48),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.03),
                    startRadius: 2,
                    endRadius: minDim * 0.52
                )
                .mask(
                    LinearGradient(
                        gradient: Gradient(stops: warmStops),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }

            if terminatorStrength > 0.02 {
                LinearGradient(
                    gradient: Gradient(stops: thangkaTerminatorStops(
                        center: termCutNorm,
                        isPink: isPink,
                        strength: 0.20 * terminatorStrength * lightBreath
                    )),
                    startPoint: .top,
                    endPoint: .bottom
                )

                if isMirrorLake {
                    LinearGradient(
                        gradient: Gradient(stops: thangkaTerminatorStops(
                            center: reflCutNorm,
                            isPink: isPink,
                            strength: 0.14 * terminatorStrength * lightBreath
                        )),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }

            if lunarLightMix > 0.01 {
                let moonBreath = 0.95 + 0.05 * cos(phase * 0.45)
                RadialGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color(red: 0.72, green: 0.85, blue: 1.00).opacity(0.18 * lunarLightMix * moonBreath), location: 0.00),
                        .init(color: Color(red: 0.42, green: 0.62, blue: 0.92).opacity(0.08 * lunarLightMix * moonBreath), location: 0.52),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: UnitPoint(x: 0.80, y: peakTopCG + 0.05),
                    startRadius: 4,
                    endRadius: minDim * 0.56
                )
            }
        }
        .frame(width: cardW, height: cardH)
        .mask(placedThangkaImage(mtnMask, place: place, cardW: cardW, cardH: cardH))
        .blendMode(.screen)
        .allowsHitTesting(false)
    }

    private func thangkaTerminatorStops(center: Double, isPink: Bool, strength: Double) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.065
        let c = CGFloat(min(0.96, max(0.04, center)))
        let lo = max(CGFloat(0.0), c - halfBand)
        let hi = min(CGFloat(1.0), c + halfBand)
        let midLo = max(CGFloat(0.0), c - halfBand * 0.38)
        let midHi = min(CGFloat(1.0), c + halfBand * 0.38)
        let bandColor = isPink
            ? Color(red: 1.00, green: 0.58, blue: 0.66)
            : Color(red: 1.00, green: 0.72, blue: 0.28)
        return [
            .init(color: .clear, location: lo),
            .init(color: bandColor.opacity(strength * 0.55), location: midLo),
            .init(color: bandColor.opacity(strength), location: c),
            .init(color: bandColor.opacity(strength * 0.55), location: midHi),
            .init(color: .clear, location: hi)
        ]
    }

    private func drawSacredConcentricHalo(
        ctx: inout GraphicsContext,
        size: CGSize,
        haloX: CGFloat,
        effectivePeakTop: Double,
        isPink: Bool,
        fraction: Double,
        phase: Double
    ) {
        let haloAlpha = min(1.0, max(0.0, (fraction - 0.12) / 0.88))
        let nightGhost = min(1.0, max(0.0, (0.35 - fraction) / 0.35)) * 0.24
        let lineVis = max(haloAlpha, nightGhost)
        guard lineVis > 0.01 else { return }

        let breath = 0.96 + 0.04 * sin(phase * 0.42)
        let vis = lineVis * breath

        let outerR: CGFloat = size.width * (style.frameShape == .circle ? 0.302 : 0.335)
        let maxSpan: CGFloat = outerR * 1.11
        let desiredY: CGFloat = size.height * CGFloat(effectivePeakTop + 0.082)
        let minCenterY: CGFloat = size.height * (style.frameShape == .circle ? 0.282 : 0.248) + maxSpan
        let center = CGPoint(x: haloX, y: max(minCenterY, desiredY))

        let brightGold = Color(red: 1.00, green: 0.89, blue: 0.60)
        let tibetanCrimson = isPink
            ? Color(red: 0.86, green: 0.34, blue: 0.46)
            : Color(red: 0.81, green: 0.23, blue: 0.19)
        let tibetanTurquoise = Color(red: 0.18, green: 0.64, blue: 0.60)
        let tibetanSaffron = Color(red: 0.91, green: 0.66, blue: 0.22)

        // 1. Warm champagne-ivory summit aura centered inside the sacred wheel
        if haloAlpha > 0.01 {
            let glowColors: [Color] = isPink
                ? [
                    Color(red: 1.00, green: 0.88, blue: 0.84).opacity(0.28 * haloAlpha * breath),
                    Color(red: 0.94, green: 0.62, blue: 0.66).opacity(0.11 * haloAlpha * breath),
                    .clear
                ]
                : [
                    champagneGlow.opacity(0.28 * haloAlpha * breath),
                    antiqueGold.opacity(0.11 * haloAlpha * breath),
                    .clear
                ]
            ctx.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .radialGradient(
                    Gradient(colors: glowColors),
                    center: center,
                    startRadius: 2,
                    endRadius: outerR * 1.24
                )
            )
        }

        // 2. Render exactly ONE selected Thangka mandala ornament layer (4-choose-1) on clean antique-gold rings
        switch style.thangkaHaloPattern {
        case .lotus:
            drawThangkaInnerLotus(
                ctx: &ctx,
                center: center,
                outerR: outerR,
                gold: antiqueGold,
                brightGold: brightGold,
                turquoise: tibetanTurquoise,
                crimson: tibetanCrimson,
                haloAlpha: haloAlpha,
                lineVis: vis
            )
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR * 0.948, color: antiqueGold.opacity(0.42 * vis), lineWidth: 0.72)
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR, color: antiqueGold.opacity(0.62 * vis), lineWidth: 1.05)

        case .pearlBelt:
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR * 0.58, color: antiqueGold.opacity(0.34 * vis), lineWidth: 0.75)
            drawThangkaPearlBelt(
                ctx: &ctx,
                center: center,
                outerR: outerR,
                gold: antiqueGold,
                brightGold: brightGold,
                lineVis: vis
            )
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR, color: antiqueGold.opacity(0.62 * vis), lineWidth: 1.05)

        case .ruyiArch:
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR * 0.58, color: antiqueGold.opacity(0.34 * vis), lineWidth: 0.75)
            drawThangkaRuyiArchBelt(
                ctx: &ctx,
                center: center,
                outerR: outerR,
                gold: antiqueGold,
                brightGold: brightGold,
                crimson: tibetanCrimson,
                turquoise: tibetanTurquoise,
                saffron: tibetanSaffron,
                haloAlpha: haloAlpha,
                lineVis: vis
            )
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR * 0.948, color: antiqueGold.opacity(0.42 * vis), lineWidth: 0.72)
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR, color: antiqueGold.opacity(0.62 * vis), lineWidth: 1.05)

        case .sunburst:
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR * 0.58, color: antiqueGold.opacity(0.32 * vis), lineWidth: 0.75)
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR * 0.79, color: antiqueGold.opacity(0.46 * vis), lineWidth: 0.85)
            drawThangkaRing(ctx: &ctx, center: center, radius: outerR, color: antiqueGold.opacity(0.62 * vis), lineWidth: 1.05)
            let rayVis = max(min(1.0, max(0.0, (fraction - 0.15) / 0.85)), nightGhost * 0.55) * breath
            if rayVis > 0.02 {
                drawThangkaSunburstFilaments(
                    ctx: &ctx,
                    center: center,
                    outerR: outerR,
                    gold: antiqueGold,
                    brightGold: brightGold,
                    alpha: rayVis
                )
            }
        }
    }

    private func drawThangkaRing(
        ctx: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        color: Color,
        lineWidth: CGFloat
    ) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.stroke(Path(ellipseIn: rect), with: .color(color), lineWidth: lineWidth)
    }

    private func drawThangkaSunburstFilaments(
        ctx: inout GraphicsContext,
        center: CGPoint,
        outerR: CGFloat,
        gold: Color,
        brightGold: Color,
        alpha: Double
    ) {
        let count = 72
        let twoPi = Double.pi * 2.0
        let rStart = outerR * 0.995
        let scale = outerR / 74.0

        for i in 0..<count {
            let ang = (Double(i) / Double(count)) * twoPi - Double.pi * 0.5
            let tier = i % 3
            let beamLen: CGFloat = (tier == 0 ? 18.0 : (tier == 1 ? 11.5 : 7.2)) * scale
            let baseAlpha = (tier == 0 ? 0.50 : (tier == 1 ? 0.34 : 0.22)) * alpha
            let lw: CGFloat = (tier == 0 ? 0.78 : 0.52)
            let ca = CGFloat(cos(ang))
            let sa = CGFloat(sin(ang))
            let p0 = CGPoint(x: center.x + ca * rStart, y: center.y + sa * rStart)
            let p1 = CGPoint(x: center.x + ca * (rStart + beamLen), y: center.y + sa * (rStart + beamLen))

            var ray = Path()
            ray.move(to: p0)
            ray.addLine(to: p1)
            let col = (tier == 0) ? brightGold : gold
            ctx.stroke(
                ray,
                with: .linearGradient(
                    Gradient(colors: [col.opacity(baseAlpha), col.opacity(baseAlpha * 0.35), .clear]),
                    startPoint: p0,
                    endPoint: p1
                ),
                style: StrokeStyle(lineWidth: lw, lineCap: .round)
            )
        }
    }

    private func thangkaOgeePetalPath(
        center: CGPoint,
        a0: Double,
        a1: Double,
        rIn: CGFloat,
        rOut: CGFloat,
        steps: Int
    ) -> Path {
        let am = 0.5 * (a0 + a1)
        let hw = 0.5 * (a1 - a0)
        let span = rOut - rIn
        var path = Path()

        for k in 0...steps {
            let t = Double(k) / Double(steps)
            let rad = rIn + span * CGFloat(t)
            let envBase = pow(max(0.0, 1.0 - t), 0.72)
            let envBelly = 0.86 + 0.52 * pow(max(0.0, sin(t * Double.pi)), 0.85)
            let wEnv = min(0.98, envBase * envBelly)
            let ang = am - hw * wEnv
            let pt = CGPoint(x: center.x + CGFloat(cos(ang)) * rad, y: center.y + CGFloat(sin(ang)) * rad)
            if k == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        for k in stride(from: steps - 1, through: 0, by: -1) {
            let t = Double(k) / Double(steps)
            let rad = rIn + span * CGFloat(t)
            let envBase = pow(max(0.0, 1.0 - t), 0.72)
            let envBelly = 0.86 + 0.52 * pow(max(0.0, sin(t * Double.pi)), 0.85)
            let wEnv = min(0.98, envBase * envBelly)
            let ang = am + hw * wEnv
            let pt = CGPoint(x: center.x + CGFloat(cos(ang)) * rad, y: center.y + CGFloat(sin(ang)) * rad)
            path.addLine(to: pt)
        }
        return path
    }

    private func drawThangkaInnerLotus(
        ctx: inout GraphicsContext,
        center: CGPoint,
        outerR: CGFloat,
        gold: Color,
        brightGold: Color,
        turquoise: Color,
        crimson: Color,
        haloAlpha: Double,
        lineVis: Double
    ) {
        let rCore = outerR * 0.555
        let rIn = outerR * 0.575
        let rOut = outerR * 0.918
        let span = rOut - rIn

        drawThangkaRing(ctx: &ctx, center: center, radius: rCore, color: gold.opacity(0.42 * lineVis), lineWidth: 0.82)

        let count = 16
        let twoPi = Double.pi * 2.0
        var outlinePath = Path()
        var innerContourPath = Path()
        var veinPath = Path()
        var tealFillPath = Path()
        var crimsonFillPath = Path()

        for i in 0..<count {
            let a0 = (Double(i) / Double(count)) * twoPi - Double.pi * 0.5
            let a1 = (Double(i + 1) / Double(count)) * twoPi - Double.pi * 0.5
            let am = 0.5 * (a0 + a1)
            let sector = a1 - a0

            var petal = thangkaOgeePetalPath(center: center, a0: a0, a1: a1, rIn: rIn, rOut: rOut, steps: 14)
            outlinePath.addPath(petal)

            if haloAlpha > 0.15 {
                petal.closeSubpath()
                if i % 2 == 0 {
                    tealFillPath.addPath(petal)
                } else {
                    crimsonFillPath.addPath(petal)
                }
            }

            let innerPetal = thangkaOgeePetalPath(
                center: center,
                a0: a0 + sector * 0.16,
                a1: a1 - sector * 0.16,
                rIn: rIn + span * 0.12,
                rOut: rOut - span * 0.22,
                steps: 10
            )
            innerContourPath.addPath(innerPetal)

            let cam = CGFloat(cos(am))
            let sam = CGFloat(sin(am))
            veinPath.move(to: CGPoint(x: center.x + cam * (rIn + span * 0.18), y: center.y + sam * (rIn + span * 0.18)))
            veinPath.addLine(to: CGPoint(x: center.x + cam * (rOut - span * 0.30), y: center.y + sam * (rOut - span * 0.30)))
        }

        if haloAlpha > 0.15 {
            ctx.fill(tealFillPath, with: .color(turquoise.opacity(0.15 * haloAlpha)))
            ctx.fill(crimsonFillPath, with: .color(crimson.opacity(0.15 * haloAlpha)))
        }
        ctx.stroke(outlinePath, with: .color(gold.opacity(0.54 * lineVis)), style: StrokeStyle(lineWidth: 0.82, lineCap: .round, lineJoin: .round))
        ctx.stroke(innerContourPath, with: .color(brightGold.opacity(0.30 * lineVis)), style: StrokeStyle(lineWidth: 0.48, lineCap: .round, lineJoin: .round))
        ctx.stroke(veinPath, with: .color(brightGold.opacity(0.34 * lineVis)), style: StrokeStyle(lineWidth: 0.50, lineCap: .round))
    }

    private func drawThangkaPearlBelt(
        ctx: inout GraphicsContext,
        center: CGPoint,
        outerR: CGFloat,
        gold: Color,
        brightGold: Color,
        lineVis: Double
    ) {
        let rIn = outerR * 0.775
        let rMid = outerR * 0.835
        let rOut = outerR * 0.895

        drawThangkaRing(ctx: &ctx, center: center, radius: rIn, color: gold.opacity(0.46 * lineVis), lineWidth: 0.80)
        drawThangkaRing(ctx: &ctx, center: center, radius: rOut, color: gold.opacity(0.50 * lineVis), lineWidth: 0.85)

        let beadCount = 48
        let twoPi = Double.pi * 2.0
        let beadR: CGFloat = max(0.95, outerR * 0.0175)
        var beadsPath = Path()
        for i in 0..<beadCount {
            let ang = (Double(i) / Double(beadCount)) * twoPi - Double.pi * 0.5
            let bx = center.x + CGFloat(cos(ang)) * rMid
            let by = center.y + CGFloat(sin(ang)) * rMid
            beadsPath.addEllipse(in: CGRect(x: bx - beadR, y: by - beadR, width: beadR * 2, height: beadR * 2))
        }
        ctx.fill(beadsPath, with: .color(brightGold.opacity(0.62 * lineVis)))
    }

    private func drawThangkaRuyiArchBelt(
        ctx: inout GraphicsContext,
        center: CGPoint,
        outerR: CGFloat,
        gold: Color,
        brightGold: Color,
        crimson: Color,
        turquoise: Color,
        saffron: Color,
        haloAlpha: Double,
        lineVis: Double
    ) {
        let rIn = outerR * 0.765
        let rOut = outerR * 0.930
        let span = rOut - rIn
        let count = 24
        let twoPi = Double.pi * 2.0
        let jewelR: CGFloat = max(0.80, outerR * 0.0120)
        let crownR: CGFloat = max(1.00, outerR * 0.0155)
        let rCrown = outerR + max(2.2, outerR * 0.032)

        drawThangkaRing(ctx: &ctx, center: center, radius: rIn, color: gold.opacity(0.44 * lineVis), lineWidth: 0.78)

        var outerArchPath = Path()
        var innerArchPath = Path()
        var jewelPath = Path()
        var crownPath = Path()
        var crimsonFill = Path()
        var tealFill = Path()
        var saffronFill = Path()

        for i in 0..<count {
            let a0 = (Double(i) / Double(count)) * twoPi - Double.pi * 0.5
            let a1 = (Double(i + 1) / Double(count)) * twoPi - Double.pi * 0.5
            let am = 0.5 * (a0 + a1)
            let steps = 10

            var arch = Path()
            for k in 0...steps {
                let u = Double(k) / Double(steps)
                let ang = a0 + (a1 - a0) * u
                let rad = rIn + span * CGFloat(pow(sin(u * Double.pi), 0.70))
                let pt = CGPoint(x: center.x + CGFloat(cos(ang)) * rad, y: center.y + CGFloat(sin(ang)) * rad)
                if k == 0 { arch.move(to: pt) } else { arch.addLine(to: pt) }
            }
            outerArchPath.addPath(arch)

            if haloAlpha > 0.15 {
                arch.addLine(to: CGPoint(x: center.x + CGFloat(cos(a1)) * rIn, y: center.y + CGFloat(sin(a1)) * rIn))
                arch.addLine(to: CGPoint(x: center.x + CGFloat(cos(a0)) * rIn, y: center.y + CGFloat(sin(a0)) * rIn))
                arch.closeSubpath()
                let mod = i % 3
                if mod == 0 {
                    crimsonFill.addPath(arch)
                } else if mod == 1 {
                    tealFill.addPath(arch)
                } else {
                    saffronFill.addPath(arch)
                }
            }

            let ia0 = a0 + (a1 - a0) * 0.14
            let ia1 = a1 - (a1 - a0) * 0.14
            let irIn = rIn + span * 0.16
            let irOut = rOut - span * 0.24
            let iSpan = irOut - irIn
            for k in 0...8 {
                let u = Double(k) / 8.0
                let ang = ia0 + (ia1 - ia0) * u
                let rad = irIn + iSpan * CGFloat(pow(sin(u * Double.pi), 0.76))
                let pt = CGPoint(x: center.x + CGFloat(cos(ang)) * rad, y: center.y + CGFloat(sin(ang)) * rad)
                if k == 0 { innerArchPath.move(to: pt) } else { innerArchPath.addLine(to: pt) }
            }

            let cam = CGFloat(cos(am))
            let sam = CGFloat(sin(am))
            let jx = center.x + cam * (rIn + span * 0.44)
            let jy = center.y + sam * (rIn + span * 0.44)
            jewelPath.addEllipse(in: CGRect(x: jx - jewelR, y: jy - jewelR, width: jewelR * 2, height: jewelR * 2))

            let cxDot = center.x + cam * rCrown
            let cyDot = center.y + sam * rCrown
            crownPath.addEllipse(in: CGRect(x: cxDot - crownR, y: cyDot - crownR, width: crownR * 2, height: crownR * 2))
        }

        if haloAlpha > 0.15 {
            ctx.fill(crimsonFill, with: .color(crimson.opacity(0.15 * haloAlpha)))
            ctx.fill(tealFill, with: .color(turquoise.opacity(0.15 * haloAlpha)))
            ctx.fill(saffronFill, with: .color(saffron.opacity(0.14 * haloAlpha)))
        }
        ctx.stroke(outerArchPath, with: .color(gold.opacity(0.55 * lineVis)), style: StrokeStyle(lineWidth: 0.82, lineCap: .round, lineJoin: .round))
        ctx.stroke(innerArchPath, with: .color(brightGold.opacity(0.34 * lineVis)), style: StrokeStyle(lineWidth: 0.50, lineCap: .round, lineJoin: .round))
        ctx.fill(jewelPath, with: .color(brightGold.opacity(0.54 * lineVis)))
        ctx.fill(crownPath, with: .color(brightGold.opacity(0.56 * lineVis)))
    }
}

// MARK: - Layer 2E: Hokusai-Fractal Ukiyo-e Woodblock Print ("浮世绘 · 北斋分形巨浪木版画")
// Features:
//   - Dedicated Nano Banana Hokusai Great-Wave fractal base artworks (<peak>_ukiyoe.png) for all 11 peaks
//   - Zero-blur optical re-lighting: Golden-Apricot Dawn Alpenglow / Cool Hokusai Twilight / Ai-zuri-e Indigo Night
//   - Real-time mountain-alpha-masked optical sunrise wash, moving dawn terminator ribbon (mirrored on lakes),
//     silvery moonlight sheen, sunlit snow-apex rim highlight, clean zenith Bokashi, Washi grain, and Hanko seal

struct UkiyoEMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let beroAiDark = Color(red: 0.08, green: 0.18, blue: 0.30)
    private let washiIvory = Color(red: 0.96, green: 0.92, blue: 0.82)
    private let dawnGold = Color(red: 1.00, green: 0.78, blue: 0.42)
    private let dawnApricot = Color(red: 0.96, green: 0.56, blue: 0.28)
    private let hankoVermilion = Color(red: 0.78, green: 0.21, blue: 0.16)

    var body: some View {
        let artwork = MountainAssetRegistry.shared.ukiyoEArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow

        let yPushRatio = ukiyoEVerticalShift(peakTopNormalized: artwork.peakTopNormalized, frameShape: style.frameShape)
        let effectivePeakTop = min(0.65, artwork.peakTopNormalized + yPushRatio)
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
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.08) / 0.72))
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
                // 1. Back Layer: Clean Edo Zenith Bokashi ("ぼかし") & Soft Washi Horizon Bloom (keeps real moon & stars crisp!)
                Canvas { ctx, size in
                    drawUkiyoESkyBokashi(
                        ctx: &ctx,
                        size: size,
                        isPink: isPink,
                        daylightMix: daylightMix,
                        aiZuriMix: aiZuriMix
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Shadowed / Twilight Hokusai Fractal Base & Ai-zuri-e Monochrome Prussian-Blue Night Base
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
                            .opacity(aiZuriMix * 0.86)
                    }

                case .obsidianVoid:
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .brightness(-0.22)
                            .contrast(1.12)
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

                // 3. Sunlit Golden-Apricot Hokusai Fractal Woodblock Mountain (smooth alpenglow & mirror-lake reveal!)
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

                // 3.5. Real-Time Mountain-Alpha-Masked Optical Sunlight, Terminator Ribbon & Moonlight Sheen
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink
                        ? Color(red: 1.00, green: 0.72, blue: 0.64)
                        : dawnGold
                    let sunEdge = isPink
                        ? Color(red: 0.94, green: 0.48, blue: 0.52)
                        : dawnApricot

                    ZStack {
                        // (A) Directional Golden-Apricot Sunrise Alpenglow Wash bathing sunlit snow & fractal foam
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.30 * sunLightMix * lightBreath), location: 0.00),
                                    .init(color: sunEdge.opacity(0.16 * sunLightMix * lightBreath), location: 0.48),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.03),
                                startRadius: 2,
                                endRadius: minDim * 0.60
                            )
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: warmStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }

                        // (B) Luminous Dawn Terminator Scatter Band riding the live quota sunlight edge
                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: ukiyoETerminatorStops(
                                    center: termCutNorm,
                                    strength: 0.24 * terminatorStrength * lightBreath
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: ukiyoETerminatorStops(
                                        center: reflCutNorm,
                                        strength: 0.16 * terminatorStrength * lightBreath
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        // (C) Cool Silvery Ai-zuri-e Moonlight Glint washing across nocturnal fractal crests
                        if lunarLightMix > 0.01 {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.42)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: Color(red: 0.78, green: 0.89, blue: 0.99).opacity(0.24 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: Color(red: 0.42, green: 0.64, blue: 0.86).opacity(0.11 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.74, y: peakTopCG + 0.04),
                                startRadius: 4,
                                endRadius: minDim * 0.60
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

                    // (D) Focused Washi-Ivory & Gold Summit Daylight Specular Catchlight
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: washiIvory.opacity(0.18 * sunLightMix * lightBreath), location: 0.00),
                                .init(color: dawnGold.opacity(0.09 * sunLightMix * lightBreath), location: 0.46),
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
                }

                // 4. Foreground Layer: Subtle Bottom Grounding, Delicate Mulberry Washi Grain & Carved Vermilion Hanko Seal
                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)

                    // Ultra-subtle lower rim grounding so Nano Banana fractal waves stay crisp and unobstructed
                    ctx.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: .clear, location: 0.86),
                                .init(color: Color(red: 0.04, green: 0.09, blue: 0.16).opacity(0.34), location: 1.00)
                            ]),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )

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

    private func ukiyoETerminatorStops(center: Double, strength: Double) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.068
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.36)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.36)
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: dawnGold.opacity(strength * 0.62), location: midLo),
            .init(color: washiIvory.opacity(strength), location: c),
            .init(color: dawnApricot.opacity(strength * 0.46), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    // MARK: - Clean Edo Zenith Sky Bokashi ("ぼかし") & Washi Horizon Glow

    private func drawUkiyoESkyBokashi(
        ctx: inout GraphicsContext,
        size: CGSize,
        isPink: Bool,
        daylightMix: Double,
        aiZuriMix: Double
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let colorMix = 1.0 - aiZuriMix

        let zenithInk: Color = {
            if aiZuriMix > 0.65 {
                return Color(red: 0.03, green: 0.09, blue: 0.18).opacity(0.32)
            }
            if isPink {
                return Color(red: 0.14, green: 0.24, blue: 0.38).opacity(0.30 * colorMix + 0.24 * aiZuriMix)
            }
            return beroAiDark.opacity(0.34 * colorMix + 0.24 * aiZuriMix)
        }()

        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: zenithInk, location: 0.00),
                    .init(color: zenithInk.opacity(0.32), location: 0.20),
                    .init(color: .clear, location: 0.40),
                    .init(color: washiIvory.opacity(0.18 * colorMix * min(1.0, daylightMix * 1.3)), location: 0.56),
                    .init(color: .clear, location: 0.74)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )
    }

    private func drawWashiPaperGrain(
        ctx: inout GraphicsContext,
        size: CGSize,
        aiZuriMix: Double
    ) {
        let lineCount = 26
        let tint = aiZuriMix > 0.5
            ? Color(red: 0.74, green: 0.86, blue: 0.98).opacity(0.034)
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

        ctx.fill(sealPath, with: .color(hankoVermilion.opacity(sealOpacity)))
        ctx.stroke(sealPath, with: .color(Color(red: 0.48, green: 0.10, blue: 0.08).opacity(0.65 * sealOpacity)), lineWidth: 0.65)

        let inner = rect.insetBy(dx: 1.9, dy: 1.9)
        ctx.stroke(
            Path(roundedRect: inner, cornerRadius: 1.0),
            with: .color(washiIvory.opacity(0.84 * sealOpacity)),
            lineWidth: 0.68
        )

        let u = inner.width
        let x0 = inner.minX
        let y0 = inner.minY
        var glyph = Path()
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + u * 0.16))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.50, y: y0 + u * 0.54))
        glyph.move(to: CGPoint(x: x0 + u * 0.24, y: y0 + u * 0.28))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.24, y: y0 + u * 0.54))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.76, y: y0 + u * 0.54))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.76, y: y0 + u * 0.28))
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

// MARK: - Layer 2F: Master Qi Baishi Ink-and-Color Xieyi ("水墨风 · 齐白石花青朱砂山水")
// Features:
//   - Dedicated Nano Banana Master Qi Baishi (山水十二条屏 / 借山图) bold xieyi artworks (<peak>_inkwash.png)
//   - Pigment-preserving optical re-lighting: Cinnabar & Flower-Blue Dawn / Misty Flower-Blue Dusk / Moonlit Jiao-Mo & Subtle Cinnabar Night
//   - Real-time mountain-alpha-masked optical sunrise wash, moving dawn terminator mist (mirrored on lakes),
//     silvery nocturnal moonlight sheen, raw Xuan paper fibers, and tall vertical Chinese Scholar Vermilion Seal

struct InkWashMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let pineSootInk = Color(red: 0.08, green: 0.09, blue: 0.11)
    private let xuanIvory = Color(red: 0.95, green: 0.93, blue: 0.87)
    private let tengHuangGold = Color(red: 0.98, green: 0.82, blue: 0.48)
    private let ochreMist = Color(red: 0.90, green: 0.64, blue: 0.34)
    private let scholarSealRed = Color(red: 0.74, green: 0.18, blue: 0.15)

    var body: some View {
        let artwork = MountainAssetRegistry.shared.inkWashArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow

        let yPushRatio = ukiyoEVerticalShift(peakTopNormalized: artwork.peakTopNormalized, frameShape: style.frameShape)
        let effectivePeakTop = min(0.65, artwork.peakTopNormalized + yPushRatio)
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
        let nightInkMix = min(1.0, max(0.0, (0.28 - daylightMix) / 0.28))
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.08) / 0.72))
        let lunarLightMix = min(1.0, max(0.0, (0.55 - daylightMix) / 0.45))
        let lightBreath = 0.94 + 0.06 * sin(phase * 0.48)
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
                // 1. Back Layer: Classical Song Ran-Tian ("染天留白") Smoky Ink Zenith & Drifting Xuan Cloud Mist
                Canvas { ctx, size in
                    drawInkWashSky(
                        ctx: &ctx,
                        size: size,
                        daylightMix: daylightMix,
                        nightInkMix: nightInkMix,
                        phase: phase
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Shadowed / Twilight Ink-Wash & Pine-Soot Nocturnal Ink Base
                switch style.emptyStyle {
                case .frostedSnow:
                    if let twImg = artwork.twilight {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(1.0 - 0.65 * nightInkMix)
                    }
                    if let nightImg = artwork.night, nightInkMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(nightInkMix * 0.88)
                    }

                case .obsidianVoid:
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .brightness(-0.20)
                            .contrast(1.14)
                    }

                case .hollowWire:
                    if let twImg = artwork.twilight, nightInkMix < 0.98 {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(1.0 - nightInkMix * 0.92)
                    }
                    if let nightImg = artwork.night, nightInkMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(nightInkMix)
                    }
                }

                // 3. Sunlit Qianjiang Ink-Wash Alpenglow Layer ("浅绛淡金" — mirrored cleanly on Song ink lakes!)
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

                // 3.5. Real-Time Mountain-Alpha-Masked Optical Qianjiang Sunlight, Terminator Mist & Moonlight
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink
                        ? Color(red: 1.00, green: 0.82, blue: 0.78)
                        : tengHuangGold
                    let sunEdge = isPink
                        ? Color(red: 0.92, green: 0.62, blue: 0.62)
                        : ochreMist

                    ZStack {
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.18 * sunLightMix * lightBreath), location: 0.00),
                                    .init(color: sunEdge.opacity(0.09 * sunLightMix * lightBreath), location: 0.48),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.03),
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

                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: inkTerminatorStops(
                                    center: termCutNorm,
                                    strength: 0.17 * terminatorStrength * lightBreath
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: inkTerminatorStops(
                                        center: reflCutNorm,
                                        strength: 0.12 * terminatorStrength * lightBreath
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        if lunarLightMix > 0.01 {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.40)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: Color(red: 0.80, green: 0.87, blue: 0.95).opacity(0.22 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: Color(red: 0.48, green: 0.60, blue: 0.74).opacity(0.10 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.74, y: peakTopCG + 0.04),
                                startRadius: 4,
                                endRadius: minDim * 0.60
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

                    // Focused Raw Xuan-Ivory Summit Sun Catchlight
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: xuanIvory.opacity(0.13 * sunLightMix * lightBreath), location: 0.00),
                                .init(color: tengHuangGold.opacity(0.06 * sunLightMix * lightBreath), location: 0.48),
                                .init(color: .clear, location: 1.00)
                            ]),
                            center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.01),
                            startRadius: 1,
                            endRadius: minDim * 0.26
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

                // 4. Foreground Layer: Subtle Grounding, Raw Xuan Paper Grain & Tall Chinese Scholar Vermilion Seal
                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)
                    ctx.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: .clear, location: 0.89),
                                .init(color: Color(red: 0.05, green: 0.06, blue: 0.07).opacity(0.22), location: 1.00)
                            ]),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )

                    drawXuanPaperGrain(ctx: &ctx, size: size, nightInkMix: nightInkMix)
                    drawScholarVerticalSeal(ctx: &ctx, size: size, isCircle: style.frameShape == .circle, nightInkMix: nightInkMix)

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
                            intensity: 0.16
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

    private func inkTerminatorStops(center: Double, strength: Double) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.072
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.36)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.36)
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: tengHuangGold.opacity(strength * 0.56), location: midLo),
            .init(color: xuanIvory.opacity(strength), location: c),
            .init(color: ochreMist.opacity(strength * 0.38), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    private func drawInkWashSky(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        nightInkMix: Double,
        phase: Double
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let dayMix = 1.0 - nightInkMix
        // Soft Song Ran-Tian smoky ink wash at zenith fading swiftly into bright aged Xuan-paper Liubai
        let zenithInk = pineSootInk.opacity(0.24 * dayMix + 0.28 * nightInkMix)
        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: zenithInk, location: 0.00),
                    .init(color: zenithInk.opacity(0.26), location: 0.20),
                    .init(color: .clear, location: 0.38),
                    .init(color: xuanIvory.opacity(0.26 * dayMix * min(1.0, daylightMix * 1.25 + 0.25)), location: 0.54),
                    .init(color: .clear, location: 0.74)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )

        // Two gossamer horizontal drifting Song ink-mist ribbons ("留白云岚") gliding gently behind the ridges
        let mistTint = nightInkMix > 0.5
            ? Color(red: 0.62, green: 0.70, blue: 0.80)
            : xuanIvory
        let mistVis = 0.14 * dayMix + 0.06 * nightInkMix
        for idx in 0..<2 {
            let dir: Double = (idx == 0) ? 1.0 : -1.0
            let driftX = CGFloat(sin(phase * (0.14 + Double(idx) * 0.05) * dir + Double(idx) * 1.9) * 0.08) * size.width
            let cy = size.height * CGFloat(0.41 + Double(idx) * 0.12)
            let cx = size.width * CGFloat(0.38 + Double(idx) * 0.24) + driftX
            let rx = size.width * CGFloat(0.42 + Double(idx) * 0.10)
            let ry = size.height * CGFloat(0.065 + Double(idx) * 0.02)
            let veilRect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2.0, height: ry * 2.0)
            ctx.fill(
                Path(ellipseIn: veilRect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: mistTint.opacity(mistVis * (idx == 0 ? 1.0 : 0.78)), location: 0.00),
                        .init(color: mistTint.opacity(mistVis * 0.35), location: 0.55),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 2,
                    endRadius: rx
                )
            )
        }
    }

    private func drawXuanPaperGrain(ctx: inout GraphicsContext, size: CGSize, nightInkMix: Double) {
        let count = 30
        let tint = nightInkMix > 0.5
            ? Color(red: 0.76, green: 0.82, blue: 0.90).opacity(0.032)
            : xuanIvory.opacity(0.044)
        for i in 0..<count {
            let seed = Double(i * 41 + 19)
            let y = size.height * CGFloat((Double(i) + 0.5) / Double(count))
            let x0 = size.width * CGFloat(0.03 + 0.18 * (sin(seed) * 0.5 + 0.5))
            let segW = size.width * CGFloat(0.24 + 0.50 * (cos(seed * 1.29) * 0.5 + 0.5))
            var fiber = Path()
            fiber.move(to: CGPoint(x: x0, y: y))
            fiber.addLine(to: CGPoint(x: min(size.width * 0.97, x0 + segW), y: y + CGFloat(sin(seed * 1.9)) * 0.8))
            ctx.stroke(fiber, with: .color(tint), lineWidth: 0.52)
        }
    }

    /// Authentic narrow vertical Chinese Scholar Vermilion Seal ("朱文闲章 · 金山")
    private func drawScholarVerticalSeal(
        ctx: inout GraphicsContext,
        size: CGSize,
        isCircle: Bool,
        nightInkMix: Double
    ) {
        let minDim = min(size.width, size.height)
        let sealW = max(10.5, min(13.5, minDim * 0.050))
        let sealH = sealW * 1.78
        let center: CGPoint = isCircle
            ? CGPoint(x: size.width * 0.795, y: size.height * 0.775)
            : CGPoint(x: size.width - sealW * 0.95 - 11.0, y: size.height - sealH * 0.75 - 10.0)

        let rect = CGRect(x: center.x - sealW * 0.5, y: center.y - sealH * 0.5, width: sealW, height: sealH)
        let op = 0.84 - 0.24 * nightInkMix
        let outer = Path(roundedRect: rect, cornerRadius: 1.8)
        ctx.fill(outer, with: .color(scholarSealRed.opacity(op)))
        ctx.stroke(outer, with: .color(Color(red: 0.44, green: 0.08, blue: 0.06).opacity(0.62 * op)), lineWidth: 0.60)

        let inner = rect.insetBy(dx: 1.5, dy: 1.6)
        ctx.stroke(Path(roundedRect: inner, cornerRadius: 0.9), with: .color(xuanIvory.opacity(0.84 * op)), lineWidth: 0.62)

        let u = inner.width
        let v = inner.height
        let x0 = inner.minX
        let y0 = inner.minY
        var glyph = Path()
        // Upper carved seal-script "金" crown + bars
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.12))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.18, y: y0 + v * 0.28))
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.12))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.82, y: y0 + v * 0.28))
        glyph.move(to: CGPoint(x: x0 + u * 0.26, y: y0 + v * 0.34))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.74, y: y0 + v * 0.34))
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.24))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.48))
        glyph.move(to: CGPoint(x: x0 + u * 0.20, y: y0 + v * 0.48))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.80, y: y0 + v * 0.48))
        // Lower carved seal-script "山" trident
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.59))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.87))
        glyph.move(to: CGPoint(x: x0 + u * 0.22, y: y0 + v * 0.69))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.22, y: y0 + v * 0.87))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.78, y: y0 + v * 0.87))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.78, y: y0 + v * 0.69))

        ctx.stroke(
            glyph,
            with: .color(xuanIvory.opacity(0.88 * op)),
            style: StrokeStyle(lineWidth: 0.78, lineCap: .square, lineJoin: .miter)
        )
    }
}

// MARK: - Layer 2G: Imperial Song Dynasty Gongbi Blue-Green & Gold Painting ("工笔画 · 宋代青绿金碧")
// Features:
//   - Dedicated Nano Banana Wang Ximeng / Zhao Boju Blue-Green & Mud-Gold Gongbi artworks (<peak>_gongbi.png)
//   - Zero-blur optical re-lighting: 24K Mud-Gold Dawn / Azurite-Jade Twilight / Deep Lapis Silk Night
//   - Real-time mountain-alpha-masked optical sunrise wash, moving golden-silk terminator ribbon (mirrored on lakes),
//     mineral jade moonlight sheen, fine Song silk weave, and Song Court double-border Vermilion Seal

struct GongbiMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let phase: Double

    private let songTealDark = Color(red: 0.08, green: 0.20, blue: 0.24)
    private let imperialSilk = Color(red: 0.96, green: 0.91, blue: 0.78)
    private let mudGold = Color(red: 1.00, green: 0.81, blue: 0.42)
    private let ochreGold = Color(red: 0.94, green: 0.62, blue: 0.28)
    private let courtSealRed = Color(red: 0.78, green: 0.20, blue: 0.16)

    var body: some View {
        let artwork = MountainAssetRegistry.shared.gongbiArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow

        let yPushRatio = ukiyoEVerticalShift(peakTopNormalized: artwork.peakTopNormalized, frameShape: style.frameShape)
        let effectivePeakTop = min(0.65, artwork.peakTopNormalized + yPushRatio)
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
        let silkNightMix = min(1.0, max(0.0, (0.28 - daylightMix) / 0.28))
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.08) / 0.72))
        let lunarLightMix = min(1.0, max(0.0, (0.55 - daylightMix) / 0.45))
        let lightBreath = 0.94 + 0.06 * sin(phase * 0.50)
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
                // 1. Back Layer: Imperial Song Silk-Teal Zenith Wash & Antique Golden-Silk Horizon Glow
                Canvas { ctx, size in
                    drawGongbiSilkSky(
                        ctx: &ctx,
                        size: size,
                        daylightMix: daylightMix,
                        silkNightMix: silkNightMix
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Shadowed / Twilight Mineral Azurite-Jade & Deep Lapis Silk Night Base
                switch style.emptyStyle {
                case .frostedSnow:
                    if let twImg = artwork.twilight {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(1.0 - 0.65 * silkNightMix)
                    }
                    if let nightImg = artwork.night, silkNightMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(silkNightMix * 0.88)
                    }

                case .obsidianVoid:
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .brightness(-0.22)
                            .contrast(1.12)
                    }

                case .hollowWire:
                    if let twImg = artwork.twilight, silkNightMix < 0.98 {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(1.0 - silkNightMix * 0.92)
                    }
                    if let nightImg = artwork.night, silkNightMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(silkNightMix)
                    }
                }

                // 3. Sunlit Imperial Jinbi ("金碧山水") 24K Mud-Gold & Mineral Malachite/Azurite Peak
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

                // 3.5. Real-Time Mountain-Alpha-Masked Optical 24K Mud-Gold Sunlight & Jade Moonlight
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink
                        ? Color(red: 1.00, green: 0.72, blue: 0.64)
                        : mudGold
                    let sunEdge = isPink
                        ? Color(red: 0.94, green: 0.50, blue: 0.54)
                        : ochreGold

                    ZStack {
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.28 * sunLightMix * lightBreath), location: 0.00),
                                    .init(color: sunEdge.opacity(0.15 * sunLightMix * lightBreath), location: 0.48),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.03),
                                startRadius: 2,
                                endRadius: minDim * 0.60
                            )
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: warmStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }

                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: gongbiTerminatorStops(
                                    center: termCutNorm,
                                    strength: 0.24 * terminatorStrength * lightBreath
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: gongbiTerminatorStops(
                                        center: reflCutNorm,
                                        strength: 0.16 * terminatorStrength * lightBreath
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        if lunarLightMix > 0.01 {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.42)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: Color(red: 0.74, green: 0.90, blue: 0.96).opacity(0.24 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: Color(red: 0.34, green: 0.66, blue: 0.74).opacity(0.11 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.74, y: peakTopCG + 0.04),
                                startRadius: 4,
                                endRadius: minDim * 0.60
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

                    // Focused Clam-Shell White & 24K Mud-Gold Summit Daylight Catchlight
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: imperialSilk.opacity(0.18 * sunLightMix * lightBreath), location: 0.00),
                                .init(color: mudGold.opacity(0.10 * sunLightMix * lightBreath), location: 0.46),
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
                }

                // 4. Foreground Layer: Subtle Grounding, Imperial Song Silk Weave & Court Vermilion Seal
                Canvas { ctx, size in
                    let rect = CGRect(origin: .zero, size: size)
                    ctx.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(stops: [
                                .init(color: .clear, location: 0.87),
                                .init(color: Color(red: 0.03, green: 0.08, blue: 0.11).opacity(0.30), location: 1.00)
                            ]),
                            startPoint: CGPoint(x: size.width * 0.5, y: 0),
                            endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                        )
                    )

                    drawImperialSilkWeave(ctx: &ctx, size: size, silkNightMix: silkNightMix)
                    drawSongCourtSeal(ctx: &ctx, size: size, isCircle: style.frameShape == .circle, silkNightMix: silkNightMix)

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

    private func gongbiTerminatorStops(center: Double, strength: Double) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.068
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.36)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.36)
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: mudGold.opacity(strength * 0.64), location: midLo),
            .init(color: imperialSilk.opacity(strength), location: c),
            .init(color: ochreGold.opacity(strength * 0.46), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    private func drawGongbiSilkSky(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        silkNightMix: Double
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let dayMix = 1.0 - silkNightMix
        let zenithSilk = songTealDark.opacity(0.32 * dayMix + 0.26 * silkNightMix)
        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: zenithSilk, location: 0.00),
                    .init(color: zenithSilk.opacity(0.30), location: 0.21),
                    .init(color: .clear, location: 0.40),
                    .init(color: imperialSilk.opacity(0.20 * dayMix * min(1.0, daylightMix * 1.3)), location: 0.56),
                    .init(color: .clear, location: 0.74)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )
    }

    /// Ultra-fine orthogonal Song Imperial Silk ("熟绢") warp & weft shimmer
    private func drawImperialSilkWeave(ctx: inout GraphicsContext, size: CGSize, silkNightMix: Double) {
        let tint = silkNightMix > 0.5
            ? Color(red: 0.72, green: 0.88, blue: 0.92).opacity(0.022)
            : imperialSilk.opacity(0.030)
        let hLines = 24
        for i in 0..<hLines {
            let y = size.height * CGFloat((Double(i) + 0.5) / Double(hLines))
            var p = Path()
            p.move(to: CGPoint(x: 0, y: y))
            p.addLine(to: CGPoint(x: size.width, y: y))
            ctx.stroke(p, with: .color(tint), lineWidth: 0.40)
        }
        let vLines = 18
        for j in 0..<vLines {
            let x = size.width * CGFloat((Double(j) + 0.5) / Double(vLines))
            var p = Path()
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x, y: size.height))
            ctx.stroke(p, with: .color(tint.opacity(0.65)), lineWidth: 0.35)
        }
    }

    /// Traditional Song Court Double-Border Oval-Corner Vermilion Seal ("御藏朱印 · 金山")
    private func drawSongCourtSeal(
        ctx: inout GraphicsContext,
        size: CGSize,
        isCircle: Bool,
        silkNightMix: Double
    ) {
        let minDim = min(size.width, size.height)
        let sealW = max(12.0, min(15.5, minDim * 0.056))
        let sealH = sealW * 1.38
        let center: CGPoint = isCircle
            ? CGPoint(x: size.width * 0.790, y: size.height * 0.780)
            : CGPoint(x: size.width - sealW * 0.95 - 10.5, y: size.height - sealH * 0.82 - 10.0)

        let rect = CGRect(x: center.x - sealW * 0.5, y: center.y - sealH * 0.5, width: sealW, height: sealH)
        let op = 0.86 - 0.22 * silkNightMix
        let outer = Path(roundedRect: rect, cornerRadius: 3.4)
        ctx.fill(outer, with: .color(courtSealRed.opacity(op)))
        ctx.stroke(outer, with: .color(mudGold.opacity(0.42 * op)), lineWidth: 0.65)

        let inner = rect.insetBy(dx: 1.8, dy: 1.8)
        ctx.stroke(Path(roundedRect: inner, cornerRadius: 2.0), with: .color(imperialSilk.opacity(0.86 * op)), lineWidth: 0.66)

        let u = inner.width
        let v = inner.height
        let x0 = inner.minX
        let y0 = inner.minY
        var glyph = Path()
        // Fine Song court "山" + twin "金" seal lines
        glyph.move(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.14))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.50, y: y0 + v * 0.50))
        glyph.move(to: CGPoint(x: x0 + u * 0.24, y: y0 + v * 0.26))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.24, y: y0 + v * 0.50))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.76, y: y0 + v * 0.50))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.76, y: y0 + v * 0.26))
        glyph.move(to: CGPoint(x: x0 + u * 0.22, y: y0 + v * 0.66))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.78, y: y0 + v * 0.66))
        glyph.move(to: CGPoint(x: x0 + u * 0.30, y: y0 + v * 0.82))
        glyph.addLine(to: CGPoint(x: x0 + u * 0.70, y: y0 + v * 0.82))

        ctx.stroke(
            glyph,
            with: .color(imperialSilk.opacity(0.90 * op)),
            style: StrokeStyle(lineWidth: 0.82, lineCap: .square, lineJoin: .miter)
        )
    }
}

// MARK: - Layer 2H: Claude Monet Impressionism × Liquid Glass ("莫奈印象 · 流动折射玻璃")
// Features:
//   - Dedicated Nano Banana Claude Monet en plein air broken-color oil artworks (<peak>_monet.png)
//   - Zero-blur chromatic Impressionist re-lighting: Mont Kolsaas Rose-Gold Dawn / Rouen Violet Twilight / Giverny Moonlit Nocturne
//   - Layered natively over macOS Liquid Glass lens refraction + analytical SDF thick-glass bezel & Cauchy prismatic edge caustics
//   - Curved optical glass cover sheen, subtle Fresnel lens specular sweep, & internal dispersive meniscus bounce

struct MonetGlassMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let glassOpacity: Double
    let glassRefraction: Double
    let phase: Double

    private let monetRoseGold = Color(red: 0.99, green: 0.76, blue: 0.64)
    private let monetApricot = Color(red: 1.00, green: 0.80, blue: 0.56)
    private let monetCreamLight = Color(red: 1.00, green: 0.96, blue: 0.88)
    private let monetLavender = Color(red: 0.68, green: 0.66, blue: 0.94)
    private let monetPeriwinkle = Color(red: 0.56, green: 0.68, blue: 0.96)
    private let monetIndigo = Color(red: 0.12, green: 0.16, blue: 0.34)

    var body: some View {
        let artwork = MountainAssetRegistry.shared.monetArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow
        let frost = min(1.0, max(0.0, glassOpacity))
        let refract = min(1.0, max(0.0, glassRefraction))
        // Translucent Monet oil-in-glass opacity: lets a poetic whisper of desktop glass light breathe through at low frost!
        let oilAlpha = 0.80 + 0.18 * frost

        let yPushRatio = ukiyoEVerticalShift(peakTopNormalized: artwork.peakTopNormalized, frameShape: style.frameShape)
        let effectivePeakTop = min(0.65, artwork.peakTopNormalized + yPushRatio)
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
        let nightMix = min(1.0, max(0.0, (0.28 - daylightMix) / 0.28))
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.08) / 0.72))
        let lunarLightMix = min(1.0, max(0.0, (0.55 - daylightMix) / 0.45))
        let lightBreath = 0.94 + 0.06 * sin(phase * 0.46)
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
                // 1. Back Layer: Dreamy Monet Pastel Atmospheric Mist Glaze (transparent enough to preserve live desktop glass refraction!)
                Canvas { ctx, size in
                    drawMonetAtmosphericMist(
                        ctx: &ctx,
                        size: size,
                        daylightMix: daylightMix,
                        nightMix: nightMix,
                        frost: frost,
                        isPink: isPink
                    )
                }
                .frame(width: w, height: h)
                .allowsHitTesting(false)

                // 2. Shadowed Rouen Cobalt-Violet Twilight & Giverny Moonlit Nocturne Base
                switch style.emptyStyle {
                case .frostedSnow:
                    if let twImg = artwork.twilight {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(oilAlpha * (1.0 - 0.68 * nightMix))
                    }
                    if let nightImg = artwork.night, nightMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(oilAlpha * nightMix * 0.92)
                    }

                case .obsidianVoid:
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .brightness(-0.14)
                            .contrast(1.10)
                            .opacity(oilAlpha * 0.90)
                    }

                case .hollowWire:
                    // Ethereal translucent Impressionist glass ghost in the unlit zone — maximizes desktop refraction!
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(0.32 + 0.24 * frost)
                    }
                }

                // 3. Sunlit Monet Impressionist Impasto Layer (mirrored cleanly on alpine lakes!)
                if let litImg = artwork.lit, fraction > 0.005 {
                    Image(nsImage: litImg)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(width: w, height: h).offset(y: yOffset).clipped()
                        .opacity(oilAlpha)
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: warmStops),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: w, height: h)
                        )
                }

                // 3.5. Real-Time Mountain-Alpha-Masked Monet Rose-Gold Sunrise, Impressionist Terminator & Giverny Moonlight
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink ? monetRoseGold : monetApricot
                    let sunEdge = isPink
                        ? Color(red: 0.96, green: 0.58, blue: 0.72)
                        : Color(red: 0.98, green: 0.64, blue: 0.48)

                    ZStack {
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.28 * sunLightMix * lightBreath), location: 0.00),
                                    .init(color: sunEdge.opacity(0.13 * sunLightMix * lightBreath), location: 0.50),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.03),
                                startRadius: 2,
                                endRadius: minDim * 0.58
                            )
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: warmStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }

                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: monetTerminatorStops(
                                    center: termCutNorm,
                                    strength: 0.24 * terminatorStrength * lightBreath,
                                    isPink: isPink
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: monetTerminatorStops(
                                        center: reflCutNorm,
                                        strength: 0.16 * terminatorStrength * lightBreath,
                                        isPink: isPink
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        if lunarLightMix > 0.01 {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.38)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: monetPeriwinkle.opacity(0.26 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: monetLavender.opacity(0.14 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.74, y: peakTopCG + 0.04),
                                startRadius: 4,
                                endRadius: minDim * 0.62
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

                    // Luminous Impressionist Impasto Summit Catchlight
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: monetCreamLight.opacity(0.20 * sunLightMix * lightBreath), location: 0.00),
                                .init(color: sunCore.opacity(0.09 * sunLightMix * lightBreath), location: 0.48),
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

                // 4. Foreground Optical Glass Overlay ("叠加玻璃光学层"):
                // Curved crystal-glass specular sweep, internal Fresnel meniscus glare, & subtle prismatic refraction
                Canvas { ctx, size in
                    drawMonetGlassSurfaceOverlay(
                        ctx: &ctx,
                        size: size,
                        daylightMix: daylightMix,
                        nightMix: nightMix,
                        frost: frost,
                        refract: refract,
                        phase: phase,
                        isCircle: style.frameShape == .circle,
                        isPink: isPink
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

    private func monetTerminatorStops(center: Double, strength: Double, isPink: Bool) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.072
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.36)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.36)
        let warmHue = isPink ? monetRoseGold : monetApricot
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: warmHue.opacity(strength * 0.68), location: midLo),
            .init(color: monetCreamLight.opacity(strength), location: c),
            .init(color: monetLavender.opacity(strength * 0.45), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    /// Dreamy, airy Monet pastel atmospheric mist behind the mountain (keeps glass translucency crisp & luminous)
    private func drawMonetAtmosphericMist(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        nightMix: Double,
        frost: Double,
        isPink: Bool
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let dayMix = 1.0 - nightMix
        let hazeAlpha = (0.12 + 0.14 * frost) * dayMix * min(1.0, daylightMix * 1.25)
        let hazeTint = isPink ? monetRoseGold : Color(red: 0.98, green: 0.86, blue: 0.78)
        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: monetIndigo.opacity(0.14 * nightMix + 0.06 * dayMix), location: 0.00),
                    .init(color: .clear, location: 0.28),
                    .init(color: hazeTint.opacity(hazeAlpha), location: 0.56),
                    .init(color: monetLavender.opacity(0.10 * dayMix + 0.08 * nightMix), location: 0.82),
                    .init(color: .clear, location: 1.00)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )
    }

    /// Crystal-clear curved optical glass cover sheen, Fresnel specular reflection, and subsurface caustic meniscus over Monet
    private func drawMonetGlassSurfaceOverlay(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        nightMix: Double,
        frost: Double,
        refract: Double,
        phase: Double,
        isCircle: Bool,
        isPink: Bool
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let minDim = min(size.width, size.height)
        let shimmer = 0.92 + 0.08 * sin(phase * 0.42)
        let rGain = 0.45 + 0.75 * refract

        // 1. Subtle lower glass grounding depth so the thick crystal lens feels physically seated
        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .clear, location: 0.84),
                    .init(color: monetIndigo.opacity(0.18 + 0.10 * nightMix), location: 1.00)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )

        // 2. Curved Optical Glass Cover Specular Glint (upper-left to mid-right sweeping crystal dome reflection)
        ctx.drawLayer { gloss in
            gloss.blendMode = .screen
            let sweepDrift = CGFloat(sin(phase * 0.28)) * size.width * 0.015
            var dome = Path()
            dome.move(to: CGPoint(x: -size.width * 0.06, y: size.height * 0.02))
            dome.addLine(to: CGPoint(x: size.width * 0.86, y: -size.height * 0.04))
            dome.addQuadCurve(
                to: CGPoint(x: -size.width * 0.06, y: size.height * 0.48),
                control: CGPoint(x: size.width * 0.34 + sweepDrift, y: size.height * 0.24)
            )
            dome.closeSubpath()

            gloss.fill(
                dome,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color.white.opacity(0.15 * rGain * shimmer), location: 0.00),
                        .init(color: monetCreamLight.opacity(0.065 * rGain * shimmer), location: 0.42),
                        .init(color: .clear, location: 1.00)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.08, y: 0),
                    endPoint: CGPoint(x: size.width * 0.54, y: size.height * 0.46)
                )
            )

            // 3. Delicate Diagonal Crystal Prism Ribbon (refraction-responsive specular light streak across cover glass)
            var ribbon = Path()
            let rx0 = size.width * 0.14 + sweepDrift
            ribbon.move(to: CGPoint(x: rx0, y: 0))
            ribbon.addLine(to: CGPoint(x: rx0 + size.width * 0.20, y: 0))
            ribbon.addLine(to: CGPoint(x: rx0 - size.width * 0.12, y: size.height * 0.72))
            ribbon.addLine(to: CGPoint(x: rx0 - size.width * 0.26, y: size.height * 0.62))
            ribbon.closeSubpath()
            gloss.fill(
                ribbon,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color.white.opacity(0.095 * refract * shimmer), location: 0.00),
                        .init(color: (isPink ? monetRoseGold : Color(red: 0.84, green: 0.94, blue: 1.00)).opacity(0.045 * refract), location: 0.52),
                        .init(color: .clear, location: 1.00)
                    ]),
                    startPoint: CGPoint(x: rx0 + size.width * 0.05, y: 0),
                    endPoint: CGPoint(x: rx0 - size.width * 0.18, y: size.height * 0.68)
                )
            )

            // 4. Lower-Right Internal Total-Internal-Reflection (TIR) Crystal Bounce & Chromatic Prism Kiss
            let tirCenter = CGPoint(
                x: size.width * (isCircle ? 0.76 : 0.84),
                y: size.height * (isCircle ? 0.80 : 0.88)
            )
            let warmBounce = isPink ? monetRoseGold : monetApricot
            let bounceColor = (nightMix > 0.5) ? monetPeriwinkle : warmBounce
            gloss.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: bounceColor.opacity(0.14 * rGain * (0.45 + 0.55 * daylightMix)), location: 0.00),
                        .init(color: Color(red: 0.64, green: 0.88, blue: 1.00).opacity(0.075 * rGain), location: 0.45),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: tirCenter,
                    startRadius: 2,
                    endRadius: minDim * 0.36
                )
            )

            // 5. Micro Frosted-Glass Subsurface Mist Sheen (subtle tactile glass milkiness scaling gently with frost)
            if frost > 0.08 {
                let mistA = 0.045 * frost
                gloss.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.white.opacity(mistA), location: 0.00),
                            .init(color: .clear, location: 0.36),
                            .init(color: monetLavender.opacity(mistA * 0.65), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )
            }
        }
    }
}

// MARK: - Layer 2I: Ultra-Impressionist Colored-Glass Prism Monet ("琉璃莫奈 · 印象彩玻折射反射")
// Features:
//   - Dedicated Nano Banana late-Claude-Monet (Rouen / Venice / Giverny) bold broken-color impasto artworks (<peak>_monet_prism.png)
//   - Per-pixel optical glass engine: smooth convex brush-dome normals, Cauchy R/G/B chromatic refraction,
//     Beer-Lambert translucent crystal alpha (0.38..0.98), and dual dielectric + jewel-tinted Fresnel reflections
//   - Real-time SwiftUI optics driven live by Frost / Refraction / Darkness sliders & quota:
//     colored-glass caustic light spill onto surrounding Liquid Glass, live chromatic prism dispersion split,
//     Beer-Lambert desktop transmission, and gliding curved glass reflections masked to the colored facets

struct MonetPrismGlassMountainLayer: View {
    let style: WidgetStyleMix
    let fraction: Double
    let glassOpacity: Double
    let glassRefraction: Double
    let phase: Double

    private let prismCoral = Color(red: 1.00, green: 0.64, blue: 0.62)
    private let prismAmber = Color(red: 1.00, green: 0.80, blue: 0.44)
    private let prismAqua = Color(red: 0.46, green: 0.88, blue: 0.94)
    private let prismAmethyst = Color(red: 0.68, green: 0.56, blue: 0.98)
    private let prismIndigo = Color(red: 0.14, green: 0.20, blue: 0.44)
    private let prismCrystal = Color(red: 1.00, green: 0.97, blue: 0.94)

    var body: some View {
        let artwork = MountainAssetRegistry.shared.monetPrismArtwork(for: style.peak)
        let isPink = style.peak.isPinkAlpenglow

        let yPushRatio = ukiyoEVerticalShift(peakTopNormalized: artwork.peakTopNormalized, frameShape: style.frameShape)
        let effectivePeakTop = min(0.65, artwork.peakTopNormalized + yPushRatio)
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
        let nightMix = min(1.0, max(0.0, (0.30 - daylightMix) / 0.30))
        let sunLightMix = min(1.0, max(0.0, (daylightMix - 0.06) / 0.74))
        let lunarLightMix = min(1.0, max(0.0, (0.56 - daylightMix) / 0.46))
        let lightBreath = 0.94 + 0.06 * sin(phase * 0.42)
        let frost = min(1.0, max(0.0, glassOpacity))
        let refract = min(1.0, max(0.0, glassRefraction))

        // Frost modulates crystal clarity (0.72 crystal clear -> 1.00 opalescent Lalique stained glass)
        let glassBodyAlpha = 0.72 + 0.28 * frost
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
            let causticImage: NSImage? = (daylightMix > 0.42) ? (artwork.lit ?? artwork.twilight) : (nightMix > 0.55 ? (artwork.night ?? artwork.twilight) : (artwork.twilight ?? artwork.lit))

            ZStack {
                // 1. Back Layer: Colored-Glass Refracted Caustic Projection onto the Surrounding Clear Liquid Glass
                // Light passing through the colored Impressionist glass casts vivid chromatic caustics outward!
                if let cImg = causticImage, refract > 0.04 {
                    let rayDX: CGFloat = CGFloat((daylightMix > 0.30 ? 5.2 : -4.6) * refract) + CGFloat(sin(phase * 0.30)) * 1.6
                    let rayDY: CGFloat = CGFloat(5.4 + 4.0 * refract)
                    Image(nsImage: cImg)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(width: w, height: h).offset(x: rayDX, y: yOffset + rayDY)
                        .blur(radius: CGFloat(8.5 + 4.5 * refract))
                        .opacity((0.28 + 0.34 * refract) * (0.62 + 0.38 * daylightMix) * lightBreath)
                        .blendMode(.screen)
                        .clipped()
                        .allowsHitTesting(false)
                }

                // 2. Beer-Lambert Live Desktop Stained-Glass Transmission Pass
                // Bright desktop colors behind LiquidGlassBackdropLayer physically illuminate the translucent stained glass!
                if let stainImg = (daylightMix > 0.35 ? artwork.lit : artwork.twilight) ?? artwork.night {
                    Image(nsImage: stainImg)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(width: w, height: h).offset(y: yOffset).clipped()
                        .opacity(0.36 * (1.0 - 0.36 * frost) * (0.50 + 0.50 * refract))
                        .blendMode(.overlay)
                        .allowsHitTesting(false)
                }

                // 3. Shadowed Colored-Glass Body (Twilight Sapphire Glass & Moonlit Venetian Crystal)
                switch style.emptyStyle {
                case .frostedSnow:
                    if let twImg = artwork.twilight {
                        Image(nsImage: twImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(glassBodyAlpha * (1.0 - 0.68 * nightMix))
                    }
                    if let nightImg = artwork.night, nightMix > 0.01 {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(glassBodyAlpha * nightMix * 0.94)
                    }

                case .obsidianVoid:
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .brightness(-0.14)
                            .contrast(1.14)
                            .opacity(glassBodyAlpha * 0.88)
                    }

                case .hollowWire:
                    // Ultra-sheer translucent colored glass ghost in the unlit zone — maximizes live desktop refraction!
                    if let nightImg = artwork.night {
                        Image(nsImage: nightImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                            .opacity(0.22 + 0.24 * frost)
                    }
                }

                // 4. Sunlit Colored-Glass Prism Body (mirrored cleanly on alpine lakes!)
                if let litImg = artwork.lit, fraction > 0.005 {
                    Image(nsImage: litImg)
                        .resizable().aspectRatio(contentMode: .fill)
                        .frame(width: w, height: h).offset(y: yOffset).clipped()
                        .opacity(glassBodyAlpha)
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: warmStops),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: w, height: h)
                        )
                }

                // 5. Live 3-Band Cauchy Chromatic Prism Dispersion Split inside Colored Glass (responds LIVE to Refraction slider!)
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night, refract > 0.05 {
                    let dispImg = (daylightMix > 0.35 ? artwork.lit : artwork.twilight) ?? mtnMask
                    let splitPx = CGFloat(1.6 + 3.8 * refract)
                    let drift = CGFloat(sin(phase * 0.34)) * 0.55
                    ZStack {
                        Image(nsImage: dispImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h)
                            .offset(x: splitPx + drift, y: yOffset + splitPx * 0.68)
                            .colorMultiply(Color(red: 1.00, green: 0.66, blue: 0.62))
                            .opacity(0.24 * refract * lightBreath)
                        Image(nsImage: dispImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h)
                            .offset(x: (splitPx * 0.38) - drift * 0.4, y: yOffset - splitPx * 0.32)
                            .colorMultiply(Color(red: 0.68, green: 1.00, blue: 0.78))
                            .opacity(0.12 * refract * lightBreath)
                        Image(nsImage: dispImg)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h)
                            .offset(x: -(splitPx + drift), y: yOffset - splitPx * 0.54)
                            .colorMultiply(Color(red: 0.54, green: 0.88, blue: 1.00))
                            .opacity(0.23 * refract * lightBreath)
                    }
                    .frame(width: w, height: h)
                    .clipped()
                    .mask(
                        Image(nsImage: mtnMask)
                            .resizable().aspectRatio(contentMode: .fill)
                            .frame(width: w, height: h).offset(y: yOffset).clipped()
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)
                }

                // 6. Mountain-Alpha-Masked Gliding Colored-Glass Fresnel Reflections, Alpenglow Prism & Terminator
                if let mtnMask = artwork.lit ?? artwork.twilight ?? artwork.night {
                    let sunCore = isPink ? prismCoral : prismAmber
                    let sunEdge = isPink
                        ? Color(red: 0.98, green: 0.56, blue: 0.76)
                        : Color(red: 1.00, green: 0.60, blue: 0.46)

                    ZStack {
                        if sunLightMix > 0.01 {
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: sunCore.opacity(0.30 * sunLightMix * lightBreath), location: 0.00),
                                    .init(color: sunEdge.opacity(0.15 * sunLightMix * lightBreath), location: 0.50),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: haloUnitX, y: peakTopCG + 0.03),
                                startRadius: 2,
                                endRadius: minDim * 0.62
                            )
                            .mask(
                                LinearGradient(
                                    gradient: Gradient(stops: warmStops),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }

                        if terminatorStrength > 0.02 {
                            LinearGradient(
                                gradient: Gradient(stops: prismTerminatorStops(
                                    center: termCutNorm,
                                    strength: 0.30 * terminatorStrength * lightBreath,
                                    isPink: isPink
                                )),
                                startPoint: .top,
                                endPoint: .bottom
                            )

                            if isMirrorLake {
                                LinearGradient(
                                    gradient: Gradient(stops: prismTerminatorStops(
                                        center: reflCutNorm,
                                        strength: 0.22 * terminatorStrength * lightBreath,
                                        isPink: isPink
                                    )),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        }

                        if lunarLightMix > 0.01 {
                            let moonBreath = 0.94 + 0.06 * cos(phase * 0.38)
                            RadialGradient(
                                gradient: Gradient(stops: [
                                    .init(color: prismAqua.opacity(0.28 * lunarLightMix * moonBreath), location: 0.00),
                                    .init(color: prismAmethyst.opacity(0.18 * lunarLightMix * moonBreath), location: 0.52),
                                    .init(color: .clear, location: 1.00)
                                ]),
                                center: UnitPoint(x: 0.74, y: peakTopCG + 0.04),
                                startRadius: 4,
                                endRadius: minDim * 0.64
                            )
                        }

                        // Gliding curved glossy glass specular reflections directly on the colored mountain facets!
                        Canvas { ctx, size in
                            drawColoredGlassFacetReflections(
                                ctx: &ctx,
                                size: size,
                                daylightMix: daylightMix,
                                nightMix: nightMix,
                                refract: refract,
                                phase: phase,
                                isPink: isPink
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

                    // Sparkling Crystal Apex Specular Catchlight
                    if sunLightMix > 0.01 {
                        RadialGradient(
                            gradient: Gradient(stops: [
                                .init(color: prismCrystal.opacity(0.30 * sunLightMix * lightBreath), location: 0.00),
                                .init(color: sunCore.opacity(0.14 * sunLightMix * lightBreath), location: 0.46),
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
                }

                // 7. Outer Crystal Glass Lens Sheen, Dichroic Corner Bounce & Optional Light Blade
                Canvas { ctx, size in
                    drawPrismCoverGlassSheen(
                        ctx: &ctx,
                        size: size,
                        daylightMix: daylightMix,
                        nightMix: nightMix,
                        frost: frost,
                        refract: refract,
                        phase: phase,
                        isCircle: style.frameShape == .circle,
                        isPink: isPink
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
                            intensity: 0.24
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

    private func prismTerminatorStops(center: Double, strength: Double, isPink: Bool) -> [Gradient.Stop] {
        let halfBand: CGFloat = 0.070
        let c: CGFloat = CGFloat(min(0.96, max(0.04, center)))
        let lo: CGFloat = max(0.0, c - halfBand)
        let hi: CGFloat = min(1.0, c + halfBand)
        let midLo: CGFloat = max(0.0, c - halfBand * 0.36)
        let midHi: CGFloat = min(1.0, c + halfBand * 0.36)
        let warmHue = isPink ? prismCoral : prismAmber
        return [
            .init(color: .clear, location: 0.0),
            .init(color: .clear, location: lo),
            .init(color: warmHue.opacity(strength * 0.70), location: midLo),
            .init(color: prismCrystal.opacity(strength), location: c),
            .init(color: prismAqua.opacity(strength * 0.50), location: midHi),
            .init(color: .clear, location: hi),
            .init(color: .clear, location: 1.0)
        ]
    }

    /// Glossy curved specular mirror reflection ribbons gliding across the colored glass mountain facets
    private func drawColoredGlassFacetReflections(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        nightMix: Double,
        refract: Double,
        phase: Double,
        isPink: Bool
    ) {
        let gain = (0.42 + 0.72 * refract) * (0.90 + 0.10 * sin(phase * 0.38))
        let drift = CGFloat(sin(phase * 0.26)) * size.width * 0.036

        // Primary diagonal crystal reflection band across colored glass mountain
        var band1 = Path()
        let x1 = size.width * 0.22 + drift
        band1.move(to: CGPoint(x: x1, y: 0))
        band1.addLine(to: CGPoint(x: x1 + size.width * 0.24, y: 0))
        band1.addQuadCurve(
            to: CGPoint(x: x1 - size.width * 0.06, y: size.height),
            control: CGPoint(x: x1 + size.width * 0.10, y: size.height * 0.52)
        )
        band1.addLine(to: CGPoint(x: x1 - size.width * 0.26, y: size.height))
        band1.addQuadCurve(
            to: CGPoint(x: x1, y: 0),
            control: CGPoint(x: x1 - size.width * 0.12, y: size.height * 0.48)
        )
        band1.closeSubpath()

        let warmTint = isPink ? prismCoral : prismAmber
        let bandColor = (nightMix > 0.5) ? prismAqua : prismCrystal
        ctx.fill(
            band1,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: bandColor.opacity(0.34 * gain), location: 0.00),
                    .init(color: warmTint.opacity(0.16 * gain * (0.35 + 0.65 * daylightMix)), location: 0.46),
                    .init(color: prismAqua.opacity(0.12 * gain), location: 0.78),
                    .init(color: .clear, location: 1.00)
                ]),
                startPoint: CGPoint(x: x1 + size.width * 0.10, y: size.height * 0.18),
                endPoint: CGPoint(x: x1 - size.width * 0.14, y: size.height * 0.96)
            )
        )

        // Razor-crisp narrow specular mirror filament gliding inside the primary crystal reflection
        var filament = Path()
        let xf = x1 + size.width * 0.065
        filament.move(to: CGPoint(x: xf, y: 0))
        filament.addLine(to: CGPoint(x: xf + size.width * 0.042, y: 0))
        filament.addQuadCurve(
            to: CGPoint(x: xf - size.width * 0.18, y: size.height),
            control: CGPoint(x: xf - size.width * 0.03, y: size.height * 0.50)
        )
        filament.addLine(to: CGPoint(x: xf - size.width * 0.22, y: size.height))
        filament.addQuadCurve(
            to: CGPoint(x: xf, y: 0),
            control: CGPoint(x: xf - size.width * 0.07, y: size.height * 0.48)
        )
        filament.closeSubpath()
        ctx.fill(
            filament,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color.white.opacity(0.28 * gain), location: 0.00),
                    .init(color: bandColor.opacity(0.16 * gain), location: 0.52),
                    .init(color: .clear, location: 1.00)
                ]),
                startPoint: CGPoint(x: xf, y: size.height * 0.15),
                endPoint: CGPoint(x: xf - size.width * 0.18, y: size.height * 0.92)
            )
        )

        // Secondary opposing dichroic glass sheen (upper-right aqua/amethyst shimmer)
        var band2 = Path()
        let x2 = size.width * 0.74 - drift * 0.75
        band2.move(to: CGPoint(x: x2, y: size.height * 0.22))
        band2.addLine(to: CGPoint(x: x2 + size.width * 0.15, y: size.height * 0.22))
        band2.addLine(to: CGPoint(x: x2 - size.width * 0.08, y: size.height))
        band2.addLine(to: CGPoint(x: x2 - size.width * 0.21, y: size.height))
        band2.closeSubpath()
        ctx.fill(
            band2,
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .clear, location: 0.00),
                    .init(color: prismAqua.opacity(0.24 * gain), location: 0.34),
                    .init(color: prismAmethyst.opacity(0.18 * gain), location: 0.70),
                    .init(color: .clear, location: 1.00)
                ]),
                startPoint: CGPoint(x: x2, y: size.height * 0.25),
                endPoint: CGPoint(x: x2 - size.width * 0.12, y: size.height * 0.95)
            )
        )
    }

    /// Outer crystal lens dome reflection & iridescent lower-right TIR chromatic bounce
    private func drawPrismCoverGlassSheen(
        ctx: inout GraphicsContext,
        size: CGSize,
        daylightMix: Double,
        nightMix: Double,
        frost: Double,
        refract: Double,
        phase: Double,
        isCircle: Bool,
        isPink: Bool
    ) {
        let rect = CGRect(origin: .zero, size: size)
        let minDim = min(size.width, size.height)
        let shimmer = 0.92 + 0.08 * sin(phase * 0.40)
        let rGain = 0.48 + 0.88 * refract

        // Ultra-sheer indigo-sapphire lens base seating (keeps lower crystal maximally translucent!)
        ctx.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .clear, location: 0.88),
                    .init(color: prismIndigo.opacity(0.10 + 0.08 * nightMix), location: 1.00)
                ]),
                startPoint: CGPoint(x: size.width * 0.5, y: 0),
                endPoint: CGPoint(x: size.width * 0.5, y: size.height)
            )
        )

        ctx.drawLayer { gloss in
            gloss.blendMode = .screen
            let sweepDrift = CGFloat(sin(phase * 0.28)) * size.width * 0.020

            // Curved upper-left crystal lens specular reflection dome
            var dome = Path()
            dome.move(to: CGPoint(x: -size.width * 0.06, y: size.height * 0.02))
            dome.addLine(to: CGPoint(x: size.width * 0.86, y: -size.height * 0.04))
            dome.addQuadCurve(
                to: CGPoint(x: -size.width * 0.06, y: size.height * 0.45),
                control: CGPoint(x: size.width * 0.35 + sweepDrift, y: size.height * 0.22)
            )
            dome.closeSubpath()
            gloss.fill(
                dome,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: Color.white.opacity(0.22 * rGain * shimmer), location: 0.00),
                        .init(color: prismCrystal.opacity(0.09 * rGain * shimmer), location: 0.42),
                        .init(color: .clear, location: 1.00)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.08, y: 0),
                    endPoint: CGPoint(x: size.width * 0.52, y: size.height * 0.44)
                )
            )

            // Crisp curved top-left glass specular crescent highlight (distinct blown-crystal surface sheen!)
            var crescent = Path()
            crescent.move(to: CGPoint(x: size.width * 0.04, y: size.height * 0.22))
            crescent.addQuadCurve(
                to: CGPoint(x: size.width * 0.46 + sweepDrift, y: size.height * 0.03),
                control: CGPoint(x: size.width * 0.16, y: size.height * 0.05)
            )
            gloss.stroke(
                crescent,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .clear, location: 0.00),
                        .init(color: Color.white.opacity(0.28 * rGain * shimmer), location: 0.45),
                        .init(color: prismAqua.opacity(0.14 * rGain * shimmer), location: 0.78),
                        .init(color: .clear, location: 1.00)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.04, y: size.height * 0.22),
                    endPoint: CGPoint(x: size.width * 0.46, y: size.height * 0.03)
                ),
                style: StrokeStyle(lineWidth: max(1.4, minDim * 0.012), lineCap: .round)
            )

            // Dichroic lower-right internal Total-Internal-Reflection prism kiss (coral-amber <-> aqua-amethyst!)
            let tirCenter = CGPoint(
                x: size.width * (isCircle ? 0.76 : 0.84),
                y: size.height * (isCircle ? 0.80 : 0.88)
            )
            let warmBounce = isPink ? prismCoral : prismAmber
            let primaryBounce = (nightMix > 0.5) ? prismAqua : warmBounce
            gloss.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: primaryBounce.opacity(0.26 * rGain * (0.48 + 0.52 * daylightMix)), location: 0.00),
                        .init(color: prismAqua.opacity(0.16 * rGain), location: 0.42),
                        .init(color: prismAmethyst.opacity(0.10 * rGain), location: 0.70),
                        .init(color: .clear, location: 1.00)
                    ]),
                    center: tirCenter,
                    startRadius: 2,
                    endRadius: minDim * 0.42
                )
            )

            if frost > 0.08 {
                let mistA = 0.036 * frost
                gloss.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: Color.white.opacity(mistA), location: 0.00),
                            .init(color: .clear, location: 0.36),
                            .init(color: prismAmethyst.opacity(mistA * 0.56), location: 1.00)
                        ]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: size.width, y: size.height)
                    )
                )
            }
        }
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
    var ukiyoEAlphaTop: Double? = nil
    if style.renderStyle == .cinematicPhoto {
        let metaTop = MountainAssetRegistry.shared.assets(for: style.peak).peakTopNormalized
        photoYPush = (shape == .tallCard) ? 0.14 : (metaTop < 0.275 ? 0.08 : 0.0)
    } else if style.renderStyle == .ukiyoE {
        let artTop = MountainAssetRegistry.shared.ukiyoEArtwork(for: style.peak).peakTopNormalized
        ukiyoEAlphaTop = artTop
        photoYPush = ukiyoEVerticalShift(peakTopNormalized: artTop, frameShape: shape)
    } else if style.renderStyle == .inkWash {
        let artTop = MountainAssetRegistry.shared.inkWashArtwork(for: style.peak).peakTopNormalized
        ukiyoEAlphaTop = artTop
        photoYPush = ukiyoEVerticalShift(peakTopNormalized: artTop, frameShape: shape)
    } else if style.renderStyle == .gongbi {
        let artTop = MountainAssetRegistry.shared.gongbiArtwork(for: style.peak).peakTopNormalized
        ukiyoEAlphaTop = artTop
        photoYPush = ukiyoEVerticalShift(peakTopNormalized: artTop, frameShape: shape)
    } else if style.renderStyle == .easternShanShui {
        let artTop = MountainAssetRegistry.shared.monetArtwork(for: style.peak).peakTopNormalized
        ukiyoEAlphaTop = artTop
        photoYPush = ukiyoEVerticalShift(peakTopNormalized: artTop, frameShape: shape)
    } else if style.renderStyle == .monetPrism {
        let artTop = MountainAssetRegistry.shared.monetPrismArtwork(for: style.peak).peakTopNormalized
        ukiyoEAlphaTop = artTop
        photoYPush = ukiyoEVerticalShift(peakTopNormalized: artTop, frameShape: shape)
    } else if style.renderStyle == .thangka {
        let artTop = MountainAssetRegistry.shared.thangkaArtwork(for: style.peak).peakTopNormalized
        let place = thangkaImagePlacement(in: size, peakTopNormalized: artTop, frameShape: shape)
        ukiyoEAlphaTop = place.effectivePeakTop
        photoYPush = 0.0
    } else if style.renderStyle == .liquidGlass {
        let artTop = FamousPeakGeometryCatalog.glassMainline(for: style.peak).visiblePeakTop
        ukiyoEAlphaTop = artTop
        photoYPush = liquidGlassVerticalShift(peakTopNormalized: artTop, frameShape: shape)
    } else {
        photoYPush = 0.0
    }

    let subBottom: Double = (shape == .circle) ? 0.322 : (shape == .tallCard ? 0.278 : 0.300)
    let textHalfW: Double = (shape == .tallCard ? 0.215 : 0.205) + rx * 1.15

    let rawCenterRidge = profile.minRidgeY(fromX: 0.50 - rx * 1.4, toX: 0.50 + rx * 1.4)
    let centerRidge: Double = (ukiyoEAlphaTop.map { min(rawCenterRidge, $0) } ?? rawCenterRidge) + photoYPush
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
    let rawLocalRidge = profile.minRidgeY(fromX: xNorm - rx * 1.1, toX: xNorm + rx * 1.1)
    let localRidge: Double = (ukiyoEAlphaTop != nil && abs(xNorm - 0.5) < 0.18)
        ? min(rawLocalRidge, ukiyoEAlphaTop!) + photoYPush
        : rawLocalRidge + photoYPush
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

