package com.jacolee.goldenmountain.spatial.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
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
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.jacolee.goldenmountain.spatial.model.CelestialAccentStyle
import com.jacolee.goldenmountain.spatial.model.EmptyPeakStyle
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.FrameShapeStyle
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin

private data class WidgetSuperResImages(
    val cold: ImageBitmap?,
    val golden: ImageBitmap?,
    val style: ImageBitmap?,
    val voidImg: ImageBitmap?,
    val ridge: ImageBitmap?
)

/**
 * Loads synced 768x768 / 800x800 aligned RGBA mountain layers from `app/src/main/assets/peaks/`,
 * super-resolves them to **`2048×2048` via Catmull-Rom bicubic + dual-scale AMD FidelityFX CAS**,
 * and renders macOS-caliber optical quality on PICO Space Pro micro-OLED displays:
 * - GPU AGSL `RuntimeShader` alpine sky with sub-LSB IGN dithering (zero 8-bit sky banding).
 * - `FilterQuality.High` mipmapped/bicubic sampling across every mountain & ridge layer.
 * - Multi-BlendMode mountain lighting (`SrcAtop` rear trough, `Overlay` facet relief,
 *   `Screen` directional alpenglow/moonlight, `Plus` terminator scatter & etched ridge rim).
 * - Analytical SDF AGSL Liquid Glass bezel rim with Fresnel sheen & Cauchy RGB edge dispersion.
 * - Gentle 12fps sinusoidal starfield twinkle & glass caustic drift (idle 0fps on static scenes).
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
    val density = LocalDensity.current
    val cornerRadiusDp = when (frameShape) {
        FrameShapeStyle.CIRCLE -> 200.dp
        FrameShapeStyle.SQUIRCLE -> 36.dp
        FrameShapeStyle.TALL_CARD -> 32.dp
    }
    val cornerRadiusPx = with(density) { cornerRadiusDp.toPx() }
    val shape = when (frameShape) {
        FrameShapeStyle.CIRCLE -> CircleShape
        FrameShapeStyle.SQUIRCLE -> RoundedCornerShape(36.dp)
        FrameShapeStyle.TALL_CARD -> RoundedCornerShape(32.dp)
    }

    var coldImage by remember(peak) { mutableStateOf<ImageBitmap?>(null) }
    var goldenImage by remember(peak) { mutableStateOf<ImageBitmap?>(null) }
    var styleImage by remember(peak, renderStyle) { mutableStateOf<ImageBitmap?>(null) }
    var voidImage by remember(peak) { mutableStateOf<ImageBitmap?>(null) }
    var ridgeImage by remember(peak) { mutableStateOf<ImageBitmap?>(null) }

    LaunchedEffect(peak, renderStyle) {
        val loaded = withContext(Dispatchers.IO) {
            fun loadSuperRes(suffix: String, sharpen: Boolean = true): ImageBitmap? {
                val repaired = PeakAssetEnhancer.loadRepairedSource(context, peak, suffix) ?: return null
                val hi = PeakAssetEnhancer.upscaleBicubic(repaired, PeakAssetEnhancer.WIDGET_RENDER_SIZE)
                if (sharpen) {
                    PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi, sharpness = 0.90f, stride = 1)
                    PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi, sharpness = 0.45f, stride = 2)
                }
                return hi.asImageBitmap()
            }

            ensureActive()
            val cImg = coldImage ?: loadSuperRes("cold")
            ensureActive()
            val gImg = goldenImage ?: loadSuperRes("golden")
            ensureActive()
            val sImg = when (renderStyle.assetSuffix) {
                "golden" -> gImg
                "cold" -> cImg
                else -> loadSuperRes(renderStyle.assetSuffix) ?: gImg
            }
            ensureActive()
            val vImg = voidImage ?: loadSuperRes("void", sharpen = false)
            ensureActive()
            val rImg = ridgeImage ?: loadSuperRes("ridge", sharpen = false)

            WidgetSuperResImages(
                cold = cImg,
                golden = gImg,
                style = sImg,
                voidImg = vImg,
                ridge = rImg
            )
        }
        coldImage = loaded.cold
        goldenImage = loaded.golden
        styleImage = loaded.style
        voidImage = loaded.voidImg
        ridgeImage = loaded.ridge
    }

    val clampedQuota = quotaFraction.coerceIn(0f, 1f)
    val starStrength = if (clampedQuota >= 0.45f) 0f else ((0.45f - clampedQuota) / 0.45f).pow(1.25f)
    val shouldAnimate = (celestialStyle == CelestialAccentStyle.STARRY_SKY && starStrength > 0.02f) ||
        renderStyle.usesOpticalGlass
    var animPhase by remember { mutableFloatStateOf(0f) }
    LaunchedEffect(shouldAnimate) {
        if (!shouldAnimate) return@LaunchedEffect
        while (true) {
            delay(83L) // ~12fps silky ambient twinkle & glass sheen
            animPhase += 0.083f
        }
    }

    val (skyTop, skyMid, skyHorizon) = remember(renderStyle, peak.isPinkAlpenglow, clampedQuota) {
        macOsSkyStops(renderStyle, peak.isPinkAlpenglow, clampedQuota)
    }
    val fallbackSkyBrush = remember(skyTop, skyMid, skyHorizon) {
        Brush.verticalGradient(0.0f to skyTop, 0.52f to skyMid, 0.94f to skyHorizon)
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

    // Rich high-contrast cobalt twilight filter (prevents muddy gray shadows on painterly styles)
    val twilightFilter = remember {
        ColorFilter.colorMatrix(
            ColorMatrix(
                floatArrayOf(
                    0.30f, 0.04f, 0.04f, 0f, -18f,
                    0.04f, 0.40f, 0.08f, 0f, -10f,
                    0.06f, 0.14f, 0.80f, 0f, 10f,
                    0f,    0f,    0f,    1f, 0f
                )
            )
        )
    }
    // Crisp saturation + contrast lift for sunlit artwork & photo layers (counters OS 6 frosted haze)
    val vividLitFilter = remember {
        val sat = 1.24f
        val invSat = 1f - sat
        val rW = 0.213f * invSat
        val gW = 0.715f * invSat
        val bW = 0.072f * invSat
        val c = 1.08f
        val t = -128f * (c - 1f) + 3f
        ColorFilter.colorMatrix(
            ColorMatrix(
                floatArrayOf(
                    (rW + sat) * c, gW * c,         bW * c,         0f, t,
                    rW * c,         (gW + sat) * c, bW * c,         0f, t,
                    rW * c,         gW * c,         (bW + sat) * c, 0f, t,
                    0f,             0f,             0f,             1f, 0f
                )
            )
        )
    }
    val frostGlassFilter = remember {
        ColorFilter.colorMatrix(
            ColorMatrix(
                floatArrayOf(
                    0.66f, 0.10f, 0.18f, 0f, 8f,
                    0.08f, 0.78f, 0.24f, 0f, 22f,
                    0.12f, 0.24f, 1.08f, 0f, 44f,
                    0f,    0f,    0f,    1f, 0f
                )
            )
        )
    }

    val maskImage: ImageBitmap? = when (renderStyle) {
        MountainRenderStyle.CINEMATIC_PHOTO -> goldenImage ?: coldImage ?: voidImage
        MountainRenderStyle.LIQUID_GLASS -> voidImage ?: goldenImage
        else -> styleImage ?: goldenImage
    }

    Box(
        modifier = modifier.clip(shape)
    ) {
        // 1. GPU AGSL dithered alpine sky + integrated solar/lunar corona + twinkling starfield
        Canvas(modifier = Modifier.fillMaxSize()) {
            val auraStrength = if (clampedQuota > 0.30f && renderStyle != MountainRenderStyle.LIQUID_GLASS) {
                val baseAura = min(1f, (clampedQuota - 0.30f) / 0.70f)
                baseAura * when (renderStyle) {
                    MountainRenderStyle.INK_WASH -> 0.18f
                    MountainRenderStyle.MONET_PRISM -> 0.44f
                    else -> 0.56f
                }
            } else {
                0f
            }
            val auraColor = if (peak.isPinkAlpenglow) Color(0xFFFFC4C0) else Color(0xFFFFDE96)
            val nightMw = if (celestialStyle == CelestialAccentStyle.STARRY_SKY) starStrength * 0.32f else 0f

            val skyShader = MountainOpticalShaders.createAlpineSkyShader(
                widthPx = size.width,
                heightPx = size.height,
                top = skyTop,
                mid = skyMid,
                horizon = skyHorizon,
                auraColor = auraColor,
                auraStrength = auraStrength,
                nightMilkyWay = nightMw
            )
            if (skyShader != null) {
                drawRect(brush = ShaderBrush(skyShader))
            } else {
                drawRect(brush = fallbackSkyBrush)
            }

            when (celestialStyle) {
                CelestialAccentStyle.STARRY_SKY -> {
                    if (starStrength > 0.02f) {
                        val stars = listOf(
                            0.12f to 0.14f, 0.24f to 0.21f, 0.36f to 0.09f, 0.48f to 0.17f,
                            0.62f to 0.11f, 0.74f to 0.22f, 0.86f to 0.13f, 0.19f to 0.31f,
                            0.42f to 0.28f, 0.68f to 0.30f, 0.81f to 0.28f, 0.55f to 0.07f,
                            0.30f to 0.13f, 0.78f to 0.07f, 0.08f to 0.24f, 0.91f to 0.22f,
                            0.15f to 0.08f, 0.46f to 0.24f, 0.64f to 0.19f, 0.88f to 0.31f
                        )
                        stars.forEachIndexed { idx, (rx, ry) ->
                            val twinkle = 0.68f + 0.32f * sin(animPhase * (1.4f + (idx % 5) * 0.45f) + idx * 1.3f)
                            val alpha = ((if (idx % 3 == 0) 0.95f else 0.58f) * starStrength * twinkle).coerceIn(0f, 1f)
                            val center = Offset(size.width * rx, size.height * ry)
                            val r = if (idx % 4 == 0) 2.2f else if (idx % 2 == 0) 1.5f else 1.0f
                            if (idx % 4 == 0) {
                                drawCircle(
                                    brush = Brush.radialGradient(
                                        colors = listOf(
                                            Color(0xFFFFFFFF).copy(alpha = alpha * 0.75f),
                                            Color(0xFFBFD9FF).copy(alpha = alpha * 0.25f),
                                            Color.Transparent
                                        ),
                                        center = center,
                                        radius = r * 4.2f
                                    ),
                                    radius = r * 4.2f,
                                    center = center,
                                    blendMode = BlendMode.Plus
                                )
                            }
                            drawCircle(
                                color = Color(0xFFF6FAFF).copy(alpha = alpha),
                                radius = r,
                                center = center
                            )
                        }
                    }
                }
                CelestialAccentStyle.SUN_AND_MOON -> {
                    val center = Offset(size.width * 0.74f, size.height * 0.20f)
                    drawCircle(
                        brush = Brush.radialGradient(
                            colors = listOf(
                                Color(0xFFFFE4A4).copy(alpha = 0.80f),
                                Color(0xFFFFA64D).copy(alpha = 0.0f)
                            ),
                            center = center,
                            radius = size.minDimension * 0.25f
                        ),
                        radius = size.minDimension * 0.25f,
                        center = center,
                        blendMode = BlendMode.Screen
                    )
                }
                CelestialAccentStyle.MINIMAL -> Unit
            }
        }

        // BoxWithConstraints guarantees an EXACT 1:1 square at every window aspect ratio (zero Fuji stretching!)
        BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
            val squareSide = if (maxWidth < maxHeight) maxWidth else maxHeight
            Box(
                modifier = Modifier
                    .size(squareSide)
                    .align(Alignment.BottomCenter)
            ) {
                if (coldImage != null && styleImage != null) {
                    // Render mountain + Screen/Plus/Overlay optical lighting inside ONE offscreen layer,
                    // then cleanly DstIn-mask by the mountain silhouette alpha so the night sky stays velvety black.
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen)
                            .drawWithContent {
                                drawContent()
                                maskImage?.let { img ->
                                    val dstW = size.width.roundToInt().coerceAtLeast(1)
                                    val dstH = size.height.roundToInt().coerceAtLeast(1)
                                    drawImage(
                                        image = img,
                                        srcSize = IntSize(img.width, img.height),
                                        dstSize = IntSize(dstW, dstH),
                                        filterQuality = FilterQuality.High,
                                        blendMode = BlendMode.DstIn
                                    )
                                }
                            }
                    ) {
                        when (renderStyle) {
                            MountainRenderStyle.CINEMATIC_PHOTO -> {
                                val coldVisibility = min(1f, clampedQuota / 0.14f)
                                when (emptyPeakStyle) {
                                    EmptyPeakStyle.FROSTED_SNOW -> {
                                        voidImage?.let { img ->
                                            Image(
                                                bitmap = img,
                                                contentDescription = "${peak.zhName} void",
                                                contentScale = ContentScale.Fit,
                                                filterQuality = FilterQuality.High,
                                                modifier = Modifier.fillMaxSize()
                                            )
                                        }
                                        if (coldVisibility > 0.01f) {
                                            coldImage?.let { img ->
                                                Image(
                                                    bitmap = img,
                                                    contentDescription = "${peak.zhName} cold",
                                                    contentScale = ContentScale.Fit,
                                                    filterQuality = FilterQuality.High,
                                                    alpha = coldVisibility,
                                                    modifier = Modifier.fillMaxSize()
                                                )
                                            }
                                        }
                                    }
                                    EmptyPeakStyle.OBSIDIAN_VOID -> {
                                        voidImage?.let { img ->
                                            Image(
                                                bitmap = img,
                                                contentDescription = "${peak.zhName} void",
                                                contentScale = ContentScale.Fit,
                                                filterQuality = FilterQuality.High,
                                                modifier = Modifier.fillMaxSize()
                                            )
                                        }
                                    }
                                    EmptyPeakStyle.HOLLOW_WIRE -> {
                                        voidImage?.let { img ->
                                            Image(
                                                bitmap = img,
                                                contentDescription = "${peak.zhName} void",
                                                contentScale = ContentScale.Fit,
                                                filterQuality = FilterQuality.High,
                                                alpha = 0.28f,
                                                modifier = Modifier.fillMaxSize()
                                            )
                                        }
                                    }
                                }

                                if (clampedQuota > 0.005f) {
                                    goldenImage?.let { img ->
                                        Image(
                                            bitmap = img,
                                            contentDescription = "${peak.zhName} golden",
                                            contentScale = ContentScale.Fit,
                                            filterQuality = FilterQuality.High,
                                            colorFilter = vividLitFilter,
                                            modifier = Modifier
                                                .fillMaxSize()
                                                .verticalAlphaMask(warmStops)
                                        )
                                    }
                                }
                            }

                            MountainRenderStyle.LIQUID_GLASS -> {
                                // Multi-pass vibrant optical glass body + glow
                                voidImage?.let { img ->
                                    Image(
                                        bitmap = img,
                                        contentDescription = "${peak.zhName} glass body",
                                        contentScale = ContentScale.Fit,
                                        filterQuality = FilterQuality.High,
                                        colorFilter = frostGlassFilter,
                                        alpha = 0.44f,
                                        modifier = Modifier.fillMaxSize()
                                    )
                                }
                                if (clampedQuota > 0.005f) {
                                    goldenImage?.let { img ->
                                        Image(
                                            bitmap = img,
                                            contentDescription = "${peak.zhName} glass glow",
                                            contentScale = ContentScale.Fit,
                                            filterQuality = FilterQuality.High,
                                            colorFilter = vividLitFilter,
                                            alpha = 0.62f,
                                            modifier = Modifier
                                                .fillMaxSize()
                                                .verticalAlphaMask(warmStops)
                                        )
                                    }
                                }
                            }

                            else -> {
                                // Painterly / woodblock styles (B/D/E/F/G/H): vivid lit artwork over rich cobalt twilight base
                                val artwork = styleImage!!
                                val litAlpha = when (renderStyle) {
                                    MountainRenderStyle.MONET_PRISM -> 0.88f
                                    MountainRenderStyle.EASTERN_SHANSHUI -> 0.94f
                                    else -> 1.0f
                                }
                                val baseAlpha = when (emptyPeakStyle) {
                                    EmptyPeakStyle.OBSIDIAN_VOID -> 0.86f
                                    EmptyPeakStyle.HOLLOW_WIRE -> 0.48f
                                    EmptyPeakStyle.FROSTED_SNOW -> 0.95f * litAlpha
                                }
                                Image(
                                    bitmap = artwork,
                                    contentDescription = "${peak.zhName} twilight base",
                                    contentScale = ContentScale.Fit,
                                    filterQuality = FilterQuality.High,
                                    colorFilter = twilightFilter,
                                    alpha = baseAlpha,
                                    modifier = Modifier.fillMaxSize()
                                )
                                if (clampedQuota > 0.005f) {
                                    Image(
                                        bitmap = artwork,
                                        contentDescription = "${peak.zhName} ${renderStyle.zhName}",
                                        contentScale = ContentScale.Fit,
                                        filterQuality = FilterQuality.High,
                                        colorFilter = vividLitFilter,
                                        alpha = litAlpha,
                                        modifier = Modifier
                                            .fillMaxSize()
                                            .verticalAlphaMask(warmStops)
                                    )
                                }
                            }
                        }

                        // Optical 5-pass multi-BlendMode sunlight, moonlight, crystal relief & terminator scatter (macOS parity!)
                        Canvas(modifier = Modifier.fillMaxSize()) {
                            val peakTopY = size.height * effectivePeakTop.toFloat()
                            val sunCenter = Offset(size.width * 0.46f, peakTopY + size.height * 0.05f)
                            val moonCenter = Offset(size.width * 0.74f, peakTopY + size.height * 0.04f)
                            val sunStrength = ((clampedQuota - 0.12f) / 0.88f).coerceIn(0f, 1f)
                            val lunarStrength = ((0.55f - clampedQuota) / 0.55f).coerceIn(0f, 1f)

                            // Pass 1 (SrcAtop): subtle deep-indigo rear trough anchoring lower valley contrast without alpha loss
                            val troughAlpha = if (renderStyle.usesOpticalGlass) 0.24f else 0.15f
                            drawRect(
                                brush = Brush.verticalGradient(
                                    0.0f to Color.Transparent,
                                    0.62f to Color.Transparent,
                                    1.0f to Color(0xFF0E1832).copy(alpha = troughAlpha)
                                ),
                                blendMode = BlendMode.SrcAtop
                            )

                            // Pass 2 (Overlay): sculpted facet contrast relief amplifying crystal planes
                            if (renderStyle.usesOpticalGlass) {
                                drawRect(
                                    brush = Brush.linearGradient(
                                        colors = listOf(
                                            Color(0x52DDF4FF),
                                            Color(0x18FFFFFF),
                                            Color(0x320C1930),
                                            Color(0x44FFD288)
                                        )
                                    ),
                                    blendMode = BlendMode.Overlay
                                )
                            }

                            // Pass 3 (Screen): sunlit snow-crest highlight + directional warm alpenglow bloom
                            if (sunStrength > 0.01f) {
                                val core = if (peak.isPinkAlpenglow) Color(0xFFFFB4B0) else Color(0xFFFFD878)
                                val edge = if (peak.isPinkAlpenglow) Color(0xFFF06C84) else Color(0xFFFF963C)
                                val gain = if (renderStyle == MountainRenderStyle.INK_WASH) 0.16f else 0.32f
                                drawCircle(
                                    brush = Brush.radialGradient(
                                        colors = listOf(
                                            core.copy(alpha = gain * sunStrength),
                                            edge.copy(alpha = gain * 0.52f * sunStrength),
                                            Color.Transparent
                                        ),
                                        center = sunCenter,
                                        radius = size.minDimension * 0.58f
                                    ),
                                    radius = size.minDimension * 0.58f,
                                    center = sunCenter,
                                    blendMode = BlendMode.Screen
                                )
                            }

                            // Screen-blended silvery moonlight glint across nocturnal upper ridges
                            if (lunarStrength > 0.01f) {
                                drawCircle(
                                    brush = Brush.radialGradient(
                                        colors = listOf(
                                            Color(0xFFC7E4FF).copy(alpha = 0.26f * lunarStrength),
                                            Color(0xFF5D92CF).copy(alpha = 0.12f * lunarStrength),
                                            Color.Transparent
                                        ),
                                        center = moonCenter,
                                        radius = size.minDimension * 0.55f
                                    ),
                                    radius = size.minDimension * 0.55f,
                                    center = moonCenter,
                                    blendMode = BlendMode.Screen
                                )
                            }

                            // Pass 4 (Plus Lighter): sunrise terminator scatter ribbon along the live quota edge
                            if (clampedQuota in 0.03f..0.97f) {
                                val baseNorm = (snowBaseNorm ?: 1.0).toFloat()
                                val span = max(0.05f, baseNorm - effectivePeakTop.toFloat())
                                val lineY = baseNorm - clampedQuota * span
                                val centerY = size.height * lineY
                                val bandHalf = size.height * 0.055f
                                val glowColor = if (peak.isPinkAlpenglow) Color(0xFFFF9AB2) else Color(0xFFFFC966)
                                drawRect(
                                    brush = Brush.verticalGradient(
                                        colors = listOf(
                                            Color.Transparent,
                                            glowColor.copy(alpha = 0.26f),
                                            Color.Transparent
                                        ),
                                        startY = centerY - bandHalf,
                                        endY = centerY + bandHalf
                                    ),
                                    blendMode = BlendMode.Plus
                                )
                            }
                        }
                    }

                    // Crisp moonlight / etched-crystal ridge rim drawn on top
                    ridgeImage?.let { img ->
                        val rimAlpha = when {
                            renderStyle == MountainRenderStyle.LIQUID_GLASS -> 0.88f
                            renderStyle == MountainRenderStyle.CINEMATIC_PHOTO && emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE ->
                                if (clampedQuota < 0.985f) 0.92f else 0f
                            renderStyle == MountainRenderStyle.CINEMATIC_PHOTO ->
                                if (clampedQuota < 0.85f) ((0.85f - clampedQuota) / 0.85f) * 0.78f else 0f
                            renderStyle.usesOpticalGlass || emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE ->
                                if (emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE) 0.80f else 0.34f
                            else -> 0f
                        }
                        if (rimAlpha > 0.01f) {
                            if (renderStyle == MountainRenderStyle.LIQUID_GLASS) {
                                // Pure etched-crystal specular ridge using additive Plus blend (macOS Liquid Glass parity)
                                Canvas(modifier = Modifier.fillMaxSize()) {
                                    val dstW = size.width.roundToInt().coerceAtLeast(1)
                                    val dstH = size.height.roundToInt().coerceAtLeast(1)
                                    drawImage(
                                        image = img,
                                        srcSize = IntSize(img.width, img.height),
                                        dstSize = IntSize(dstW, dstH),
                                        alpha = rimAlpha,
                                        filterQuality = FilterQuality.High,
                                        blendMode = BlendMode.Plus
                                    )
                                }
                            } else {
                                Image(
                                    bitmap = img,
                                    contentDescription = null,
                                    contentScale = ContentScale.Fit,
                                    filterQuality = FilterQuality.High,
                                    alpha = rimAlpha,
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .verticalAlphaMask(unlitStops)
                                )
                            }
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
        }

        // GPU AGSL analytical SDF hairline rim matching macOS 0.95pt border delicacy
        Canvas(modifier = Modifier.fillMaxSize()) {
            val accentColor = if (peak.isPinkAlpenglow) Color(0xFFFFA8B8) else Color(0xFFFFD080)
            val glassMode = if (renderStyle.usesOpticalGlass) 1.0f else 0.0f
            val rimShader = MountainOpticalShaders.createLiquidGlassRimShader(
                widthPx = size.width,
                heightPx = size.height,
                cornerRadiusPx = cornerRadiusPx,
                densityPx = density.density,
                glassMode = glassMode,
                phase = animPhase,
                accentColor = accentColor
            )
            if (rimShader != null) {
                drawRect(brush = ShaderBrush(rimShader))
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
        // Hold deep alpine night longer across 0%..30% so low-quota cards never look washed-out gray.
        val t = (k / 0.5f).pow(1.45f)
        lerpColor(night, dusk, t)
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
        // Smoked dark obsidian glass at night (0.84 alpha), opening cleanly into crystal daylight glass at dawn (0.46 alpha)
        val top = daylight3(
            night = Color(0.008f, 0.014f, 0.036f, 0.84f),
            dusk = Color(0.11f, 0.14f, 0.29f, 0.62f),
            dawn = Color(0.20f, 0.42f, 0.72f, 0.46f),
            level = daylight
        )
        val mid = daylight3(
            night = Color(0.016f, 0.028f, 0.068f, 0.80f),
            dusk = Color(0.26f, 0.21f, 0.39f, 0.56f),
            dawn = Color(0.58f, 0.68f, 0.86f, 0.38f),
            level = daylight
        )
        val horizon = daylight3(
            night = Color(0.030f, 0.048f, 0.104f, 0.82f),
            dusk = Color(0.54f, 0.32f, 0.38f, 0.58f),
            dawn = Color(0.86f, 0.72f, 0.56f, 0.42f),
            level = daylight
        )
        return Triple(top, mid, horizon)
    }

    if (style == MountainRenderStyle.EASTERN_SHANSHUI || style == MountainRenderStyle.MONET_PRISM) {
        val nightAlpha = if (style == MountainRenderStyle.MONET_PRISM) 0.88f else 0.92f
        val duskAlpha = if (style == MountainRenderStyle.MONET_PRISM) 0.76f else 0.84f
        val dawnAlpha = if (style == MountainRenderStyle.MONET_PRISM) 0.68f else 0.76f
        val top = daylight3(
            night = Color(0.014f, 0.022f, 0.062f, nightAlpha),
            dusk = Color(0.175f, 0.220f, 0.445f, duskAlpha),
            dawn = Color(0.185f, 0.355f, 0.635f, dawnAlpha),
            level = daylight
        )
        val mid = daylight3(
            night = Color(0.028f, 0.042f, 0.106f, nightAlpha),
            dusk = if (isPinkAlpenglow) Color(0.765f, 0.535f, 0.725f, duskAlpha) else Color(0.685f, 0.585f, 0.785f, duskAlpha),
            dawn = Color(0.815f, 0.835f, 0.925f, dawnAlpha),
            level = daylight
        )
        val horizon = daylight3(
            night = Color(0.048f, 0.064f, 0.140f, nightAlpha),
            dusk = Color(0.88f, 0.62f, 0.58f, duskAlpha),
            dawn = Color(0.97f, 0.82f, 0.72f, dawnAlpha),
            level = daylight
        )
        return Triple(top, mid, horizon)
    }

    return when (style) {
        MountainRenderStyle.THANGKA -> Triple(
            daylight3(Color(0.008f, 0.008f, 0.018f), Color(0.07f, 0.11f, 0.24f), Color(0.08f, 0.16f, 0.36f), daylight),
            daylight3(Color(0.015f, 0.014f, 0.032f), Color(0.15f, 0.13f, 0.26f), Color(0.12f, 0.28f, 0.44f), daylight),
            daylight3(Color(0.036f, 0.026f, 0.048f), Color(0.46f, 0.28f, 0.26f), Color(0.68f, 0.48f, 0.30f), daylight)
        )
        MountainRenderStyle.UKIYO_E -> Triple(
            daylight3(Color(0.014f, 0.036f, 0.084f), Color(0.785f, 0.425f, 0.345f), Color(0.095f, 0.295f, 0.465f), daylight),
            daylight3(Color(0.028f, 0.072f, 0.148f), Color(0.955f, 0.725f, 0.495f), Color(0.885f, 0.870f, 0.770f), daylight),
            daylight3(Color(0.052f, 0.105f, 0.188f), Color(0.970f, 0.855f, 0.675f), Color(0.960f, 0.915f, 0.805f), daylight)
        )
        MountainRenderStyle.INK_WASH -> Triple(
            daylight3(Color(0.014f, 0.018f, 0.028f), Color(0.185f, 0.200f, 0.218f), Color(0.220f, 0.238f, 0.246f), daylight),
            daylight3(Color(0.030f, 0.038f, 0.056f), Color(0.810f, 0.802f, 0.775f), Color(0.935f, 0.922f, 0.888f), daylight),
            daylight3(Color(0.056f, 0.068f, 0.090f), Color(0.885f, 0.865f, 0.820f), Color(0.960f, 0.948f, 0.916f), daylight)
        )
        MountainRenderStyle.GONGBI -> Triple(
            daylight3(Color(0.012f, 0.028f, 0.052f), Color(0.150f, 0.225f, 0.285f), Color(0.110f, 0.258f, 0.305f), daylight),
            daylight3(Color(0.028f, 0.062f, 0.098f), Color(0.795f, 0.715f, 0.575f), Color(0.865f, 0.810f, 0.680f), daylight),
            daylight3(Color(0.052f, 0.095f, 0.132f), Color(0.900f, 0.785f, 0.640f), Color(0.945f, 0.875f, 0.755f), daylight)
        )
        else -> Triple(
            daylight3(
                night = if (isPinkAlpenglow) Color(0.012f, 0.014f, 0.036f) else Color(0.008f, 0.014f, 0.034f),
                dusk = if (isPinkAlpenglow) Color(0.13f, 0.16f, 0.36f) else Color(0.08f, 0.20f, 0.44f),
                dawn = if (isPinkAlpenglow) Color(0.24f, 0.34f, 0.60f) else Color(0.06f, 0.28f, 0.54f),
                level = daylight
            ),
            daylight3(
                night = if (isPinkAlpenglow) Color(0.024f, 0.028f, 0.062f) else Color(0.018f, 0.030f, 0.066f),
                dusk = if (isPinkAlpenglow) Color(0.36f, 0.28f, 0.48f) else Color(0.22f, 0.24f, 0.39f),
                dawn = if (isPinkAlpenglow) Color(0.51f, 0.52f, 0.72f) else Color(0.20f, 0.46f, 0.68f),
                level = daylight
            ),
            daylight3(
                night = if (isPinkAlpenglow) Color(0.054f, 0.048f, 0.096f) else Color(0.040f, 0.058f, 0.112f),
                dusk = if (isPinkAlpenglow) Color(0.78f, 0.44f, 0.48f) else Color(0.74f, 0.42f, 0.28f),
                dawn = if (isPinkAlpenglow) Color(0.96f, 0.72f, 0.64f) else Color(0.96f, 0.72f, 0.46f),
                level = daylight
            )
        )
    }
}

