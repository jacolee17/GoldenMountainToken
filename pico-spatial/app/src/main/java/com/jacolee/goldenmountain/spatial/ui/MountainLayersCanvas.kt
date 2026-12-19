package com.jacolee.goldenmountain.spatial.ui

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.clipRect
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

/**
 * Loads synced 768x768 aligned RGBA mountain layers from `app/src/main/assets/peaks/`
 * and renders the real-time quota alpenglow snowline + celestial sky + glass rim sheen.
 * Falls back gracefully to a stylized vector silhouette if `scripts/sync_assets.sh` hasn't been run yet.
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
        FrameShapeStyle.SQUIRCLE -> RoundedCornerShape(36.dp)
        FrameShapeStyle.TALL_CARD -> RoundedCornerShape(30.dp)
    }

    var coldBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }
    var topBitmap by remember(peak, renderStyle) { mutableStateOf<Bitmap?>(null) }
    var voidBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }
    var ridgeBitmap by remember(peak) { mutableStateOf<Bitmap?>(null) }

    LaunchedEffect(peak, renderStyle) {
        withContext(Dispatchers.IO) {
            fun loadOrNull(suffix: String): Bitmap? = runCatching {
                context.assets.open(peak.assetPath(suffix)).use { BitmapFactory.decodeStream(it) }
            }.getOrNull()

            coldBitmap = loadOrNull("cold")
            topBitmap = loadOrNull(renderStyle.assetSuffix) ?: loadOrNull("golden")
            voidBitmap = loadOrNull("void")
            ridgeBitmap = loadOrNull("ridge")
        }
    }

    val clampedQuota = quotaFraction.coerceIn(0f, 1f)
    val skyBrush = Brush.verticalGradient(
        colors = listOf(
            Color(0xFF0A1020),
            Color(0xFF17233D),
            Color(0xFF2B2235)
        )
    )

    Box(
        modifier = modifier
            .clip(shape)
            .background(skyBrush)
    ) {
        // Optional starry sky or crescent accent
        Canvas(modifier = Modifier.fillMaxSize()) {
            when (celestialStyle) {
                CelestialAccentStyle.STARRY_SKY -> {
                    val stars = listOf(
                        0.16f to 0.14f, 0.28f to 0.22f, 0.44f to 0.11f,
                        0.62f to 0.18f, 0.78f to 0.12f, 0.85f to 0.25f,
                        0.36f to 0.29f, 0.71f to 0.27f
                    )
                    stars.forEachIndexed { idx, (rx, ry) ->
                        drawCircle(
                            color = Color.White.copy(alpha = if (idx % 2 == 0) 0.78f else 0.45f),
                            radius = if (idx % 3 == 0) 2.2f else 1.4f,
                            center = Offset(size.width * rx, size.height * ry)
                        )
                    }
                }
                CelestialAccentStyle.SUN_AND_MOON -> {
                    drawCircle(
                        brush = Brush.radialGradient(
                            colors = listOf(
                                Color(0xFFFFD88A).copy(alpha = 0.85f),
                                Color(0xFFFFA64D).copy(alpha = 0.0f)
                            ),
                            center = Offset(size.width * 0.76f, size.height * 0.22f),
                            radius = size.minDimension * 0.20f
                        ),
                        radius = size.minDimension * 0.20f,
                        center = Offset(size.width * 0.76f, size.height * 0.22f)
                    )
                }
                CelestialAccentStyle.MINIMAL -> Unit
            }
        }

        if (coldBitmap != null && topBitmap != null) {
            // 1. Base cold/empty peak layer
            val baseLayer = when (emptyPeakStyle) {
                EmptyPeakStyle.OBSIDIAN_VOID -> voidBitmap ?: coldBitmap
                else -> coldBitmap
            }
            baseLayer?.let { bmp ->
                Image(
                    bitmap = bmp.asImageBitmap(),
                    contentDescription = "${peak.zhName} base",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize()
                )
            }

            // 2. Lit alpenglow / style layer clipped vertically from peak summit down to the quota snowline
            topBitmap?.let { bmp ->
                val peakTop = peak.peakTopNormalized.toFloat()
                val snowBase = (peak.mirrorLakeMetrics?.snowBaseNorm ?: peak.foregroundSnowBaseNorm ?: 0.86).toFloat()
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .clipToBounds()
                ) {
                    Image(
                        bitmap = bmp.asImageBitmap(),
                        contentDescription = "${peak.zhName} ${renderStyle.zhName}",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .fillMaxSize()
                            .drawWithContent {
                                val cutoffY = size.height * (peakTop + (snowBase - peakTop) * clampedQuota)
                                clipRect(left = 0f, top = 0f, right = size.width, bottom = cutoffY) {
                                    this@drawWithContent.drawContent()
                                }
                            }
                    )
                }
            }

            // 3. Ridge line highlight for liquid glass & wireframe styles
            if (emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE || renderStyle.usesOpticalGlass) {
                ridgeBitmap?.let { bmp ->
                    Image(
                        bitmap = bmp.asImageBitmap(),
                        contentDescription = null,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize(),
                        alpha = if (emptyPeakStyle == EmptyPeakStyle.HOLLOW_WIRE) 0.85f else 0.35f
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
                drawPath(mountainPath, color = Color(0xFF1F2B44))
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

        // Optical glass Fresnel edge rim for Tier 1 Vibrant styles
        if (renderStyle.usesOpticalGlass) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                drawRect(
                    brush = Brush.linearGradient(
                        colors = listOf(
                            Color(0x66A8E1FF),
                            Color.Transparent,
                            Color(0x44FFD699)
                        )
                    )
                )
            }
        }
    }
}
