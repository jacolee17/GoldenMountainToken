package com.jacolee.goldenmountain.spatial.spatial

import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color as AndroidColor
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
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
import com.jacolee.goldenmountain.spatial.model.FrameShapeStyle
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import com.jacolee.goldenmountain.spatial.ui.PeakAssetEnhancer
import com.jacolee.goldenmountain.spatial.ui.macOsSkyStops
import com.pico.spatial.core.ecs.DrawOrderGroup
import com.pico.spatial.core.ecs.DrawOrderGroupComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.PortalComponent
import com.pico.spatial.core.ecs.PortalWorldComponent
import com.pico.spatial.core.ecs.TransformComponent
import com.pico.spatial.core.ecs.resource.BlendingMode
import com.pico.spatial.core.ecs.resource.MaterialCullingMode
import com.pico.spatial.core.ecs.resource.MeshResource
import com.pico.spatial.core.ecs.resource.PortalMaterial
import com.pico.spatial.core.ecs.resource.TextureResource
import com.pico.spatial.core.ecs.resource.UnlitMaterial
import com.pico.spatial.core.math.Color4
import com.pico.spatial.core.math.Vector3
import com.pico.spatial.ui.foundation.content.SpatialView
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

private const val WIDGET_3D_TAG = "SpatialWidget3D"
private const val WIDGET_SKY_W = 1024
private const val WIDGET_SKY_H = 1280
private const val WIDGET_BEZEL_W = 800
private const val WIDGET_BEZEL_H = 1120
private const val WIDGET_TYPO_W = 1024
private const val WIDGET_TYPO_H = 420

private data class PreparedWidgetPortalTextures(
    val key: String,
    val sky: Bitmap,
    val halo: Bitmap,
    val heroMountain: Bitmap?,
    val clouds: Bitmap,
    val haloOpacity: Float,
    val heroOpacity: Float,
    val cloudsOpacity: Float
)

private data class PreparedWidgetTypographyTexture(
    val key: String,
    val bitmap: Bitmap
)

private data class WidgetLayerSpec(
    val entity: Entity,
    val meshData: MeshData,
    val drawOrder: Int,
    val blendMode: BlendingMode
)

/**
 * Owns the **in-window GPU-stenciled rounded Portal (`PortalComponent` + `PortalWorldComponent`)**
 * inside PICO OS 6's intact Planar `DefaultWindowContainer` (`materialbackground = "1"`):
 *
 * - **`z = 0.000m`** (OS Window): Native PICO frosted-glass window frame, shadow & bottom drag bar
 *   stay 100% intact (the window never disappears!).
 * - **`z = +0.0025m`** (`portalApertureEntity`): Rounded-rectangle `PortalMaterial` + `PortalComponent`
 *   with `allowClipping = true`, strictly confining the 3D peek-through diorama inside the window.
 * - **Inside `portalWorldEntity` (`-0.145m` → `-0.018m`)**:
 *   1. `-0.145m` overscanned `2.15× × 1.90×` opaque alpine sky + stars with visionOS Gaussian blur
 *      on the outer extended margin (so peeking at steep angles transitions smoothly into bokeh blur
 *      with zero black void).
 *   2. `-0.100m` additive sunrise/moonlight summit halo (`BlendingMode.ADD`).
 *   3. `-0.052m` razor-sharp `1536×1536` (`2×` SSAA) repaired mountain (`1.24×` width) whose outer
 *      flanks beyond the default frame softly Gaussian-blur into the sky behind it as you peek.
 *   4. `-0.018m` translucent valley mist floating just behind the glass pane.
 * - **`z = +0.005m`** (`bezelEntity`): macOS-thin `0.95dp` Liquid Glass Fresnel rim + soft inner
 *   frosted vignette framing the rounded portal window.
 * - **`z = +0.010m`** (`typographyEntity`): Crisp floating `5h · 56%` / `1w · 56%` glass typography
 *   lifted 10mm above the window plane (never occluded by the Portal; tap to toggle `5h ↔ 1w`).
 */
private class SpatialWidgetPortalHolder : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedSceneKey: String? = null
    var appliedTypoKey: String? = null
    var appliedBezelKey: String? = null

    val sceneRoot = Entity().apply { setName("widget_spatial_portal_root") }
    val portalWorldEntity = Entity().apply { setName("widget_portal_world") }
    val portalApertureEntity = Entity().apply { setName("widget_portal_aperture") }
    val skyEntity = Entity().apply { setName("widget_portal_sky") }
    val haloEntity = Entity().apply { setName("widget_portal_halo") }
    val heroEntity = Entity().apply { setName("widget_portal_hero") }
    val cloudsEntity = Entity().apply { setName("widget_portal_clouds") }
    val bezelEntity = Entity().apply { setName("widget_front_bezel") }
    val typographyEntity = Entity().apply { setName("widget_front_typography") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()
    private var portalMaterial: PortalMaterial? = null

    private var skyTex: TextureResource? = null
    private var haloTex: TextureResource? = null
    private var heroTex: TextureResource? = null
    private var cloudsTex: TextureResource? = null
    private var bezelTex: TextureResource? = null
    private var typoTex: TextureResource? = null

    private var skyMat: UnlitMaterial? = null
    private var haloMat: UnlitMaterial? = null
    private var heroMat: UnlitMaterial? = null
    private var cloudsMat: UnlitMaterial? = null
    private var bezelMat: UnlitMaterial? = null
    private var typoMat: UnlitMaterial? = null

    fun setup(
        cardW: Float,
        cardH: Float,
        cornerRadiusMeters: Float,
        initialScene: PreparedWidgetPortalTextures?,
        initialBezel: Pair<String, Bitmap>?,
        initialTypo: PreparedWidgetTypographyTexture?
    ) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val portalDrawGroup = DrawOrderGroup.create()
            val frontDrawGroup = DrawOrderGroup.create()

            // 1. Portal World hosting the 4 recessed 3D parallax alpine layers
            portalWorldEntity.components.set(TransformComponent())
            portalWorldEntity.components.set(PortalWorldComponent())
            sceneRoot.addChild(portalWorldEntity)

            val heroSide = cardW * 1.24f
            val heroYOffset = -(cardH * 1.04f - heroSide) * 0.48f

            val specs = listOf(
                WidgetLayerSpec(
                    entity = skyEntity,
                    meshData = CurvedDomeGeometry.buildVolumeCurvedPanel(
                        name = "widget_portal_sky_mesh",
                        widthMeters = cardW * 2.15f,
                        heightMeters = cardH * 1.90f,
                        curveDepthMeters = 0.022f,
                        zCenterMeters = -0.145f,
                        radialSegments = 20,
                        verticalSegments = 14
                    ),
                    drawOrder = 1,
                    blendMode = BlendingMode.TRANSPARENT
                ),
                WidgetLayerSpec(
                    entity = haloEntity,
                    meshData = CurvedDomeGeometry.buildVolumeCurvedPanel(
                        name = "widget_portal_halo_mesh",
                        widthMeters = cardW * 1.48f,
                        heightMeters = cardW * 1.48f,
                        curveDepthMeters = 0.016f,
                        zCenterMeters = -0.100f,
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
                        name = "widget_portal_hero_mesh",
                        widthMeters = heroSide,
                        heightMeters = heroSide,
                        curveDepthMeters = 0.012f,
                        zCenterMeters = -0.052f,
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
                        name = "widget_portal_clouds_mesh",
                        widthMeters = cardW * 1.28f,
                        heightMeters = cardH * 0.34f,
                        curveDepthMeters = 0.008f,
                        zCenterMeters = -0.018f,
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
                spec.entity.components.set(DrawOrderGroupComponent(portalDrawGroup, spec.drawOrder))
                portalWorldEntity.addChild(spec.entity)
            }

            // 2. Rounded-rectangle Portal window aperture (strictly clips 3D world inside the intact window!)
            val portalW = cardW * 0.992f
            val portalH = cardH * 0.992f
            val safeCorner = cornerRadiusMeters.coerceIn(0.008f, min(portalW, portalH) * 0.48f)
            val apertureMesh = MeshResource.createPlane(
                portalW,
                portalH,
                safeCorner
            ).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val pMat = PortalMaterial().apply {
                toGlobal()
                portalMaterial = this
            }
            val portalComp = PortalComponent(
                portalWorldEntity,
                true,  // enable
                true,  // doubleSide
                true,  // allowClipping (strict in-window 3D peek-through!)
                false  // allowEntityCrossing
            )
            portalApertureEntity.components.set(ModelComponent(apertureMesh, pMat))
            portalApertureEntity.components.set(portalComp)
            portalApertureEntity.components.set(
                TransformComponent().apply {
                    setPosition(Vector3(0f, 0f, 0.0025f))
                }
            )
            sceneRoot.addChild(portalApertureEntity)

            // 3. Front macOS-thin Liquid Glass bezel + soft inner perimeter blur rim (z = +0.005m)
            val bezelMesh = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "widget_front_bezel_mesh",
                widthMeters = cardW * 0.996f,
                heightMeters = cardH * 0.996f,
                curveDepthMeters = 0.0005f,
                zCenterMeters = 0.005f,
                radialSegments = 8,
                verticalSegments = 8
            ).toMeshResource(flipV = false).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val bMat = UnlitMaterial.create(BlendingMode.TRANSPARENT).apply {
                toGlobal()
                setCullingMode(MaterialCullingMode.NONE)
                setDepthTest(true)
                setDepthWrite(false)
                setApplyToneMapping(false)
                setOpacity(0f)
                setBaseColor(Color4(1f, 1f, 1f, 1f))
                ownedMaterials.add(this)
                bezelMat = this
            }
            bezelEntity.components.set(ModelComponent(bezelMesh, bMat))
            bezelEntity.components.set(DrawOrderGroupComponent(frontDrawGroup, 1))
            sceneRoot.addChild(bezelEntity)

            // 4. Floating stereoscopic macOS hero typography (5h · 56% / 1w · 56%) at z = +0.010m
            val typoMesh = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "widget_front_typo_mesh",
                widthMeters = cardW * 0.78f,
                heightMeters = cardH * 0.22f,
                curveDepthMeters = 0.001f,
                zCenterMeters = 0.010f,
                yOffsetMeters = cardH * 0.315f,
                radialSegments = 8,
                verticalSegments = 4
            ).toMeshResource(flipV = false).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val tMat = UnlitMaterial.create(BlendingMode.TRANSPARENT).apply {
                toGlobal()
                setCullingMode(MaterialCullingMode.NONE)
                setDepthTest(true)
                setDepthWrite(false)
                setApplyToneMapping(false)
                setOpacity(0f)
                setBaseColor(Color4(1f, 1f, 1f, 1f))
                ownedMaterials.add(this)
                typoMat = this
            }
            typographyEntity.components.set(ModelComponent(typoMesh, tMat))
            typographyEntity.components.set(DrawOrderGroupComponent(frontDrawGroup, 2))
            sceneRoot.addChild(typographyEntity)

            Log.i(
                WIDGET_3D_TAG,
                "Initialized in-window Portal 3D widget (${portalW}m x ${portalH}m, r=${safeCorner}m)"
            )
            initialBezel?.let { (k, bmp) -> applyBezel(k, bmp) }
            initialScene?.let { applySceneTextures(it) }
            initialTypo?.let { applyTypography(it) }
        }.onFailure { err ->
            Log.e(WIDGET_3D_TAG, "Failed to initialize SpatialWidgetPortalHolder", err)
        }
    }

    fun applySceneTextures(prepared: PreparedWidgetPortalTextures) {
        if (!initialized || closed || appliedSceneKey == prepared.key) return
        appliedSceneKey = prepared.key

        runCatching {
            skyTex = replaceTex(skyMat, skyTex, prepared.sky, opacity = 1f)
            haloTex = replaceTex(haloMat, haloTex, prepared.halo, opacity = prepared.haloOpacity)
            heroTex = replaceTex(heroMat, heroTex, prepared.heroMountain, opacity = prepared.heroOpacity)
            cloudsTex = replaceTex(cloudsMat, cloudsTex, prepared.clouds, opacity = prepared.cloudsOpacity)

            haloEntity.enabled = prepared.haloOpacity > 0.01f
            heroEntity.enabled = prepared.heroMountain != null && prepared.heroOpacity > 0.01f
            cloudsEntity.enabled = prepared.cloudsOpacity > 0.01f

            Log.i(WIDGET_3D_TAG, "Applied in-window Portal 3D textures key=${prepared.key}")
        }.onFailure { err ->
            Log.e(WIDGET_3D_TAG, "Failed to upload widget 3D textures key=${prepared.key}", err)
        }
    }

    fun applyBezel(key: String, bitmap: Bitmap) {
        if (!initialized || closed || appliedBezelKey == key) return
        appliedBezelKey = key
        runCatching {
            bezelTex = replaceTex(bezelMat, bezelTex, bitmap, opacity = 1f)
        }.onFailure { err ->
            Log.e(WIDGET_3D_TAG, "Failed to upload widget bezel key=$key", err)
        }
    }

    fun applyTypography(prepared: PreparedWidgetTypographyTexture) {
        if (!initialized || closed || appliedTypoKey == prepared.key) return
        appliedTypoKey = prepared.key
        runCatching {
            typoTex = replaceTex(typoMat, typoTex, prepared.bitmap, opacity = 1f)
        }.onFailure { err ->
            Log.e(WIDGET_3D_TAG, "Failed to upload widget typography key=${prepared.key}", err)
        }
    }

    private fun replaceTex(
        mat: UnlitMaterial?,
        prev: TextureResource?,
        bmp: Bitmap?,
        opacity: Float
    ): TextureResource? {
        if (mat == null) return prev
        if (bmp == null || bmp.isRecycled || opacity <= 0.005f) {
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
            listOf(skyTex, haloTex, heroTex, cloudsTex, bezelTex, typoTex).forEach { it?.close() }
            skyTex = null
            haloTex = null
            heroTex = null
            cloudsTex = null
            bezelTex = null
            typoTex = null
            ownedMeshes.forEach { it.close() }
            ownedMeshes.clear()
            ownedMaterials.forEach { it.close() }
            ownedMaterials.clear()
            portalMaterial?.close()
            portalMaterial = null
        }.onFailure { err ->
            Log.w(WIDGET_3D_TAG, "Error releasing SpatialWidgetPortalHolder", err)
        }
    }
}

/**
 * VisionOS Spatial Photos style **in-window 3D Portal peek-through widget** rendered strictly inside
 * PICO OS 6's intact Planar `DefaultWindowContainer`:
 * - Window frame, frosted backing, and bottom drag/resize handle stay 100% visible.
 * - A rounded `PortalComponent` aperture clips 4 depth-staggered alpine layers (`-14.5cm` sky →
 *   `-10cm` halo → `-5.2cm` crisp `1536×1536` mountain → `-1.8cm` valley clouds) inside the window.
 * - Extended outer regions revealed when peeking sideways transition softly through multi-pass
 *   Gaussian blur, while `5h · 56%` / `1w · 56%` floats crisply 10mm in front of the glass.
 */
@Composable
fun SpatialWidgetDioramaView(
    peak: FamousMountainPeak,
    renderStyle: MountainRenderStyle,
    frameShape: FrameShapeStyle,
    celestialStyle: CelestialAccentStyle,
    primaryWindow: PrimaryMetricWindow,
    quotaFraction: Float,
    quotaPct: Int,
    providerLabel: String,
    countdownText: String,
    isDemo: Boolean,
    widthMeters: Float,
    heightMeters: Float,
    cornerRadiusMeters: Float,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val safeW = widthMeters.coerceIn(0.24f, 0.90f)
    val safeH = heightMeters.coerceIn(0.32f, 1.20f)
    val safeCorner = cornerRadiusMeters.coerceIn(0.008f, min(safeW, safeH) * 0.48f)

    // Quantize heavy 1536px mountain scene updates to 2% steps so daylight animation stays silky
    val sceneBucketPct = ((quotaFraction.coerceIn(0f, 1f) * 50f).roundToInt() * 2).coerceIn(0, 100)
    val sceneQuota = sceneBucketPct / 100f
    val sceneKey = "wp3d_${peak.assetKey}_${renderStyle.id}_${celestialStyle.id}_$sceneBucketPct"
    val bezelKey = "bezel_${frameShape.id}_${renderStyle.id}_${sceneBucketPct / 10}"
    val typoKey = "typo_${primaryWindow.id}_${quotaPct}_${providerLabel}_${countdownText}_${isDemo}_${renderStyle.id}_${peak.isPinkAlpenglow}"

    val holder = remember { SpatialWidgetPortalHolder() }
    val bitmapCache = remember { PeakBitmapCache() }
    var preparedScene by remember { mutableStateOf<PreparedWidgetPortalTextures?>(null) }
    var preparedBezel by remember { mutableStateOf<Pair<String, Bitmap>?>(null) }
    var preparedTypo by remember { mutableStateOf<PreparedWidgetTypographyTexture?>(null) }

    // 1. Sequential heavy 3D scene preparation (crash-proof immutable PeakSourceSet, zero .recycle() races)
    LaunchedEffect(peak, renderStyle, celestialStyle, sceneBucketPct) {
        val next = withContext(spatialTextureDispatcher) {
            ensureActive()
            val sources = bitmapCache.getOrLoad(context, peak, renderStyle)
            ensureActive()

            val rawSky = renderWidgetPortalSkyBitmap(
                style = renderStyle,
                celestialStyle = celestialStyle,
                isPinkAlpenglow = peak.isPinkAlpenglow,
                daylight = sceneQuota
            )
            // Keep alpha=255 across the entire overscanned sky so peeking at steep angles transitions
            // smoothly into dreamy Gaussian bokeh blur without ever exposing black Portal void
            val blurredSky = PeakAssetEnhancer.applyVisionOsBlurredPerimeter(
                sharpSource = rawSky,
                cornerRadiusNorm = 0.14f,
                blurStartNorm = 0.50f,
                fadeStartNorm = 0.90f,
                fadeAlphaToZero = false
            )
            ensureActive()

            val halo = renderAlpenglowHaloBitmap(peak, renderStyle, sceneQuota)
            ensureActive()

            val sharpHero = composeMountainBitmapForSize(
                targetSize = PeakAssetEnhancer.WIDGET_RENDER_SIZE,
                applyPanoramaFeather = false,
                scale4x = false,
                peak = peak,
                style = renderStyle,
                quotaFraction = sceneQuota,
                voidBmp = sources.voidBmp,
                coldBmp = sources.coldBmp,
                goldenBmp = sources.goldenBmp,
                artworkBmp = sources.artworkBmp,
                twilightBaseBmp = sources.twilightBaseBmp,
                frostBodyBmp = sources.frostBodyBmp,
                ridgeBmp = sources.ridgeBmp
            )
            ensureActive()

            val blurredHero = sharpHero?.let { src ->
                PeakAssetEnhancer.applyVisionOsBlurredPerimeter(
                    sharpSource = src,
                    cornerRadiusNorm = 0.14f,
                    blurStartNorm = 0.70f,
                    fadeStartNorm = 0.88f,
                    fadeAlphaToZero = true
                )
            }
            ensureActive()

            val clouds = renderMidgroundCloudsBitmap(renderStyle, peak.isPinkAlpenglow, sceneQuota)

            val haloAlpha = when {
                renderStyle == MountainRenderStyle.LIQUID_GLASS -> 0.34f
                sceneQuota > 0.25f -> (0.26f + 0.38f * ((sceneQuota - 0.25f) / 0.75f)).coerceIn(0f, 0.66f)
                else -> 0.20f
            }
            val heroAlpha = when (renderStyle) {
                MountainRenderStyle.LIQUID_GLASS -> 0.92f
                MountainRenderStyle.MONET_PRISM -> 0.96f
                else -> 1.0f
            }
            val cloudsAlpha = if (sceneQuota < 0.25f) 0.12f else 0.18f

            PreparedWidgetPortalTextures(
                key = sceneKey,
                sky = blurredSky,
                halo = halo,
                heroMountain = blurredHero,
                clouds = clouds,
                haloOpacity = haloAlpha,
                heroOpacity = heroAlpha,
                cloudsOpacity = cloudsAlpha
            )
        }
        preparedScene = next
    }

    // 2. Lightweight macOS hairline glass bezel + soft inner window frosted edge
    LaunchedEffect(bezelKey) {
        val bmp = withContext(spatialTextureDispatcher) {
            ensureActive()
            renderWidgetGlassBezelBitmap(
                frameShape = frameShape,
                daylight = sceneQuota,
                isGlassStyle = renderStyle.usesOpticalGlass
            )
        }
        preparedBezel = bezelKey to bmp
    }

    // 3. Ultra-fast (<3ms) floating glass hero typography — instant feedback on 5h <-> 1w tap!
    LaunchedEffect(typoKey) {
        val bmp = withContext(spatialTextureDispatcher) {
            ensureActive()
            renderWidgetHeroTypographyBitmap(
                window = primaryWindow,
                quotaPct = quotaPct,
                providerLabel = providerLabel,
                countdownText = countdownText,
                isDemo = isDemo,
                renderStyle = renderStyle,
                isPinkAlpenglow = peak.isPinkAlpenglow,
                daylight = quotaFraction.coerceIn(0f, 1f)
            )
        }
        preparedTypo = PreparedWidgetTypographyTexture(typoKey, bmp)
    }

    DisposableEffect(Unit) {
        onDispose {
            holder.close()
            bitmapCache.clear()
        }
    }

    // Read Compose states synchronously so SpatialView.update fires immediately on every update
    val currentScene = preparedScene
    val currentBezel = preparedBezel
    val currentTypo = preparedTypo

    SpatialView(
        modifier = modifier.fillMaxSize(),
        initial = { content, _ ->
            content.addEntity(holder.sceneRoot)
            holder.setup(safeW, safeH, safeCorner, currentScene, currentBezel, currentTypo)
        },
        update = { _, _ ->
            currentBezel?.let { (k, bmp) -> holder.applyBezel(k, bmp) }
            currentScene?.let { holder.applySceneTextures(it) }
            currentTypo?.let { holder.applyTypography(it) }
        }
    )
}

/**
 * Renders the wide overscanned 100% opaque alpine sky inside `portalWorldEntity`.
 * Always fully opaque (`alpha = 255`) so peeking at steep angles never exposes black Portal void.
 */
private fun renderWidgetPortalSkyBitmap(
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
    val top = topColor.copy(alpha = 1f).toArgb()
    val mid = midColor.copy(alpha = 1f).toArgb()
    val horizon = horizonColor.copy(alpha = 1f).toArgb()
    val nadir = AndroidColor.argb(
        255,
        ((AndroidColor.red(horizon) * 0.48f) + (AndroidColor.red(top) * 0.30f)).toInt().coerceIn(0, 255),
        ((AndroidColor.green(horizon) * 0.48f) + (AndroidColor.green(top) * 0.30f)).toInt().coerceIn(0, 255),
        ((AndroidColor.blue(horizon) * 0.52f) + (AndroidColor.blue(top) * 0.34f)).toInt().coerceIn(0, 255)
    )

    val skyPaint = Paint(Paint.DITHER_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(top, mid, horizon, nadir),
            floatArrayOf(0.0f, 0.36f, 0.66f, 1.0f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), skyPaint)

    if (daylight > 0.24f && style != MountainRenderStyle.LIQUID_GLASS) {
        val gain = ((daylight - 0.24f) / 0.76f).coerceIn(0f, 1f) *
            if (style == MountainRenderStyle.INK_WASH) 0.16f else 0.44f
        val r = 255
        val g = if (isPinkAlpenglow) 196 else 222
        val b = if (isPinkAlpenglow) 192 else 150
        val auraPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                w * 0.50f, h * 0.55f, min(w, h) * 0.48f,
                intArrayOf(
                    AndroidColor.argb((gain * 255f).roundToInt().coerceIn(0, 255), r, g, b),
                    AndroidColor.argb(0, r, g, b)
                ),
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(w * 0.50f, h * 0.55f, min(w, h) * 0.48f, auraPaint)
    }

    when (celestialStyle) {
        CelestialAccentStyle.STARRY_SKY -> {
            val starVis = if (daylight >= 0.44f) 0f else ((0.44f - daylight) / 0.44f).pow(1.25f)
            if (starVis > 0.02f) {
                val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
                var seed = 0x5F3759DF
                fun nextRand(): Float {
                    seed = seed * 1664525 + 1013904223
                    return ((seed ushr 8) and 0xFFFFFF) / 16777215f
                }
                for (i in 0 until 96) {
                    val sx = (0.14f + nextRand() * 0.72f) * w
                    val sy = (0.14f + nextRand() * 0.34f) * h
                    val r = 1.0f + nextRand() * 1.4f
                    val a = ((0.38f + nextRand() * 0.62f) * starVis * 255f).roundToInt().coerceIn(0, 255)
                    starPaint.color = AndroidColor.argb(a, 240, 248, 255)
                    canvas.drawCircle(sx, sy, r, starPaint)
                }
            }
        }
        CelestialAccentStyle.SUN_AND_MOON -> {
            val cx = w * 0.64f
            val cy = h * 0.28f
            val rad = min(w, h) * 0.16f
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

/**
 * Renders the ultra-delicate macOS-thin Liquid Glass hairline bezel + subtle visionOS inner
 * soft-frosted border framing the rounded Portal window aperture (100% transparent center).
 */
private fun renderWidgetGlassBezelBitmap(
    frameShape: FrameShapeStyle,
    daylight: Float,
    isGlassStyle: Boolean
): Bitmap {
    val w = WIDGET_BEZEL_W
    val h = WIDGET_BEZEL_H
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)

    val cornerPx = when (frameShape) {
        FrameShapeStyle.CIRCLE -> min(w, h) * 0.5f
        FrameShapeStyle.SQUIRCLE -> 72f
        FrameShapeStyle.TALL_CARD -> 64f
    }

    // Subtle soft frosted mist cushion strictly hugging the outer 2% of the rounded glass edge
    val innerGlowRect = RectF(6f, 6f, w - 6f, h - 6f)
    val mistPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 14f
        color = AndroidColor.argb(if (isGlassStyle) 34 else 22, 232, 242, 255)
        maskFilter = BlurMaskFilter(12f, BlurMaskFilter.Blur.NORMAL)
    }
    canvas.drawRoundRect(innerGlowRect, cornerPx, cornerPx, mistPaint)

    // macOS 0.95dp Fresnel hairline specular rim (top-left warm crystal highlight -> subtle base)
    val rimRect = RectF(2f, 2f, w - 2f, h - 2f)
    val rimAlphaTop = ((if (isGlassStyle) 0.52f else 0.34f) + daylight * 0.10f).coerceIn(0.25f, 0.65f)
    val rimAlphaBot = (rimAlphaTop * 0.32f).coerceIn(0.08f, 0.24f)
    val rimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 2.1f
        shader = LinearGradient(
            0f, 0f, w * 0.85f, h.toFloat(),
            intArrayOf(
                AndroidColor.argb((rimAlphaTop * 255f).roundToInt(), 255, 250, 244),
                AndroidColor.argb(((rimAlphaTop * 0.52f) * 255f).roundToInt(), 220, 234, 255),
                AndroidColor.argb((rimAlphaBot * 255f).roundToInt(), 196, 218, 255)
            ),
            floatArrayOf(0f, 0.45f, 1f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRoundRect(rimRect, cornerPx, cornerPx, rimPaint)

    return bmp
}

/**
 * Renders the macOS-parity Liquid Glass split typography (`5h · 56%` / `1w · 56%` + subtle subtitle)
 * onto a crisp transparent quad floating `10mm` in front of the rounded Portal window.
 */
private fun renderWidgetHeroTypographyBitmap(
    window: PrimaryMetricWindow,
    quotaPct: Int,
    providerLabel: String,
    countdownText: String,
    isDemo: Boolean,
    renderStyle: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = WIDGET_TYPO_W
    val h = WIDGET_TYPO_H
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)

    val numSize = h * 0.44f
    val unitSize = numSize * 0.56f
    val dotSize = numSize * 0.54f
    val labelText = window.id
    val pctText = "$quotaPct"
    val pctSym = "%"

    val darkInk = renderStyle == MountainRenderStyle.INK_WASH && daylight > 0.62f
    val gradTop = when {
        darkInk -> AndroidColor.argb(232, 34, 40, 52)
        daylight < 0.28f -> AndroidColor.argb(248, 240, 248, 255)
        isPinkAlpenglow -> AndroidColor.argb(252, 255, 246, 248)
        else -> AndroidColor.argb(252, 255, 252, 244)
    }
    val gradMid = when {
        darkInk -> AndroidColor.argb(214, 52, 60, 74)
        daylight < 0.28f -> AndroidColor.argb(236, 198, 222, 255)
        isPinkAlpenglow -> AndroidColor.argb(240, 255, 224, 232)
        else -> AndroidColor.argb(242, 255, 234, 196)
    }
    val gradBot = when {
        darkInk -> AndroidColor.argb(190, 70, 78, 92)
        daylight < 0.28f -> AndroidColor.argb(218, 168, 200, 248)
        isPinkAlpenglow -> AndroidColor.argb(226, 244, 198, 214)
        else -> AndroidColor.argb(226, 252, 210, 152)
    }

    val roundedBold = Typeface.create("sans-serif-medium", Typeface.BOLD)
    val roundedSemi = Typeface.create("sans-serif", Typeface.BOLD)

    fun makePaint(sizePx: Float, tf: Typeface, alphaFactor: Float = 1f) =
        Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            textSize = sizePx
            typeface = tf
            alpha = (alphaFactor * 255f).roundToInt().coerceIn(0, 255)
        }

    val pLabel = makePaint(unitSize, roundedSemi)
    val pDot = makePaint(dotSize, roundedSemi, 0.72f)
    val pNum = makePaint(numSize, roundedBold)
    val pSym = makePaint(unitSize * 0.90f, roundedSemi, 0.88f)

    val wLabel = pLabel.measureText(labelText)
    val gap = numSize * 0.14f
    val wDot = pDot.measureText("·")
    val wNum = pNum.measureText(pctText)
    val wSym = pSym.measureText(pctSym)
    val totalW = wLabel + gap + wDot + gap + wNum + numSize * 0.04f + wSym

    val startX = (w - totalW) * 0.5f
    val baselineY = h * 0.52f

    val textShader = LinearGradient(
        0f, baselineY - numSize * 0.92f, 0f, baselineY + numSize * 0.12f,
        intArrayOf(gradTop, gradMid, gradBot),
        floatArrayOf(0f, 0.52f, 1f),
        Shader.TileMode.CLAMP
    )

    val shadowColor = if (darkInk) AndroidColor.argb(60, 255, 255, 255) else AndroidColor.argb(120, 8, 12, 24)
    val strokeColor = if (darkInk) AndroidColor.argb(72, 255, 255, 255) else AndroidColor.argb(104, 255, 255, 255)

    fun drawLiquidChunk(text: String, x: Float, y: Float, base: Paint) {
        val shadow = Paint(base).apply {
            color = shadowColor
            maskFilter = BlurMaskFilter(12f, BlurMaskFilter.Blur.NORMAL)
        }
        canvas.drawText(text, x, y + 6f, shadow)

        val fill = Paint(base).apply { shader = textShader }
        canvas.drawText(text, x, y, fill)

        val rim = Paint(base).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.0f
            color = strokeColor
        }
        canvas.drawText(text, x, y, rim)
    }

    var cursorX = startX
    drawLiquidChunk(labelText, cursorX, baselineY - numSize * 0.07f, pLabel)
    cursorX += wLabel + gap
    drawLiquidChunk("·", cursorX, baselineY - numSize * 0.10f, pDot)
    cursorX += wDot + gap
    drawLiquidChunk(pctText, cursorX, baselineY, pNum)
    cursorX += wNum + numSize * 0.04f
    drawLiquidChunk(pctSym, cursorX, baselineY - numSize * 0.08f, pSym)

    val subText = if (isDemo) "$providerLabel · $countdownText · Demo" else "$providerLabel · $countdownText"
    val subPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        textSize = h * 0.115f
        typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        textAlign = Paint.Align.CENTER
        color = if (darkInk) AndroidColor.argb(176, 36, 44, 58) else AndroidColor.argb(198, 240, 246, 255)
        setShadowLayer(8f, 0f, 3f, shadowColor)
    }
    canvas.drawText(subText, w * 0.5f, baselineY + h * 0.24f, subPaint)

    return bmp
}
