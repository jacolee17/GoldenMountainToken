import SwiftUI
import AppKit

private typealias ViewState<Value> = SwiftUI.State<Value>

// MARK: - Standalone Compact Widget Wrapper (Fixed-Size Canvas — Zero Jump on Shape Switch!)

struct CompactMountainWindowView: View {
    @ObservedObject var hub: TelemetryHub
    let widgetId: String
    var staticPhase: Double? = nil

    var body: some View {
        ZStack {
            ComposableMountainWidgetView(hub: hub, widgetId: widgetId, staticPhase: staticPhase)
                .offset(y: -4) // Generous bottom headroom for unclipped downward drop shadow
        }
        .frame(width: 340, height: 372, alignment: .center)
        .background(Color.clear)
    }
}

// MARK: - Standalone Detail HUD Panel Wrapper (Separate Floating NSPanel — Zero Stutter/Jitter!)

struct FloatingDetailHUDContainerView: View {
    @ObservedObject var hub: TelemetryHub
    let widgetId: String

    var body: some View {
        VStack {
            ExpandedMountainHUDView(hub: hub, widgetId: widgetId)
        }
        .padding(40)
        .frame(width: 436, height: 868, alignment: .center)
        .background(Color.clear)
    }
}

// MARK: - Composite View (Used only by Offscreen Preview Renderer)

struct RootDialContainerView: View {
    @ObservedObject var hub: TelemetryHub
    let widgetId: String
    var staticPhase: Double? = nil

    var body: some View {
        let expanded = (hub.expandedWidgetId == widgetId)
        HStack(alignment: .center, spacing: 14) {
            ComposableMountainWidgetView(hub: hub, widgetId: widgetId, staticPhase: staticPhase)
            if expanded {
                ExpandedMountainHUDView(hub: hub, widgetId: widgetId, isOffscreenPreview: staticPhase != nil)
            }
        }
        .padding(14)
        .background(Color.clear)
    }
}

// MARK: - Theme + Daylight Synchronized Expanded HUD (Modular @ViewBuilder for Instant Swift Compilation)

struct ExpandedMountainHUDView: View {
    @ObservedObject var hub: TelemetryHub
    let widgetId: String
    var isOffscreenPreview: Bool = false

    @ViewState private var showMixPanel = true
    @ViewState private var showConfigDrawer = false
    @ViewState private var showCalibrate = false
    @ViewState private var calSprint: Double = 85
    @ViewState private var calWeekly: Double = 72
    @ViewState private var calCredits: Double = 120
    @ViewState private var cmdDraft: String = ""

    var body: some View {
        let widget = hub.widgetConfig(for: widgetId)
        let tel = hub.telemetry(for: widgetId)
        let daylight = (tel.driveState == .signalLost) ? 0.0 : hub.heroFraction(for: widgetId)
        let tokens = MountainSkinTokens(style: widget.style, daylight: daylight)
        let panelShape = RoundedRectangle(cornerRadius: tokens.panelCornerRadius, style: .continuous)

        let needsTextInput = showConfigDrawer && (hub.config.sourceMode == .customCommand)
        VStack(alignment: .leading, spacing: 9) {
            headerSection(widget: widget, daylight: daylight, tokens: tokens)
            metricWindowSection(widget: widget, tokens: tokens)
            famousPeaksSection(widget: widget, tokens: tokens)
            presetsAndMixSection(widget: widget, tokens: tokens)
            kpiStripSection(tokens: tokens)
            if hub.config.sourceMode == .demoSimulation {
                daylightScrubSection(daylight: daylight, tokens: tokens)
            }
            agentPlatformSection(tokens: tokens)
            modelPoolsSection(widget: widget, tokens: tokens)
            cleanFooterSection(tokens: tokens)
        }
        .padding(14)
        .frame(width: 356)
        .onAppear {
            if !isOffscreenPreview {
                hub.setHUDTextInputActive(needsTextInput)
            }
        }
        .onChange(of: needsTextInput) { _, active in
            if !isOffscreenPreview {
                hub.setHUDTextInputActive(active)
            }
        }
        .onDisappear {
            if !isOffscreenPreview {
                hub.setHUDTextInputActive(false)
            }
        }
        .background(
            ZStack {
                if tokens.usesGlassSurface {
                    LiquidGlassBackdropLayer(
                        isOffscreenPreview: isOffscreenPreview,
                        daylight: daylight,
                        glassOpacity: tokens.glassDensity,
                        glassRefraction: tokens.glassRefraction,
                        glassDarkness: tokens.glassDarkness,
                        cornerRadius: tokens.panelCornerRadius,
                        isCircle: false,
                        isPink: tokens.isPinkAlpenglow
                    )
                    .allowsHitTesting(false)
                }
                panelShape
                    .fill(LinearGradient(colors: [tokens.panelBgTop, tokens.panelBgBottom], startPoint: .topLeading, endPoint: .bottomTrailing))
                if tokens.usesGlassSurface {
                    GeometryReader { geo in
                        let snappedH = max(120, (geo.size.height / 2.0).rounded() * 2.0)
                        LiquidGlassOpticalRimView(
                            cardSize: CGSize(width: geo.size.width, height: snappedH),
                            cornerRadius: tokens.panelCornerRadius,
                            isCircle: false,
                            isPink: tokens.isPinkAlpenglow,
                            isNight: daylight < 0.08,
                            isOffscreenPreview: isOffscreenPreview,
                            refraction: tokens.glassRefraction
                        )
                        .position(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
                        .allowsHitTesting(false)
                    }
                } else {
                    let hudOuterColors: [Color] = {
                        if tokens.isThangka {
                            return [
                                Color(red: 0.94, green: 0.78, blue: 0.38).opacity(0.68),
                                Color(red: 0.72, green: 0.48, blue: 0.18).opacity(0.42),
                                Color(red: 0.94, green: 0.78, blue: 0.38).opacity(0.64)
                            ]
                        } else if tokens.isUkiyoE {
                            return [
                                Color(red: 0.96, green: 0.93, blue: 0.86).opacity(0.32),
                                Color.white.opacity(0.08),
                                tokens.primaryAccent.opacity(daylight < 0.08 ? 0.24 : 0.28),
                                Color(red: 0.62, green: 0.78, blue: 0.92).opacity(0.14)
                            ]
                        } else if tokens.isInkWash {
                            return [
                                Color(red: 0.95, green: 0.94, blue: 0.90).opacity(0.30),
                                Color.white.opacity(0.08),
                                Color(red: 0.82, green: 0.84, blue: 0.85).opacity(0.18),
                                Color.white.opacity(0.09)
                            ]
                        } else if tokens.isGongbi {
                            return [
                                Color(red: 0.94, green: 0.84, blue: 0.56).opacity(0.38),
                                Color.white.opacity(0.10),
                                Color(red: 0.34, green: 0.68, blue: 0.64).opacity(0.26),
                                Color(red: 0.94, green: 0.84, blue: 0.56).opacity(0.18)
                            ]
                        }
                        return [Color.white.opacity(0.24), tokens.primaryAccent.opacity(0.32), Color.white.opacity(0.08)]
                    }()
                    let hudOuterW: CGFloat = tokens.isThangka ? 1.50 : (tokens.isGongbi ? 1.10 : ((tokens.isUkiyoE || tokens.isInkWash) ? 1.00 : 1.05))
                    panelShape.strokeBorder(
                        LinearGradient(
                            colors: hudOuterColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: hudOuterW
                    )
                }
                if tokens.isThangka {
                    RoundedRectangle(cornerRadius: max(12, tokens.panelCornerRadius - 4), style: .continuous)
                        .inset(by: 4)
                        .strokeBorder(
                            Color(red: 0.94, green: 0.78, blue: 0.38).opacity(0.34),
                            lineWidth: 0.70
                        )
                }
            }
            .background(
                GeometryReader { geo in
                    let snappedH = max(120, (geo.size.height / 2.0).rounded() * 2.0)
                    RetinaSmoothShadowView(
                        cardSize: CGSize(width: geo.size.width, height: snappedH),
                        cornerRadius: tokens.panelCornerRadius,
                        isCircle: false,
                        strength: tokens.usesGlassSurface ? 0.76 : 1.0,
                        padding: 40
                    )
                    .position(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
                    .allowsHitTesting(false)
                }
            )
        )
    }

    // MARK: - Section 1: Header

    @ViewBuilder
    private func headerSection(widget: WidgetInstanceConfig, daylight: Double, tokens: MountainSkinTokens) -> some View {
        HStack(spacing: 7) {
            Image(systemName: daylight < 0.15 ? "moon.stars.fill" : "mountain.2.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(tokens.brightHighlight)
                .frame(width: 16, height: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text("\(widget.style.peak.localizedName) · \(widget.primaryWindow.shortTag)")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text("\(widget.style.peak.subtitle) · \(hub.isSyncing ? L10n.syncing : hub.lastUpdatedText)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundColor(hub.isSyncing ? tokens.brightHighlight : Color.white.opacity(0.56))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Button(action: { hub.refreshNow(for: widgetId) }) {
                    SpinningRefreshIcon(
                        isSyncing: hub.isSyncing,
                        color: hub.isSyncing ? tokens.brightHighlight : Color.white.opacity(0.78)
                    )
                }
                .buttonStyle(.plain)
                .help(L10n.helpSyncPlatform(hub.platform(for: widgetId).displayTitle))

                Button(action: { _ = hub.addWidget(near: widgetId) }) {
                    HStack(spacing: 2.5) {
                        Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                        Text(L10n.addPeakButton).font(.system(size: 9.2, weight: .semibold))
                    }
                    .foregroundColor(tokens.brightHighlight)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(tokens.primaryAccent.opacity(0.20)))
                    .overlay(Capsule().strokeBorder(tokens.brightHighlight.opacity(0.45), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .help(L10n.helpAddPeak)

                Button(action: { hub.toggleWindowLayer(for: widgetId) }) {
                    Image(systemName: widget.windowLayer == .floatingTop ? "pin.fill" : "pin")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(widget.windowLayer == .floatingTop ? tokens.brightHighlight : Color.white.opacity(0.75))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
                .help(widget.windowLayer == .floatingTop ? L10n.helpPinToDesktop : L10n.helpFloatOnTop)

                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        hub.collapseExpanded(for: widgetId)
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.68))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    // MARK: - Section 2: 5H vs 1W Big Metric Switch

    @ViewBuilder
    private func metricWindowSection(widget: WidgetInstanceConfig, tokens: MountainSkinTokens) -> some View {
        HStack(spacing: 6) {
            Text(L10n.heroMetricLabel)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.56))
            Spacer()
            ForEach(PrimaryMetricWindow.allCases) { win in
                let on = (widget.primaryWindow == win)
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        hub.updateWidget(widgetId) { $0.primaryWindow = win }
                    }
                }) {
                    Text(win.displayName)
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(on ? .white : Color.white.opacity(0.58))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(
                            Capsule()
                                .fill(on ? tokens.primaryAccent.opacity(0.36) : tokens.cardSurface)
                                .overlay(Capsule().strokeBorder(on ? tokens.brightHighlight.opacity(0.72) : Color.white.opacity(0.08), lineWidth: 0.8))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Section 3: 11 Famous Peaks Selector (Clean 4-Column Grid)

    @ViewBuilder
    private func famousPeaksSection(widget: WidgetInstanceConfig, tokens: MountainSkinTokens) -> some View {
        let allPeaks = Array(FamousMountainPeak.allCases)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 4)

        VStack(alignment: .leading, spacing: 5) {
            Text(L10n.famousPeaksHeader)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                .tracking(0.9)
                .foregroundColor(Color.white.opacity(0.46))

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(allPeaks) { pk in
                    peakButton(pk: pk, selected: widget.style.peak == pk, tokens: tokens)
                }
            }
        }
    }

    @ViewBuilder
    private func peakButton(pk: FamousMountainPeak, selected: Bool, tokens: MountainSkinTokens) -> some View {
        let fillCol = selected ? tokens.primaryAccent.opacity(0.32) : tokens.cardSurface
        let borderCol = selected ? tokens.brightHighlight.opacity(0.70) : Color.white.opacity(0.07)
        Button(action: {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                hub.updateWidget(widgetId) { $0.style.peak = pk }
            }
        }) {
            Text(pk.shortChipName)
                .font(.system(size: 8.8, weight: .semibold))
                .foregroundColor(selected ? .white : Color.white.opacity(0.62))
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(fillCol)
                        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(borderCol, lineWidth: 0.8))
                )
        }
        .buttonStyle(.plain)
        .help("\(pk.localizedName) (\(pk.subtitle))")
    }

    // MARK: - Section 4: Presets A/B/C/D/E & Orthogonal Mix-and-Match

    @ViewBuilder
    private func presetsAndMixSection(widget: WidgetInstanceConfig, tokens: MountainSkinTokens) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L10n.presetsAndMixHeader)
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundColor(Color.white.opacity(0.46))
                Spacer()
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.18)) { showMixPanel.toggle() }
                }) {
                    Text(showMixPanel ? L10n.hideMixButton : L10n.showMixButton)
                        .font(.system(size: 9.2, weight: .semibold))
                        .foregroundColor(tokens.brightHighlight)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4),
                spacing: 5
            ) {
                ForEach(DialVisualTheme.allCases) { preset in
                    let matched = (widget.style.matchedPreset == preset)
                    let bgCol = matched ? tokens.primaryAccent.opacity(0.34) : tokens.cardSurface
                    let strokeCol = matched ? tokens.brightHighlight.opacity(0.70) : Color.white.opacity(0.08)
                    Button(action: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            hub.applyPreset(preset, to: widgetId)
                        }
                    }) {
                        Text(preset.shortBadge)
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundColor(matched ? .white : Color.white.opacity(0.62))
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                            .padding(.horizontal, 4)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(bgCol)
                                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(strokeCol, lineWidth: 0.8))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            if showMixPanel {
                VStack(spacing: 5) {
                    mixRow(label: L10n.mixLabelFrame, items: FrameShapeStyle.allCases, selected: widget.style.frameShape, title: { $0.displayName }, tokens: tokens) { v in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                            hub.updateWidget(widgetId) { $0.style.frameShape = v }
                        }
                    }
                    mixRow(label: L10n.mixLabelStyle, items: MountainRenderStyle.allCases, selected: widget.style.renderStyle, title: { $0.displayName }, tokens: tokens) { v in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                            hub.updateWidget(widgetId) { $0.style.renderStyle = v }
                        }
                    }
                    mixRow(label: L10n.mixLabelEmpty, items: EmptyPeakStyle.allCases, selected: widget.style.emptyStyle, title: { $0.displayName }, tokens: tokens) { v in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                            hub.updateWidget(widgetId) { $0.style.emptyStyle = v }
                        }
                    }
                    mixRow(label: L10n.mixLabelSky, items: CelestialAccentStyle.allCases, selected: widget.style.celestialStyle, title: { $0.displayName }, tokens: tokens) { v in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                            hub.updateWidget(widgetId) { $0.style.celestialStyle = v }
                        }
                    }
                    mixToggleRow(
                        label: L10n.mixLabelGlow,
                        isOn: widget.style.showLightBlade,
                        onTitle: L10n.lightBladeOnTitle,
                        offTitle: L10n.lightBladeOffTitle,
                        tokens: tokens
                    ) { v in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                            hub.updateWidget(widgetId) { $0.style.showLightBlade = v }
                        }
                    }

                    // Control Center Dark Translucent Liquid Glass Custom Optics (Frost / Refraction / Dark Tint)
                    if widget.style.renderStyle == .liquidGlass || widget.style.renderStyle == .easternShanShui || widget.style.renderStyle == .monetPrism {
                        let isCustomGlass = abs(widget.style.glassOpacity - 0.32) > 0.015
                            || abs(widget.style.glassRefraction - 0.65) > 0.015
                            || abs(widget.style.glassDarkness - 0.42) > 0.015
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text(L10n.liquidGlassSectionTitle)
                                    .font(.system(size: 8.4, weight: .bold))
                                    .foregroundColor(Color.white.opacity(0.56))
                                Spacer()
                                if isCustomGlass {
                                    Button(action: {
                                        withAnimation(.easeOut(duration: 0.18)) {
                                            hub.updateWidget(widgetId) {
                                                $0.style.glassOpacity = 0.32
                                                $0.style.glassRefraction = 0.65
                                                $0.style.glassDarkness = 0.42
                                            }
                                        }
                                    }) {
                                        Text(L10n.liquidGlassResetButton)
                                            .font(.system(size: 8.0, weight: .semibold))
                                            .foregroundColor(tokens.brightHighlight.opacity(0.90))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1.5)
                                            .background(Capsule().fill(Color.white.opacity(0.10)))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            glassTuningSliderRow(
                                title: L10n.liquidGlassFrostShortTitle,
                                tooltip: L10n.liquidGlassSliderTitle,
                                value: widget.style.glassOpacity,
                                tokens: tokens,
                                onScrub: { newVal in
                                    hub.updateWidgetLive(widgetId) { $0.style.glassOpacity = newVal }
                                },
                                onScrubEnd: { hub.flushPendingConfigSave() }
                            )

                            glassTuningSliderRow(
                                title: L10n.liquidGlassRefractionShortTitle,
                                tooltip: L10n.liquidGlassRefractionTitle,
                                value: widget.style.glassRefraction,
                                tokens: tokens,
                                onScrub: { newVal in
                                    hub.updateWidgetLive(widgetId) { $0.style.glassRefraction = newVal }
                                },
                                onScrubEnd: { hub.flushPendingConfigSave() }
                            )

                            glassTuningSliderRow(
                                title: L10n.liquidGlassDarknessShortTitle,
                                tooltip: L10n.liquidGlassDarknessTitle,
                                value: widget.style.glassDarkness,
                                tokens: tokens,
                                onScrub: { newVal in
                                    hub.updateWidgetLive(widgetId) { $0.style.glassDarkness = newVal }
                                },
                                onScrubEnd: { hub.flushPendingConfigSave() }
                            )
                        }
                        .padding(.top, 3)
                    }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.20)))
            }
        }
    }

    @ViewBuilder
    private func glassTuningSliderRow(
        title: String,
        tooltip: String,
        value: Double,
        tokens: MountainSkinTokens,
        onScrub: @escaping (Double) -> Void,
        onScrubEnd: (() -> Void)? = nil
    ) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 8.4, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.68))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(width: L10n.isEnglish ? 54 : 38, alignment: .leading)
            GlassOpacityScrubBar(value: value, onScrub: onScrub, onScrubEnd: onScrubEnd)
            Text("\(Int(round(min(max(value, 0.0), 1.0) * 100)))%")
                .font(.system(size: 8.4, weight: .bold, design: .monospaced))
                .foregroundColor(tokens.brightHighlight)
                .frame(width: 28, alignment: .trailing)
        }
        .help(tooltip)
    }

    @ViewBuilder
    private func mixToggleRow(
        label: String,
        isOn: Bool,
        onTitle: String,
        offTitle: String,
        tokens: MountainSkinTokens,
        onSelect: @escaping (Bool) -> Void
    ) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.50))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(width: L10n.isEnglish ? 34 : 24, alignment: .leading)
            ForEach([true, false], id: \.self) { option in
                let active = (option == isOn)
                let fillCol = active ? tokens.primaryAccent.opacity(0.30) : tokens.cardSurface
                let strokeCol = active ? tokens.brightHighlight.opacity(0.65) : Color.white.opacity(0.06)
                Button(action: { onSelect(option) }) {
                    Text(option ? onTitle : offTitle)
                        .font(.system(size: 9, weight: active ? .semibold : .medium))
                        .foregroundColor(active ? .white : Color.white.opacity(0.58))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(fillCol)
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(strokeCol, lineWidth: 0.7))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func mixRow<T: Identifiable & Equatable>(
        label: String,
        items: [T],
        selected: T,
        title: @escaping (T) -> String,
        tokens: MountainSkinTokens,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        let useGrid = items.count > 4
        HStack(alignment: useGrid ? .top : .center, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.50))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(width: L10n.isEnglish ? 34 : 24, alignment: .leading)
                .padding(.top, useGrid ? 5 : 0)

            if useGrid {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: items.count > 6 ? 4 : 3),
                    spacing: 4
                ) {
                    ForEach(items) { item in
                        mixItemButton(item: item, selected: selected, title: title, tokens: tokens, onSelect: onSelect)
                    }
                }
            } else {
                ForEach(items) { item in
                    mixItemButton(item: item, selected: selected, title: title, tokens: tokens, onSelect: onSelect)
                }
            }
        }
    }

    @ViewBuilder
    private func mixItemButton<T: Identifiable & Equatable>(
        item: T,
        selected: T,
        title: @escaping (T) -> String,
        tokens: MountainSkinTokens,
        onSelect: @escaping (T) -> Void
    ) -> some View {
        let on = (item == selected)
        let fillCol = on ? tokens.primaryAccent.opacity(0.30) : tokens.cardSurface
        let strokeCol = on ? tokens.brightHighlight.opacity(0.65) : Color.white.opacity(0.06)
        Button(action: { onSelect(item) }) {
            Text(title(item))
                .font(.system(size: 9, weight: on ? .semibold : .medium))
                .foregroundColor(on ? .white : Color.white.opacity(0.58))
                .lineLimit(1)
                .minimumScaleFactor(0.74)
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(fillCol)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(strokeCol, lineWidth: 0.7))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Section 5 & 6: KPI & Daylight Scrub

    private func isAntigravityActive() -> Bool {
        let p = hub.platform(for: widgetId)
        if p == .antigravity { return true }
        if p != .universal { return false }
        guard let grp = hub.activeGroup(for: widgetId) else { return true }
        return AppEditionFlavor.antigravity.matches(grp)
    }

    @ViewBuilder
    private func kpiStripSection(tokens: MountainSkinTokens) -> some View {
        HStack(spacing: 7) {
            kpiTile(title: L10n.kpiAtmosphereTitle, value: tokens.statusCaption, valueColor: tokens.brightHighlight, bg: tokens.cardSurface)
            if isAntigravityActive() {
                kpiTile(title: "AI CREDITS", value: hub.snapshot.aiCreditsRemaining.map { "\(Int(round($0))) CR" } ?? "--", valueColor: Color(red: 0.56, green: 0.92, blue: 0.74), bg: tokens.cardSurface)
            }
            kpiTile(title: L10n.kpiDesktopPeaksTitle, value: L10n.kpiPeakCount(hub.config.widgets.count), valueColor: .white.opacity(0.90), bg: tokens.cardSurface)
        }
    }

    @ViewBuilder
    private func daylightScrubSection(daylight: Double, tokens: MountainSkinTokens) -> some View {
        let widget = hub.widgetConfig(for: widgetId)
        let isPinned = (widget.demoOverridePercent != nil)
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(L10n.daylightPreviewTitle)
                    .font(.system(size: 8.8, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.64))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer()
                Text("\(Int(round(daylight * 100)))%")
                    .font(.system(size: 9.2, weight: .bold, design: .monospaced))
                    .foregroundColor(tokens.brightHighlight)
                if isPinned {
                    Button(L10n.restoreAutoButton) { hub.clearDemoOverride(for: widgetId) }
                        .font(.system(size: 8.8, weight: .semibold))
                        .foregroundColor(.white.opacity(0.84))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                        .buttonStyle(.plain)
                }
            }
            AlpenglowScrubBar(fraction: daylight) { frac in
                hub.setDemoOverride(percent: frac * 100.0, for: widgetId)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 10).fill(tokens.cardSurface))
    }

    // MARK: - Section 6.5: Agent Platform Switcher

    @ViewBuilder
    private func agentPlatformSection(tokens: MountainSkinTokens) -> some View {
        let active = hub.platform(for: widgetId)
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("AGENT PLATFORM")
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .tracking(0.9)
                    .foregroundColor(Color.white.opacity(0.46))
                Spacer()
                Button(action: { hub.connectInstalledAgents(flavorOverride: active) }) {
                    HStack(spacing: 3) {
                        Image(systemName: "bolt.horizontal.circle").font(.system(size: 8.5))
                        Text(L10n.autoConnectButton).font(.system(size: 8.8, weight: .medium))
                    }
                    .foregroundColor(tokens.brightHighlight)
                }
                .buttonStyle(.plain)
                .help(L10n.helpAutoConnect)
            }

            HStack(spacing: 4) {
                ForEach(AppEditionFlavor.allCases) { platform in
                    let selected = (active == platform)
                    let live = (platform == .universal) ? hub.snapshot.valid : hub.hasLiveData(for: platform)
                    let bgCol = selected ? tokens.primaryAccent.opacity(0.36) : tokens.cardSurface
                    let strokeCol = selected ? tokens.brightHighlight.opacity(0.72) : Color.white.opacity(0.08)

                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            hub.selectPlatform(platform, for: widgetId)
                        }
                    }) {
                        HStack(spacing: 3) {
                            if platform != .universal {
                                Circle()
                                    .fill(live ? Color(red: 0.35, green: 0.88, blue: 0.56) : Color.white.opacity(0.22))
                                    .frame(width: 4.5, height: 4.5)
                            }
                            Text(platform.shortLabel)
                                .font(.system(size: 8.8, weight: selected ? .bold : .medium, design: .rounded))
                                .foregroundColor(selected ? .white : Color.white.opacity(0.68))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4.5)
                        .padding(.horizontal, 2)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(bgCol)
                                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(strokeCol, lineWidth: 0.8))
                        )
                    }
                    .buttonStyle(.plain)
                    .help(L10n.helpSwitchPlatform(platform.displayTitle))
                }
            }
        }
    }

    // MARK: - Section 7: Model Pools

    @ViewBuilder
    private func modelPoolsSection(widget: WidgetInstanceConfig, tokens: MountainSkinTokens) -> some View {
        let widgetPlatform = hub.platform(for: widgetId)
        let groups = hub.visibleGroups(for: widgetId)
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("MODEL QUOTA POOLS")
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .tracking(0.9)
                    .foregroundColor(Color.white.opacity(0.46))
                Spacer()
                Text(groups.isEmpty ? L10n.waitingPlatformData(widgetPlatform.displayTitle) : L10n.clickToBindPeak)
                    .font(.system(size: 8.8))
                    .foregroundColor(Color.white.opacity(0.42))
                    .lineLimit(1)
            }
            if groups.isEmpty && hub.config.sourceMode == .liveFile && hub.snapshot.valid {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L10n.noLiveQuotaFromPlatform(widgetPlatform.displayTitle))
                        .font(.system(size: 9.2, weight: .semibold))
                        .foregroundColor(tokens.brightHighlight)
                    Text(widgetPlatform.connectHint)
                        .font(.system(size: 8.6))
                        .foregroundColor(Color.white.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        actionChip(L10n.connectPlatformChip(widgetPlatform.shortLabel)) { hub.connectInstalledAgents(flavorOverride: widgetPlatform) }
                        actionChip(L10n.viewAllPlatformsChip) { hub.selectPlatform(.universal, for: widgetId) }
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(tokens.primaryAccent.opacity(0.10))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(tokens.brightHighlight.opacity(0.28), lineWidth: 0.7))
                )
            } else {
                ForEach(groups) { group in
                    modelPoolRow(group: group, isSelected: group.id == hub.activeGroup(for: widgetId)?.id, primaryWindow: widget.primaryWindow, tokens: tokens)
                }
            }
        }
    }

    // MARK: - Section 8: Clean Footer (TELEMETRY SOURCE & LIVE/DEMO hidden on main)

    @ViewBuilder
    private func cleanFooterSection(tokens: MountainSkinTokens) -> some View {
        let widgetPlatform = hub.platform(for: widgetId)
        VStack(alignment: .leading, spacing: 6) {
            if isAntigravityActive(), let email = hub.snapshot.accountEmail, !email.isEmpty {
                HStack(spacing: 5) {
                    Circle().fill(Color(red: 0.35, green: 0.88, blue: 0.56)).frame(width: 5, height: 5)
                    Text(L10n.connectedAccountStatus(email: email, updated: hub.lastUpdatedText))
                        .font(.system(size: 8.6, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.56))
                        .lineLimit(1)
                }
            }

            if let msg = hub.statusMessage, !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 8.8))
                    .foregroundColor(tokens.brightHighlight.opacity(0.90))
                    .lineLimit(2)
            }

            if !hub.snapshot.valid {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.waitingForData(widgetPlatform.displayTitle))
                        .font(.system(size: 9.2, weight: .semibold))
                        .foregroundColor(tokens.brightHighlight)
                    Text(widgetPlatform.connectHint)
                        .font(.system(size: 8.8))
                        .foregroundColor(Color.white.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        actionChip(L10n.autoConnectLocalAgentsChip) { hub.connectInstalledAgents(flavorOverride: widgetPlatform) }
                        actionChip(L10n.refreshNowChip) { hub.refreshNow(for: widgetId) }
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(tokens.primaryAccent.opacity(0.12))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(tokens.brightHighlight.opacity(0.32), lineWidth: 0.7))
                )
            }

            languageSwitcherRow(tokens: tokens)

            if !isOffscreenPreview {
                updateFooterRow(tokens: tokens)
            }

            if hub.config.widgets.count > 1 {
                Button(action: { hub.removeWidget(id: widgetId) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "trash").font(.system(size: 9))
                        Text(L10n.removePeakButton).font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundColor(Color(red: 1.0, green: 0.52, blue: 0.52))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color.red.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func updateFooterRow(tokens: MountainSkinTokens) -> some View {
        if let rel = hub.updater.availableRelease {
            Button(action: { hub.openUpdateSheet() }) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(tokens.brightHighlight)
                        .frame(width: 5.5, height: 5.5)
                        .shadow(color: tokens.brightHighlight.opacity(0.85), radius: 3, x: 0, y: 0)
                    Text(L10n.hudUpdateAvailableBanner(rel.version))
                        .font(.system(size: 9.0, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.94))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(L10n.hudUpdateActionPill)
                        .font(.system(size: 8.4, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 0.14, green: 0.08, blue: 0.02))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 2.2)
                        .background(Capsule().fill(tokens.brightHighlight))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5.5)
                .background(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(tokens.primaryAccent.opacity(0.16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                .strokeBorder(tokens.brightHighlight.opacity(0.42), lineWidth: 0.75)
                        )
                )
            }
            .buttonStyle(.plain)
        } else {
            let isChecking = (hub.updater.state == .checking)
            let isUpToDate: Bool = {
                if case .upToDate = hub.updater.state { return true }
                return false
            }()
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.46))
                    Text(UpdateConfig.currentVersionDisplay)
                        .font(.system(size: 8.6, weight: .medium, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.48))
                }
                Spacer()
                Button(action: { hub.checkForUpdates(openSheet: true) }) {
                    HStack(spacing: 3.5) {
                        if isUpToDate {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 8.5, weight: .semibold))
                                .foregroundColor(Color(red: 0.40, green: 0.90, blue: 0.60))
                        }
                        Text(isChecking ? L10n.hudCheckingUpdatesLabel : (isUpToDate ? L10n.hudUpToDateBadge : L10n.hudCheckUpdatesLabel))
                            .font(.system(size: 8.6, weight: .semibold, design: .rounded))
                            .foregroundColor(isUpToDate ? Color(red: 0.56, green: 0.94, blue: 0.72) : Color.white.opacity(0.76))
                    }
                    .padding(.horizontal, 8.5)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(tokens.cardSurface)
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.7))
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 1)
        }
    }

    @ViewBuilder
    private func languageSwitcherRow(tokens: MountainSkinTokens) -> some View {
        let currentPref = L10n.preference
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "globe")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.50))
                Text(L10n.languageRowLabel)
                    .font(.system(size: 8.8, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.50))
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(AppLanguagePreference.allCases) { pref in
                    let on = (currentPref == pref)
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            hub.setLanguage(pref)
                        }
                    }) {
                        Text(pref.shortChipTitle)
                            .font(.system(size: 8.6, weight: on ? .bold : .medium, design: .rounded))
                            .foregroundColor(on ? .white : Color.white.opacity(0.58))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule()
                                    .fill(on ? tokens.primaryAccent.opacity(0.34) : tokens.cardSurface)
                                    .overlay(Capsule().strokeBorder(on ? tokens.brightHighlight.opacity(0.68) : Color.white.opacity(0.08), lineWidth: 0.7))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, 2)
    }

    @ViewBuilder
    private func telemetrySourceSection(tokens: MountainSkinTokens) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("TELEMETRY SOURCE")
                    .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    .tracking(0.9)
                    .foregroundColor(Color.white.opacity(0.46))
                Spacer()
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.18)) { showConfigDrawer.toggle() }
                }) {
                    Text(showConfigDrawer ? L10n.hideSettingsButton : L10n.setupCalibrateButton)
                        .font(.system(size: 9.2, weight: .medium))
                        .foregroundColor(tokens.brightHighlight)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                ForEach(TelemetrySourceMode.allCases) { mode in
                    let selected = (hub.config.sourceMode == mode)
                    let bgCol = selected ? tokens.primaryAccent.opacity(0.34) : tokens.cardSurface
                    let strokeCol = selected ? tokens.brightHighlight.opacity(0.65) : Color.white.opacity(0.08)
                    Button(action: { hub.setSourceMode(mode) }) {
                        Text(mode.badgeText)
                            .font(.system(size: 9.8, weight: .semibold, design: .monospaced))
                            .foregroundColor(selected ? .white : Color.white.opacity(0.58))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(bgCol)
                                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(strokeCol, lineWidth: 0.8))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            if isAntigravityActive(), let email = hub.snapshot.accountEmail, !email.isEmpty, hub.config.sourceMode == .liveFile {
                HStack(spacing: 5) {
                    Circle().fill(Color(red: 0.35, green: 0.88, blue: 0.56)).frame(width: 5, height: 5)
                    Text(L10n.connectedAccountStatus(email: email, updated: hub.lastUpdatedText))
                        .font(.system(size: 8.6, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.56))
                        .lineLimit(1)
                }
            }

            if let msg = hub.statusMessage, !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 8.8))
                    .foregroundColor(tokens.brightHighlight.opacity(0.90))
                    .lineLimit(2)
            }

            if hub.config.sourceMode == .liveFile && !hub.snapshot.valid {
                let widgetPlatform = hub.platform(for: widgetId)
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.liveWaitingData(widgetPlatform.displayTitle))
                        .font(.system(size: 9.2, weight: .semibold))
                        .foregroundColor(tokens.brightHighlight)
                    Text(widgetPlatform.connectHint)
                        .font(.system(size: 8.8))
                        .foregroundColor(Color.white.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        actionChip(L10n.autoConnectLocalAgentsChip) { hub.connectInstalledAgents(flavorOverride: widgetPlatform) }
                        actionChip(L10n.manualCalibrateChip) {
                            showConfigDrawer = true
                            showCalibrate = true
                        }
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 9)
                        .fill(tokens.primaryAccent.opacity(0.12))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(tokens.brightHighlight.opacity(0.32), lineWidth: 0.7))
                )
            }

            if showConfigDrawer {
                configDrawerBody(tokens: tokens)
            }

            if hub.config.widgets.count > 1 {
                Button(action: { hub.removeWidget(id: widgetId) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "trash").font(.system(size: 9))
                        Text(L10n.removePeakButton).font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundColor(Color(red: 1.0, green: 0.52, blue: 0.52))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color.red.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func configDrawerBody(tokens: MountainSkinTokens) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(L10n.menuBarIconLabel)
                    .font(.system(size: 9.5))
                    .foregroundColor(Color.white.opacity(0.62))
                Spacer()
                Button(action: { hub.toggleMenuBarIcon() }) {
                    Text(hub.config.showMenuBarIcon ? L10n.menuBarVisibleButton : L10n.menuBarHiddenButton)
                        .font(.system(size: 9.2, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(hub.config.showMenuBarIcon ? tokens.primaryAccent.opacity(0.32) : Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
            }

            HStack {
                Text(L10n.controlLawLabel)
                    .font(.system(size: 9.5))
                    .foregroundColor(Color.white.opacity(0.62))
                Spacer()
                ForEach(ControlFilterMode.allCases) { mode in
                    let on = (hub.config.filterMode == mode)
                    Button(action: { hub.setFilterMode(mode) }) {
                        Text(mode == .fsdCybernetic ? L10n.filterAsymmetricShort : L10n.filterRawShort)
                            .font(.system(size: 9.2, weight: .semibold))
                            .foregroundColor(on ? .white : Color.white.opacity(0.52))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(on ? tokens.primaryAccent.opacity(0.38) : Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }

            if hub.config.sourceMode == .customCommand {
                HStack(spacing: 6) {
                    TextField(L10n.customCommandPlaceholder, text: $cmdDraft)
                        .textFieldStyle(.plain)
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundColor(.white)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.38)))
                        .onAppear { cmdDraft = hub.config.customCommand }
                    Button(L10n.applyButton) { hub.updateCustomCommand(cmdDraft) }
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 6).fill(tokens.primaryAccent))
                        .buttonStyle(.plain)
                }
            }

            HStack(spacing: 6) {
                actionChip(L10n.autoConnectShortChip) { hub.connectInstalledAgents(flavorOverride: hub.platform(for: widgetId)) }
                actionChip(L10n.snapshotDirChip) {
                    DialPaths.ensureDirectories()
                    NSWorkspace.shared.open(URL(fileURLWithPath: DialPaths.configDir))
                }
                actionChip(showCalibrate ? L10n.hideCalibrateChip : L10n.manualCalibrateChip) { showCalibrate.toggle() }
            }

            if showCalibrate {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("5H \(Int(calSprint))%").font(.system(size: 9.2, design: .monospaced)).foregroundColor(.white.opacity(0.85))
                        AlpenglowScrubBar(fraction: calSprint / 100.0) { calSprint = round($0 * 100) }
                    }
                    HStack {
                        Text("1W \(Int(calWeekly))%").font(.system(size: 9.2, design: .monospaced)).foregroundColor(.white.opacity(0.85))
                        AlpenglowScrubBar(fraction: calWeekly / 100.0) { calWeekly = round($0 * 100) }
                    }
                    Button(L10n.writeLiveAndSwitchButton) {
                        hub.writeManualCalibration(geminiSprintPct: calSprint, geminiWeeklyPct: calWeekly, credits: calCredits)
                        showCalibrate = false
                    }
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(tokens.primaryAccent))
                    .buttonStyle(.plain)
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.28)))
            }

            if let msg = hub.statusMessage {
                Text(msg)
                    .font(.system(size: 9.2))
                    .foregroundColor(Color(red: 0.56, green: 0.92, blue: 0.74))
                    .lineLimit(2)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.24)))
    }

    // MARK: - Small Reusable Tiles

    @ViewBuilder
    private func kpiTile(title: String, value: String, valueColor: Color, bg: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 8.2, weight: .semibold)).foregroundColor(Color.white.opacity(0.48))
            Text(value).font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundColor(valueColor).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5.5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 9).fill(bg))
    }

    @ViewBuilder
    private func modelPoolRow(group: ModelQuotaGroup, isSelected: Bool, primaryWindow: PrimaryMetricWindow, tokens: MountainSkinTokens) -> some View {
        let sFrac = group.sprintFraction
        let wFrac = group.weeklyFraction
        let heroFrac = (primaryWindow == .fiveHour) ? sFrac : wFrac
        let barColor = RGBColor.daylight3(
            night: RGBColor(r: 0.58, g: 0.72, b: 0.88),
            dusk:  RGBColor(r: 0.96, g: 0.62, b: 0.24),
            dawn:  RGBColor(r: 1.00, g: 0.82, b: 0.36),
            level: heroFrac
        )
        let reset = (primaryWindow == .fiveHour)
            ? (group.sprintBucket?.formattedResetCountdown() ?? "--")
            : (group.weeklyBucket?.formattedResetCountdown() ?? "--")
        let rowBg = isSelected ? tokens.primaryAccent.opacity(0.16) : tokens.cardSurface
        let rowStroke = isSelected ? tokens.brightHighlight.opacity(0.55) : Color.white.opacity(0.07)

        Button(action: { hub.updateWidget(widgetId) { $0.selectedGroupId = group.id } }) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    HStack(spacing: 5) {
                        Circle().fill(barColor).frame(width: 6, height: 6)
                        Text(group.displayName).font(.system(size: 10.5, weight: .semibold)).foregroundColor(.white).lineLimit(1)
                        if let prov = group.provider, !prov.isEmpty {
                            Text(prov.uppercased())
                                .font(.system(size: 7.4, weight: .bold, design: .monospaced))
                                .foregroundColor(tokens.brightHighlight.opacity(0.85))
                                .padding(.horizontal, 4.5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(tokens.primaryAccent.opacity(0.20)))
                        }
                    }
                    Spacer()
                    Text("↻ \(reset)").font(.system(size: 9, design: .monospaced)).foregroundColor(Color.white.opacity(0.50))
                    Text("\(TelemetryHub.formatDisplayPercent(heroFrac))%").font(.system(size: 11.5, weight: .bold, design: .monospaced)).foregroundColor(.white)
                }

                VStack(spacing: 2.5) {
                    progressBarRow(label: "5H", fraction: sFrac, barColor: primaryWindow == .fiveHour ? barColor : tokens.secondaryBarColor)
                    if group.weeklyBucket != nil {
                        progressBarRow(label: "1W", fraction: wFrac, barColor: primaryWindow == .oneWeek ? barColor : tokens.secondaryBarColor)
                    }
                }
            }
            .padding(8)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(rowBg)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(rowStroke, lineWidth: 0.85))
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func progressBarRow(label: String, fraction: Double, barColor: Color) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.system(size: 8.2, weight: .semibold, design: .monospaced)).foregroundColor(Color.white.opacity(0.48)).frame(width: 16, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.10))
                    Capsule().fill(barColor).frame(width: max(3, geo.size.width * CGFloat(min(max(fraction, 0), 1))))
                }
            }
            .frame(height: 3.8)
            Text("\(TelemetryHub.formatDisplayPercent(fraction))%").font(.system(size: 8.2, design: .monospaced)).foregroundColor(Color.white.opacity(0.58)).frame(width: 28, alignment: .trailing)
        }
    }

    @ViewBuilder
    private func actionChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9.2, weight: .medium))
                .foregroundColor(Color.white.opacity(0.88))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 6)
                .padding(.vertical, 4.5)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.white.opacity(0.09))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Bespoke Pure-SwiftUI Daylight Scrub Bar

struct AlpenglowScrubBar: View {
    let fraction: Double
    let onScrub: (Double) -> Void

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let clamped = min(max(fraction, 0), 1)
            let knobX = clamped * w

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.14, green: 0.19, blue: 0.32),
                                Color(red: 0.44, green: 0.34, blue: 0.46),
                                Color(red: 0.96, green: 0.66, blue: 0.24),
                                Color(red: 1.00, green: 0.88, blue: 0.50)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .opacity(0.32)
                    .frame(height: 5)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.56, green: 0.72, blue: 0.92),
                                Color(red: 0.98, green: 0.70, blue: 0.28),
                                Color(red: 1.00, green: 0.92, blue: 0.62)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(5, knobX), height: 5)

                Circle()
                    .fill(Color.white)
                    .frame(width: 12, height: 12)
                    .shadow(color: Color(red: 1.0, green: 0.82, blue: 0.42).opacity(0.65), radius: 5, x: 0, y: 0)
                    .offset(x: min(max(0, knobX - 6), w - 12))
            }
            .frame(height: 16)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let f = min(max(Double(value.location.x / w), 0.0), 1.0)
                        onScrub(f)
                    }
            )
        }
        .frame(height: 16)
    }
}

// MARK: - Bespoke Pure-SwiftUI macOS Liquid Glass Opacity Bar (0.00 Clear <-> 1.00 Regular Frosted)

struct GlassOpacityScrubBar: View {
    let value: Double
    let onScrub: (Double) -> Void
    var onScrubEnd: (() -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let norm = min(max(value, 0.0), 1.0)
            let knobX = norm * w

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.10), Color.white.opacity(0.54)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 4.5)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.45), Color.white.opacity(0.94)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(5, knobX), height: 4.5)

                Circle()
                    .fill(Color.white)
                    .frame(width: 11, height: 11)
                    .shadow(color: Color.white.opacity(0.55), radius: 4, x: 0, y: 0)
                    .offset(x: min(max(0, knobX - 5.5), w - 11))
            }
            .frame(height: 15)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let t = min(max(Double(drag.location.x / w), 0.0), 1.0)
                        onScrub(t)
                    }
                    .onEnded { drag in
                        let t = min(max(Double(drag.location.x / w), 0.0), 1.0)
                        onScrub(t)
                        onScrubEnd?()
                    }
            )
        }
        .frame(height: 15)
    }
}

private struct SpinningRefreshIcon: View {
    let isSyncing: Bool
    let color: Color

    var body: some View {
        ZStack {
            Circle().fill(Color.white.opacity(0.10))
            if isSyncing {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { tl in
                    let deg = (tl.date.timeIntervalSinceReferenceDate * 360.0).truncatingRemainder(dividingBy: 360.0)
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(color)
                        .frame(width: 12, height: 12)
                        .rotationEffect(.degrees(deg), anchor: .center)
                }
            } else {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(color)
                    .frame(width: 12, height: 12)
            }
        }
        .frame(width: 22, height: 22)
        .fixedSize()
    }
}

