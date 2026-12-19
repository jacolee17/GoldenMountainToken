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
    onSelectPeak: (FamousMountainPeak) -> Unit,
    onSelectStyle: (MountainRenderStyle) -> Unit,
    onImmersionChange: (Int) -> Unit,
    onGlassTierChange: (GlassTier) -> Unit,
    onExitImmersive: () -> Unit
) {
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
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text(
                    text = "沉浸景观 · ${state.activePeak.zhName}",
                    color = Color.White,
                    style = PicoTheme.typography.titleMedium.copy(
                        fontSize = 18.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                )
                Text(
                    text = "Portal 2.5D 弧面多层穹顶 · 阶段 ${state.phase.name}",
                    color = Color(0xBBFFFFFF),
                    style = PicoTheme.typography.bodySmall.copy(fontSize = 11.sp)
                )
            }
            Button(
                onClick = onExitImmersive,
                colors = ButtonDefaults.buttonColors(
                    containerColor = Color(0x33FFFFFF),
                    contentColor = Color.White
                )
            ) {
                Text("返回共享空间")
            }
        }

        // Immersion slider (drives StageStyle.Progressive 0..100 + feathered mist rim fade)
        Column {
            Text(
                text = "沉浸度 / 羽化展开: ${state.stageImmersion}%  (雾环不透明度: ${(state.mistRimAlpha * 100).toInt()}%)",
                color = Color(0xE6FFE5AE),
                style = PicoTheme.typography.bodySmall.copy(fontSize = 12.sp)
            )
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
