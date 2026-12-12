import Foundation

// MARK: - Local JSONL Telemetry Logger (No HTTP / No Port Listening)

final class EventLogger {
    private let filePath: String
    private let queue = DispatchQueue(label: "com.antigravity.fsddial.logger", qos: .utility)
    private let encoder: JSONEncoder
    private var droppedRecords: Int = 0
    private var writtenRecords: Int = 0
    private let maxBufferedLines = 50
    private var buffer: [Data] = []

    init(filePath: String = DialPaths.defaultEventsLogPath) {
        self.filePath = filePath
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        self.encoder = enc
        let dir = (filePath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    }

    func append(_ record: TelemetryEventRecord, immediateFlush: Bool = false) {
        queue.sync {
            do {
                var data = try encoder.encode(record)
                data.append(0x0A) // newline
                buffer.append(data)
                if immediateFlush || buffer.count >= maxBufferedLines {
                    flushLocked()
                }
            } catch {
                droppedRecords += 1
            }
        }
    }

    func flush() {
        queue.sync {
            flushLocked()
        }
    }

    func stats() -> (written: Int, dropped: Int) {
        queue.sync { (writtenRecords, droppedRecords) }
    }

    private func flushLocked() {
        guard !buffer.isEmpty else { return }
        let fm = FileManager.default
        if !fm.fileExists(atPath: filePath) {
            fm.createFile(atPath: filePath, contents: nil)
        }
        guard let handle = FileHandle(forWritingAtPath: filePath) else {
            droppedRecords += buffer.count
            buffer.removeAll()
            return
        }
        defer { try? handle.close() }
        do {
            try handle.seekToEnd()
            for line in buffer {
                try handle.write(contentsOf: line)
                writtenRecords += 1
            }
            try handle.synchronize()
            buffer.removeAll()
        } catch {
            droppedRecords += buffer.count
            buffer.removeAll()
        }
    }

    /// Jaco-Loop H04 write/flush/read smoke test
    static func runSmokeTest(path: String) -> (passed: Bool, detail: String) {
        let fm = FileManager.default
        try? fm.removeItem(atPath: path)
        let logger = EventLogger(filePath: path)
        let probe = TelemetryEventRecord(
            runId: "smoke-test",
            configId: "smoke-config",
            sampleOrEventId: 1,
            monotonicTimeSeconds: 0.0,
            wallTimestampISO8601: ISO8601DateFormatter().string(from: Date()),
            inputRaw: ["sprint_fraction": 0.84],
            features: ["ema_sprint": 0.84],
            stateBefore: FSDDriveState.signalLost.rawValue,
            decision: "SMOKE_WRITE",
            decisionReason: "logger_write_flush_read_verification",
            stateAfter: FSDDriveState.engagedOptimal.rawValue,
            output: ["displayed_sprint": 0.84],
            validity: EventValidity(valid: true, reason: "smoke_ok"),
            optionalUserLabel: "smoke_probe"
        )
        logger.append(probe, immediateFlush: true)
        guard let content = try? String(contentsOfFile: path, encoding: .utf8),
              let firstLine = content.split(separator: "\n").first,
              let lineData = firstLine.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(TelemetryEventRecord.self, from: lineData),
              decoded.runId == "smoke-test",
              decoded.validity.valid else {
            return (false, "Failed to read back valid JSONL record at \(path)")
        }
        return (true, "Verified write/flush/read JSONL at \(path) (\(lineData.count) bytes)")
    }
}

// MARK: - Cybernetic State Estimator & Control Loop (Pure Logic, UI-Decoupled)

final class CyberneticQuotaController {
    private(set) var config: DialConfig
    private(set) var currentState: FSDDriveState = .signalLost
    private var emaSprint: Double?
    private var emaWeekly: Double?
    private var emaBurnPerHour: Double = 0.0
    private var lastValidSample: (t: Double, sprint: Double)?
    private var sampleCounter: Int = 0
    private let runId: String
    private var logger: EventLogger?
    private let isoFormatter = ISO8601DateFormatter()

    init(config: DialConfig, runId: String = "live-\(Int(Date().timeIntervalSince1970))", logger: EventLogger? = nil) {
        self.config = config
        self.runId = runId
        self.logger = logger
    }

    func updateConfig(_ newConfig: DialConfig) {
        self.config = newConfig
    }

    func reset() {
        currentState = .signalLost
        emaSprint = nil
        emaWeekly = nil
        emaBurnPerHour = 0.0
        lastValidSample = nil
    }

    /// Processes a raw QuotaSnapshot at monotonicTime and returns filtered TelemetryOutput + event log
    func step(snapshot: QuotaSnapshot, monotonicTime: Double, now: Date = Date()) -> TelemetryOutput {
        sampleCounter += 1
        let stateBefore = currentState

        // 1. Validity & staleness check (preserve invalid/missing states, NEVER fabricate values!)
        let ageSeconds = now.timeIntervalSince(snapshot.timestamp)
        let isStale = !snapshot.isSynthetic && (ageSeconds > config.staleThresholdSeconds)
        let selectedGroup = selectGroup(from: snapshot)

        guard snapshot.valid, let group = selectedGroup, !isStale else {
            let reason: String
            if !snapshot.valid {
                reason = snapshot.invalidReason ?? "invalid_snapshot"
            } else if selectedGroup == nil {
                reason = "no_model_groups"
            } else {
                reason = "stale_snapshot_\(Int(ageSeconds))s"
            }
            currentState = .signalLost
            let out = TelemetryOutput(
                displayedSprintFraction: emaSprint ?? 0.0,
                displayedWeeklyFraction: emaWeekly ?? 0.0,
                rawSprintFraction: 0.0,
                rawWeeklyFraction: 0.0,
                burnRatePerHour: 0.0,
                estimatedMinutesToEmpty: nil,
                steeringCurvature: 0.0,
                driveState: .signalLost,
                isStale: true,
                isSynthetic: snapshot.isSynthetic
            )
            logEvent(
                monotonicTime: monotonicTime,
                rawSprint: -1,
                rawWeekly: -1,
                out: out,
                stateBefore: stateBefore,
                decision: "SIGNAL_LOST",
                reason: reason,
                valid: false
            )
            return out
        }

        let rawSprint = group.sprintFraction
        let rawWeekly = group.weeklyFraction

        // 2. Burn rate estimator (Δfraction / Δhours)
        var instantBurnPerHour = 0.0
        if let prev = lastValidSample {
            let dt = monotonicTime - prev.t
            if dt > 0.25 {
                let delta = prev.sprint - rawSprint // positive when consuming
                // Ignore large upward jumps caused by window reset
                if delta >= -0.05 {
                    instantBurnPerHour = (delta / dt) * 3600.0
                }
            }
        }
        lastValidSample = (monotonicTime, rawSprint)

        // 3. Baseline vs Candidate control law (H05: OFF truly preserves baseline!)
        let displayedSprint: Double
        let displayedWeekly: Double
        let burnRate: Double
        let nextState: FSDDriveState
        let decisionReason: String

        switch config.filterMode {
        case .baselineRaw:
            // Baseline: direct unsmoothed passthrough, sharp thresholds without hysteresis
            displayedSprint = rawSprint
            displayedWeekly = rawWeekly
            burnRate = max(0, instantBurnPerHour)
            let bottleneck = min(rawSprint, rawWeekly)
            nextState = classifySharp(fraction: bottleneck)
            decisionReason = "baseline_sharp_threshold"

        case .fsdCybernetic:
            // Candidate v2 (Asymmetric Safety-First "快刹慢松"):
            // - Genuine drops (>3%) or window resets (>15% up) snap immediately (zero lag!)
            // - Micro-oscillations (<=3%) are EMA-damped to prevent jitter
            // - Downward alert escalation checks raw bottleneck directly (zero alert lag);
            //   upward recovery requires clearing threshold + hysteresisBand (zero false flips).
            let alpha = min(max(config.emaAlpha, 0.05), 1.0)
            if let prevS = emaSprint, let prevW = emaWeekly {
                let sDelta = rawSprint - prevS
                let wDelta = rawWeekly - prevW
                let sSnap = (sDelta < -0.03) || (sDelta > 0.15)
                let wSnap = (wDelta < -0.03) || (wDelta > 0.15)
                displayedSprint = sSnap ? rawSprint : (alpha * rawSprint + (1.0 - alpha) * prevS)
                displayedWeekly = wSnap ? rawWeekly : (alpha * rawWeekly + (1.0 - alpha) * prevW)
            } else {
                displayedSprint = rawSprint
                displayedWeekly = rawWeekly
            }
            emaSprint = displayedSprint
            emaWeekly = displayedWeekly

            // Clamp extreme micro-noise on burn rate
            let clampedBurn = min(max(instantBurnPerHour, -2.0), 4.0)
            emaBurnPerHour = 0.25 * clampedBurn + 0.75 * emaBurnPerHour
            burnRate = max(0.0, emaBurnPerHour)

            let rawBottleneck = min(rawSprint, rawWeekly)
            let smoothBottleneck = min(displayedSprint, displayedWeekly)
            let (classified, reason) = classifyWithHysteresis(
                rawFraction: rawBottleneck,
                smoothFraction: smoothBottleneck,
                previous: currentState
            )
            nextState = classified
            decisionReason = reason
        }

        currentState = nextState

        let etaMinutes: Double?
        if burnRate > 0.01 {
            etaMinutes = (displayedSprint / burnRate) * 60.0
        } else {
            etaMinutes = nil
        }

        // Subtle visual curvature proportional to burn velocity (capped for calmness)
        let curvature = min(max(burnRate * 0.45, -0.35), 0.55)

        let out = TelemetryOutput(
            displayedSprintFraction: displayedSprint,
            displayedWeeklyFraction: displayedWeekly,
            rawSprintFraction: rawSprint,
            rawWeeklyFraction: rawWeekly,
            burnRatePerHour: burnRate,
            estimatedMinutesToEmpty: etaMinutes,
            steeringCurvature: curvature,
            driveState: nextState,
            isStale: false,
            isSynthetic: snapshot.isSynthetic
        )

        logEvent(
            monotonicTime: monotonicTime,
            rawSprint: rawSprint,
            rawWeekly: rawWeekly,
            out: out,
            stateBefore: stateBefore,
            decision: nextState == stateBefore ? "HOLD" : "TRANSITION",
            reason: decisionReason,
            valid: true
        )
        return out
    }

    private func selectGroup(from snapshot: QuotaSnapshot) -> ModelQuotaGroup? {
        if let exact = snapshot.groups.first(where: { $0.id == config.selectedGroupId }) {
            return exact
        }
        return snapshot.groups.first
    }

    private func classifySharp(fraction: Double) -> FSDDriveState {
        if fraction < config.criticalThreshold { return .criticalDisengage }
        if fraction < config.warnThreshold { return .takeoverWarning }
        if fraction < config.moderateThreshold { return .cruisingModerate }
        return .engagedOptimal
    }

    private func classifyWithHysteresis(rawFraction: Double, smoothFraction: Double, previous: FSDDriveState) -> (FSDDriveState, String) {
        let h = config.hysteresisBand
        // Entering a worse state uses rawFraction immediately (safety-first, zero lag on alerts!)
        // Recovering to a calmer state requires smoothFraction clearing threshold + hysteresisBand (eliminates flicker!)
        switch previous {
        case .signalLost:
            return (classifySharp(fraction: rawFraction), "initial_lock")

        case .criticalDisengage:
            if smoothFraction < config.criticalThreshold + h {
                return (.criticalDisengage, "hysteresis_hold_critical")
            }
            return (classifySharp(fraction: smoothFraction), "recovered_from_critical")

        case .takeoverWarning:
            if rawFraction < config.criticalThreshold {
                return (.criticalDisengage, "escalate_to_critical")
            }
            if smoothFraction < config.warnThreshold + h {
                return (.takeoverWarning, "hysteresis_hold_warning")
            }
            return (classifySharp(fraction: smoothFraction), "recovered_from_warning")

        case .cruisingModerate:
            if rawFraction < config.criticalThreshold {
                return (.criticalDisengage, "escalate_to_critical")
            }
            if rawFraction < config.warnThreshold {
                return (.takeoverWarning, "escalate_to_warning")
            }
            if smoothFraction < config.moderateThreshold + h {
                return (.cruisingModerate, "hysteresis_hold_moderate")
            }
            return (.engagedOptimal, "recovered_to_optimal")

        case .engagedOptimal:
            if rawFraction < config.criticalThreshold {
                return (.criticalDisengage, "escalate_to_critical")
            }
            if rawFraction < config.warnThreshold {
                return (.takeoverWarning, "escalate_to_warning")
            }
            if rawFraction < config.moderateThreshold {
                return (.cruisingModerate, "step_down_moderate")
            }
            return (.engagedOptimal, "steady_optimal")
        }
    }

    private func logEvent(
        monotonicTime: Double,
        rawSprint: Double,
        rawWeekly: Double,
        out: TelemetryOutput,
        stateBefore: FSDDriveState,
        decision: String,
        reason: String,
        valid: Bool
    ) {
        guard config.loggingEnabled, let logger = logger else { return }
        let rec = TelemetryEventRecord(
            runId: runId,
            configId: config.configId,
            sampleOrEventId: sampleCounter,
            monotonicTimeSeconds: (monotonicTime * 1000).rounded() / 1000,
            wallTimestampISO8601: isoFormatter.string(from: Date()),
            inputRaw: ["sprint_fraction": rawSprint, "weekly_fraction": rawWeekly],
            features: ["burn_rate_per_hour": out.burnRatePerHour, "curvature": out.steeringCurvature],
            stateBefore: stateBefore.rawValue,
            decision: decision,
            decisionReason: reason,
            stateAfter: out.driveState.rawValue,
            output: [
                "displayed_sprint": out.displayedSprintFraction,
                "displayed_weekly": out.displayedWeeklyFraction
            ],
            validity: EventValidity(valid: valid, reason: valid ? "ok" : reason),
            optionalUserLabel: out.isSynthetic ? "synthetic" : "live"
        )
        logger.append(rec)
    }
}

// MARK: - Demo Telemetry Generator (Clearly Labeled Synthetic)

final class DemoTelemetrySimulator {
    private var tick: Int = 0
    private var geminiSprint: Double = 0.84
    private var geminiWeekly: Double = 0.72
    private var flashSprint: Double = 0.96
    private var flashWeekly: Double = 0.91
    private var thirdPartySprint: Double = 0.34
    private var thirdPartyWeekly: Double = 0.68
    private var credits: Double = 148.0

    func nextSnapshot(now: Date = Date()) -> QuotaSnapshot {
        tick += 1
        // Gentle realistic agentic drain with periodic reset
        let wave = sin(Double(tick) * 0.25) * 0.004
        geminiSprint -= (0.006 + max(0, wave))
        geminiWeekly -= 0.0012
        thirdPartySprint -= 0.008
        flashSprint -= 0.002

        if geminiSprint < 0.04 {
            geminiSprint = 0.98
            geminiWeekly = max(0.35, geminiWeekly)
        }
        if thirdPartySprint < 0.05 {
            thirdPartySprint = 0.92
        }
        if flashSprint < 0.20 {
            flashSprint = 1.0
        }
        if geminiSprint < 0.15 {
            credits = max(0, credits - 1.5)
        }

        let groups = [
            ModelQuotaGroup(
                id: "gemini",
                displayName: "Gemini Frontier",
                shortCode: "GEMINI",
                sprintBucket: QuotaBucket(
                    id: "gemini-5h",
                    windowLabel: "5h",
                    remainingFraction: max(0, min(1, geminiSprint)),
                    resetTime: now.addingTimeInterval(3 * 3600 + 14 * 60 - Double(tick * 2)),
                    resetInSeconds: nil,
                    descriptionText: "5h rolling agentic sprint capacity",
                    disabled: false
                ),
                weeklyBucket: QuotaBucket(
                    id: "gemini-7d",
                    windowLabel: "7d",
                    remainingFraction: max(0, min(1, geminiWeekly)),
                    resetTime: now.addingTimeInterval(4 * 86400 + 11 * 3600),
                    resetInSeconds: nil,
                    descriptionText: "7d baseline weekly pool",
                    disabled: false
                )
            ),
            ModelQuotaGroup(
                id: "gemini_flash",
                displayName: "Gemini Flash",
                shortCode: "FLASH",
                sprintBucket: QuotaBucket(
                    id: "flash-5h",
                    windowLabel: "5h",
                    remainingFraction: max(0, min(1, flashSprint)),
                    resetTime: now.addingTimeInterval(4 * 3600 + 42 * 60),
                    resetInSeconds: nil,
                    descriptionText: "Fast tool & lightweight loop pool",
                    disabled: false
                ),
                weeklyBucket: QuotaBucket(
                    id: "flash-7d",
                    windowLabel: "7d",
                    remainingFraction: max(0, min(1, flashWeekly)),
                    resetTime: now.addingTimeInterval(5 * 86400 + 6 * 3600),
                    resetInSeconds: nil,
                    descriptionText: nil,
                    disabled: false
                )
            ),
            ModelQuotaGroup(
                id: "3p",
                displayName: "Claude & GPT (3P)",
                shortCode: "3P·CLAUDE",
                sprintBucket: QuotaBucket(
                    id: "3p-5h",
                    windowLabel: "5h",
                    remainingFraction: max(0, min(1, thirdPartySprint)),
                    resetTime: now.addingTimeInterval(1 * 3600 + 48 * 60),
                    resetInSeconds: nil,
                    descriptionText: "Third-party frontier model pool",
                    disabled: false
                ),
                weeklyBucket: QuotaBucket(
                    id: "3p-7d",
                    windowLabel: "7d",
                    remainingFraction: max(0, min(1, thirdPartyWeekly)),
                    resetTime: now.addingTimeInterval(3 * 86400 + 19 * 3600),
                    resetInSeconds: nil,
                    descriptionText: nil,
                    disabled: false
                )
            )
        ]

        return QuotaSnapshot(
            timestamp: now,
            sourceLabel: "demo_simulation",
            isSynthetic: true,
            planTier: "Google AI Ultra · SIM",
            aiCreditsRemaining: credits,
            useG1Credits: true,
            groups: groups,
            parseSchema: "demo_simulator",
            valid: true,
            invalidReason: nil
        )
    }

    static func previewSnapshot(sprint: Double, weekly: Double, credits: Double, synthetic: Bool = false) -> QuotaSnapshot {
        let now = Date()
        return QuotaSnapshot(
            timestamp: now,
            sourceLabel: synthetic ? "demo_simulation" : "live_file",
            isSynthetic: synthetic,
            planTier: "Google AI Ultra",
            aiCreditsRemaining: credits,
            useG1Credits: true,
            groups: [
                ModelQuotaGroup(
                    id: "gemini",
                    displayName: "Gemini Frontier",
                    shortCode: "GEMINI",
                    sprintBucket: QuotaBucket(
                        id: "gemini-5h",
                        windowLabel: "5h",
                        remainingFraction: sprint,
                        resetTime: now.addingTimeInterval(3 * 3600 + 14 * 60),
                        resetInSeconds: nil,
                        descriptionText: nil,
                        disabled: false
                    ),
                    weeklyBucket: QuotaBucket(
                        id: "gemini-7d",
                        windowLabel: "7d",
                        remainingFraction: weekly,
                        resetTime: now.addingTimeInterval(4 * 86400 + 11 * 3600),
                        resetInSeconds: nil,
                        descriptionText: nil,
                        disabled: false
                    )
                ),
                ModelQuotaGroup(
                    id: "gemini_flash",
                    displayName: "Gemini Flash",
                    shortCode: "FLASH",
                    sprintBucket: QuotaBucket(
                        id: "flash-5h",
                        windowLabel: "5h",
                        remainingFraction: 0.96,
                        resetTime: now.addingTimeInterval(4 * 3600 + 40 * 60),
                        resetInSeconds: nil,
                        descriptionText: nil,
                        disabled: false
                    ),
                    weeklyBucket: QuotaBucket(
                        id: "flash-7d",
                        windowLabel: "7d",
                        remainingFraction: 0.92,
                        resetTime: now.addingTimeInterval(5 * 86400),
                        resetInSeconds: nil,
                        descriptionText: nil,
                        disabled: false
                    )
                ),
                ModelQuotaGroup(
                    id: "3p",
                    displayName: "Claude & GPT (3P)",
                    shortCode: "3P·CLAUDE",
                    sprintBucket: QuotaBucket(
                        id: "3p-5h",
                        windowLabel: "5h",
                        remainingFraction: 0.22,
                        resetTime: now.addingTimeInterval(1 * 3600 + 45 * 60),
                        resetInSeconds: nil,
                        descriptionText: nil,
                        disabled: false
                    ),
                    weeklyBucket: QuotaBucket(
                        id: "3p-7d",
                        windowLabel: "7d",
                        remainingFraction: 0.64,
                        resetTime: now.addingTimeInterval(3 * 86400 + 8 * 3600),
                        resetInSeconds: nil,
                        descriptionText: nil,
                        disabled: false
                    )
                )
            ],
            parseSchema: "preview",
            valid: true,
            invalidReason: nil
        )
    }
}
