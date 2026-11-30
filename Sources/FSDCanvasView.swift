import SwiftUI

private typealias ViewState<Value> = SwiftUI.State<Value>

// MARK: - Tesla FSD Visual Theme Palette

enum FSDPalette {
    static func accent(for state: FSDDriveState) -> Color {
        switch state {
        case .engagedOptimal:    return Color(red: 0.18, green: 0.56, blue: 1.00) // Tesla Autopilot Blue #2E8FFF
        case .cruisingModerate:  return Color(red: 0.22, green: 0.74, blue: 0.97) // Crisp Cyan #38BDF8
        case .takeoverWarning:   return Color(red: 0.98, green: 0.65, blue: 0.12) // Tesla Amber #FAA61F
        case .criticalDisengage: return Color(red: 1.00, green: 0.23, blue: 0.31) // Tesla Alert Red #FF3B4F
        case .signalLost:        return Color(red: 0.44, green: 0.50, blue: 0.60) // Stealth Slate
        }
    }

    static func accentBright(for state: FSDDriveState) -> Color {
        switch state {
        case .engagedOptimal:    return Color(red: 0.42, green: 0.82, blue: 1.00)
        case .cruisingModerate:  return Color(red: 0.54, green: 0.88, blue: 1.00)
        case .takeoverWarning:   return Color(red: 1.00, green: 0.82, blue: 0.36)
        case .criticalDisengage: return Color(red: 1.00, green: 0.48, blue: 0.54)
        case .signalLost:        return Color(red: 0.62, green: 0.68, blue: 0.76)
        }
    }

    static let obsidianCenter = Color(red: 0.085, green: 0.105, blue: 0.155)
    static let obsidianEdge   = Color(red: 0.035, green: 0.045, blue: 0.072)
    static let panelSurface   = Color(red: 0.055, green: 0.070, blue: 0.105)
    static let cardSurface    = Color(red: 0.095, green: 0.118, blue: 0.168)
    static let weeklyArcColor = Color(red: 0.66, green: 0.78, blue: 0.94)
}

// MARK: - Tesla FSD Circular Cockpit Dial (240x240)

struct FSDDialView: View {
    @ObservedObject var viewModel: DialViewModel
    var staticPhase: Double? = nil // non-nil during deterministic PNG preview rendering
    @ViewState private var isHovering = false

    private let dialSize: CGFloat = 244

    var body: some View {
        Group {
            if let fixedPhase = staticPhase {
                dialContent(phase: fixedPhase)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    dialContent(phase: t)
                }
            }
        }
        .frame(width: dialSize, height: dialSize)
        .contentShape(Circle())
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.18)) {
                isHovering = hovering
            }
        }
        .onTapGesture {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                viewModel.toggleExpanded()
            }
        }
    }

    @ViewBuilder
    private func dialContent(phase: Double) -> some View {
        let telemetry = viewModel.telemetry
        let accent = FSDPalette.accent(for: telemetry.driveState)
        let accentBright = FSDPalette.accentBright(for: telemetry.driveState)
        let sprintPct = Int(round(telemetry.displayedSprintFraction * 100))
        let group = viewModel.activeGroup

        ZStack {
            // 1. Deep Obsidian Bezel Housing
            Circle()
                .fill(
                    RadialGradient(
                        colors: [FSDPalette.obsidianCenter, FSDPalette.obsidianEdge],
                        center: UnitPoint(x: 0.5, y: 0.32),
                        startRadius: 10,
                        endRadius: dialSize * 0.55
                    )
                )

            // 2. Tesla FSD 3D Perspective Road + Trajectory Ribbon + Concentric Telemetry Arcs
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) / 2

                drawAtmosphereGlow(ctx: &ctx, size: size, accent: accent, state: telemetry.driveState)
                drawFSDRoadAndTrajectory(
                    ctx: &ctx,
                    size: size,
                    phase: phase,
                    curvature: telemetry.steeringCurvature,
                    burnRate: telemetry.burnRatePerHour,
                    accent: accent,
                    accentBright: accentBright,
                    state: telemetry.driveState
                )
                drawEgoVehicleVector(
                    ctx: &ctx,
                    size: size,
                    phase: phase,
                    accent: accent,
                    accentBright: accentBright,
                    state: telemetry.driveState
                )
                drawPrecisionTicks(
                    ctx: &ctx,
                    center: center,
                    radius: radius - 11,
                    sprintFraction: telemetry.driveState == .signalLost ? 0 : telemetry.displayedSprintFraction,
                    accent: accent
                )
                drawDualTelemetryArcs(
                    ctx: &ctx,
                    center: center,
                    radius: radius,
                    sprintFraction: telemetry.driveState == .signalLost ? 0 : telemetry.displayedSprintFraction,
                    weeklyFraction: telemetry.driveState == .signalLost ? 0 : telemetry.displayedWeeklyFraction,
                    accent: accent,
                    accentBright: accentBright
                )
            }
            .clipShape(Circle())

            // 3. Hairline Machined Rim Bevel
            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.24),
                            Color.white.opacity(0.06),
                            accent.opacity(0.22),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )

            // 4. Crisp HUD Typography Layer
            VStack(spacing: 0) {
                // Top Autopilot Engagement Pill
                HStack(spacing: 5) {
                    AutopilotWheelIcon(color: accentBright, active: telemetry.driveState != .signalLost)
                        .frame(width: 13, height: 13)
                    Text(statusPillText(telemetry: telemetry))
                        .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                        .tracking(1.1)
                        .foregroundColor(telemetry.isSynthetic ? Color(red: 0.98, green: 0.78, blue: 0.36) : accentBright)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.45))
                        .overlay(
                            Capsule().strokeBorder(accent.opacity(0.35), lineWidth: 0.7)
                        )
                )
                .padding(.top, 39)

                Spacer().frame(height: 3)

                // Hero Model Balance Readout (Tesla Speedometer Typography)
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(telemetry.driveState == .signalLost ? "--" : "\(sprintPct)")
                        .font(.system(size: 44, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                        .shadow(color: accent.opacity(0.35), radius: 10, x: 0, y: 0)
                    Text("%")
                        .font(.system(size: 15, weight: .regular, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.62))
                        .offset(y: -13)
                }
                .frame(height: 44)

                // Active Model Group + 5h Reset Countdown
                HStack(spacing: 4) {
                    Text(group?.shortCode ?? "AGY")
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .tracking(0.8)
                        .foregroundColor(Color.white.opacity(0.86))
                    Text("·")
                        .foregroundColor(Color.white.opacity(0.38))
                    if let reset = group?.sprintBucket?.formattedResetCountdown() {
                        Text("↻ \(reset)")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(Color.white.opacity(0.66))
                    } else {
                        Text("5H")
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundColor(Color.white.opacity(0.55))
                    }
                }
                .padding(.top, 2)

                // 7d Weekly Sub-Readout & AI Credits Micro-Badge
                HStack(spacing: 6) {
                    let weeklyPct = Int(round(telemetry.displayedWeeklyFraction * 100))
                    Text("7D \(telemetry.driveState == .signalLost ? "--" : "\(weeklyPct)%")")
                        .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                        .foregroundColor(FSDPalette.weeklyArcColor.opacity(0.82))

                    if let cr = viewModel.snapshot.aiCreditsRemaining {
                        Text("⚡\(Int(round(cr)))")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(Color(red: 0.45, green: 0.90, blue: 0.72))
                    }
                }
                .padding(.top, 3)

                Spacer()

                // Bottom Tesla Power / Burn Rate Strip
                burnMeterView(telemetry: telemetry, accent: accent, accentBright: accentBright)
                    .padding(.bottom, 16)
            }

            // 5. Whisper-Quiet Hover Micro-Controls (Zen Desktop when idle)
            if isHovering {
                VStack {
                    HStack {
                        Button(action: { viewModel.toggleWindowLayer() }) {
                            Image(systemName: viewModel.config.windowLayer == .floatingTop ? "pin.fill" : "pin")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.white.opacity(0.88))
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(Color.black.opacity(0.62)))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .help(viewModel.config.windowLayer == .floatingTop ? "取消置顶（贴回壁纸层）" : "置顶悬浮")

                        Spacer()

                        Button(action: {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                viewModel.toggleExpanded()
                            }
                        }) {
                            Image(systemName: viewModel.isExpanded ? "chevron.left" : "slider.horizontal.3")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.white.opacity(0.88))
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(Color.black.opacity(0.62)))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                        .help(viewModel.isExpanded ? "收起明细面板" : "展开分模型账本与配置")
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 24)
                    Spacer()
                }
                .transition(.opacity)
            }
        }
        .shadow(color: Color.black.opacity(0.55), radius: 18, x: 0, y: 10)
    }

    private func statusPillText(telemetry: TelemetryOutput) -> String {
        let mode = viewModel.config.sourceMode.badgeText
        switch telemetry.driveState {
        case .engagedOptimal:    return "FSD · \(mode)"
        case .cruisingModerate:  return "CRUISE · \(mode)"
        case .takeoverWarning:   return "LOW · \(mode)"
        case .criticalDisengage: return "ALERT · \(mode)"
        case .signalLost:        return "NO SIG · \(mode)"
        }
    }

    @ViewBuilder
    private func burnMeterView(telemetry: TelemetryOutput, accent: Color, accentBright: Color) -> some View {
        let normalizedBurn = min(max(telemetry.burnRatePerHour / 0.50, 0.0), 1.0)
        VStack(spacing: 3) {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: 72, height: 2.5)
                Capsule()
                    .fill(LinearGradient(colors: [accent, accentBright], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(8, 72 * CGFloat(normalizedBurn)), height: 2.5)
            }
            Text(burnCaption(telemetry: telemetry))
                .font(.system(size: 7.5, weight: .medium, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.48))
        }
    }

    private func burnCaption(telemetry: TelemetryOutput) -> String {
        if telemetry.driveState == .signalLost { return "WAITING SYNC" }
        if telemetry.burnRatePerHour < 0.005 { return "IDLE · STANDBY" }
        let pctPerHr = Int(round(telemetry.burnRatePerHour * 100))
        if let eta = telemetry.estimatedMinutesToEmpty, eta < 600 {
            let h = Int(eta) / 60
            let m = Int(eta) % 60
            return "-\(pctPerHr)%/H · \(h)H\(m)M"
        }
        return "-\(pctPerHr)%/H"
    }

    // MARK: - Canvas Drawing Primitives

    private func drawAtmosphereGlow(ctx: inout GraphicsContext, size: CGSize, accent: Color, state: FSDDriveState) {
        let horizonY = size.height * 0.56
        let glowCenter = CGPoint(x: size.width / 2, y: horizonY)
        let glowRect = CGRect(x: 0, y: horizonY - 75, width: size.width, height: 155)
        let opacity: Double = (state == .signalLost) ? 0.08 : 0.22
        ctx.fill(
            Path(ellipseIn: glowRect),
            with: .radialGradient(
                Gradient(colors: [accent.opacity(opacity), accent.opacity(opacity * 0.28), .clear]),
                center: glowCenter,
                startRadius: 2,
                endRadius: size.width * 0.48
            )
        )
    }

    private func drawFSDRoadAndTrajectory(
        ctx: inout GraphicsContext,
        size: CGSize,
        phase: Double,
        curvature: Double,
        burnRate: Double,
        accent: Color,
        accentBright: Color,
        state: FSDDriveState
    ) {
        let w = size.width
        let h = size.height
        let horizonY = h * 0.57
        let bottomY = h * 0.98
        let cx = w * 0.5
        // Gentle organic Autopilot curve sway
        let sway = sin(phase * 0.65) * 6.0 + curvature * 16.0
        let vanishX = cx + sway

        // 1. Subtle Occupancy Grid Horizon Lines
        for i in 1...4 {
            let t = pow(Double(i) / 4.0, 1.8)
            let y = horizonY + (bottomY - horizonY) * t
            let halfSpan = (w * 0.14) + (w * 0.42) * t
            var gridLine = Path()
            gridLine.move(to: CGPoint(x: cx - halfSpan, y: y))
            gridLine.addLine(to: CGPoint(x: cx + halfSpan, y: y))
            ctx.stroke(gridLine, with: .color(Color.white.opacity(0.04 + 0.04 * t)), lineWidth: 0.6)
        }

        // 2. Outer Perspective Lane Boundaries (Left & Right FSD Road Rails)
        let leftTop = CGPoint(x: vanishX - 18, y: horizonY)
        let leftBottom = CGPoint(x: cx - 74, y: bottomY)
        let leftCtrl = CGPoint(x: cx - 34 + sway * 0.35, y: horizonY + (bottomY - horizonY) * 0.46)

        let rightTop = CGPoint(x: vanishX + 18, y: horizonY)
        let rightBottom = CGPoint(x: cx + 74, y: bottomY)
        let rightCtrl = CGPoint(x: cx + 34 + sway * 0.35, y: horizonY + (bottomY - horizonY) * 0.46)

        var leftLane = Path()
        leftLane.move(to: leftBottom)
        leftLane.addQuadCurve(to: leftTop, control: leftCtrl)

        var rightLane = Path()
        rightLane.move(to: rightBottom)
        rightLane.addQuadCurve(to: rightTop, control: rightCtrl)

        let laneGradient = Gradient(colors: [
            Color.white.opacity(0.28),
            Color.white.opacity(0.14),
            Color.white.opacity(0.0)
        ])
        ctx.stroke(leftLane, with: .linearGradient(laneGradient, startPoint: CGPoint(x: cx, y: bottomY), endPoint: CGPoint(x: cx, y: horizonY)), lineWidth: 1.2)
        ctx.stroke(rightLane, with: .linearGradient(laneGradient, startPoint: CGPoint(x: cx, y: bottomY), endPoint: CGPoint(x: cx, y: horizonY)), lineWidth: 1.2)

        // Adjacent subtle shoulder lanes
        var outerLeft = Path()
        outerLeft.move(to: CGPoint(x: cx - 118, y: bottomY))
        outerLeft.addQuadCurve(to: CGPoint(x: vanishX - 42, y: horizonY), control: CGPoint(x: cx - 68 + sway * 0.35, y: horizonY + (bottomY - horizonY) * 0.46))

        var outerRight = Path()
        outerRight.move(to: CGPoint(x: cx + 118, y: bottomY))
        outerRight.addQuadCurve(to: CGPoint(x: vanishX + 42, y: horizonY), control: CGPoint(x: cx + 68 + sway * 0.35, y: horizonY + (bottomY - horizonY) * 0.46))

        ctx.stroke(outerLeft, with: .color(Color.white.opacity(0.08)), style: StrokeStyle(lineWidth: 0.9, dash: [4, 5]))
        ctx.stroke(outerRight, with: .color(Color.white.opacity(0.08)), style: StrokeStyle(lineWidth: 0.9, dash: [4, 5]))

        // 3. Signature Tesla FSD Luminous Trajectory Ribbon
        let ribbonOpacity = (state == .signalLost) ? 0.16 : 0.42
        var ribbon = Path()
        let rTopLeft = CGPoint(x: vanishX - 5.5, y: horizonY + 4)
        let rTopRight = CGPoint(x: vanishX + 5.5, y: horizonY + 4)
        let rBotLeft = CGPoint(x: cx - 22, y: h * 0.86)
        let rBotRight = CGPoint(x: cx + 22, y: h * 0.86)
        let rCtrlLeft = CGPoint(x: cx - 10 + sway * 0.35, y: horizonY + (h * 0.86 - horizonY) * 0.45)
        let rCtrlRight = CGPoint(x: cx + 10 + sway * 0.35, y: horizonY + (h * 0.86 - horizonY) * 0.45)

        ribbon.move(to: rBotLeft)
        ribbon.addQuadCurve(to: rTopLeft, control: rCtrlLeft)
        ribbon.addLine(to: rTopRight)
        ribbon.addQuadCurve(to: rBotRight, control: rCtrlRight)
        ribbon.closeSubpath()

        ctx.fill(
            ribbon,
            with: .linearGradient(
                Gradient(colors: [accent.opacity(ribbonOpacity), accentBright.opacity(ribbonOpacity * 0.55), accent.opacity(0.0)]),
                startPoint: CGPoint(x: cx, y: h * 0.86),
                endPoint: CGPoint(x: vanishX, y: horizonY + 4)
            )
        )

        // Glowing FSD Center Path Spine
        var spine = Path()
        spine.move(to: CGPoint(x: cx, y: h * 0.84))
        spine.addQuadCurve(to: CGPoint(x: vanishX, y: horizonY + 3), control: CGPoint(x: cx + sway * 0.35, y: horizonY + (h * 0.84 - horizonY) * 0.45))

        ctx.stroke(
            spine,
            with: .linearGradient(
                Gradient(colors: [accentBright.opacity(0.92), accent.opacity(0.55), .clear]),
                startPoint: CGPoint(x: cx, y: h * 0.84),
                endPoint: CGPoint(x: vanishX, y: horizonY + 3)
            ),
            style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
        )

        // 4. Animated Forward-Flowing Perspective Chevrons / Road Pulses
        let speed = 0.42 + min(burnRate * 1.8, 1.4)
        let dashCount = 4
        for idx in 0..<dashCount {
            let rawProgress = (Double(idx) / Double(dashCount) + phase * speed).truncatingRemainder(dividingBy: 1.0)
            let depth = pow(rawProgress, 1.9) // perspective acceleration toward camera
            let y = horizonY + 6 + (h * 0.81 - (horizonY + 6)) * depth
            let xCenter = quadPoint(
                t: 1.0 - depth,
                p0: CGPoint(x: cx, y: h * 0.84),
                p1: CGPoint(x: cx + sway * 0.35, y: horizonY + (h * 0.84 - horizonY) * 0.45),
                p2: CGPoint(x: vanishX, y: horizonY + 3)
            ).x
            let halfW = 3.5 + 14.0 * depth
            let chevronH = 1.8 + 3.2 * depth

            var chevron = Path()
            chevron.move(to: CGPoint(x: xCenter - halfW, y: y + chevronH))
            chevron.addLine(to: CGPoint(x: xCenter, y: y))
            chevron.addLine(to: CGPoint(x: xCenter + halfW, y: y + chevronH))

            let fade = sin(rawProgress * .pi) * 0.72
            ctx.stroke(chevron, with: .color(accentBright.opacity(fade)), style: StrokeStyle(lineWidth: 1.1 + 0.6 * depth, lineCap: .round, lineJoin: .round))
        }
    }

    private func drawEgoVehicleVector(
        ctx: inout GraphicsContext,
        size: CGSize,
        phase: Double,
        accent: Color,
        accentBright: Color,
        state: FSDDriveState
    ) {
        let cx = size.width * 0.5
        let cy = size.height * 0.805

        // Subtle forward LIDAR / perception radar pulse ring
        if state != .signalLost {
            let pulse = (phase * 0.55).truncatingRemainder(dividingBy: 1.0)
            let pr = 11.0 + pulse * 26.0
            let pRect = CGRect(x: cx - pr, y: cy - pr * 0.45, width: pr * 2, height: pr * 0.9)
            ctx.stroke(Path(ellipseIn: pRect), with: .color(accentBright.opacity((1.0 - pulse) * 0.28)), lineWidth: 1.0)
        }

        // Sleek Tesla-like Minimalist Top-Rear Vector Silhouette
        let carW: CGFloat = 20
        let carH: CGFloat = 26
        let bodyRect = CGRect(x: cx - carW / 2, y: cy - carH / 2, width: carW, height: carH)
        let bodyPath = Path(roundedRect: bodyRect, cornerRadius: 7)

        ctx.fill(
            bodyPath,
            with: .linearGradient(
                Gradient(colors: [Color(red: 0.76, green: 0.81, blue: 0.88), Color(red: 0.36, green: 0.42, blue: 0.52)]),
                startPoint: CGPoint(x: cx, y: bodyRect.minY),
                endPoint: CGPoint(x: cx, y: bodyRect.maxY)
            )
        )
        ctx.stroke(bodyPath, with: .color(Color.white.opacity(0.45)), lineWidth: 0.8)

        // Panoramic glass canopy
        let glassRect = CGRect(x: cx - 6.5, y: cy - 6.5, width: 13, height: 13.5)
        ctx.fill(Path(roundedRect: glassRect, cornerRadius: 4), with: .color(Color(red: 0.06, green: 0.08, blue: 0.13)))

        // Signature lightbar tail accent
        var tailLight = Path()
        tailLight.move(to: CGPoint(x: cx - 6.5, y: bodyRect.maxY - 2.2))
        tailLight.addLine(to: CGPoint(x: cx + 6.5, y: bodyRect.maxY - 2.2))
        let tailColor = (state == .criticalDisengage || state == .takeoverWarning) ? accent : Color(red: 1.0, green: 0.26, blue: 0.32)
        ctx.stroke(tailLight, with: .color(tailColor.opacity(0.95)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
    }

    private func drawPrecisionTicks(
        ctx: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        sprintFraction: Double,
        accent: Color
    ) {
        let startDeg = 140.0
        let sweepDeg = 260.0
        let totalTicks = 52
        for i in 0...totalTicks {
            let ratio = Double(i) / Double(totalTicks)
            let deg = startDeg + sweepDeg * ratio
            let rad = deg * .pi / 180.0
            let isMajor = (i % 13 == 0)
            let innerR = radius - (isMajor ? 6.5 : 3.5)
            let p1 = CGPoint(x: center.x + cos(rad) * innerR, y: center.y + sin(rad) * innerR)
            let p2 = CGPoint(x: center.x + cos(rad) * radius, y: center.y + sin(rad) * radius)
            var tick = Path()
            tick.move(to: p1)
            tick.addLine(to: p2)
            let lit = ratio <= sprintFraction + 0.001
            let color = lit ? accent.opacity(isMajor ? 0.90 : 0.42) : Color.white.opacity(isMajor ? 0.18 : 0.07)
            ctx.stroke(tick, with: .color(color), lineWidth: isMajor ? 1.2 : 0.75)
        }
    }

    private func drawDualTelemetryArcs(
        ctx: inout GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        sprintFraction: Double,
        weeklyFraction: Double,
        accent: Color,
        accentBright: Color
    ) {
        let startAngle = Angle.degrees(140)
        let endAngleFull = Angle.degrees(400) // 260° sweep
        let outerR = radius - 19.5
        let innerR = radius - 28.5

        // Background tracks
        var outerTrack = Path()
        outerTrack.addArc(center: center, radius: outerR, startAngle: startAngle, endAngle: endAngleFull, clockwise: false)
        ctx.stroke(outerTrack, with: .color(Color.white.opacity(0.08)), style: StrokeStyle(lineWidth: 5.0, lineCap: .round))

        var innerTrack = Path()
        innerTrack.addArc(center: center, radius: innerR, startAngle: startAngle, endAngle: endAngleFull, clockwise: false)
        ctx.stroke(innerTrack, with: .color(Color.white.opacity(0.055)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

        // Inner 7D Weekly Cap Arc
        if weeklyFraction > 0.005 {
            let weeklyEnd = Angle.degrees(140 + 260 * min(max(weeklyFraction, 0), 1))
            var weeklyArc = Path()
            weeklyArc.addArc(center: center, radius: innerR, startAngle: startAngle, endAngle: weeklyEnd, clockwise: false)
            ctx.stroke(weeklyArc, with: .color(FSDPalette.weeklyArcColor.opacity(0.58)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }

        // Outer 5H Sprint Primary Arc (glow + core + tip beacon)
        if sprintFraction > 0.005 {
            let clamped = min(max(sprintFraction, 0), 1)
            let sprintEndDeg = 140.0 + 260.0 * clamped
            let sprintEnd = Angle.degrees(sprintEndDeg)

            var sprintArc = Path()
            sprintArc.addArc(center: center, radius: outerR, startAngle: startAngle, endAngle: sprintEnd, clockwise: false)

            // Soft electric outer halo
            ctx.stroke(sprintArc, with: .color(accent.opacity(0.28)), style: StrokeStyle(lineWidth: 11.0, lineCap: .round))
            // Crisp glowing primary arc
            ctx.stroke(
                sprintArc,
                with: .linearGradient(
                    Gradient(colors: [accent.opacity(0.85), accentBright]),
                    startPoint: CGPoint(x: center.x - outerR, y: center.y + outerR * 0.5),
                    endPoint: CGPoint(x: center.x + outerR, y: center.y - outerR * 0.5)
                ),
                style: StrokeStyle(lineWidth: 5.0, lineCap: .round)
            )

            // Luminous tip indicator dot
            let tipRad = sprintEndDeg * .pi / 180.0
            let tip = CGPoint(x: center.x + cos(tipRad) * outerR, y: center.y + sin(tipRad) * outerR)
            ctx.fill(Path(ellipseIn: CGRect(x: tip.x - 3.6, y: tip.y - 3.6, width: 7.2, height: 7.2)), with: .color(.white))
            ctx.stroke(Path(ellipseIn: CGRect(x: tip.x - 6, y: tip.y - 6, width: 12, height: 12)), with: .color(accentBright.opacity(0.45)), lineWidth: 1.2)
        }
    }

    private func quadPoint(t: Double, p0: CGPoint, p1: CGPoint, p2: CGPoint) -> CGPoint {
        let u = 1.0 - t
        let x = u * u * p0.x + 2 * u * t * p1.x + t * t * p2.x
        let y = u * u * p0.y + 2 * u * t * p1.y + t * t * p2.y
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Iconic Tesla Autopilot Steering Wheel Vector Icon

struct AutopilotWheelIcon: View {
    let color: Color
    let active: Bool

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2 - 1.2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)

            var rim = Path()
            rim.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ctx.stroke(rim, with: .color(color.opacity(active ? 0.95 : 0.45)), lineWidth: 1.5)

            var spokes = Path()
            // Horizontal bar
            spokes.move(to: CGPoint(x: c.x - r + 1.2, y: c.y - 0.5))
            spokes.addLine(to: CGPoint(x: c.x + r - 1.2, y: c.y - 0.5))
            // Center bottom spoke
            spokes.move(to: CGPoint(x: c.x, y: c.y - 0.5))
            spokes.addLine(to: CGPoint(x: c.x, y: c.y + r - 1.0))
            ctx.stroke(spokes, with: .color(color.opacity(active ? 0.95 : 0.45)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

            // Hub dot
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 1.6, y: c.y - 1.8, width: 3.2, height: 3.2)), with: .color(color))
        }
    }
}
