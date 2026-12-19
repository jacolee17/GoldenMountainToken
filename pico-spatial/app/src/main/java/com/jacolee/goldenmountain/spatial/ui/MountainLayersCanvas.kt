package com.jacolee.goldenmountain.spatial.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.jacolee.goldenmountain.spatial.model.CelestialAccentStyle
import com.jacolee.goldenmountain.spatial.model.EmptyPeakStyle
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.FrameShapeStyle
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

/**
 * Loads synced 768x768 / 800x800 aligned RGBA mountain layers from `app/src/main/assets/peaks/`
 * and matches the native macOS alpenglow rendering:
 * - Uses cubic smoothstep vertical alpha masking (`alpenglowMaskStops` + `BlendMode.DstIn`)
 *   instead of a hard horizontal `clipRect`.
 * - Keeps painterly/woodblock styles (`B/D/E/F/G/H`) paired with a twilight color-graded version
 *   of the *same* artwork PNG rather than leaking photorealistic `cold` rock beneath the summit.
 * - Keeps `C 玻璃` and sky layers translucent so PICO OS 6 frosted glass shows through.
 * - Places the square artwork stack in a `1:1` bottom-aligned box so silhouettes never crop.
 */
@Composable
fun MountainLayersCanvas(
    peak: FamousMountainPeak,
    renderStyle: MountainRenderStyle,
    frameShape: FrameShapeStyle,
    emptyPeakStyle: EmptyPeakStyle,
    celestialStyle: CelestialAccentStyle,
    quotaFraction: Float,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val shape = when (frameShape) {
        FrameShapeStyle.CIRCLE -> CircleShape
        FrameShapeStyle.SQUIRCLE -> RoundedCornerShape(32.dp)
        FrameShapeStyle.TALL_CARD -> RoundedCornerShape(28.dp)
    }

    var coldBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }
    var goldenBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }
    var styleBitmap by remember(peak, renderStyle) { mutableStateOf<Bitmap?>(null) }
    var voidBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }
    var ridgeBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }

    LaunchedEffect(peak, renderStyle) {
        withContext(Dispatchers.IO) {
            fun loadOrNull(suffix: String): Bitmap? = runCatching {
                context.assets.open(peak.assetPath(suffix)).use { BitmapFactory.decodeStream(it) }
            }.getOrNull()

            coldBitmap = loadOrNull("cold")
            goldenBitmap = loadOrNull("golden")
            styleBitmap = loadOrNull(renderStyle.assetSuffix) ?: loadOrNull("golden")
            voidBitmap = loadOrNull("void")
            ridgeBitmap = loadOrNull("ridge")
        }
    }

    val clampedQuota = quotaFraction.coerceIn(0f, 1f)

    // Ported from Sources/MountainThemePalette.swift: rich opaque skies for A/D/E/F/G,
    // smoky crystal-glass veils for B/C/H so PICO OS 6's bright-gray frosted window never washes out the sky.
    val skyBrush = remember(renderStyle, peak.isPinkAlpenglow, clampedQuota) {
        val (top, mid, horizon) = macOsSkyStops(renderStyle, peak.isPinkAlpenglow, clampedQuota)
        Brush.verticalGradient(
            0.0f to top,
            0.52f to mid,
            0.94f to horizon
        )
    }

    // Build macOS-parity smoothstep vertical alpha masks aligned to 1:1 PNG coordinates
    val mirrorMetrics = peak.mirrorLakeMetrics
    val isMirrorLake = mirrorMetrics != null
    val shoreNorm = mirrorMetrics?.shoreNorm ?: 0.654
    val snowBaseNorm = mirrorMetrics?.snowBaseNorm ?: peak.foregroundSnowBaseNorm
    val reflBottomNorm = mirrorMetrics?.reflBottomNorm
    val effectivePeakTop = peak.peakTopNormalized

    val warmStops = remember(clampedQuota, effectivePeakTop, isMirrorLake, shoreNorm, snowBaseNorm, reflBottomNorm) {
        buildAlpenglowMaskStops(
            fraction = clampedQuota.toDouble(),
            effectivePeakTop = effectivePeakTop,
            isMirrorLake = isMirrorLake,
            shoreNorm = shoreNorm,
            snowBaseNorm = snowBaseNorm,
            reflBottomNorm = reflBottomNorm,
            inverted = false
        )
    }
    val unlitStops = remember(clampedQuota, effectivePeakTop, isMirrorLake, shoreNorm, snowBaseNorm, reflBottomNorm) {
        buildAlpenglowMaskStops(
            fraction = clampedQuota.toDouble(),
            effectivePeakTop = effectivePeakTop,
            isMirrorLake = isMirrorLake,
            shoreNorm = shoreNorm,
            snowBaseNorm = snowBaseNorm,
            reflBottomNorm = reflBottomNorm,
            inverted = true
        )
    }

    // Twilight indigo color filter used for unlit bases of painterly/woodblock styles
    val twilightFilter = remember {
        ColorFilter.colorMatrix(
            ColorMatrix(
                floatArrayOf(
                    0.34f, 0.08f, 0.06f, 0f, -12f,
                    0.06f, 0.42f, 0.12f, 0f, -4f,
                    0.08f, 0.16f, 0.68f, 0f, 18f,
                    0f,    0f,    0f,    1f, 0f
                )
            )
        )
    }
    val frostGlassFilter = remember {
        ColorFilter.colorMatrix(
            ColorMatrix(
                floatArrayOf(
                    0.72f, 0.14f, 0.18f, 0f, 24f,
                    0.10f, 0.80f, 0.22f, 0f, 34f,
                    0.12f, 0.22f, 0.96f, 0f, 52f,
                    0f,    0f,    0f,    1f, 0f
                )
            )
        )
    }

    Box(
        modifier = modifier
            .clip(shape)
            .background(skyBrush)
    ) {
        // Optional starry sky or soft solar corona behind summit
        Canvas(modifier = Modifier.fillMaxSize()) {
            when (celestialStyle) {
                CelestialAccentStyle.STARRY_SKY -> {
                    val stars = listOf(
                        0.16f to 0.14f, 0.28f to 0.22f, 0.44f to 0.11f,
                        0.62f to 0.18f, 0.78f to 0.12f, 0.85f to 0.25f,
                        0.36f to 0.29f, 0.71f to 0.27f, 0.54f to 0.08f,
                        0.21f to 0.31f
                    )
                    stars.forEachIndexed { idx, (rx, ry) ->
                        drawCircle(
                            color = Color.White.copy(alpha = if (idx % 2 == 0) 0.78f else 0.42f),
                            radius = if (idx % 3 == 0) 2.2f else 1.4f,
                            center = Offset(size.width * rx, size.height * ry)
                        )
                    }
                }
                CelestialAccentStyle.SUN_AND_MOON -> {
                    drawCircle(
                        brush = Brush.radialGradient(
                            colors = listOf(
                                Color(0xFFFFD88A).copy(alpha = 0.72f),
                                Color(0xFFFFA64D).copy(alpha = 0.0f)
                            ),
                            center = Offset(size.width * 0.74f, size.height * 0.20f),
                            radius = size.minDimension * 0.24f
                        ),
                        radius = size.minDimension * 0.24f,
                        center = Offset(size.width * 0.74f, size.height * 0.20f)
                    )
                }
                CelestialAccentStyle.MINIMAL -> Unit
            }
        }

        // Square 1:1 mountain layer container so PNG coords align 1:1 with alpenglowMaskStops
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
                .align(Alignment.BottomCenter)
        ) {
            if (coldBitmap != null && styleBitmap != null) {
                when (renderStyle) {
                    MountainRenderStyle.CINEMATIC_PHOTO -> {
                        val coldVisibility = min(1f, clampedQuota / 0.14f)
                        when (emptyPeakStyle) {
                            EmptyPeakStyle.FROSTED_SNOW -> {
                                voidBitmap?.let { bmp ->
                                    Image(
                                        bitmap = bmp.asImageBitmap(),
                                        contentDescription = "${peak.zhName} void",
                                        contentScale = ContentScale.Fit,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                                if (coldVisibility > 0.01f) {
                                    coldBitmap?.let { bmp ->
                                        Image(
                                            bitmap = bmp.asImageBitmap(),
                                            contentDescription = "${peak.zhName} cold",
                                            contentScale = ContentScale.Fit,
                                            alpha = coldVisibility,
                                            modifier = Modifier.fillMaxSize()
                                        )
                                    }
                                }
                            }
                            EmptyPeakStyle.OBSIDIAN_VOID -> {
                                voidBitmap?.let { bmp ->
                                    Image(
                                        bitmap = bmp.asImageBitmap(),
                                        contentDescription = "${peak.zhName} void",
                                        contentScale = ContentScale.Fit,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                            }
                            EmptyPeakStyle.HOLLOW_WIRE -> {
                                voidBitmap?.let { bmp ->
                                    Image(
                                        bitmap = bmp.asImageBitmap(),
                                        contentDescription = "${peak.zhName} void",
                                        contentScale = ContentScale.Fit,
                                        alpha = 0.26f,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                            }
                        }

                        if (clampedQuota > 0.005f) {
                            goldenBitmap?.let { bmp ->
                                Image(
                                    bitmap = bmp.asImageBitmap(),
                                    contentDescription = "${peak.zhName} golden",
                                    contentScale = ContentScale.Fit,
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .verticalAlphaMask(warmStops)
                                )
                            }
                        }

                        // Soft moonlight ridge outline faded over the unlit upper peak
                        ridgeBitmap?.let { bmp ->
                            val rimAlpha = if (emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE) {
                                if (clampedQuota < 0.985f) 0.90f else 0f
                            } else {
                                if (clampedQuota < 0.85f) ((0.85f - clampedQuota) / 0.85f) * 0.72f else 0f
                            }
                            if (rimAlpha > 0.01f) {
                                Image(
                                    bitmap = bmp.asImageBitmap(),
                                    contentDescription = null,
                                    contentScale = ContentScale.Fit,
                                    alpha = rimAlpha,
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .verticalAlphaMask(unlitStops)
                                )
                            }
                        }
                    }

                    MountainRenderStyle.LIQUID_GLASS -> {
                        // Pure translucent optical crystal peak letting OS 6 frosted glass shine through
                        voidBitmap?.let { bmp ->
                            Image(
                                bitmap = bmp.asImageBitmap(),
                                contentDescription = "${peak.zhName} glass body",
                                contentScale = ContentScale.Fit,
                                colorFilter = frostGlassFilter,
                                alpha = 0.30f,
                                modifier = Modifier.fillMaxSize()
                            )
                        }
                        if (clampedQuota > 0.005f) {
                            goldenBitmap?.let { bmp ->
                                Image(
                                    bitmap = bmp.asImageBitmap(),
                                    contentDescription = "${peak.zhName} glass glow",
                                    contentScale = ContentScale.Fit,
                                    alpha = 0.48f,
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .verticalAlphaMask(warmStops)
                                )
                            }
                        }
                        ridgeBitmap?.let { bmp ->
                            Image(
                                bitmap = bmp.asImageBitmap(),
                                contentDescription = null,
                                contentScale = ContentScale.Fit,
                                alpha = 0.78f,
                                modifier = Modifier.fillMaxSize()
                            )
                        }
                    }

                    else -> {
                        // Painterly / woodblock styles (B/D/E/F/G/H): match unlit base to the SAME artwork PNG!
                        val artwork = styleBitmap!!
                        val litAlpha = when (renderStyle) {
                            MountainRenderStyle.MONET_PRISM -> 0.78f
                            MountainRenderStyle.EASTERN_SHANSHUI -> 0.88f
                            else -> 1.0f
                        }
                        val baseAlpha = when (emptyPeakStyle) {
                            EmptyPeakStyle.OBSIDIAN_VOID -> 0.78f
                            EmptyPeakStyle.HOLLOW_WIRE -> 0.45f
                            EmptyPeakStyle.FROSTED_SNOW -> 0.90f * litAlpha
                        }
                        Image(
                            bitmap = artwork.asImageBitmap(),
                            contentDescription = "${peak.zhName} twilight base",
                            contentScale = ContentScale.Fit,
                            colorFilter = twilightFilter,
                            alpha = baseAlpha,
                            modifier = Modifier.fillMaxSize()
                        )
                        if (clampedQuota > 0.005f) {
                            Image(
                                bitmap = artwork.asImageBitmap(),
                                contentDescription = "${peak.zhName} ${renderStyle.zhName}",
                                contentScale = ContentScale.Fit,
                                alpha = litAlpha,
                                modifier = Modifier
                                    .fillMaxSize()
                                    .verticalAlphaMask(warmStops)
                            )
                        }
                        if (renderStyle.usesOpticalGlass || emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE) {
                            ridgeBitmap?.let { bmp ->
                                Image(
                                    bitmap = bmp.asImageBitmap(),
                                    contentDescription = null,
                                    contentScale = ContentScale.Fit,
                                    alpha = if (emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE) 0.75f else 0.30f,
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .verticalAlphaMask(unlitStops)
                                )
                            }
                        }
                    }
                }

                // Whisper-subtle atmospheric alpenglow band along the quota terminator (no hard edge)
                if (clampedQuota in 0.03f..0.97f) {
                    val baseNorm = (snowBaseNorm ?: 1.0).toFloat()
                    val span = max(0.05f, baseNorm - effectivePeakTop.toFloat())
                    val lineY = baseNorm - clampedQuota * span
                    Canvas(modifier = Modifier.fillMaxSize()) {
                        val centerY = size.height * lineY
                        val bandHalf = size.height * 0.045f
                        val glowColor = if (peak.isPinkAlpenglow) Color(0xFFFF9AB2) else Color(0xFFFFCF78)
                        drawRect(
                            brush = Brush.verticalGradient(
                                colors = listOf(
                                    Color.Transparent,
                                    glowColor.copy(alpha = 0.16f),
                                    Color.Transparent
                                ),
                                startY = centerY - bandHalf,
                                endY = centerY + bandHalf
                            )
                        )
                    }
                }
            } else {
                // Graceful fallback silhouette before running `./scripts/sync_assets.sh`
                Canvas(modifier = Modifier.fillMaxSize()) {
                    val w = size.width
                    val h = size.height
                    val peakY = h * peak.peakTopNormalized.toFloat()
                    val mountainPath = Path().apply {
                        moveTo(0f, h)
                        lineTo(w * 0.14f, h * 0.68f)
                        lineTo(w * 0.34f, h * 0.52f)
                        lineTo(w * 0.52f, peakY)
                        lineTo(w * 0.72f, h * 0.50f)
                        lineTo(w * 0.88f, h * 0.67f)
                        lineTo(w, h)
                        close()
                    }
                    drawPath(mountainPath, color = Color(0x661F2B44))
                    val litTop = h * (1f - clampedQuota * 0.72f)
                    clipRect(left = 0f, top = peakY, right = w, bottom = h) {
                        val glowColor = if (peak.isPinkAlpenglow) Color(0xFFFF8AA8) else Color(0xFFFFB84D)
                        drawPath(
                            mountainPath,
                            brush = Brush.verticalGradient(
                                colors = listOf(glowColor, glowColor.copy(alpha = 0.25f), Color.Transparent),
                                startY = peakY,
                                endY = litTop.coerceAtLeast(peakY + 40f)
                            )
                        )
                    }
                }
            }
        }

        // Optical glass Fresnel highlight sheen for glass styles
        if (renderStyle.usesOpticalGlass) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                drawRect(
                    brush = Brush.linearGradient(
                        colors = listOf(
                            Color(0x40DDF2FF),
                            Color(0x0AFFFFFF),
                            Color.Transparent,
                            Color(0x28FFD89A)
                        )
                    )
                )
            }
        }
    }
}

private fun Modifier.verticalAlphaMask(colorStops: Array<Pair<Float, Color>>): Modifier =
    this
        .graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
        .drawWithContent {
            drawContent()
            drawRect(
                brush = Brush.verticalGradient(colorStops = colorStops),
                blendMode = BlendMode.DstIn
            )
        }

internal fun alpenglowSmoothstep(raw: Double): Double {
    val t = max(0.0, min(1.0, raw))
    return t * t * (3.0 - 2.0 * t)
}

/**
 * Exact Kotlin port of `alpenglowMaskStops` from `Sources/MountainViews.swift`, producing a
 * 36-step cubic-eased alpha ramp so quota transitions softly dissolve instead of cutting flat.
 */
internal fun buildAlpenglowMaskStops(
    fraction: Double,
    effectivePeakTop: Double,
    isMirrorLake: Boolean,
    shoreNorm: Double = 0.654,
    snowBaseNorm: Double? = null,
    reflBottomNorm: Double? = null,
    inverted: Boolean = false
): Array<Pair<Float, Color>> {
    val steps = 36
    val clampedFrac = max(0.0, min(1.0, fraction))
    val edgeTaper = min(1.0, min(clampedFrac, 1.0 - clampedFrac) / 0.14)
    val lowFade = if (snowBaseNorm != null) min(1.0, clampedFrac / 0.14) else 1.0

    return Array(steps + 1) { i ->
        val y = i.toDouble() / steps.toDouble()
        val warmAlpha: Double = when {
            clampedFrac <= 0.002 -> 0.0
            clampedFrac >= 0.998 || (edgeTaper <= 0.001 && lowFade >= 0.999) ->
                if (clampedFrac >= 0.5) 1.0 else 0.0
            isMirrorLake -> {
                val mtnBase = snowBaseNorm ?: shoreNorm
                val spanMtn = max(0.05, mtnBase - effectivePeakTop)
                val spanRefl = max(0.05, (reflBottomNorm ?: (shoreNorm + spanMtn)) - shoreNorm)
                val mtnFillY = mtnBase - clampedFrac * spanMtn
                val reflFillY = shoreNorm + clampedFrac * spanRefl
                val fadeMtn = max(0.014, spanMtn * (if (snowBaseNorm != null) 0.28 else 0.24) * edgeTaper)
                val fadeRefl = max(0.014, spanRefl * (if (snowBaseNorm != null) 0.26 else 0.24) * edgeTaper)
                if (y <= shoreNorm) {
                    alpenglowSmoothstep((y - (mtnFillY - fadeMtn)) / (2.0 * fadeMtn)) * lowFade
                } else {
                    alpenglowSmoothstep(((reflFillY + fadeRefl) - y) / (2.0 * fadeRefl)) * lowFade
                }
            }
            snowBaseNorm != null -> {
                val spanSnow = max(0.05, snowBaseNorm - effectivePeakTop)
                val fillY = snowBaseNorm - clampedFrac * spanSnow
                val fadeBand = max(0.016, spanSnow * 0.25 * edgeTaper)
                val snowWa = alpenglowSmoothstep((y - (fillY - fadeBand)) / (2.0 * fadeBand)) * lowFade
                val meadowWarm = min(1.0, max(0.0, clampedFrac.pow(0.72) * lowFade))
                when {
                    y <= snowBaseNorm - 0.015 -> snowWa
                    y >= snowBaseNorm + 0.035 -> meadowWarm
                    else -> {
                        val tb = alpenglowSmoothstep((y - (snowBaseNorm - 0.015)) / 0.050)
                        snowWa * (1.0 - tb) + meadowWarm * tb
                    }
                }
            }
            else -> {
                val fillNorm = 1.0 - clampedFrac * (1.0 - effectivePeakTop)
                val fadeUp = max(0.035, 0.125 * edgeTaper)
                val fadeDown = max(0.030, 0.105 * edgeTaper)
                val yTop = fillNorm - fadeUp
                val yBot = fillNorm + fadeDown
                alpenglowSmoothstep((y - yTop) / max(0.004, yBot - yTop))
            }
        }
        val finalAlpha = if (inverted) {
            if (isMirrorLake && y > shoreNorm) 0.0 else (1.0 - warmAlpha)
        } else {
            warmAlpha
        }
        y.toFloat() to Color.White.copy(alpha = finalAlpha.toFloat().coerceIn(0f, 1f))
    }
}

private fun lerpColor(a: Color, b: Color, t: Float): Color {
    val k = t.coerceIn(0f, 1f)
    return Color(
        red = a.red + (b.red - a.red) * k,
        green = a.green + (b.green - a.green) * k,
        blue = a.blue + (b.blue - a.blue) * k,
        alpha = a.alpha + (b.alpha - a.alpha) * k
    )
}

private fun daylight3(night: Color, dusk: Color, dawn: Color, level: Float): Color {
    val k = level.coerceIn(0f, 1f)
    return if (k < 0.5f) {
        lerpColor(night, dusk, k / 0.5f)
    } else {
        lerpColor(dusk, dawn, (k - 0.5f) / 0.5f)
    }
}

internal fun macOsSkyStops(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Triple<Color, Color, Color> {
    if (style == MountainRenderStyle.LIQUID_GLASS) {
        val top = daylight3(
            night = Color(0.03f, 0.05f, 0.12f, 0.56f),
            dusk = Color(0.16f, 0.20f, 0.36f, 0.48f),
            dawn = Color(0.24f, 0.44f, 0.70f, 0.42f),
            level = daylight
        )
        val mid = daylight3(
            night = Color(0.05f, 0.09f, 0.19f, 0.52f),
            dusk = Color(0.32f, 0.27f, 0.44f, 0.44f),
            dawn = Color(0.62f, 0.70f, 0.84f, 0.34f),
            level = daylight
        )
        val horizon = daylight3(
            night = Color(0.08f, 0.12f, 0.24f, 0.58f),
            dusk = Color(0.56f, 0.38f, 0.42f, 0.48f),
            dawn = Color(0.84f, 0.72f, 0.60f, 0.36f),
            level = daylight
        )
        return Triple(top, mid, horizon)
    }

    if (style == MountainRenderStyle.EASTERN_SHANSHUI || style == MountainRenderStyle.MONET_PRISM) {
        val glassAlpha = if (style == MountainRenderStyle.MONET_PRISM) 0.70f else 0.78f
        val top = daylight3(
            night = Color(0.055f, 0.078f, 0.185f, glassAlpha),
            dusk = Color(0.205f, 0.255f, 0.465f, glassAlpha),
            dawn = Color(0.215f, 0.365f, 0.615f, glassAlpha),
            level = daylight
        )
        val mid = daylight3(
            night = Color(0.095f, 0.125f, 0.255f, glassAlpha),
            dusk = if (isPinkAlpenglow) Color(0.745f, 0.565f, 0.725f, glassAlpha) else Color(0.685f, 0.615f, 0.765f, glassAlpha),
            dawn = Color(0.805f, 0.835f, 0.905f, glassAlpha),
            level = daylight
        )
        val horizon = daylight3(
            night = Color(0.145f, 0.165f, 0.305f, glassAlpha),
            dusk = Color(0.84f, 0.64f, 0.60f, glassAlpha),
            dawn = Color(0.95f, 0.82f, 0.74f, glassAlpha),
            level = daylight
        )
        return Triple(top, mid, horizon)
    }

    return when (style) {
        MountainRenderStyle.THANGKA -> Triple(
            daylight3(Color(0.025f, 0.025f, 0.045f), Color(0.07f, 0.11f, 0.24f), Color(0.08f, 0.16f, 0.36f), daylight),
            daylight3(Color(0.035f, 0.032f, 0.062f), Color(0.15f, 0.13f, 0.26f), Color(0.12f, 0.28f, 0.44f), daylight),
            daylight3(Color(0.09f, 0.07f, 0.11f), Color(0.46f, 0.28f, 0.26f), Color(0.68f, 0.48f, 0.30f), daylight)
        )
        MountainRenderStyle.UKIYO_E -> Triple(
            daylight3(Color(0.050f, 0.125f, 0.235f), Color(0.785f, 0.425f, 0.345f), Color(0.105f, 0.295f, 0.445f), daylight),
            daylight3(Color(0.095f, 0.215f, 0.355f), Color(0.945f, 0.725f, 0.515f), Color(0.885f, 0.870f, 0.770f), daylight),
            daylight3(Color(0.145f, 0.265f, 0.405f), Color(0.960f, 0.855f, 0.695f), Color(0.955f, 0.915f, 0.815f), daylight)
        )
        MountainRenderStyle.INK_WASH -> Triple(
            daylight3(Color(0.046f, 0.054f, 0.070f), Color(0.212f, 0.228f, 0.240f), Color(0.235f, 0.252f, 0.258f), daylight),
            daylight3(Color(0.092f, 0.114f, 0.148f), Color(0.810f, 0.802f, 0.775f), Color(0.935f, 0.922f, 0.888f), daylight),
            daylight3(Color(0.145f, 0.165f, 0.195f), Color(0.885f, 0.865f, 0.820f), Color(0.960f, 0.948f, 0.916f), daylight)
        )
        MountainRenderStyle.GONGBI -> Triple(
            daylight3(Color(0.042f, 0.092f, 0.135f), Color(0.165f, 0.235f, 0.285f), Color(0.125f, 0.258f, 0.298f), daylight),
            daylight3(Color(0.095f, 0.180f, 0.235f), Color(0.795f, 0.715f, 0.585f), Color(0.865f, 0.810f, 0.685f), daylight),
            daylight3(Color(0.155f, 0.245f, 0.290f), Color(0.890f, 0.785f, 0.650f), Color(0.935f, 0.875f, 0.765f), daylight)
        )
        else -> Triple(
            daylight3(
                night = if (isPinkAlpenglow) Color(0.04f, 0.045f, 0.10f) else Color(0.02f, 0.04f, 0.08f),
                dusk = if (isPinkAlpenglow) Color(0.14f, 0.18f, 0.37f) else Color(0.09f, 0.22f, 0.45f),
                dawn = if (isPinkAlpenglow) Color(0.25f, 0.35f, 0.59f) else Color(0.07f, 0.28f, 0.52f),
                level = daylight
            ),
            daylight3(
                night = if (isPinkAlpenglow) Color(0.065f, 0.07f, 0.14f) else Color(0.05f, 0.08f, 0.14f),
                dusk = if (isPinkAlpenglow) Color(0.36f, 0.30f, 0.48f) else Color(0.24f, 0.25f, 0.38f),
                dawn = if (isPinkAlpenglow) Color(0.51f, 0.52f, 0.70f) else Color(0.22f, 0.46f, 0.66f),
                level = daylight
            ),
            daylight3(
                night = if (isPinkAlpenglow) Color(0.14f, 0.12f, 0.22f) else Color(0.11f, 0.15f, 0.26f),
                dusk = if (isPinkAlpenglow) Color(0.76f, 0.46f, 0.48f) else Color(0.72f, 0.44f, 0.30f),
                dawn = if (isPinkAlpenglow) Color(0.95f, 0.72f, 0.66f) else Color(0.94f, 0.72f, 0.48f),
                level = daylight
            )
        )
    }
}

