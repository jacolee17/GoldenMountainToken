package com.jacolee.goldenmountain.spatial.data

import com.jacolee.goldenmountain.spatial.model.ModelQuotaGroup
import com.jacolee.goldenmountain.spatial.model.QuotaBucket
import com.jacolee.goldenmountain.spatial.model.QuotaSnapshot
import java.time.Instant
import kotlin.math.cos
import kotlin.math.sin

enum class DemoScenario(val zhName: String) {
    DAYLIGHT_CYCLE("昼夜巡游"),
    GOLDEN_PEAK("日照金山 · 满额"),
    DUSK_WARNING("暮色余晖 · 预警"),
    OBSIDIAN_NIGHT("黑曜极夜 · 低额")
}

/**
 * First-version data source selected by the user: rich multi-agent synthetic snapshots
 * matching the exact JSON structure of Mac `agent-hub-sync.py`.
 */
class DemoQuotaSimulator(
    var scenario: DemoScenario = DemoScenario.DAYLIGHT_CYCLE
) {
    fun snapshotAt(elapsedSeconds: Double, now: Instant = Instant.now()): QuotaSnapshot {
        val ts = now.toString()

        fun wave(phaseOffset: Double, floor: Double = 0.08, ceiling: Double = 0.98, periodSec: Double = 42.0): Double {
            return when (scenario) {
                DemoScenario.GOLDEN_PEAK -> (0.86 + 0.12 * sin(elapsedSeconds * 0.25 + phaseOffset)).coerceIn(0.82, 1.0)
                DemoScenario.DUSK_WARNING -> (0.28 + 0.10 * sin(elapsedSeconds * 0.4 + phaseOffset)).coerceIn(0.16, 0.42)
                DemoScenario.OBSIDIAN_NIGHT -> (0.06 + 0.05 * sin(elapsedSeconds * 0.5 + phaseOffset)).coerceIn(0.0, 0.14)
                DemoScenario.DAYLIGHT_CYCLE -> {
                    val norm = 0.5 + 0.5 * sin((elapsedSeconds * 2.0 * Math.PI / periodSec) + phaseOffset)
                    floor + norm * (ceiling - floor)
                }
            }
        }

        fun makeGroup(
            id: String,
            provider: String,
            name: String,
            shortCode: String,
            phase: Double,
            resetSprintMin: Double,
            resetWeeklyHours: Double
        ): ModelQuotaGroup {
            val s = wave(phaseOffset = phase, periodSec = 44.0)
            val w = (0.45 + 0.48 * (0.5 + 0.5 * cos(elapsedSeconds * 0.05 + phase))).let {
                when (scenario) {
                    DemoScenario.GOLDEN_PEAK -> it.coerceAtLeast(0.84)
                    DemoScenario.DUSK_WARNING -> it.coerceIn(0.24, 0.55)
                    DemoScenario.OBSIDIAN_NIGHT -> it.coerceIn(0.05, 0.18)
                    DemoScenario.DAYLIGHT_CYCLE -> it
                }
            }
            return ModelQuotaGroup(
                id = id,
                provider = provider,
                displayName = name,
                shortCode = shortCode,
                updatedAt = ts,
                sprintBucket = QuotaBucket(
                    bucketId = "$id-5h",
                    window = "5h",
                    remainingFraction = s.coerceIn(0.0, 1.0),
                    resetInSeconds = resetSprintMin * 60.0
                ),
                weeklyBucket = QuotaBucket(
                    bucketId = "$id-7d",
                    window = "7d",
                    remainingFraction = w.coerceIn(0.0, 1.0),
                    resetInSeconds = resetWeeklyHours * 3600.0
                )
            )
        }

        return QuotaSnapshot(
            timestamp = ts,
            sourceLabel = "demo_simulation:${scenario.name.lowercase()}",
            isSynthetic = true,
            planTier = "Demo Preview",
            aiCreditsRemaining = 1280.0,
            useG1Credits = false,
            parseSchema = "gmt-v1-demo",
            valid = true,
            groups = listOf(
                makeGroup("gemini", "antigravity", "Antigravity (AGY)", "AGY", 0.0, 174.0, 92.0),
                makeGroup("claude", "claude", "Claude Code", "CLAUDE", 1.1, 142.0, 68.0),
                makeGroup("codex", "codex", "Codex CLI", "CODEX", 2.2, 218.0, 110.0),
                makeGroup("grok", "grok", "Grok", "GROK", 3.3, 95.0, 54.0),
                makeGroup("workbuddy", "workbuddy", "WorkBuddy", "WB", 4.4, 240.0, 130.0)
            )
        )
    }
}
