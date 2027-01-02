import Foundation
import Combine

// MARK: - Shared Telemetry Hub + Multi-Widget Desktop Manager

@MainActor
final class TelemetryHub: ObservableObject {
    @Published var config: DialConfig
    @Published var snapshot: QuotaSnapshot
    @Published var telemetryByGroup: [String: TelemetryOutput] = [:]
    @Published var expandedWidgetId: String? = nil
    @Published var lastErrorText: String? = nil
    @Published var lastUpdatedText: String = "--"
    @Published var statusMessage: String? = nil
    @Published var isSyncing: Bool = false
    @Published var demoScrubLocked: Bool = false
    @Published var demoScrubPercent: Double = 100.0

    let updater: AppUpdateManager

    var onWidgetsLayoutChanged: (() -> Void)?
    var onWidgetUpdated: ((String) -> Void)?
    var onWidgetLayerChanged: ((String, DesktopWindowLayer) -> Void)?
    var onMenuBarVisibilityChanged: ((Bool) -> Void)?
    var onLanguageChanged: (() -> Void)?
    var onHUDTextInputActiveChanged: ((Bool) -> Void)?
    var onOpenUpdateSheet: (() -> Void)?
    var onBeforeUpdateRelaunch: (() -> Void)?

    func setHUDTextInputActive(_ active: Bool) {
        onHUDTextInputActiveChanged?(active)
    }

    func openUpdateSheet() {
        onOpenUpdateSheet?()
    }

    func checkForUpdates(openSheet: Bool = true) {
        if openSheet {
            onOpenUpdateSheet?()
        }
        Task { [weak self] in
            await self?.updater.checkForUpdates(userInitiated: true)
        }
    }

    /// Shows the centered Liquid Glass "更新" prompt on the primary desktop widget (avoiding duplicate badges across multi-peak setups).
    var updatePromptTargetWidgetId: String? {
        config.widgets.first?.id
    }

    private let logger: EventLogger
    private var controllersByGroup: [String: CyberneticQuotaController] = [:]
    private let simulator = DemoTelemetrySimulator()
    private let startTime = ProcessInfo.processInfo.systemUptime
    private var pollTimer: Timer?
    private var fileSource: DispatchSourceFileSystemObject?
    private var fileDescriptor: Int32 = -1
    private var lastLoadedSnapshotKey: String = ""
    private var pendingSaveTask: Task<Void, Never>?
    private var updaterCancellable: AnyCancellable?

    init(config: DialConfig? = nil) {
        DialPaths.ensureDirectories()
        if let attrs = try? FileManager.default.attributesOfItem(atPath: DialPaths.defaultEventsLogPath),
           let sz = attrs[.size] as? NSNumber, sz.int64Value > 5_000_000 {
            try? FileManager.default.removeItem(atPath: DialPaths.defaultEventsLogPath)
        }
        var loaded = config ?? Self.loadConfig()
        if loaded.widgets.isEmpty {
            loaded.widgets = [WidgetInstanceConfig()]
        }
        L10n.setPreference(loaded.language)
        self.config = loaded
        self.updater = AppUpdateManager(
            skippedVersion: loaded.skippedUpdateVersion,
            dismissedPushId: loaded.dismissedUpdatePushId,
            autoStart: true
        )
        self.logger = EventLogger(filePath: DialPaths.defaultEventsLogPath)
        self.snapshot = QuotaSnapshot.emptyInvalid(source: loaded.sourceMode.rawValue, reason: "initializing")

        if config == nil && !FileManager.default.fileExists(atPath: DialPaths.configFilePath) {
            if FileManager.default.fileExists(atPath: DialPaths.defaultSnapshotPath) {
                self.config.sourceMode = .liveFile
            }
        }
        wireUpdaterCallbacks()
        startTelemetryPipeline()
    }

    /// Preview-only initializer for deterministic offscreen PNG rendering
    init(previewSnapshot: QuotaSnapshot, widgets: [WidgetInstanceConfig], expandedWidgetId: String? = nil) {
        var cfg = DialConfig()
        cfg.sourceMode = previewSnapshot.isSynthetic ? .demoSimulation : .liveFile
        cfg.loggingEnabled = false
        cfg.widgets = widgets
        self.config = cfg
        self.updater = AppUpdateManager(autoStart: false)
        self.logger = EventLogger(filePath: "/dev/null")
        self.snapshot = previewSnapshot
        self.expandedWidgetId = expandedWidgetId
        self.lastUpdatedText = L10n.justNow

        for g in previewSnapshot.groups {
            let s = g.sprintFraction
            let w = g.weeklyFraction
            let bottleneck = min(s, w)
            let state: FSDDriveState = bottleneck >= 0.50 ? .engagedOptimal : (bottleneck >= 0.25 ? .cruisingModerate : (bottleneck >= 0.10 ? .takeoverWarning : .criticalDisengage))
            self.telemetryByGroup[g.id] = TelemetryOutput(
                displayedSprintFraction: s,
                displayedWeeklyFraction: w,
                rawSprintFraction: s,
                rawWeeklyFraction: w,
                burnRatePerHour: s > 0.01 ? 0.12 : 0.0,
                estimatedMinutesToEmpty: s > 0.01 ? 300 : 0,
                steeringCurvature: 0.1,
                driveState: state,
                isStale: false,
                isSynthetic: previewSnapshot.isSynthetic
            )
        }
    }

    private func wireUpdaterCallbacks() {
        updaterCancellable = updater.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
        updater.onPersistenceChanged = { [weak self] skipped, dismissed in
            guard let self else { return }
            self.config.skippedUpdateVersion = skipped
            self.config.dismissedUpdatePushId = dismissed
            self.saveConfig()
        }
        updater.onBeforeRelaunch = { [weak self] in
            self?.onBeforeUpdateRelaunch?()
        }
        updater.onRequestGracefulTerminate = { [weak self] in
            self?.flushLogs()
        }
    }

    // MARK: - Per-Widget Read Helpers

    func widgetConfig(for widgetId: String) -> WidgetInstanceConfig {
        config.widgets.first(where: { $0.id == widgetId }) ?? config.widgets.first ?? WidgetInstanceConfig()
    }

    func platform(for widgetId: String) -> AppEditionFlavor {
        widgetConfig(for: widgetId).platform ?? config.activePlatform
    }

    var effectivePlatform: AppEditionFlavor {
        let distinct = Set(config.widgets.map { $0.platform ?? config.activePlatform })
        if distinct.count == 1, let only = distinct.first { return only }
        return distinct.isEmpty ? config.activePlatform : .universal
    }

    func hasLiveData(for platform: AppEditionFlavor) -> Bool {
        guard snapshot.valid else { return false }
        return snapshot.groups.contains(where: { platform.matches($0) })
    }

    func visibleGroups(for widgetId: String? = nil) -> [ModelQuotaGroup] {
        let p = widgetId.map { platform(for: $0) } ?? effectivePlatform
        if p == .universal { return snapshot.groups }
        return snapshot.groups.filter { p.matches($0) }
    }

    func activeGroup(for widgetId: String) -> ModelQuotaGroup? {
        let w = widgetConfig(for: widgetId)
        let p = platform(for: widgetId)
        let pool = visibleGroups(for: widgetId)
        if p == .universal {
            return snapshot.groups.first(where: { $0.id == w.selectedGroupId }) ?? snapshot.groups.first
        }
        return pool.first(where: { $0.id == w.selectedGroupId }) ?? pool.first
    }

    func telemetry(for widgetId: String) -> TelemetryOutput {
        if let active = activeGroup(for: widgetId), let t = telemetryByGroup[active.id] {
            return t
        }
        if platform(for: widgetId) == .universal {
            let fallbackId = widgetConfig(for: widgetId).selectedGroupId
            if let t = telemetryByGroup[fallbackId] { return t }
            if let first = telemetryByGroup.values.first { return first }
        }
        return TelemetryOutput(
            displayedSprintFraction: 0,
            displayedWeeklyFraction: 0,
            rawSprintFraction: 0,
            rawWeeklyFraction: 0,
            burnRatePerHour: 0,
            estimatedMinutesToEmpty: nil,
            steeringCurvature: 0,
            driveState: .signalLost,
            isStale: true,
            isSynthetic: config.sourceMode == .demoSimulation
        )
    }

    /// Hero fraction shown as big percentage AND driving the mountain sunlight mask height!
    func heroFraction(for widgetId: String) -> Double {
        let w = widgetConfig(for: widgetId)
        if config.sourceMode == .demoSimulation, let ov = w.demoOverridePercent {
            return min(max(ov / 100.0, 0), 1)
        }
        let t = telemetry(for: widgetId)
        if t.driveState == .signalLost { return 0.0 }
        switch w.primaryWindow {
        case .fiveHour: return min(max(t.displayedSprintFraction, 0), 1)
        case .oneWeek:  return min(max(t.displayedWeeklyFraction, 0), 1)
        }
    }

    /// Single source of truth for percentage rounding across desktop widgets, HUD, and Menu Bar.
    static func formatDisplayPercent(_ fraction: Double) -> Int {
        let clamped = min(max(fraction, 0), 1)
        return (clamped < 0.9995 && clamped >= 0.995) ? 99 : Int(round(clamped * 100))
    }

    /// Returns nil when the widget is in `.signalLost`, otherwise the exact integer percentage rendered on the widget.
    func displayedHeroPercent(for widgetId: String) -> Int? {
        let t = telemetry(for: widgetId)
        if t.driveState == .signalLost { return nil }
        return Self.formatDisplayPercent(heroFraction(for: widgetId))
    }

    func formattedHeroPercent(for widgetId: String) -> String {
        guard let pct = displayedHeroPercent(for: widgetId) else { return "--" }
        return "\(pct)%"
    }

    func secondaryFraction(for widgetId: String) -> Double {
        let w = widgetConfig(for: widgetId)
        if config.sourceMode == .demoSimulation, let ov = w.demoOverridePercent {
            let f = min(max(ov / 100.0, 0), 1)
            return min(1.0, max(0.0, f * 0.78 + 0.14))
        }
        let t = telemetry(for: widgetId)
        if t.driveState == .signalLost { return 0.0 }
        switch w.primaryWindow {
        case .fiveHour: return min(max(t.displayedWeeklyFraction, 0), 1)
        case .oneWeek:  return min(max(t.displayedSprintFraction, 0), 1)
        }
    }

    func activeResetCountdown(for widgetId: String) -> String {
        let w = widgetConfig(for: widgetId)
        guard let g = activeGroup(for: widgetId) else { return "--" }
        switch w.primaryWindow {
        case .fiveHour:
            return g.sprintBucket?.formattedResetCountdown() ?? "--"
        case .oneWeek:
            return g.weeklyBucket?.formattedResetCountdown() ?? g.sprintBucket?.formattedResetCountdown() ?? "--"
        }
    }

    // MARK: - Multi-Widget Lifecycle (Add / Remove / Expand)

    @discardableResult
    func addWidget(near sourceWidgetId: String? = nil) -> WidgetInstanceConfig {
        let source = sourceWidgetId.map { widgetConfig(for: $0) } ?? config.widgets.last ?? WidgetInstanceConfig()

        // Pick next distinct peak & complementary metric (5H <-> 1W) so multi-mountain desktop looks awesome immediately!
        let usedPeaks = Set(config.widgets.map { $0.style.peak })
        let nextPeak = FamousMountainPeak.allCases.first(where: { !usedPeaks.contains($0) }) ?? source.style.peak.next
        let nextWindow = source.primaryWindow.toggled
        let nextStyle = WidgetStyleMix(
            peak: nextPeak,
            frameShape: source.style.frameShape,
            renderStyle: source.style.renderStyle,
            emptyStyle: source.style.emptyStyle,
            celestialStyle: source.style.celestialStyle,
            glassOpacity: source.style.glassOpacity,
            glassRefraction: source.style.glassRefraction,
            glassDarkness: source.style.glassDarkness,
            showLightBlade: source.style.showLightBlade,
            thangkaStyle: source.style.thangkaStyle,
            thangkaHaloPattern: source.style.thangkaHaloPattern
        )

        let baseX = source.originX ?? max(40, 1080 - Double(config.widgets.count - 1) * 280)
        let baseY = source.originY ?? 560
        let existingOrigins: [(Double, Double)] = config.widgets.compactMap { w in
            guard let x = w.originX, let y = w.originY else { return nil }
            return (x, y)
        }
        let candidateOffsets: [(Double, Double)] = [
            (-280, 0), (280, 0), (0, -280), (-280, -280), (280, -280), (0, 280), (-560, 0), (-280, 280)
        ]
        var chosenX = max(24, baseX - 280)
        var chosenY = baseY
        for (dx, dy) in candidateOffsets {
            let cx = baseX + dx
            let cy = baseY + dy
            guard cx >= 24 && cy >= 40 else { continue }
            let overlaps = existingOrigins.contains { abs($0.0 - cx) < 210 && abs($0.1 - cy) < 210 }
            if !overlaps {
                chosenX = cx
                chosenY = cy
                break
            }
        }

        let newWidget = WidgetInstanceConfig(
            id: UUID().uuidString,
            selectedGroupId: source.selectedGroupId,
            primaryWindow: nextWindow,
            windowLayer: source.windowLayer,
            style: nextStyle,
            originX: chosenX,
            originY: chosenY,
            platform: source.platform ?? config.activePlatform
        )

        // Dismiss the previous mountain's floating HUD so it never overlaps or intercepts clicks on the newly created peak.
        expandedWidgetId = nil
        config.widgets.append(newWidget)
        saveConfig()
        onWidgetsLayoutChanged?()
        return newWidget
    }

    func removeWidget(id widgetId: String) {
        guard config.widgets.count > 1 else { return }
        if expandedWidgetId == widgetId {
            expandedWidgetId = nil
        }
        config.widgets.removeAll(where: { $0.id == widgetId })
        saveConfig()
        onWidgetsLayoutChanged?()
    }

    func toggleExpanded(for widgetId: String) {
        if expandedWidgetId == widgetId {
            expandedWidgetId = nil
        } else {
            expandedWidgetId = widgetId
        }
        onWidgetUpdated?(widgetId)
    }

    func collapseExpanded(for widgetId: String) {
        if expandedWidgetId == widgetId {
            expandedWidgetId = nil
            onWidgetUpdated?(widgetId)
        }
    }

    // MARK: - Per-Widget Customization (Mix & Match + Peak + 5H/1W + Model Group)

    func updateWidget(_ widgetId: String, mutate: (inout WidgetInstanceConfig) -> Void) {
        guard let idx = config.widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        let oldLayer = config.widgets[idx].windowLayer
        mutate(&config.widgets[idx])
        saveConfig()
        if config.widgets[idx].windowLayer != oldLayer {
            onWidgetLayerChanged?(widgetId, config.widgets[idx].windowLayer)
        }
        onWidgetUpdated?(widgetId)
    }

    /// Live high-frequency widget style update (e.g. scrubbing Liquid Glass sliders): mutates SwiftUI state
    /// immediately at 60–120fps while debouncing disk persistence and avoiding redundant panel/menu rebuilds.
    func updateWidgetLive(_ widgetId: String, mutate: (inout WidgetInstanceConfig) -> Void) {
        guard let idx = config.widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        mutate(&config.widgets[idx])
        scheduleDebouncedConfigSave()
    }

    func flushPendingConfigSave() {
        guard pendingSaveTask != nil else { return }
        pendingSaveTask?.cancel()
        pendingSaveTask = nil
        saveConfig()
    }

    private func scheduleDebouncedConfigSave() {
        pendingSaveTask?.cancel()
        pendingSaveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled, let self else { return }
            self.pendingSaveTask = nil
            self.saveConfig()
        }
    }

    func applyPreset(_ preset: DialVisualTheme, to widgetId: String) {
        updateWidget(widgetId) { w in
            w.style = .preset(
                preset,
                peak: w.style.peak,
                glassOpacity: w.style.glassOpacity,
                glassRefraction: w.style.glassRefraction,
                glassDarkness: w.style.glassDarkness,
                showLightBlade: w.style.showLightBlade,
                thangkaStyle: w.style.thangkaStyle,
                thangkaHaloPattern: w.style.thangkaHaloPattern
            )
        }
    }

    func cyclePeak(for widgetId: String) {
        updateWidget(widgetId) { w in
            w.style.peak = w.style.peak.next
        }
    }

    func togglePrimaryWindow(for widgetId: String) {
        updateWidget(widgetId) { w in
            w.primaryWindow = w.primaryWindow.toggled
        }
    }

    func toggleWindowLayer(for widgetId: String) {
        updateWidget(widgetId) { w in
            w.windowLayer = (w.windowLayer == .desktopPinned) ? .floatingTop : .desktopPinned
        }
    }

    func saveWindowOrigin(x: Double, y: Double, for widgetId: String) {
        guard let idx = config.widgets.firstIndex(where: { $0.id == widgetId }) else { return }
        config.widgets[idx].originX = x
        config.widgets[idx].originY = y
        saveConfig()
    }

    // MARK: - Global Telemetry Source & Demo Daylight Scrub

    func setSourceMode(_ mode: TelemetrySourceMode) {
        config.sourceMode = mode
        config.configId = "\(config.filterMode.rawValue)-\(mode.rawValue)"
        resetControllers()
        saveConfig()
        startTelemetryPipeline()
    }

    func setFilterMode(_ mode: ControlFilterMode) {
        config.filterMode = mode
        config.configId = "\(mode.rawValue)-\(config.sourceMode.rawValue)"
        resetControllers()
        saveConfig()
        refreshNow()
    }

    func toggleMenuBarIcon() {
        config.showMenuBarIcon.toggle()
        saveConfig()
        onMenuBarVisibilityChanged?(config.showMenuBarIcon)
    }

    func setLanguage(_ preference: AppLanguagePreference) {
        L10n.setPreference(preference, clearCLIOverride: true)
        config.language = preference
        statusMessage = nil
        saveConfig()
        onLanguageChanged?()
    }

    func updateCustomCommand(_ cmd: String) {
        config.customCommand = cmd
        saveConfig()
        if config.sourceMode == .customCommand { refreshNow() }
    }

    func setDemoOverride(percent: Double, for widgetId: String) {
        let clamped = min(max(percent, 0), 100)
        if config.sourceMode != .demoSimulation {
            setSourceMode(.demoSimulation)
        }
        updateWidget(widgetId) { $0.demoOverridePercent = clamped }
    }

    func clearDemoOverride(for widgetId: String) {
        updateWidget(widgetId) { $0.demoOverridePercent = nil }
    }

    func applyDemoScrub(percent: Double) {
        if let first = config.widgets.first {
            setDemoOverride(percent: percent, for: first.id)
        }
    }

    func resumeDemoAutoPlay() {
        for idx in config.widgets.indices {
            config.widgets[idx].demoOverridePercent = nil
        }
        saveConfig()
        if config.sourceMode == .demoSimulation { refreshNow() }
    }

    func refreshNow(for widgetId: String? = nil) {
        switch config.sourceMode {
        case .demoSimulation:
            if demoScrubLocked {
                applyDemoScrub(percent: demoScrubPercent)
            } else {
                ingest(snapshot: simulator.nextSnapshot())
            }
        case .liveFile:
            readSnapshotFile(forceReload: true)
            triggerLiveAgySyncAsync(force: true, flavorOverride: widgetId.map { platform(for: $0) })
        case .customCommand:
            runCustomCommand()
        }
    }

    /// Switches the agent platform for a single mountain widget without affecting any other mountain.
    /// Immediately binds the mountain if live data is already cached, or triggers auto-connect + sync.
    func selectPlatform(_ platform: AppEditionFlavor, for widgetId: String? = nil) {
        // Materialize legacy per-widget platform values before updating so sibling mountains stay untouched.
        for i in config.widgets.indices where config.widgets[i].platform == nil {
            config.widgets[i].platform = config.activePlatform
        }
        let targetWidgetId = widgetId ?? expandedWidgetId ?? config.widgets.first?.id
        if let wid = targetWidgetId, let idx = config.widgets.firstIndex(where: { $0.id == wid }) {
            config.widgets[idx].platform = platform
            if platform == .universal {
                if !snapshot.groups.contains(where: { $0.id == config.widgets[idx].selectedGroupId }),
                   let first = snapshot.groups.first {
                    config.widgets[idx].selectedGroupId = first.id
                }
            } else if let match = snapshot.groups.first(where: { platform.matches($0) }) {
                config.widgets[idx].selectedGroupId = match.id
            } else {
                config.widgets[idx].selectedGroupId = platform.defaultGroupId
            }
        }
        if config.widgets.count <= 1 {
            config.activePlatform = platform
        }
        saveConfig()
        if let wid = targetWidgetId {
            onWidgetUpdated?(wid)
        } else {
            onWidgetsLayoutChanged?()
        }

        if config.sourceMode == .liveFile {
            if hasLiveData(for: platform) {
                statusMessage = L10n.switchedPlatform(platform.displayTitle)
                triggerLiveAgySyncAsync(force: false, flavorOverride: platform)
            } else {
                statusMessage = L10n.switchedPlatformScanning(platform.displayTitle)
                connectInstalledAgents(flavorOverride: platform)
            }
        } else {
            statusMessage = L10n.switchedPlatformInMode(platform.displayTitle, modeBadge: config.sourceMode.badgeText)
        }
    }

    /// Triggers the multi-agent quota sync hub (CodexBar / usage-cli / Codex local logs /
    /// Antigravity / passive statusLine providers) according to the active platform,
    /// then reloads quota_snapshot.json onto the UI with live status feedback.
    func triggerLiveAgySyncAsync(force: Bool = false, flavorOverride: AppEditionFlavor? = nil) {
        if isSyncing { return }
        let targetPlatform = flavorOverride ?? effectivePlatform
        let flavor = targetPlatform.rawValue
        let candidates: [String] = [
            (Bundle.main.resourcePath ?? "") + "/agent-hub-sync.py",
            NSHomeDirectory() + "/.config/agy-fsd-dial/agent-hub-sync.py",
            FileManager.default.currentDirectoryPath + "/Scripts/agent-hub-sync.py",
            (Bundle.main.resourcePath ?? "") + "/agy-live-sync.py",
            NSHomeDirectory() + "/.config/agy-fsd-dial/agy-live-sync.py",
            FileManager.default.currentDirectoryPath + "/Scripts/agy-live-sync.py"
        ]
        guard let scriptPath = candidates.first(where: { $0.hasPrefix("/") && FileManager.default.fileExists(atPath: $0) }) else {
            statusMessage = L10n.syncScriptNotFound
            return
        }
        isSyncing = true
        statusMessage = L10n.syncingPlatformQuota(targetPlatform.displayTitle)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            var args = [scriptPath, "--flavor", flavor]
            if force { args.append("--force") }
            proc.arguments = args
            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe
            var exitCode: Int32 = -1
            do {
                try proc.run()
                proc.waitUntilExit()
                exitCode = proc.terminationStatus
            } catch {
                exitCode = -2
            }
            let finalExitCode = exitCode
            let outMsg = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let errMsg = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isSyncing = false
                if finalExitCode == 0 {
                    if force { self.resetControllers() }
                    self.readSnapshotFile(forceReload: true)
                    if let range = outMsg.range(of: "SOURCES=") {
                        let srcs = String(outMsg[range.upperBound...]).components(separatedBy: .newlines).first ?? ""
                        self.statusMessage = L10n.syncedWithSources(srcs, time: self.lastUpdatedText)
                    } else {
                        self.statusMessage = L10n.syncedLatest(time: self.lastUpdatedText)
                    }
                } else if errMsg.contains("AGY_LOGIN_REQUIRED") || finalExitCode == 3 {
                    self.readSnapshotFile(forceReload: true)
                    self.statusMessage = L10n.agyLoginRequired
                } else if errMsg.contains("AGY_NOT_FOUND") || finalExitCode == 1 {
                    self.statusMessage = L10n.noSourceDetected(targetPlatform.displayTitle)
                } else {
                    self.readSnapshotFile(forceReload: true)
                    self.statusMessage = L10n.syncTimedOut(code: finalExitCode, platform: targetPlatform.displayTitle)
                }
            }
        }
    }

    /// Runs the one-click marketplace connector (connect-agents.py --apply) to auto-detect
    /// installed agents (Antigravity / Claude Code / Codex / WorkBuddy / Muse / 豆包工作 / CodexBar / Magpie), safely
    /// register statusLine hooks, and pull an immediate snapshot.
    func connectInstalledAgents(flavorOverride: AppEditionFlavor? = nil) {
        if isSyncing { return }
        let targetPlatform = flavorOverride ?? effectivePlatform
        let flavor = targetPlatform.rawValue
        let candidates: [String] = [
            (Bundle.main.resourcePath ?? "") + "/connect-agents.py",
            NSHomeDirectory() + "/.config/agy-fsd-dial/connect-agents.py",
            FileManager.default.currentDirectoryPath + "/Scripts/connect-agents.py"
        ]
        guard let scriptPath = candidates.first(where: { $0.hasPrefix("/") && FileManager.default.fileExists(atPath: $0) }) else {
            statusMessage = L10n.connectorScriptNotFound
            return
        }
        isSyncing = true
        statusMessage = L10n.scanningAndConnecting(targetPlatform.displayTitle)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [scriptPath, "--apply", "--flavor", flavor, "--json"]
            let outPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = Pipe()
            var summary = L10n.scanCompleted
            do {
                try proc.run()
                proc.waitUntilExit()
                let data = outPipe.fileHandleForReading.readDataToEndOfFile()
                if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let detected = obj["detected"] as? [String: Any] {
                    let found = detected.compactMap { key, val -> String? in
                        guard let dict = val as? [String: Any], (dict["detected"] as? Bool) == true else { return nil }
                        return key
                    }.sorted()
                    summary = found.isEmpty
                        ? L10n.noInstalledAgents(hint: targetPlatform.connectHint)
                        : L10n.detectedAndConnected(found.joined(separator: ", "))
                }
            } catch {
                summary = L10n.scanFailed(error.localizedDescription)
            }
            let finalSummary = summary
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isSyncing = false
                self.resetControllers()
                self.readSnapshotFile(forceReload: true)
                self.statusMessage = finalSummary
            }
        }
    }

    func writeManualCalibration(geminiSprintPct: Double, geminiWeeklyPct: Double, credits: Double) {
        DialPaths.ensureDirectories()
        let now = Date()
        let iso = ISO8601DateFormatter().string(from: now)
        let reset5h = ISO8601DateFormatter().string(from: now.addingTimeInterval(5 * 3600))
        let reset7d = ISO8601DateFormatter().string(from: now.addingTimeInterval(7 * 86400))

        let payload: [String: Any] = [
            "timestamp": iso,
            "plan_tier": "Antigravity (Manual Sync)",
            "ai_credits": credits,
            "useG1Credits": true,
            "response": [
                "groups": [
                    [
                        "id": "gemini",
                        "displayName": "Gemini Frontier",
                        "buckets": [
                            ["bucketId": "gemini-5h", "window": "5h", "remainingFraction": geminiSprintPct / 100.0, "resetTime": reset5h],
                            ["bucketId": "gemini-7d", "window": "7d", "remainingFraction": geminiWeeklyPct / 100.0, "resetTime": reset7d]
                        ]
                    ]
                ]
            ]
        ]

        if let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) {
            let tmpPath = "\(config.snapshotFilePath).tmp"
            try? data.write(to: URL(fileURLWithPath: tmpPath))
            try? FileManager.default.removeItem(atPath: config.snapshotFilePath)
            try? FileManager.default.moveItem(atPath: tmpPath, toPath: config.snapshotFilePath)
            setSourceMode(.liveFile)
            statusMessage = L10n.snapshotWrittenSwitchedLive
        }
    }

    func installStatuslineBridgeScript() {
        DialPaths.ensureDirectories()
        let scriptPath = "\(DialPaths.configDir)/agy-statusline-bridge.sh"
        let script = """
        #!/usr/bin/env bash
        set -euo pipefail
        DEST="\(DialPaths.defaultSnapshotPath)"
        mkdir -p "$(dirname "$DEST")"
        PAYLOAD="$(cat)"
        TMP="${DEST}.tmp.$$"
        printf '%s\\n' "$PAYLOAD" > "$TMP"
        mv "$TMP" "$DEST"
        echo "ALPENGLOW SYNCED"
        """
        do {
            try script.write(toFile: scriptPath, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptPath)
            statusMessage = L10n.bridgeScriptGenerated
        } catch {
            statusMessage = L10n.generationFailed(error.localizedDescription)
        }
    }

    func flushLogs() {
        flushPendingConfigSave()
        logger.flush()
    }

    // MARK: - Private Pipeline

    private func resetControllers() {
        controllersByGroup.removeAll()
    }

    private func controller(for groupId: String) -> CyberneticQuotaController {
        if let existing = controllersByGroup[groupId] {
            var cfg = config
            cfg.selectedGroupId = groupId
            existing.updateConfig(cfg)
            return existing
        }
        var cfg = config
        cfg.selectedGroupId = groupId
        let ctrl = CyberneticQuotaController(config: cfg, logger: groupId == "gemini" ? logger : nil)
        controllersByGroup[groupId] = ctrl
        return ctrl
    }

    private func startTelemetryPipeline() {
        pollTimer?.invalidate()
        stopFileWatcher()

        switch config.sourceMode {
        case .demoSimulation:
            refreshNow()
            let t = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.refreshNow() }
            }
            t.tolerance = 0.25
            pollTimer = t
        case .liveFile:
            readSnapshotFile(forceReload: true)
            triggerLiveAgySyncAsync(force: false)
            startFileWatcher()
            let t = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.readSnapshotFile(forceReload: false) }
            }
            t.tolerance = 0.75
            pollTimer = t
        case .customCommand:
            refreshNow()
            let interval = max(3.0, config.pollIntervalSeconds)
            let t = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.runCustomCommand() }
            }
            t.tolerance = min(1.0, interval * 0.15)
            pollTimer = t
        }
    }

    private func startFileWatcher() {
        let dirPath = (config.snapshotFilePath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dirPath, withIntermediateDirectories: true)
        let fd = open(dirPath, O_EVTONLY)
        guard fd >= 0 else { return }
        fileDescriptor = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .extend, .attrib],
            queue: DispatchQueue.global(qos: .utility)
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor in self?.readSnapshotFile() }
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        fileSource = source
    }

    private func stopFileWatcher() {
        fileSource?.cancel()
        fileSource = nil
        fileDescriptor = -1
    }

    private func readSnapshotFile(forceReload: Bool = false) {
        let path = config.snapshotFilePath
        guard FileManager.default.fileExists(atPath: path) else {
            lastErrorText = L10n.waitingForSnapshotFile
            ingest(snapshot: .emptyInvalid(source: "live_file", reason: "snapshot_file_not_found"))
            return
        }
        // Skip duplicate re-reads when file mtime + size haven't changed (prevents 67MB events.jsonl bloat!)
        if let attrs = try? FileManager.default.attributesOfItem(atPath: path),
           let modDate = attrs[.modificationDate] as? Date,
           let fileSize = attrs[.size] as? NSNumber {
            let sig = "\(modDate.timeIntervalSince1970)-\(fileSize.int64Value)"
            if !forceReload && sig == lastLoadedSnapshotKey && snapshot.valid {
                return
            }
            lastLoadedSnapshotKey = sig
        }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else {
            lastErrorText = L10n.cannotReadSnapshotFile
            ingest(snapshot: .emptyInvalid(source: "live_file", reason: "snapshot_unreadable"))
            return
        }
        var parsed = AntigravityQuotaParser.parse(data: data, sourceLabel: "live_file")
        if let attrs = try? FileManager.default.attributesOfItem(atPath: path),
           let modDate = attrs[.modificationDate] as? Date,
           let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           raw["timestamp"] == nil && raw["updated_at"] == nil {
            parsed.timestamp = modDate
        }
        lastErrorText = parsed.valid ? nil : L10n.unrecognizedJsonFormat(parsed.invalidReason ?? "unknown")
        ingest(snapshot: parsed)
    }

    private func runCustomCommand() {
        let cmd = config.customCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else {
            lastErrorText = L10n.emptyCustomCommandError
            ingest(snapshot: .emptyInvalid(source: "custom_command", reason: "empty_custom_command"))
            return
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
            proc.arguments = ["-lc", cmd]
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = Pipe()
            do {
                try proc.run()
                proc.waitUntilExit()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let parsed = AntigravityQuotaParser.parse(data: data, sourceLabel: "custom_command")
                Task { @MainActor in
                    self?.lastErrorText = parsed.valid ? nil : L10n.invalidCommandJsonError
                    self?.ingest(snapshot: parsed)
                }
            } catch {
                Task { @MainActor in
                    self?.lastErrorText = L10n.commandExecFailed(error.localizedDescription)
                    self?.ingest(snapshot: .emptyInvalid(source: "custom_command", reason: "command_exec_failed"))
                }
            }
        }
    }

    private func ingest(snapshot: QuotaSnapshot) {
        let now = Date()
        let mono = ProcessInfo.processInfo.systemUptime - startTime
        self.snapshot = snapshot

        var updated: [String: TelemetryOutput] = [:]
        if snapshot.valid && !snapshot.groups.isEmpty {
            for g in snapshot.groups {
                var groupSnap = snapshot
                if let groupTime = g.updatedAt {
                    groupSnap.timestamp = groupTime
                }
                updated[g.id] = controller(for: g.id).step(snapshot: groupSnap, monotonicTime: mono, now: now)
            }
        } else {
            // Propagate SIGNAL_LOST to all tracked groups
            let groupIds = Set(config.widgets.map { $0.selectedGroupId }).union(["gemini"])
            for gid in groupIds {
                updated[gid] = controller(for: gid).step(snapshot: snapshot, monotonicTime: mono, now: now)
            }
        }
        self.telemetryByGroup = updated

        let displayTime = snapshot.valid ? snapshot.timestamp : now
        let fmt = Calendar.current.isDateInToday(displayTime) ? Self.todayTimeFormatter : Self.fullTimeFormatter
        self.lastUpdatedText = fmt.string(from: displayTime)
    }

    private static let todayTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private static let fullTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    private static let configEncoder: JSONEncoder = {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return enc
    }()

    private func saveConfig() {
        pendingSaveTask?.cancel()
        pendingSaveTask = nil
        DialPaths.ensureDirectories()
        if let data = try? Self.configEncoder.encode(config) {
            try? data.write(to: URL(fileURLWithPath: DialPaths.configFilePath))
        }
    }

    private static func loadConfig() -> DialConfig {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: DialPaths.configFilePath)),
              var cfg = try? JSONDecoder().decode(DialConfig.self, from: data) else {
            return DialConfig()
        }
        // Upgrade legacy 120s / 6h staleness thresholds to 7d weekly-bucket validity so overnight/passive
        // snapshots remain visible instead of blanking widgets to "--" while waiting for the next agent turn.
        if cfg.staleThresholdSeconds <= 21600 {
            cfg.staleThresholdSeconds = 604800
        }
        // Migrate legacy configs so each mountain carries its own independent agent platform.
        for i in cfg.widgets.indices where cfg.widgets[i].platform == nil {
            cfg.widgets[i].platform = cfg.activePlatform
        }
        return cfg
    }
}
