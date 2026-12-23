import AppKit
import QuartzCore
import SwiftUI
import Combine

// MARK: - True Desktop-Widget Non-Activating Panel (Never Steals Focus, Never Hides on ⌥⌘H / Show Desktop!)

/// Hosting view subclass ensuring the very first click on any non-activating desktop widget or HUD
/// is delivered immediately to SwiftUI (even when another app is active or right after adding a peak)
/// without AppKit's background window-drag stealing short clicks.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
}

final class FSDDialWindow: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    // Keep native macOS 26/27 NSGlassEffectView in its live active refractive Liquid Glass
    // appearance (matching NSPopupMenuWindow / _NSGlassEffectWindow) without taking key focus.
    // Never overrides isKeyWindow or alters focus routing; safe no-op if AppKit stops consulting these.
    @objc(_hasActiveAppearanceIgnoringKeyFocus)
    private nonisolated func activeAppearanceIgnoringKeyFocus() -> Bool { true }

    @objc(_hasActiveAppearance)
    private nonisolated func activeAppearance() -> Bool { true }

    @objc(hasKeyAppearance)
    private nonisolated func keyAppearance() -> Bool { true }

    @objc(_hasKeyAppearance)
    private nonisolated func internalKeyAppearance() -> Bool { true }

    /// Prompt AppKit glass views to adopt the active look immediately without waiting for focus changes.
    func refreshActiveGlassAppearance() {
        let sel = NSSelectorFromString("_sendForcedWindowChangedKeyState")
        if responds(to: sel) {
            _ = perform(sel)
        }
    }

    // Deterministic click-vs-drag handling across macOS 14-27+:
    // Short clicks (<5pt movement) always reach SwiftUI cleanly on the first click;
    // drags (>=5pt) cleanly disarm SwiftUI via an off-bounds mouseUp and move the window at 60fps.
    private enum DragMode {
        case idle
        case tracking(startScreen: NSPoint, grabOffset: NSPoint)
        case manual(grabOffset: NSPoint)
    }

    private var dragMode: DragMode = .idle

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            let screenPt = NSEvent.mouseLocation
            let origin = frame.origin
            dragMode = .tracking(
                startScreen: screenPt,
                grabOffset: NSPoint(x: screenPt.x - origin.x, y: screenPt.y - origin.y)
            )
            super.sendEvent(event)

        case .leftMouseDragged:
            if handleManualDrag(triggeringEvent: event) { return }
            super.sendEvent(event)

        case .leftMouseUp:
            let wasManual: Bool
            if case .manual = dragMode { wasManual = true } else { wasManual = false }
            dragMode = .idle
            if wasManual { return }
            super.sendEvent(event)

        default:
            super.sendEvent(event)
        }
    }

    override func resignKey() {
        dragMode = .idle
        super.resignKey()
    }

    private func handleManualDrag(triggeringEvent: NSEvent) -> Bool {
        guard NSEvent.pressedMouseButtons & 0x1 != 0 else {
            dragMode = .idle
            return false
        }
        let screenPt = NSEvent.mouseLocation

        switch dragMode {
        case .idle:
            return false
        case let .tracking(startScreen, grabOffset):
            let dx = screenPt.x - startScreen.x
            let dy = screenPt.y - startScreen.y
            guard dx * dx + dy * dy >= 25 else { return false }
            dragMode = .manual(grabOffset: grabOffset)
            // Disarm any SwiftUI tap/button gesture cleanly with an off-bounds mouseUp so future clicks never stick.
            if let cancelUp = NSEvent.mouseEvent(
                with: .leftMouseUp,
                location: NSPoint(x: -9999, y: -9999),
                modifierFlags: triggeringEvent.modifierFlags,
                timestamp: triggeringEvent.timestamp,
                windowNumber: windowNumber,
                context: nil,
                eventNumber: triggeringEvent.eventNumber,
                clickCount: 1,
                pressure: 0
            ) {
                super.sendEvent(cancelUp)
            }
            setFrameOrigin(NSPoint(x: screenPt.x - grabOffset.x, y: screenPt.y - grabOffset.y))
            return true
        case let .manual(grabOffset):
            setFrameOrigin(NSPoint(x: screenPt.x - grabOffset.x, y: screenPt.y - grabOffset.y))
            return true
        }
    }
}

final class FloatingHUDPanel: NSPanel {
    /// Keep non-key (matching FSDDialWindow) during normal HUD interactions while advertising active
    /// Liquid Glass appearance from frame 0, so macOS 26/27 NSGlassEffectView(.clear) stays in true
    /// crystal-clear active optical mode with zero bright-jump on click.
    /// Temporarily becomes key only while a text input field (custom command drawer) is expanded.
    var allowsKeyForTextInput: Bool = false
    override var canBecomeKey: Bool { allowsKeyForTextInput }
    override var canBecomeMain: Bool { false }

    @objc(_hasActiveAppearanceIgnoringKeyFocus)
    private nonisolated func activeAppearanceIgnoringKeyFocus() -> Bool { true }

    @objc(_hasActiveAppearance)
    private nonisolated func activeAppearance() -> Bool { true }

    @objc(hasKeyAppearance)
    private nonisolated func keyAppearance() -> Bool { true }

    @objc(_hasKeyAppearance)
    private nonisolated func internalKeyAppearance() -> Bool { true }

    func refreshActiveGlassAppearance() {
        let sel = NSSelectorFromString("_sendForcedWindowChangedKeyState")
        if responds(to: sel) {
            _ = perform(sel)
        }
    }
}

// MARK: - Fixed-Size Compact Mountain Window (NEVER Resizes -> ZERO Jump & ZERO Jitter!)

@MainActor
final class SingleMountainWindow: NSObject, NSWindowDelegate {
    static let fixedCanvasSize = NSSize(width: 340, height: 372)

    let widgetId: String
    let window: FSDDialWindow
    var onDidMove: ((String, NSRect) -> Void)?

    private unowned let hub: TelemetryHub
    private let hostingView: FirstMouseHostingView<CompactMountainWindowView>

    init(hub: TelemetryHub, widgetId: String) {
        self.hub = hub
        self.widgetId = widgetId
        self.hostingView = FirstMouseHostingView(rootView: CompactMountainWindowView(hub: hub, widgetId: widgetId))
        self.hostingView.wantsLayer = true
        self.hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        let cfg = hub.widgetConfig(for: widgetId)
        let hadSavedOrigin = (cfg.originX != nil && cfg.originY != nil)
        let origin = Self.initialOrigin(widget: cfg, size: Self.fixedCanvasSize)

        self.window = FSDDialWindow(
            contentRect: NSRect(origin: origin, size: Self.fixedCanvasSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init()

        window.delegate = self
        window.isOpaque = false
        window.backgroundColor = .clear
        window.colorSpace = .sRGB
        window.hasShadow = false
        window.isMovableByWindowBackground = false
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.canHide = false
        window.hidesOnDeactivate = false
        window.isExcludedFromWindowsMenu = true
        window.contentView = hostingView
        applyLayer(cfg.windowLayer)

        if !hadSavedOrigin {
            let wid = widgetId
            Task { @MainActor [weak hub] in
                hub?.saveWindowOrigin(x: Double(origin.x), y: Double(origin.y), for: wid)
            }
        }
    }

    func show() {
        window.orderFrontRegardless()
        window.refreshActiveGlassAppearance()
    }

    func applyLayer(_ layer: DesktopWindowLayer) {
        switch layer {
        case .desktopPinned:
            let desktopLevel = Int(CGWindowLevelForKey(.desktopIconWindow)) + 1
            window.level = NSWindow.Level(rawValue: desktopLevel)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        case .floatingTop:
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
        window.refreshActiveGlassAppearance()
    }

    func windowDidMove(_ notification: Notification) {
        let f = window.frame
        hub.saveWindowOrigin(x: Double(f.origin.x), y: Double(f.origin.y), for: widgetId)
        onDidMove?(widgetId, f)
    }

    private static func initialOrigin(widget: WidgetInstanceConfig, size: NSSize) -> NSPoint {
        if let x = widget.originX, let y = widget.originY {
            return NSPoint(x: x, y: y)
        }
        guard let screen = NSScreen.main else { return NSPoint(x: 900, y: 500) }
        let vf = screen.visibleFrame
        return NSPoint(x: vf.maxX - size.width - 36, y: vf.maxY - size.height - 40)
    }
}

// MARK: - Dedicated Independent Floating Detail Panel (Silky Smooth Fade, Zero Stutter on Mountain!)

@MainActor
final class DetailHUDPanelController {
    private let panel: FloatingHUDPanel
    private unowned let hub: TelemetryHub
    private var currentWidgetId: String?
    private var visibilityToken: Int = 0
    private let panelSize = NSSize(width: 436, height: 868)

    init(hub: TelemetryHub) {
        self.hub = hub
        self.panel = FloatingHUDPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.colorSpace = .sRGB
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = false
        panel.canHide = false
        panel.hidesOnDeactivate = false
        panel.isExcludedFromWindowsMenu = true
        panel.becomesKeyOnlyIfNeeded = true
    }

    func setTextInputEnabled(_ enabled: Bool) {
        panel.allowsKeyForTextInput = enabled
        if !enabled && panel.isKeyWindow {
            panel.resignKey()
        }
    }

    func show(for widgetId: String, anchoredTo mountainFrame: NSRect, screen: NSScreen?) {
        visibilityToken += 1
        let alreadyShowingSame = (currentWidgetId == widgetId && panel.isVisible)
        let needsReveal = !panel.isVisible || panel.alphaValue < 0.98
        currentWidgetId = widgetId

        if !alreadyShowingSame {
            panel.allowsKeyForTextInput = false
            let hosting = FirstMouseHostingView(rootView: FloatingDetailHUDContainerView(hub: hub, widgetId: widgetId))
            hosting.wantsLayer = true
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            panel.contentView = hosting
        }

        // Fixed transparent generous panel frame so opening/closing drawers inside never triggers NSWindow resize or shadow clipping!
        let targetSize = NSSize(width: 436, height: 868)
        let targetFrame = computeAnchoredFrame(anchor: mountainFrame, panelSize: targetSize, screen: screen)

        if !panel.isVisible {
            // Commit active Liquid Glass layout while alpha == 0 so the very first visible frame
            // already renders full active .clear optics with zero flat-to-bright jump!
            panel.setFrame(targetFrame, display: true)
            panel.alphaValue = 0.0
            panel.orderFrontRegardless()
            panel.refreshActiveGlassAppearance()
            panel.contentView?.layoutSubtreeIfNeeded()
            CATransaction.flush()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1.0
            }
        } else if !alreadyShowingSame || needsReveal {
            // Switching widgets or interrupting an in-flight hide() fade-out: always restore alphaValue = 1.0!
            panel.setFrame(targetFrame, display: true, animate: false)
            panel.orderFrontRegardless()
            if !alreadyShowingSame {
                panel.refreshActiveGlassAppearance()
            }
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1.0
            }
        } else {
            // Same widget HUD is already fully visible (e.g. scrubbing a glass optics slider):
            // never fire _sendForcedWindowChangedKeyState or orderFrontRegardless, which resets
            // NSGlassEffectView filters mid-drag and produces strobe flickering.
            let f = panel.frame
            if abs(f.origin.x - targetFrame.origin.x) > 0.5
                || abs(f.origin.y - targetFrame.origin.y) > 0.5
                || abs(f.size.width - targetFrame.size.width) > 0.5
                || abs(f.size.height - targetFrame.size.height) > 0.5 {
                panel.setFrame(targetFrame, display: false, animate: false)
            }
        }
    }

    func repositionIfShowing(widgetId: String, anchoredTo mountainFrame: NSRect, screen: NSScreen?) {
        guard currentWidgetId == widgetId, panel.isVisible else { return }
        let targetFrame = computeAnchoredFrame(anchor: mountainFrame, panelSize: panel.frame.size, screen: screen)
        panel.setFrame(targetFrame, display: true, animate: false)
    }

    func hide() {
        visibilityToken += 1
        let token = visibilityToken
        currentWidgetId = nil
        panel.allowsKeyForTextInput = false
        if panel.isKeyWindow {
            panel.resignKey()
        }
        guard panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                if self?.visibilityToken == token && self?.currentWidgetId == nil {
                    self?.panel.orderOut(nil)
                }
            }
        })
    }

    private func computeAnchoredFrame(anchor: NSRect, panelSize: NSSize, screen: NSScreen?) -> NSRect {
        let vf = (screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        // Compensate for the 46pt + 40pt transparent shadow halos around both windows so visible card gap stays ~14pt
        let gap: CGFloat = -64

        // Prefer opening to the LEFT if mountain is in the right half of screen, otherwise to the RIGHT
        var x: CGFloat
        if anchor.maxX + gap + panelSize.width <= vf.maxX - 8 {
            x = anchor.maxX + gap
        } else {
            x = anchor.minX - gap - panelSize.width
        }
        x = min(max(vf.minX + 8, x), vf.maxX - panelSize.width - 8)

        var y = anchor.midY - panelSize.height / 2
        y = min(max(vf.minY + 10, y), vf.maxY - panelSize.height - 10)
        return NSRect(origin: NSPoint(x: x, y: y), size: panelSize)
    }
}

// MARK: - Multi-Mountain Desktop Window Manager + Menu Bar Companion

@MainActor
final class MultiWidgetWindowManager: NSObject, NSMenuDelegate {
    private let hub: TelemetryHub
    private var windows: [String: SingleMountainWindow] = [:]
    private let detailPanel: DetailHUDPanelController
    private let feedbackPanel: FeedbackPanelController
    private let updatePanel: UpdatePanelController
    private var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()
    private var isMenuOpen = false
    private var lastStatusBarTitle: String = ""
    private var cancellables = Set<AnyCancellable>()

    init(hub: TelemetryHub) {
        self.hub = hub
        self.detailPanel = DetailHUDPanelController(hub: hub)
        self.feedbackPanel = FeedbackPanelController(hub: hub)
        self.updatePanel = UpdatePanelController(hub: hub)
        super.init()

        statusMenu.delegate = self

        hub.onWidgetsLayoutChanged = { [weak self] in
            self?.syncWindows()
            self?.syncDetailPanel()
            self?.refreshMenuBar()
        }
        hub.onWidgetUpdated = { [weak self] _ in
            // Compact mountain window NEVER resizes! Only update detail panel & menu bar.
            self?.syncDetailPanel()
            self?.refreshMenuBar()
        }
        hub.onWidgetLayerChanged = { [weak self] wid, layer in
            self?.windows[wid]?.applyLayer(layer)
            self?.refreshMenuBar()
        }
        hub.onMenuBarVisibilityChanged = { [weak self] visible in
            self?.syncMenuBarVisibility(visible: visible)
        }
        hub.onLanguageChanged = { [weak self] in
            self?.refreshMenuBar()
        }
        hub.onHUDTextInputActiveChanged = { [weak self] active in
            self?.detailPanel.setTextInputEnabled(active)
        }
        hub.onOpenUpdateSheet = { [weak self] in
            self?.updatePanel.show()
        }
        hub.onBeforeUpdateRelaunch = { [weak self] in
            self?.snapshotAllWindowOrigins()
        }

        syncWindows()
        syncMenuBarVisibility(visible: hub.config.showMenuBarIcon)

        hub.$telemetryByGroup
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshMenuBar() }
            .store(in: &cancellables)

        hub.$config
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshMenuBar() }
            .store(in: &cancellables)

        hub.$snapshot
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshMenuBar() }
            .store(in: &cancellables)
    }

    func snapshotAllWindowOrigins() {
        for (wid, winCtrl) in windows {
            let origin = winCtrl.window.frame.origin
            hub.saveWindowOrigin(x: Double(origin.x), y: Double(origin.y), for: wid)
        }
    }

    func syncWindows() {
        let activeIds = Set(hub.config.widgets.map { $0.id })

        for (id, winCtrl) in windows where !activeIds.contains(id) {
            winCtrl.window.orderOut(nil)
            windows.removeValue(forKey: id)
        }

        for w in hub.config.widgets {
            if windows[w.id] == nil {
                let ctrl = SingleMountainWindow(hub: hub, widgetId: w.id)
                ctrl.onDidMove = { [weak self] wid, rect in
                    self?.detailPanel.repositionIfShowing(widgetId: wid, anchoredTo: rect, screen: self?.windows[wid]?.window.screen)
                }
                windows[w.id] = ctrl
                ctrl.show()
            }
        }
    }

    func syncDetailPanel() {
        if let expId = hub.expandedWidgetId, let winCtrl = windows[expId] {
            detailPanel.show(for: expId, anchoredTo: winCtrl.window.frame, screen: winCtrl.window.screen)
        } else {
            detailPanel.hide()
        }
    }

    private func syncMenuBarVisibility(visible: Bool) {
        if visible {
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                item.button?.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
                item.menu = statusMenu
                statusItem = item
                lastStatusBarTitle = ""
            }
            refreshMenuBar()
        } else if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
            statusItem = nil
            lastStatusBarTitle = ""
        }
    }

    private func refreshMenuBar() {
        updateStatusBarTitle()
        // Menu items are populated lazily in `menuWillOpen(_:)`, avoiding repeated NSMenu rebuilds
        // during background telemetry ticks and live slider adjustments while the menu is closed.
    }

    private func updateStatusBarTitle() {
        guard let button = statusItem?.button, let firstWidget = hub.config.widgets.first else { return }
        let pctOpt = hub.displayedHeroPercent(for: firstWidget.id)
        let pctStr = hub.formattedHeroPercent(for: firstWidget.id)
        let symbol = (pctOpt == nil || hub.heroFraction(for: firstWidget.id) < 0.05) ? "☾" : "⛰"
        let title = "\(symbol) \(pctStr)"
        guard title != lastStatusBarTitle else { return }
        lastStatusBarTitle = title
        button.title = title
    }

    func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        updateStatusBarTitle()
        populateMenu(menu)
    }

    func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
    }

    private func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let titleItem = NSMenuItem(
            title: L10n.menuTitle(count: hub.config.widgets.count, platform: hub.effectivePlatform.displayTitle),
            action: nil,
            keyEquivalent: ""
        )
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        if let rel = hub.updater.availableRelease {
            let updateBanner = NSMenuItem(
                title: L10n.menuUpdateAvailable(rel.version),
                action: #selector(menuOpenUpdateSheet),
                keyEquivalent: ""
            )
            updateBanner.target = self
            menu.addItem(updateBanner)
        }

        menu.addItem(.separator())

        let addMountain = NSMenuItem(title: L10n.menuAddPeak, action: #selector(menuAddWidget), keyEquivalent: "n")
        addMountain.target = self
        menu.addItem(addMountain)

        let refresh = NSMenuItem(title: L10n.menuRefreshNow, action: #selector(menuRefresh), keyEquivalent: "r")
        refresh.target = self
        menu.addItem(refresh)

        let platformItem = NSMenuItem(title: L10n.menuPlatform(hub.effectivePlatform.displayTitle), action: nil, keyEquivalent: "")
        let platformSubmenu = NSMenu()
        for platform in AppEditionFlavor.allCases {
            let liveMark = (platform != .universal && hub.hasLiveData(for: platform)) ? " ●" : ""
            let pItem = NSMenuItem(
                title: "\(platform.displayTitle)\(liveMark)",
                action: #selector(menuSelectPlatform(_:)),
                keyEquivalent: ""
            )
            pItem.target = self
            pItem.representedObject = platform.rawValue
            pItem.state = (hub.effectivePlatform == platform) ? .on : .off
            platformSubmenu.addItem(pItem)
        }
        platformSubmenu.addItem(.separator())
        let autoConnect = NSMenuItem(title: L10n.menuAutoConnectAgents, action: #selector(menuConnectAgents), keyEquivalent: "")
        autoConnect.target = self
        platformSubmenu.addItem(autoConnect)
        platformItem.submenu = platformSubmenu
        menu.addItem(platformItem)

        let langItem = NSMenuItem(title: L10n.menuLanguage(L10n.preference.menuTitle), action: nil, keyEquivalent: "")
        let langSubmenu = NSMenu()
        for pref in AppLanguagePreference.allCases {
            let item = NSMenuItem(
                title: pref.menuTitle,
                action: #selector(menuSelectLanguage(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = pref.rawValue
            item.state = (L10n.preference == pref) ? .on : .off
            langSubmenu.addItem(item)
        }
        langItem.submenu = langSubmenu
        menu.addItem(langItem)

        menu.addItem(.separator())

        let multiPlatform = Set(hub.config.widgets.map { hub.platform(for: $0.id) }).count > 1
        for (idx, w) in hub.config.widgets.enumerated() {
            let pctText = hub.formattedHeroPercent(for: w.id)
            let windowLabel = multiPlatform
                ? "\(hub.platform(for: w.id).shortLabel) · \(w.primaryWindow.shortTag)"
                : w.primaryWindow.shortTag
            let item = NSMenuItem(
                title: L10n.menuPeakRow(index: idx + 1, peakName: w.style.peak.localizedName, windowTag: windowLabel, percentText: pctText),
                action: #selector(menuFocusWidget(_:)),
                keyEquivalent: idx < 9 ? "\(idx + 1)" : ""
            )
            item.target = self
            item.representedObject = w.id
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let checkUpdatesTitle = (hub.updater.state == .checking)
            ? L10n.menuCheckingUpdates
            : L10n.menuCheckUpdates(currentVersion: UpdateConfig.currentVersion)
        let checkUpdates = NSMenuItem(title: checkUpdatesTitle, action: #selector(menuCheckForUpdates), keyEquivalent: "u")
        checkUpdates.target = self
        menu.addItem(checkUpdates)

        let feedback = NSMenuItem(title: L10n.menuFeedback, action: #selector(menuOpenFeedback), keyEquivalent: "")
        feedback.target = self
        menu.addItem(feedback)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: L10n.menuQuit, action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    func teardown() {
        hub.updater.stopBackgroundChecks()
        if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
            statusItem = nil
        }
        updatePanel.close()
        feedbackPanel.close()
        detailPanel.hide()
    }

    @objc private func menuAddWidget() {
        _ = hub.addWidget(near: hub.config.widgets.last?.id)
    }

    @objc private func menuFocusWidget(_ sender: NSMenuItem) {
        guard let wid = sender.representedObject as? String else { return }
        hub.toggleExpanded(for: wid)
        windows[wid]?.window.orderFrontRegardless()
    }

    @objc private func menuRefresh() { hub.refreshNow() }
    @objc private func menuSelectPlatform(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let platform = AppEditionFlavor(rawValue: raw) else { return }
        let targetWidgetId = hub.expandedWidgetId ?? hub.config.widgets.first?.id
        hub.selectPlatform(platform, for: targetWidgetId)
        refreshMenuBar()
    }
    @objc private func menuSelectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pref = AppLanguagePreference(rawValue: raw) else { return }
        hub.setLanguage(pref)
    }
    @objc private func menuConnectAgents() { hub.connectInstalledAgents() }
    @objc private func menuOpenUpdateSheet() { updatePanel.show() }
    @objc private func menuCheckForUpdates() { hub.checkForUpdates(openSheet: true) }
    @objc private func menuOpenFeedback() { feedbackPanel.show() }
    @objc private func menuQuit() {
        hub.flushLogs()
        NSApp.terminate(nil)
    }
}
