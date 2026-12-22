package com.jacolee.goldenmountain.spatial.spatial

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color as AndroidColor
import android.graphics.ColorMatrix as AndroidColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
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
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PortalSceneState
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import com.jacolee.goldenmountain.spatial.ui.PeakAssetEnhancer
import com.jacolee.goldenmountain.spatial.ui.buildAlpenglowMaskStops
import com.jacolee.goldenmountain.spatial.ui.macOsSkyStops
import com.pico.spatial.core.ecs.BoundingBox
import com.pico.spatial.core.ecs.DrawOrderGroup
import com.pico.spatial.core.ecs.DrawOrderGroupComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.resource.BlendingMode
import com.pico.spatial.core.ecs.resource.MaterialCullingMode
import com.pico.spatial.core.ecs.resource.MeshModel
import com.pico.spatial.core.ecs.resource.MeshResource
import com.pico.spatial.core.ecs.resource.TextureResource
import com.pico.spatial.core.ecs.resource.UnlitMaterial
import com.pico.spatial.core.math.Color4
import com.pico.spatial.core.math.Vector2
import com.pico.spatial.core.math.Vector3
import com.pico.spatial.ui.foundation.content.SpatialView
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.conflate
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.withContext
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

private const val TAG = "PortalStage"
private const val FLIP_MOUNTAIN_UV_V = false

/**
 * Attempts true **8K (`8192×8192` POT)** hero textures on physical PICO Space Pro (`swan` XR2 Gen 2),
 * automatically downgrading permanently to crisp **4K (`4096×4096` POT)** if any device hits native
 * OOM or Vulkan texture upload limits — zero crashes, zero blank scenes.
 */
@Volatile
private var hero8kSupported = true

private fun activeHeroRenderSize(): Int =
    if (hero8kSupported) PeakAssetEnhancer.EXPANDED_8K_SIZE else PeakAssetEnhancer.EXPANDED_4K_SIZE

private const val SKY_RENDER_SIZE = 2048
private const val TYPO_RENDER_W = 4096
private const val TYPO_RENDER_H = 1280

/** Single-threaded sequential worker so heavy 8K/4K texture synthesis never races or spikes heap. */
internal val spatialTextureDispatcher = Executors.newSingleThreadExecutor { r ->
    Thread(r, "GoldenMountainTex").apply {
        isDaemon = true
        priority = Thread.NORM_PRIORITY - 1
    }
}.asCoroutineDispatcher()

private data class VistaRenderRequest(
    val peak: FamousMountainPeak,
    val style: MountainRenderStyle,
    val window: PrimaryMetricWindow,
    val quotaPct: Int
)

private data class HeroCompositeResult(
    val heroBitmap: Bitmap,
    val blurredPreview256: Bitmap
)

private data class PreparedPortalTextures(
    val key: String,
    val peakStyleKey: String,
    val portalSky: Bitmap,
    val alpenglowHalo: Bitmap,
    val heroMountain: Bitmap?,
    val blurredHeroPreview: Bitmap?,
    val midgroundClouds: Bitmap,
    val heroTypography: Bitmap,
    val nearMotes: Bitmap,
    val haloOpacity: Float,
    val heroOpacity: Float,
    val cloudsOpacity: Float,
    val motesOpacity: Float,
    @Volatile var cpuBitmapsReleased: Boolean = false
) {
    /**
     * Frees transient 8K/4K CPU output bitmaps immediately AFTER `TextureResource.create` copies
     * them into GPU VRAM, dropping steady-state CPU heap from ~256MB down to ~0MB while keeping
     * the tiny 256KB `blurredHeroPreview` intact for instant Gaussian-blur peak transitions.
     */
    fun releaseHeavyCpuBitmaps() {
        if (cpuBitmapsReleased) return
        cpuBitmapsReleased = true
        listOf(portalSky, alpenglowHalo, heroMountain, midgroundClouds, heroTypography, nearMotes).forEach { bmp ->
            if (bmp != null && !bmp.isRecycled) {
                bmp.recycle()
            }
        }
    }
}

/**
 * Immutable thread-safe snapshot of repaired, pre-upscaled (`2048×2048` anti-ringing Lanczos-3 + CAS)
 * style-scoped peak layers. Never manually recycled while in-flight coroutines may reference it —
 * Android API 35's NativeAllocationRegistry reclaims native pixel memory automatically via GC.
 */
internal data class PeakSourceSet(
    val sourceKey: String,
    val voidBmp: Bitmap?,
    val coldBmp: Bitmap?,
    val goldenBmp: Bitmap?,
    val artworkBmp: Bitmap?,
    val ridgeBmp: Bitmap?,
    val twilightBaseBmp: Bitmap?,
    val frostBodyBmp: Bitmap?
)

internal class PeakBitmapCache {
    @Volatile
    private var cached: PeakSourceSet? = null

    @Synchronized
    fun getOrLoad(
        context: Context,
        peak: FamousMountainPeak,
        style: MountainRenderStyle
    ): PeakSourceSet {
        val key = "${peak.assetKey}_${style.id}"
        val existing = cached
        if (existing != null && existing.sourceKey == key) return existing

        fun loadLanczosCached(suffix: String, sharpen: Boolean): Bitmap? {
            val repaired = PeakAssetEnhancer.loadRepairedSource(context, peak, suffix) ?: return null
            val hi = PeakAssetEnhancer.upscaleLanczos3(repaired, PeakAssetEnhancer.EXPANDED_SOURCE_CACHE_SIZE)
            if (repaired !== hi && !repaired.isRecycled) {
                repaired.recycle()
            }
            if (sharpen) {
                PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi, sharpness = 0.85f, stride = 1)
            }
            return hi
        }

        // Load strictly the layers required for the active style (saves ~50% heap at 2048px cache!)
        val voidBmp = if (style == MountainRenderStyle.CINEMATIC_PHOTO || style == MountainRenderStyle.LIQUID_GLASS) {
            loadLanczosCached("void", sharpen = false)
        } else {
            null
        }
        val coldBmp = if (style == MountainRenderStyle.CINEMATIC_PHOTO) {
            loadLanczosCached("cold", sharpen = true)
        } else {
            null
        }
        val goldenBmp = if (style == MountainRenderStyle.CINEMATIC_PHOTO || style == MountainRenderStyle.LIQUID_GLASS) {
            loadLanczosCached("golden", sharpen = true)
        } else {
            null
        }
        val artworkBmp = when (style) {
            MountainRenderStyle.CINEMATIC_PHOTO, MountainRenderStyle.LIQUID_GLASS -> goldenBmp
            else -> loadLanczosCached(style.assetSuffix, sharpen = true)
                ?: loadLanczosCached("golden", sharpen = true)
        }
        val ridgeBmp = if (
            style == MountainRenderStyle.CINEMATIC_PHOTO ||
            style == MountainRenderStyle.LIQUID_GLASS ||
            style.usesOpticalGlass
        ) {
            loadLanczosCached("ridge", sharpen = false)
        } else {
            null
        }

        val twilightBaseBmp = if (
            style != MountainRenderStyle.CINEMATIC_PHOTO &&
            style != MountainRenderStyle.LIQUID_GLASS
        ) {
            artworkBmp?.let { buildTwilightBaseBitmap(it) }
        } else {
            null
        }
        val frostBodyBmp = if (style == MountainRenderStyle.LIQUID_GLASS) {
            voidBmp?.let { buildFrostGlassBitmap(it) }
        } else {
            null
        }

        val loaded = PeakSourceSet(
            sourceKey = key,
            voidBmp = voidBmp,
            coldBmp = coldBmp,
            goldenBmp = goldenBmp,
            artworkBmp = artworkBmp,
            ridgeBmp = ridgeBmp,
            twilightBaseBmp = twilightBaseBmp,
            frostBodyBmp = frostBodyBmp
        )
        cached = loaded
        Log.i(
            TAG,
            "Cached ${PeakAssetEnhancer.EXPANDED_SOURCE_CACHE_SIZE}px Lanczos3+CAS sources for $key " +
                "(void=${voidBmp != null}, cold=${coldBmp != null}, golden=${goldenBmp != null}, art=${artworkBmp != null}, ridge=${ridgeBmp != null})"
        )
        return loaded
    }

    fun clear() {
        cached = null
    }
}

private data class VistaMeshBundle(
    val sky: MeshData,
    val halo: MeshData?,
    val typography: MeshData,
    val hero: MeshData?,
    val clouds: MeshData,
    val motes: MeshData,
    val isSharedVolume: Boolean,
    val volumeDepthMeters: Float = 1.0f
)

private data class VistaLayerSpec(
    val entity: Entity,
    val meshData: MeshData?,
    val drawOrder: Int,
    val blendMode: BlendingMode
)

/**
 * Unified 6+1 layer feathered 3D panorama holder powering BOTH:
 * 1. **Shared Space `Form.Volumetric` diorama** ([PortalVolumeScene]) — `-20%` denser `1760×1200×800dp`
 *    curved 3D vista inside PICO OS 6 Shared Space with pure stationary fade-in (zero motion!).
 * 2. **Full Space `Stage` (`StageStyle.Mixed`) panorama** ([PortalStageScene]) — `-20%` tighter
 *    `62.4°` FOV at `5.5m..38m` with true 8K (auto-4K fallback) + 3D Gaussian-blur peak switching.
 */
private class VistaSceneHolder(private val sceneName: String) : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedTextureKey: String? = null
    private var appliedBlurBitmap: Bitmap? = null

    val sceneRoot = Entity().apply { setName("${sceneName}_root") }
    val vistaRoot = Entity().apply { setName("${sceneName}_vista_root") }
    val portalSkyEntity = Entity().apply { setName("${sceneName}_sky") }
    val alpenglowHaloEntity = Entity().apply { setName("${sceneName}_halo") }
    val heroTypographyEntity = Entity().apply { setName("${sceneName}_typography") }
    val heroBlurTransitionEntity = Entity().apply { setName("${sceneName}_hero_blur") }
    val heroMountainEntity = Entity().apply { setName("${sceneName}_hero") }
    val midgroundCloudEntity = Entity().apply { setName("${sceneName}_clouds") }
    val nearMotesEntity = Entity().apply { setName("${sceneName}_motes") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()

    private var skyTexture: TextureResource? = null
    private var haloTexture: TextureResource? = null
    private var typographyTexture: TextureResource? = null
    private var heroBlurTexture: TextureResource? = null
    private var heroTexture: TextureResource? = null
    private var cloudsTexture: TextureResource? = null
    private var motesTexture: TextureResource? = null

    private var skyMaterial: UnlitMaterial? = null
    private var haloMaterial: UnlitMaterial? = null
    private var typographyMaterial: UnlitMaterial? = null
    private var heroBlurMaterial: UnlitMaterial? = null
    private var heroMaterial: UnlitMaterial? = null
    private var cloudsMaterial: UnlitMaterial? = null
    private var motesMaterial: UnlitMaterial? = null

    private var targetHaloOpacity = 0f
    private var targetHeroOpacity = 0f
    private var targetCloudsOpacity = 0f
    private var targetMotesOpacity = 0f
    private var hasHeroBitmap = false
    private var hasBlurTransitionBitmap = false
    private var lastExpansionProgress = 1f
    private var lastSwitchHeroAlpha = 1f
    private var lastSwitchBlurAlpha = 0f

    fun setup(meshes: VistaMeshBundle, initialPrepared: PreparedPortalTextures?) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val drawGroup = DrawOrderGroup.create()
            sceneRoot.addChild(vistaRoot)

            // Halo & nearMotes use BlendingMode.ADD so light glow never introduces dark/black halos;
            // heroBlurTransitionEntity sits directly behind heroMountainEntity for peak-switch cross-dissolve.
            val vistaSpecs = listOf(
                VistaLayerSpec(portalSkyEntity, meshes.sky, 1, BlendingMode.TRANSPARENT),
                VistaLayerSpec(alpenglowHaloEntity, meshes.halo, 2, BlendingMode.ADD),
                VistaLayerSpec(heroTypographyEntity, meshes.typography, 3, BlendingMode.TRANSPARENT),
                VistaLayerSpec(heroBlurTransitionEntity, meshes.hero, 4, BlendingMode.TRANSPARENT),
                VistaLayerSpec(heroMountainEntity, meshes.hero, 5, BlendingMode.TRANSPARENT),
                VistaLayerSpec(midgroundCloudEntity, meshes.clouds, 6, BlendingMode.TRANSPARENT),
                VistaLayerSpec(nearMotesEntity, meshes.motes, 7, BlendingMode.ADD)
            )

            var sharedHeroMesh: MeshResource? = null
            vistaSpecs.forEachIndexed { idx, spec ->
                val meshData = spec.meshData ?: return@forEachIndexed
                val mesh = if (idx == 4 && sharedHeroMesh != null) {
                    sharedHeroMesh!!
                } else {
                    meshData.toMeshResource(flipV = FLIP_MOUNTAIN_UV_V).also {
                        it.toGlobal()
                        ownedMeshes.add(it)
                        if (idx == 3) sharedHeroMesh = it
                    }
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
                    0 -> skyMaterial = mat
                    1 -> haloMaterial = mat
                    2 -> typographyMaterial = mat
                    3 -> heroBlurMaterial = mat
                    4 -> heroMaterial = mat
                    5 -> cloudsMaterial = mat
                    6 -> motesMaterial = mat
                }
                spec.entity.components.set(ModelComponent(mesh, mat))
                spec.entity.components.set(DrawOrderGroupComponent(drawGroup, spec.drawOrder))
                vistaRoot.addChild(spec.entity)
            }
            heroBlurTransitionEntity.enabled = false

            Log.i(
                TAG,
                "Initialized $sceneName (meshes=${ownedMeshes.size}, targetHero=${activeHeroRenderSize()}px)"
            )
            if (initialPrepared != null) {
                applyTextures(initialPrepared)
            }
        }.onFailure { err ->
            Log.e(TAG, "Failed to initialize $sceneName scene", err)
        }
    }

    fun setBlurTransitionBitmap(bitmap: Bitmap?) {
        if (!initialized || closed || appliedBlurBitmap === bitmap) return
        appliedBlurBitmap = bitmap
        if (bitmap == null || bitmap.isRecycled) {
            hasBlurTransitionBitmap = false
            heroBlurTransitionEntity.enabled = false
            heroBlurMaterial?.setOpacity(0f)
            return
        }
        runCatching {
            heroBlurTexture = replaceTexture(heroBlurMaterial, heroBlurTexture, bitmap, isHero = false)
            hasBlurTransitionBitmap = heroBlurTexture != null
            updateDynamicParams(lastExpansionProgress, lastSwitchHeroAlpha, lastSwitchBlurAlpha)
        }.onFailure { err ->
            Log.w(TAG, "Failed to upload Gaussian blur transition bitmap: ${err.message}")
            hasBlurTransitionBitmap = false
        }
    }

    fun applyTextures(prepared: PreparedPortalTextures) {
        if (!initialized || closed || appliedTextureKey == prepared.key || prepared.cpuBitmapsReleased) return

        runCatching {
            targetHaloOpacity = prepared.haloOpacity
            targetHeroOpacity = prepared.heroOpacity
            targetCloudsOpacity = prepared.cloudsOpacity
            targetMotesOpacity = prepared.motesOpacity
            hasHeroBitmap = prepared.heroMountain != null

            skyTexture = replaceTexture(skyMaterial, skyTexture, prepared.portalSky, isHero = false)
            haloTexture = replaceTexture(haloMaterial, haloTexture, prepared.alpenglowHalo, isHero = false)
            typographyTexture = replaceTexture(typographyMaterial, typographyTexture, prepared.heroTypography, isHero = false)
            heroTexture = replaceTexture(heroMaterial, heroTexture, prepared.heroMountain, isHero = true)
            cloudsTexture = replaceTexture(cloudsMaterial, cloudsTexture, prepared.midgroundClouds, isHero = false)
            motesTexture = replaceTexture(motesMaterial, motesTexture, prepared.nearMotes, isHero = false)

            val uploadedHeroW = prepared.heroMountain?.width ?: 0
            appliedTextureKey = prepared.key
            prepared.releaseHeavyCpuBitmaps()
            updateDynamicParams(lastExpansionProgress, lastSwitchHeroAlpha, lastSwitchBlurAlpha)
            Log.i(
                TAG,
                "Applied $sceneName textures key=${prepared.key} hero=${uploadedHeroW}px (8kSupported=$hero8kSupported)"
            )
        }.onFailure { err ->
            Log.e(TAG, "Failed to upload $sceneName textures key=${prepared.key}", err)
        }
    }

    /**
     * Pure smooth stationary fade-in + 3D Gaussian-blur peak-switch cross-dissolve (zero motion!).
     */
    fun updateDynamicParams(
        expansionProgress: Float,
        switchHeroAlpha: Float = lastSwitchHeroAlpha,
        switchBlurAlpha: Float = lastSwitchBlurAlpha
    ) {
        if (!initialized || closed) return
        val t = expansionProgress.coerceIn(0f, 1f)
        val sHero = switchHeroAlpha.coerceIn(0f, 1f)
        val sBlur = switchBlurAlpha.coerceIn(0f, 1f)
        lastExpansionProgress = t
        lastSwitchHeroAlpha = sHero
        lastSwitchBlurAlpha = sBlur

        // Keep vistaRoot 100% stationary at origin & 1:1 scale (no translation or zoom animation)
        val heroReveal = smootherstep(0.00f, 0.52f, t)
        val skyReveal = smootherstep(0.00f, 0.62f, t)
        val haloReveal = smootherstep(0.10f, 0.76f, t)
        val typoReveal = smootherstep(0.14f, 0.80f, t)
        val cloudReveal = smootherstep(0.22f, 0.92f, t)
        val moteReveal = smootherstep(0.30f, 1.00f, t)

        val heroOp = (targetHeroOpacity * heroReveal * sHero).coerceIn(0f, 1f)
        val blurOp = (targetHeroOpacity * heroReveal * sBlur).coerceIn(0f, 1f)
        val skyOp = skyReveal.coerceIn(0f, 1f)
        val haloOp = (targetHaloOpacity * haloReveal).coerceIn(0f, 1f)
        val typoOp = typoReveal.coerceIn(0f, 1f)
        val cloudOp = (targetCloudsOpacity * cloudReveal).coerceIn(0f, 1f)
        val moteOp = (targetMotesOpacity * moteReveal).coerceIn(0f, 1f)

        skyMaterial?.setOpacity(skyOp)
        haloMaterial?.setOpacity(haloOp)
        typographyMaterial?.setOpacity(typoOp)
        heroBlurMaterial?.setOpacity(blurOp)
        heroMaterial?.setOpacity(heroOp)
        cloudsMaterial?.setOpacity(cloudOp)
        motesMaterial?.setOpacity(moteOp)

        portalSkyEntity.enabled = skyOp > 0.005f
        alpenglowHaloEntity.enabled = haloOp > 0.005f
        heroTypographyEntity.enabled = typoOp > 0.005f
        heroBlurTransitionEntity.enabled = hasBlurTransitionBitmap && blurOp > 0.005f
        heroMountainEntity.enabled = hasHeroBitmap && heroOp > 0.005f
        midgroundCloudEntity.enabled = cloudOp > 0.005f
        nearMotesEntity.enabled = moteOp > 0.005f
    }

    private fun replaceTexture(
        material: UnlitMaterial?,
        previous: TextureResource?,
        bitmap: Bitmap?,
        isHero: Boolean
    ): TextureResource? {
        if (material == null) return previous
        if (bitmap == null || bitmap.isRecycled) {
            material.setOpacity(0f)
            previous?.close()
            return null
        }

        fun uploadWithLimit(src: Bitmap, maxDimLimit: Int): TextureResource {
            val maxDim = max(src.width, src.height)
            return if (maxDim > maxDimLimit) {
                val scale = maxDimLimit.toFloat() / maxDim.toFloat()
                val fw = (src.width * scale).roundToInt().coerceAtLeast(1)
                val fh = (src.height * scale).roundToInt().coerceAtLeast(1)
                val scaled = Bitmap.createScaledBitmap(src, fw, fh, true)
                try {
                    TextureResource.create(scaled).apply { toGlobal() }
                } finally {
                    if (scaled !== src && !scaled.isRecycled) scaled.recycle()
                }
            } else {
                TextureResource.create(src).apply { toGlobal() }
            }
        }

        val next = runCatching {
            TextureResource.create(bitmap).apply { toGlobal() }
        }.recoverCatching { firstErr ->
            val maxDim = max(bitmap.width, bitmap.height)
            if (isHero && maxDim > PeakAssetEnhancer.EXPANDED_4K_SIZE) {
                hero8kSupported = false
                Log.w(
                    TAG,
                    "8K GPU upload (${bitmap.width}x${bitmap.height}) rejected (${firstErr.message}); permanently switching to 4K"
                )
                uploadWithLimit(bitmap, PeakAssetEnhancer.EXPANDED_4K_SIZE)
            } else if (maxDim > 2048) {
                Log.w(
                    TAG,
                    "TextureResource.create(${bitmap.width}x${bitmap.height}) failed (${firstErr.message}); falling back to 2048px"
                )
                uploadWithLimit(bitmap, 2048)
            } else {
                throw firstErr
            }
        }.recoverCatching { secondErr ->
            Log.w(TAG, "4K GPU fallback also failed (${secondErr.message}); final fallback to 2048px")
            uploadWithLimit(bitmap, 2048)
        }.getOrThrow()

        material.setBaseColorTexture(next)
        material.setBaseColor(Color4(1f, 1f, 1f, 1f))
        previous?.close()
        return next
    }

    override fun close() {
        if (closed) return
        closed = true
        appliedBlurBitmap = null
        runCatching {
            sceneRoot.destroy(true)
            listOf(
                skyTexture,
                haloTexture,
                heroBlurTexture,
                heroTexture,
                cloudsTexture,
                typographyTexture,
                motesTexture
            ).forEach { it?.close() }
            skyTexture = null
            haloTexture = null
            heroBlurTexture = null
            heroTexture = null
            cloudsTexture = null
            typographyTexture = null
            motesTexture = null
            ownedMeshes.forEach { it.close() }
            ownedMeshes.clear()
            ownedMaterials.forEach { it.close() }
            ownedMaterials.clear()
            Log.i(TAG, "$sceneName resources released")
        }.onFailure { err ->
            Log.w(TAG, "Error releasing $sceneName resources", err)
        }
    }
}

/**
 * Shared Space **Volumetric (`Form.Volumetric`) 6-layer feathered 3D curved mountain diorama**:
 * - Opens in **Shared Space** alongside all other PICO OS 6 apps.
 * - Unfolds progressively from right in front of the user with zero yellow ring.
 * - Composites crisp `2048×2048` luminance-sharpened mountain & sky textures at exact 1:1 peak aspect.
 */
@Composable
fun PortalVolumeScene(
    state: PortalSceneState,
    controller: PortalSceneController,
    widthMeters: Float,
    heightMeters: Float,
    depthMeters: Float,
    modifier: Modifier = Modifier
) {
    val safeW = widthMeters.coerceIn(0.60f, 3.20f)
    val safeH = heightMeters.coerceIn(0.50f, 2.40f)
    val safeD = depthMeters.coerceIn(0.35f, 1.40f)
    val heroSide = min(safeW * 0.90f, safeH * 0.94f)

    val meshBundle = remember(safeW, safeH, safeD) {
        VistaMeshBundle(
            sky = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "vol_feathered_sky",
                widthMeters = safeW * 0.96f,
                heightMeters = safeH * 0.96f,
                curveDepthMeters = safeD * 0.20f,
                zCenterMeters = -safeD * 0.34f
            ),
            halo = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "vol_alpenglow_halo",
                widthMeters = heroSide * 1.06f,
                heightMeters = heroSide * 1.06f,
                curveDepthMeters = safeD * 0.18f,
                zCenterMeters = -safeD * 0.25f
            ),
            typography = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "vol_hero_typography",
                widthMeters = heroSide * 0.78f,
                heightMeters = heroSide * 0.24f,
                curveDepthMeters = safeD * 0.13f,
                zCenterMeters = -safeD * 0.17f,
                yOffsetMeters = safeH * 0.27f,
                radialSegments = 24,
                verticalSegments = 8
            ),
            hero = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "vol_hero_mountain",
                widthMeters = heroSide,
                heightMeters = heroSide,
                curveDepthMeters = safeD * 0.16f,
                zCenterMeters = -safeD * 0.08f,
                yOffsetMeters = -safeH * 0.02f
            ),
            clouds = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "vol_midground_clouds",
                widthMeters = safeW * 0.84f,
                heightMeters = safeH * 0.36f,
                curveDepthMeters = safeD * 0.15f,
                zCenterMeters = safeD * 0.07f,
                yOffsetMeters = -safeH * 0.14f,
                radialSegments = 28,
                verticalSegments = 10
            ),
            motes = CurvedDomeGeometry.buildVolumeCurvedPanel(
                name = "vol_near_motes",
                widthMeters = safeW * 0.84f,
                heightMeters = safeH * 0.76f,
                curveDepthMeters = safeD * 0.13f,
                zCenterMeters = safeD * 0.19f,
                radialSegments = 24,
                verticalSegments = 12
            ),
            isSharedVolume = true,
            volumeDepthMeters = safeD
        )
    }

    VistaSpatialCanvas(
        sceneName = "shared_volume_panorama",
        state = state,
        controller = controller,
        meshBundle = meshBundle,
        expandSteps = 36,
        modifier = modifier
    )
}

/**
 * Full Space `Stage` (`StageStyle.Mixed`) 6-layer feathered 3D alpine panorama positioned safely
 * at `5.5m..38m` (well inside physical PICO Space Pro `swan` camera `farClip`), unfolding
 * progressively directly from in front of the user without any yellow ring.
 */
@Composable
fun PortalStageScene(
    state: PortalSceneState,
    controller: PortalSceneController,
    modifier: Modifier = Modifier
) {
    val meshBundle = remember(controller) {
        val shells = controller.domeLayerMeshes
        VistaMeshBundle(
            sky = controller.portalSkyShellMesh,
            halo = shells.getOrNull(3),
            typography = controller.heroTypographyShellMesh,
            hero = shells.getOrNull(1),
            clouds = controller.midgroundCloudShellMesh,
            motes = controller.nearMotesShellMesh,
            isSharedVolume = false
        )
    }

    VistaSpatialCanvas(
        sceneName = "full_stage_panorama",
        state = state,
        controller = controller,
        meshBundle = meshBundle,
        expandSteps = 42,
        modifier = modifier
    )
}

@Composable
private fun VistaSpatialCanvas(
    sceneName: String,
    state: PortalSceneState,
    controller: PortalSceneController,
    meshBundle: VistaMeshBundle,
    expandSteps: Int,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val latestState by rememberUpdatedState(state)
    val targetPeakStyleKey = "${state.activePeak.assetKey}_${state.activeStyle.id}"

    val sceneHolder = remember(sceneName) { VistaSceneHolder(sceneName) }
    var preparedTextures by remember(sceneName) { mutableStateOf<PreparedPortalTextures?>(null) }
    var texturesUploaded by remember(sceneName) { mutableStateOf(false) }

    // 3D peak/style switch transition state: current peak melts into Gaussian blur -> new peak fades in
    var settledPeakStyleKey by remember(sceneName) { mutableStateOf<String?>(null) }
    var lastBlurredPreview by remember(sceneName) { mutableStateOf<Bitmap?>(null) }
    var activeBlurBitmap by remember(sceneName) { mutableStateOf<Bitmap?>(null) }
    var switchHeroAlpha by remember(sceneName) { mutableFloatStateOf(1f) }
    var switchBlurAlpha by remember(sceneName) { mutableFloatStateOf(0f) }

    val bitmapCache = remember { PeakBitmapCache() }

    // Phase 1 of peak/style switch: smoothly melt the active 3D mountain into its Gaussian blur while loading
    LaunchedEffect(targetPeakStyleKey) {
        val settled = settledPeakStyleKey ?: return@LaunchedEffect
        if (settled != targetPeakStyleKey) {
            val preview = lastBlurredPreview
            if (preview != null && !preview.isRecycled) {
                activeBlurBitmap = preview
                val startBlur = switchBlurAlpha
                val startHero = switchHeroAlpha
                val steps = 8
                for (i in 1..steps) {
                    val ease = smootherstep(0f, 1f, i.toFloat() / steps)
                    switchBlurAlpha = startBlur + (0.92f - startBlur) * ease
                    switchHeroAlpha = startHero * (1f - ease)
                    delay(24L)
                }
            }
        } else if (switchBlurAlpha > 0.01f || switchHeroAlpha < 0.99f) {
            // User rapidly toggled back to the already-settled peak before the next peak finished: restore cleanly
            val startBlur = switchBlurAlpha
            val startHero = switchHeroAlpha
            val steps = 8
            for (i in 1..steps) {
                val ease = smootherstep(0f, 1f, i.toFloat() / steps)
                switchHeroAlpha = startHero + (1f - startHero) * ease
                switchBlurAlpha = startBlur * (1f - ease)
                delay(24L)
            }
            switchHeroAlpha = 1f
            switchBlurAlpha = 0f
            activeBlurBitmap = null
        }
    }

    // Phase 2 of peak/style switch: once new crisp 8K/4K peak arrives, dissolve blurred mist -> sharp mountain
    LaunchedEffect(preparedTextures?.peakStyleKey) {
        val prepared = preparedTextures ?: return@LaunchedEffect
        val arrivedKey = prepared.peakStyleKey
        val prevSettled = settledPeakStyleKey
        settledPeakStyleKey = arrivedKey
        prepared.blurredHeroPreview?.let { lastBlurredPreview = it }

        if (prevSettled != null && prevSettled != arrivedKey) {
            val startBlur = switchBlurAlpha.coerceAtLeast(0.86f)
            switchHeroAlpha = 0f
            val steps = 18
            for (i in 1..steps) {
                val ease = smootherstep(0f, 1f, i.toFloat() / steps)
                switchHeroAlpha = ease
                switchBlurAlpha = startBlur * (1f - ease)
                delay(24L)
            }
            switchHeroAlpha = 1f
            switchBlurAlpha = 0f
            activeBlurBitmap = null
        }
    }

    // Non-cancelling conflated render pipeline: the active 8K/4K render ALWAYS finishes and publishes
    // even while DAYLIGHT_CYCLE ticks every 1.0s — permanently eliminating livelock!
    LaunchedEffect(sceneName) {
        snapshotFlow {
            val s = latestState
            val rawPct = (s.quotaFraction.coerceIn(0f, 1f) * 100f).roundToInt()
            // Quantize to 2% daylight buckets in 8K mode for ultra-smooth animation at half GPU bandwidth
            val quantizedPct = if (hero8kSupported && rawPct in 1..99) (rawPct / 2) * 2 else rawPct
            VistaRenderRequest(
                peak = s.activePeak,
                style = s.activeStyle,
                window = s.activeWindow,
                quotaPct = quantizedPct
            )
        }
            .distinctUntilChanged()
            .conflate()
            .collect { req ->
                val next = withContext(spatialTextureDispatcher) {
                    val sources = bitmapCache.getOrLoad(context, req.peak, req.style)
                    buildPortalTextures(
                        key = "${req.peak.assetKey}_${req.style.id}_${req.window.id}_${req.quotaPct}",
                        peak = req.peak,
                        style = req.style,
                        window = req.window,
                        quotaFraction = req.quotaPct / 100f,
                        quotaPct = req.quotaPct,
                        voidBmp = sources.voidBmp,
                        coldBmp = sources.coldBmp,
                        goldenBmp = sources.goldenBmp,
                        artworkBmp = sources.artworkBmp,
                        twilightBaseBmp = sources.twilightBaseBmp,
                        frostBodyBmp = sources.frostBodyBmp,
                        ridgeBmp = sources.ridgeBmp
                    )
                }
                val isPeakStyleSwitch = settledPeakStyleKey != null && settledPeakStyleKey != next.peakStyleKey
                if (isPeakStyleSwitch) {
                    // Atomically zero new hero alpha & keep outgoing blur visible before uploading new 8K texture
                    val prevBlur = lastBlurredPreview
                    if (activeBlurBitmap == null && prevBlur != null && !prevBlur.isRecycled) {
                        activeBlurBitmap = prevBlur
                    }
                    switchBlurAlpha = switchBlurAlpha.coerceAtLeast(0.86f)
                    switchHeroAlpha = 0f
                } else if (settledPeakStyleKey == next.peakStyleKey) {
                    next.blurredHeroPreview?.let { lastBlurredPreview = it }
                }
                preparedTextures = next
            }
    }

    // Pure smooth stationary fade-in once textures upload (zero translation or scale motion)
    LaunchedEffect(texturesUploaded, state.portalPlayToken) {
        if (!texturesUploaded) return@LaunchedEffect
        val cur = controller.state.value
        if (!cur.autoExpandActive) {
            if (cur.expansionProgress < 0.05f) {
                controller.applyExpansionProgress(1.0f)
            }
            return@LaunchedEffect
        }

        controller.applyExpansionProgress(0.0f)
        for (i in 1..expandSteps) {
            if (!controller.state.value.autoExpandActive) break
            controller.applyExpansionProgress(i.toFloat() / expandSteps)
            delay(26L)
        }
    }

    DisposableEffect(sceneName) {
        onDispose {
            sceneHolder.close()
            bitmapCache.clear()
        }
    }

    val currentPrepared = preparedTextures
    val currentExpansion = state.expansionProgress
    val curBlurBmp = activeBlurBitmap
    val curSwitchHeroAlpha = switchHeroAlpha
    val curSwitchBlurAlpha = switchBlurAlpha

    SpatialView(
        modifier = modifier.fillMaxSize(),
        initial = { content, _ ->
            content.addEntity(sceneHolder.sceneRoot)
            sceneHolder.setup(meshBundle, currentPrepared)
            sceneHolder.setBlurTransitionBitmap(curBlurBmp)
            if (sceneHolder.appliedTextureKey != null) {
                texturesUploaded = true
            }
            sceneHolder.updateDynamicParams(currentExpansion, curSwitchHeroAlpha, curSwitchBlurAlpha)
        },
        update = { _, _ ->
            sceneHolder.setBlurTransitionBitmap(curBlurBmp)
            sceneHolder.updateDynamicParams(currentExpansion, curSwitchHeroAlpha, curSwitchBlurAlpha)
            currentPrepared?.let {
                sceneHolder.applyTextures(it)
                if (sceneHolder.appliedTextureKey != null && !texturesUploaded) {
                    texturesUploaded = true
                }
            }
            sceneHolder.updateDynamicParams(currentExpansion, curSwitchHeroAlpha, curSwitchBlurAlpha)
        }
    )
}

internal fun MeshData.toMeshResource(flipV: Boolean): MeshResource {
    val count = vertexCount
    val posList = ArrayList<Vector3>(count)
    val normList = ArrayList<Vector3>(count)
    val uvList = ArrayList<Vector2>(count)

    var minX = Float.POSITIVE_INFINITY
    var minY = Float.POSITIVE_INFINITY
    var minZ = Float.POSITIVE_INFINITY
    var maxX = Float.NEGATIVE_INFINITY
    var maxY = Float.NEGATIVE_INFINITY
    var maxZ = Float.NEGATIVE_INFINITY

    for (i in 0 until count) {
        val x = positions[i * 3]
        val y = positions[i * 3 + 1]
        val z = positions[i * 3 + 2]
        posList.add(Vector3(x, y, z))
        normList.add(Vector3(normals[i * 3], normals[i * 3 + 1], normals[i * 3 + 2]))
        val u = uvs[i * 2]
        val v = if (flipV) 1f - uvs[i * 2 + 1] else uvs[i * 2 + 1]
        uvList.add(Vector2(u, v))

        if (x < minX) minX = x
        if (y < minY) minY = y
        if (z < minZ) minZ = z
        if (x > maxX) maxX = x
        if (y > maxY) maxY = y
        if (z > maxZ) maxZ = z
    }

    val bounds = BoundingBox(
        Vector3((minX + maxX) * 0.5f, (minY + maxY) * 0.5f, (minZ + maxZ) * 0.5f),
        Vector3((maxX - minX) * 0.5f, (maxY - minY) * 0.5f, (maxZ - minZ) * 0.5f)
    )
    val model = MeshModel(
        positions = posList,
        triangleIndices = this.indices.toList(),
        normals = normList,
        uv0 = uvList
    )
    return MeshResource.createWithMeshModel(model, bounds, name)
}

private fun buildPortalTextures(
    key: String,
    peak: FamousMountainPeak,
    style: MountainRenderStyle,
    window: PrimaryMetricWindow,
    quotaFraction: Float,
    quotaPct: Int,
    voidBmp: Bitmap?,
    coldBmp: Bitmap?,
    goldenBmp: Bitmap?,
    artworkBmp: Bitmap?,
    twilightBaseBmp: Bitmap?,
    frostBodyBmp: Bitmap?,
    ridgeBmp: Bitmap?
): PreparedPortalTextures {
    val portalSky = renderFeatheredPortalSkyBitmap(style, peak.isPinkAlpenglow, quotaFraction)
    val halo = renderAlpenglowHaloBitmap(peak, style, quotaFraction)
    val heroResult = composeMountainBitmapForSize(
        targetSize = activeHeroRenderSize(),
        applyPanoramaFeather = true,
        peak = peak,
        style = style,
        quotaFraction = quotaFraction,
        voidBmp = voidBmp,
        coldBmp = coldBmp,
        goldenBmp = goldenBmp,
        artworkBmp = artworkBmp,
        twilightBaseBmp = twilightBaseBmp,
        frostBodyBmp = frostBodyBmp,
        ridgeBmp = ridgeBmp
    )
    val midgroundClouds = renderMidgroundCloudsBitmap(style, peak.isPinkAlpenglow, quotaFraction)
    val heroTypography = renderHeroTypographyBitmap(
        window = window,
        style = style,
        isPinkAlpenglow = peak.isPinkAlpenglow,
        daylight = quotaFraction,
        quotaPct = quotaPct
    )
    val nearMotes = renderNearMotesBitmap(peak.isPinkAlpenglow, quotaFraction)

    val haloAlpha = when {
        style == MountainRenderStyle.LIQUID_GLASS -> 0.36f
        quotaFraction > 0.25f -> (0.28f + 0.42f * ((quotaFraction - 0.25f) / 0.75f)).coerceIn(0f, 0.72f)
        else -> 0.22f
    }
    val heroAlpha = when (style) {
        MountainRenderStyle.LIQUID_GLASS -> 0.92f
        MountainRenderStyle.MONET_PRISM -> 0.96f
        else -> 1.0f
    }
    val cloudsAlpha = if (quotaFraction < 0.25f) 0.14f else 0.20f
    val motesAlpha = if (style == MountainRenderStyle.INK_WASH) 0.24f else 0.42f

    return PreparedPortalTextures(
        key = key,
        peakStyleKey = "${peak.assetKey}_${style.id}",
        portalSky = portalSky,
        alpenglowHalo = halo,
        heroMountain = heroResult?.heroBitmap,
        blurredHeroPreview = heroResult?.blurredPreview256,
        midgroundClouds = midgroundClouds,
        heroTypography = heroTypography,
        nearMotes = nearMotes,
        haloOpacity = haloAlpha,
        heroOpacity = heroAlpha,
        cloudsOpacity = cloudsAlpha,
        motesOpacity = motesAlpha
    )
}

/**
 * True `8K` (`8192×8192` POT, with zero-crash auto-fallback to `4K` `4096×4096`) mountain compositor:
 * 1. Composites 1:1 at `2048×2048` directly from style-scoped Lanczos-3+CAS cached sources + optical lighting.
 * 2. Applies source-scale clarity (`stride=3` + `stride=1` CAS + deterministic ridge micro-detail)
 *    at the exact `768 -> 2048` pixel pitch AND snapshots a 256px feathered Gaussian blur preview.
 * 3. Streams `2048 -> 8192` (8K) via exact 4-phase Catmull-Rom + inline panorama feathering (`<3 MB`
 *    temp heap), automatically downgrading to streaming `4096×4096` (4K) if native OOM occurs.
 */
private fun composeMountainBitmapForSize(
    targetSize: Int,
    applyPanoramaFeather: Boolean,
    peak: FamousMountainPeak,
    style: MountainRenderStyle,
    quotaFraction: Float,
    voidBmp: Bitmap?,
    coldBmp: Bitmap?,
    goldenBmp: Bitmap?,
    artworkBmp: Bitmap?,
    twilightBaseBmp: Bitmap?,
    frostBodyBmp: Bitmap?,
    ridgeBmp: Bitmap?
): HeroCompositeResult? {
    val reference = when (style) {
        MountainRenderStyle.CINEMATIC_PHOTO -> goldenBmp ?: coldBmp ?: voidBmp
        MountainRenderStyle.LIQUID_GLASS -> voidBmp ?: goldenBmp
        else -> artworkBmp ?: goldenBmp
    } ?: return null

    val workSize = min(targetSize, PeakAssetEnhancer.EXPANDED_SOURCE_CACHE_SIZE)
    val w = workSize
    val h = workSize
    val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(out)
    val fullRect = RectF(0f, 0f, w.toFloat(), h.toFloat())
    val mirror = peak.mirrorLakeMetrics
    val snowBaseNorm = mirror?.snowBaseNorm ?: peak.foregroundSnowBaseNorm

    val warmStops = buildAlpenglowMaskStops(
        fraction = quotaFraction.toDouble(),
        effectivePeakTop = peak.peakTopNormalized,
        isMirrorLake = mirror != null,
        shoreNorm = mirror?.shoreNorm ?: 0.654,
        snowBaseNorm = snowBaseNorm,
        reflBottomNorm = mirror?.reflBottomNorm,
        inverted = false
    )
    val unlitStops = buildAlpenglowMaskStops(
        fraction = quotaFraction.toDouble(),
        effectivePeakTop = peak.peakTopNormalized,
        isMirrorLake = mirror != null,
        shoreNorm = mirror?.shoreNorm ?: 0.654,
        snowBaseNorm = snowBaseNorm,
        reflBottomNorm = mirror?.reflBottomNorm,
        inverted = true
    )

    val hiFilterPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

    fun drawLayer(bmp: Bitmap, paint: Paint? = null) {
        if (bmp.isRecycled) return
        canvas.drawBitmap(bmp, null, fullRect, paint ?: hiFilterPaint)
    }

    // 1. Base & sunlit layers by render style (cached 1536px bicubic+CAS -> native 3072px canvas)
    when (style) {
        MountainRenderStyle.CINEMATIC_PHOTO -> {
            val coldVis = (quotaFraction / 0.14f).coerceIn(0f, 1f)
            voidBmp?.let { drawLayer(it) }
            if (coldVis > 0.01f) {
                coldBmp?.let { bmp ->
                    val coldPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                        alpha = (coldVis * 255f).roundToInt().coerceIn(0, 255)
                    }
                    drawLayer(bmp, coldPaint)
                }
            }
            if (quotaFraction > 0.005f) {
                goldenBmp?.let { bmp ->
                    val litMasked = applyVerticalAlphaMask(bmp, warmStops, applyVivid = true)
                    drawLayer(litMasked, hiFilterPaint)
                    litMasked.recycle()
                }
            }
        }

        MountainRenderStyle.LIQUID_GLASS -> {
            (frostBodyBmp ?: voidBmp)?.let { bmp ->
                val bodyPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                    alpha = (0.58f * 255f).roundToInt()
                }
                drawLayer(bmp, bodyPaint)
            }
            if (quotaFraction > 0.005f) {
                goldenBmp?.let { bmp ->
                    val litMasked = applyVerticalAlphaMask(bmp, warmStops, applyVivid = true)
                    val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                        alpha = (0.76f * 255f).roundToInt()
                    }
                    drawLayer(litMasked, glowPaint)
                    litMasked.recycle()
                }
            }
        }

        else -> {
            val litAlpha = when (style) {
                MountainRenderStyle.MONET_PRISM -> 0.94f
                MountainRenderStyle.EASTERN_SHANSHUI -> 0.96f
                else -> 1.0f
            }
            (twilightBaseBmp ?: artworkBmp)?.let { bmp ->
                val basePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                    alpha = (0.96f * litAlpha * 255f).roundToInt().coerceIn(0, 255)
                }
                drawLayer(bmp, basePaint)
            }
            if (quotaFraction > 0.005f) {
                artworkBmp?.let { bmp ->
                    val litMasked = applyVerticalAlphaMask(bmp, warmStops, applyVivid = true)
                    val litPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                        alpha = (litAlpha * 255f).roundToInt().coerceIn(0, 255)
                    }
                    drawLayer(litMasked, litPaint)
                    litMasked.recycle()
                }
            }
        }
    }

    // 2. Clean alpha-preserving multi-BlendMode lighting (ZERO CPU COLOR_DODGE, ZERO alpha-destroying MULTIPLY!)
    val peakTopY = h * peak.peakTopNormalized.toFloat()
    val sunX = w * 0.46f
    val sunY = peakTopY + h * 0.05f
    val moonX = w * 0.74f
    val moonY = peakTopY + h * 0.04f
    val sunStrength = ((quotaFraction - 0.12f) / 0.88f).coerceIn(0f, 1f)
    val lunarStrength = ((0.55f - quotaFraction) / 0.55f).coerceIn(0f, 1f)

    // Pass 1 (SRC_ATOP): subtle deep-indigo valley anchor preserving 100% of destination alpha
    val troughAlpha = ((if (style.usesOpticalGlass) 0.24f else 0.15f) * 255f).roundToInt()
    val troughPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(
                AndroidColor.argb(0, 14, 24, 50),
                AndroidColor.argb(0, 14, 24, 50),
                AndroidColor.argb(troughAlpha, 14, 24, 50)
            ),
            floatArrayOf(0f, 0.62f, 1f),
            Shader.TileMode.CLAMP
        )
        xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_ATOP)
    }
    canvas.drawRect(fullRect, troughPaint)

    // Pass 2 (OVERLAY): sculpted crystal facet contrast relief for optical glass styles
    if (style.usesOpticalGlass) {
        val overlayPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, w.toFloat(), h.toFloat(),
                intArrayOf(
                    AndroidColor.argb(72, 221, 244, 255),
                    AndroidColor.argb(24, 255, 255, 255),
                    AndroidColor.argb(46, 12, 25, 48),
                    AndroidColor.argb(64, 255, 210, 136)
                ),
                floatArrayOf(0f, 0.35f, 0.68f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.OVERLAY)
        }
        canvas.drawRect(fullRect, overlayPaint)
    }

    // Pass 3 (SCREEN): sunlit snow crest brilliance + directional warm alpenglow bloom
    if (sunStrength > 0.01f) {
        val gain = if (style == MountainRenderStyle.INK_WASH) 0.15f else 0.30f
        val coreA = (gain * sunStrength * 255f).roundToInt().coerceIn(0, 255)
        val edgeA = (gain * 0.50f * sunStrength * 255f).roundToInt().coerceIn(0, 255)
        val cR = 255
        val cG = if (peak.isPinkAlpenglow) 182 else 218
        val cB = if (peak.isPinkAlpenglow) 178 else 124
        val eR = if (peak.isPinkAlpenglow) 240 else 255
        val eG = if (peak.isPinkAlpenglow) 108 else 152
        val eB = if (peak.isPinkAlpenglow) 132 else 64
        val sunPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                sunX, sunY, min(w, h) * 0.56f,
                intArrayOf(
                    AndroidColor.argb(coreA, cR, cG, cB),
                    AndroidColor.argb(edgeA, eR, eG, eB),
                    AndroidColor.argb(0, eR, eG, eB)
                ),
                floatArrayOf(0f, 0.46f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.SCREEN)
        }
        canvas.drawRect(fullRect, sunPaint)
    }

    if (lunarStrength > 0.01f) {
        val coreA = (0.24f * lunarStrength * 255f).roundToInt().coerceIn(0, 255)
        val edgeA = (0.11f * lunarStrength * 255f).roundToInt().coerceIn(0, 255)
        val moonPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                moonX, moonY, min(w, h) * 0.54f,
                intArrayOf(
                    AndroidColor.argb(coreA, 199, 228, 255),
                    AndroidColor.argb(edgeA, 93, 146, 207),
                    AndroidColor.argb(0, 93, 146, 207)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.SCREEN)
        }
        canvas.drawRect(fullRect, moonPaint)
    }

    // Pass 4 (ADD): delicate sunrise terminator scatter ribbon along live quota edge
    if (quotaFraction in 0.03f..0.97f) {
        val baseNorm = (snowBaseNorm ?: 1.0).toFloat()
        val span = max(0.05f, baseNorm - peak.peakTopNormalized.toFloat())
        val lineY = baseNorm - quotaFraction * span
        val centerY = h * lineY
        val bandHalf = h * 0.055f
        val glowA = (0.24f * 255f).roundToInt()
        val gR = 255
        val gG = if (peak.isPinkAlpenglow) 154 else 201
        val gB = if (peak.isPinkAlpenglow) 178 else 102
        val termPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, centerY - bandHalf, 0f, centerY + bandHalf,
                intArrayOf(
                    AndroidColor.argb(0, gR, gG, gB),
                    AndroidColor.argb(glowA, gR, gG, gB),
                    AndroidColor.argb(0, gR, gG, gB)
                ),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
        }
        canvas.drawRect(0f, centerY - bandHalf, w.toFloat(), centerY + bandHalf, termPaint)
    }

    // 3. Re-clip strictly to the pre-upscaled mountain silhouette alpha so glow never bleeds into sky
    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    drawLayer(reference, maskPaint)

    // 4. Crisp moonlight / etched-crystal ridge rim on top
    ridgeBmp?.let { bmp ->
        val rimAlpha = when {
            style == MountainRenderStyle.LIQUID_GLASS -> 0.88f
            style == MountainRenderStyle.CINEMATIC_PHOTO ->
                if (quotaFraction < 0.85f) ((0.85f - quotaFraction) / 0.85f) * 0.76f else 0f
            style.usesOpticalGlass -> 0.32f
            else -> 0f
        }
        if (rimAlpha > 0.01f) {
            val ridgePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                alpha = (rimAlpha * 255f).roundToInt().coerceIn(0, 255)
                if (style == MountainRenderStyle.LIQUID_GLASS) {
                    xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
                }
            }
            if (style == MountainRenderStyle.LIQUID_GLASS) {
                drawLayer(bmp, ridgePaint)
            } else {
                val ridgeMasked = applyVerticalAlphaMask(bmp, unlitStops, applyVivid = false)
                drawLayer(ridgeMasked, ridgePaint)
                ridgeMasked.recycle()
            }
        }
    }

    // 5. Source-scale edge clarity (`stride=3` + `stride=1` CAS + deterministic alpine micro-detail)
    // right at the 2048px composite pitch (2.67px/source-px) before 8K/4K upscaling!
    PeakAssetEnhancer.applySourceScaleClarity(
        bmp = out,
        addMicroDetail = style != MountainRenderStyle.LIQUID_GLASS
    )

    // 6. Snapshot a lightweight feathered 256×256 Gaussian blur of THIS mountain (~4ms, 256KB)
    // so switching to the next peak immediately dissolves from this mountain's true colors!
    val blurSeed = Bitmap.createBitmap(256, 256, Bitmap.Config.ARGB_8888)
    val seedCanvas = Canvas(blurSeed)
    val seedRect = RectF(0f, 0f, 256f, 256f)
    seedCanvas.drawBitmap(out, null, seedRect, Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG))
    if (applyPanoramaFeather) {
        val seedFeather = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
        }
        seedCanvas.drawBitmap(heroMountainFeatherMaskBmp, null, seedRect, seedFeather)
    }
    val blurredPreview = PeakAssetEnhancer.createGaussianBlurredSnapshot(blurSeed, outSize = 256, blurRadius = 11)
    if (!blurSeed.isRecycled) blurSeed.recycle()

    // 7. Attempt true 8K (8192×8192 POT) via streaming 4× Catmull-Rom + inline feathering (<3 MB heap),
    // seamlessly auto-downgrading to crisp 4K (4096×4096 POT) if native memory allocation fails!
    var featherAppliedInline = false
    val finalOut: Bitmap = if (targetSize == workSize * 4 && hero8kSupported) {
        val attempt8k = runCatching {
            val maskBytes = if (applyPanoramaFeather) heroMountainFeatherMaskAlpha else null
            PeakAssetEnhancer.upscale4xStreamingBicubic(
                source = out,
                featherMaskAlpha = maskBytes,
                featherMaskSize = if (applyPanoramaFeather) 1024 else 0
            )
        }
        if (attempt8k.isSuccess) {
            out.recycle()
            featherAppliedInline = applyPanoramaFeather
            attempt8k.getOrThrow()
        } else {
            hero8kSupported = false
            Log.w(
                TAG,
                "8K Bitmap allocation/upscale failed (${attempt8k.exceptionOrNull()?.message}); downgrading to 4K 4096px"
            )
            val hi4k = PeakAssetEnhancer.upscale2xStreamingBicubic(out)
            out.recycle()
            PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi4k, sharpness = 0.88f, stride = 1)
            PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi4k, sharpness = 0.56f, stride = 2)
            hi4k
        }
    } else if (targetSize >= workSize * 2) {
        val hi4k = PeakAssetEnhancer.upscale2xStreamingBicubic(out)
        out.recycle()
        PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi4k, sharpness = 0.88f, stride = 1)
        PeakAssetEnhancer.applyContrastAdaptiveSharpen(hi4k, sharpness = 0.56f, stride = 2)
        hi4k
    } else {
        out
    }

    // 8. Apply rounded-corner passthrough feathering at full resolution when not applied inline
    if (applyPanoramaFeather && !featherAppliedInline) {
        val finalCanvas = Canvas(finalOut)
        val finalRect = RectF(0f, 0f, finalOut.width.toFloat(), finalOut.height.toFloat())
        val edgeFeatherPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
        }
        finalCanvas.drawBitmap(heroMountainFeatherMaskBmp, null, finalRect, edgeFeatherPaint)
    }

    return HeroCompositeResult(heroBitmap = finalOut, blurredPreview256 = blurredPreview)
}

private fun smootherstep(edge0: Float, edge1: Float, x: Float): Float {
    val t = ((x - edge0) / (edge1 - edge0)).coerceIn(0f, 1f)
    return t * t * t * (t * (t * 6f - 15f) + 10f)
}

/**
 * Signed distance field for a rounded rectangle centered at the origin with half-extents `(hx, hy)`
 * and circular corner radius `r` (all in degrees). Negative inside, zero on perimeter, positive outside.
 */
private fun sdRoundedBox(px: Float, py: Float, hx: Float, hy: Float, r: Float): Float {
    val qx = abs(px) - (hx - r)
    val qy = abs(py) - (hy - r)
    val ox = max(qx, 0f)
    val oy = max(qy, 0f)
    val outside = sqrt(ox * ox + oy * oy)
    val inside = min(max(qx, qy), 0f)
    return outside + inside - r
}

/**
 * Cached 1024×1024 big-rounded-corner (`r = 20°`) deep alpha-to-passthrough feather mask for the
 * `portal_feathered_sky_shell`.
 */
private val portalSkyFeatherMaskBmp: Bitmap by lazy {
    val w = 1024
    val h = 1024
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val pixels = IntArray(w * h)
    for (y in 0 until h) {
        val vTopDown = y.toFloat() / (h - 1)
        val pitchDeg = 55.0f - vTopDown * 94.0f
        val botWeight = smootherstep(-12.0f, -28.0f, pitchDeg)
        val topWeight = smootherstep(24.0f, 42.0f, pitchDeg)
        val featherIn = 12.5f * (1.0f - 0.60f * botWeight)
        val featherOut = 16.5f * (1.0f - 0.48f * botWeight) - 3.0f * topWeight
        val pitchCentered = (pitchDeg - 5.0f) / 40.0f

        for (x in 0 until w) {
            val u = x.toFloat() / (w - 1)
            val yawDeg = (u - 0.5f) * 102.0f
            val sd = sdRoundedBox(yawDeg, pitchDeg - 5.0f, hx = 28.5f, hy = 36.2f, r = 20.0f)
            val angle = atan2(pitchCentered, yawDeg / 42.0f)
            val cosA = cos(angle)
            val sideWeight = (cosA * cosA) * (1.0f - botWeight)
            val wispDeg = (1.6f * sin(angle * 5f + 0.3f) + 0.9f * cos(angle * 8f - 0.7f)) * sideWeight
            val t = (sd + featherIn - wispDeg) / (featherIn + featherOut)
            val alpha = 1f - smootherstep(0f, 1f, t)
            pixels[y * w + x] = AndroidColor.argb((alpha * 255f).roundToInt().coerceIn(0, 255), 255, 255, 255)
        }
    }
    bmp.setPixels(pixels, 0, w, 0, 0, w, h)
    bmp
}

/**
 * Cached 1024×1024 single-byte alpha table for zero-overhead inline feathering during streaming 8K synthesis.
 */
private val heroMountainFeatherMaskAlpha: ByteArray by lazy {
    val w = 1024
    val h = 1024
    val out = ByteArray(w * h)
    for (y in 0 until h) {
        val vTopDown = y.toFloat() / (h - 1)
        val pitchDeg = 39.0f - vTopDown * 78.0f
        val botWeight = smootherstep(-14.0f, -28.0f, pitchDeg)
        val featherIn = 9.0f * (1.0f - 0.50f * botWeight)
        val featherOut = 10.5f * (1.0f - 0.28f * botWeight)

        for (x in 0 until w) {
            val u = x.toFloat() / (w - 1)
            val yawDeg = (u - 0.5f) * 78.0f
            val sd = sdRoundedBox(yawDeg, pitchDeg - 2.5f, hx = 28.0f, hy = 34.2f, r = 18.0f)
            val t = (sd + featherIn) / (featherIn + featherOut)
            val alpha = 1f - smootherstep(0f, 1f, t)
            out[y * w + x] = (alpha * 255f).roundToInt().coerceIn(0, 255).toByte()
        }
    }
    out
}

/**
 * Cached 1024×1024 big-rounded-corner (`r = 18°`) feather mask bitmap built directly from [heroMountainFeatherMaskAlpha].
 */
private val heroMountainFeatherMaskBmp: Bitmap by lazy {
    val w = 1024
    val h = 1024
    val alphas = heroMountainFeatherMaskAlpha
    val pixels = IntArray(w * h) { i ->
        ((alphas[i].toInt() and 0xFF) shl 24) or 0x00FFFFFF
    }
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    bmp.setPixels(pixels, 0, w, 0, 0, w, h)
    bmp
}

private fun applyVerticalAlphaMask(
    source: Bitmap,
    stops: Array<Pair<Float, androidx.compose.ui.graphics.Color>>,
    applyVivid: Boolean
): Bitmap {
    val w = source.width
    val h = source.height
    val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(out)
    val drawPaint = if (applyVivid) {
        val sat = 1.22f
        val invSat = 1f - sat
        val rW = 0.213f * invSat
        val gW = 0.715f * invSat
        val bW = 0.072f * invSat
        val c = 1.07f
        val t = -128f * (c - 1f) + 3f
        Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
            colorFilter = ColorMatrixColorFilter(
                AndroidColorMatrix(
                    floatArrayOf(
                        (rW + sat) * c, gW * c,         bW * c,         0f, t,
                        rW * c,         (gW + sat) * c, bW * c,         0f, t,
                        rW * c,         gW * c,         (bW + sat) * c, 0f, t,
                        0f,             0f,             0f,             1f, 0f
                    )
                )
            )
        }
    } else {
        Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    }
    canvas.drawBitmap(source, 0f, 0f, drawPaint)

    val positions = FloatArray(stops.size) { stops[it].first }
    val colors = IntArray(stops.size) { stops[it].second.toArgb() }
    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(0f, 0f, 0f, h.toFloat(), colors, positions, Shader.TileMode.CLAMP)
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), maskPaint)
    return out
}

internal fun buildTwilightBaseBitmap(source: Bitmap): Bitmap {
    val out = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(out)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        colorFilter = ColorMatrixColorFilter(
            AndroidColorMatrix(
                floatArrayOf(
                    0.30f, 0.04f, 0.04f, 0f, -18f,
                    0.04f, 0.40f, 0.08f, 0f, -10f,
                    0.06f, 0.14f, 0.80f, 0f, 10f,
                    0f, 0f, 0f, 1f, 0f
                )
            )
        )
    }
    canvas.drawBitmap(source, 0f, 0f, paint)
    return out
}

internal fun buildFrostGlassBitmap(source: Bitmap): Bitmap {
    val out = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(out)
    val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        colorFilter = ColorMatrixColorFilter(
            AndroidColorMatrix(
                floatArrayOf(
                    0.66f, 0.10f, 0.18f, 0f, 8f,
                    0.08f, 0.78f, 0.24f, 0f, 22f,
                    0.12f, 0.24f, 1.08f, 0f, 44f,
                    0f, 0f, 0f, 1f, 0f
                )
            )
        )
    }
    canvas.drawBitmap(source, 0f, 0f, paint)
    return out
}

/**
 * Generates a crisp **`2048×2048`** alpine sky texture matching macOS sky palettes + soft-glow
 * night-only stars (zero sub-pixel aliasing!), masked by [portalSkyFeatherMaskBmp].
 */
private fun renderFeatheredPortalSkyBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = SKY_RENDER_SIZE
    val h = SKY_RENDER_SIZE
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val (topColor, midColor, horizonColor) = macOsSkyStops(style, isPinkAlpenglow, daylight)

    val top = topColor.copy(alpha = 1f).toArgb()
    val mid = midColor.copy(alpha = 1f).toArgb()
    val horizon = horizonColor.copy(alpha = 1f).toArgb()
    val nadir = AndroidColor.rgb(
        ((AndroidColor.red(horizon) * 0.52f) + (AndroidColor.red(top) * 0.28f)).toInt().coerceIn(0, 255),
        ((AndroidColor.green(horizon) * 0.52f) + (AndroidColor.green(top) * 0.28f)).toInt().coerceIn(0, 255),
        ((AndroidColor.blue(horizon) * 0.56f) + (AndroidColor.blue(top) * 0.32f)).toInt().coerceIn(0, 255)
    )

    val skyPaint = Paint(Paint.DITHER_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(top, mid, horizon, nadir),
            floatArrayOf(0.0f, 0.34f, 0.62f, 1.0f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), skyPaint)

    // Crisp alpine starfield ONLY during true twilight/night (`daylight < 0.42f`) with smooth 2K halos
    val starVisibility = if (daylight >= 0.42f) 0f else ((0.42f - daylight) / 0.42f).pow(1.35f)
    if (starVisibility > 0.02f) {
        val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        var seed = 0x5F3759DF
        fun nextRand(): Float {
            seed = seed * 1664525 + 1013904223
            return ((seed ushr 8) and 0xFFFFFF) / 16777215f
        }
        for (i in 0 until 150) {
            val sx = (0.08f + nextRand() * 0.84f) * w
            val sy = (0.06f + nextRand() * 0.40f) * h
            val r = 1.4f + nextRand() * 1.5f
            val alpha = ((0.38f + nextRand() * 0.62f) * starVisibility * 255f).roundToInt().coerceIn(0, 255)
            starPaint.color = AndroidColor.argb(alpha, 238, 246, 255)
            canvas.drawCircle(sx, sy, r, starPaint)
        }
    }

    // Apply anisotropic alpha-to-passthrough Portal feather mask smoothly at 2K
    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawBitmap(portalSkyFeatherMaskBmp, null, RectF(0f, 0f, w.toFloat(), h.toFloat()), maskPaint)
    return bmp
}

/**
 * Generates a soft parallax sunrise/moonlight aura shell rendered via `BlendingMode.ADD`
 * (zero dark fringes possible!).
 */
internal fun renderAlpenglowHaloBitmap(
    peak: FamousMountainPeak,
    style: MountainRenderStyle,
    daylight: Float
): Bitmap {
    val size = 512
    val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val cx = size * 0.50f
    val cy = size * (peak.peakTopNormalized.toFloat() + 0.08f)
    val radius = size * 0.46f

    val isNight = daylight < 0.25f
    val colors = when {
        isNight -> intArrayOf(
            AndroidColor.argb(110, 128, 174, 245),
            AndroidColor.argb(42, 66, 108, 186),
            AndroidColor.argb(0, 66, 108, 186)
        )
        peak.isPinkAlpenglow -> intArrayOf(
            AndroidColor.argb(175, 255, 206, 198),
            AndroidColor.argb(88, 250, 134, 162),
            AndroidColor.argb(0, 250, 134, 162)
        )
        style == MountainRenderStyle.INK_WASH -> intArrayOf(
            AndroidColor.argb(112, 252, 240, 214),
            AndroidColor.argb(42, 236, 214, 174),
            AndroidColor.argb(0, 236, 214, 174)
        )
        else -> intArrayOf(
            AndroidColor.argb(185, 255, 224, 148),
            AndroidColor.argb(88, 255, 166, 76),
            AndroidColor.argb(0, 255, 166, 76)
        )
    }

    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = RadialGradient(cx, cy, radius, colors, floatArrayOf(0f, 0.48f, 1f), Shader.TileMode.CLAMP)
    }
    canvas.drawCircle(cx, cy, radius, paint)

    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawBitmap(heroMountainFeatherMaskBmp, null, RectF(0f, 0f, size.toFloat(), size.toFloat()), maskPaint)
    return bmp
}

private data class RgbF(val r: Float, val g: Float, val b: Float) {
    fun toArgb(alpha: Float): Int = AndroidColor.argb(
        (alpha.coerceIn(0f, 1f) * 255f).roundToInt(),
        (r.coerceIn(0f, 1f) * 255f).roundToInt(),
        (g.coerceIn(0f, 1f) * 255f).roundToInt(),
        (b.coerceIn(0f, 1f) * 255f).roundToInt()
    )
}

private fun lerpRgb(a: RgbF, b: RgbF, t: Float): RgbF {
    val k = t.coerceIn(0f, 1f)
    return RgbF(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k)
}

private fun daylight3Rgb(night: RgbF, dusk: RgbF, dawn: RgbF, level: Float): RgbF {
    val k = level.coerceIn(0f, 1f)
    return if (k < 0.5f) lerpRgb(night, dusk, k * 2f) else lerpRgb(dusk, dawn, (k - 0.5f) * 2f)
}

/**
 * Renders ultra-sharp **`2048×640`** macOS `LiquidGlassSplitHeroText` suspended above the summit.
 */
private fun renderHeroTypographyBitmap(
    window: PrimaryMetricWindow,
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float,
    quotaPct: Int
): Bitmap {
    val w = TYPO_RENDER_W
    val h = TYPO_RENDER_H
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val s = w.toFloat() / 1536f

    val (topColor, midColor, horizonColor) = macOsSkyStops(style, isPinkAlpenglow, daylight)
    val skyTop = RgbF(topColor.red, topColor.green, topColor.blue)
    val skyMid = RgbF(midColor.red, midColor.green, midColor.blue)
    val skyHorizon = RgbF(horizonColor.red, horizonColor.green, horizonColor.blue)

    val warmLight = if (isPinkAlpenglow) {
        daylight3Rgb(
            night = RgbF(0.84f, 0.89f, 1.00f),
            dusk = RgbF(1.00f, 0.80f, 0.85f),
            dawn = RgbF(1.00f, 0.90f, 0.78f),
            level = daylight
        )
    } else {
        daylight3Rgb(
            night = RgbF(0.80f, 0.90f, 1.00f),
            dusk = RgbF(1.00f, 0.86f, 0.52f),
            dawn = RgbF(1.00f, 0.94f, 0.68f),
            level = daylight
        )
    }

    val isPureLiquidGlass = style == MountainRenderStyle.LIQUID_GLASS
    val isInkWashDay = style == MountainRenderStyle.INK_WASH && daylight >= 0.30f
    val prefixTint = when {
        isInkWashDay -> RgbF(0.20f, 0.23f, 0.27f)
        isPureLiquidGlass -> {
            if (isPinkAlpenglow) {
                daylight3Rgb(
                    night = RgbF(0.90f, 0.93f, 1.00f),
                    dusk = RgbF(0.99f, 0.91f, 0.95f),
                    dawn = RgbF(1.00f, 0.96f, 0.97f),
                    level = daylight
                )
            } else {
                daylight3Rgb(
                    night = RgbF(0.88f, 0.94f, 1.00f),
                    dusk = RgbF(0.99f, 0.92f, 0.82f),
                    dawn = RgbF(1.00f, 0.97f, 0.90f),
                    level = daylight
                )
            }
        }
        else -> {
            val bg = lerpRgb(skyTop, skyMid, 0.38f)
            val bgL = 0.2126f * bg.r + 0.7152f * bg.g + 0.0722f * bg.b
            val targetL = (bgL + 0.42f).coerceIn(0.76f, 0.92f)
            val chromaGain = 1.55f
            val lifted = RgbF(
                r = (targetL + (bg.r - bgL) * chromaGain).coerceIn(0f, 1f),
                g = (targetL + (bg.g - bgL) * chromaGain).coerceIn(0f, 1f),
                b = (targetL + (bg.b - bgL) * chromaGain).coerceIn(0f, 1f)
            )
            val hiMix = 0.12f + 0.08f * daylight.coerceIn(0f, 1f)
            lerpRgb(lifted, warmLight, hiMix)
        }
    }

    val isDimmed = daylight < 0.05f
    val tagAlpha = if (isDimmed) 0.74f else 0.88f
    val dotAlpha = if (isDimmed) 0.56f else 0.72f
    val numAlpha = if (isDimmed) 0.82f else 0.96f
    val pctAlpha = if (isDimmed) 0.72f else 0.86f

    val lightFace = Typeface.create("sans-serif-light", Typeface.NORMAL)
    fun makePaint(size: Float, tracking: Float): Paint =
        Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            typeface = lightFace
            textSize = size * s
            letterSpacing = tracking
            textAlign = Paint.Align.LEFT
        }

    val tagPaintRef = makePaint(148f, 0.16f)
    val dotPaintRef = makePaint(128f, 0.10f)
    val numPaintRef = makePaint(228f, 0.09f)
    val pctPaintRef = makePaint(114f, 0.06f)

    val tagText = window.id
    val dotText = "  ·  "
    val numText = "$quotaPct"
    val pctText = "%"

    val wTag = tagPaintRef.measureText(tagText)
    val wDot = dotPaintRef.measureText(dotText)
    val wNum = numPaintRef.measureText(numText)
    val wPct = pctPaintRef.measureText(pctText)
    val totalW = wTag + wDot + wNum + wPct + 10f * s
    val startX = (w - totalW) * 0.5f

    val fm = numPaintRef.fontMetrics
    val numBaselineY = h * 0.55f - (fm.ascent + fm.descent) * 0.5f
    val topY = numBaselineY + fm.ascent
    val botY = numBaselineY + fm.descent
    val tagBaselineY = numBaselineY - 12f * s
    val dotBaselineY = numBaselineY - 16f * s
    val pctBaselineY = numBaselineY - 60f * s

    val tagX = startX
    val dotX = tagX + wTag
    val numX = dotX + wDot
    val pctX = numX + wNum + 10f * s

    val coreLight = if (isInkWashDay) RgbF(0.16f, 0.19f, 0.24f) else RgbF(1f, 1f, 1f)
    val midGlassColor = if (isInkWashDay) {
        RgbF(0.32f, 0.35f, 0.40f)
    } else {
        lerpRgb(RgbF(1f, 1f, 1f), skyHorizon, 0.36f)
    }
    val botGlassColor = if (isInkWashDay) {
        RgbF(0.22f, 0.25f, 0.30f)
    } else {
        lerpRgb(RgbF(1f, 1f, 1f), warmLight, 0.24f)
    }
    val haloLight = if (isInkWashDay) RgbF(0.96f, 0.94f, 0.88f) else warmLight
    val tagHaloColor = if (isInkWashDay) RgbF(0.96f, 0.94f, 0.88f) else prefixTint

    // 1. Prefix Tag ("5h" / "1w")
    canvas.drawText(
        tagText, tagX, tagBaselineY,
        Paint(tagPaintRef).apply {
            color = tagHaloColor.toArgb(if (isDimmed) 0.24f else 0.34f)
            maskFilter = BlurMaskFilter(26f * s, BlurMaskFilter.Blur.NORMAL)
        }
    )
    canvas.drawText(
        tagText, tagX, tagBaselineY,
        Paint(tagPaintRef).apply {
            shader = LinearGradient(
                0f, topY, 0f, botY,
                intArrayOf(
                    prefixTint.toArgb(tagAlpha),
                    prefixTint.toArgb(tagAlpha * 0.72f),
                    prefixTint.toArgb(tagAlpha * 0.86f)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    if (!isInkWashDay) {
        canvas.drawText(
            tagText, tagX, tagBaselineY,
            Paint(tagPaintRef).apply {
                shader = LinearGradient(
                    0f, topY, 0f, botY,
                    intArrayOf(prefixTint.toArgb(0.28f), prefixTint.toArgb(0.02f)),
                    floatArrayOf(0f, 0.58f),
                    Shader.TileMode.CLAMP
                )
                xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
            }
        )
    }

    // 2. Balanced middle jewel dot ("  ·  ")
    canvas.drawText(
        dotText, dotX, dotBaselineY,
        Paint(dotPaintRef).apply {
            color = tagHaloColor.toArgb(0.22f)
            maskFilter = BlurMaskFilter(18f * s, BlurMaskFilter.Blur.NORMAL)
        }
    )
    canvas.drawText(
        dotText, dotX, dotBaselineY,
        Paint(dotPaintRef).apply {
            color = prefixTint.toArgb(dotAlpha)
        }
    )

    // 3. Monumental Luminous Liquid Glass Numeral ("56") + Elevated "%"
    canvas.drawText(
        numText, numX, numBaselineY,
        Paint(numPaintRef).apply {
            color = haloLight.toArgb(if (isDimmed) 0.32f else 0.46f)
            maskFilter = BlurMaskFilter(34f * s, BlurMaskFilter.Blur.NORMAL)
        }
    )
    canvas.drawText(
        numText, numX, numBaselineY,
        Paint(numPaintRef).apply {
            shader = LinearGradient(
                0f, topY, 0f, botY,
                intArrayOf(
                    coreLight.toArgb(numAlpha),
                    midGlassColor.toArgb(numAlpha * 0.76f),
                    botGlassColor.toArgb(numAlpha * 0.90f)
                ),
                floatArrayOf(0f, 0.50f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    if (!isInkWashDay) {
        canvas.drawText(
            numText, numX, numBaselineY,
            Paint(numPaintRef).apply {
                shader = LinearGradient(
                    0f, topY, 0f, botY,
                    intArrayOf(
                        RgbF(1f, 1f, 1f).toArgb(if (isDimmed) 0.28f else 0.42f),
                        RgbF(1f, 1f, 1f).toArgb(0.04f),
                        warmLight.toArgb(if (isDimmed) 0.10f else 0.18f)
                    ),
                    floatArrayOf(0f, 0.52f, 1f),
                    Shader.TileMode.CLAMP
                )
                xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
            }
        )
    }

    canvas.drawText(
        pctText, pctX, pctBaselineY,
        Paint(pctPaintRef).apply {
            color = haloLight.toArgb(if (isDimmed) 0.24f else 0.34f)
            maskFilter = BlurMaskFilter(22f * s, BlurMaskFilter.Blur.NORMAL)
        }
    )
    canvas.drawText(
        pctText, pctX, pctBaselineY,
        Paint(pctPaintRef).apply {
            shader = LinearGradient(
                0f, topY, 0f, botY,
                intArrayOf(
                    coreLight.toArgb(pctAlpha),
                    midGlassColor.toArgb(pctAlpha * 0.74f),
                    botGlassColor.toArgb(pctAlpha * 0.86f)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    if (!isInkWashDay) {
        canvas.drawText(
            pctText, pctX, pctBaselineY,
            Paint(pctPaintRef).apply {
                shader = LinearGradient(
                    0f, topY, 0f, botY,
                    intArrayOf(RgbF(1f, 1f, 1f).toArgb(0.32f), RgbF(1f, 1f, 1f).toArgb(0.03f)),
                    floatArrayOf(0f, 0.58f),
                    Shader.TileMode.CLAMP
                )
                xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
            }
        )
    }

    return bmp
}

/**
 * Renders delicate translucent mid-altitude alpine valley cloud wisps with matching zero-alpha RGB
 * outer stops so bilinear sampling never produces dark fringes.
 */
internal fun renderMidgroundCloudsBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = 1024
    val h = 512
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val isNight = daylight < 0.25f
    val cloudRgb = when {
        isNight -> Triple(138, 170, 224)
        isPinkAlpenglow -> Triple(255, 212, 220)
        style == MountainRenderStyle.INK_WASH -> Triple(242, 236, 224)
        else -> Triple(255, 232, 198)
    }

    val wisps = listOf(
        floatArrayOf(0.24f, 0.48f, 0.22f, 0.14f, 125f),
        floatArrayOf(0.76f, 0.44f, 0.23f, 0.15f, 122f),
        floatArrayOf(0.36f, 0.62f, 0.20f, 0.11f, 88f),
        floatArrayOf(0.66f, 0.58f, 0.21f, 0.12f, 92f),
        floatArrayOf(0.50f, 0.66f, 0.26f, 0.10f, 64f)
    )
    for (wisp in wisps) {
        val cx = wisp[0] * w
        val cy = wisp[1] * h
        val rx = wisp[2] * w
        val ry = wisp[3] * h
        val peakA = wisp[4].roundToInt().coerceIn(0, 255)
        canvas.save()
        canvas.translate(cx, cy)
        canvas.scale(1f, ry / rx)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                0f, 0f, rx,
                intArrayOf(
                    AndroidColor.argb(peakA, cloudRgb.first, cloudRgb.second, cloudRgb.third),
                    AndroidColor.argb((peakA * 0.42f).roundToInt(), cloudRgb.first, cloudRgb.second, cloudRgb.third),
                    AndroidColor.argb(0, cloudRgb.first, cloudRgb.second, cloudRgb.third)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(0f, 0f, rx, p)
        canvas.restore()
    }

    val hMask = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, w.toFloat(), 0f,
            intArrayOf(AndroidColor.TRANSPARENT, AndroidColor.WHITE, AndroidColor.WHITE, AndroidColor.TRANSPARENT),
            floatArrayOf(0f, 0.22f, 0.78f, 1f),
            Shader.TileMode.CLAMP
        )
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), hMask)

    val vMask = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(AndroidColor.TRANSPARENT, AndroidColor.WHITE, AndroidColor.WHITE, AndroidColor.TRANSPARENT),
            floatArrayOf(0f, 0.26f, 0.76f, 1f),
            Shader.TileMode.CLAMP
        )
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), vMask)
    return bmp
}

/**
 * Renders soft luminous peripheral alpine snow/sunlight motes paired with `BlendingMode.ADD`
 * (mathematically unable to darken pixels or form black specks!) and keeps the central peak corridor clean.
 */
private fun renderNearMotesBitmap(isPinkAlpenglow: Boolean, daylight: Float): Bitmap {
    val w = 1024
    val h = 768
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val isNight = daylight < 0.28f
    val moteRgb = when {
        isNight -> Triple(216, 234, 255)
        isPinkAlpenglow -> Triple(255, 214, 224)
        else -> Triple(255, 234, 184)
    }

    var seed = 0x2F6E2B1
    fun nextRand(): Float {
        seed = seed * 1664525 + 1013904223
        return ((seed ushr 8) and 0xFFFFFF) / 16777215f
    }

    for (i in 0 until 64) {
        val u = 0.08f + nextRand() * 0.84f
        val v = 0.08f + nextRand() * 0.84f
        val dxCenter = (u - 0.5f) * 2f
        val dyCenter = (v - 0.48f) * 2f
        val centerClear = sqrt(dxCenter * dxCenter + dyCenter * dyCenter)
        if (centerClear < 0.42f) continue

        val densityGain = ((centerClear - 0.42f) / 0.45f).coerceIn(0.25f, 1f)
        val cx = u * w
        val cy = v * h
        val coreR = 2.0f + nextRand() * 2.4f
        val glowR = coreR * 3.8f
        val baseA = ((0.35f + nextRand() * 0.55f) * densityGain * 220f).roundToInt().coerceIn(0, 255)

        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx, cy, glowR,
                intArrayOf(
                    AndroidColor.argb(baseA, 255, 255, 255),
                    AndroidColor.argb((baseA * 0.48f).roundToInt(), moteRgb.first, moteRgb.second, moteRgb.third),
                    AndroidColor.argb(0, moteRgb.first, moteRgb.second, moteRgb.third)
                ),
                floatArrayOf(0f, 0.36f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, cy, glowR, p)
    }

    return bmp
}
