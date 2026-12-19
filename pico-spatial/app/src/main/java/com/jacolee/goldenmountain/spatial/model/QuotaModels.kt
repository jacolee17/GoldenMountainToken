package com.jacolee.goldenmountain.spatial.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlin.math.max
import kotlin.math.min

/**
 * Matches the JSON contract emitted by macOS `agent-hub-sync.py`
 * (`~/.config/agy-fsd-dial/quota_snapshot.json`) and Swift `Sources/Models.swift`.
 */
@Serializable
enum class TelemetrySourceMode(val id: String, val badgeText: String) {
    @SerialName("demo_simulation") DEMO_SIMULATION("demo_simulation", "DEMO"),
    @SerialName("lan_bridge") LAN_BRIDGE("lan_bridge", "LAN"),
    @SerialName("relay_e2ee") RELAY_E2EE("relay_e2ee", "RELAY")
}

@Serializable
enum class ControlFilterMode(val id: String) {
    @SerialName("fsd_cybernetic") FSD_CYBERNETIC("fsd_cybernetic"),
    @SerialName("baseline_raw") BASELINE_RAW("baseline_raw")
}

@Serializable
enum class DriveState(val id: String, val labelZh: String) {
    FULL_SUN("full_sun", "日照金山"),
    CRUISE("cruise", "云海巡航"),
    MODERATE("moderate", "暮色渐起"),
    WARNING("warning", "余晖告急"),
    CRITICAL("critical", "暗夜临界"),
    SIGNAL_LOST("signal_lost", "信号中断")
}

@Serializable
data class QuotaBucket(
    val bucketId: String = "",
    val window: String = "5h",
    val remainingFraction: Double = 0.0,
    val resetTime: String? = null,
    val resetInSeconds: Double? = null
) {
    val clampedFraction: Double get() = min(1.0, max(0.0, remainingFraction))

    fun formattedCountdown(nowEpochSeconds: Double = System.currentTimeMillis() / 1000.0): String {
        val secs = when {
            resetInSeconds != null -> {
                if (resetInSeconds <= 0.0 && clampedFraction >= 0.999) return "FULL"
                max(0.0, resetInSeconds)
            }
            resetTime != null -> {
                // Fast ISO-8601 UTC fallback parser without java.time dependency friction
                val parsed = parseIso8601EpochSeconds(resetTime) ?: return if (clampedFraction >= 0.999) "FULL" else "--"
                max(0.0, parsed - nowEpochSeconds)
            }
            else -> return if (clampedFraction >= 0.999) "FULL" else "--"
        }
        if (secs < 60.0) return if (clampedFraction >= 0.999) "FULL" else "${secs.toInt()}s"
        val totalMinutes = (secs / 60.0).toInt()
        val days = totalMinutes / (60 * 24)
        val hours = (totalMinutes % (60 * 24)) / 60
        val mins = totalMinutes % 60
        return when {
            days > 0 -> "${days}d ${hours}h"
            hours > 0 -> "${hours}h ${mins}m"
            else -> "${mins}m"
        }
    }
}

@Serializable
data class ModelQuotaGroup(
    val id: String,
    val displayName: String,
    val shortCode: String = "",
    val sprintBucket: QuotaBucket? = null,
    val weeklyBucket: QuotaBucket? = null,
    val provider: String? = null,
    val updatedAt: String? = null
) {
    val primaryFraction: Double
        get() = when {
            sprintBucket != null && weeklyBucket != null ->
                min(sprintBucket.clampedFraction, weeklyBucket.clampedFraction)
            sprintBucket != null -> sprintBucket.clampedFraction
            weeklyBucket != null -> weeklyBucket.clampedFraction
            else -> 0.0
        }

    val sprintFraction: Double get() = sprintBucket?.clampedFraction ?: primaryFraction
    val weeklyFraction: Double get() = weeklyBucket?.clampedFraction ?: primaryFraction
}

@Serializable
data class QuotaSnapshot(
    val timestamp: String = "",
    val sourceLabel: String = "demo",
    val isSynthetic: Boolean = true,
    val planTier: String = "Demo",
    val accountEmail: String? = null,
    val aiCreditsRemaining: Double? = null,
    val useG1Credits: Boolean = false,
    val groups: List<ModelQuotaGroup> = emptyList(),
    val parseSchema: String = "gmt-v1",
    val valid: Boolean = true,
    val invalidReason: String? = null
) {
    companion object {
        fun emptyInvalid(source: String, reason: String) = QuotaSnapshot(
            sourceLabel = source,
            isSynthetic = false,
            planTier = "Offline",
            parseSchema = "none",
            valid = false,
            invalidReason = reason
        )
    }
}

data class QuotaEngineConfig(
    val filterMode: ControlFilterMode = ControlFilterMode.FSD_CYBERNETIC,
    val staleThresholdSeconds: Double = 604_800.0, // 7 days (matches macOS overnight fallback)
    val emaAlpha: Double = 0.35,
    val hysteresisBand: Double = 0.03,
    val moderateThreshold: Double = 0.50,
    val warnThreshold: Double = 0.25,
    val criticalThreshold: Double = 0.10
)

data class TelemetryOutput(
    val displayedSprintFraction: Double,
    val displayedWeeklyFraction: Double,
    val rawSprintFraction: Double,
    val rawWeeklyFraction: Double,
    val burnRatePerHour: Double,
    val estimatedMinutesToEmpty: Double?,
    val driveState: DriveState,
    val isStale: Boolean,
    val isSynthetic: Boolean,
    val decisionReason: String,
    val group: ModelQuotaGroup? = null
)

/**
 * Lightweight ISO-8601 UTC timestamp parser (e.g. `2026-12-19T06:00:00Z`) compatible with minSdk 31+.
 */
internal fun parseIso8601EpochSeconds(raw: String): Double? {
    return runCatching {
        java.time.Instant.parse(raw.trim()).epochSecond.toDouble()
    }.getOrNull()
}
