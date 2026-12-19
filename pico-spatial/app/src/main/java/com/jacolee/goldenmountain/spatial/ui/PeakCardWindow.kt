package com.jacolee.goldenmountain.spatial.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import com.pico.spatial.ui.design.Button
import com.pico.spatial.ui.design.ButtonDefaults
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.design.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jacolee.goldenmountain.spatial.data.DemoScenario
import com.jacolee.goldenmountain.spatial.data.MacBridgeClient
import com.jacolee.goldenmountain.spatial.data.PairingSession
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PeakCardConfig
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import com.jacolee.goldenmountain.spatial.model.TelemetryOutput
import com.jacolee.goldenmountain.spatial.model.TelemetrySourceMode
import kotlin.math.roundToInt

/**
 * Shared Space Volumetric card showcasing a single mountain peak bound to an AI agent.
 *
 * TODO(pico-sdk-verify): Swap root container background with PICO Spatial UI
 * `Modifier.backgroundMaterial()` + `Vibrant.Dark` so real-room VST frosted glass compositing
 * runs at 90Hz in Shared Space (zero camera permissions needed).
 */
@Composable
fun PeakCardWindow(
    config: PeakCardConfig,
    telemetry: TelemetryOutput,
    sourceMode: TelemetrySourceMode,
    demoScenario: DemoScenario,
    showPairingSheet: Boolean,
    bridgeClient: MacBridgeClient,
    onConfigChange: (PeakCardConfig) -> Unit,
    onDemoScenarioChange: (DemoScenario) -> Unit,
    onTogglePairingSheet: (Boolean) -> Unit,
    onPaired: (PairingSession) -> Unit,
    onUseDemo: () -> Unit,
    onEnterImmersive: () -> Unit
) {
    val activeFraction = when (config.primaryWindow) {
        PrimaryMetricWindow.FIVE_HOUR -> telemetry.displayedSprintFraction
        PrimaryMetricWindow.ONE_WEEK -> telemetry.displayedWeeklyFraction
    }
    val pctText = "${(activeFraction * 100.0).roundToInt()}%"
    val activeBucket = when (config.primaryWindow) {
        PrimaryMetricWindow.FIVE_HOUR -> telemetry.group?.sprintBucket
        PrimaryMetricWindow.ONE_WEEK -> telemetry.group?.weeklyBucket
    }

    val shellBrush = if (config.renderStyle.usesOpticalGlass) {
        androidx.compose.ui.graphics.Brush.verticalGradient(
            colors = listOf(Color(0x3D101B30), Color(0x5A0B1222))
        )
    } else {
        androidx.compose.ui.graphics.Brush.verticalGradient(
            colors = listOf(Color(0x660F182B), Color(0x8809101E))
        )
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .clip(RoundedCornerShape(32.dp))
            .background(shellBrush)
            .border(
                width = 1.dp,
                brush = androidx.compose.ui.graphics.Brush.linearGradient(
                    colors = listOf(Color(0xAAFFFFFF), Color(0x28FFFFFF), Color(0x66FFD699))
                ),
                shape = RoundedCornerShape(32.dp)
            )
            .padding(18.dp)
    ) {
        Column(
            modifier = Modifier.fillMaxSize(),
            verticalArrangement = Arrangement.SpaceBetween
        ) {
            // Top bar: peak title, provider badge, source mode pill
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Column(modifier = Modifier.clickable { onConfigChange(config.copy(peak = config.peak.next())) }) {
                    Text(
                        text = config.peak.zhName,
                        color = Color.White,
                        style = PicoTheme.typography.titleMedium.copy(
                            fontSize = 20.sp,
                            fontWeight = FontWeight.SemiBold
                        )
                    )
                    Text(
                        text = "${config.peak.subtitleZh} · ${config.provider.shortLabel}",
                        color = Color(0xCCFFFFFF),
                        style = PicoTheme.typography.bodySmall.copy(fontSize = 12.sp)
                    )
                }

                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    StatusChip(
                        text = sourceMode.badgeText,
                        color = if (sourceMode == TelemetrySourceMode.DEMO_SIMULATION) Color(0xFFF5B64C) else Color(0xFF4ADE80)
                    ) {
                        onTogglePairingSheet(!showPairingSheet)
                    }
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            // Hero layered mountain viewport
            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
            ) {
                MountainLayersCanvas(
                    peak = config.peak,
                    renderStyle = config.renderStyle,
                    frameShape = config.frameShape,
                    emptyPeakStyle = config.emptyPeakStyle,
                    celestialStyle = config.celestialStyle,
                    quotaFraction = activeFraction.toFloat(),
                    modifier = Modifier.fillMaxSize()
                )

                // Hero quota overlay (adaptive glass typography)
                Column(
                    modifier = Modifier
                        .align(Alignment.TopStart)
                        .padding(16.dp)
                        .clickable { onConfigChange(config.copy(primaryWindow = config.primaryWindow.toggled())) }
                ) {
                    Text(
                        text = "${config.primaryWindow.shortTag}  ${telemetry.driveState.labelZh}",
                        color = Color(0xE6FFE5AE),
                        style = PicoTheme.typography.bodyMedium.copy(
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium
                        )
                    )
                    Text(
                        text = pctText,
                        color = Color.White,
                        style = PicoTheme.typography.headlineLarge.copy(
                            fontSize = 40.sp,
                            fontWeight = FontWeight.Bold
                        )
                    )
                    Text(
                        text = "重置 ${activeBucket?.formattedCountdown() ?: "--"}",
                        color = Color(0xCCFFFFFF),
                        style = PicoTheme.typography.bodySmall.copy(fontSize = 12.sp)
                    )
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            // Art style chips (A–H)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                MountainRenderStyle.entries.forEach { style ->
                    val selected = style == config.renderStyle
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (selected) Color(0xFFFFB84D) else Color(0x6E141E36))
                            .border(
                                width = 0.75.dp,
                                color = if (selected) Color(0xAAFFE2A8) else Color(0x36FFFFFF),
                                shape = RoundedCornerShape(12.dp)
                            )
                            .clickable { onConfigChange(config.copy(renderStyle = style)) }
                            .padding(horizontal = 10.dp, vertical = 6.dp)
                    ) {
                        Text(
                            text = "${style.code} ${style.zhName}",
                            color = if (selected) Color(0xFF141824) else Color.White,
                            style = PicoTheme.typography.labelMedium.copy(
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Medium
                            )
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            // Action row: Demo scenario cycle + Mac Bridge + Immersive Portal launch
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    StatusChip(
                        text = demoScenario.zhName,
                        color = Color(0xFF93C5FD)
                    ) {
                        val all = DemoScenario.entries
                        val next = all[(demoScenario.ordinal + 1) % all.size]
                        onDemoScenarioChange(next)
                    }
                    StatusChip(text = "连接 Mac", color = Color(0xFFE5E7EB)) {
                        onTogglePairingSheet(true)
                    }
                }

                Button(
                    onClick = onEnterImmersive,
                    colors = ButtonDefaults.buttonColors(
                        containerColor = Color(0xFFFFB84D),
                        contentColor = Color(0xFF161A26)
                    )
                ) {
                    Text(
                        text = "沉浸展开",
                        style = PicoTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold)
                    )
                }
            }
        }

        if (showPairingSheet) {
            AgentPairingSheet(
                sourceMode = sourceMode,
                bridgeClient = bridgeClient,
                onPaired = onPaired,
                onUseDemo = onUseDemo,
                onDismiss = { onTogglePairingSheet(false) },
                modifier = Modifier.align(Alignment.Center)
            )
        }
    }
}

@Composable
private fun StatusChip(
    text: String,
    color: Color,
    onClick: () -> Unit
) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(10.dp))
            .background(color.copy(alpha = 0.18f))
            .border(1.dp, color.copy(alpha = 0.45f), RoundedCornerShape(10.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 5.dp)
    ) {
        Text(
            text = text,
            color = color,
            style = PicoTheme.typography.labelMedium.copy(
                fontSize = 11.sp,
                fontWeight = FontWeight.Medium
            )
        )
    }
}
