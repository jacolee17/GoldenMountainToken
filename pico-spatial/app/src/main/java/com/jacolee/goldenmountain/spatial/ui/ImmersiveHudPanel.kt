package com.jacolee.goldenmountain.spatial.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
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
import com.pico.spatial.ui.design.Button
import com.pico.spatial.ui.design.ButtonDefaults
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.design.Slider
import com.pico.spatial.ui.design.Text
import com.pico.spatial.ui.foundation.hover.spatialHoverEffect

/**
 * Floating Planar HUD panel that coexists alongside the Full Space `Stage`.
 * Controls peak, A–H art style, `Progressive` expansion (0..100), and Tier 1/2 glass backend,
 * with native PICO `spatialHoverEffect` and tactile click states on every control.
 */
@Composable
fun ImmersiveHudPanel(
    state: PortalSceneState,
    demoScenarioZh: String,
    onToggleMetricWindow: () -> Unit,
    onCycleDemoScenario: () -> Unit,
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
                    colors = listOf(Color(0x520E1729), Color(0x74080F1C))
                )
            )
            .border(
                width = 0.75.dp,
                color = Color(0x28FFFFFF),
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
                    text = "全空间全景 (30m) · ${state.activeWindow.id} · $quotaPct% · $demoScenarioZh",
                    color = Color(0xCCFFE5AE),
                    style = PicoTheme.typography.bodySmall.copy(fontSize = 11.sp)
                )
            }
            SpatialInteractivePill(
                text = "${state.activeWindow.id} · $quotaPct%",
                accent = Color(0xFFFFD699),
                selected = false,
                onClick = onToggleMetricWindow
            )
            SpatialInteractivePill(
                text = "切换昼夜",
                accent = Color(0xFF93C5FD),
                selected = false,
                onClick = onCycleDemoScenario
            )
            Button(
                onClick = onExitImmersive,
                modifier = Modifier
                    .clip(RoundedCornerShape(22.dp))
                    .spatialHoverEffect(),
                colors = ButtonDefaults.buttonColors(
                    containerColor = Color(0x38FFFFFF),
                    contentColor = Color.White
                )
            ) {
                Text("退出沉浸")
            }
        }

        // Progressive expansion slider (smoothly unfolds from in front of viewer out to 30m panorama)
        Column {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = "Progressive 展开: ${state.stageImmersion}%",
                    color = Color(0xE6FFE5AE),
                    style = PicoTheme.typography.bodySmall.copy(fontSize = 12.sp)
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    SpatialInteractivePill(
                        text = "全景展开",
                        accent = Color(0xFFE5E7EB),
                        selected = false,
                        verticalPadding = 5.dp,
                        onClick = onExpandVista
                    )
                    SpatialInteractivePill(
                        text = "重播展开",
                        accent = Color(0xFFFFB84D),
                        selected = false,
                        verticalPadding = 5.dp,
                        onClick = onReplayPortal
                    )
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
                SpatialInteractivePill(
                    text = if (enabled) tier.zhLabel else "${tier.zhLabel}（需真机）",
                    accent = Color(0xFF38BDF8),
                    selected = active,
                    enabled = enabled,
                    verticalPadding = 6.dp
                ) {
                    onGlassTierChange(tier)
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
                SpatialInteractivePill(
                    text = peak.zhName,
                    accent = Color(0xFFFFB84D),
                    selected = peak == state.activePeak,
                    verticalPadding = 6.dp
                ) {
                    onSelectPeak(peak)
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
                SpatialInteractivePill(
                    text = "${style.code} ${style.zhName}",
                    accent = Color(0xFFFFB84D),
                    selected = style == state.activeStyle,
                    verticalPadding = 6.dp
                ) {
                    onSelectStyle(style)
                }
            }
        }
    }
}
