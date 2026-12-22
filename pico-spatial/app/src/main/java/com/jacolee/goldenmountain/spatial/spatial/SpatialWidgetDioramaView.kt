package com.jacolee.goldenmountain.spatial.spatial

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color as AndroidColor
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.Shader
import android.util.Log
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import com.jacolee.goldenmountain.spatial.model.CelestialAccentStyle
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.ui.PeakAssetEnhancer
import com.jacolee.goldenmountain.spatial.ui.macOsSkyStops
import com.pico.spatial.core.ecs.DrawOrderGroup
import com.pico.spatial.core.ecs.DrawOrderGroupComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.resource.BlendingMode
import com.pico.spatial.core.ecs.resource.MaterialCullingMode
import com.pico.spatial.core.ecs.resource.MeshResource
import com.pico.spatial.core.ecs.resource.TextureResource
import com.pico.spatial.core.ecs.resource.UnlitMaterial
import com.pico.spatial.core.math.Color4
import com.pico.spatial.ui.foundation.content.SpatialView
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

private const val WIDGET_3D_TAG = "SpatialWidget3D"
private const val WIDGET_SKY_W = 1024
private const val WIDGET_SKY_H = 1434

private data class PreparedWidget3DTextures(
    val key: String,
    val sky: Bitmap,
    val halo: Bitmap,
    val heroMountain: Bitmap?,
    val clouds: Bitmap,
    val haloOpacity: Float,
    val heroOpacity: Float,
    val cloudsOpacity: Float
)

private data class WidgetLayerSpec(
    val entity: Entity,
    val meshData: MeshData,
    val drawOrder: Int,
    val blendMode: BlendingMode
)

/**
 * Owns the 4 depth-staggered recessed 3D planes behind `z = 0` inside the Planar `DefaultWindowContainer`
 * to deliver a **visionOS Photos Spatial Photo** stereoscopic peek-through diorama:
 * - `z = -0.175m`: Overscanned portrait alpine sky + stars with Gaussian-blurred feathered edges.
 * - `z = -0.125m`: Additive sunrise/moonlight summit halo (`BlendingMode.ADD`).
 * - `z = -0.072m`: Sharp `1536×1536` (`2×` SSAA) repaired hero mountain with visionOS soft-blur perimeter.
 * - `z = -0.026m`: Delicate translucent valley clouds floating slightly in front of the flanks.
 *
 * Moving your head around the widget reveals genuine 6DoF parallax peek-through across all depth
 * planes, while any portion approaching/extending past the card edge dissolves smoothly via
 * Gaussian blur into real-room passthrough.
 */
private class SpatialWidgetDioramaHolder : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedKey: String? = null

    val sceneRoot = Entity().apply { setName("widget_spatial_photo_root") }
    val skyEntity = Entity().apply { setName("widget_sky_plane") }
    val haloEntity = Entity().apply { setName("widget_halo_plane") }
    val heroEntity = Entity().apply { setName("widget_hero_plane") }
    val cloudsEntity = Entity().apply { setName("widget_clouds_plane") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()

    private var skyTex: TextureResource? = null
    private var haloTex: TextureResource? = null
    private var heroTex: TextureResource? = null
    private var cloudsTex: TextureResource? = null

    private var skyMat: UnlitMaterial? = null
    private var haloMat: UnlitMaterial? = null
    private var heroMat: UnlitMaterial? = null
    private var cloudsMat: UnlitMaterial? = null

    fun setup(cardW: Float, cardH: Float, initial: PreparedWidget3DTextures?) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val drawGroup = DrawOrderGroup.create()
            val heroSide = cardW * 1.14f
            val heroYOffset = -(cardH * 1.08f - heroSide) * 0.44f

            val specs = listOf(
                WidgetLayerSpec(
                    entity = skyEntity,
                    meshData = CurvedDomeGeometry.buildVolumeCurvedPanel(
                        name = "widget_sky_mesh",
                        widthMeters = cardW * 1.24f,
                        heightMeters = cardH * 1.20f,
                        curveDepthMeters = 0.014f,
                        zCenterMeters = -0.175f,
                        radialSegments = 20,
                        verticalSegments = 14
                    ),
                    drawOrder = 1,
                    blendMode = BlendingMode.TRANSPARENT
                ),
                WidgetLayerSpec(
                    entity = haloEntity,
                    meshData = CurvedDomeGeometry.buildVolumeCurvedPanel(
                        name = "widget_halo_mesh",
                        widthMeters = cardW * 1.18f,
                        heightMeters = cardW * 1.18f,
                        curveDepthMeters = 0.012f,
                        zCenterMeters = -0.125f,
                        yOffsetMeters = heroYOffset + heroSide * 0.06f,
                        radialSegments = 16,
                        verticalSegments = 12
                    ),
                    drawOrder = 2,
                    blendMode = BlendingMode.ADD
                ),
                WidgetLayerSpec(
                    entity = heroEntity,
                    meshData = CurvedDomeGeometry.buildVolumeCurvedPanel(
                        name = "widget_hero_mesh",
                        widthMeters = heroSide,
                        heightMeters = heroSide,
                        curveDepthMeters = 0.010f,
                        zCenterMeters = -0.072f,
                        yOffsetMeters = heroYOffset,
                        radialSegments = 24,
                        verticalSegments = 16
                    ),
                    drawOrder = 3,
                    blendMode = BlendingMode.TRANSPARENT
                ),
                WidgetLayerSpec(
                    entity = cloudsEntity,
                    meshData = CurvedDomeGeometry.buildVolumeCurvedPanel(
                        name = "widget_clouds_mesh",
                        widthMeters = cardW * 1.06f,
                        heightMeters = cardH * 0.32f,
                        curveDepthMeters = 0.008f,
                        zCenterMeters = -0.026f,
                        yOffsetMeters = -cardH * 0.17f,
                        radialSegments = 16,
                        verticalSegments = 8
                    ),
                    drawOrder = 4,
                    blendMode = BlendingMode.TRANSPARENT
                )
            )

            specs.forEachIndexed { idx, spec ->
                val mesh = spec.meshData.toMeshResource(flipV = false).also {
                    it.toGlobal()
                    ownedMeshes.add(it)
                }
                val mat = UnlitMaterial.create(spec.blendMode).apply {
                    toGlobal()
                    setCullingMode(MaterialCullingMode.NONE)
                    setDepthTest(true)
                    setDepthWrite(false)
                    setApplyToneMapping(false)
                    setOpacity(0f)
                    setBaseColor(Color4(1f, 1f, 1f, 1f))
                    ownedMaterials.add(this)
                }
                when (idx) {
                    0 -> skyMat = mat
                    1 -> haloMat = mat
                    2 -> heroMat = mat
                    3 -> cloudsMat = mat
                }
                spec.entity.components.set(ModelComponent(mesh, mat))
                spec.entity.components.set(DrawOrderGroupComponent(drawGroup, spec.drawOrder))
                sceneRoot.addChild(spec.entity)
            }

            Log.i(WIDGET_3D_TAG, "Initialized visionOS-style 3D Spatial Photo widget (${cardW}m x ${cardH}m)")
            if (initial != null) {
                applyTextures(initial)
            }
        }.onFailure { err ->
            Log.e(WIDGET_3D_TAG, "Failed to initialize SpatialWidgetDiorama", err)
        }
    }

    fun applyTextures(prepared: PreparedWidget3DTextures) {
        if (!initialized || closed || appliedKey == prepared.key) return
        appliedKey = prepared.key

        runCatching {
            skyTex = replaceTex(skyMat, skyTex, prepared.sky, opacity = 1f)
            haloTex = replaceTex(haloMat, haloTex, prepared.halo, opacity = prepared.haloOpacity)
            heroTex = replaceTex(heroMat, heroTex, prepared.heroMountain, opacity = prepared.heroOpacity)
            cloudsTex = replaceTex(cloudsMat, cloudsTex, prepared.clouds, opacity = prepared.cloudsOpacity)

            haloEntity.enabled = prepared.haloOpacity > 0.01f
            heroEntity.enabled = prepared.heroMountain != null && prepared.heroOpacity > 0.01f
            cloudsEntity.enabled = prepared.cloudsOpacity > 0.01f

            // Recycle CPU bitmaps right after GPU upload
            listOfNotNull(prepared.sky, prepared.halo, prepared.heroMountain, prepared.clouds)
                .forEach { bmp -> if (!bmp.isRecycled) bmp.recycle() }

            Log.i(WIDGET_3D_TAG, "Applied 3D Spatial Photo widget textures key=${prepared.key}")
        }.onFailure { err ->
            Log.e(WIDGET_3D_TAG, "Failed to upload widget 3D textures key=${prepared.key}", err)
        }
    }

    private fun replaceTex(
        mat: UnlitMaterial?,
        prev: TextureResource?,
        bmp: Bitmap?,
        opacity: Float
    ): TextureResource? {
        if (mat == null) return prev
        if (bmp == null || opacity <= 0.005f) {
            mat.setOpacity(0f)
            prev?.close()
            return null
        }
        val next = TextureResource.create(bmp).apply { toGlobal() }
        mat.setBaseColorTexture(next)
        mat.setBaseColor(Color4(1f, 1f, 1f, 1f))
        mat.setOpacity(opacity.coerceIn(0f, 1f))
        prev?.close()
        return next
    }

    override fun close() {
        if (closed) return
        closed = true
        runCatching {
            sceneRoot.destroy(true)
            listOf(skyTex, haloTex, heroTex, cloudsTex).forEach { it?.close() }
            skyTex = null
            haloTex = null
            heroTex = null
            cloudsTex = null
            ownedMeshes.forEach { it.close() }
            ownedMeshes.clear()
            ownedMaterials.forEach { it.close() }
            ownedMaterials.clear()
        }.onFailure { err ->
            Log.w(WIDGET_3D_TAG, "Error releasing SpatialWidgetDiorama", err)
        }
    }
}

/**
 * VisionOS Spatial Photos style **3D parallax peek-through widget** rendered directly inside
 * the Planar `DefaultWindowContainer`:
 * - 4 recessed 3D depth planes (`-17.5cm` sky → `-12.5cm` halo → `-7.2cm` crisp `1536×1536`
 *   repaired mountain → `-2.6cm` valley clouds) provide genuine binocular stereo & head-tracked
 *   peek-through depth behind the floating `z = 0` Liquid Glass numbers.
 * - Outer regions extending near/beyond the photo edge transition cleanly through multi-pass
 *   Gaussian blur + rounded-rect alpha feathering into real-room passthrough.
 */
@Composable
fun SpatialWidgetDioramaView(
    peak: FamousMountainPeak,
    renderStyle: MountainRenderStyle,
    celestialStyle: CelestialAccentStyle,
    quotaFraction: Float,
    widthMeters: Float,
    heightMeters: Float,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val safeW = widthMeters.coerceIn(0.24f, 0.90f)
    val safeH = heightMeters.coerceIn(0.32f, 1.20f)
    val quotaPct = (quotaFraction.coerceIn(0f, 1f) * 100f).roundToInt()
    val quantizedQuota = quotaPct / 100f
    val textureKey = "w3d_${peak.assetKey}_${renderStyle.id}_${celestialStyle.id}_$quotaPct"

    val holder = remember { SpatialWidgetDioramaHolder() }
    val bitmapCache = remember { PeakBitmapCache() }
    var prepared by remember { mutableStateOf<PreparedWidget3DTextures?>(null) }

    LaunchedEffect(peak, renderStyle, celestialStyle, quotaPct) {
        val next = withContext(Dispatchers.IO) {
            val sourceKey = "${peak.assetKey}_${renderStyle.id}"
            if (bitmapCache.sourceKey != sourceKey) {
                bitmapCache.recycleAll()
                val voidBmp = PeakAssetEnhancer.loadRepairedSource(context, peak, "void")
                val coldBmp = PeakAssetEnhancer.loadRepairedSource(context, peak, "cold")
                val goldenBmp = PeakAssetEnhancer.loadRepairedSource(context, peak, "golden")
                val artworkBmp = if (renderStyle.assetSuffix == "golden") {
                    goldenBmp
                } else if (renderStyle.assetSuffix == "cold") {
                    coldBmp
                } else {
                    PeakAssetEnhancer.loadRepairedSource(context, peak, renderStyle.assetSuffix)
                        ?: goldenBmp
                }
                val ridgeBmp = PeakAssetEnhancer.loadRepairedSource(context, peak, "ridge")
                bitmapCache.voidBmp = voidBmp
                bitmapCache.coldBmp = coldBmp
                bitmapCache.goldenBmp = goldenBmp
                bitmapCache.artworkBmp = artworkBmp
                bitmapCache.ridgeBmp = ridgeBmp
                bitmapCache.twilightBaseBmp = artworkBmp?.let { buildTwilightBaseBitmap(it) }
                bitmapCache.frostBodyBmp = voidBmp?.let { buildFrostGlassBitmap(it) }
                bitmapCache.sourceKey = sourceKey
            }

            val rawSky = renderWidgetPortraitSkyBitmap(
                style = renderStyle,
                celestialStyle = celestialStyle,
                isPinkAlpenglow = peak.isPinkAlpenglow,
                daylight = quantizedQuota
            )
            val blurredSky = PeakAssetEnhancer.applyVisionOsBlurredPerimeter(
                sharpSource = rawSky,
                cornerRadiusNorm = 0.16f,
                blurStartNorm = 0.68f,
                fadeStartNorm = 0.78f
            )
            rawSky.recycle()

            val halo = renderAlpenglowHaloBitmap(peak, renderStyle, quantizedQuota)
            val sharpHero = composeMountainBitmapForSize(
                targetSize = PeakAssetEnhancer.WIDGET_RENDER_SIZE,
                applyPanoramaFeather = false,
                scale4x = false,
                peak = peak,
                style = renderStyle,
                quotaFraction = quantizedQuota,
                voidBmp = bitmapCache.voidBmp,
                coldBmp = bitmapCache.coldBmp,
                goldenBmp = bitmapCache.goldenBmp,
                artworkBmp = bitmapCache.artworkBmp,
                twilightBaseBmp = bitmapCache.twilightBaseBmp,
                frostBodyBmp = bitmapCache.frostBodyBmp,
                ridgeBmp = bitmapCache.ridgeBmp
            )
            val blurredHero = sharpHero?.let { src ->
                val out = PeakAssetEnhancer.applyVisionOsBlurredPerimeter(
                    sharpSource = src,
                    cornerRadiusNorm = 0.15f,
                    blurStartNorm = 0.74f,
                    fadeStartNorm = 0.84f
                )
                src.recycle()
                out
            }

            val clouds = renderMidgroundCloudsBitmap(renderStyle, peak.isPinkAlpenglow, quantizedQuota)

            val haloAlpha = when {
                renderStyle == MountainRenderStyle.LIQUID_GLASS -> 0.34f
                quantizedQuota > 0.25f -> (0.26f + 0.38f * ((quantizedQuota - 0.25f) / 0.75f)).coerceIn(0f, 0.66f)
                else -> 0.20f
            }
            val heroAlpha = when (renderStyle) {
                MountainRenderStyle.LIQUID_GLASS -> 0.92f
                MountainRenderStyle.MONET_PRISM -> 0.96f
                else -> 1.0f
            }
            val cloudsAlpha = if (quantizedQuota < 0.25f) 0.12f else 0.18f

            PreparedWidget3DTextures(
                key = textureKey,
                sky = blurredSky,
                halo = halo,
                heroMountain = blurredHero,
                clouds = clouds,
                haloOpacity = haloAlpha,
                heroOpacity = heroAlpha,
                cloudsOpacity = cloudsAlpha
            )
        }
        prepared = next
    }

    DisposableEffect(Unit) {
        onDispose {
            holder.close()
            bitmapCache.recycleAll()
        }
    }

    val currentPrepared = prepared

    SpatialView(
        modifier = modifier.fillMaxSize(),
        initial = { content, _ ->
            content.addEntity(holder.sceneRoot)
            holder.setup(safeW, safeH, currentPrepared)
        },
        update = { _, _ ->
            currentPrepared?.let { holder.applyTextures(it) }
        }
    )
}

private fun renderWidgetPortraitSkyBitmap(
    style: MountainRenderStyle,
    celestialStyle: CelestialAccentStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = WIDGET_SKY_W
    val h = WIDGET_SKY_H
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)

    val (topColor, midColor, horizonColor) = macOsSkyStops(style, isPinkAlpenglow, daylight)
    val baseAlpha = when (style) {
        MountainRenderStyle.LIQUID_GLASS -> (0.64f + 0.26f * (1f - daylight)).coerceIn(0.62f, 0.90f)
        MountainRenderStyle.MONET_PRISM -> (0.76f + 0.16f * (1f - daylight)).coerceIn(0.76f, 0.92f)
        MountainRenderStyle.EASTERN_SHANSHUI -> (0.82f + 0.14f * (1f - daylight)).coerceIn(0.82f, 0.96f)
        else -> 1.0f
    }

    val top = topColor.copy(alpha = baseAlpha).toArgb()
    val mid = midColor.copy(alpha = baseAlpha).toArgb()
    val horizon = horizonColor.copy(alpha = baseAlpha).toArgb()
    val nadir = AndroidColor.argb(
        (baseAlpha * 255f).roundToInt().coerceIn(0, 255),
        ((AndroidColor.red(horizon) * 0.50f) + (AndroidColor.red(top) * 0.28f)).toInt().coerceIn(0, 255),
        ((AndroidColor.green(horizon) * 0.50f) + (AndroidColor.green(top) * 0.28f)).toInt().coerceIn(0, 255),
        ((AndroidColor.blue(horizon) * 0.54f) + (AndroidColor.blue(top) * 0.32f)).toInt().coerceIn(0, 255)
    )

    val skyPaint = Paint(Paint.DITHER_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(top, mid, horizon, nadir),
            floatArrayOf(0.0f, 0.38f, 0.68f, 1.0f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), skyPaint)

    // Soft horizon glow behind summit
    if (daylight > 0.26f && style != MountainRenderStyle.LIQUID_GLASS) {
        val gain = ((daylight - 0.26f) / 0.74f).coerceIn(0f, 1f) *
            if (style == MountainRenderStyle.INK_WASH) 0.16f else 0.42f
        val r = 255
        val g = if (isPinkAlpenglow) 196 else 222
        val b = if (isPinkAlpenglow) 192 else 150
        val auraPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                w * 0.50f, h * 0.56f, min(w, h) * 0.55f,
                intArrayOf(
                    AndroidColor.argb((gain * 255f).roundToInt().coerceIn(0, 255), r, g, b),
                    AndroidColor.argb(0, r, g, b)
                ),
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(w * 0.50f, h * 0.56f, min(w, h) * 0.55f, auraPaint)
    }

    // Celestial accent (night stars or warm sun/moon orb)
    when (celestialStyle) {
        CelestialAccentStyle.STARRY_SKY -> {
            val starVis = if (daylight >= 0.42f) 0f else ((0.42f - daylight) / 0.42f).pow(1.3f)
            if (starVis > 0.02f) {
                val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
                var seed = 0x5F3759DF
                fun nextRand(): Float {
                    seed = seed * 1664525 + 1013904223
                    return ((seed ushr 8) and 0xFFFFFF) / 16777215f
                }
                for (i in 0 until 72) {
                    val sx = (0.12f + nextRand() * 0.76f) * w
                    val sy = (0.08f + nextRand() * 0.34f) * h
                    val r = 1.1f + nextRand() * 1.4f
                    val a = ((0.40f + nextRand() * 0.60f) * starVis * 255f).roundToInt().coerceIn(0, 255)
                    starPaint.color = AndroidColor.argb(a, 240, 248, 255)
                    canvas.drawCircle(sx, sy, r, starPaint)
                }
            }
        }
        CelestialAccentStyle.SUN_AND_MOON -> {
            val cx = w * 0.72f
            val cy = h * 0.22f
            val rad = min(w, h) * 0.22f
            val orbPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = RadialGradient(
                    cx, cy, rad,
                    intArrayOf(
                        AndroidColor.argb(185, 255, 228, 164),
                        AndroidColor.argb(0, 255, 166, 77)
                    ),
                    floatArrayOf(0f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
            canvas.drawCircle(cx, cy, rad, orbPaint)
        }
        CelestialAccentStyle.MINIMAL -> Unit
    }

    return bmp
}
