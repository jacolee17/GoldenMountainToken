import SwiftUI
import AppKit
import Foundation

// Aliasing SwiftUI.State avoids macOS 27 Command Line Tools macro plugin dependency.
private typealias ViewState<Value> = SwiftUI.State<Value>

// MARK: - Tactile Liquid Glass Pill Button Style (Hover Glow + Specular Sheen + Click Compression)

private struct LiquidGlassUpdatePillStyle: ButtonStyle {
    let isHovered: Bool
    let sheenPhase: CGFloat
    let accentColor: Color
    let highlightColor: Color
    let isDownloading: Bool

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let scale: CGFloat = pressed ? 0.925 : (isHovered ? 1.065 : 1.0)
        let yOffset: CGFloat = pressed ? 1.0 : (isHovered ? -0.6 : 0.0)

        let bodyDarkTop: Double = pressed ? 0.30 : (isHovered ? 0.21 : 0.27)
        let bodyDarkBot: Double = pressed ? 0.40 : (isHovered ? 0.27 : 0.35)
        let meniscusTop: Double = pressed ? 0.44 : (isHovered ? 0.34 : 0.24)
        let rimTopAlpha: Double = pressed ? 0.88 : (isHovered ? 0.82 : 0.56)
        let rimAccentAlpha: Double = pressed ? 0.68 : (isHovered ? 0.58 : 0.34)
        let rimBotAlpha: Double = pressed ? 0.54 : (isHovered ? 0.46 : 0.26)
        let rimWidth: CGFloat = pressed ? 1.25 : (isHovered ? 1.15 : 0.90)

        configuration.label
            .padding(.horizontal, isDownloading ? 13 : 14)
            .frame(height: 31)
            .background(
                ZStack {
                    // 1. Real macOS 26/27 hardware NSGlassEffectView capsule (graceful optical fallback on macOS 14–15)
                    NativeMacOSLiquidGlass(
                        cornerRadius: 15.5,
                        glassOpacity: 0.14,
                        glassRefraction: 0.92,
                        glassDarkness: 0.18,
                        daylight: 0.80
                    )
                    .clipShape(Capsule())
                    .allowsHitTesting(false)

                    // 2. Balanced smoky-crystal optical scrim for crisp white legibility over both snow & night sky
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.black.opacity(bodyDarkTop),
                                    Color.black.opacity(bodyDarkBot)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // 3. Curved top liquid-lens meniscus specular reflection
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(meniscusTop),
                                    Color.white.opacity(isHovered ? 0.09 : 0.04),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // 4. Hover warm alpenglow caustic tint inside glass body
                    if isHovered || pressed {
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        highlightColor.opacity(pressed ? 0.26 : 0.16),
                                        accentColor.opacity(pressed ? 0.14 : 0.08),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }

                    // 5. Animated diagonal liquid-light sheen sweep on hover
                    GeometryReader { geo in
                        let w = max(1, geo.size.width)
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        Color.white.opacity(0.08),
                                        Color.white.opacity(0.42),
                                        highlightColor.opacity(0.28),
                                        Color.clear
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: w * 0.56, height: geo.size.height * 2.4)
                            .rotationEffect(.degrees(22))
                            .offset(x: sheenPhase * w)
                            .opacity(isHovered ? 1.0 : 0.0)
                    }
                    .clipShape(Capsule())
                    .allowsHitTesting(false)

                    // 6. Tactile click-down internal specular liquid flash
                    if pressed {
                        Capsule()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity(0.38),
                                        highlightColor.opacity(0.22),
                                        Color.clear
                                    ],
                                    center: .center,
                                    startRadius: 2,
                                    endRadius: 48
                                )
                            )
                            .allowsHitTesting(false)
                    }

                    // 7. Inner micro-bevel catch-light
                    Capsule()
                        .inset(by: 0.9)
                        .strokeBorder(
                            Color.white.opacity(pressed ? 0.30 : (isHovered ? 0.22 : 0.12)),
                            lineWidth: 0.55
                        )

                    // 8. Outer prismatic Cauchy Fresnel rim
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(rimTopAlpha),
                                    highlightColor.opacity(rimAccentAlpha),
                                    Color.white.opacity(0.14),
                                    Color.white.opacity(rimBotAlpha)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: rimWidth
                        )
                }
            )
            .shadow(
                color: accentColor.opacity(pressed ? 0.28 : (isHovered ? 0.44 : 0.18)),
                radius: pressed ? 5 : (isHovered ? 13 : 8),
                x: 0,
                y: pressed ? 0.5 : 1.5
            )
            .shadow(
                color: Color.black.opacity(pressed ? 0.42 : (isHovered ? 0.36 : 0.32)),
                radius: pressed ? 3 : (isHovered ? 11 : 7),
                x: 0,
                y: pressed ? 1 : (isHovered ? 5 : 3)
            )
            .scaleEffect(scale)
            .offset(y: yOffset)
            .animation(.spring(response: pressed ? 0.15 : 0.26, dampingFraction: pressed ? 0.66 : 0.70), value: pressed)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isHovered)
    }
}

// MARK: - Centered In-Widget Liquid Glass "更新" Button

struct WidgetUpdateGlassButton: View {
    @ObservedObject var updater: AppUpdateManager
    let accentColor: Color
    let highlightColor: Color
    let onTapUpdate: () -> Void

    @ViewState private var isPillHovered: Bool = false
    @ViewState private var isZoneHovered: Bool = false
    @ViewState private var isDismissHovered: Bool = false
    @ViewState private var sheenPhase: CGFloat = -1.35
    @ViewState private var cursorPushed: Bool = false

    private func setPointingCursor(_ active: Bool) {
        if active && !cursorPushed {
            NSCursor.pointingHand.push()
            cursorPushed = true
        } else if !active && cursorPushed {
            NSCursor.pop()
            cursorPushed = false
        }
    }

    private var canDismiss: Bool {
        guard let rel = updater.availableRelease else { return false }
        return !rel.mandatory && !updater.isDownloadingOrInstalling
    }

    var body: some View {
        let isDownloading = updater.isDownloadingOrInstalling

        HStack(spacing: 0) {
            // Symmetrical invisible counterweight on the left so revealing the trailing snooze button
            // on hover never shifts the centered Liquid Glass "更新" pill horizontally by even a pixel.
            if canDismiss {
                Color.clear
                    .frame(width: 24, height: 1)
                    .allowsHitTesting(false)
            }

            HStack(spacing: 5) {
                Button(action: onTapUpdate) {
                    pillLabelContent
                }
                .buttonStyle(
                    LiquidGlassUpdatePillStyle(
                        isHovered: isPillHovered,
                        sheenPhase: sheenPhase,
                        accentColor: accentColor,
                        highlightColor: highlightColor,
                        isDownloading: isDownloading
                    )
                )
                .onHover { hovering in
                    isPillHovered = hovering
                    setPointingCursor(hovering || isDismissHovered)
                    if hovering {
                        sheenPhase = -1.35
                        withAnimation(.easeInOut(duration: 0.62)) {
                            sheenPhase = 1.35
                        }
                    } else {
                        sheenPhase = -1.35
                    }
                }
                .help(tooltipText)

                // Subtle trailing Liquid Glass snooze button revealed only on hover (when non-mandatory).
                // Fixed 19x19 slot prevents horizontal jump; hit-testing activates only while hovered.
                if canDismiss {
                    Button(action: {
                        setPointingCursor(false)
                        withAnimation(.easeInOut(duration: 0.18)) {
                            updater.dismissWidgetPrompt()
                        }
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundColor(Color.white.opacity(isDismissHovered ? 0.96 : 0.72))
                            .frame(width: 19, height: 19)
                            .background(
                                ZStack {
                                    Circle().fill(Color.black.opacity(isDismissHovered ? 0.48 : 0.34))
                                    Circle().fill(Color.white.opacity(isDismissHovered ? 0.18 : 0.08))
                                    Circle().strokeBorder(Color.white.opacity(isDismissHovered ? 0.56 : 0.28), lineWidth: 0.75)
                                }
                            )
                            .scaleEffect(isDismissHovered ? 1.10 : 1.0)
                            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isDismissHovered)
                    }
                    .buttonStyle(.plain)
                    .opacity(isZoneHovered ? 1.0 : 0.0)
                    .scaleEffect(isZoneHovered ? 1.0 : 0.70)
                    .allowsHitTesting(isZoneHovered)
                    .animation(.spring(response: 0.22, dampingFraction: 0.74), value: isZoneHovered)
                    .onHover { hovering in
                        isDismissHovered = hovering
                        setPointingCursor(hovering || isPillHovered)
                    }
                    .help(L10n.updateSnoozeTooltip)
                }
            }
            .background(
                // Invisible hover bridge across the 5pt gap while hovered so gliding from pill to × never flickers
                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(isZoneHovered)
            )
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.18)) {
                    isZoneHovered = hovering
                }
                if !hovering {
                    isDismissHovered = false
                    setPointingCursor(false)
                }
            }
        }
        .onDisappear {
            setPointingCursor(false)
        }
    }

    @ViewBuilder
    private var pillLabelContent: some View {
        switch updater.state {
        case .downloading(_, let progress, _, _):
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.24), lineWidth: 1.7)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0.06, progress)))
                        .stroke(highlightColor, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 12, height: 12)

                Text("\(Int(round(progress * 100)))%")
                    .font(.system(size: 11.2, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.45), radius: 2, x: 0, y: 1)
            }

        case .verifying, .installing:
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(highlightColor)
                Text(L10n.updateWidgetInstallingLabel)
                    .font(.system(size: 11.2, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.45), radius: 2, x: 0, y: 1)
            }

        case .readyToRelaunch:
            HStack(spacing: 5) {
                Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(Color(red: 0.44, green: 0.94, blue: 0.64))
                Text(L10n.updateWidgetRestartLabel)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.45), radius: 2, x: 0, y: 1)
            }

        default:
            HStack(spacing: 5.5) {
                Circle()
                    .fill(highlightColor)
                    .frame(width: 5, height: 5)
                    .shadow(color: highlightColor.opacity(0.85), radius: 3.5, x: 0, y: 0)

                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white, highlightColor],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                Text(L10n.updateWidgetButtonTitle)
                    .font(.system(size: 11.8, weight: .semibold, design: .rounded))
                    .tracking(0.4)
                    .foregroundColor(.white)
                    .shadow(color: Color.black.opacity(0.45), radius: 2, x: 0, y: 1)
            }
        }
    }

    private var tooltipText: String {
        if let rel = updater.availableRelease {
            return L10n.updateWidgetTooltip(version: rel.version)
        }
        return L10n.updateSheetTitle
    }
}

// MARK: - Modal Panel Controller for Software Update Sheet

private final class UpdateModalPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.keyCode == 53 {
            onEscape?()
            return true
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "w" {
            onEscape?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class UpdatePanelController {
    private unowned let hub: TelemetryHub
    private var panel: UpdateModalPanel?

    init(hub: TelemetryHub) {
        self.hub = hub
    }

    func show() {
        if let existing = panel {
            existing.center()
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let size = NSSize(width: 406, height: 394)
        let p = UpdateModalPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.colorSpace = .sRGB
        p.hasShadow = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.isMovableByWindowBackground = true
        p.canHide = false
        p.hidesOnDeactivate = false
        p.isExcludedFromWindowsMenu = true
        p.onEscape = { [weak self] in
            self?.close()
        }

        let root = UpdateSheetView(hub: hub, updater: hub.updater) { [weak self] in
            self?.close()
        }
        let hosting = NSHostingView(rootView: root)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        p.contentView = hosting

        if let screen = NSScreen.main {
            let vf = screen.visibleFrame
            let origin = NSPoint(
                x: vf.midX - size.width * 0.5,
                y: vf.midY - size.height * 0.5
            )
            p.setFrame(NSRect(origin: origin, size: size), display: true)
        } else {
            p.center()
        }

        self.panel = p
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}

// MARK: - Primary CTA Liquid Glass Button Style for Update Sheet

private struct SheetLiquidGlassButtonStyle: ButtonStyle {
    let isHovered: Bool
    let accent: Color
    let highlight: Color

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    highlight.opacity(pressed ? 0.85 : (isHovered ? 1.0 : 0.92)),
                                    accent.opacity(pressed ? 0.82 : (isHovered ? 0.98 : 0.90))
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(pressed ? 0.34 : (isHovered ? 0.28 : 0.18)),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.white.opacity(isHovered ? 0.62 : 0.36), lineWidth: 0.9)
                }
            )
            .shadow(color: accent.opacity(isHovered ? 0.42 : 0.24), radius: isHovered ? 12 : 7, x: 0, y: pressed ? 1 : 3)
            .scaleEffect(pressed ? 0.965 : (isHovered ? 1.015 : 1.0))
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: pressed)
            .animation(.easeOut(duration: 0.16), value: isHovered)
    }
}

private struct UpdateProgressInfo {
    let progress: Double
    let received: Int64
    let expected: Int64
    let label: String
}

// MARK: - Software Update Modal Sheet View

struct UpdateSheetView: View {
    @ObservedObject var hub: TelemetryHub
    @ObservedObject var updater: AppUpdateManager
    let onClose: () -> Void

    @ViewState private var primaryHovered: Bool = false

    private let accent = Color(red: 0.96, green: 0.68, blue: 0.28)
    private let highlight = Color(red: 1.00, green: 0.85, blue: 0.48)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

        VStack(alignment: .leading, spacing: 12) {
            headerRow
            contentBody
            Spacer(minLength: 0)
            footerActions
        }
        .padding(18)
        .frame(width: 406, height: 394)
        .background(
            ZStack {
                NativeMacOSLiquidGlass(
                    cornerRadius: 22,
                    glassOpacity: 0.26,
                    glassRefraction: 0.78,
                    glassDarkness: 0.56,
                    daylight: 0.65
                )
                .clipShape(shape)
                .allowsHitTesting(false)

                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.06, green: 0.08, blue: 0.13).opacity(0.84),
                            Color(red: 0.04, green: 0.06, blue: 0.10).opacity(0.90)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

                LiquidGlassOpticalRimView(
                    cardSize: CGSize(width: 406, height: 394),
                    cornerRadius: 22,
                    isCircle: false,
                    isPink: false,
                    isNight: false,
                    isOffscreenPreview: false,
                    refraction: 0.76
                )
                .allowsHitTesting(false)
            }
        )
    }

    // MARK: Header

    private var headerRow: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(accent.opacity(0.18))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(highlight.opacity(0.45), lineWidth: 0.8)
                    )
                Image(systemName: "sparkles")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(highlight)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(L10n.updateSheetTitle)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(L10n.updateCurrentVersionLine(UpdateConfig.currentVersionDisplay))
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.56))
            }

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.74))
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.white.opacity(0.10)))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Main State Body

    @ViewBuilder
    private var contentBody: some View {
        switch updater.state {
        case .checking:
            VStack(spacing: 12) {
                Spacer(minLength: 24)
                ProgressView()
                    .controlSize(.regular)
                    .tint(highlight)
                Text(L10n.updateCheckingNow)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(Color.white.opacity(0.84))
                Spacer(minLength: 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .upToDate(let checkedAt):
            VStack(spacing: 10) {
                Spacer(minLength: 18)
                ZStack {
                    Circle()
                        .fill(Color(red: 0.34, green: 0.88, blue: 0.58).opacity(0.16))
                        .frame(width: 48, height: 48)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(Color(red: 0.40, green: 0.92, blue: 0.62))
                }
                Text(L10n.updateUpToDateTitle)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                Text(L10n.updateUpToDateSubtitle(version: UpdateConfig.currentVersionDisplay, timeText: Self.formatClockTime(checkedAt)))
                    .font(.system(size: 10.5))
                    .foregroundColor(Color.white.opacity(0.60))
                    .multilineTextAlignment(.center)
                Spacer(minLength: 18)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .idle:
            if let rel = updater.availableRelease {
                releaseDetailCard(release: rel, progressState: nil, errorMessage: nil)
            } else {
                VStack(spacing: 10) {
                    Spacer(minLength: 22)
                    Image(systemName: "mountain.2.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(highlight.opacity(0.85))
                    Text(L10n.updateReadyToCheckTitle)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Text(L10n.updateReadyToCheckHint)
                        .font(.system(size: 10.2))
                        .foregroundColor(Color.white.opacity(0.58))
                        .multilineTextAlignment(.center)
                    Spacer(minLength: 22)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

        case .available(let rel):
            releaseDetailCard(release: rel, progressState: nil, errorMessage: nil)

        case .downloading(let rel, let progress, let received, let expected):
            releaseDetailCard(
                release: rel,
                progressState: UpdateProgressInfo(progress: progress, received: received, expected: expected, label: L10n.updateDownloadingStatus),
                errorMessage: nil
            )

        case .verifying(let rel):
            releaseDetailCard(
                release: rel,
                progressState: UpdateProgressInfo(progress: 1.0, received: 0, expected: 0, label: L10n.updateVerifyingStatus),
                errorMessage: nil
            )

        case .installing(let rel):
            releaseDetailCard(
                release: rel,
                progressState: UpdateProgressInfo(progress: 1.0, received: 0, expected: 0, label: L10n.updateInstallingStatus),
                errorMessage: nil
            )

        case .readyToRelaunch(let rel):
            releaseDetailCard(
                release: rel,
                progressState: UpdateProgressInfo(progress: 1.0, received: 0, expected: 0, label: L10n.updateReadyRelaunchStatus),
                errorMessage: nil
            )

        case .failed(let message, let rel):
            if let rel = rel {
                releaseDetailCard(release: rel, progressState: nil, errorMessage: message)
            } else {
                VStack(spacing: 10) {
                    Spacer(minLength: 18)
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(Color(red: 1.0, green: 0.62, blue: 0.42))
                    Text(L10n.updateErrorHeader)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(message)
                        .font(.system(size: 10.2))
                        .foregroundColor(Color.white.opacity(0.68))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                    Spacer(minLength: 18)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    private func releaseDetailCard(
        release: UpdateReleaseInfo,
        progressState: UpdateProgressInfo?,
        errorMessage: String?
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            // Version comparison hero strip
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(release.localizedTitle)
                            .font(.system(size: 12.2, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        if release.mandatory {
                            Text(L10n.updateMandatoryBadge)
                                .font(.system(size: 8.2, weight: .bold, design: .rounded))
                                .foregroundColor(Color(red: 0.14, green: 0.08, blue: 0.02))
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(highlight))
                        }
                    }
                    HStack(spacing: 6) {
                        Text("v\(UpdateConfig.currentVersion)  →  v\(release.version)")
                            .font(.system(size: 10.2, weight: .semibold, design: .monospaced))
                            .foregroundColor(highlight)
                        if let dt = release.formattedPublishedDate {
                            Text("· \(dt)")
                                .font(.system(size: 9.6, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.48))
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.11))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(highlight.opacity(0.32), lineWidth: 0.8)
                    )
            )

            // Scrollable localized release notes
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.updateNotesSectionLabel)
                    .font(.system(size: 9.2, weight: .semibold, design: .rounded))
                    .foregroundColor(Color.white.opacity(0.52))
                ScrollView {
                    Text(release.localizedNotes)
                        .font(.system(size: 11.0, weight: .regular))
                        .lineSpacing(3.5)
                        .foregroundColor(Color.white.opacity(0.88))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .frame(maxHeight: progressState != nil ? 104 : 138)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.black.opacity(0.28))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.75)
                        )
                )
            }

            if let ps = progressState {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(ps.label)
                            .font(.system(size: 10.2, weight: .semibold))
                            .foregroundColor(highlight)
                        Spacer()
                        if ps.expected > 0 {
                            Text("\(Self.formatMB(ps.received)) / \(Self.formatMB(ps.expected))")
                                .font(.system(size: 9.6, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.64))
                        } else if ps.received > 0 {
                            Text(Self.formatMB(ps.received))
                                .font(.system(size: 9.6, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.64))
                        }
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.12))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [accent, highlight],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, geo.size.width * CGFloat(min(max(ps.progress, 0.04), 1.0))))
                                .animation(.easeOut(duration: 0.14), value: ps.progress)
                        }
                    }
                    .frame(height: 5.5)
                }
                .padding(.top, 2)
            }

            if let err = errorMessage, !err.isEmpty {
                Text(err)
                    .font(.system(size: 9.8, weight: .medium))
                    .foregroundColor(Color(red: 1.0, green: 0.58, blue: 0.48))
                    .lineLimit(2)
            }
        }
    }

    // MARK: Footer Buttons

    @ViewBuilder
    private var footerActions: some View {
        switch updater.state {
        case .checking:
            HStack {
                Spacer()
                secondaryChip(L10n.updateCloseButton, fillWidth: false) { onClose() }
            }

        case .downloading:
            HStack(spacing: 8) {
                secondaryChip(L10n.updateCancelDownloadButton, fillWidth: false) { updater.cancelDownload() }
                Spacer()
                secondaryChip(L10n.updateHideWindowButton, fillWidth: false) { onClose() }
            }

        case .verifying, .installing:
            HStack {
                Text(L10n.updateDoNotCloseHint)
                    .font(.system(size: 9.6))
                    .foregroundColor(Color.white.opacity(0.56))
                Spacer()
            }

        case .readyToRelaunch:
            HStack(spacing: 8) {
                Button(action: { updater.startDownloadAndInstall() }) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .bold))
                        Text(L10n.updateRelaunchNowButton)
                            .font(.system(size: 11.8, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(Color(red: 0.12, green: 0.08, blue: 0.02))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8.5)
                }
                .buttonStyle(SheetLiquidGlassButtonStyle(isHovered: primaryHovered, accent: accent, highlight: highlight))
                .onHover { primaryHovered = $0 }
            }

        case .available(let rel):
            VStack(spacing: 8) {
                Button(action: { updater.startDownloadAndInstall() }) {
                    HStack(spacing: 6) {
                        Image(systemName: rel.preferredDownloadURL != nil ? "arrow.down.circle.fill" : "safari.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(rel.preferredDownloadURL != nil ? L10n.updateInstallNowButton : L10n.updateOpenDownloadPageButton)
                            .font(.system(size: 12.0, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(Color(red: 0.12, green: 0.08, blue: 0.02))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8.5)
                }
                .buttonStyle(SheetLiquidGlassButtonStyle(isHovered: primaryHovered, accent: accent, highlight: highlight))
                .onHover { primaryHovered = $0 }

                HStack(spacing: 6) {
                    secondaryChip(L10n.updateViewReleaseNotesButton) { updater.openReleasePage() }
                    if !rel.mandatory {
                        secondaryChip(L10n.updateRemindLaterButton) {
                            updater.dismissWidgetPrompt()
                            onClose()
                        }
                        secondaryChip(L10n.updateSkipVersionButton) {
                            updater.skipCurrentVersion()
                            onClose()
                        }
                    }
                }
            }

        case .failed(_, let rel):
            VStack(spacing: 8) {
                if rel != nil {
                    Button(action: { updater.startDownloadAndInstall() }) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .bold))
                            Text(L10n.updateRetryButton)
                                .font(.system(size: 11.8, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(Color(red: 0.12, green: 0.08, blue: 0.02))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8.5)
                    }
                    .buttonStyle(SheetLiquidGlassButtonStyle(isHovered: primaryHovered, accent: accent, highlight: highlight))
                    .onHover { primaryHovered = $0 }
                } else {
                    Button(action: {
                        Task { await updater.checkForUpdates(userInitiated: true) }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .bold))
                            Text(L10n.updateRetryCheckButton)
                                .font(.system(size: 11.8, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(Color(red: 0.12, green: 0.08, blue: 0.02))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8.5)
                    }
                    .buttonStyle(SheetLiquidGlassButtonStyle(isHovered: primaryHovered, accent: accent, highlight: highlight))
                    .onHover { primaryHovered = $0 }
                }

                HStack(spacing: 6) {
                    secondaryChip(L10n.updateOpenReleasesButton) { updater.openReleasePage() }
                    secondaryChip(L10n.updateCloseButton) { onClose() }
                }
            }

        case .upToDate, .idle:
            HStack(spacing: 8) {
                secondaryChip(L10n.updateOpenReleasesButton, fillWidth: false) { updater.openReleasePage() }
                Spacer()
                Button(action: {
                    Task { await updater.checkForUpdates(userInitiated: true) }
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(L10n.updateCheckAgainButton)
                            .font(.system(size: 11.2, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(Color(red: 0.12, green: 0.08, blue: 0.02))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7.5)
                }
                .buttonStyle(SheetLiquidGlassButtonStyle(isHovered: primaryHovered, accent: accent, highlight: highlight))
                .onHover { primaryHovered = $0 }
            }
        }
    }

    @ViewBuilder
    private func secondaryChip(_ title: String, fillWidth: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.2, weight: .medium, design: .rounded))
                .foregroundColor(Color.white.opacity(0.84))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .frame(maxWidth: fillWidth ? .infinity : nil)
                .background(
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7)
                        )
                )
        }
        .buttonStyle(.plain)
    }

    private static func formatMB(_ bytes: Int64) -> String {
        let mb = Double(bytes) / 1_048_576.0
        return String(format: "%.1f MB", mb)
    }

    private static func formatClockTime(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df.string(from: date)
    }
}
