import AppKit
import QuartzCore
import SwiftUI
import Combine

// MARK: - True Desktop-Widget Non-Activating Panel (Never Steals Focus, Never Hides on ⌥⌘H / Show Desktop!)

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

    // Native-first background drag fallback: preserves AppKit's native
    // isMovableByWindowBackground on macOS 14-26 and seamlessly takes over
    // on macOS 27+ where AppKit no longer starts background drags on NSHostingView.
    private enum DragMode {
        case idle
        case tracking(startScreen: NSPoint, grabOffset: NSPoint, initialOrigin: NSPoint)
        case manual(grabOffset: NSPoint)
        case native
    }

    private var dragMode: DragMode = .idle

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            let screenPt = NSEvent.mouseLocation
            let origin = frame.origin
            dragMode = .tracking(
                startScreen: screenPt,
                grabOffset: NSPoint(x: screenPt.x - origin.x, y: screenPt.y - origin.y),
                initialOrigin: origin
            )
            super.sendEvent(event)

        case .leftMouseDragged:
            if handleManualDrag() { return }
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

    private func handleManualDrag() -> Bool {
        guard NSEvent.pressedMouseButtons & 0x1 != 0 else {
            dragMode = .idle
            return false
        }
        let screenPt = NSEvent.mouseLocation
        let curOrigin = frame.origin

        switch dragMode {
        case .idle, .native:
            return false
        case let .tracking(startScreen, grabOffset, initialOrigin):
            if abs(curOrigin.x - initialOrigin.x) > 2 || abs(curOrigin.y - initialOrigin.y) > 2 {
                dragMode = .native
                return false
            }
            let dx = screenPt.x - startScreen.x
            let dy = screenPt.y - startScreen.y
            guard dx * dx + dy * dy >= 16 else { return false }
            dragMode = .manual(grabOffset: grabOffset)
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
    private let hostingView: NSHostingView<CompactMountainWindowView>

    init(hub: TelemetryHub, widgetId: String) {
        self.hub = hub
        self.widgetId = widgetId
        self.hostingView = NSHostingView(rootView: CompactMountainWindowView(hub: hub, widgetId: widgetId))
        self.hostingView.wantsLayer = true
        self.hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        let cfg = hub.widgetConfig(for: widgetId)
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
        window.isMovableByWindowBackground = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.canHide = false
        window.hidesOnDeactivate = false
        window.isExcludedFromWindowsMenu = true
        window.contentView = hostingView
        applyLayer(cfg.windowLayer)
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
        let alreadyShowingSame = (currentWidgetId == widgetId && panel.isVisible)
        currentWidgetId = widgetId

        if !alreadyShowingSame {
            panel.allowsKeyForTextInput = false
            let hosting = NSHostingView(rootView: FloatingDetailHUDContainerView(hub: hub, widgetId: widgetId))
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
        } else if !alreadyShowingSame {
            panel.setFrame(targetFrame, display: true, animate: false)
            panel.orderFrontRegardless()
            panel.refreshActiveGlassAppearance()
        } else {
            // Same widget HUD is already visible (e.g. scrubbing a glass optics slider):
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
                if self?.currentWidgetId == nil {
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
    private var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()
    private var isMenuOpen = false
    private var cancellables = Set<AnyCancellable>()

    init(hub: TelemetryHub) {
        self.hub = hub
        self.detailPanel = DetailHUDPanelController(hub: hub)
        self.feedbackPanel = FeedbackPanelController(hub: hub)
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
                item.menu = statusMenu
                statusItem = item
            }
            refreshMenuBar()
        } else if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
            statusItem = nil
        }
    }

    private func refreshMenuBar() {
        updateStatusBarTitle()
        if !isMenuOpen {
            populateMenu(statusMenu)
        }
    }

    private func updateStatusBarTitle() {
        guard let button = statusItem?.button, let firstWidget = hub.config.widgets.first else { return }
        let pctOpt = hub.displayedHeroPercent(for: firstWidget.id)
        let pctStr = hub.formattedHeroPercent(for: firstWidget.id)
        let symbol = (pctOpt == nil || hub.heroFraction(for: firstWidget.id) < 0.05) ? "☾" : "⛰"
        button.title = "\(symbol) \(pctStr)"
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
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

        for (idx, w) in hub.config.widgets.enumerated() {
            let pctText = hub.formattedHeroPercent(for: w.id)
            let item = NSMenuItem(
                title: L10n.menuPeakRow(index: idx + 1, peakName: w.style.peak.localizedName, windowTag: w.primaryWindow.shortTag, percentText: pctText),
                action: #selector(menuFocusWidget(_:)),
                keyEquivalent: idx < 9 ? "\(idx + 1)" : ""
            )
            item.target = self
            item.representedObject = w.id
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let feedback = NSMenuItem(title: L10n.menuFeedback, action: #selector(menuOpenFeedback), keyEquivalent: "")
        feedback.target = self
        menu.addItem(feedback)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: L10n.menuQuit, action: #selector(menuQuit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    func teardown() {
        if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
            statusItem = nil
        }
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
        hub.selectPlatform(platform)
        refreshMenuBar()
    }
    @objc private func menuSelectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let pref = AppLanguagePreference(rawValue: raw) else { return }
        hub.setLanguage(pref)
    }
    @objc private func menuConnectAgents() { hub.connectInstalledAgents() }
    @objc private func menuOpenFeedback() { feedbackPanel.show() }
    @objc private func menuQuit() {
        hub.flushLogs()
        NSApp.terminate(nil)
    }
}
