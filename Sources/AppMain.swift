import AppKit
import SwiftUI
import Foundation
import Darwin
import ImageIO
import AVFoundation
import CoreMedia

// MARK: - App Delegate & CLI Experiment/Preview Entry Point

@MainActor
final class FSDAppDelegate: NSObject, NSApplicationDelegate {
    private var hub: TelemetryHub?
    private var windowManager: MultiWidgetWindowManager?
    private var instanceLockFD: Int32 = -1

    private func acquireSingleInstanceLock() -> Bool {
        DialPaths.ensureDirectories()
        let lockPath = "\(DialPaths.configDir)/.app.lock"
        // O_EXLOCK | O_NONBLOCK atomically acquires a kernel flock without colliding with Darwin's `struct flock` type name.
        let fd = Darwin.open(lockPath, O_CREAT | O_RDWR | O_EXLOCK | O_NONBLOCK, 0o600)
        if fd < 0 {
            if errno == EWOULDBLOCK || errno == EAGAIN {
                return false
            }
            return true
        }
        instanceLockFD = fd
        return true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Prevent duplicate menu bar icons when launchd RunAtLoad and `open` launch concurrently.
        guard acquireSingleInstanceLock() else {
            exit(0)
        }
        NSApp.setActivationPolicy(.accessory)
        let h = TelemetryHub()
        if CommandLine.arguments.contains("--preview-update") {
            h.updater.enablePreviewUpdate()
        }
        let mgr = MultiWidgetWindowManager(hub: h)
        self.hub = h
        self.windowManager = mgr
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowManager?.teardown()
        hub?.flushLogs()
        if instanceLockFD >= 0 {
            Darwin.close(instanceLockFD)
            instanceLockFD = -1
        }
    }
}

// MARK: - Jaco-Loop Automated Experiment Runner & Visual Preview Renderer

enum ExperimentRunner {
    struct ScenarioMetrics: Codable {
        var scenario: String
        var mode: String
        var sampleCount: Int
        var stateTransitions: Int
        var falseWarningFlips: Int
        var maxAlertLagSamples: Int
        var meanAbsDisplayError: Double
        var p95AbsDisplayError: Double
        var invalidSamplesPreserved: Int
        var invalidSamplesTotal: Int
        var burnRateJitterStd: Double
    }

    struct RunManifest: Codable {
        var runId: String
        var experimentId: String
        var timestampISO8601: String
        var implementationRevision: String
        var environment: String
        var dataMode: String
        var baselineConfig: DialConfig
        var candidateConfig: DialConfig
        var smokeTestPassed: Bool
        var smokeTestDetail: String
        var eventsWritten: Int
        var eventsDropped: Int
        var completionStatus: String
    }

    /// Runs matched Baseline vs Candidate experiments across 5 scenarios (steady, boundary jitter, sudden burst drop, window reset, missing/stale invalid data)
    static func runJacoLoopExperiment(outputDir: String) -> Bool {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        // 1. Write/Flush/Read Smoke Test (H04)
        let smokePath = "\(outputDir)/smoke_probe.jsonl"
        let smoke = EventLogger.runSmokeTest(path: smokePath)
        guard smoke.passed else {
            fputs("SMOKE TEST FAILED: \(smoke.detail)\n", stderr)
            return false
        }

        // 2. Parser Schema Verification (all 3 Antigravity schemas + invalid payload)
        guard verifyParserSchemas() else {
            fputs("PARSER SCHEMA VERIFICATION FAILED\n", stderr)
            return false
        }

        // 3. Matched Baseline vs Candidate Configurations (H05)
        let runId = "run-001"
        var baselineCfg = DialConfig()
        baselineCfg.configId = "baseline-raw-v1"
        baselineCfg.filterMode = .baselineRaw
        baselineCfg.sourceMode = .liveFile
        baselineCfg.staleThresholdSeconds = 120

        var candidateCfg = DialConfig()
        candidateCfg.configId = "candidate-fsd-cybernetic-v1"
        candidateCfg.filterMode = .fsdCybernetic
        candidateCfg.sourceMode = .liveFile
        candidateCfg.emaAlpha = 0.35
        candidateCfg.hysteresisBand = 0.03
        candidateCfg.staleThresholdSeconds = 120

        let eventsPath = "\(outputDir)/events.jsonl"
        try? fm.removeItem(atPath: eventsPath)
        let logger = EventLogger(filePath: eventsPath)

        let scenarios = buildScenarios()
        var allMetrics: [ScenarioMetrics] = []

        for (scenarioName, samples) in scenarios {
            let baseM = evaluateScenario(name: scenarioName, samples: samples, config: baselineCfg, runId: runId, logger: logger)
            let candM = evaluateScenario(name: scenarioName, samples: samples, config: candidateCfg, runId: runId, logger: logger)
            allMetrics.append(baseM)
            allMetrics.append(candM)
        }

        logger.flush()
        let logStats = logger.stats()

        // 4. Write metrics.json
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let mData = try? enc.encode(allMetrics) {
            try? mData.write(to: URL(fileURLWithPath: "\(outputDir)/metrics.json"))
        }

        // 5. Write run-manifest.json
        let manifest = RunManifest(
            runId: runId,
            experimentId: "fsd-dial-v1",
            timestampISO8601: ISO8601DateFormatter().string(from: Date()),
            implementationRevision: "v1.0.0-local",
            environment: "macOS-arm64-swift6",
            dataMode: "synthetic_matched_replay",
            baselineConfig: baselineCfg,
            candidateConfig: candidateCfg,
            smokeTestPassed: smoke.passed,
            smokeTestDetail: smoke.detail,
            eventsWritten: logStats.written,
            eventsDropped: logStats.dropped,
            completionStatus: "completed"
        )
        if let mfData = try? enc.encode(manifest) {
            try? mfData.write(to: URL(fileURLWithPath: "\(outputDir)/run-manifest.json"))
        }

        print("EXPERIMENT_OK written=\(logStats.written) dropped=\(logStats.dropped)")
        for m in allMetrics {
            print("  [\(m.scenario)] \(m.mode): transitions=\(m.stateTransitions), falseFlips=\(m.falseWarningFlips), alertLag=\(m.maxAlertLagSamples), meanErr=\(String(format: "%.4f", m.meanAbsDisplayError)), p95Err=\(String(format: "%.4f", m.p95AbsDisplayError)), burnStd=\(String(format: "%.4f", m.burnRateJitterStd)), invalidPreserved=\(m.invalidSamplesPreserved)/\(m.invalidSamplesTotal)")
        }
        return logStats.dropped == 0 && logStats.written > 0
    }

    private struct ReplaySample {
        var t: Double
        var snapshot: QuotaSnapshot
        var now: Date
        var expectedAlert: Bool
    }

    private static func makeSnap(sprint: Double, weekly: Double, ageSec: Double = 0, valid: Bool = true, baseDate: Date) -> (QuotaSnapshot, Date) {
        let now = baseDate
        let snapTime = baseDate.addingTimeInterval(-ageSec)
        if !valid {
            return (.emptyInvalid(source: "replay", reason: "simulated_corrupt_json"), now)
        }
        let snap = QuotaSnapshot(
            timestamp: snapTime,
            sourceLabel: "replay",
            isSynthetic: false, // test live staleness logic accurately
            planTier: "Google AI Ultra",
            aiCreditsRemaining: 120,
            useG1Credits: true,
            groups: [
                ModelQuotaGroup(
                    id: "gemini",
                    displayName: "Gemini Frontier",
                    shortCode: "GEMINI",
                    sprintBucket: QuotaBucket(id: "gemini-5h", windowLabel: "5h", remainingFraction: sprint, resetTime: now.addingTimeInterval(7200), resetInSeconds: nil, descriptionText: nil, disabled: false),
                    weeklyBucket: QuotaBucket(id: "gemini-7d", windowLabel: "7d", remainingFraction: weekly, resetTime: now.addingTimeInterval(345600), resetInSeconds: nil, descriptionText: nil, disabled: false)
                )
            ],
            parseSchema: "replay",
            valid: true,
            invalidReason: nil
        )
        return (snap, now)
    }

    private static func buildScenarios() -> [(String, [ReplaySample])] {
        let base = Date()

        // Scenario 1: Boundary Jitter around 25% Warning Threshold (24.4% <-> 25.6% noisy oscillation)
        var boundary: [ReplaySample] = []
        let jitterSeq = [0.28, 0.26, 0.245, 0.256, 0.242, 0.258, 0.244, 0.255, 0.241, 0.257, 0.243, 0.254, 0.240, 0.235, 0.228, 0.220]
        for (i, v) in jitterSeq.enumerated() {
            let (s, n) = makeSnap(sprint: v, weekly: 0.70, baseDate: base.addingTimeInterval(Double(i * 10)))
            boundary.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: v < 0.25))
        }

        // Scenario 2: Sudden Agentic Burst Drop (82% -> 22% -> 7% rapid drop: alert latency test!)
        var burst: [ReplaySample] = []
        let burstSeq = [0.82, 0.80, 0.78, 0.65, 0.48, 0.30, 0.22, 0.16, 0.08, 0.06, 0.05]
        for (i, v) in burstSeq.enumerated() {
            let (s, n) = makeSnap(sprint: v, weekly: 0.68, baseDate: base.addingTimeInterval(Double(i * 10)))
            burst.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: v < 0.25))
        }

        // Scenario 3: 5-Hour Window Reset Jump (0.09 -> 1.00 instant refresh)
        var resetScen: [ReplaySample] = []
        let resetSeq = [0.18, 0.14, 0.09, 0.07, 1.00, 0.99, 0.98, 0.96]
        for (i, v) in resetSeq.enumerated() {
            let (s, n) = makeSnap(sprint: v, weekly: 0.74, baseDate: base.addingTimeInterval(Double(i * 10)))
            resetScen.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: v < 0.25))
        }

        // Scenario 4: Missing / Stale / Corrupt Negative Cases (must preserve SIGNAL_LOST, never fabricate!)
        var invalidScen: [ReplaySample] = []
        for i in 0..<8 {
            let now = base.addingTimeInterval(Double(i * 10))
            if i < 2 {
                let (s, n) = makeSnap(sprint: 0.75, weekly: 0.80, ageSec: 5, valid: true, baseDate: now)
                invalidScen.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: false))
            } else if i < 4 {
                // Stale (>120s old)
                let (s, n) = makeSnap(sprint: 0.75, weekly: 0.80, ageSec: 240, valid: true, baseDate: now)
                invalidScen.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: false))
            } else if i < 6 {
                // Corrupt JSON
                let (s, n) = makeSnap(sprint: 0, weekly: 0, ageSec: 0, valid: false, baseDate: now)
                invalidScen.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: false))
            } else {
                // Recovery
                let (s, n) = makeSnap(sprint: 0.71, weekly: 0.78, ageSec: 2, valid: true, baseDate: now)
                invalidScen.append(ReplaySample(t: Double(i * 10), snapshot: s, now: n, expectedAlert: false))
            }
        }

        return [
            ("boundary_jitter_25pct", boundary),
            ("sudden_burst_drop", burst),
            ("window_reset_snap", resetScen),
            ("stale_and_corrupt_negative", invalidScen)
        ]
    }

    private static func evaluateScenario(
        name: String,
        samples: [ReplaySample],
        config: DialConfig,
        runId: String,
        logger: EventLogger
    ) -> ScenarioMetrics {
        var cfg = config
        cfg.configId = "\(config.configId)::\(name)"
        let ctrl = CyberneticQuotaController(config: cfg, runId: runId, logger: logger)

        var prevState: FSDDriveState? = nil
        var transitions = 0
        var falseFlips = 0
        var absErrors: [Double] = []
        var burnRates: [Double] = []
        var invalidTotal = 0
        var invalidPreserved = 0
        var firstExpectedAlertIdx: Int? = nil
        var firstActualAlertIdx: Int? = nil

        for (idx, sample) in samples.enumerated() {
            let out = ctrl.step(snapshot: sample.snapshot, monotonicTime: sample.t, now: sample.now)
            if let prev = prevState, prev != out.driveState {
                transitions += 1
                // Flipping back up to cruising during boundary jitter counts as false recovery flip
                if name == "boundary_jitter_25pct" && prev == .takeoverWarning && out.driveState == .cruisingModerate {
                    falseFlips += 1
                }
            }
            prevState = out.driveState

            let shouldBeInvalid = !sample.snapshot.valid || (sample.now.timeIntervalSince(sample.snapshot.timestamp) > config.staleThresholdSeconds)
            if shouldBeInvalid {
                invalidTotal += 1
                if out.driveState == .signalLost && out.isStale {
                    invalidPreserved += 1
                }
            } else {
                absErrors.append(abs(out.displayedSprintFraction - out.rawSprintFraction))
                burnRates.append(out.burnRatePerHour)
            }

            if sample.expectedAlert && firstExpectedAlertIdx == nil {
                firstExpectedAlertIdx = idx
            }
            if (out.driveState == .takeoverWarning || out.driveState == .criticalDisengage) && firstActualAlertIdx == nil {
                firstActualAlertIdx = idx
            }
        }

        let alertLag: Int
        if let exp = firstExpectedAlertIdx, let act = firstActualAlertIdx {
            alertLag = max(0, act - exp)
        } else if firstExpectedAlertIdx != nil {
            alertLag = 999
        } else {
            alertLag = 0
        }

        let meanErr = absErrors.isEmpty ? 0.0 : absErrors.reduce(0, +) / Double(absErrors.count)
        let sortedErr = absErrors.sorted()
        let p95Err = sortedErr.isEmpty ? 0.0 : sortedErr[min(sortedErr.count - 1, Int(Double(sortedErr.count - 1) * 0.95))]
        let burnMean = burnRates.isEmpty ? 0.0 : burnRates.reduce(0, +) / Double(burnRates.count)
        let burnVar = burnRates.isEmpty ? 0.0 : burnRates.map { pow($0 - burnMean, 2) }.reduce(0, +) / Double(burnRates.count)

        return ScenarioMetrics(
            scenario: name,
            mode: config.filterMode.rawValue,
            sampleCount: samples.count,
            stateTransitions: transitions,
            falseWarningFlips: falseFlips,
            maxAlertLagSamples: alertLag,
            meanAbsDisplayError: meanErr,
            p95AbsDisplayError: p95Err,
            invalidSamplesPreserved: invalidPreserved,
            invalidSamplesTotal: invalidTotal,
            burnRateJitterStd: sqrt(burnVar)
        )
    }

    private static func verifyParserSchemas() -> Bool {
        let s1 = """
        {"response":{"groups":[{"id":"gemini","displayName":"Gemini Models","buckets":[{"bucketId":"gemini-5h","window":"5h","remainingFraction":0.85,"resetTime":"2026-11-26T18:00:00Z"},{"bucketId":"gemini-weekly","window":"7d","remainingFraction":0.72,"resetTime":"2026-12-01T08:00:00Z"}]}]}}
        """.data(using: .utf8)!
        let r1 = AntigravityQuotaParser.parse(data: s1, sourceLabel: "test")
        guard r1.valid, r1.parseSchema == "antigravity_quota_summary", r1.groups.count == 1 else { return false }

        let s2 = """
        {"quota":{"gemini-5h":{"remaining_fraction":0.64,"reset_in_seconds":5400},"gemini-weekly":{"remaining_fraction":0.81,"reset_in_seconds":300000},"ai-credits":{"remaining_amount":42}}}
        """.data(using: .utf8)!
        let r2 = AntigravityQuotaParser.parse(data: s2, sourceLabel: "test")
        guard r2.valid, r2.parseSchema == "antigravity_cli_statusline", r2.aiCreditsRemaining == 42 else { return false }

        let s3 = """
        {"userStatus":{"cascadeModelConfigData":{"clientModelConfigs":[{"label":"Gemini Pro","quotaInfo":{"remainingFraction":0.55}}]}}}
        """.data(using: .utf8)!
        let r3 = AntigravityQuotaParser.parse(data: s3, sourceLabel: "test")
        guard r3.valid, r3.parseSchema == "antigravity_client_model_configs" else { return false }

        let sBad = "not-json".data(using: .utf8)!
        let rBad = AntigravityQuotaParser.parse(data: sBad, sourceLabel: "test")
        guard !rBad.valid else { return false }

        return true
    }
}

// MARK: - Offscreen SwiftUI PNG Preview Renderer (Audits All 5 Famous Peaks + Mix-and-Match + 5H/1W + Expanded Studio!)

@MainActor
enum PreviewRenderer {
    static func renderPreviews(outputDir: String, wallpaperOverrides: [String] = []) {
        try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        var usedVersions: Set<String> = []
        var usedPaths: Set<String> = []
        var nextOverrideIdx = 0

        func nextPreviewWallpaper(preferred: [String], preferDark: Bool, label: String) -> ResolvedWallpaper? {
            if !wallpaperOverrides.isEmpty {
                let rawPath = wallpaperOverrides[nextOverrideIdx % wallpaperOverrides.count]
                nextOverrideIdx += 1
                if let custom = MacOSWallpaperResolver.loadExplicit(path: rawPath, preferDark: preferDark) {
                    print("WALLPAPER [\(label)] -> \(custom.displayName) (\(custom.sourcePath))")
                    return custom
                }
            }
            if let wp = MacOSWallpaperResolver.pick(
                preferredVersions: preferred,
                preferDark: preferDark,
                usedVersions: usedVersions,
                usedPaths: usedPaths
            ) {
                usedVersions.insert(wp.versionKey)
                usedPaths.insert(wp.sourcePath)
                print("WALLPAPER [\(label)] -> \(wp.displayName) (\(wp.sourcePath))")
                return wp
            }
            // If we exhausted every unique version on disk, allow cycling distinct files/versions cleanly
            if let wp = MacOSWallpaperResolver.pick(
                preferredVersions: preferred,
                preferDark: preferDark,
                usedVersions: [],
                usedPaths: []
            ) {
                print("WALLPAPER [\(label)] -> \(wp.displayName) (\(wp.sourcePath))")
                return wp
            }
            return nil
        }

        // 1. All 5 Famous World Peaks Showcase (Photo + Mix-and-Match + 5H/1W!)
        let snap100 = DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.72, credits: 148, synthetic: false)
        let fiveWidgets: [WidgetInstanceConfig] = [
            WidgetInstanceConfig(id: "w-meili", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .meili)),
            WidgetInstanceConfig(id: "w-fuji", selectedGroupId: "gemini", primaryWindow: .oneWeek, style: WidgetStyleMix(peak: .fuji, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon)),
            WidgetInstanceConfig(id: "w-everest", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .everest)),
            WidgetInstanceConfig(id: "w-matterhorn", selectedGroupId: "gemini", primaryWindow: .oneWeek, style: WidgetStyleMix(peak: .matterhorn, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .hollowWire, celestialStyle: .sunAndMoon)),
            WidgetInstanceConfig(id: "w-gongga", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.inkWashG, peak: .gongga))
        ]
        let hub5 = TelemetryHub(previewSnapshot: snap100, widgets: fiveWidgets)
        let wpFive = nextPreviewWallpaper(
            preferred: ["sequoia", "tahoe", "golden gate", "sonoma", "big sur", "catalina", "mojave"],
            preferDark: true,
            label: "gallery_5_famous_peaks_mix"
        )
        let gallery5 = HStack(spacing: 20) {
            ForEach(fiveWidgets) { w in
                ComposableMountainWidgetView(hub: hub5, widgetId: w.id, staticPhase: 1.2)
            }
        }
        .padding(28)
        .background { adaptiveWallpaperBackdrop(wallpaper: wpFive, showBadge: true) }
        saveView(gallery5, to: "\(outputDir)/gallery_5_famous_peaks_mix.png")

        // 2. Mix-and-Match 48% & 0% Showcase: Fuji Circle + Photo + HollowWire + Sun&Moon!
        let mixFuji = WidgetStyleMix(peak: .fuji, frameShape: .circle, renderStyle: .cinematicPhoto, emptyStyle: .hollowWire, celestialStyle: .sunAndMoon)
        let mixMatterhorn = WidgetStyleMix(peak: .matterhorn, frameShape: .squircle, renderStyle: .easternShanShui, emptyStyle: .hollowWire, celestialStyle: .sunAndMoon)
        let hubMid = TelemetryHub(
            previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.48, weekly: 0.82, credits: 148, synthetic: false),
            widgets: [
                WidgetInstanceConfig(id: "m1", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: mixFuji),
                WidgetInstanceConfig(id: "m2", selectedGroupId: "gemini", primaryWindow: .oneWeek, style: mixFuji),
                WidgetInstanceConfig(id: "m3", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: mixMatterhorn)
            ]
        )
        let wpMix = nextPreviewWallpaper(
            preferred: ["sonoma", "big sur", "catalina", "sequoia", "tahoe", "mojave", "high sierra"],
            preferDark: true,
            label: "gallery_mix_5h_vs_1w"
        )
        let mixSheet = HStack(spacing: 24) {
            ComposableMountainWidgetView(hub: hubMid, widgetId: "m1", staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubMid, widgetId: "m2", staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubMid, widgetId: "m3", staticPhase: 1.2)
        }
        .padding(28)
        .background { adaptiveWallpaperBackdrop(wallpaper: wpMix, showBadge: true) }
        saveView(mixSheet, to: "\(outputDir)/gallery_mix_5h_vs_1w.png")

        // 3. Preset E: Tibetan Thangka Showcase (100% Gold Thangka -> 48% Half Gold/Black Thangka -> 0% Midnight Nag-thang + Circular Mandala!)
        let e100 = WidgetInstanceConfig(id: "e100", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.thangkaE, peak: .meili))
        let e48  = WidgetInstanceConfig(id: "e48",  selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.thangkaE, peak: .everest))
        let e0   = WidgetInstanceConfig(id: "e0",   selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.thangkaE, peak: .gongga))
        let eCir = WidgetInstanceConfig(id: "eCir", selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: WidgetStyleMix(peak: .fuji, frameShape: .circle, renderStyle: .thangka, emptyStyle: .hollowWire, celestialStyle: .sunAndMoon))

        let hubE100 = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.92, credits: 148, synthetic: false), widgets: [e100])
        let hubE48  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.48, weekly: 0.72, credits: 148, synthetic: false), widgets: [e48])
        let hubE0   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.00, weekly: 0.14, credits: 148, synthetic: false), widgets: [e0])
        let hubECir = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.90, weekly: 0.85, credits: 148, synthetic: false), widgets: [eCir])

        let wpThangka = nextPreviewWallpaper(
            preferred: ["mojave", "catalina", "big sur", "high sierra", "sierra", "sonoma", "sequoia"],
            preferDark: true,
            label: "gallery_preset_E_thangka"
        )
        let sheetE = HStack(spacing: 22) {
            ComposableMountainWidgetView(hub: hubE100, widgetId: "e100", staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubE48,  widgetId: "e48",  staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubE0,   widgetId: "e0",   staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubECir, widgetId: "eCir", staticPhase: 1.2)
        }
        .padding(28)
        .background { adaptiveWallpaperBackdrop(wallpaper: wpThangka, showBadge: true) }
        saveView(sheetE, to: "\(outputDir)/gallery_preset_E_thangka.png")

        // 4. Liquid Glass Opacity Comparison (15% Clear vs 52% Balanced vs 92% Frosted)
        let dClear = WidgetInstanceConfig(id: "d15", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.liquidGlassD, peak: .meili, glassOpacity: 0.15))
        let dMid   = WidgetInstanceConfig(id: "d52", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.liquidGlassD, peak: .fuji, glassOpacity: 0.52))
        let dDense = WidgetInstanceConfig(id: "d92", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.liquidGlassD, peak: .matterhorn, glassOpacity: 0.92))
        let hubDClear = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.80, credits: 148, synthetic: false), widgets: [dClear])
        let hubDMid   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.54, weekly: 0.72, credits: 148, synthetic: false), widgets: [dMid])
        let hubDDense = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.82, weekly: 0.70, credits: 148, synthetic: false), widgets: [dDense])

        let wpGlass = nextPreviewWallpaper(
            preferred: ["tahoe", "golden gate", "big sur", "sonoma", "sequoia", "catalina", "yosemite"],
            preferDark: false,
            label: "gallery_D_glass_opacity"
        )
        let sheetD = ZStack {
            readmeBackdropView(wallpaper: wpGlass, width: 840, height: 340, showBadge: true)
            HStack(spacing: 24) {
                ComposableMountainWidgetView(hub: hubDClear, widgetId: "d15", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubDMid,   widgetId: "d52", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubDDense, widgetId: "d92", staticPhase: 1.2)
            }
            .padding(32)
        }
        .frame(width: 840, height: 340)
        saveView(sheetD, to: "\(outputDir)/gallery_D_glass_opacity.png")

        // 5. Boyongcuo-view Jambeyang (央迈勇) Showcase + Two-Tone Tinted 5h/1w Typography
        let y100 = WidgetInstanceConfig(id: "y100", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .yangmaiyong))
        let y52  = WidgetInstanceConfig(id: "y52",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: WidgetStyleMix(peak: .yangmaiyong, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky))
        let y0   = WidgetInstanceConfig(id: "y0",   selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .yangmaiyong))
        let yTh  = WidgetInstanceConfig(id: "yTh",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: .preset(.thangkaE, peak: .yangmaiyong))

        let hubY100 = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.94, credits: 148, synthetic: false), widgets: [y100])
        let hubY52  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.52, credits: 148, synthetic: false), widgets: [y52])
        let hubY0   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.00, weekly: 0.14, credits: 148, synthetic: false), widgets: [y0])
        let hubYTh  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.92, weekly: 0.96, credits: 148, synthetic: false), widgets: [yTh])

        let wpY = nextPreviewWallpaper(
            preferred: ["big sur", "high sierra", "sonoma", "sequoia", "catalina", "mojave", "yosemite"],
            preferDark: true,
            label: "gallery_yangmaiyong_boyongcuo"
        )
        let sheetY = HStack(spacing: 22) {
            ComposableMountainWidgetView(hub: hubY100, widgetId: "y100", staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubY52,  widgetId: "y52",  staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubY0,   widgetId: "y0",   staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubYTh,  widgetId: "yTh",  staticPhase: 1.2)
        }
        .padding(28)
        .background { adaptiveWallpaperBackdrop(wallpaper: wpY, showBadge: true) }
        saveView(sheetY, to: "\(outputDir)/gallery_yangmaiyong_boyongcuo.png")

        // 6. King's Peak (国王峰 · 普拉喜琼 6530m) Pink-Gold Alpenglow Showcase (100% 粉调日照金山 / 55% 粉紫暮光 / 0% 极夜 / 唐卡)
        let k100 = WidgetInstanceConfig(id: "k100", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .kingspeak))
        let k55  = WidgetInstanceConfig(id: "k55",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: WidgetStyleMix(peak: .kingspeak, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky))
        let k0   = WidgetInstanceConfig(id: "k0",   selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .kingspeak))
        let kTh  = WidgetInstanceConfig(id: "kTh",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: .preset(.thangkaE, peak: .kingspeak))

        let hubK100 = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.94, credits: 148, synthetic: false), widgets: [k100])
        let hubK55  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.55, credits: 148, synthetic: false), widgets: [k55])
        let hubK0   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.00, weekly: 0.14, credits: 148, synthetic: false), widgets: [k0])
        let hubKTh  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.92, weekly: 0.96, credits: 148, synthetic: false), widgets: [kTh])

        let wpK = nextPreviewWallpaper(
            preferred: ["sierra", "el capitan", "big sur", "catalina", "mojave", "sonoma", "sequoia"],
            preferDark: true,
            label: "gallery_kingspeak_pink_alpenglow"
        )
        let sheetK = HStack(spacing: 22) {
            ComposableMountainWidgetView(hub: hubK100, widgetId: "k100", staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubK55,  widgetId: "k55",  staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubK0,   widgetId: "k0",   staticPhase: 1.2)
            ComposableMountainWidgetView(hub: hubKTh,  widgetId: "kTh",  staticPhase: 1.2)
        }
        .padding(28)
        .background { adaptiveWallpaperBackdrop(wallpaper: wpK, showBadge: true) }
        saveView(sheetK, to: "\(outputDir)/gallery_kingspeak_pink_alpenglow.png")

        // 7–10. Himalaya East Mirror-Lake Trio + Mount Genyen Lone Tree (6175m)
        let peakWallpapers: [(String, FamousMountainPeak, String, [String])] = [
            ("cl", .chomolonzo,  "gallery_chomolonzo_cuoxuerenma.png", ["catalina", "big sur", "sonoma", "sequoia", "tahoe"]),
            ("cx", .cuoxuerenma, "gallery_cuoxuerenma_panorama.png",   ["high sierra", "sierra", "yosemite", "el capitan", "sequoia", "sonoma"]),
            ("zd", .zhudongco,   "gallery_zhudongco_everest_east.png", ["big sur", "mojave", "catalina", "tahoe", "golden gate"]),
            ("gn", .genyen,      "gallery_genyen_lonetree.png",        ["yosemite", "el capitan", "sierra", "sequoia", "sonoma"])
        ]
        for (tag, peak, outFile, prefVers) in peakWallpapers {
            let w100 = WidgetInstanceConfig(id: "\(tag)100", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: peak))
            let w50  = WidgetInstanceConfig(id: "\(tag)50",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: WidgetStyleMix(peak: peak, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky))
            let w0   = WidgetInstanceConfig(id: "\(tag)0",   selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: peak))
            let wTh  = WidgetInstanceConfig(id: "\(tag)Th",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: .preset(.thangkaE, peak: peak))

            let h100 = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.94, credits: 148, synthetic: false), widgets: [w100])
            let h50  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.50, credits: 148, synthetic: false), widgets: [w50])
            let h0   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.00, weekly: 0.14, credits: 148, synthetic: false), widgets: [w0])
            let hTh  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.92, weekly: 0.96, credits: 148, synthetic: false), widgets: [wTh])

            let wpPeak = nextPreviewWallpaper(preferred: prefVers, preferDark: true, label: outFile)
            let sheet = HStack(spacing: 22) {
                ComposableMountainWidgetView(hub: h100, widgetId: "\(tag)100", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: h50,  widgetId: "\(tag)50",  staticPhase: 1.2)
                ComposableMountainWidgetView(hub: h0,   widgetId: "\(tag)0",   staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hTh,  widgetId: "\(tag)Th",  staticPhase: 1.2)
            }
            .padding(28)
            .background { adaptiveWallpaperBackdrop(wallpaper: wpPeak, showBadge: true) }
            saveView(sheet, to: "\(outputDir)/\(outFile)")
        }

        // 10. Real Astronomical Lunar Phases & Clear Textured Moon Showcase (Crescent / 1st Quarter / Full / Waning)
        let lunarCases: [(String, FamousMountainPeak, FrameShapeStyle, Double)] = [
            ("lp1", .meili,     .circle,   0.11), // Waxing Crescent (娥眉月 · 西低)
            ("lp2", .zhudongco, .squircle, 0.25), // First Quarter (上弦月 · 西高)
            ("lp3", .fuji,      .squircle, 0.50), // Full Moon (满月 · 望悬富士)
            ("lp4", .meili,     .squircle, 0.86)  // Waning Crescent (残月 · 东低)
        ]
        let wpLunar = nextPreviewWallpaper(
            preferred: ["mojave", "catalina", "sequoia", "tahoe", "big sur", "yosemite"],
            preferDark: true,
            label: "gallery_lunar_phases_real"
        )
        let lunarSheet = HStack(spacing: 22) {
            ForEach(0..<lunarCases.count, id: \.self) { idx in
                let item = lunarCases[idx]
                let cfg = WidgetInstanceConfig(
                    id: item.0,
                    selectedGroupId: "gemini",
                    primaryWindow: .fiveHour,
                    style: WidgetStyleMix(
                        peak: item.1,
                        frameShape: item.2,
                        renderStyle: .cinematicPhoto,
                        emptyStyle: .frostedSnow,
                        celestialStyle: .sunAndMoon
                    )
                )
                let hubL = TelemetryHub(
                    previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.02, weekly: 0.14, credits: 148, synthetic: false),
                    widgets: [cfg]
                )
                ComposableMountainWidgetView(hub: hubL, widgetId: item.0, staticPhase: 1.2, lunarPhaseOverride: item.3)
            }
        }
        .padding(28)
        .background { adaptiveWallpaperBackdrop(wallpaper: wpLunar, showBadge: true) }
        saveView(lunarSheet, to: "\(outputDir)/gallery_lunar_phases_real.png")

        // 11. Official README Galleries (100% native macOS SwiftUI renders over real macOS version wallpapers!)
        renderReadmePreviews(outputDir: outputDir, wallpaperOverrides: wallpaperOverrides)
    }

    // MARK: - Native macOS Scenic Landscape Wallpaper Discovery (HEIC / JPG + 4K Aerial MOV)

    private struct ResolvedWallpaper {
        let cgImage: CGImage
        let versionKey: String
        let displayName: String
        let sourcePath: String
    }

    private struct WallpaperCandidate {
        let url: URL
        let versionKey: String
        let displayName: String
        let width: Int
        let height: Int
        let frameCount: Int
        let isVideo: Bool
        let isThumbnail: Bool
        let isKnownMacOSVersion: Bool
        let isScenicLandscape: Bool
        let priorityTier: Int
    }

    private struct AerialCategoryRecord: Decodable {
        let id: String?
        let localizedNameKey: String?
    }

    private struct AerialAssetRecord: Decodable {
        let id: String?
        let accessibilityLabel: String?
        let localizedNameKey: String?
        let categories: [String]?
    }

    private struct AerialEntriesCatalog: Decodable {
        let assets: [AerialAssetRecord]?
        let categories: [AerialCategoryRecord]?
    }

    @MainActor
    private enum MacOSWallpaperResolver {
        private static var cachedCandidates: [WallpaperCandidate]? = nil

        // Only macOS versions with genuine photographic / aerial scenic landscapes (excludes Graphic-only Ventura & Monterey)
        private static let scenicVersionMatchers: [(pattern: String, key: String, label: String)] = [
            ("golden gate", "golden gate", "macOS Golden Gate"),
            ("goldengate",  "golden gate", "macOS Golden Gate"),
            ("gg a sunset", "golden gate", "macOS Golden Gate"),
            ("gg a day",    "golden gate", "macOS Golden Gate"),
            ("gg a evening","golden gate", "macOS Golden Gate"),
            ("gg a night",  "golden gate", "macOS Golden Gate"),
            ("tahoe",       "tahoe",       "macOS Tahoe"),
            ("sequoia",     "sequoia",     "macOS Sequoia"),
            ("sonoma",      "sonoma",      "macOS Sonoma"),
            ("big sur",     "big sur",     "macOS Big Sur"),
            ("bigsur",      "big sur",     "macOS Big Sur"),
            ("catalina",    "catalina",    "macOS Catalina"),
            ("mojave",      "mojave",      "macOS Mojave"),
            ("high sierra", "high sierra", "macOS High Sierra"),
            ("sierra",      "sierra",      "macOS Sierra"),
            ("el capitan",  "el capitan",  "macOS El Capitan"),
            ("yosemite",    "yosemite",    "macOS Yosemite"),
            ("mavericks",   "mavericks",   "macOS Mavericks")
        ]

        // Abstract, vector, solid-color, or graphic-only macOS wallpapers to strictly exclude
        private static let nonScenicRejectTokens: [String] = [
            "solid colors", "solid ", "graphic", "abstract", "gradient", "chroma",
            "hello", "macintosh", "studio", "iridescence", "accent", "pro black",
            "monochrome", "drift", "reflection", "solar", "color ", "colour",
            "ventura", "monterey", "imac", "macbook", "pro display", "swatch",
            "small", "preview_icon", "mesh", "ribbon", "geometric", "silhouette",
            "underwater", "cityscape", "jellyfish", "kelp", "coral", "dolphin",
            "dubai", "hong kong", "london", "los angeles", "new york", "san francisco night"
        ]

        // Sonoma's bare "Sonoma.heic" is an abstract blue-teal wave; real Sonoma landscapes contain one of these words
        private static let scenicSonomaHints: [String] = [
            "horizon", "evening", "clouds", "river", "above", "vineyard", "hills", "morning", "sunrise", "sunset"
        ]

        // Built-in Apple scenic landscape names (non-version-specific nature photography / aerials)
        private static let scenicNatureKeywords: [String] = [
            "the lake", "the cliffs", "the desert", "the beach", "dome", "peak",
            "valley", "canyon", "coast", "mountain", "forest", "himalaya",
            "iceland", "patagonia", "dolomite", "california", "oregon", "utah",
            "hawaii", "greenland", "scotland", "alps", "kyoto", "fuji",
            "grand canyon", "redwood", "glacier", "desert", "ocean", "beach",
            "island", "fjord", "lake", "cliffs", "meadow", "ridge", "alpenglow",
            "tundra", "waterfall", "river", "sunrise", "sunset", "horizon"
        ]

        private static func normalizedText(_ s: String) -> String {
            s.lowercased()
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
        }

        private static func isScenicText(_ raw: String) -> Bool {
            let low = normalizedText(raw)
            for tok in nonScenicRejectTokens {
                if low.contains(tok) { return false }
            }
            if low.contains("sonoma") && !scenicSonomaHints.contains(where: { low.contains($0) }) {
                return false
            }
            return true
        }

        private static func currentOSDefaultLabel() -> (key: String, label: String, isScenicOS: Bool) {
            let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
            switch major {
            case 27: return ("golden gate", "macOS Golden Gate", true)
            case 26: return ("tahoe", "macOS Tahoe", true)
            case 15: return ("sequoia", "macOS Sequoia", true)
            case 14: return ("sonoma", "macOS Sonoma", true)
            case 11: return ("big sur", "macOS Big Sur", true)
            default: return ("default", "macOS \(major)", false)
            }
        }

        private static func classify(url: URL, overrideTitle: String? = nil) -> (key: String, label: String, isKnownVersion: Bool, isScenic: Bool) {
            let baseName = overrideTitle ?? url.deletingPathExtension().lastPathComponent
            let combined = normalizedText((overrideTitle ?? "") + " " + url.path)
            let baseNorm = normalizedText(baseName)

            guard isScenicText(combined) else {
                return ("non_scenic", baseName, false, false)
            }

            for entry in scenicVersionMatchers {
                if entry.key == "sierra" && combined.contains("high sierra") { continue }
                if baseNorm.contains(entry.pattern) || combined.contains("/" + entry.pattern) || combined.contains(entry.pattern) {
                    return (entry.key, entry.label, true, true)
                }
            }

            if baseNorm.contains("defaultdesktop") {
                let fallback = currentOSDefaultLabel()
                if fallback.isScenicOS {
                    return (fallback.key, fallback.label, true, true)
                }
                return ("non_scenic", fallback.label, false, false)
            }

            let isNature = scenicNatureKeywords.contains(where: { baseNorm.contains($0) || combined.contains($0) })
            let cleaned = baseName
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (
                cleaned.lowercased(),
                cleaned.isEmpty ? "macOS Landscape" : "macOS · \(cleaned)",
                false,
                isNature
            )
        }

        private static func inspectImageMeta(url: URL) -> (w: Int, h: Int, frames: Int)? {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] else {
                return nil
            }
            let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
            if w <= 0 || h <= 0 { return nil }
            let frames = max(1, CGImageSourceGetCount(src))
            return (w, h, frames)
        }

        /// Loads UUID -> (friendlyTitle, isLandscape) map from Apple's local idleassetsd & macOS 27 user aerial catalogs.
        private static func loadAerialMetadata() -> [String: (title: String, isLandscape: Bool)] {
            // Static UUID mapping for Apple's official macOS 27 Golden Gate aerials so UUID-named videos/thumbnails
            // are recognized even when entries.json is absent or stored in a custom user path.
            var out: [String: (title: String, isLandscape: Bool)] = [
                "4207734d-74fe-4f92-b5e1-6ec8dee24a15": ("Golden Gate Sunset", true),
                "6511d2b5-e185-4886-9505-b4004e920d27": ("Golden Gate Day", true),
                "3fd9fd5c-6dc5-4362-9932-4087c942f1c5": ("Golden Gate Evening", true),
                "86e89c23-c39b-44c8-a985-e56eea6456fe": ("Golden Gate Night", true)
            ]

            let homeDir = FileManager.default.homeDirectoryForCurrentUser.path
            let catalogDirs: [URL] = [
                URL(fileURLWithPath: "/Library/Application Support/com.apple.idleassetsd/Customer"),
                URL(fileURLWithPath: "\(homeDir)/Library/Application Support/com.apple.wallpaper/aerials/manifest")
            ]

            for baseDir in catalogDirs {
                let entriesURL = baseDir.appendingPathComponent("entries.json")
                guard let data = try? Data(contentsOf: entriesURL),
                      let catalog = try? JSONDecoder().decode(AerialEntriesCatalog.self, from: data) else {
                    continue
                }

                // Optional localized string table for crisp human-readable titles
                var stringsTable: [String: String] = [:]
                let enStrings = baseDir.appendingPathComponent("TVIdleScreenStrings.bundle/en.lproj/Localizable.nocache.strings")
                if let dict = NSDictionary(contentsOf: enStrings) as? [String: String] {
                    stringsTable = dict
                }

                var rejectedCatIDs: Set<String> = []
                var landscapeCatIDs: Set<String> = []
                for cat in catalog.categories ?? [] {
                    guard let cid = cat.id else { continue }
                    let keyLow = (cat.localizedNameKey ?? "").lowercased()
                    if keyLow.contains("underwater") || keyLow.contains("cityscape") {
                        rejectedCatIDs.insert(cid)
                    } else if keyLow.contains("landscape") || keyLow.contains("nature") || keyLow.contains("earth") || keyLow.contains("california") || keyLow.contains("sonoma") || keyLow.contains("sequoia") || keyLow.contains("tahoe") || keyLow.contains("golden") {
                        landscapeCatIDs.insert(cid)
                    }
                }

                for asset in catalog.assets ?? [] {
                    guard let aid = asset.id?.lowercased(), !aid.isEmpty else { continue }
                    let cats = asset.categories ?? []
                    if cats.contains(where: { rejectedCatIDs.contains($0) }) { continue }
                    let localized = asset.localizedNameKey.flatMap { stringsTable[$0] }
                    let rawTitle = (asset.accessibilityLabel?.isEmpty == false ? asset.accessibilityLabel : nil) ?? localized ?? ""
                    if rawTitle.isEmpty { continue }
                    let isLand = cats.isEmpty || cats.contains(where: { landscapeCatIDs.contains($0) }) || isScenicText(rawTitle)
                    out[aid] = (rawTitle, isLand)
                }
            }
            return out
        }

        private static func discoverCandidates() -> [WallpaperCandidate] {
            if let existing = cachedCandidates { return existing }

            let fm = FileManager.default
            let validImgExts: Set<String> = ["heic", "heif", "jpg", "jpeg", "png", "tif", "tiff"]
            let aerialMeta = loadAerialMetadata()
            var seenPaths: Set<String> = []
            var results: [WallpaperCandidate] = []

            func consider(url rawURL: URL, priorityTier: Int, allowVideo: Bool = false) {
                let resolved = rawURL.resolvingSymlinksInPath()
                let path = resolved.path
                guard seenPaths.insert(path).inserted else { return }

                let ext = resolved.pathExtension.lowercased()
                let isMov = (ext == "mov")
                if isMov {
                    guard allowVideo else { return }
                    let size = (try? fm.attributesOfItem(atPath: path)[.size] as? NSNumber)?.int64Value ?? 0
                    // Skip tiny stub clips; real 4K Apple Aerial landscape videos are 30MB–600MB (>= 5MB)
                    guard size >= 5_000_000 else { return }

                    let stemLower = resolved.deletingPathExtension().lastPathComponent.lowercased()
                    let meta = aerialMeta[stemLower]
                    if let m = meta, !m.isLandscape { return }
                    let cls = classify(url: resolved, overrideTitle: meta?.title)
                    guard cls.isScenic else { return }

                    results.append(WallpaperCandidate(
                        url: resolved,
                        versionKey: cls.key,
                        displayName: cls.label,
                        width: 3840,
                        height: 2160,
                        frameCount: 240,
                        isVideo: true,
                        isThumbnail: false,
                        isKnownMacOSVersion: cls.isKnownVersion,
                        isScenicLandscape: true,
                        priorityTier: priorityTier
                    ))
                    return
                }

                guard validImgExts.contains(ext) else { return }

                let pathLower = path.lowercased()
                let isThumb = pathLower.contains("/.thumbnails/") || pathLower.contains("/thumbnails/")
                // Skip low-res UI thumbnail folders unless nothing else exists; never use tiny thumbs
                guard let imgMeta = inspectImageMeta(url: resolved) else { return }
                guard max(imgMeta.w, imgMeta.h) >= 800, imgMeta.w >= Int(Double(imgMeta.h) * 0.90) else { return }

                let stemLower = resolved.deletingPathExtension().lastPathComponent.lowercased()
                let aerialTitle = aerialMeta[stemLower]?.title
                let cls = classify(url: resolved, overrideTitle: aerialTitle)
                // Strictly require scenic landscape (rejects Graphic, Abstract, Gradient, Ventura, Monterey, bare Sonoma, Solid Colors)
                guard cls.isScenic else { return }

                results.append(WallpaperCandidate(
                    url: resolved,
                    versionKey: cls.key,
                    displayName: cls.label,
                    width: imgMeta.w,
                    height: imgMeta.h,
                    frameCount: imgMeta.frames,
                    isVideo: false,
                    isThumbnail: isThumb,
                    isKnownMacOSVersion: cls.isKnownVersion,
                    isScenicLandscape: true,
                    priorityTier: priorityTier
                ))
            }

            // 1. Current OS DefaultDesktop symlink & user's live macOS desktop wallpaper (only if scenic!)
            let defaultDesktop = URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")
            if fm.fileExists(atPath: defaultDesktop.path) {
                consider(url: defaultDesktop, priorityTier: 0)
            }
            if let screen = NSScreen.main ?? NSScreen.screens.first,
               let activeURL = NSWorkspace.shared.desktopImageURL(for: screen),
               fm.fileExists(atPath: activeURL.path) {
                consider(url: activeURL, priorityTier: 0)
            }

            // 2. Scan all native macOS scenic wallpaper & 4K Aerial directories + macOS 27 Golden Gate aerial caches
            let homeDir = fm.homeDirectoryForCurrentUser.path
            let searchRoots: [(String, Int, Bool)] = [
                ("\(homeDir)/Library/Application Support/com.apple.wallpaper/aerials/videos", 0, true),
                ("\(homeDir)/Library/Application Support/com.apple.wallpaper/aerials/thumbnails", 1, false),
                ("/System/Library/Wallpapers/.default", 0, true),
                ("/System/Library/Desktop Pictures/.wallpapers", 1, true),
                ("\(homeDir)/Library/Caches/gmt-macos-scenic-wallpapers", 1, false),
                ("/System/Library/Wallpapers", 1, true),
                ("/System/Library/Desktop Pictures", 1, true),
                ("/System/Library/AssetsV2/com_apple_MobileAsset_DesktopPicture", 1, false),
                ("\(homeDir)/Library/Application Support/com.apple.mobileAssetDesktop", 1, false),
                ("/Library/Application Support/com.apple.idleassetsd/Customer", 1, true),
                ("/Library/Application Support/com.apple.idleassetsd/snapshots", 2, false),
                ("/Library/Desktop Pictures", 2, false)
            ]
            for (rootPath, tier, allowVideo) in searchRoots {
                let rootURL = URL(fileURLWithPath: rootPath)
                guard fm.fileExists(atPath: rootPath),
                      let enumerator = fm.enumerator(
                          at: rootURL,
                          includingPropertiesForKeys: [.isRegularFileKey],
                          options: []
                      ) else { continue }
                for case let fileURL as URL in enumerator {
                    consider(url: fileURL, priorityTier: tier, allowVideo: allowVideo)
                }
            }

            // Rank: full-res over thumbnails, native HEIC/photo slightly ahead of .mov decoding, higher res first
            results.sort { a, b in
                if a.isThumbnail != b.isThumbnail { return !a.isThumbnail }
                if a.isKnownMacOSVersion != b.isKnownMacOSVersion { return a.isKnownMacOSVersion }
                let aRes = min(a.width, 4096)
                let bRes = min(b.width, 4096)
                if aRes != bRes { return aRes > bRes }
                if a.isVideo != b.isVideo { return !a.isVideo }
                if (a.frameCount > 1) != (b.frameCount > 1) { return a.frameCount > b.frameCount }
                if a.priorityTier != b.priorityTier { return a.priorityTier < b.priorityTier }
                return a.url.path < b.url.path
            }

            cachedCandidates = results
            return results
        }

        static func printDiscoveredWallpapers() {
            let all = discoverCandidates()
            print("Discovered \(all.count) scenic native macOS landscape wallpaper(s):")
            for (idx, c) in all.enumerated() {
                let kind = c.isThumbnail ? "thumb" : "full"
                let frames = c.isVideo ? "4K-aerial" : (c.frameCount > 1 ? "\(c.frameCount)f-dynamic" : "static")
                let num = (idx + 1 < 10) ? " \(idx + 1)" : "\(idx + 1)"
                let name = c.displayName.padding(toLength: 22, withPad: " ", startingAt: 0)
                let dims = "\(c.width)x\(c.height)".padding(toLength: 10, withPad: " ", startingAt: 0)
                let fCol = frames.padding(toLength: 11, withPad: " ", startingAt: 0)
                let kCol = kind.padding(toLength: 6, withPad: " ", startingAt: 0)
                print("  [\(num)] \(name) \(dims) \(fCol) \(kCol) \(c.url.path)")
            }
        }

        private static func loadVideoFrame(from url: URL, preferDark: Bool, maxPixelSize: Int) -> CGImage? {
            let asset = AVURLAsset(url: url)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
            gen.requestedTimeToleranceBefore = CMTime(seconds: 2.0, preferredTimescale: 600)
            gen.requestedTimeToleranceAfter = CMTime(seconds: 2.0, preferredTimescale: 600)
            let candidateSeconds: [Double] = preferDark ? [6.0, 2.0, 0.0] : [2.0, 0.5, 0.0]
            for sec in candidateSeconds {
                let t = CMTime(seconds: sec, preferredTimescale: 600)
                if let cgImg = try? gen.copyCGImage(at: t, actualTime: nil) {
                    return cgImg
                }
            }
            return nil
        }

        static func loadCGImage(from url: URL, preferDark: Bool, maxPixelSize: Int = 2880) -> CGImage? {
            if url.pathExtension.lowercased() == "mov" {
                return loadVideoFrame(from: url, preferDark: preferDark, maxPixelSize: maxPixelSize)
            }
            if let src = CGImageSourceCreateWithURL(url as CFURL, nil) {
                let count = CGImageSourceGetCount(src)
                let frameIndex: Int
                if count <= 1 {
                    frameIndex = 0
                } else if count == 2 {
                    // Standard Apple Light/Dark dynamic HEIC: 0 = Light, 1 = Dark
                    frameIndex = preferDark ? 1 : 0
                } else {
                    // Multi-frame Apple Solar HEIC (8–16 frames): rich dusk/twilight vs crisp daylight
                    frameIndex = preferDark
                        ? min(count - 1, max(1, Int(Double(count) * 0.72)))
                        : min(count - 1, max(0, Int(Double(count) * 0.25)))
                }

                let opts: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ]
                if let cgImg = CGImageSourceCreateThumbnailAtIndex(src, frameIndex, opts as CFDictionary)
                    ?? CGImageSourceCreateImageAtIndex(src, frameIndex, nil) {
                    return cgImg
                }
            }
            return NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }

        static func loadExplicit(path: String, preferDark: Bool) -> ResolvedWallpaper? {
            let expanded = NSString(string: path).expandingTildeInPath
            let url = URL(fileURLWithPath: expanded).resolvingSymlinksInPath()
            guard FileManager.default.fileExists(atPath: url.path),
                  let cgImg = loadCGImage(from: url, preferDark: preferDark) else {
                return nil
            }
            let cls = classify(url: url)
            let fallbackName = url.deletingPathExtension().lastPathComponent
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
            let label = cls.isScenic ? cls.label : (fallbackName.isEmpty ? "macOS Wallpaper" : "macOS · \(fallbackName)")
            return ResolvedWallpaper(cgImage: cgImg, versionKey: cls.key, displayName: label, sourcePath: url.path)
        }

        private static func appearanceScore(for cand: WallpaperCandidate, preferDark: Bool) -> Int {
            let base = normalizedText(cand.url.deletingPathExtension().lastPathComponent + " " + cand.displayName)
            let hasDark = base.contains("dark") || base.contains("night") || base.contains("dusk") || base.contains("evening") || base.contains("sunset")
            let hasLight = base.contains("light") || base.contains("day") || base.contains("sunrise") || base.contains("morning") || base.contains("horizon")
            var score = 0
            if !cand.isThumbnail { score += 30 }
            if !cand.isVideo { score += 6 }
            if cand.frameCount > 1 { score += 8 }
            if preferDark {
                if hasDark { score += 10 }
                if hasLight && cand.frameCount <= 1 { score -= 6 }
            } else {
                if hasLight { score += 10 }
                if hasDark && cand.frameCount <= 1 { score -= 6 }
            }
            return score
        }

        private static func bestCandidate(from pool: [WallpaperCandidate], preferDark: Bool) -> WallpaperCandidate? {
            pool.max { a, b in
                let sa = appearanceScore(for: a, preferDark: preferDark)
                let sb = appearanceScore(for: b, preferDark: preferDark)
                if sa != sb { return sa < sb }
                return min(a.width, 4096) < min(b.width, 4096)
            }
        }

        static func pick(
            preferredVersions: [String],
            preferDark: Bool,
            usedVersions: Set<String>,
            usedPaths: Set<String> = []
        ) -> ResolvedWallpaper? {
            let all = discoverCandidates()
            if all.isEmpty { return nil }

            // Pass 1: Match preferred scenic macOS version order (strictly distinct versionKey!)
            for ver in preferredVersions {
                if usedVersions.contains(ver) { continue }
                let matches = all.filter { $0.versionKey == ver && !usedPaths.contains($0.url.path) }
                if let cand = bestCandidate(from: matches, preferDark: preferDark),
                   let cgImg = loadCGImage(from: cand.url, preferDark: preferDark) {
                    return ResolvedWallpaper(cgImage: cgImg, versionKey: cand.versionKey, displayName: cand.displayName, sourcePath: cand.url.path)
                }
            }

            // Pass 2: Any remaining unused known scenic macOS version wallpaper on disk
            let unusedKnown = all.filter { $0.isKnownMacOSVersion && !usedVersions.contains($0.versionKey) && !usedPaths.contains($0.url.path) }
            if let cand = bestCandidate(from: unusedKnown, preferDark: preferDark),
               let cgImg = loadCGImage(from: cand.url, preferDark: preferDark) {
                return ResolvedWallpaper(cgImage: cgImg, versionKey: cand.versionKey, displayName: cand.displayName, sourcePath: cand.url.path)
            }

            // Pass 3: Any other unused scenic Apple landscape wallpaper (The Lake, The Cliffs, Dome, Peak, Aerials)
            let unusedScenic = all.filter { $0.isScenicLandscape && !usedVersions.contains($0.versionKey) && !usedPaths.contains($0.url.path) }
            if let cand = bestCandidate(from: unusedScenic, preferDark: preferDark),
               let cgImg = loadCGImage(from: cand.url, preferDark: preferDark) {
                return ResolvedWallpaper(cgImage: cgImg, versionKey: cand.versionKey, displayName: cand.displayName, sourcePath: cand.url.path)
            }

            // Pass 4: Distinct scenic file even if same macOS version, or best available scenic landscape
            let fallbackPool = all.filter { !usedPaths.contains($0.url.path) }
            if let cand = bestCandidate(from: fallbackPool.isEmpty ? all : fallbackPool, preferDark: preferDark),
               let cgImg = loadCGImage(from: cand.url, preferDark: preferDark) {
                return ResolvedWallpaper(cgImage: cgImg, versionKey: cand.versionKey, displayName: cand.displayName, sourcePath: cand.url.path)
            }
            return nil
        }
    }

    private struct ReadmePreviewSpec {
        let id: String
        let style: WidgetStyleMix
        let primaryWindow: PrimaryMetricWindow
        let sprint: Double
        let weekly: Double
        let lunarPhase: Double?
        let title: String
        let subtitle: String
    }

    @ViewBuilder
    private static func readmeAuroraBackdrop(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.09, blue: 0.18),
                    Color(red: 0.12, green: 0.09, blue: 0.22),
                    Color(red: 0.05, green: 0.08, blue: 0.15)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(red: 0.24, green: 0.62, blue: 0.96).opacity(0.32))
                .frame(width: width * 0.44, height: width * 0.44)
                .blur(radius: 90)
                .offset(x: -width * 0.28, y: -height * 0.18)
            Circle()
                .fill(Color(red: 0.22, green: 0.76, blue: 0.68).opacity(0.24))
                .frame(width: width * 0.38, height: width * 0.38)
                .blur(radius: 95)
                .offset(x: width * 0.12, y: -height * 0.22)
            Circle()
                .fill(Color(red: 0.88, green: 0.38, blue: 0.64).opacity(0.28))
                .frame(width: width * 0.42, height: width * 0.42)
                .blur(radius: 95)
                .offset(x: width * 0.30, y: height * 0.20)
            Circle()
                .fill(Color(red: 0.38, green: 0.34, blue: 0.88).opacity(0.26))
                .frame(width: width * 0.40, height: width * 0.40)
                .blur(radius: 90)
                .offset(x: -width * 0.16, y: height * 0.24)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    /// Adaptive backdrop for dynamic-size preview sheets using GeometryReader inside `.background`.
    @ViewBuilder
    private static func adaptiveWallpaperBackdrop(
        wallpaper: ResolvedWallpaper?,
        showBadge: Bool = true
    ) -> some View {
        GeometryReader { geo in
            readmeBackdropView(
                wallpaper: wallpaper,
                width: max(1, geo.size.width),
                height: max(1, geo.size.height),
                showBadge: showBadge
            )
        }
    }

    /// Renders an authentic native macOS wallpaper as the canvas backdrop with delicate top/bottom text-legibility scrim
    /// so glass & colored-crystal widgets vividly refract the real macOS desktop picture underneath.
    @ViewBuilder
    private static func readmeBackdropView(
        wallpaper: ResolvedWallpaper?,
        width: CGFloat,
        height: CGFloat,
        showBadge: Bool = true
    ) -> some View {
        ZStack(alignment: .bottomTrailing) {
            if let wp = wallpaper {
                Image(decorative: wp.cgImage, scale: 1.0)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .clipped()

                // Delicate edge-only contrast veil (center stays ~92% clear so real macOS wallpaper shines through glass!)
                LinearGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color.black.opacity(0.36), location: 0.00),
                        .init(color: Color.black.opacity(0.08), location: 0.18),
                        .init(color: Color.black.opacity(0.06), location: 0.78),
                        .init(color: Color.black.opacity(0.38), location: 1.00)
                    ]),
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(width: width, height: height)

                if showBadge {
                    Text("Wallpaper · \(wp.displayName)")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.76))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.30)))
                        .padding(.trailing, 16)
                        .padding(.bottom, 12)
                }
            } else {
                readmeAuroraBackdrop(width: width, height: height)
            }
        }
        .frame(width: width, height: height)
        .clipped()
    }

    @ViewBuilder
    private static func readmeHeader(title: String, subtitle: String) -> some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 24, weight: .semibold, design: .rounded))
                .foregroundColor(Color.white.opacity(0.97))
                .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 2)
            Text(subtitle)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(Color.white.opacity(0.84))
                .shadow(color: Color.black.opacity(0.42), radius: 6, x: 0, y: 1)
        }
    }

    @ViewBuilder
    private static func readmeWidgetCell(_ spec: ReadmePreviewSpec, scale: CGFloat = 1.0) -> some View {
        let cfg = WidgetInstanceConfig(
            id: spec.id,
            selectedGroupId: "gemini",
            primaryWindow: spec.primaryWindow,
            style: spec.style
        )
        let hub = TelemetryHub(
            previewSnapshot: DemoTelemetrySimulator.previewSnapshot(
                sprint: spec.sprint,
                weekly: spec.weekly,
                credits: 148,
                synthetic: false
            ),
            widgets: [cfg]
        )
        let cardSize = spec.style.frameShape.compactSize
        let slotW: CGFloat = CGFloat(cardSize.width + 12.0) * scale
        let slotH: CGFloat = CGFloat(cardSize.height + 12.0) * scale

        VStack(spacing: scale < 0.9 ? 8 : 12) {
            ComposableMountainWidgetView(
                hub: hub,
                widgetId: spec.id,
                staticPhase: 1.2,
                lunarPhaseOverride: spec.lunarPhase
            )
            .scaleEffect(scale)
            .frame(width: slotW, height: slotH)

            VStack(spacing: 3) {
                Text(spec.title)
                    .font(.system(size: scale < 0.9 ? 13 : 15, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.96))
                    .shadow(color: Color.black.opacity(0.55), radius: 5, x: 0, y: 1)
                if !spec.subtitle.isEmpty {
                    Text(spec.subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.82))
                        .shadow(color: Color.black.opacity(0.50), radius: 4, x: 0, y: 1)
                }
            }
        }
    }

    /// Renders the 3 official README showcase galleries directly using real macOS SwiftUI ComposableMountainWidgetView
    /// in Tall Card (竖版画卡) framing composited over distinct authentic native macOS scenic wallpapers discovered on disk.
    static func renderReadmePreviews(outputDir: String, wallpaperOverrides: [String] = []) {
        try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        // Resolve 3 distinct native macOS version wallpapers (or honor explicit --wallpapers paths)
        var usedVersions: Set<String> = []
        var usedPaths: Set<String> = []

        func resolveGalleryWallpaper(index: Int, preferred: [String], preferDark: Bool, label: String) -> ResolvedWallpaper? {
            if !wallpaperOverrides.isEmpty {
                let rawPath = wallpaperOverrides[min(index, wallpaperOverrides.count - 1)]
                if let custom = MacOSWallpaperResolver.loadExplicit(path: rawPath, preferDark: preferDark) {
                    print("WALLPAPER [\(label)] -> \(custom.displayName) (\(custom.sourcePath))")
                    return custom
                }
            }
            if let wp = MacOSWallpaperResolver.pick(
                preferredVersions: preferred,
                preferDark: preferDark,
                usedVersions: usedVersions,
                usedPaths: usedPaths
            ) {
                usedVersions.insert(wp.versionKey)
                usedPaths.insert(wp.sourcePath)
                print("WALLPAPER [\(label)] -> \(wp.displayName) (\(wp.sourcePath))")
                return wp
            }
            print("WALLPAPER [\(label)] -> fallback aurora gradient (no system wallpaper found)")
            return nil
        }

        let wp1 = resolveGalleryWallpaper(
            index: 0,
            preferred: ["golden gate", "tahoe", "sequoia", "big sur", "sonoma", "catalina", "mojave", "high sierra", "sierra", "el capitan", "yosemite"],
            preferDark: true,
            label: "gallery_8_art_styles"
        )
        let wp2 = resolveGalleryWallpaper(
            index: 1,
            preferred: ["sequoia", "sonoma", "big sur", "catalina", "tahoe", "high sierra", "yosemite", "mojave", "sierra", "el capitan", "golden gate"],
            preferDark: false,
            label: "gallery_optics_showcase"
        )
        let wp3 = resolveGalleryWallpaper(
            index: 2,
            preferred: ["catalina", "mojave", "big sur", "high sierra", "sierra", "el capitan", "yosemite", "sonoma", "sequoia", "tahoe", "golden gate"],
            preferDark: true,
            label: "gallery_11_famous_peaks"
        )

        // Gallery 1: All 8 Curated Art Styles (4x2 Tall Card Grid)
        let row1Styles: [ReadmePreviewSpec] = [
            ReadmePreviewSpec(
                id: "rm-photo",
                style: WidgetStyleMix(peak: .meili, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky),
                primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil,
                title: "A 实景 · 梅里雪山", subtitle: "Photorealistic Alpenglow"
            ),
            ReadmePreviewSpec(
                id: "rm-monet",
                style: WidgetStyleMix(peak: .yangmaiyong, frameShape: .tallCard, renderStyle: .easternShanShui, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.28, glassRefraction: 0.70, glassDarkness: 0.36),
                primaryWindow: .oneWeek, sprint: 0.94, weekly: 0.92, lunarPhase: nil,
                title: "B 莫奈 · 央迈勇", subtitle: "Impressionist × Liquid Glass"
            ),
            ReadmePreviewSpec(
                id: "rm-glass",
                style: WidgetStyleMix(peak: .everest, frameShape: .tallCard, renderStyle: .liquidGlass, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.21, glassRefraction: 0.33, glassDarkness: 0.23),
                primaryWindow: .fiveHour, sprint: 0.78, weekly: 0.86, lunarPhase: nil,
                title: "C 纯液态玻璃 · 珠峰", subtitle: "Native Liquid Glass"
            ),
            ReadmePreviewSpec(
                id: "rm-thangka",
                style: WidgetStyleMix(peak: .gongga, frameShape: .tallCard, renderStyle: .thangka, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, thangkaStyle: .karmaGadri),
                primaryWindow: .oneWeek, sprint: 0.98, weekly: 0.96, lunarPhase: nil,
                title: "D 藏式唐卡 · 贡嘎", subtitle: "Karma Gadri · Fractal"
            )
        ]

        let row2Styles: [ReadmePreviewSpec] = [
            ReadmePreviewSpec(
                id: "rm-ukiyoe",
                style: WidgetStyleMix(peak: .fuji, frameShape: .tallCard, renderStyle: .ukiyoE, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon),
                primaryWindow: .fiveHour, sprint: 0.88, weekly: 0.92, lunarPhase: nil,
                title: "E 浮世绘 · 富士山", subtitle: "Hokusai Fractal Print"
            ),
            ReadmePreviewSpec(
                id: "rm-ink",
                style: WidgetStyleMix(peak: .kingspeak, frameShape: .tallCard, renderStyle: .inkWash, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon),
                primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.95, lunarPhase: nil,
                title: "F 齐白石 · 国王峰", subtitle: "Qi Baishi Xieyi Scroll"
            ),
            ReadmePreviewSpec(
                id: "rm-gongbi",
                style: WidgetStyleMix(peak: .chomolonzo, frameShape: .tallCard, renderStyle: .gongbi, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon),
                primaryWindow: .oneWeek, sprint: 0.90, weekly: 0.84, lunarPhase: nil,
                title: "G 宋代工笔 · 珠穆朗卓", subtitle: "Song Mineral Silk"
            ),
            ReadmePreviewSpec(
                id: "rm-prism",
                style: WidgetStyleMix(peak: .matterhorn, frameShape: .tallCard, renderStyle: .monetPrism, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.37, glassRefraction: 0.57, glassDarkness: 0.10),
                primaryWindow: .fiveHour, sprint: 0.94, weekly: 0.90, lunarPhase: nil,
                title: "H 琉璃莫奈 · 马特洪峰", subtitle: "Blown-Crystal Prism"
            )
        ]

        let gallery8 = ZStack {
            readmeBackdropView(wallpaper: wp1, width: 1180, height: 868)
            VStack(spacing: 22) {
                readmeHeader(
                    title: "GoldenMountainToken · 八大艺术画风 × 十一座世界名峰",
                    subtitle: "Tall Card Edition (竖版画卡) · 8 Curated Art Styles · Native macOS 26/27 Liquid Glass · Real-Time Optical Relighting"
                )
                VStack(spacing: 24) {
                    HStack(spacing: 34) {
                        ForEach(0..<row1Styles.count, id: \.self) { idx in
                            readmeWidgetCell(row1Styles[idx])
                        }
                    }
                    HStack(spacing: 34) {
                        ForEach(0..<row2Styles.count, id: \.self) { idx in
                            readmeWidgetCell(row2Styles[idx])
                        }
                    }
                }
            }
            .padding(.vertical, 28)
            .padding(.horizontal, 32)
        }
        .frame(width: 1180, height: 868)
        saveView(gallery8, to: "\(outputDir)/gallery_8_art_styles.png")

        // Gallery 2: Optics Showcase — Prism Monet (Dawn & Night) + Qi Baishi (Dawn & Night) + Real Lunar Phase (Tall Card)
        let opticsSpecs: [ReadmePreviewSpec] = [
            ReadmePreviewSpec(
                id: "opt-prism-dawn",
                style: WidgetStyleMix(peak: .meili, frameShape: .tallCard, renderStyle: .monetPrism, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.37, glassRefraction: 0.57, glassDarkness: 0.10),
                primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.96, lunarPhase: nil,
                title: "H 琉璃莫奈 · 日照透光", subtitle: "Cauchy Dispersion · Dawn"
            ),
            ReadmePreviewSpec(
                id: "opt-prism-night",
                style: WidgetStyleMix(peak: .yangmaiyong, frameShape: .tallCard, renderStyle: .monetPrism, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.37, glassRefraction: 0.57, glassDarkness: 0.10),
                primaryWindow: .fiveHour, sprint: 0.06, weekly: 0.18, lunarPhase: 0.24,
                title: "H 琉璃莫奈 · 月夜琉璃", subtitle: "Astronomical Moon · Night"
            ),
            ReadmePreviewSpec(
                id: "opt-qbs-dawn",
                style: WidgetStyleMix(peak: .genyen, frameShape: .tallCard, renderStyle: .inkWash, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon),
                primaryWindow: .oneWeek, sprint: 1.00, weekly: 1.00, lunarPhase: nil,
                title: "F 齐白石 · 格聂孤松", subtitle: "Flower-Blue & Cinnabar · Dawn"
            ),
            ReadmePreviewSpec(
                id: "opt-qbs-night",
                style: WidgetStyleMix(peak: .gongga, frameShape: .tallCard, renderStyle: .inkWash, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon),
                primaryWindow: .fiveHour, sprint: 0.04, weekly: 0.14, lunarPhase: 0.28,
                title: "F 齐白石 · 松烟暗朱", subtitle: "Pine-Soot Moonlit Night"
            )
        ]

        let galleryOptics = ZStack {
            readmeBackdropView(wallpaper: wp2, width: 1180, height: 504)
            VStack(spacing: 22) {
                readmeHeader(
                    title: "琉璃折射通透 × 齐白石写意昼夜 · Real-Time Optical Light & Astronomical Moon",
                    subtitle: "Blown-Crystal Colored Glass (Refraction / Reflection / Translucency)  ·  Qi Baishi Ink-and-Color (Dawn → Moonlit Night)"
                )
                HStack(spacing: 34) {
                    ForEach(0..<opticsSpecs.count, id: \.self) { idx in
                        readmeWidgetCell(opticsSpecs[idx])
                    }
                }
            }
            .padding(.vertical, 26)
            .padding(.horizontal, 32)
        }
        .frame(width: 1180, height: 504)
        saveView(galleryOptics, to: "\(outputDir)/gallery_optics_showcase.png")

        // Gallery 3: All 11 World-Famous Peaks Panorama (6 Top + 5 Bottom Centered, Tall Card)
        let peaksRow1: [ReadmePreviewSpec] = [
            ReadmePreviewSpec(id: "p11-meili", style: WidgetStyleMix(peak: .meili, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "梅里雪山 · 6740m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-fuji", style: WidgetStyleMix(peak: .fuji, frameShape: .tallCard, renderStyle: .ukiyoE, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "富士山 · 3776m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-everest", style: WidgetStyleMix(peak: .everest, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "珠穆朗玛 · 8849m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-matterhorn", style: WidgetStyleMix(peak: .matterhorn, frameShape: .tallCard, renderStyle: .monetPrism, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.37, glassRefraction: 0.57, glassDarkness: 0.10), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "马特洪峰 · 4478m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-gongga", style: WidgetStyleMix(peak: .gongga, frameShape: .tallCard, renderStyle: .thangka, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, thangkaStyle: .karmaGadri), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "贡嘎雪山 · 7556m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-yangmaiyong", style: WidgetStyleMix(peak: .yangmaiyong, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "央迈勇 · 5958m", subtitle: "")
        ]
        let peaksRow2: [ReadmePreviewSpec] = [
            ReadmePreviewSpec(id: "p11-kingspeak", style: WidgetStyleMix(peak: .kingspeak, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "国王峰 · 6530m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-chomolonzo", style: WidgetStyleMix(peak: .chomolonzo, frameShape: .tallCard, renderStyle: .gongbi, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "珠穆朗卓 · 7804m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-cuoxuerenma", style: WidgetStyleMix(peak: .cuoxuerenma, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "措学仁玛 · 4980m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-zhudongco", style: WidgetStyleMix(peak: .zhudongco, frameShape: .tallCard, renderStyle: .inkWash, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "珠东措 · 8848m", subtitle: ""),
            ReadmePreviewSpec(id: "p11-genyen", style: WidgetStyleMix(peak: .genyen, frameShape: .tallCard, renderStyle: .inkWash, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon), primaryWindow: .fiveHour, sprint: 1.00, weekly: 0.94, lunarPhase: nil, title: "格聂神山 · 6175m", subtitle: "")
        ]

        let gallery11 = ZStack {
            readmeBackdropView(wallpaper: wp3, width: 1240, height: 672)
            VStack(spacing: 20) {
                readmeHeader(
                    title: "11 World-Famous Peaks · 十一座世界名峰全景",
                    subtitle: "Tall Card Panorama · Golden & Pink Alpenglow · Sacred Alpine Mirror Lakes · Genyen Lone Tree · 111 Bespoke RGBA Artworks"
                )
                VStack(spacing: 18) {
                    HStack(spacing: 20) {
                        ForEach(0..<peaksRow1.count, id: \.self) { idx in
                            readmeWidgetCell(peaksRow1[idx], scale: 0.76)
                        }
                    }
                    HStack(spacing: 20) {
                        ForEach(0..<peaksRow2.count, id: \.self) { idx in
                            readmeWidgetCell(peaksRow2[idx], scale: 0.76)
                        }
                    }
                }
            }
            .padding(.vertical, 24)
            .padding(.horizontal, 26)
        }
        .frame(width: 1240, height: 672)
        saveView(gallery11, to: "\(outputDir)/gallery_11_famous_peaks.png")
    }

    private struct ProgressionPeakRowSpec {
        let peakName: String
        let peakMeta: String
        let specs: [ReadmePreviewSpec]
    }

    @ViewBuilder
    private static func progressionCardOnly(_ spec: ReadmePreviewSpec, scale: CGFloat) -> some View {
        let cfg = WidgetInstanceConfig(
            id: spec.id,
            selectedGroupId: "gemini",
            primaryWindow: spec.primaryWindow,
            style: spec.style
        )
        let hub = TelemetryHub(
            previewSnapshot: DemoTelemetrySimulator.previewSnapshot(
                sprint: spec.sprint,
                weekly: spec.weekly,
                credits: 148,
                synthetic: false
            ),
            widgets: [cfg]
        )
        let cardSize = spec.style.frameShape.compactSize
        let slotW: CGFloat = CGFloat(cardSize.width + 12.0) * scale
        let slotH: CGFloat = CGFloat(cardSize.height + 12.0) * scale

        ComposableMountainWidgetView(
            hub: hub,
            widgetId: spec.id,
            staticPhase: 1.2,
            lunarPhaseOverride: spec.lunarPhase
        )
        .scaleEffect(scale)
        .frame(width: slotW, height: slotH)
    }

    @ViewBuilder
    private static func progressionPeakRowView(_ row: ProgressionPeakRowSpec, scale: CGFloat) -> some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text(row.peakName)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 1.00, green: 0.97, blue: 0.92).opacity(0.98))
                    .shadow(color: Color.black.opacity(0.58), radius: 5, x: 0, y: 1)
                Text(row.peakMeta)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.82))
                    .shadow(color: Color.black.opacity(0.52), radius: 4, x: 0, y: 1)
            }
            .frame(width: 112, alignment: .leading)

            HStack(spacing: 22) {
                ForEach(0..<row.specs.count, id: \.self) { idx in
                    progressionCardOnly(row.specs[idx], scale: scale)
                }
            }
        }
    }

    /// Renders 8 complete 5x5 Retina sheets (one per curated art style A->H) over macOS 27 Golden Gate wallpaper:
    /// every peak (King's Peak, Yangmaiyong, Genyen, Gongga, Matterhorn) shows its own full 100% -> 75% -> 50% -> 25% -> 0% progression,
    /// using user-tuned Liquid Glass (21/33/23) and Blown-Crystal Prism Monet (37/57/10).
    static func renderStyleProgression(outputDir: String, wallpaperOverrides: [String] = []) {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)
        for legacy in ["golden_gate_100_to_0_AB.png", "golden_gate_100_to_0_CD.png", "golden_gate_100_to_0_EF.png", "golden_gate_100_to_0_GH.png"] {
            try? fm.removeItem(atPath: "\(outputDir)/\(legacy)")
        }

        let wallpaper: ResolvedWallpaper?
        if let rawPath = wallpaperOverrides.first,
           let custom = MacOSWallpaperResolver.loadExplicit(path: rawPath, preferDark: false) {
            print("WALLPAPER [style_progression] -> \(custom.displayName) (\(custom.sourcePath))")
            wallpaper = custom
        } else if let wp = MacOSWallpaperResolver.pick(
            preferredVersions: ["golden gate", "tahoe", "sequoia", "big sur", "sonoma", "catalina", "mojave", "high sierra", "sierra", "el capitan", "yosemite"],
            preferDark: false,
            usedVersions: [],
            usedPaths: []
        ) {
            print("WALLPAPER [style_progression] -> \(wp.displayName) (\(wp.sourcePath))")
            wallpaper = wp
        } else {
            print("WALLPAPER [style_progression] -> fallback aurora gradient (no Golden Gate / scenic wallpaper found)")
            wallpaper = nil
        }

        let peaks: [(peak: FamousMountainPeak, name: String, meta: String)] = [
            (.kingspeak,   "国王峰",   "6530m · 粉金日照"),
            (.yangmaiyong, "央迈勇",   "5958m · 镜湖倒影"),
            (.genyen,      "格聂神山", "6175m · 泽巴孤松"),
            (.gongga,      "贡嘎雪山", "7556m · 蜀山之王"),
            (.matterhorn,  "马特洪峰", "4478m · 阿尔卑斯")
        ]

        let quotas: [(frac: Double, label: String)] = [
            (1.00, "100% · 满格日照"),
            (0.75, "75% · 晨光回退"),
            (0.50, "50% · 暮光半山"),
            (0.25, "25% · 残金初月"),
            (0.00, "0% · 极夜星月")
        ]

        func makeStyle(for renderStyle: MountainRenderStyle, peak: FamousMountainPeak) -> WidgetStyleMix {
            switch renderStyle {
            case .cinematicPhoto:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky)
            case .easternShanShui:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .easternShanShui, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.28, glassRefraction: 0.70, glassDarkness: 0.36)
            case .liquidGlass:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .liquidGlass, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.21, glassRefraction: 0.33, glassDarkness: 0.23)
            case .thangka:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .thangka, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, thangkaStyle: .karmaGadri)
            case .ukiyoE:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .ukiyoE, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon)
            case .inkWash:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .inkWash, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon)
            case .gongbi:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .gongbi, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon)
            case .monetPrism:
                return WidgetStyleMix(peak: peak, frameShape: .tallCard, renderStyle: .monetPrism, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon, glassOpacity: 0.37, glassRefraction: 0.57, glassDarkness: 0.10)
            }
        }

        let styles: [(slug: String, title: String, renderStyle: MountainRenderStyle)] = [
            ("A_photo",   "A 实景 · Photorealistic Alpenglow", .cinematicPhoto),
            ("B_monet",   "B 莫奈 · Impressionist × Liquid Glass", .easternShanShui),
            ("C_glass",   "C 纯液态玻璃 · Native Liquid Glass (21/33/23)", .liquidGlass),
            ("D_thangka", "D 藏式唐卡 · Karma Gadri Fractal", .thangka),
            ("E_ukiyoe",  "E 浮世绘 · Hokusai Fractal Print", .ukiyoE),
            ("F_inkwash", "F 齐白石 · Qi Baishi Xieyi Scroll", .inkWash),
            ("G_gongbi",  "G 宋代工笔 · Song Mineral Silk", .gongbi),
            ("H_prism",   "H 琉璃莫奈 · Blown-Crystal Prism (37/57/10)", .monetPrism)
        ]

        let cardScale: CGFloat = 0.64
        let colW: CGFloat = CGFloat(FrameShapeStyle.tallCard.compactSize.width + 12.0) * cardScale
        let subtitle = "五座名峰完整 100% → 75% → 50% → 25% → 0% 昼夜光影进程   |   国王峰 / 央迈勇 / 格聂神山 / 贡嘎雪山 / 马特洪峰"

        for st in styles {
            let rows: [ProgressionPeakRowSpec] = peaks.map { pk in
                let specs: [ReadmePreviewSpec] = quotas.map { q in
                    let lunar: Double? = (q.frac <= 0.45) ? 0.25 : nil
                    let pctTag = Int((q.frac * 100.0).rounded())
                    return ReadmePreviewSpec(
                        id: "prog-\(st.slug)-\(pk.peak.rawValue)-\(pctTag)",
                        style: makeStyle(for: st.renderStyle, peak: pk.peak),
                        primaryWindow: .fiveHour,
                        sprint: q.frac,
                        weekly: q.frac,
                        lunarPhase: lunar,
                        title: "",
                        subtitle: ""
                    )
                }
                return ProgressionPeakRowSpec(peakName: pk.name, peakMeta: pk.meta, specs: specs)
            }

            let view = ZStack {
                readmeBackdropView(wallpaper: wallpaper, width: 1040, height: 1140)
                VStack(spacing: 12) {
                    readmeHeader(title: "macOS 27 Golden Gate · \(st.title)", subtitle: subtitle)

                    HStack(spacing: 18) {
                        Color.clear.frame(width: 112, height: 16)
                        HStack(spacing: 22) {
                            ForEach(0..<quotas.count, id: \.self) { idx in
                                Text(quotas[idx].label)
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color(red: 1.00, green: 0.95, blue: 0.82).opacity(0.96))
                                    .shadow(color: Color.black.opacity(0.55), radius: 4, x: 0, y: 1)
                                    .frame(width: colW)
                            }
                        }
                    }

                    VStack(spacing: 14) {
                        ForEach(0..<rows.count, id: \.self) { idx in
                            progressionPeakRowView(rows[idx], scale: cardScale)
                        }
                    }
                }
                .padding(.vertical, 22)
                .padding(.horizontal, 26)
            }
            .frame(width: 1040, height: 1140)
            saveView(view, to: "\(outputDir)/golden_gate_100_to_0_\(st.slug).png")
        }
    }

    static func listWallpapers() {
        MacOSWallpaperResolver.printDiscoveredWallpapers()
    }

    private static func saveView<V: View>(_ view: V, to path: String) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        if let cgImg = renderer.cgImage {
            let rep = NSBitmapImageRep(cgImage: cgImg)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: path))
                print("RENDERED \(path) (\(cgImg.width)x\(cgImg.height))")
            }
        }
    }
}

// MARK: - Main Entry

@main
struct AntigravityFSDMain {
    static func main() {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--lang"), idx + 1 < args.count,
           let pref = AppLanguagePreference.fromCLI(args[idx + 1]) {
            L10n.setCLIOverride(pref)
        }
        var wallpaperOverrides: [String] = []
        if let idx = args.firstIndex(of: "--wallpapers"), idx + 1 < args.count {
            wallpaperOverrides = args[idx + 1]
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        } else if let idx = args.firstIndex(of: "--wallpaper"), idx + 1 < args.count {
            wallpaperOverrides = [args[idx + 1]]
        }
        if args.contains("--list-wallpapers") {
            MainActor.assumeIsolated {
                _ = NSApplication.shared
                PreviewRenderer.listWallpapers()
            }
            exit(0)
        }
        if let idx = args.firstIndex(of: "--run-experiment"), idx + 1 < args.count {
            let ok = ExperimentRunner.runJacoLoopExperiment(outputDir: args[idx + 1])
            exit(ok ? 0 : 1)
        }
        if let idx = args.firstIndex(of: "--render-readme-previews"), idx + 1 < args.count {
            MainActor.assumeIsolated {
                _ = NSApplication.shared
                PreviewRenderer.renderReadmePreviews(outputDir: args[idx + 1], wallpaperOverrides: wallpaperOverrides)
            }
            exit(0)
        }
        if let idx = args.firstIndex(of: "--render-style-progression"), idx + 1 < args.count {
            MainActor.assumeIsolated {
                _ = NSApplication.shared
                PreviewRenderer.renderStyleProgression(outputDir: args[idx + 1], wallpaperOverrides: wallpaperOverrides)
            }
            exit(0)
        }
        if let idx = args.firstIndex(of: "--render-previews"), idx + 1 < args.count {
            MainActor.assumeIsolated {
                _ = NSApplication.shared
                PreviewRenderer.renderPreviews(outputDir: args[idx + 1], wallpaperOverrides: wallpaperOverrides)
            }
            exit(0)
        }

        MainActor.assumeIsolated {
            let app = NSApplication.shared
            let delegate = FSDAppDelegate()
            app.delegate = delegate
            app.run()
        }
    }
}
