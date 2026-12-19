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
    val isPureGlass = renderStyle == MountainRenderStyle.LIQUID_GLASS
    val isMonetGlass = renderStyle == MountainRenderStyle.EASTERN_SHANSHUI ||
        renderStyle == MountainRenderStyle.MONET_PRISM

    // Translucent atmospheric sky wash lets PICO OS 6 frosted glass breathe through the card
    val skyBrush = when {
        isPureGlass -> Brush.verticalGradient(
            colors = listOf(
                Color(0x149CC9F5),
                Color(0x1E1B2A48),
                Color(0x2C10182C)
            )
        )
        isMonetGlass -> Brush.verticalGradient(
            colors = listOf(
                Color(0x2E182442),
                Color(0x3A2E3A64),
                Color(0x4C513D58)
            )
        )
        renderStyle == MountainRenderStyle.UKIYO_E -> Brush.verticalGradient(
            colors = listOf(
                Color(0x5A142C4A),
                Color(0x52214060),
                Color(0x3ADCCCB4)
            )
        )
        else -> Brush.verticalGradient(
            colors = listOf(
                Color(0x480A1020),
                Color(0x5817233D),
                Color(0x642B2235)
            )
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

private fun alpenglowSmoothstep(raw: Double): Double {
    val t = max(0.0, min(1.0, raw))
    return t * t * (3.0 - 2.0 * t)
}

/**
 * Exact Kotlin port of `alpenglowMaskStops` from `Sources/MountainViews.swift`, producing a
 * 36-step cubic-eased alpha ramp so quota transitions softly dissolve instead of cutting flat.
 */
private fun buildAlpenglowMaskStops(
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
