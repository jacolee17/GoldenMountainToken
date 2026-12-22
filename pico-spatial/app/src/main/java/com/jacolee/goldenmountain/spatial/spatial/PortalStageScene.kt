package com.jacolee.goldenmountain.spatial.spatial

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BlendMode as AndroidBlendMode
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PortalSceneState
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import com.jacolee.goldenmountain.spatial.ui.buildAlpenglowMaskStops
import com.jacolee.goldenmountain.spatial.ui.macOsSkyStops
import com.pico.spatial.core.ecs.BoundingBox
import com.pico.spatial.core.ecs.DrawOrderGroup
import com.pico.spatial.core.ecs.DrawOrderGroupComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.TransformComponent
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
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import kotlin.math.PI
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
private const val EYE_HEIGHT_METERS = 1.38f
private const val PORTAL_CENTER_Y_METERS = EYE_HEIGHT_METERS - 0.02f
private const val PORTAL_Z_METERS = -2.20f
private const val FLIP_MOUNTAIN_UV_V = false

private data class PreparedPortalTextures(
    val key: String,
    val portalSky: Bitmap,
    val mistRim: Bitmap,
    val alpenglowHalo: Bitmap,
    val heroMountain: Bitmap?,
    val midgroundClouds: Bitmap,
    val heroTypography: Bitmap,
    val nearMotes: Bitmap,
    val haloOpacity: Float,
    val heroOpacity: Float,
    val cloudsOpacity: Float,
    val motesOpacity: Float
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

private data class VistaMeshBundle(
    val sky: MeshData,
    val halo: MeshData?,
    val typography: MeshData,
    val hero: MeshData?,
    val clouds: MeshData,
    val motes: MeshData,
    val mistRim: MeshData,
    val mistPosition: Vector3,
    val isSharedVolume: Boolean
)

/**
 * Unified non-experimental 6-layer feathered 3D panorama holder powering BOTH:
 * 1. **Shared Space `Form.Volumetric` diorama** ([PortalVolumeScene]) — stays 100% in PICO OS 6
 *    Shared Space alongside other apps, bounded cleanly inside the Volumetric `WindowContainer`.
 * 2. **Full Space `Stage` (`StageStyle.Mixed`) panorama** ([PortalStageScene]) — placed safely at
 *    `5.5m..38m` (well inside physical PICO Space Pro `swan` camera `farClip`), using native GPU
 *    `sdRoundedBox` alpha-to-passthrough feathering with zero fragile experimental `PortalComponent`.
 */
private class VistaSceneHolder(private val sceneName: String) : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedTextureKey: String? = null
    private var isSharedVolume = false

    val sceneRoot = Entity().apply { setName("${sceneName}_root") }
    val vistaRoot = Entity().apply { setName("${sceneName}_vista_root") }
    val portalSkyEntity = Entity().apply { setName("${sceneName}_sky") }
    val alpenglowHaloEntity = Entity().apply { setName("${sceneName}_halo") }
    val heroTypographyEntity = Entity().apply { setName("${sceneName}_typography") }
    val heroMountainEntity = Entity().apply { setName("${sceneName}_hero") }
    val midgroundCloudEntity = Entity().apply { setName("${sceneName}_clouds") }
    val nearMotesEntity = Entity().apply { setName("${sceneName}_motes") }
    val mistRimEntity = Entity().apply { setName("${sceneName}_mist_rim") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()

    private var skyTexture: TextureResource? = null
    private var haloTexture: TextureResource? = null
    private var typographyTexture: TextureResource? = null
    private var heroTexture: TextureResource? = null
    private var cloudsTexture: TextureResource? = null
    private var motesTexture: TextureResource? = null
    private var mistRimTexture: TextureResource? = null

    private var skyMaterial: UnlitMaterial? = null
    private var haloMaterial: UnlitMaterial? = null
    private var typographyMaterial: UnlitMaterial? = null
    private var heroMaterial: UnlitMaterial? = null
    private var cloudsMaterial: UnlitMaterial? = null
    private var motesMaterial: UnlitMaterial? = null
    private var mistRimMaterial: UnlitMaterial? = null

    private var mistCurrentAlpha = 0.9f

    fun setup(meshes: VistaMeshBundle, initialPrepared: PreparedPortalTextures?) {
        if (initialized || closed) return
        initialized = true
        isSharedVolume = meshes.isSharedVolume

        runCatching {
            val drawGroup = DrawOrderGroup.create()
            sceneRoot.addChild(vistaRoot)

            val vistaSpecs = listOf(
                Triple(portalSkyEntity, meshes.sky, 1),
                Triple(alpenglowHaloEntity, meshes.halo, 2),
                Triple(heroTypographyEntity, meshes.typography, 3),
                Triple(heroMountainEntity, meshes.hero, 4),
                Triple(midgroundCloudEntity, meshes.clouds, 5),
                Triple(nearMotesEntity, meshes.motes, 6)
            )

            vistaSpecs.forEachIndexed { idx, (entity, meshData, drawOrder) ->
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
                    0 -> skyMaterial = mat
                    1 -> haloMaterial = mat
                    2 -> typographyMaterial = mat
                    3 -> heroMaterial = mat
                    4 -> cloudsMaterial = mat
                    5 -> motesMaterial = mat
                }
                entity.components.set(ModelComponent(mesh, mat))
                entity.components.set(DrawOrderGroupComponent(drawGroup, drawOrder))
                vistaRoot.addChild(entity)
            }

            // Luminous feathered cloud-mist ring framing the entrance bloom before dissolving cleanly
            val mistMesh = meshes.mistRim.toMeshResource(flipV = false).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val mMat = UnlitMaterial.create(BlendingMode.TRANSPARENT).apply {
                toGlobal()
                setCullingMode(MaterialCullingMode.NONE)
                setDepthTest(true)
                setDepthWrite(false)
                setApplyToneMapping(false)
                setOpacity(0.95f)
                setBaseColor(Color4(1f, 0.90f, 0.74f, 1f))
                ownedMaterials.add(this)
            }
            mistRimMaterial = mMat
            mistRimEntity.components.set(ModelComponent(mistMesh, mMat))
            mistRimEntity.components.set(DrawOrderGroupComponent(drawGroup, 7))
            mistRimEntity.components[TransformComponent::class.java]?.apply {
                setPosition(meshes.mistPosition)
            }
            sceneRoot.addChild(mistRimEntity)

            Log.i(
                TAG,
                "Initialized $sceneName (sharedVolume=$isSharedVolume, meshes=${ownedMeshes.size})"
            )
            if (initialPrepared != null) {
                applyTextures(initialPrepared)
            }
        }.onFailure { err ->
            Log.e(TAG, "Failed to initialize $sceneName scene", err)
        }
    }

    fun applyTextures(prepared: PreparedPortalTextures) {
        if (!initialized || closed || appliedTextureKey == prepared.key) return
        appliedTextureKey = prepared.key

        runCatching {
            skyTexture = replaceTexture(skyMaterial, skyTexture, prepared.portalSky, opacity = 1f)
            haloTexture = replaceTexture(haloMaterial, haloTexture, prepared.alpenglowHalo, opacity = prepared.haloOpacity)
            typographyTexture = replaceTexture(typographyMaterial, typographyTexture, prepared.heroTypography, opacity = 1f)
            heroTexture = replaceTexture(heroMaterial, heroTexture, prepared.heroMountain, opacity = prepared.heroOpacity)
            cloudsTexture = replaceTexture(cloudsMaterial, cloudsTexture, prepared.midgroundClouds, opacity = prepared.cloudsOpacity)
            motesTexture = replaceTexture(motesMaterial, motesTexture, prepared.nearMotes, opacity = prepared.motesOpacity)
            mistRimTexture = replaceTexture(mistRimMaterial, mistRimTexture, prepared.mistRim, opacity = mistCurrentAlpha)

            alpenglowHaloEntity.enabled = prepared.haloOpacity > 0.01f
            heroTypographyEntity.enabled = true
            heroMountainEntity.enabled = prepared.heroMountain != null && prepared.heroOpacity > 0.01f
            midgroundCloudEntity.enabled = prepared.cloudsOpacity > 0.01f
            nearMotesEntity.enabled = prepared.motesOpacity > 0.01f
            Log.i(
                TAG,
                "Applied $sceneName textures key=${prepared.key} hero=${prepared.heroMountain != null}"
            )
        }.onFailure { err ->
            Log.e(TAG, "Failed to upload $sceneName textures key=${prepared.key}", err)
        }
    }

    fun updateDynamicParams(expansionProgress: Float, mistRimAlpha: Float) {
        if (!initialized || closed) return
        val t = expansionProgress.coerceIn(0f, 1f)
        val smooth = t * t * (3f - 2f * t)

        if (isSharedVolume) {
            // Smoothly unfold the 6-layer curved mountain diorama from 0.56x -> 1.0x inside the Volume
            val vistaScale = 0.56f + 0.44f * smooth
            vistaRoot.components.get<TransformComponent>()?.scaleVector =
                Vector3(vistaScale, vistaScale, 0.72f + 0.28f * smooth)
            val mistScale = 0.72f + 0.85f * smooth
            mistRimEntity.components.get<TransformComponent>()?.scaleVector =
                Vector3(mistScale, mistScale, 1f)
        } else {
            // Stage stays stationary at 30m..38m (zero head-lock!) while the mist ring peels open 1x -> 11x
            val mistScale = 1.0f + 2.0f * smooth + 8.0f * smooth * smooth
            mistRimEntity.components.get<TransformComponent>()?.scaleVector =
                Vector3(mistScale, mistScale, 1f)
        }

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
            listOf(
                skyTexture,
                mistRimTexture,
                haloTexture,
                heroTexture,
                cloudsTexture,
                typographyTexture,
                motesTexture
            ).forEach { it?.close() }
            skyTexture = null
            mistRimTexture = null
            haloTexture = null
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
 * - Opens in **Shared Space** alongside all other PICO OS 6 apps (no Full Space isolation!).
 * - Automatically sizes its 6 curved layers to exact meters via [widthMeters], [heightMeters],
 *   and [depthMeters] while maintaining an exact 1:1 square aspect ratio for the hero mountain so
 *   Mt. Fuji and all 11 peaks never distort.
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
            mistRim = CurvedDomeGeometry.buildFeatheredMistAnnulus(
                innerWidthMeters = safeW * 0.56f,
                innerHeightMeters = safeH * 0.66f,
                outerScale = 1.44f
            ),
            mistPosition = Vector3(0f, 0f, safeD * 0.26f),
            isSharedVolume = true
        )
    }

    VistaSpatialCanvas(
        sceneName = "shared_volume_panorama",
        state = state,
        controller = controller,
        meshBundle = meshBundle,
        holdMsBeforeExpand = 450L,
        expandSteps = 45,
        modifier = modifier
    )
}

/**
 * Full Space `Stage` (`StageStyle.Mixed`) 6-layer feathered 3D alpine panorama positioned safely
 * at `5.5m..38m` (well inside physical PICO Space Pro `swan` camera `farClip`), keeping exact
 * `78°×78°` angular FOV and relaxed optical-infinity stereo vergence with zero experimental APIs.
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
            mistRim = controller.mistAnnulusMesh,
            mistPosition = Vector3(0f, PORTAL_CENTER_Y_METERS, PORTAL_Z_METERS),
            isSharedVolume = false
        )
    }

    VistaSpatialCanvas(
        sceneName = "full_stage_panorama",
        state = state,
        controller = controller,
        meshBundle = meshBundle,
        holdMsBeforeExpand = 700L,
        expandSteps = 55,
        modifier = modifier
    )
}

@Composable
private fun VistaSpatialCanvas(
    sceneName: String,
    state: PortalSceneState,
    controller: PortalSceneController,
    meshBundle: VistaMeshBundle,
    holdMsBeforeExpand: Long,
    expandSteps: Int,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val quotaPct = (state.quotaFraction.coerceIn(0f, 1f) * 100f).roundToInt()
    val quantizedQuota = quotaPct / 100f
    val textureKey = "${state.activePeak.assetKey}_${state.activeStyle.id}_${state.activeWindow.id}_$quotaPct"

    val sceneHolder = remember(sceneName) { VistaSceneHolder(sceneName) }
    var preparedTextures by remember { mutableStateOf<PreparedPortalTextures?>(null) }
    var texturesUploaded by remember { mutableStateOf(false) }

    // Cache decoded source PNGs per (peak, style) outside Compose snapshots (safe on Dispatchers.IO).
    val bitmapCache = remember { PeakBitmapCache() }

    LaunchedEffect(state.activePeak, state.activeStyle, state.activeWindow, quotaPct) {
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
                window = state.activeWindow,
                quotaFraction = quantizedQuota,
                quotaPct = quotaPct,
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

    // Play the feathered mist bloom animation once textures mount
    LaunchedEffect(texturesUploaded, state.portalPlayToken) {
        if (!texturesUploaded) return@LaunchedEffect
        if (!controller.state.value.autoExpandActive) return@LaunchedEffect

        controller.applyExpansionProgress(0.0f)
        delay(holdMsBeforeExpand)

        for (i in 1..expandSteps) {
            if (!controller.state.value.autoExpandActive) break
            controller.applyExpansionProgress(i.toFloat() / expandSteps)
            delay(33L)
        }
    }

    DisposableEffect(sceneName) {
        onDispose {
            sceneHolder.close()
        }
    }

    SpatialView(
        modifier = modifier.fillMaxSize(),
        initial = { content, _ ->
            content.addEntity(sceneHolder.sceneRoot)
            sceneHolder.setup(meshBundle, preparedTextures)
            if (sceneHolder.appliedTextureKey != null) {
                texturesUploaded = true
            }
            sceneHolder.updateDynamicParams(state.expansionProgress, state.mistRimAlpha)
        },
        update = { _, _ ->
            preparedTextures?.let {
                sceneHolder.applyTextures(it)
                if (sceneHolder.appliedTextureKey != null && !texturesUploaded) {
                    texturesUploaded = true
                }
            }
            sceneHolder.updateDynamicParams(state.expansionProgress, state.mistRimAlpha)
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
        style == MountainRenderStyle.LIQUID_GLASS -> 0.45f
        quotaFraction > 0.25f -> (0.35f + 0.55f * ((quotaFraction - 0.25f) / 0.75f)).coerceIn(0f, 0.90f)
        else -> 0.24f
    }
    val heroAlpha = when (style) {
        MountainRenderStyle.LIQUID_GLASS -> 0.90f
        MountainRenderStyle.MONET_PRISM -> 0.94f
        else -> 1.0f
    }
    val cloudsAlpha = if (quotaFraction < 0.25f) 0.14f else 0.22f
    val motesAlpha = if (style == MountainRenderStyle.INK_WASH) 0.30f else 0.48f

    return PreparedPortalTextures(
        key = key,
        portalSky = portalSky,
        mistRim = mistRim,
        alpenglowHalo = halo,
        heroMountain = hero,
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

    // 2. Optical 5-pass multi-BlendMode lighting inside the mountain silhouette (macOS parity!)
    val peakTopY = h * peak.peakTopNormalized.toFloat()
    val sunX = w * 0.46f
    val sunY = peakTopY + h * 0.05f
    val moonX = w * 0.74f
    val moonY = peakTopY + h * 0.04f
    val sunStrength = ((quotaFraction - 0.12f) / 0.88f).coerceIn(0f, 1f)
    val lunarStrength = ((0.55f - quotaFraction) / 0.55f).coerceIn(0f, 1f)

    // Pass 1 (Multiply): subtle deep-indigo rear trough anchoring lower valley contrast
    val troughAlpha = ((if (style.usesOpticalGlass) 0.28f else 0.18f) * 255f).roundToInt()
    val troughPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(
                AndroidColor.WHITE,
                AndroidColor.WHITE,
                AndroidColor.argb(troughAlpha, 16, 27, 54)
            ),
            floatArrayOf(0f, 0.58f, 1f),
            Shader.TileMode.CLAMP
        )
        xfermode = PorterDuffXfermode(PorterDuff.Mode.MULTIPLY)
    }
    canvas.drawRect(fullRect, troughPaint)

    // Pass 2 (Overlay): sculpted facet contrast relief for optical glass styles
    if (style.usesOpticalGlass) {
        val overlayPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, w.toFloat(), h.toFloat(),
                intArrayOf(
                    AndroidColor.argb(88, 221, 244, 255),
                    AndroidColor.argb(28, 255, 255, 255),
                    AndroidColor.argb(58, 12, 25, 48),
                    AndroidColor.argb(76, 255, 210, 136)
                ),
                floatArrayOf(0f, 0.35f, 0.68f, 1f),
                Shader.TileMode.CLAMP
            )
            xfermode = PorterDuffXfermode(PorterDuff.Mode.OVERLAY)
        }
        canvas.drawRect(fullRect, overlayPaint)
    }

    // Pass 3 (ColorDodge): backlit sunlit snow crest highlight across upper facets
    if (sunStrength > 0.05f && style != MountainRenderStyle.INK_WASH) {
        val crestGain = if (style.usesOpticalGlass) 0.28f else 0.20f
        val crestA = (crestGain * sunStrength * 255f).roundToInt().coerceIn(0, 255)
        val crestMidA = (crestGain * 0.36f * sunStrength * 255f).roundToInt().coerceIn(0, 255)
        val crestCore = if (peak.isPinkAlpenglow) AndroidColor.argb(crestA, 255, 192, 186) else AndroidColor.argb(crestA, 255, 224, 138)
        val crestMid = if (peak.isPinkAlpenglow) AndroidColor.argb(crestMidA, 255, 192, 186) else AndroidColor.argb(crestMidA, 255, 224, 138)
        val dodgePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                w * 0.48f, peakTopY + h * 0.04f, min(w, h) * 0.34f,
                intArrayOf(crestCore, crestMid, AndroidColor.TRANSPARENT),
                floatArrayOf(0f, 0.45f, 1f),
                Shader.TileMode.CLAMP
            )
            blendMode = AndroidBlendMode.COLOR_DODGE
        }
        canvas.drawRect(fullRect, dodgePaint)
    }

    // Pass 4 (Screen): directional warm alpenglow bloom + nocturnal moonlight glint
    if (sunStrength > 0.01f) {
        val gain = if (style == MountainRenderStyle.INK_WASH) 0.16f else 0.32f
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
        val coreA = (0.26f * lunarStrength * 255f).roundToInt().coerceIn(0, 255)
        val edgeA = (0.12f * lunarStrength * 255f).roundToInt().coerceIn(0, 255)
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

    // Pass 5 (Plus Lighter): sunrise terminator scatter ribbon along live quota edge
    if (quotaFraction in 0.03f..0.97f) {
        val baseNorm = (snowBaseNorm ?: 1.0).toFloat()
        val span = max(0.05f, baseNorm - peak.peakTopNormalized.toFloat())
        val lineY = baseNorm - quotaFraction * span
        val centerY = h * lineY
        val bandHalf = h * 0.055f
        val glowA = (0.26f * 255f).roundToInt()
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
                if (style == MountainRenderStyle.LIQUID_GLASS) {
                    xfermode = PorterDuffXfermode(PorterDuff.Mode.ADD)
                }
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

    // 5. Soft flank & short bottom-lip alpha-to-passthrough feathering so summit & 92% of meadow
    //    stay razor-sharp while outer edges melt seamlessly into the feathered sky & real room floor.
    val edgeFeatherPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawBitmap(heroMountainFeatherMaskBmp, null, fullRect, edgeFeatherPaint)

    return out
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
 * 108m `portal_feathered_sky_shell` (`96°` W × `-39°..+55°` H):
 * - All 4 corners follow a smooth `20°` circular corner radius (zero boxy corners).
 * - Sides, corners, and high upper sky use a wide `~28°` smootherstep feather into the real room.
 * - Bottom edge extends down to `-38.6°` with a gentler `~13°` rounded-bottom feather so the summit
 *   and grass stay clear while melting softly into the physical room floor.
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
 * Cached 768×768 big-rounded-corner (`r = 18°`) feather mask for the 100m `hero_mountain_shell` (`78°×78°`):
 * - Matches [portalSkyFeatherMaskBmp]'s generous rounded corners and wider side/bottom feathering
 *   so mountain flanks and meadow bottom dissolve organically into the sky and real room floor
 *   while keeping peak summits and central grass crystal-clear.
 */
private val heroMountainFeatherMaskBmp: Bitmap by lazy {
    val w = 768
    val h = 768
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val pixels = IntArray(w * h)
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
            pixels[y * w + x] = AndroidColor.argb((alpha * 255f).roundToInt().coerceIn(0, 255), 255, 255, 255)
        }
    }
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
 * Generates a 1024×1024 alpine sky texture matching macOS sky palettes + night-only pinpoint stars,
 * masked by [portalSkyFeatherMaskBmp] for true GPU alpha-to-passthrough feathering in `StageStyle.Mixed`.
 */
private fun renderFeatheredPortalSkyBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = 1024
    val h = 1024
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

    val skyPaint = Paint().apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(top, mid, horizon, nadir),
            floatArrayOf(0.0f, 0.34f, 0.62f, 1.0f),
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
        for (i in 0 until 180) {
            val sx = (0.06f + nextRand() * 0.88f) * w
            val sy = (0.05f + nextRand() * 0.44f) * h
            val r = 0.65f + nextRand() * 0.75f
            val alpha = ((0.38f + nextRand() * 0.62f) * starVisibility * 255f).roundToInt().coerceIn(0, 255)
            starPaint.color = AndroidColor.argb(alpha, 238, 244, 255)
            canvas.drawCircle(sx, sy, r, starPaint)
        }
    }

    // Apply anisotropic alpha-to-passthrough Portal feather mask
    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawBitmap(portalSkyFeatherMaskBmp, 0f, 0f, maskPaint)
    return bmp
}

/**
 * Generates a soft parallax sunrise/moonlight aura shell floating 6m behind the 100m hero mountain summit.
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
    val radius = size * 0.46f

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

    val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawBitmap(heroMountainFeatherMaskBmp, null, RectF(0f, 0f, size.toFloat(), size.toFloat()), maskPaint)
    return bmp
}

/**
 * Generates a 256×256 luminous cloud-mist rim framing the floating oval Portal doorway (`t = 0`),
 * with lush soft feathering around the entire oval (gently lighter on top/bottom) before dissolving
 * seamlessly into the permanent big-rounded-corner alpha-feathered vista at `t = 1`.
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
            val sinA = sin(angle)
            val vertWeight = sinA * sinA
            val bellPower = 1.40f + 0.65f * vertWeight
            val verticalAlpha = rawBell.pow(bellPower)
            val dirOpacity = 1.0f - 0.42f * vertWeight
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
 * Ports macOS `LiquidGlassSplitHeroText` (`Sources/MountainViews.swift`) + `deepPrefixTint` /
 * `brightHighlightRGB` (`Sources/MountainThemePalette.swift`) onto a crisp `1536×480` RGBA texture
 * suspended at mountain distance (`103m`, `62°×18°`) right behind the `100m` summit:
 * - Proven bright single-pass `BlendingMode.TRANSPARENT` (`opacity = 1.0f`) with zero muddy dark
 *   shadow so the typography stays bright, airy, and optically integrated into the alpine sky.
 * - 3-tier monumental `sans-serif-light` proportions (`148px` prefix · `128px` dot · `228px` numeral
 *   · `114px` elevated `%`) with generous warm/sky atmospheric halo + sky-horizon Liquid Glass
 *   refraction + Android Canvas `PorterDuff.Mode.ADD` upper-bevel specular catchlight.
 */
private fun renderHeroTypographyBitmap(
    window: PrimaryMetricWindow,
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float,
    quotaPct: Int
): Bitmap {
    val w = 1536
    val h = 480
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)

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
            // Sample upper sky behind hero typography (exact macOS Rec.709 luminance lift + chroma gain)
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
            textSize = size
            letterSpacing = tracking
            textAlign = Paint.Align.LEFT
        }

    // Monumental architectural proportions for 103m sky scale (always bright & crisp)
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
    val totalW = wTag + wDot + wNum + wPct + 10f
    val startX = (w - totalW) * 0.5f

    val fm = numPaintRef.fontMetrics
    val numBaselineY = h * 0.55f - (fm.ascent + fm.descent) * 0.5f
    val topY = numBaselineY + fm.ascent
    val botY = numBaselineY + fm.descent
    val tagBaselineY = numBaselineY - 12f
    val dotBaselineY = numBaselineY - 16f
    val pctBaselineY = numBaselineY - 60f

    val tagX = startX
    val dotX = tagX + wTag
    val numX = dotX + wDot
    val pctX = numX + wNum + 10f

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

    // 1. Adaptive / Crystal Window Tag ("5h" / "1w") — soft bloom + sky-harmonic body + additive gleam
    canvas.drawText(
        tagText, tagX, tagBaselineY,
        Paint(tagPaintRef).apply {
            color = tagHaloColor.toArgb(if (isDimmed) 0.24f else 0.34f)
            maskFilter = BlurMaskFilter(26f, BlurMaskFilter.Blur.NORMAL)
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
            maskFilter = BlurMaskFilter(18f, BlurMaskFilter.Blur.NORMAL)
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
            maskFilter = BlurMaskFilter(34f, BlurMaskFilter.Blur.NORMAL)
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
            maskFilter = BlurMaskFilter(22f, BlurMaskFilter.Blur.NORMAL)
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
 * Renders delicate translucent mid-altitude alpine valley cloud wisps floating at `54m`
 * (46 meters in front of the `100m` snow peak) for authentic stereo parallax without clouding
 * the mountain summit or bottom meadow.
 */
private fun renderMidgroundCloudsBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = 512
    val h = 256
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val isNight = daylight < 0.25f
    val cloudRgb = when {
        isNight -> Triple(138, 170, 224)
        isPinkAlpenglow -> Triple(255, 212, 220)
        style == MountainRenderStyle.INK_WASH -> Triple(242, 236, 224)
        else -> Triple(255, 232, 198)
    }

    // Layered horizontal drifting cloud ribbons positioned along mid-flanks
    val wisps = listOf(
        floatArrayOf(0.24f, 0.48f, 0.22f, 0.14f, 130f),
        floatArrayOf(0.76f, 0.44f, 0.23f, 0.15f, 128f),
        floatArrayOf(0.36f, 0.62f, 0.20f, 0.11f, 92f),
        floatArrayOf(0.66f, 0.58f, 0.21f, 0.12f, 96f),
        floatArrayOf(0.50f, 0.66f, 0.26f, 0.10f, 68f)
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
                    AndroidColor.TRANSPARENT
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(0f, 0f, rx, p)
        canvas.restore()
    }

    // Soft 4-edge vignette so cloud shell never shows a rectangular edge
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
 * Renders crisp floating alpine snow crystals / golden sunlight dust motes on the `8.5m` near-field
 * shell inside the Portal, delivering immediate foreground-to-background 3D depth perception when
 * leaning sideways or peeking through the `2.2m` Portal doorway.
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

    for (i in 0 until 92) {
        val u = 0.08f + nextRand() * 0.84f
        val v = 0.08f + nextRand() * 0.84f
        // Keep central summit & floating typography corridor cleaner so motes frame depth without clutter
        val dxCenter = (u - 0.5f) * 2f
        val dyCenter = (v - 0.42f) * 2f
        val centerClear = sqrt(dxCenter * dxCenter + dyCenter * dyCenter)
        val densityGain = (0.35f + 0.65f * ((centerClear - 0.18f) / 0.55f).coerceIn(0f, 1f))

        val cx = u * w
        val cy = v * h
        val coreR = 1.1f + nextRand() * 2.1f
        val glowR = coreR * 3.6f
        val baseA = ((0.35f + nextRand() * 0.65f) * densityGain * 235f).roundToInt().coerceIn(0, 255)

        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(
                cx, cy, glowR,
                intArrayOf(
                    AndroidColor.argb(baseA, 255, 255, 255),
                    AndroidColor.argb((baseA * 0.52f).roundToInt(), moteRgb.first, moteRgb.second, moteRgb.third),
                    AndroidColor.TRANSPARENT
                ),
                floatArrayOf(0f, 0.34f, 1f),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawCircle(cx, cy, glowR, p)
    }

    return bmp
}
