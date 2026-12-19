package com.jacolee.goldenmountain.spatial.spatial

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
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
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PortalSceneState
import com.jacolee.goldenmountain.spatial.ui.buildAlpenglowMaskStops
import com.jacolee.goldenmountain.spatial.ui.macOsSkyStops
import com.pico.spatial.core.ecs.BoundingBox
import com.pico.spatial.core.ecs.DrawOrderGroup
import com.pico.spatial.core.ecs.DrawOrderGroupComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.PortalComponent
import com.pico.spatial.core.ecs.PortalWorldComponent
import com.pico.spatial.core.ecs.TransformComponent
import com.pico.spatial.core.ecs.resource.BlendingMode
import com.pico.spatial.core.ecs.resource.MaterialCullingMode
import com.pico.spatial.core.ecs.resource.MeshModel
import com.pico.spatial.core.ecs.resource.MeshResource
import com.pico.spatial.core.ecs.resource.PortalMaterial
import com.pico.spatial.core.ecs.resource.TextureResource
import com.pico.spatial.core.ecs.resource.UnlitMaterial
import com.pico.spatial.core.math.Color4
import com.pico.spatial.core.math.Vector2
import com.pico.spatial.core.math.Vector3
import com.pico.spatial.ui.foundation.content.SpatialView
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin

private const val TAG = "PortalStage"
private const val EYE_HEIGHT_METERS = 1.55f
private const val PORTAL_CENTER_Y_METERS = EYE_HEIGHT_METERS - 0.06f
private const val PORTAL_Z_METERS = -2.20f
private const val MIST_RIM_Z_OFFSET = 0.025f
private const val SKY_DOME_RADIUS_METERS = 130.0f
private const val FLIP_MOUNTAIN_UV_V = false

private data class PreparedPortalTextures(
    val key: String,
    val sky: Bitmap,
    val mistRim: Bitmap,
    val alpenglowHalo: Bitmap,
    val heroMountain: Bitmap?,
    val valleyMist: Bitmap,
    val haloOpacity: Float,
    val heroOpacity: Float,
    val valleyMistOpacity: Float
)

private class PeakBitmapCache {
    var sourceKey: String? = null
    var voidBmp: Bitmap? = null
    var coldBmp: Bitmap? = null
    var goldenBmp: Bitmap? = null
    var artworkBmp: Bitmap? = null
    var ridgeBmp: Bitmap? = null
    var twilightBaseBmp: Bitmap? = null
    var frostBodyBmp: Bitmap? = null
}

/**
 * Owns all ECS entities, meshes, materials, and global GPU textures for the Full Space `Stage`.
 *
 * Layering design (empirically verified on PICO OS 6.3.1):
 * - `skyDomeEntity` (`OPAQUE`, radius 14.0m): renders in the opaque pass behind all transparent shells.
 * - Inside `portalWorldEntity`, 3 depth-staggered transparent shells share a `DrawOrderGroup` in
 *   back-to-front ascending order (`1 -> 2 -> 3`):
 *   1. `alpenglow_halo_shell` (order 1, radius 9.10m): soft sunrise/moonlight aura behind the summit.
 *   2. `hero_mountain_shell` (order 2, radius 8.35m): single macOS-parity multi-blend-mode composited
 *      mountain (base + smoothstep-masked vivid sunlit artwork + Screen/Add/Overlay lighting + ridge).
 *      Pre-compositing into one crisp RGBA bitmap guarantees sunlit layers can never be occluded by
 *      the unlit base and avoids stereo double-vision ghost silhouettes.
 *   3. `valley_mist_shell` (order 3, radius 8.00m): subtle translucent mist wisps along the lower 24%
 *      base for stereo parallax and soft transition into the room floor.
 */
private class PortalSceneHolder : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedTextureKey: String? = null

    val sceneRoot = Entity().apply { setName("golden_mountain_stage_root") }
    val portalWorldEntity = Entity().apply { setName("mountain_portal_world") }
    val portalApertureEntity = Entity().apply { setName("portal_aperture") }
    val mistRimEntity = Entity().apply { setName("feathered_mist_rim") }
    val skyDomeEntity = Entity().apply { setName("starlit_sky_dome") }
    val alpenglowHaloEntity = Entity().apply { setName("alpenglow_halo_shell") }
    val heroMountainEntity = Entity().apply { setName("hero_mountain_shell") }
    val valleyMistEntity = Entity().apply { setName("valley_mist_shell") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()
    private var portalMaterial: PortalMaterial? = null

    private var skyTexture: TextureResource? = null
    private var mistRimTexture: TextureResource? = null
    private var haloTexture: TextureResource? = null
    private var heroTexture: TextureResource? = null
    private var valleyMistTexture: TextureResource? = null

    private var skyMaterial: UnlitMaterial? = null
    private var mistRimMaterial: UnlitMaterial? = null
    private var haloMaterial: UnlitMaterial? = null
    private var heroMaterial: UnlitMaterial? = null
    private var valleyMistMaterial: UnlitMaterial? = null

    private var mistCurrentAlpha = 0.9f

    fun setup(controller: PortalSceneController, initialPrepared: PreparedPortalTextures?) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val portalDrawGroup = DrawOrderGroup.create()

            // 1. Portal World root holding the 360° sky dome + 3 parallax curved shells
            portalWorldEntity.components.set(PortalWorldComponent())
            sceneRoot.addChild(portalWorldEntity)

            // 2. 360° alpine sky dome (OPAQUE, inside-out sphere centered at eye height)
            val skyMesh = MeshResource.createSphere(SKY_DOME_RADIUS_METERS).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val sMat = UnlitMaterial.create(BlendingMode.OPAQUE).apply {
                toGlobal()
                setCullingMode(MaterialCullingMode.FRONT)
                setDepthTest(true)
                setDepthWrite(true)
                setApplyToneMapping(false)
                setBaseColor(Color4(0.02f, 0.04f, 0.10f, 1f))
                ownedMaterials.add(this)
            }
            skyMaterial = sMat
            skyDomeEntity.components.set(ModelComponent(skyMesh, sMat))
            skyDomeEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, EYE_HEIGHT_METERS, 0f))
            }
            portalWorldEntity.addChild(skyDomeEntity)

            // 3. Three parallax curved shells (back-to-front ascending order: 1 -> 2 -> 3)
            //    shells[3] = 9.10m (halo behind summit), shells[1] = 8.35m (hero mountain), shells[0] = 8.00m (valley mist)
            val shells = controller.domeLayerMeshes
            val parallaxSpecs = listOf(
                Triple(alpenglowHaloEntity, shells.getOrNull(3), 1),
                Triple(heroMountainEntity, shells.getOrNull(1), 2),
                Triple(valleyMistEntity, shells.getOrNull(0), 3)
            )

            parallaxSpecs.forEachIndexed { idx, (entity, meshData, drawOrder) ->
                if (meshData == null) return@forEachIndexed
                val mesh = meshData.toMeshResource(flipV = FLIP_MOUNTAIN_UV_V).also {
                    it.toGlobal()
                    ownedMeshes.add(it)
                }
                val mat = UnlitMaterial.create(BlendingMode.TRANSPARENT).apply {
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
                    0 -> haloMaterial = mat
                    1 -> heroMaterial = mat
                    2 -> valleyMistMaterial = mat
                }
                entity.components.set(ModelComponent(mesh, mat))
                entity.components.set(DrawOrderGroupComponent(portalDrawGroup, drawOrder))
                portalWorldEntity.addChild(entity)
            }

            // 4. Elliptical Portal aperture pointing at portalWorldEntity
            val apertureMesh = controller.portalApertureMesh.toMeshResource(flipV = false).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val pMat = PortalMaterial().apply {
                toGlobal()
                portalMaterial = this
            }
            portalApertureEntity.components.set(ModelComponent(apertureMesh, pMat))
            portalApertureEntity.components.set(
                PortalComponent(
                    portalWorldEntity,
                    true,
                    true,
                    true,
                    true
                )
            )
            portalApertureEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, PORTAL_CENTER_Y_METERS, PORTAL_Z_METERS))
            }
            sceneRoot.addChild(portalApertureEntity)

            // 5. Feathered mist annulus slightly in front of the portal aperture (outside PortalWorld)
            val mistMesh = controller.mistAnnulusMesh.toMeshResource(flipV = false).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val mMat = UnlitMaterial.create(BlendingMode.TRANSPARENT).apply {
                toGlobal()
                setCullingMode(MaterialCullingMode.NONE)
                setDepthTest(true)
                setDepthWrite(false)
                setApplyToneMapping(false)
                setOpacity(0.9f)
                setBaseColor(Color4(1f, 0.90f, 0.72f, 1f))
                ownedMaterials.add(this)
            }
            mistRimMaterial = mMat
            mistRimEntity.components.set(ModelComponent(mistMesh, mMat))
            mistRimEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, PORTAL_CENTER_Y_METERS, PORTAL_Z_METERS + MIST_RIM_Z_OFFSET))
            }
            sceneRoot.addChild(mistRimEntity)

            Log.i(
                TAG,
                "PortalStage initialized: meshes=${ownedMeshes.size}, apertureZ=$PORTAL_Z_METERS"
            )
            if (initialPrepared != null) {
                applyTextures(initialPrepared)
            }
        }.onFailure { err ->
            Log.e(TAG, "Failed to initialize PortalStage scene", err)
        }
    }

    fun applyTextures(prepared: PreparedPortalTextures) {
        if (!initialized || closed || appliedTextureKey == prepared.key) return
        appliedTextureKey = prepared.key

        runCatching {
            skyTexture = replaceTexture(skyMaterial, skyTexture, prepared.sky, opacity = 1f)
            mistRimTexture = replaceTexture(mistRimMaterial, mistRimTexture, prepared.mistRim, opacity = mistCurrentAlpha)
            haloTexture = replaceTexture(haloMaterial, haloTexture, prepared.alpenglowHalo, opacity = prepared.haloOpacity)
            heroTexture = replaceTexture(heroMaterial, heroTexture, prepared.heroMountain, opacity = prepared.heroOpacity)
            valleyMistTexture = replaceTexture(valleyMistMaterial, valleyMistTexture, prepared.valleyMist, opacity = prepared.valleyMistOpacity)
            alpenglowHaloEntity.enabled = prepared.haloOpacity > 0.01f
            heroMountainEntity.enabled = prepared.heroMountain != null && prepared.heroOpacity > 0.01f
            valleyMistEntity.enabled = prepared.valleyMistOpacity > 0.01f
            Log.i(
                TAG,
                "Applied portal textures key=${prepared.key} hero=${prepared.heroMountain != null} haloAlpha=${prepared.haloOpacity}"
            )
        }.onFailure { err ->
            Log.e(TAG, "Failed to upload portal textures for key=${prepared.key}", err)
        }
    }

    fun updateDynamicParams(portalScale: Float, mistRimAlpha: Float) {
        if (!initialized || closed) return
        val clampedScale = portalScale.coerceAtLeast(0.5f)
        val scaleVec = Vector3(clampedScale, clampedScale, 1f)
        portalApertureEntity.components.get<TransformComponent>()?.scaleVector = scaleVec
        mistRimEntity.components.get<TransformComponent>()?.scaleVector = scaleVec

        mistCurrentAlpha = mistRimAlpha.coerceIn(0f, 1f)
        mistRimMaterial?.setOpacity(mistCurrentAlpha)
        mistRimEntity.enabled = mistCurrentAlpha > 0.01f
    }

    private fun replaceTexture(
        material: UnlitMaterial?,
        previous: TextureResource?,
        bitmap: Bitmap?,
        opacity: Float
    ): TextureResource? {
        if (material == null) return previous
        if (bitmap == null || opacity <= 0.005f) {
            material.setOpacity(0f)
            previous?.close()
            return null
        }
        val next = TextureResource.create(bitmap).apply { toGlobal() }
        material.setBaseColorTexture(next)
        material.setBaseColor(Color4(1f, 1f, 1f, 1f))
        material.setOpacity(opacity.coerceIn(0f, 1f))
        previous?.close()
        return next
    }

    override fun close() {
        if (closed) return
        closed = true
        runCatching {
            sceneRoot.destroy(true)
            listOf(skyTexture, mistRimTexture, haloTexture, heroTexture, valleyMistTexture).forEach {
                it?.close()
            }
            skyTexture = null
            mistRimTexture = null
            haloTexture = null
            heroTexture = null
            valleyMistTexture = null
            ownedMeshes.forEach { it.close() }
            ownedMeshes.clear()
            ownedMaterials.forEach { it.close() }
            ownedMaterials.clear()
            portalMaterial?.close()
            portalMaterial = null
            Log.i(TAG, "PortalStage resources released")
        }.onFailure { err ->
            Log.w(TAG, "Error releasing PortalStage resources", err)
        }
    }
}

/**
 * Full Space `Stage` ECS scene hosting:
 * 1. `portal_aperture`: Elliptical `PortalMaterial` + `PortalComponent` targeting `mountain_portal_world`.
 * 2. `mountain_portal_world`: `PortalWorldComponent` root holding a crisp 2048×1024 360° sky dome +
 *    3 parallax curved shells (background alpenglow halo, macOS-parity composited hero mountain,
 *    and foreground alpine valley mist).
 * 3. `feathered_mist_rim`: Soft cloud-glow elliptical annulus floating 1.8cm in front of the aperture.
 */
@Composable
fun PortalStageScene(
    state: PortalSceneState,
    controller: PortalSceneController,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val portalScale = controller.currentPortalScale(state.expansionProgress)
    val quantizedQuotaBucket = (state.quotaFraction.coerceIn(0f, 1f) * 50f).roundToInt()
    val quantizedQuota = quantizedQuotaBucket / 50f
    val textureKey = "${state.activePeak.assetKey}_${state.activeStyle.id}_$quantizedQuotaBucket"

    val sceneHolder = remember { PortalSceneHolder() }
    var preparedTextures by remember { mutableStateOf<PreparedPortalTextures?>(null) }
    var texturesUploaded by remember { mutableStateOf(false) }

    // Cache decoded source PNGs per (peak, style) outside Compose snapshots (safe on Dispatchers.IO).
    val bitmapCache = remember { PeakBitmapCache() }

    LaunchedEffect(state.activePeak, state.activeStyle, quantizedQuotaBucket) {
        val next = withContext(Dispatchers.IO) {
            val sourceKey = "${state.activePeak.assetKey}_${state.activeStyle.id}"
            if (bitmapCache.sourceKey != sourceKey) {
                val voidBmp = loadAssetBitmap(context, state.activePeak.assetPath("void"))
                val coldBmp = loadAssetBitmap(context, state.activePeak.assetPath("cold"))
                val goldenBmp = loadAssetBitmap(context, state.activePeak.assetPath("golden"))
                val artworkBmp = loadAssetBitmap(context, state.activePeak.assetPath(state.activeStyle.assetSuffix))
                    ?: goldenBmp
                val ridgeBmp = loadAssetBitmap(context, state.activePeak.assetPath("ridge"))
                bitmapCache.voidBmp = voidBmp
                bitmapCache.coldBmp = coldBmp
                bitmapCache.goldenBmp = goldenBmp
                bitmapCache.artworkBmp = artworkBmp
                bitmapCache.ridgeBmp = ridgeBmp
                bitmapCache.twilightBaseBmp = artworkBmp?.let { buildTwilightBaseBitmap(it) }
                bitmapCache.frostBodyBmp = voidBmp?.let { buildFrostGlassBitmap(it) }
                bitmapCache.sourceKey = sourceKey
                Log.i(
                    TAG,
                    "Loaded source PNGs for $sourceKey (void=${voidBmp != null}, cold=${coldBmp != null}, golden=${goldenBmp != null}, art=${artworkBmp != null}, ridge=${ridgeBmp != null})"
                )
            }

            buildPortalTextures(
                key = textureKey,
                peak = state.activePeak,
                style = state.activeStyle,
                quotaFraction = quantizedQuota,
                voidBmp = bitmapCache.voidBmp,
                coldBmp = bitmapCache.coldBmp,
                goldenBmp = bitmapCache.goldenBmp,
                artworkBmp = bitmapCache.artworkBmp,
                twilightBaseBmp = bitmapCache.twilightBaseBmp,
                frostBodyBmp = bitmapCache.frostBodyBmp,
                ridgeBmp = bitmapCache.ridgeBmp
            )
        }
        preparedTextures = next
    }

    // Play the feathered Portal opening ONLY after the Stage has mounted and textures are uploaded,
    // holding the floating doorway visibly in the room before smoothly blooming to the 100m vista.
    LaunchedEffect(texturesUploaded, state.portalPlayToken) {
        if (!texturesUploaded) return@LaunchedEffect
        if (!controller.state.value.autoExpandActive) return@LaunchedEffect

        controller.applyExpansionProgress(0.0f)
        delay(1_400L)

        val steps = 70
        for (i in 1..steps) {
            if (!controller.state.value.autoExpandActive) break
            controller.applyExpansionProgress(i.toFloat() / steps)
            delay(40L)
        }
    }

    DisposableEffect(Unit) {
        onDispose {
            sceneHolder.close()
        }
    }

    SpatialView(
        modifier = modifier.fillMaxSize(),
        initial = { content, _ ->
            content.addEntity(sceneHolder.sceneRoot)
            sceneHolder.setup(controller, preparedTextures)
            if (sceneHolder.appliedTextureKey != null) {
                texturesUploaded = true
            }
            sceneHolder.updateDynamicParams(portalScale, state.mistRimAlpha)
        },
        update = { _, _ ->
            preparedTextures?.let {
                sceneHolder.applyTextures(it)
                if (sceneHolder.appliedTextureKey != null && !texturesUploaded) {
                    texturesUploaded = true
                }
            }
            sceneHolder.updateDynamicParams(portalScale, state.mistRimAlpha)
        }
    )
}

private fun MeshData.toMeshResource(flipV: Boolean): MeshResource {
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

private fun loadAssetBitmap(context: Context, path: String): Bitmap? = runCatching {
    context.assets.open(path).use { BitmapFactory.decodeStream(it) }
}.onFailure {
    Log.w(TAG, "Missing asset bitmap: $path (${it.message})")
}.getOrNull()

private fun buildPortalTextures(
    key: String,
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
): PreparedPortalTextures {
    val sky = renderSkyDomeBitmap(style, peak.isPinkAlpenglow, quotaFraction)
    val mistRim = renderMistRimBitmap(peak.isPinkAlpenglow, quotaFraction)
    val halo = renderAlpenglowHaloBitmap(peak, style, quotaFraction)
    val hero = composeHeroMountainBitmap(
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
    val valleyMist = renderValleyMistBitmap(style, peak.isPinkAlpenglow, quotaFraction)

    val haloAlpha = when {
        style == MountainRenderStyle.LIQUID_GLASS -> 0.45f
        quotaFraction > 0.25f -> (0.35f + 0.55f * ((quotaFraction - 0.25f) / 0.75f)).coerceIn(0f, 0.90f)
        else -> 0.24f
    }
    val heroAlpha = when (style) {
        MountainRenderStyle.LIQUID_GLASS -> 0.90f
        MountainRenderStyle.MONET_PRISM -> 0.94f
        else -> 1.0f
    }
    // Keep foreground meadow, grass, wildflowers, and mirror lakes 100% razor-sharp without extra white haze.
    val valleyMistAlpha = 0.0f

    return PreparedPortalTextures(
        key = key,
        sky = sky,
        mistRim = mistRim,
        alpenglowHalo = halo,
        heroMountain = hero,
        valleyMist = valleyMist,
        haloOpacity = haloAlpha,
        heroOpacity = heroAlpha,
        valleyMistOpacity = valleyMistAlpha
    )
}

/**
 * Composites the complete macOS-parity mountain (unlit twilight/cold base + cubic smoothstep-masked
 * vivid sunlit golden/artwork + Screen/Add/Overlay optical lighting + ridge outline) into a single
 * crisp RGBA bitmap so 3D VR rendering matches the 2D card 100% and can never suffer draw-order inversion.
 */
private fun composeHeroMountainBitmap(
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
): Bitmap? {
    val reference = when (style) {
        MountainRenderStyle.CINEMATIC_PHOTO -> goldenBmp ?: coldBmp ?: voidBmp
        MountainRenderStyle.LIQUID_GLASS -> voidBmp ?: goldenBmp
        else -> artworkBmp ?: goldenBmp
    } ?: return null

    val w = reference.width
    val h = reference.height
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

    fun drawScaled(bmp: Bitmap, paint: Paint? = null) {
        if (bmp.width == w && bmp.height == h) {
            canvas.drawBitmap(bmp, 0f, 0f, paint)
        } else {
            canvas.drawBitmap(bmp, null, fullRect, paint)
        }
    }

    // 1. Base & sunlit layers by render style
    when (style) {
        MountainRenderStyle.CINEMATIC_PHOTO -> {
            val coldVis = (quotaFraction / 0.14f).coerceIn(0f, 1f)
            voidBmp?.let { drawScaled(it) }
            if (coldVis > 0.01f) {
                coldBmp?.let { bmp ->
                    val coldPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                        alpha = (coldVis * 255f).roundToInt().coerceIn(0, 255)
                    }
                    drawScaled(bmp, coldPaint)
                }
            }
            if (quotaFraction > 0.005f) {
                goldenBmp?.let { bmp ->
                    val litMasked = applyVerticalAlphaMask(bmp, warmStops, applyVivid = true)
                    drawScaled(litMasked)
                    litMasked.recycle()
                }
            }
        }

        MountainRenderStyle.LIQUID_GLASS -> {
            (frostBodyBmp ?: voidBmp)?.let { bmp ->
                val bodyPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                    alpha = (0.56f * 255f).roundToInt()
                }
                drawScaled(bmp, bodyPaint)
            }
            if (quotaFraction > 0.005f) {
                goldenBmp?.let { bmp ->
                    val litMasked = applyVerticalAlphaMask(bmp, warmStops, applyVivid = true)
                    val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                        alpha = (0.74f * 255f).roundToInt()
                    }
                    drawScaled(litMasked, glowPaint)
                    litMasked.recycle()
                }
            }
        }

        else -> {
            val litAlpha = when (style) {
                MountainRenderStyle.MONET_PRISM -> 0.92f
                MountainRenderStyle.EASTERN_SHANSHUI -> 0.96f
                else -> 1.0f
            }
            (twilightBaseBmp ?: artworkBmp)?.let { bmp ->
                val basePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                    alpha = (0.96f * litAlpha * 255f).roundToInt().coerceIn(0, 255)
                }
                drawScaled(bmp, basePaint)
            }
            if (quotaFraction > 0.005f) {
                artworkBmp?.let { bmp ->
                    val litMasked = applyVerticalAlphaMask(bmp, warmStops, applyVivid = true)
                    val litPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                        alpha = (litAlpha * 255f).roundToInt().coerceIn(0, 255)
                    }
                    drawScaled(litMasked, litPaint)
                    litMasked.recycle()
                }
            }
        }
    }

    // 2. Optical Screen / Add / Overlay lighting inside the mountain silhouette
    val peakTopY = h * peak.peakTopNormalized.toFloat()
    val sunX = w * 0.46f
    val sunY = peakTopY + h * 0.05f
    val moonX = w * 0.74f
    val moonY = peakTopY + h * 0.04f
    val sunStrength = ((quotaFraction - 0.12f) / 0.88f).coerceIn(0f, 1f)
    val lunarStrength = ((0.55f - quotaFraction) / 0.55f).coerceIn(0f, 1f)

    if (style.usesOpticalGlass) {
        val overlayPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, w.toFloat(), h.toFloat(),
                intArrayOf(
                    AndroidColor.argb(82, 221, 244, 255),
                    AndroidColor.argb(24, 255, 255, 255),
                    AndroidColor.argb(54, 12, 25, 48),
                    AndroidColor.argb(72, 255, 210, 136)
                ),
                floatArrayOf(0f, 0.35f, 0.68f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.OVERLAY)
        }
        canvas.drawRect(fullRect, overlayPaint)
    }

    if (sunStrength > 0.01f) {
        val gain = if (style == MountainRenderStyle.INK_WASH) 0.16f else 0.30f
        val coreA = (gain * sunStrength * 255f).roundToInt().coerceIn(0, 255)
        val edgeA = (gain * 0.52f * sunStrength * 255f).roundToInt().coerceIn(0, 255)
        val coreColor = if (peak.isPinkAlpenglow) AndroidColor.argb(coreA, 255, 180, 176) else AndroidColor.argb(coreA, 255, 216, 120)
        val edgeColor = if (peak.isPinkAlpenglow) AndroidColor.argb(edgeA, 240, 108, 132) else AndroidColor.argb(edgeA, 255, 150, 60)
        val sunPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                sunX, sunY, min(w, h) * 0.58f,
                intArrayOf(coreColor, edgeColor, AndroidColor.TRANSPARENT),
                floatArrayOf(0f, 0.48f, 1f),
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
                moonX, moonY, min(w, h) * 0.55f,
                intArrayOf(
                    AndroidColor.argb(coreA, 199, 228, 255),
                    AndroidColor.argb(edgeA, 93, 146, 207),
                    AndroidColor.TRANSPARENT
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.SCREEN)
        }
        canvas.drawRect(fullRect, moonPaint)
    }

    if (quotaFraction in 0.03f..0.97f) {
        val baseNorm = (snowBaseNorm ?: 1.0).toFloat()
        val span = max(0.05f, baseNorm - peak.peakTopNormalized.toFloat())
        val lineY = baseNorm - quotaFraction * span
        val centerY = h * lineY
        val bandHalf = h * 0.055f
        val glowA = (0.24f * 255f).roundToInt()
        val glowColor = if (peak.isPinkAlpenglow) AndroidColor.argb(glowA, 255, 154, 178) else AndroidColor.argb(glowA, 255, 201, 102)
        val termPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, centerY - bandHalf, 0f, centerY + bandHalf,
                intArrayOf(AndroidColor.TRANSPARENT, glowColor, AndroidColor.TRANSPARENT),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
        }
        canvas.drawRect(0f, centerY - bandHalf, w.toFloat(), centerY + bandHalf, termPaint)
    }

    // 3. Re-clip strictly to the mountain silhouette alpha so Screen/Add/Overlay never bleed into the sky
    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    drawScaled(reference, maskPaint)

    // 4. Crisp moonlight / etched-crystal ridge rim on top
    ridgeBmp?.let { bmp ->
        val rimAlpha = when {
            style == MountainRenderStyle.LIQUID_GLASS -> 0.90f
            style == MountainRenderStyle.CINEMATIC_PHOTO ->
                if (quotaFraction < 0.85f) ((0.85f - quotaFraction) / 0.85f) * 0.78f else 0f
            style.usesOpticalGlass -> 0.34f
            else -> 0f
        }
        if (rimAlpha > 0.01f) {
            val ridgePaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                alpha = (rimAlpha * 255f).roundToInt().coerceIn(0, 255)
            }
            if (style == MountainRenderStyle.LIQUID_GLASS) {
                drawScaled(bmp, ridgePaint)
            } else {
                val ridgeMasked = applyVerticalAlphaMask(bmp, unlitStops, applyVivid = false)
                drawScaled(ridgeMasked, ridgePaint)
                ridgeMasked.recycle()
            }
        }
    }

    return out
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

private fun buildTwilightBaseBitmap(source: Bitmap): Bitmap {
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

private fun buildFrostGlassBitmap(source: Bitmap): Bitmap {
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
 * Generates a crisp 2048×1024 360° equirectangular alpine sky dome matching macOS sky palettes,
 * with latitude-compensated pinpoint stars that only appear during twilight/night (`daylight < 0.45`).
 */
private fun renderSkyDomeBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = 2048
    val h = 1024
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val (topColor, midColor, horizonColor) = macOsSkyStops(style, isPinkAlpenglow, daylight)

    val top = topColor.copy(alpha = 1f).toArgb()
    val mid = midColor.copy(alpha = 1f).toArgb()
    val horizon = horizonColor.copy(alpha = 1f).toArgb()
    val nadir = AndroidColor.rgb(
        (AndroidColor.red(top) * 0.42f).toInt(),
        (AndroidColor.green(top) * 0.42f).toInt(),
        (AndroidColor.blue(top) * 0.50f).toInt()
    )

    val skyPaint = Paint().apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(top, mid, horizon, nadir),
            floatArrayOf(0.0f, 0.34f, 0.54f, 1.0f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), skyPaint)

    // Crisp pinpoint alpine starfield ONLY during twilight/night (macOS `starOpacity` parity)
    val starVisibility = if (daylight >= 0.45f) 0f else ((0.45f - daylight) / 0.45f).pow(1.3f)
    if (starVisibility > 0.02f) {
        val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        var seed = 0x5F3759DF
        fun nextRand(): Float {
            seed = seed * 1664525 + 1013904223
            return ((seed ushr 8) and 0xFFFFFF) / 16777215f
        }
        for (i in 0 until 320) {
            val sx = nextRand() * w
            val sy = (0.04f + nextRand() * 0.40f) * h
            val r = 0.55f + nextRand() * 0.65f
            val alpha = ((0.35f + nextRand() * 0.65f) * starVisibility * 255f).roundToInt().coerceIn(0, 255)
            starPaint.color = AndroidColor.argb(alpha, 238, 244, 255)
            canvas.drawCircle(sx, sy, r, starPaint)
        }
    }
    return bmp
}

/**
 * Generates a soft parallax sunrise/moonlight aura shell floating 0.75m behind the hero mountain summit.
 */
private fun renderAlpenglowHaloBitmap(
    peak: FamousMountainPeak,
    style: MountainRenderStyle,
    daylight: Float
): Bitmap {
    val size = 512
    val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val cx = size * 0.50f
    val cy = size * (peak.peakTopNormalized.toFloat() + 0.08f)
    val radius = size * 0.48f

    val isNight = daylight < 0.25f
    val colors = when {
        isNight -> intArrayOf(
            AndroidColor.argb(110, 128, 174, 245),
            AndroidColor.argb(42, 66, 108, 186),
            AndroidColor.TRANSPARENT
        )
        peak.isPinkAlpenglow -> intArrayOf(
            AndroidColor.argb(185, 255, 206, 198),
            AndroidColor.argb(95, 250, 134, 162),
            AndroidColor.TRANSPARENT
        )
        style == MountainRenderStyle.INK_WASH -> intArrayOf(
            AndroidColor.argb(120, 252, 240, 214),
            AndroidColor.argb(46, 236, 214, 174),
            AndroidColor.TRANSPARENT
        )
        else -> intArrayOf(
            AndroidColor.argb(195, 255, 224, 148),
            AndroidColor.argb(96, 255, 166, 76),
            AndroidColor.TRANSPARENT
        )
    }

    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = RadialGradient(cx, cy, radius, colors, floatArrayOf(0f, 0.48f, 1f), Shader.TileMode.CLAMP)
    }
    canvas.drawCircle(cx, cy, radius, paint)
    return bmp
}

/**
 * Generates translucent alpine valley mist wisps along the lower 24% of the foreground shell
 * for stereo depth and a soft feathered melt into the physical room floor.
 */
private fun renderValleyMistBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = 512
    val h = 512
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val isNight = daylight < 0.25f
    val mistRgb = when {
        isNight -> Triple(92, 126, 188)
        isPinkAlpenglow -> Triple(246, 196, 210)
        style == MountainRenderStyle.UKIYO_E -> Triple(238, 222, 194)
        else -> Triple(234, 214, 184)
    }

    val baseBand = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(
            0f, h * 0.88f, 0f, h.toFloat(),
            intArrayOf(
                AndroidColor.TRANSPARENT,
                AndroidColor.argb(105, mistRgb.first, mistRgb.second, mistRgb.third),
                AndroidColor.argb(38, mistRgb.first, mistRgb.second, mistRgb.third),
                AndroidColor.TRANSPARENT
            ),
            floatArrayOf(0f, 0.55f, 0.88f, 1f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRect(0f, h * 0.88f, w.toFloat(), h.toFloat(), baseBand)

    // Soft side-edge horizontal vignette so mist wisps taper gently before the shell border
    val edgeMask = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, w.toFloat(), 0f,
            intArrayOf(
                AndroidColor.TRANSPARENT,
                AndroidColor.WHITE,
                AndroidColor.WHITE,
                AndroidColor.TRANSPARENT
            ),
            floatArrayOf(0f, 0.16f, 0.84f, 1f),
            Shader.TileMode.CLAMP
        )
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), edgeMask)
    return bmp
}

/**
 * Generates a 256×256 cloud-feathered annulus strip with lush side feathering and
 * ultra-light top/bottom feathering (`|sin(angle)|^1.12` matching the `n = 3.6` superellipse flat
 * top/bottom edges down to 12% whisper opacity) so summits and meadows stay completely unobstructed.
 */
private fun renderMistRimBitmap(isPinkAlpenglow: Boolean, daylight: Float): Bitmap {
    val w = 256
    val h = 256
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val pixels = IntArray(w * h)
    val isNight = daylight < 0.25f
    val rCol = when {
        isNight -> 178
        else -> 255
    }
    val gCol = when {
        isNight -> 206
        isPinkAlpenglow -> 206
        else -> 228
    }
    val bCol = when {
        isNight -> 250
        isPinkAlpenglow -> 222
        else -> 192
    }

    val peakV = 0.46f
    for (y in 0 until h) {
        // Align with OpenGL/PICO bottom-up UV so v=0 maps to inner ring and v=1 to outer ring.
        val v = 1f - y.toFloat() / (h - 1)
        val rawBell = when {
            v < peakV -> sin((v / peakV) * (PI * 0.5)).toFloat()
            else -> sin(((1f - v) / (1f - peakV)) * (PI * 0.5)).toFloat()
        }
        for (x in 0 until w) {
            val u = x.toFloat() / w
            val angle = (u * 2.0 * PI).toFloat()
            // vertWeight = 0 on left/right doorway sides, ~0.85..1.0 across the flat top & bottom edges
            val vertWeight = abs(sin(angle)).toDouble().pow(1.12).toFloat()
            val bellPower = 1.45f + 1.35f * vertWeight
            val verticalAlpha = rawBell.pow(bellPower)
            val dirOpacity = 1.0f - 0.88f * vertWeight
            val wave1 = sin(u * 2.0 * PI * 5.0 + v * 1.4).toFloat()
            val wave2 = cos(u * 2.0 * PI * 9.0 - v * 2.6).toFloat()
            val cloudMix = (0.86f + 0.10f * wave1 + 0.06f * wave2).coerceIn(0.68f, 1.0f)
            val a = (verticalAlpha * dirOpacity * cloudMix * 242f).roundToInt().coerceIn(0, 255)
            pixels[y * w + x] = AndroidColor.argb(a, rCol, gCol, bCol)
        }
    }
    bmp.setPixels(pixels, 0, w, 0, 0, w, h)
    return bmp
}
