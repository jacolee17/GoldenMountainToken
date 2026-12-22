package com.jacolee.goldenmountain.spatial.ui

import android.graphics.BlendMode as AndroidBlendMode
import android.graphics.BlurMaskFilter
import android.graphics.Color as AndroidColor
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.Typeface
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.hoverable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.jacolee.goldenmountain.spatial.data.DemoScenario
import com.jacolee.goldenmountain.spatial.data.MacBridgeClient
import com.jacolee.goldenmountain.spatial.data.PairingSession
import com.jacolee.goldenmountain.spatial.model.CelestialAccentStyle
import com.jacolee.goldenmountain.spatial.model.EmptyPeakStyle
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.FrameShapeStyle
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PeakCardConfig
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import com.jacolee.goldenmountain.spatial.model.TelemetryOutput
import com.jacolee.goldenmountain.spatial.model.TelemetrySourceMode
import com.pico.spatial.ui.design.Button
import com.pico.spatial.ui.design.ButtonDefaults
import com.pico.spatial.ui.design.PicoTheme
import com.pico.spatial.ui.design.Text
import com.pico.spatial.ui.design.windows.Subwindow
import com.pico.spatial.ui.foundation.hover.spatialHoverEffect
import kotlin.math.roundToInt

/**
 * Pure frameless macOS-parity Tall Card (`400dp × 560dp`) in Shared Space:
 * - Renders ultra-crisp `2048×2048` Catmull-Rom bicubic + FidelityFX CAS sharpened mountain artwork
 *   with `FilterQuality.High`, AGSL dithered sky, and macOS-thin `0.95dp` Liquid Glass bezel rim.
 * - **Tap / Pinch the centered hero metric (`5h · 56%` / `1w · 56%`)** to toggle `5h ↔ 1w`
 *   directly with native PICO `spatialHoverEffect` & tactile press scale.
 * - **Pinch / Tap anywhere else on the card** to summon PICO OS 6's native floating [Subwindow]
 *   menu right beside the card.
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
    onEnterSharedImmersive: () -> Unit,
    onEnterFullStage: () -> Unit
) {
    var showDetailMenu by remember { mutableStateOf(false) }

    val activeFraction = when (config.primaryWindow) {
        PrimaryMetricWindow.FIVE_HOUR -> telemetry.displayedSprintFraction
        PrimaryMetricWindow.ONE_WEEK -> telemetry.displayedWeeklyFraction
    }
    val quotaPct = (activeFraction * 100.0).roundToInt().coerceIn(0, 100)
    val activeBucket = when (config.primaryWindow) {
        PrimaryMetricWindow.FIVE_HOUR -> telemetry.group?.sprintBucket
        PrimaryMetricWindow.ONE_WEEK -> telemetry.group?.weeklyBucket
    }
    val countdownText = activeBucket?.formattedCountdown() ?: "--"
    val cardShape = when (config.frameShape) {
        FrameShapeStyle.CIRCLE -> CircleShape
        FrameShapeStyle.SQUIRCLE -> RoundedCornerShape(36.dp)
        FrameShapeStyle.TALL_CARD -> RoundedCornerShape(32.dp)
    }

    // Intact Shared Space Tall Card window (pure ultra-crisp 2D optical card + tap-to-toggle numbers + Subwindow menu)
    Box(
        modifier = Modifier
            .fillMaxSize()
            .clip(cardShape)
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null
            ) {
                showDetailMenu = !showDetailMenu
                if (!showDetailMenu && showPairingSheet) {
                    onTogglePairingSheet(false)
                }
            }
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

        // Centered macOS-parity Liquid Glass split typography — independently clickable to toggle 1w <-> 5h!
        val heroInteraction = remember { MutableInteractionSource() }
        val heroHovered by heroInteraction.collectIsHoveredAsState()
        val heroPressed by heroInteraction.collectIsPressedAsState()
        val heroScale by animateFloatAsState(
            targetValue = when {
                heroPressed -> 0.94f
                heroHovered -> 1.035f
                else -> 1.0f
            },
            animationSpec = tween(durationMillis = 120),
            label = "heroMetricScale"
        )
        val heroHitShape = RoundedCornerShape(22.dp)
        val scaleMod = if (heroHovered || heroPressed) {
            Modifier.graphicsLayer(scaleX = heroScale, scaleY = heroScale)
        } else {
            Modifier
        }
        Box(
            modifier = Modifier
                .align(Alignment.TopCenter)
                .padding(top = 24.dp)
                .width(288.dp)
                .height(116.dp)
                .then(scaleMod)
                .clip(heroHitShape)
                .background(
                    when {
                        heroPressed -> Color(0x28FFFFFF)
                        heroHovered -> Color(0x16FFFFFF)
                        else -> Color.Transparent
                    }
                )
                .hoverable(heroInteraction)
                .spatialHoverEffect()
                .clickable(
                    interactionSource = heroInteraction,
                    indication = LocalIndication.current
                ) {
                    onConfigChange(config.copy(primaryWindow = config.primaryWindow.toggled()))
                }
        ) {
            MacOsHeroTypographyOverlay(
                window = config.primaryWindow,
                quotaPct = quotaPct,
                providerLabel = config.provider.shortLabel,
                countdownText = countdownText,
                isDemo = sourceMode == TelemetrySourceMode.DEMO_SIMULATION,
                renderStyle = config.renderStyle,
                isPinkAlpenglow = config.peak.isPinkAlpenglow,
                daylight = activeFraction.toFloat(),
                modifier = Modifier.fillMaxSize()
            )
        }
    }

    // Native PICO OS 6 Subwindow floating beside the card (inherits native OS frosted glass automatically)
    if (showDetailMenu || showPairingSheet) {
        Subwindow {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(28.dp))
                    .padding(18.dp)
            ) {
                if (showPairingSheet) {
                    AgentPairingSheet(
                        sourceMode = sourceMode,
                        bridgeClient = bridgeClient,
                        onPaired = onPaired,
                        onUseDemo = onUseDemo,
                        onDismiss = { onTogglePairingSheet(false) },
                        modifier = Modifier.align(Alignment.Center)
                    )
                } else {
                    PeakDetailSubwindowContent(
                        config = config,
                        quotaPct = quotaPct,
                        countdownText = countdownText,
                        driveStateLabel = telemetry.driveState.labelZh,
                        sourceMode = sourceMode,
                        demoScenario = demoScenario,
                        onConfigChange = onConfigChange,
                        onDemoScenarioChange = onDemoScenarioChange,
                        onOpenPairing = { onTogglePairingSheet(true) },
                        onEnterSharedImmersive = {
                            showDetailMenu = false
                            onEnterSharedImmersive()
                        },
                        onEnterFullStage = {
                            showDetailMenu = false
                            onEnterFullStage()
                        },
                        onClose = { showDetailMenu = false }
                    )
                }
            }
        }
    }
}

@Composable
private fun PeakDetailSubwindowContent(
    config: PeakCardConfig,
    quotaPct: Int,
    countdownText: String,
    driveStateLabel: String,
    sourceMode: TelemetrySourceMode,
    demoScenario: DemoScenario,
    onConfigChange: (PeakCardConfig) -> Unit,
    onDemoScenarioChange: (DemoScenario) -> Unit,
    onOpenPairing: () -> Unit,
    onEnterSharedImmersive: () -> Unit,
    onEnterFullStage: () -> Unit,
    onClose: () -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // Header: Peak title + live telemetry summary + Close pill
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = config.peak.zhName,
                    color = Color.White,
                    style = PicoTheme.typography.titleMedium.copy(
                        fontSize = 19.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                )
                Text(
                    text = "${config.peak.subtitleZh} · ${config.provider.shortLabel} · $driveStateLabel",
                    color = Color(0xCCFFE5AE),
                    style = PicoTheme.typography.bodySmall.copy(fontSize = 11.sp)
                )
            }
            SpatialInteractivePill(
                text = "收起",
                accent = Color(0xFFD1D5DB),
                selected = false,
                onClick = onClose
            )
        }

        // Primary Spatial Expansion CTAs with native PICO hover + click states
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Button(
                onClick = onEnterSharedImmersive,
                modifier = Modifier
                    .weight(1.35f)
                    .clip(RoundedCornerShape(24.dp))
                    .spatialHoverEffect(),
                colors = ButtonDefaults.buttonColors(
                    containerColor = Color(0xFFFFB84D),
                    contentColor = Color(0xFF141824)
                )
            ) {
                Text(
                    text = "沉浸展开 · 共享空间",
                    style = PicoTheme.typography.labelMedium.copy(
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold
                    )
                )
            }
            Button(
                onClick = onEnterFullStage,
                modifier = Modifier
                    .weight(0.95f)
                    .clip(RoundedCornerShape(24.dp))
                    .spatialHoverEffect(),
                colors = ButtonDefaults.buttonColors(
                    containerColor = Color(0x36FFFFFF),
                    contentColor = Color.White
                )
            ) {
                Text(
                    text = "全空间全景",
                    style = PicoTheme.typography.labelMedium.copy(
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Medium
                    )
                )
            }
        }

        // Quick metric / daylight / Mac Bridge row
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            SpatialInteractivePill(
                text = "${config.primaryWindow.id} · $quotaPct% ($countdownText)",
                accent = Color(0xFFFFD699),
                selected = false,
                modifier = Modifier.weight(1f)
            ) {
                onConfigChange(config.copy(primaryWindow = config.primaryWindow.toggled()))
            }
            SpatialInteractivePill(
                text = demoScenario.zhName,
                accent = Color(0xFF93C5FD),
                selected = false
            ) {
                val all = DemoScenario.entries
                onDemoScenarioChange(all[(demoScenario.ordinal + 1) % all.size])
            }
            SpatialInteractivePill(
                text = if (sourceMode == TelemetrySourceMode.DEMO_SIMULATION) "连接 Mac" else sourceMode.badgeText,
                accent = if (sourceMode == TelemetrySourceMode.DEMO_SIMULATION) Color(0xFFE5E7EB) else Color(0xFF4ADE80),
                selected = false,
                onClick = onOpenPairing
            )
        }

        // Section 1: 8 Art Styles (A–H)
        SectionLabel("艺术画风 (A–H)")
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            MountainRenderStyle.entries.chunked(4).forEach { rowItems ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    rowItems.forEach { style ->
                        SpatialInteractivePill(
                            text = "${style.code} ${style.zhName}",
                            accent = Color(0xFFFFB84D),
                            selected = style == config.renderStyle,
                            modifier = Modifier.weight(1f)
                        ) {
                            onConfigChange(config.copy(renderStyle = style))
                        }
                    }
                }
            }
        }

        // Section 2: 11 Famous Peaks
        SectionLabel("名山景观 (11 座)")
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            FamousMountainPeak.entries.chunked(3).forEach { rowPeaks ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    rowPeaks.forEach { peak ->
                        SpatialInteractivePill(
                            text = peak.zhName,
                            accent = Color(0xFFFFB84D),
                            selected = peak == config.peak,
                            modifier = Modifier.weight(1f)
                        ) {
                            onConfigChange(config.copy(peak = peak))
                        }
                    }
                    repeat(3 - rowPeaks.size) {
                        Spacer(modifier = Modifier.weight(1f))
                    }
                }
            }
        }

        // Section 3: Empty Peak & Celestial Accent quick toggles
        SectionLabel("细节氛围")
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            SpatialInteractivePill(
                text = "空山: ${config.emptyPeakStyle.zhName}",
                accent = Color(0xFFBAE6FD),
                selected = false,
                modifier = Modifier.weight(1f)
            ) {
                val all = EmptyPeakStyle.entries
                val next = all[(config.emptyPeakStyle.ordinal + 1) % all.size]
                onConfigChange(config.copy(emptyPeakStyle = next))
            }
            SpatialInteractivePill(
                text = "天象: ${config.celestialStyle.zhName}",
                accent = Color(0xFFDDD6FE),
                selected = false,
                modifier = Modifier.weight(1f)
            ) {
                val all = CelestialAccentStyle.entries
                val next = all[(config.celestialStyle.ordinal + 1) % all.size]
                onConfigChange(config.copy(celestialStyle = next))
            }
        }
    }
}

@Composable
private fun SectionLabel(text: String) {
    Text(
        text = text,
        color = Color(0xB8FFFFFF),
        style = PicoTheme.typography.labelMedium.copy(
            fontSize = 11.sp,
            fontWeight = FontWeight.Medium
        )
    )
}

/**
 * Shared spatial pill with full PICO OS 6 gaze/hand hover glow (`spatialHoverEffect`),
 * smooth animated hover/press scale, dynamic surface & border luminance lift, and click ripple.
 */
@Composable
internal fun SpatialInteractivePill(
    text: String,
    accent: Color,
    selected: Boolean,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    cornerRadius: Dp = 12.dp,
    horizontalPadding: Dp = 9.dp,
    verticalPadding: Dp = 7.dp,
    onClick: () -> Unit
) {
    val interactionSource = remember { MutableInteractionSource() }
    val isHovered by interactionSource.collectIsHoveredAsState()
    val isPressed by interactionSource.collectIsPressedAsState()

    val scale by animateFloatAsState(
        targetValue = when {
            !enabled -> 1.0f
            isPressed -> 0.94f
            isHovered -> 1.035f
            else -> 1.0f
        },
        animationSpec = tween(durationMillis = 110),
        label = "pillScale"
    )

    val bgColor = when {
        !enabled -> Color(0x16FFFFFF)
        selected && isPressed -> accent.copy(alpha = 0.82f)
        selected && isHovered -> accent.copy(alpha = 1.0f)
        selected -> accent.copy(alpha = 0.92f)
        isPressed -> accent.copy(alpha = 0.42f)
        isHovered -> accent.copy(alpha = 0.28f)
        else -> Color(0x26FFFFFF)
    }
    val borderColor = when {
        !enabled -> Color(0x20FFFFFF)
        selected -> Color(0xCCFFFFFF)
        isPressed -> Color(0xDDFFFFFF)
        isHovered -> accent.copy(alpha = 0.88f)
        else -> Color(0x34FFFFFF)
    }
    val textColor = when {
        !enabled -> Color(0x66FFFFFF)
        selected -> Color(0xFF141824)
        else -> Color.White
    }
    val shape = RoundedCornerShape(cornerRadius)

    Box(
        modifier = modifier
            .graphicsLayer(scaleX = scale, scaleY = scale)
            .clip(shape)
            .background(bgColor)
            .border(width = if (isHovered || isPressed || selected) 1.dp else 0.75.dp, color = borderColor, shape = shape)
            .hoverable(interactionSource = interactionSource, enabled = enabled)
            .spatialHoverEffect()
            .clickable(
                interactionSource = interactionSource,
                indication = LocalIndication.current,
                enabled = enabled,
                onClick = onClick
            )
            .padding(horizontal = horizontalPadding, vertical = verticalPadding),
        contentAlignment = Alignment.Center
    ) {
        Text(
            text = text,
            color = textColor,
            maxLines = 1,
            style = PicoTheme.typography.labelMedium.copy(
                fontSize = 11.5.sp,
                fontWeight = if (selected || isHovered) FontWeight.SemiBold else FontWeight.Medium
            )
        )
    }
}

/**
 * Faithful Android/Skia port of macOS `LiquidGlassSplitHeroText` + `VibrantGlassCaption`
 * (`Sources/MountainViews.swift`):
 * - True **translucent ("通透") optical glass body** (`numAlpha = 0.68`, `tagAlpha = 0.60`,
 *   with a sky-tinted `~0.26` translucent mid-band so sky/stars/sunrise shine through the digits!).
 * - 4-pass refractive stack: `BlendMode.PLUS` atmospheric halo → whisper `0.08` depth shadow →
 *   translucent 3-stop glass fill + hairline crystal edge bevel → `BlendMode.PLUS` top specular.
 * - 3-pass airy `VibrantGlassCaption` subtitle (`AGY · 4d 18h`).
 */
@Composable
private fun MacOsHeroTypographyOverlay(
    window: PrimaryMetricWindow,
    quotaPct: Int,
    providerLabel: String,
    countdownText: String,
    isDemo: Boolean,
    renderStyle: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float,
    modifier: Modifier = Modifier
) {
    val (skyTop, skyMid, skyHorizon) = remember(renderStyle, isPinkAlpenglow, daylight) {
        macOsSkyStops(renderStyle, isPinkAlpenglow, daylight)
    }
    val heroFace = remember { Typeface.create(Typeface.SANS_SERIF, 260, false) }
    val captionFace = remember { Typeface.create(Typeface.SANS_SERIF, 320, false) }

    Canvas(modifier = modifier) {
        val w = size.width
        val h = size.height
        if (w <= 1f || h <= 1f) return@Canvas

        val isPureLiquidGlass = renderStyle == MountainRenderStyle.LIQUID_GLASS
        val isInkWashDay = renderStyle == MountainRenderStyle.INK_WASH && daylight >= 0.30f
        val isDimmed = daylight < 0.08f
        val dScale = density.coerceAtLeast(1f)

        fun argb(r: Float, g: Float, b: Float, a: Float): Int = AndroidColor.argb(
            (a.coerceIn(0f, 1f) * 255f).roundToInt(),
            (r.coerceIn(0f, 1f) * 255f).roundToInt(),
            (g.coerceIn(0f, 1f) * 255f).roundToInt(),
            (b.coerceIn(0f, 1f) * 255f).roundToInt()
        )

        val warmR = 1.0f
        val warmG = if (isPinkAlpenglow) 0.84f else 0.90f
        val warmB = if (isPinkAlpenglow) 0.86f else 0.64f

        // Background-adaptive sky-harmonic tint (matches macOS `prefixTint` & `skyTint`)
        val bgR = skyTop.red * 0.60f + skyMid.red * 0.40f
        val bgG = skyTop.green * 0.60f + skyMid.green * 0.40f
        val bgB = skyTop.blue * 0.60f + skyMid.blue * 0.40f
        val bgL = 0.2126f * bgR + 0.7152f * bgG + 0.0722f * bgB
        val targetL = (bgL + 0.46f).coerceIn(0.80f, 0.96f)
        val pR = when {
            isInkWashDay -> 0.18f
            isPureLiquidGlass -> 0.92f
            else -> (targetL + (bgR - bgL) * 1.35f).coerceIn(0f, 1f)
        }
        val pG = when {
            isInkWashDay -> 0.21f
            isPureLiquidGlass -> 0.96f
            else -> (targetL + (bgG - bgL) * 1.35f).coerceIn(0f, 1f)
        }
        val pB = when {
            isInkWashDay -> 0.26f
            isPureLiquidGlass -> 1.00f
            else -> (targetL + (bgB - bgL) * 1.35f).coerceIn(0f, 1f)
        }

        // Translucent refractive sky-tint inside the center of the glass digits
        val skyTintR = if (isInkWashDay) 0.26f else (0.58f + skyHorizon.red * 0.42f).coerceIn(0f, 1f)
        val skyTintG = if (isInkWashDay) 0.30f else (0.62f + skyHorizon.green * 0.38f).coerceIn(0f, 1f)
        val skyTintB = if (isInkWashDay) 0.36f else (0.68f + skyHorizon.blue * 0.32f).coerceIn(0f, 1f)

        val coreR = if (isInkWashDay) 0.14f else 1.0f
        val coreG = if (isInkWashDay) 0.17f else 1.0f
        val coreB = if (isInkWashDay) 0.22f else 1.0f

        fun makeTextPaint(face: Typeface, textPx: Float, spacing: Float): Paint =
            Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
                typeface = face
                textSize = textPx
                letterSpacing = spacing
                textAlign = Paint.Align.LEFT
            }

        val tagPaint = makeTextPaint(heroFace, 34f * dScale, 0.12f)
        val dotPaint = makeTextPaint(heroFace, 30f * dScale, 0.06f)
        val numPaint = makeTextPaint(heroFace, 53f * dScale, 0.06f)
        val pctPaint = makeTextPaint(heroFace, 24f * dScale, 0.04f)

        val tagText = window.id
        val dotText = " · "
        val numText = "$quotaPct"
        val pctText = "%"

        val wTag = tagPaint.measureText(tagText)
        val wDot = dotPaint.measureText(dotText)
        val wNum = numPaint.measureText(numText)
        val wPct = pctPaint.measureText(pctText)
        val totalW = wTag + wDot + wNum + wPct + 2.5f * dScale
        val startX = (w - totalW) * 0.5f

        val fm = numPaint.fontMetrics
        val baselineY = h * 0.48f - (fm.ascent + fm.descent) * 0.5f
        val topY = baselineY + fm.ascent
        val botY = baselineY + fm.descent
        val tagY = baselineY - 3.5f * dScale
        val dotY = baselineY - 4.5f * dScale
        val pctY = baselineY - 15f * dScale

        val tagX = startX
        val dotX = tagX + wTag
        val numX = dotX + wDot
        val pctX = numX + wNum + 2.5f * dScale

        // Exact macOS `LiquidGlassSplitHeroText` translucent alpha ratios (lets the sky breathe through!)
        val numAlpha = if (isInkWashDay) 0.74f else if (isDimmed) 0.44f else 0.68f
        val tagAlpha = if (isInkWashDay) 0.66f else if (isDimmed) 0.44f else if (isPureLiquidGlass) 0.60f else 0.62f
        val dotAlpha = if (isInkWashDay) 0.48f else if (isDimmed) 0.32f else if (isPureLiquidGlass) 0.48f else 0.44f
        val tagHaloAlpha = if (isDimmed) 0.06f else if (isPureLiquidGlass) 0.13f else 0.10f
        val tagSpecAlpha = if (isDimmed) 0.06f else if (isPureLiquidGlass) 0.14f else 0.10f
        val tagShadowAlpha = if (isInkWashDay) 0.04f else if (isPureLiquidGlass) 0.10f else 0.07f
        val nc = drawContext.canvas.nativeCanvas

        // ── 1. Prefix Tag ("5h" / "1w") — 4-pass translucent crystal ──
        if (!isInkWashDay) {
            nc.drawText(
                tagText, tagX, tagY,
                Paint(tagPaint).apply {
                    color = argb(pR, pG, pB, tagHaloAlpha)
                    maskFilter = BlurMaskFilter(5.2f * dScale, BlurMaskFilter.Blur.NORMAL)
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }
        nc.drawText(
            tagText, tagX, tagY + 0.9f * dScale,
            Paint(tagPaint).apply {
                color = argb(0f, 0f, 0f, tagShadowAlpha)
                maskFilter = BlurMaskFilter(3.2f * dScale, BlurMaskFilter.Blur.NORMAL)
            }
        )
        nc.drawText(
            tagText, tagX, tagY,
            Paint(tagPaint).apply {
                shader = LinearGradient(
                    0f, topY, 0f, botY,
                    intArrayOf(
                        argb(pR, pG, pB, tagAlpha),
                        argb(skyTintR, skyTintG, skyTintB, tagAlpha * 0.54f),
                        argb(pR, pG, pB, tagAlpha * 0.78f)
                    ),
                    floatArrayOf(0f, 0.50f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
        )
        if (!isInkWashDay) {
            nc.drawText(
                tagText, tagX, tagY,
                Paint(tagPaint).apply {
                    shader = LinearGradient(
                        0f, topY, 0f, botY,
                        intArrayOf(argb(pR, pG, pB, tagSpecAlpha * 1.4f), argb(pR, pG, pB, 0.01f)),
                        floatArrayOf(0f, 0.55f),
                        Shader.TileMode.CLAMP
                    )
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }

        // ── 2. Delicate Translucent Center Dot ──
        nc.drawText(
            dotText, dotX, dotY + 0.8f * dScale,
            Paint(dotPaint).apply {
                color = argb(0f, 0f, 0f, tagShadowAlpha * 0.8f)
                maskFilter = BlurMaskFilter(2.5f * dScale, BlurMaskFilter.Blur.NORMAL)
            }
        )
        nc.drawText(
            dotText, dotX, dotY,
            Paint(dotPaint).apply { color = argb(pR, pG, pB, dotAlpha) }
        )

        // ── 3. Translucent Liquid Glass Hero Numeral + Elevated % (hollow crystal center!) ──
        if (!isInkWashDay) {
            nc.drawText(
                numText, numX, baselineY,
                Paint(numPaint).apply {
                    color = argb(warmR, warmG, warmB, if (isDimmed) 0.14f else 0.26f)
                    maskFilter = BlurMaskFilter(6.5f * dScale, BlurMaskFilter.Blur.NORMAL)
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }
        nc.drawText(
            numText, numX, baselineY + 0.9f * dScale,
            Paint(numPaint).apply {
                color = argb(0f, 0f, 0f, if (isInkWashDay) 0.04f else 0.08f)
                maskFilter = BlurMaskFilter(3.4f * dScale, BlurMaskFilter.Blur.NORMAL)
            }
        )
        // Hollow/refractive translucent glass core: bright top/bottom meniscus, airy ~0.26 sky-tinted center!
        nc.drawText(
            numText, numX, baselineY,
            Paint(numPaint).apply {
                shader = LinearGradient(
                    0f, topY, 0f, botY,
                    intArrayOf(
                        argb(coreR, coreG, coreB, numAlpha * 0.96f),
                        argb(skyTintR, skyTintG, skyTintB, numAlpha * (if (isInkWashDay) 0.68f else 0.38f)),
                        argb(coreR, coreG, coreB, numAlpha * 0.82f)
                    ),
                    floatArrayOf(0f, 0.50f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
        )
        if (!isInkWashDay) {
            // Whisper-thin specular glass edge bevel + top additive sheen (gives carved crystal clarity!)
            nc.drawText(
                numText, numX, baselineY,
                Paint(numPaint).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 0.72f * dScale
                    shader = LinearGradient(
                        0f, topY, 0f, botY,
                        intArrayOf(
                            argb(1f, 1f, 1f, if (isDimmed) 0.24f else 0.40f),
                            argb(skyTintR, skyTintG, skyTintB, if (isDimmed) 0.06f else 0.12f),
                            argb(1f, 1f, 1f, if (isDimmed) 0.16f else 0.26f)
                        ),
                        floatArrayOf(0f, 0.52f, 1f),
                        Shader.TileMode.CLAMP
                    )
                    blendMode = AndroidBlendMode.PLUS
                }
            )
            nc.drawText(
                numText, numX, baselineY,
                Paint(numPaint).apply {
                    shader = LinearGradient(
                        0f, topY, 0f, botY,
                        intArrayOf(
                            argb(1f, 1f, 1f, if (isDimmed) 0.18f else 0.32f),
                            argb(1f, 1f, 1f, 0.02f)
                        ),
                        floatArrayOf(0f, 0.56f),
                        Shader.TileMode.CLAMP
                    )
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }

        // Elevated `%` glyph matching the same translucent crystal meniscus
        if (!isInkWashDay) {
            nc.drawText(
                pctText, pctX, pctY,
                Paint(pctPaint).apply {
                    color = argb(warmR, warmG, warmB, if (isDimmed) 0.10f else 0.18f)
                    maskFilter = BlurMaskFilter(4.2f * dScale, BlurMaskFilter.Blur.NORMAL)
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }
        nc.drawText(
            pctText, pctX, pctY,
            Paint(pctPaint).apply {
                shader = LinearGradient(
                    0f, topY, 0f, botY,
                    intArrayOf(
                        argb(coreR, coreG, coreB, numAlpha * 0.88f),
                        argb(skyTintR, skyTintG, skyTintB, numAlpha * 0.44f),
                        argb(coreR, coreG, coreB, numAlpha * 0.74f)
                    ),
                    floatArrayOf(0f, 0.50f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
        )
        if (!isInkWashDay) {
            nc.drawText(
                pctText, pctX, pctY,
                Paint(pctPaint).apply {
                    color = argb(1f, 1f, 1f, if (isDimmed) 0.14f else 0.24f)
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }

        // ── 4. 3-Pass Translucent VibrantGlassCaption (`AGY · 4d 18h · DEMO`) ──
        val caption = buildString {
            append(providerLabel.uppercase())
            append("  ·  ")
            append(countdownText)
            if (isDemo) append("  ·  DEMO")
        }
        val capY = baselineY + 26f * dScale
        val capBase = makeTextPaint(captionFace, 12.2f * dScale, 0.22f).apply {
            textAlign = Paint.Align.CENTER
        }
        val capAlpha = if (isDimmed) 0.44f else 0.62f
        if (!isInkWashDay) {
            nc.drawText(
                caption, w * 0.5f, capY,
                Paint(capBase).apply {
                    color = argb(pR, pG, pB, capAlpha * 0.42f)
                    maskFilter = BlurMaskFilter(3.0f * dScale, BlurMaskFilter.Blur.NORMAL)
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }
        nc.drawText(
            caption, w * 0.5f, capY,
            Paint(capBase).apply {
                color = argb(coreR, coreG, coreB, capAlpha * (if (isInkWashDay) 0.92f else 0.74f))
            }
        )
        if (!isInkWashDay) {
            nc.drawText(
                caption, w * 0.5f, capY,
                Paint(capBase).apply {
                    color = argb(1f, 1f, 1f, capAlpha * 0.34f)
                    blendMode = AndroidBlendMode.PLUS
                }
            )
        }
    }
}
