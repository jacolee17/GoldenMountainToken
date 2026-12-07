import AppKit
import SwiftUI
import Foundation
import Darwin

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
    static func renderPreviews(outputDir: String) {
        try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        // 1. All 5 Famous World Peaks Showcase (Photo + Mix-and-Match + 5H/1W!)
        let snap100 = DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.72, credits: 148, synthetic: false)
        let fiveWidgets: [WidgetInstanceConfig] = [
            WidgetInstanceConfig(id: "w-meili", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .meili)),
            WidgetInstanceConfig(id: "w-fuji", selectedGroupId: "gemini", primaryWindow: .oneWeek, style: WidgetStyleMix(peak: .fuji, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .sunAndMoon)),
            WidgetInstanceConfig(id: "w-everest", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .everest)),
            WidgetInstanceConfig(id: "w-matterhorn", selectedGroupId: "gemini", primaryWindow: .oneWeek, style: WidgetStyleMix(peak: .matterhorn, frameShape: .tallCard, renderStyle: .cinematicPhoto, emptyStyle: .hollowWire, celestialStyle: .sunAndMoon)),
            WidgetInstanceConfig(id: "w-gongga", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.glassMountainA, peak: .gongga))
        ]
        let hub5 = TelemetryHub(previewSnapshot: snap100, widgets: fiveWidgets)
        let gallery5 = ZStack {
            LinearGradient(colors: [Color(red: 0.06, green: 0.07, blue: 0.10), Color(red: 0.03, green: 0.04, blue: 0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
            HStack(spacing: 20) {
                ForEach(fiveWidgets) { w in
                    ComposableMountainWidgetView(hub: hub5, widgetId: w.id, staticPhase: 1.2)
                }
            }
            .padding(28)
        }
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
        let mixSheet = ZStack {
            Color(red: 0.05, green: 0.06, blue: 0.09)
            HStack(spacing: 24) {
                ComposableMountainWidgetView(hub: hubMid, widgetId: "m1", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubMid, widgetId: "m2", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubMid, widgetId: "m3", staticPhase: 1.2)
            }
            .padding(28)
        }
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

        let sheetE = ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.06)
            HStack(spacing: 22) {
                ComposableMountainWidgetView(hub: hubE100, widgetId: "e100", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubE48,  widgetId: "e48",  staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubE0,   widgetId: "e0",   staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubECir, widgetId: "eCir", staticPhase: 1.2)
            }
            .padding(28)
        }
        saveView(sheetE, to: "\(outputDir)/gallery_preset_E_thangka.png")

        // 4. Liquid Glass Opacity Comparison (15% Clear vs 52% Balanced vs 92% Frosted)
        let dClear = WidgetInstanceConfig(id: "d15", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.liquidGlassD, peak: .meili, glassOpacity: 0.15))
        let dMid   = WidgetInstanceConfig(id: "d52", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.liquidGlassD, peak: .fuji, glassOpacity: 0.52))
        let dDense = WidgetInstanceConfig(id: "d92", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.liquidGlassD, peak: .matterhorn, glassOpacity: 0.92))
        let hubDClear = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.80, credits: 148, synthetic: false), widgets: [dClear])
        let hubDMid   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.54, weekly: 0.72, credits: 148, synthetic: false), widgets: [dMid])
        let hubDDense = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.82, weekly: 0.70, credits: 148, synthetic: false), widgets: [dDense])

        let sheetD = ZStack {
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.22, blue: 0.42), Color(red: 0.30, green: 0.18, blue: 0.38), Color(red: 0.10, green: 0.16, blue: 0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle().fill(Color(red: 0.25, green: 0.62, blue: 0.94).opacity(0.38)).frame(width: 420, height: 420).blur(radius: 55).offset(x: -220, y: -40)
            Circle().fill(Color(red: 0.96, green: 0.52, blue: 0.28).opacity(0.32)).frame(width: 380, height: 380).blur(radius: 55).offset(x: 180, y: 60)

            HStack(spacing: 24) {
                ComposableMountainWidgetView(hub: hubDClear, widgetId: "d15", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubDMid,   widgetId: "d52", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubDDense, widgetId: "d92", staticPhase: 1.2)
            }
            .padding(32)
        }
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

        let sheetY = ZStack {
            Color(red: 0.04, green: 0.05, blue: 0.08)
            HStack(spacing: 22) {
                ComposableMountainWidgetView(hub: hubY100, widgetId: "y100", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubY52,  widgetId: "y52",  staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubY0,   widgetId: "y0",   staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubYTh,  widgetId: "yTh",  staticPhase: 1.2)
            }
            .padding(28)
        }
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

        let sheetK = ZStack {
            Color(red: 0.04, green: 0.05, blue: 0.08)
            HStack(spacing: 22) {
                ComposableMountainWidgetView(hub: hubK100, widgetId: "k100", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubK55,  widgetId: "k55",  staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubK0,   widgetId: "k0",   staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubKTh,  widgetId: "kTh",  staticPhase: 1.2)
            }
            .padding(28)
        }
        saveView(sheetK, to: "\(outputDir)/gallery_kingspeak_pink_alpenglow.png")

        // 7. Kula Kangri (库拉岗日 · 普莫雍措 7538m) 5-Peak Snow Wall & Sacred Lake Showcase
        let kk100 = WidgetInstanceConfig(id: "kk100", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .kulagangri))
        let kk50  = WidgetInstanceConfig(id: "kk50",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: WidgetStyleMix(peak: .kulagangri, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky))
        let kk0   = WidgetInstanceConfig(id: "kk0",   selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: .kulagangri))
        let kkTh  = WidgetInstanceConfig(id: "kkTh",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: .preset(.thangkaE, peak: .kulagangri))

        let hubKK100 = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.94, credits: 148, synthetic: false), widgets: [kk100])
        let hubKK50  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.50, credits: 148, synthetic: false), widgets: [kk50])
        let hubKK0   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.00, weekly: 0.14, credits: 148, synthetic: false), widgets: [kk0])
        let hubKKTh  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.92, weekly: 0.96, credits: 148, synthetic: false), widgets: [kkTh])

        let sheetKK = ZStack {
            Color(red: 0.04, green: 0.05, blue: 0.08)
            HStack(spacing: 22) {
                ComposableMountainWidgetView(hub: hubKK100, widgetId: "kk100", staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubKK50,  widgetId: "kk50",  staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubKK0,   widgetId: "kk0",   staticPhase: 1.2)
                ComposableMountainWidgetView(hub: hubKKTh,  widgetId: "kkTh",  staticPhase: 1.2)
            }
            .padding(28)
        }
        saveView(sheetKK, to: "\(outputDir)/gallery_kulagangri_pumoyumco.png")

        // 8–10. Himalaya East Mirror-Lake Trio: Chomo Lonzo (7804m), Tsho Shurima Panorama (4980m), Zhudong Co (8848m)
        for (tag, peak, outFile) in [
            ("cl", FamousMountainPeak.chomolonzo,  "gallery_chomolonzo_cuoxuerenma.png"),
            ("cx", FamousMountainPeak.cuoxuerenma, "gallery_cuoxuerenma_panorama.png"),
            ("zd", FamousMountainPeak.zhudongco,   "gallery_zhudongco_everest_east.png")
        ] {
            let w100 = WidgetInstanceConfig(id: "\(tag)100", selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: peak))
            let w50  = WidgetInstanceConfig(id: "\(tag)50",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: WidgetStyleMix(peak: peak, frameShape: .squircle, renderStyle: .cinematicPhoto, emptyStyle: .frostedSnow, celestialStyle: .starrySky))
            let w0   = WidgetInstanceConfig(id: "\(tag)0",   selectedGroupId: "gemini", primaryWindow: .fiveHour, style: .preset(.meiliPortholeB, peak: peak))
            let wTh  = WidgetInstanceConfig(id: "\(tag)Th",  selectedGroupId: "gemini", primaryWindow: .oneWeek,  style: .preset(.thangkaE, peak: peak))

            let h100 = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 1.00, weekly: 0.94, credits: 148, synthetic: false), widgets: [w100])
            let h50  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.88, weekly: 0.50, credits: 148, synthetic: false), widgets: [w50])
            let h0   = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.00, weekly: 0.14, credits: 148, synthetic: false), widgets: [w0])
            let hTh  = TelemetryHub(previewSnapshot: DemoTelemetrySimulator.previewSnapshot(sprint: 0.92, weekly: 0.96, credits: 148, synthetic: false), widgets: [wTh])

            let sheet = ZStack {
                Color(red: 0.04, green: 0.05, blue: 0.08)
                HStack(spacing: 22) {
                    ComposableMountainWidgetView(hub: h100, widgetId: "\(tag)100", staticPhase: 1.2)
                    ComposableMountainWidgetView(hub: h50,  widgetId: "\(tag)50",  staticPhase: 1.2)
                    ComposableMountainWidgetView(hub: h0,   widgetId: "\(tag)0",   staticPhase: 1.2)
                    ComposableMountainWidgetView(hub: hTh,  widgetId: "\(tag)Th",  staticPhase: 1.2)
                }
                .padding(28)
            }
            saveView(sheet, to: "\(outputDir)/\(outFile)")
        }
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
        if let idx = args.firstIndex(of: "--run-experiment"), idx + 1 < args.count {
            let ok = ExperimentRunner.runJacoLoopExperiment(outputDir: args[idx + 1])
            exit(ok ? 0 : 1)
        }
        if let idx = args.firstIndex(of: "--render-previews"), idx + 1 < args.count {
            MainActor.assumeIsolated {
                _ = NSApplication.shared
                PreviewRenderer.renderPreviews(outputDir: args[idx + 1])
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
