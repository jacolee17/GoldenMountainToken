package com.jacolee.goldenmountain.spatial.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import com.pico.spatial.ui.design.Button
import com.pico.spatial.ui.design.ButtonDefaults
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.design.Slider
import com.pico.spatial.ui.design.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.GlassTier
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PortalSceneState

/**
 * Floating Planar HUD panel that coexists alongside the Full Space `Stage`.
 * Controls peak, A–H art style, `Progressive` immersion (0..100), and Tier 1/2 glass backend.
 */
@Composable
fun ImmersiveHudPanel(
    state: PortalSceneState,
    demoScenarioZh: String,
    onToggleMetricWindow: () -> Unit,
    onCycleDemoScenario: () -> Unit,
    onPeekPortal: () -> Unit,
    onExpandVista: () -> Unit,
    onReplayPortal: () -> Unit,
    onSelectPeak: (FamousMountainPeak) -> Unit,
    onSelectStyle: (MountainRenderStyle) -> Unit,
    onImmersionChange: (Int) -> Unit,
    onGlassTierChange: (GlassTier) -> Unit,
    onExitImmersive: () -> Unit
) {
    val quotaPct = (state.quotaFraction * 100f).toInt().coerceIn(0, 100)
    Column(
        modifier = Modifier
            .fillMaxSize()
            .clip(RoundedCornerShape(24.dp))
            .background(
                androidx.compose.ui.graphics.Brush.verticalGradient(
                    colors = listOf(Color(0x680E1729), Color(0x8A080F1C))
                )
            )
            .border(
                width = 1.dp,
                brush = androidx.compose.ui.graphics.Brush.linearGradient(
                    colors = listOf(Color(0x99FFFFFF), Color(0x26FFFFFF), Color(0x58FFD699))
                ),
                shape = RoundedCornerShape(24.dp)
            )
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = "沉浸景观 · ${state.activePeak.zhName}",
                    color = Color.White,
                    style = PicoTheme.typography.titleMedium.copy(
                        fontSize = 18.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                )
                Text(
                    text = "6 层 3D 景深 (8.5m–115m) · ${state.activeWindow.id} · $quotaPct% · $demoScenarioZh",
                    color = Color(0xCCFFE5AE),
                    style = PicoTheme.typography.bodySmall.copy(fontSize = 11.sp)
                )
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(10.dp))
                    .background(Color(0x33FFD699))
                    .border(1.dp, Color(0x66FFD699), RoundedCornerShape(10.dp))
                    .clickable(onClick = onToggleMetricWindow)
                    .padding(horizontal = 9.dp, vertical = 7.dp)
            ) {
                Text(
                    text = "${state.activeWindow.id} · $quotaPct%",
                    color = Color(0xFFFFE5AE),
                    style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                )
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(10.dp))
                    .background(Color(0x3393C5FD))
                    .border(1.dp, Color(0x6693C5FD), RoundedCornerShape(10.dp))
                    .clickable(onClick = onCycleDemoScenario)
                    .padding(horizontal = 9.dp, vertical = 7.dp)
            ) {
                Text(
                    text = "切换昼夜",
                    color = Color(0xFFBFDBFE),
                    style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                )
            }
            Button(
                onClick = onExitImmersive,
                colors = ButtonDefaults.buttonColors(
                    containerColor = Color(0x38FFFFFF),
                    contentColor = Color.White
                )
            ) {
                Text("退出沉浸")
            }
        }

        // Immersion slider (drives feathered Portal aperture expansion + peek-through window)
        Column {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "Portal 展开: ${state.stageImmersion}%  (雾环: ${(state.mistRimAlpha * 100).toInt()}%)",
                    color = Color(0xE6FFE5AE),
                    style = PicoTheme.typography.bodySmall.copy(fontSize = 12.sp)
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(9.dp))
                            .background(Color(0x3338BDF8))
                            .border(1.dp, Color(0x6638BDF8), RoundedCornerShape(9.dp))
                            .clickable(onClick = onPeekPortal)
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    ) {
                        Text(
                            text = "窥探门洞",
                            color = Color(0xFFBAE6FD),
                            style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                        )
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(9.dp))
                            .background(Color(0x28FFFFFF))
                            .border(1.dp, Color(0x55FFFFFF), RoundedCornerShape(9.dp))
                            .clickable(onClick = onExpandVista)
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    ) {
                        Text(
                            text = "全景展开",
                            color = Color.White,
                            style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                        )
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(9.dp))
                            .background(Color(0x33FFB84D))
                            .border(1.dp, Color(0x66FFB84D), RoundedCornerShape(9.dp))
                            .clickable(onClick = onReplayPortal)
                            .padding(horizontal = 8.dp, vertical = 4.dp)
                    ) {
                        Text(
                            text = "重播传送门",
                            color = Color(0xFFFFE5AE),
                            style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                        )
                    }
                }
            }
            Slider(
                value = state.stageImmersion / 100f,
                onValueChange = { onImmersionChange((it * 100f).toInt()) }
            )
        }

        // Glass Tier selector (Tier 1 default vs optional Tier 2 SpatialML VST)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            GlassTier.entries.forEach { tier ->
                val active = state.glassOptics.tier == tier
                val enabled = !tier.requiresPhysicalDevice || state.spatialMlAvailable
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (active) Color(0xFF38BDF8) else Color(0x22FFFFFF))
                        .clickable(enabled = enabled) { onGlassTierChange(tier) }
                        .padding(horizontal = 10.dp, vertical = 6.dp)
                ) {
                    Text(
                        text = if (enabled) tier.zhLabel else "${tier.zhLabel}（需真机）",
                        color = if (active) Color(0xFF0A1220) else if (enabled) Color.White else Color(0x77FFFFFF),
                        style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                    )
                }
            }
        }

        // Quick peak switcher
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            FamousMountainPeak.entries.forEach { peak ->
                val selected = peak == state.activePeak
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (selected) Color(0xFFFFB84D) else Color(0x22FFFFFF))
                        .clickable { onSelectPeak(peak) }
                        .padding(horizontal = 9.dp, vertical = 5.dp)
                ) {
                    Text(
                        text = peak.zhName,
                        color = if (selected) Color(0xFF141824) else Color.White,
                        style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                    )
                }
            }
        }

        // Art style switcher
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            MountainRenderStyle.entries.forEach { style ->
                val selected = style == state.activeStyle
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (selected) Color(0xFFFFB84D) else Color(0x22FFFFFF))
                        .clickable { onSelectStyle(style) }
                        .padding(horizontal = 9.dp, vertical = 5.dp)
                ) {
                    Text(
                        text = "${style.code} ${style.zhName}",
                        color = if (selected) Color(0xFF141824) else Color.White,
                        style = PicoTheme.typography.labelMedium.copy(fontSize = 11.sp)
                    )
                }
            }
        }
    }
}
