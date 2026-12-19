package com.jacolee.goldenmountain.spatial.data

import com.jacolee.goldenmountain.spatial.model.AgentProvider
import com.jacolee.goldenmountain.spatial.model.ControlFilterMode
import com.jacolee.goldenmountain.spatial.model.DriveState
import com.jacolee.goldenmountain.spatial.model.ModelQuotaGroup
import com.jacolee.goldenmountain.spatial.model.QuotaEngineConfig
import com.jacolee.goldenmountain.spatial.model.QuotaSnapshot
import com.jacolee.goldenmountain.spatial.model.TelemetryOutput
import com.jacolee.goldenmountain.spatial.model.parseIso8601EpochSeconds
import kotlin.math.max
import kotlin.math.min

/**
 * Kotlin port of `Sources/QuotaEngine.swift` asymmetric damping controller ("快刹慢松"):
 * - Genuine quota drops (>3%) or window resets (>15% up) snap immediately (zero alert lag).
 * - Micro-oscillations (<=3%) are EMA-damped to prevent visual jitter on the snowline.
 * - Downward state escalations react to raw fraction; upward recovery must clear threshold + hysteresisBand.
 * - Each provider group carries its own `updatedAt`, so one idle agent never puts other peaks to sleep.
 */
class QuotaEngine(
    private var config: QuotaEngineConfig = QuotaEngineConfig()
) {
    private var emaSprint: Double? = null
    private var emaWeekly: Double? = null
    private var emaBurnPerHour: Double = 0.0
    private var lastValidSample: Pair<Double, Double>? = null
    private var currentState: DriveState = DriveState.FULL_SUN

    fun updateConfig(newConfig: QuotaEngineConfig) {
        config = newConfig
    }

    fun reset() {
        emaSprint = null
        emaWeekly = null
        emaBurnPerHour = 0.0
        lastValidSample = null
        currentState = DriveState.FULL_SUN
    }

    fun step(
        snapshot: QuotaSnapshot,
        provider: AgentProvider,
        monotonicTimeSeconds: Double,
        nowEpochSeconds: Double = System.currentTimeMillis() / 1000.0
    ): TelemetryOutput {
        val group = selectGroup(snapshot, provider)
        val referenceIso = group?.updatedAt ?: snapshot.timestamp
        val refEpoch = if (referenceIso.isNotBlank()) parseIso8601EpochSeconds(referenceIso) else null
        val ageSeconds = if (refEpoch != null) max(0.0, nowEpochSeconds - refEpoch) else 0.0
        val isStale = !snapshot.isSynthetic && refEpoch != null && ageSeconds > config.staleThresholdSeconds

        if (!snapshot.valid || group == null || isStale) {
            val reason = when {
                !snapshot.valid -> snapshot.invalidReason ?: "invalid_snapshot"
                group == null -> "no_matching_group_${provider.id}"
                else -> "stale_snapshot_${ageSeconds.toInt()}s"
            }
            currentState = DriveState.SIGNAL_LOST
            return TelemetryOutput(
                displayedSprintFraction = emaSprint ?: 0.0,
                displayedWeeklyFraction = emaWeekly ?: 0.0,
                rawSprintFraction = 0.0,
                rawWeeklyFraction = 0.0,
                burnRatePerHour = 0.0,
                estimatedMinutesToEmpty = null,
                driveState = DriveState.SIGNAL_LOST,
                isStale = true,
                isSynthetic = snapshot.isSynthetic,
                decisionReason = reason,
                group = group
            )
        }

        val rawSprint = group.sprintFraction
        val rawWeekly = group.weeklyFraction

        var instantBurnPerHour = 0.0
        lastValidSample?.let { (prevT, prevSprint) ->
            val dt = monotonicTimeSeconds - prevT
            if (dt > 0.25) {
                val delta = prevSprint - rawSprint
                if (delta >= -0.05) {
                    instantBurnPerHour = (delta / dt) * 3600.0
                }
            }
        }
        lastValidSample = monotonicTimeSeconds to rawSprint

        val displayedSprint: Double
        val displayedWeekly: Double
        val burnRate: Double
        val nextState: DriveState
        val reason: String

        when (config.filterMode) {
            ControlFilterMode.BASELINE_RAW -> {
                displayedSprint = rawSprint
                displayedWeekly = rawWeekly
                burnRate = max(0.0, instantBurnPerHour)
                nextState = classifySharp(min(rawSprint, rawWeekly))
                reason = "baseline_sharp_threshold"
            }

            ControlFilterMode.FSD_CYBERNETIC -> {
                val alpha = min(max(config.emaAlpha, 0.05), 1.0)
                val prevS = emaSprint
                val prevW = emaWeekly
                if (prevS != null && prevW != null) {
                    val sDelta = rawSprint - prevS
                    val wDelta = rawWeekly - prevW
                    val sSnap = (sDelta < -0.03) || (sDelta > 0.15)
                    val wSnap = (wDelta < -0.03) || (wDelta > 0.15)
                    displayedSprint = if (sSnap) rawSprint else alpha * rawSprint + (1.0 - alpha) * prevS
                    displayedWeekly = if (wSnap) rawWeekly else alpha * rawWeekly + (1.0 - alpha) * prevW
                } else {
                    displayedSprint = rawSprint
                    displayedWeekly = rawWeekly
                }
                emaSprint = displayedSprint
                emaWeekly = displayedWeekly

                val clampedBurn = min(max(instantBurnPerHour, -2.0), 4.0)
                emaBurnPerHour = 0.25 * clampedBurn + 0.75 * emaBurnPerHour
                burnRate = max(0.0, emaBurnPerHour)

                val rawBottleneck = min(rawSprint, rawWeekly)
                val smoothBottleneck = min(displayedSprint, displayedWeekly)
                val (classified, why) = classifyWithHysteresis(rawBottleneck, smoothBottleneck, currentState)
                nextState = classified
                reason = why
            }
        }

        currentState = nextState
        val etaMinutes = if (burnRate > 0.01) (displayedSprint / burnRate) * 60.0 else null

        return TelemetryOutput(
            displayedSprintFraction = displayedSprint,
            displayedWeeklyFraction = displayedWeekly,
            rawSprintFraction = rawSprint,
            rawWeeklyFraction = rawWeekly,
            burnRatePerHour = burnRate,
            estimatedMinutesToEmpty = etaMinutes,
            driveState = nextState,
            isStale = false,
            isSynthetic = snapshot.isSynthetic,
            decisionReason = reason,
            group = group
        )
    }

    private fun selectGroup(snapshot: QuotaSnapshot, provider: AgentProvider): ModelQuotaGroup? {
        return snapshot.groups.firstOrNull { provider.matches(it) } ?: snapshot.groups.firstOrNull()
    }

    private fun classifySharp(fraction: Double): DriveState = when {
        fraction <= config.criticalThreshold -> DriveState.CRITICAL
        fraction <= config.warnThreshold -> DriveState.WARNING
        fraction <= config.moderateThreshold -> DriveState.MODERATE
        fraction >= 0.85 -> DriveState.FULL_SUN
        else -> DriveState.CRUISE
    }

    private fun classifyWithHysteresis(
        rawFraction: Double,
        smoothFraction: Double,
        previous: DriveState
    ): Pair<DriveState, String> {
        val rawState = classifySharp(rawFraction)
        val band = config.hysteresisBand

        // Downward escalation is immediate (zero brake lag)
        if (severity(rawState) > severity(previous)) {
            return rawState to "fast_brake_raw_${rawState.id}"
        }

        // Upward recovery uses smoothed value + hysteresis margin to stop flickering
        val candidate = when (previous) {
            DriveState.CRITICAL -> when {
                smoothFraction > config.moderateThreshold + band -> DriveState.CRUISE
                smoothFraction > config.warnThreshold + band -> DriveState.MODERATE
                smoothFraction > config.criticalThreshold + band -> DriveState.WARNING
                else -> DriveState.CRITICAL
            }
            DriveState.WARNING -> when {
                smoothFraction > config.moderateThreshold + band -> DriveState.CRUISE
                smoothFraction > config.warnThreshold + band -> DriveState.MODERATE
                else -> DriveState.WARNING
            }
            DriveState.MODERATE -> when {
                smoothFraction >= 0.85 + band -> DriveState.FULL_SUN
                smoothFraction > config.moderateThreshold + band -> DriveState.CRUISE
                else -> DriveState.MODERATE
            }
            DriveState.CRUISE -> if (smoothFraction >= 0.85 + band) DriveState.FULL_SUN else DriveState.CRUISE
            DriveState.FULL_SUN -> DriveState.FULL_SUN
            DriveState.SIGNAL_LOST -> rawState
        }

        return if (candidate != previous) {
            candidate to "slow_release_${candidate.id}"
        } else {
            previous to "hold_hysteresis"
        }
    }

    private fun severity(state: DriveState): Int = when (state) {
        DriveState.FULL_SUN -> 0
        DriveState.CRUISE -> 1
        DriveState.MODERATE -> 2
        DriveState.WARNING -> 3
        DriveState.CRITICAL -> 4
        DriveState.SIGNAL_LOST -> 5
    }
}
