package com.jacolee.goldenmountain.spatial.spatial

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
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
import com.pico.spatial.core.annotation.ExperimentalSpatialApi
import com.pico.spatial.core.ecs.BoundingBox
import com.pico.spatial.core.ecs.DrawOrderGroup
import com.pico.spatial.core.ecs.DrawOrderGroupComponent
import com.pico.spatial.core.ecs.Entity
import com.pico.spatial.core.ecs.ModelComponent
import com.pico.spatial.core.ecs.PortalComponent
import com.pico.spatial.core.ecs.PortalWorldComponent
import com.pico.spatial.core.ecs.TransformComponent
import com.pico.spatial.core.ecs.portal.PortalBackgroundMode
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
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

private const val TAG = "PortalStage"
private const val EYE_HEIGHT_METERS = 1.55f
private const val PORTAL_CENTER_Y_METERS = EYE_HEIGHT_METERS - 0.03f
private const val PORTAL_Z_METERS = -2.20f
private const val MIST_RIM_Z_OFFSET = 0.025f
private const val FLIP_MOUNTAIN_UV_V = false

private data class PreparedPortalTextures(
    val key: String,
    val peakKey: String,
    val heroReliefMesh: MeshData?,
    val portalSky: Bitmap,
    val mistRim: Bitmap,
    val alpenglowHalo: Bitmap,
    val heroMountain: Bitmap?,
    val midgroundClouds: Bitmap,
    val heroTypographyBase: Bitmap,
    val heroTypographyGlow: Bitmap,
    val nearMotes: Bitmap,
    val haloOpacity: Float,
    val heroOpacity: Float,
    val cloudsOpacity: Float,
    val typographyBaseOpacity: Float,
    val typographyGlowOpacity: Float,
    val motesOpacity: Float
)

private class PeakBitmapCache {
    var sourceKey: String? = null
    var reliefPeakKey: String? = null
    var reliefMeshData: MeshData? = null
    var voidBmp: Bitmap? = null
    var coldBmp: Bitmap? = null
    var goldenBmp: Bitmap? = null
    var artworkBmp: Bitmap? = null
    var ridgeBmp: Bitmap? = null
    var twilightBaseBmp: Bitmap? = null
    var frostBodyBmp: Bitmap? = null
}

private data class VistaSpec(
    val entity: Entity,
    val meshData: MeshData?,
    val drawOrder: Int,
    val blendMode: BlendingMode = BlendingMode.TRANSPARENT
)

/**
 * Owns all ECS entities, meshes, materials, and global GPU textures for the `StageStyle.Mixed`
 * feathered Portal vista.
 *
 * 7-plane stereo depth stack inside `portalWorldEntity` (ascending `DrawOrderGroup` `1 -> 7`):
 * 1. `128m` (`order 1`): big-rounded-corner (`sdRoundedBox`) deep-feathered alpine sky + stars.
 * 2. `116m` (`order 2`): GPU `BlendingMode.ADD` sunrise / moonlight summit corona behind the peak.
 * 3. `104.4m` (`order 3`): monumental sky-scale (`66°×20°`) hollow-core frosted Liquid Glass typography base.
 * 4. `104.0m` (`order 4`): GPU `BlendingMode.ADD` luminous light-fusion bloom & specular catchlight over the sky.
 * 5. `26m–112m` (`order 5`): `88×88` sculpted 3D rock-relief hero mountain (`78°×78°` invariant FOV)
 *    with protruding sunlit ridges, carved gullies, directional Sobel rock relief shading, foreground meadow slope, and mirror-lake plane.
 * 6. `42m` (`order 6`): translucent mid-altitude drifting valley cloud veil separating peak & foreground.
 * 7. `14m` (`order 7`): GPU `BlendingMode.ADD` near-field shimmering snow / golden sun-dust motes.
 */
private class PortalSceneHolder : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedTextureKey: String? = null
    var appliedReliefPeakKey: String? = null

    val sceneRoot = Entity().apply { setName("golden_mountain_stage_root") }
    val portalWorldEntity = Entity().apply { setName("mountain_portal_world") }
    val portalApertureEntity = Entity().apply { setName("portal_aperture") }
    val mistRimEntity = Entity().apply { setName("feathered_mist_rim") }
    val portalSkyEntity = Entity().apply { setName("portal_feathered_sky_shell") }
    val alpenglowHaloEntity = Entity().apply { setName("alpenglow_halo_shell") }
    val heroTypographyBaseEntity = Entity().apply { setName("hero_quota_typography_base_shell") }
    val heroTypographyGlowEntity = Entity().apply { setName("hero_quota_typography_glow_shell") }
    val heroMountainEntity = Entity().apply { setName("hero_mountain_shell") }
    val midgroundCloudEntity = Entity().apply { setName("midground_cloud_sea_shell") }
    val nearMotesEntity = Entity().apply { setName("near_atmosphere_motes_shell") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()
    private var portalMaterial: PortalMaterial? = null
    private var heroModelComponent: ModelComponent? = null
    private var activeHeroReliefMesh: MeshResource? = null

    private var skyTexture: TextureResource? = null
    private var haloTexture: TextureResource? = null
    private var typographyBaseTexture: TextureResource? = null
    private var typographyGlowTexture: TextureResource? = null
    private var heroTexture: TextureResource? = null
    private var cloudsTexture: TextureResource? = null
    private var motesTexture: TextureResource? = null
    private var mistRimTexture: TextureResource? = null

    private var skyMaterial: UnlitMaterial? = null
    private var haloMaterial: UnlitMaterial? = null
    private var typographyBaseMaterial: UnlitMaterial? = null
    private var typographyGlowMaterial: UnlitMaterial? = null
    private var heroMaterial: UnlitMaterial? = null
    private var cloudsMaterial: UnlitMaterial? = null
    private var motesMaterial: UnlitMaterial? = null
    private var mistRimMaterial: UnlitMaterial? = null

    private var mistCurrentAlpha = 1.0f

    fun setup(controller: PortalSceneController, initialPrepared: PreparedPortalTextures?) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val portalDrawGroup = DrawOrderGroup.create()

            // 1. Stationary Portal World holding the 7-plane 3D sculpted depth stack (128m -> 14m)
            portalWorldEntity.components.set(PortalWorldComponent())
            sceneRoot.addChild(portalWorldEntity)

            val shells = controller.domeLayerMeshes
            val vistaSpecs = listOf(
                VistaSpec(portalSkyEntity, controller.portalSkyShellMesh, 1, BlendingMode.TRANSPARENT),
                VistaSpec(alpenglowHaloEntity, shells.getOrNull(3), 2, BlendingMode.ADD),
                VistaSpec(heroTypographyBaseEntity, controller.heroTypographyBaseShellMesh, 3, BlendingMode.TRANSPARENT),
                VistaSpec(heroTypographyGlowEntity, controller.heroTypographyGlowShellMesh, 4, BlendingMode.ADD),
                VistaSpec(heroMountainEntity, shells.getOrNull(1), 5, BlendingMode.TRANSPARENT),
                VistaSpec(midgroundCloudEntity, controller.midgroundCloudShellMesh, 6, BlendingMode.TRANSPARENT),
                VistaSpec(nearMotesEntity, controller.nearMotesShellMesh, 7, BlendingMode.ADD)
            )

            vistaSpecs.forEachIndexed { idx, spec ->
                val meshData = spec.meshData ?: return@forEachIndexed
                val mesh = meshData.toMeshResource(flipV = FLIP_MOUNTAIN_UV_V).also {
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
                val modelComp = ModelComponent(mesh, mat)
                when (idx) {
                    0 -> skyMaterial = mat
                    1 -> haloMaterial = mat
                    2 -> typographyBaseMaterial = mat
                    3 -> typographyGlowMaterial = mat
                    4 -> {
                        heroMaterial = mat
                        heroModelComponent = modelComp
                    }
                    5 -> cloudsMaterial = mat
                    6 -> motesMaterial = mat
                }
                spec.entity.components.set(modelComp)
                spec.entity.components.set(DrawOrderGroupComponent(portalDrawGroup, spec.drawOrder))
                portalWorldEntity.addChild(spec.entity)
            }

            // 2. Smooth oval Portal aperture pointing at stationary portalWorldEntity
            val apertureMesh = controller.portalApertureMesh.toMeshResource(flipV = false).also {
                it.toGlobal()
                ownedMeshes.add(it)
            }
            val pMat = PortalMaterial().apply {
                toGlobal()
                portalMaterial = this
            }
            val portalComp = PortalComponent(
                portalWorldEntity,
                true,
                true,
                true,
                true
            )
            configurePortalPassthroughBackground(portalComp)
            portalApertureEntity.components.set(ModelComponent(apertureMesh, pMat))
            portalApertureEntity.components.set(portalComp)
            portalApertureEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, PORTAL_CENTER_Y_METERS, PORTAL_Z_METERS))
            }
            sceneRoot.addChild(portalApertureEntity)

            // 3. Matching feathered cloud-mist annulus 2.5cm in front of the portal doorway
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
                setOpacity(1.0f)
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
                "Feathered 7-plane 3D relief PortalStage initialized: meshes=${ownedMeshes.size}, apertureZ=$PORTAL_Z_METERS"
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
            // Swap sculpted 3D rock relief mesh whenever the active mountain peak changes
            if (prepared.heroReliefMesh != null && appliedReliefPeakKey != prepared.peakKey) {
                val nextMesh = prepared.heroReliefMesh.toMeshResource(flipV = FLIP_MOUNTAIN_UV_V).apply {
                    toGlobal()
                }
                heroModelComponent?.mesh = nextMesh
                activeHeroReliefMesh?.close()
                activeHeroReliefMesh = nextMesh
                appliedReliefPeakKey = prepared.peakKey
                Log.i(
                    TAG,
                    "Uploaded sculpted 3D relief mesh for peak=${prepared.peakKey} (verts=${prepared.heroReliefMesh.vertexCount})"
                )
            }

            skyTexture = replaceTexture(skyMaterial, skyTexture, prepared.portalSky, opacity = 1f)
            haloTexture = replaceTexture(haloMaterial, haloTexture, prepared.alpenglowHalo, opacity = prepared.haloOpacity)
            typographyBaseTexture = replaceTexture(
                typographyBaseMaterial,
                typographyBaseTexture,
                prepared.heroTypographyBase,
                opacity = prepared.typographyBaseOpacity
            )
            typographyGlowTexture = replaceTexture(
                typographyGlowMaterial,
                typographyGlowTexture,
                prepared.heroTypographyGlow,
                opacity = prepared.typographyGlowOpacity
            )
            heroTexture = replaceTexture(heroMaterial, heroTexture, prepared.heroMountain, opacity = prepared.heroOpacity)
            cloudsTexture = replaceTexture(cloudsMaterial, cloudsTexture, prepared.midgroundClouds, opacity = prepared.cloudsOpacity)
            motesTexture = replaceTexture(motesMaterial, motesTexture, prepared.nearMotes, opacity = prepared.motesOpacity)
            mistRimTexture = replaceTexture(mistRimMaterial, mistRimTexture, prepared.mistRim, opacity = mistCurrentAlpha)

            alpenglowHaloEntity.enabled = prepared.haloOpacity > 0.01f
            heroTypographyBaseEntity.enabled = prepared.typographyBaseOpacity > 0.01f
            heroTypographyGlowEntity.enabled = prepared.typographyGlowOpacity > 0.01f
            heroMountainEntity.enabled = prepared.heroMountain != null && prepared.heroOpacity > 0.01f
            midgroundCloudEntity.enabled = prepared.cloudsOpacity > 0.01f
            nearMotesEntity.enabled = prepared.motesOpacity > 0.01f
            Log.i(
                TAG,
                "Applied 7-plane 3D relief textures key=${prepared.key} hero=${prepared.heroMountain != null}"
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
            listOf(
                skyTexture,
                mistRimTexture,
                haloTexture,
                typographyBaseTexture,
                typographyGlowTexture,
                heroTexture,
                cloudsTexture,
                motesTexture
            ).forEach { it?.close() }
            skyTexture = null
            mistRimTexture = null
            haloTexture = null
            typographyBaseTexture = null
            typographyGlowTexture = null
            heroTexture = null
            cloudsTexture = null
            motesTexture = null
            activeHeroReliefMesh?.close()
            activeHeroReliefMesh = null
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

@OptIn(ExperimentalSpatialApi::class)
private fun configurePortalPassthroughBackground(portalComp: PortalComponent) {
    try {
        portalComp.backgroundMode = PortalBackgroundMode.PASSTHROUGH
        Log.i(TAG, "PortalComponent backgroundMode set to ${portalComp.backgroundMode}")
    } catch (err: IllegalStateException) {
        Log.w(TAG, "PortalBackgroundMode.PASSTHROUGH requires pico.spatial.use_experimental_api=1: ${err.message}")
    }
}

/**
 * Full Space `Stage` (`StageStyle.Mixed`) ECS scene combining a uniform-bloom oval Portal doorway
 * (`PortalComponent` + `PASSTHROUGH` background + glowing mist rim) with a 7-plane 3D sculpted
 * alpine panorama (`128m` sky -> `116m` halo -> `104m` monumental dual-pass `TRANSPARENT + ADD`
 * Liquid Glass typography -> `38m–112m` `88×88` sculpted 3D rock-relief mountain -> `34m` valley
 * clouds -> `14m` snow/sun-dust motes).
 */
@Composable
fun PortalStageScene(
    state: PortalSceneState,
    controller: PortalSceneController,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val portalScale = controller.currentPortalScale(state.expansionProgress)
    val quotaPct = (state.quotaFraction.coerceIn(0f, 1f) * 100f).roundToInt()
    val quantizedQuota = quotaPct / 100f
    val textureKey = "${state.activePeak.assetKey}_${state.activeStyle.id}_${state.activeWindow.id}_$quotaPct"

    val sceneHolder = remember { PortalSceneHolder() }
    var preparedTextures by remember { mutableStateOf<PreparedPortalTextures?>(null) }
    var texturesUploaded by remember { mutableStateOf(false) }

    // Cache decoded source PNGs and per-peak sculpted 3D relief meshes outside Compose snapshots.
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

            if (bitmapCache.reliefPeakKey != state.activePeak.assetKey) {
                bitmapCache.reliefMeshData = buildPeakReliefMesh(
                    peak = state.activePeak,
                    goldenBmp = bitmapCache.goldenBmp ?: bitmapCache.artworkBmp,
                    ridgeBmp = bitmapCache.ridgeBmp,
                    voidBmp = bitmapCache.voidBmp
                )
                bitmapCache.reliefPeakKey = state.activePeak.assetKey
            }

            buildPortalTextures(
                key = textureKey,
                peak = state.activePeak,
                style = state.activeStyle,
                window = state.activeWindow,
                quotaFraction = quantizedQuota,
                quotaPct = quotaPct,
                heroReliefMesh = bitmapCache.reliefMeshData,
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

    // Play the feathered Portal doorway bloom ONLY after Stage mounts and textures upload,
    // holding the oval doorway visibly in the room before smoothly peeling open over the 100m vista.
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
    window: PrimaryMetricWindow,
    quotaFraction: Float,
    quotaPct: Int,
    heroReliefMesh: MeshData?,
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
    val (typographyBase, typographyGlow) = renderHeroTypographyDualPass(
        window = window,
        style = style,
        isPinkAlpenglow = peak.isPinkAlpenglow,
        daylight = quotaFraction,
        quotaPct = quotaPct
    )
    val nearMotes = renderNearMotesBitmap(peak.isPinkAlpenglow, quotaFraction)

    val haloAlpha = when {
        style == MountainRenderStyle.LIQUID_GLASS -> 0.42f
        style == MountainRenderStyle.INK_WASH -> 0.24f
        quotaFraction > 0.25f -> (0.28f + 0.44f * ((quotaFraction - 0.25f) / 0.75f)).coerceIn(0f, 0.72f)
        else -> 0.26f
    }
    val heroAlpha = when (style) {
        MountainRenderStyle.LIQUID_GLASS -> 0.90f
        MountainRenderStyle.MONET_PRISM -> 0.94f
        else -> 1.0f
    }
    val cloudsAlpha = if (quotaFraction < 0.25f) 0.18f else 0.28f
    val motesAlpha = if (style == MountainRenderStyle.INK_WASH) 0.24f else 0.46f
    val isNight = quotaFraction < 0.22f
    // Hollow-core frosted glass base lets live sky breathe through stroke centers; GPU ADD adds pure light fusion
    val typoBaseAlpha = when {
        style == MountainRenderStyle.INK_WASH -> 0.72f
        isNight -> 0.56f
        else -> 0.64f
    }
    val typoGlowAlpha = when {
        style == MountainRenderStyle.INK_WASH -> 0.34f
        isNight -> 0.76f
        else -> 0.68f
    }

    return PreparedPortalTextures(
        key = key,
        peakKey = peak.assetKey,
        heroReliefMesh = heroReliefMesh,
        portalSky = portalSky,
        mistRim = mistRim,
        alpenglowHalo = halo,
        heroMountain = hero,
        midgroundClouds = midgroundClouds,
        heroTypographyBase = typographyBase,
        heroTypographyGlow = typographyGlow,
        nearMotes = nearMotes,
        haloOpacity = haloAlpha,
        heroOpacity = heroAlpha,
        cloudsOpacity = cloudsAlpha,
        typographyBaseOpacity = typoBaseAlpha,
        typographyGlowOpacity = typoGlowAlpha,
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

    // 3b. Sculpted 3D micro-relief rock bump shading (multi-scale Sobel normal + grazing alpine key light)
    //     so granite ribs, snow cornices, and shadowed gullies exhibit tactile 3D undulation even on static frames.
    applyRockReliefShading(
        target = out,
        peak = peak,
        style = style,
        quotaFraction = quotaFraction,
        ridgeBmp = ridgeBmp
    )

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
 * Generates an `88×88` sculpted 3D rock-relief curved mesh (`7,921` vertices, `15,488` triangles)
 * from the active peak's aligned `golden`, `ridge`, and `void` bitmaps.
 *
 * Every vertex is displaced strictly along its view ray `(dirX, dirY, dirZ)` from eye height
 * `1.55m`, preserving the exact `78°×78°` angular FOV while creating genuine 3D relief & layering:
 * - Foreground terrain depth sweep (`26m–36m` meadow/lake/foothills vs `96m–108m` distant summit).
 * - Mirror-lake peaks step cleanly onto a flat forward-sweeping horizontal water plane below `shoreNorm`.
 * - Foreground-meadow peaks (e.g. Genyen lone tree) carve a ~44m valley chasm drop behind the green hill.
 * - Dual-scale rock ribs, granite crags & `ridge` spines protrude forward while glacial gullies recess deeper.
 */
private fun buildPeakReliefMesh(
    peak: FamousMountainPeak,
    goldenBmp: Bitmap?,
    ridgeBmp: Bitmap?,
    voidBmp: Bitmap?
): MeshData? {
    val srcBmp = goldenBmp ?: voidBmp ?: return null
    val segs = 88
    val cols = segs + 1
    val rows = segs + 1
    val count = cols * rows

    val gw = srcBmp.width
    val gh = srcBmp.height
    val gPixels = IntArray(gw * gh)
    srcBmp.getPixels(gPixels, 0, gw, 0, 0, gw, gh)

    val rPixels = ridgeBmp?.let { rb ->
        IntArray(rb.width * rb.height).also { rb.getPixels(it, 0, rb.width, 0, 0, rb.width, rb.height) }
    }
    val rw = ridgeBmp?.width ?: 0
    val rh = ridgeBmp?.height ?: 0

    val luma = FloatArray(count)
    val ridge = FloatArray(count)
    val alpha = FloatArray(count)

    // Sample 3×3 block averages onto the 89×89 height grid (r=0 is bottom v=0, r=segs is top v=1)
    for (r in 0..segs) {
        val v = r.toFloat() / segs
        val yNorm = 1f - v
        val cy = (yNorm * (gh - 1)).roundToInt().coerceIn(0, gh - 1)
        val rcy = if (rh > 0) (yNorm * (rh - 1)).roundToInt().coerceIn(0, rh - 1) else 0
        for (c in 0..segs) {
            val u = c.toFloat() / segs
            val cx = (u * (gw - 1)).roundToInt().coerceIn(0, gw - 1)
            val idx = r * cols + c

            var lumSum = 0f
            var alpSum = 0f
            var samples = 0
            for (dy in -2..2 step 2) {
                val py = (cy + dy).coerceIn(0, gh - 1)
                val rowOff = py * gw
                for (dx in -2..2 step 2) {
                    val px = (cx + dx).coerceIn(0, gw - 1)
                    val argb = gPixels[rowOff + px]
                    val a = ((argb ushr 24) and 0xFF) / 255f
                    val cr = ((argb ushr 16) and 0xFF) / 255f
                    val cg = ((argb ushr 8) and 0xFF) / 255f
                    val cb = (argb and 0xFF) / 255f
                    lumSum += (0.299f * cr + 0.587f * cg + 0.114f * cb) * a
                    alpSum += a
                    samples++
                }
            }
            val avgA = alpSum / samples
            alpha[idx] = avgA
            luma[idx] = if (avgA > 0.05f) (lumSum / alpSum).coerceIn(0f, 1f) else 0.5f

            if (rPixels != null && rw > 0 && rh > 0) {
                val rcx = (u * (rw - 1)).roundToInt().coerceIn(0, rw - 1)
                var rSum = 0f
                var rCount = 0
                for (dy in -2..2 step 2) {
                    val py = (rcy + dy).coerceIn(0, rh - 1)
                    val rowOff = py * rw
                    for (dx in -2..2 step 2) {
                        val px = (rcx + dx).coerceIn(0, rw - 1)
                        val argb = rPixels[rowOff + px]
                        val a = ((argb ushr 24) and 0xFF) / 255f
                        val lum = (((argb ushr 16) and 0xFF) * 0.3f + ((argb ushr 8) and 0xFF) * 0.59f + (argb and 0xFF) * 0.11f) / 255f
                        rSum += lum * a
                        rCount++
                    }
                }
                ridge[idx] = (rSum / rCount).coerceIn(0f, 1f)
            }
        }
    }

    fun smoothGrid(input: FloatArray, passes: Int): FloatArray {
        var src = input.copyOf()
        var dst = FloatArray(count)
        repeat(passes) {
            // Horizontal [1, 2, 1] / 4
            for (r in 0..segs) {
                val off = r * cols
                for (c in 0..segs) {
                    val l = src[off + (c - 1).coerceAtLeast(0)]
                    val m = src[off + c]
                    val ri = src[off + (c + 1).coerceAtMost(segs)]
                    dst[off + c] = (l + 2f * m + ri) * 0.25f
                }
            }
            // Vertical [1, 2, 1] / 4
            for (r in 0..segs) {
                val rPrev = (r - 1).coerceAtLeast(0) * cols
                val rCur = r * cols
                val rNext = (r + 1).coerceAtMost(segs) * cols
                for (c in 0..segs) {
                    src[rCur + c] = (dst[rPrev + c] + 2f * dst[rCur + c] + dst[rNext + c]) * 0.25f
                }
            }
        }
        return src
    }

    // Multi-scale blurred luminance: wide pass isolates major rock buttresses, medium pass isolates sharp crags
    val lumaMed = smoothGrid(luma, passes = 2)
    val lumaWide = smoothGrid(luma, passes = 6)
    val ridgeSmooth = smoothGrid(ridge, passes = 1)
    val rawRadii = FloatArray(count)

    val peakTop = peak.peakTopNormalized.toFloat().coerceIn(0.15f, 0.50f)
    val mirror = peak.mirrorLakeMetrics
    val fgSnowBase = peak.foregroundSnowBaseNorm?.toFloat()

    for (r in 0..segs) {
        val v = r.toFloat() / segs
        val yNorm = 1f - v
        val macroRadius = when {
            mirror != null -> {
                val shore = mirror.shoreNorm.toFloat()
                if (yNorm <= shore) {
                    val tWall = ((yNorm - peakTop) / max(0.08f, shore - peakTop)).coerceIn(0f, 1f)
                    105.0f - 22.0f * tWall
                } else {
                    val tLake = ((yNorm - shore) / max(0.08f, 1f - shore)).coerceIn(0f, 1f)
                    83.0f - 55.0f * tLake.pow(0.82f)
                }
            }
            fgSnowBase != null -> {
                if (yNorm <= fgSnowBase) {
                    val tWall = ((yNorm - peakTop) / max(0.08f, fgSnowBase - peakTop)).coerceIn(0f, 1f)
                    105.0f - 16.0f * tWall
                } else {
                    val tChasm = smootherstep(fgSnowBase, (fgSnowBase + 0.065f).coerceAtMost(0.95f), yNorm)
                    val tHill = ((yNorm - fgSnowBase) / max(0.08f, 1f - fgSnowBase)).coerceIn(0f, 1f)
                    (89.0f - 44.0f * tChasm) - 18.0f * tHill
                }
            }
            else -> {
                val tSlope = ((yNorm - peakTop) / max(0.12f, 1f - peakTop)).coerceIn(0f, 1f)
                105.0f - 72.0f * tSlope.pow(1.22f)
            }
        }
        val waterSuppress = if (mirror != null && yNorm > mirror.shoreNorm.toFloat()) 0.06f else 1.0f

        for (c in 0..segs) {
            val u = c.toFloat() / segs
            val idx = r * cols + c
            val a = smootherstep(0.04f, 0.35f, alpha[idx])
            val dx = (u - 0.5f) * 2f
            // Conical 3D mountain buttress jutting closer at center and receding on distant flanks
            val buttress = (-12.0f + 22.0f * dx * dx) * waterSuppress
            // Dual-scale sculpted rock ribs, granite crags & carved shadowed glacial gullies
            val broadRelief = (lumaMed[idx] - lumaWide[idx]).coerceIn(-0.42f, 0.42f)
            val sharpCrag = (luma[idx] - lumaMed[idx]).coerceIn(-0.35f, 0.35f)
            val rockBump = (-28.0f * broadRelief - 16.0f * sharpCrag - 15.0f * ridgeSmooth[idx]) * waterSuppress
            val targetR = (macroRadius + buttress + rockBump).coerceIn(26.0f, 112.0f)
            rawRadii[idx] = 100.0f + (targetR - 100.0f) * a
        }
    }

    val sculptedRadii = smoothGrid(rawRadii, passes = 2)
    for (i in sculptedRadii.indices) {
        sculptedRadii[i] = sculptedRadii[i].coerceIn(26.0f, 112.0f)
    }

    return CurvedDomeGeometry.buildReliefPanoramaShell(
        name = "hero_mountain_relief_${peak.assetKey}",
        radiiMeters = sculptedRadii,
        radialSegments = segs,
        verticalSegments = segs,
        horizontalArcDegrees = 78.0f,
        verticalArcDegrees = 78.0f,
        eyeHeightMeters = EYE_HEIGHT_METERS
    )
}

/**
 * Applies fast multi-scale Sobel 3D rock-relief normal shading directly to the composed hero mountain
 * bitmap so sunlit granite ribs, snow cornices, and carved alpine gullies display tactile 3D undulation
 * both on static views and under stereoscopic head movement, while preserving smooth mirror lakes and
 * crisp silhouette boundaries.
 */
private fun applyRockReliefShading(
    target: Bitmap,
    peak: FamousMountainPeak,
    style: MountainRenderStyle,
    quotaFraction: Float,
    ridgeBmp: Bitmap?
) {
    val styleGain = when (style) {
        MountainRenderStyle.CINEMATIC_PHOTO -> 1.00f
        MountainRenderStyle.MONET_PRISM -> 0.72f
        MountainRenderStyle.EASTERN_SHANSHUI -> 0.68f
        MountainRenderStyle.THANGKA -> 0.65f
        MountainRenderStyle.UKIYO_E -> 0.62f
        MountainRenderStyle.GONGBI -> 0.62f
        MountainRenderStyle.LIQUID_GLASS -> 0.56f
        MountainRenderStyle.INK_WASH -> 0.38f
    }
    if (styleGain <= 0.01f) return

    val w = target.width
    val h = target.height
    if (w < 8 || h < 8) return

    val pixels = IntArray(w * h)
    target.getPixels(pixels, 0, w, 0, 0, w, h)

    val ridgePixels = if (ridgeBmp != null && ridgeBmp.width == w && ridgeBmp.height == h) {
        IntArray(w * h).also { ridgeBmp.getPixels(it, 0, w, 0, 0, w, h) }
    } else {
        null
    }

    val height = FloatArray(w * h)
    for (i in pixels.indices) {
        val c = pixels[i]
        val a = (c ushr 24) and 0xFF
        if (a <= 4) {
            height[i] = 0f
            continue
        }
        val r = ((c ushr 16) and 0xFF) / 255f
        val g = ((c ushr 8) and 0xFF) / 255f
        val b = (c and 0xFF) / 255f
        var lum = 0.299f * r + 0.587f * g + 0.114f * b
        if (ridgePixels != null) {
            val rc = ridgePixels[i]
            val ra = ((rc ushr 24) and 0xFF) / 255f
            if (ra > 0.04f) {
                val rl = (((rc ushr 16) and 0xFF) * 0.30f + ((rc ushr 8) and 0xFF) * 0.59f + (rc and 0xFF) * 0.11f) / 255f
                lum += 0.26f * rl * ra
            }
        }
        height[i] = lum * (a / 255f)
    }

    val isNight = quotaFraction < 0.20f
    // Grazing alpine key light: upper-left sunlit alpenglow in day, upper-right silver moonlight at night
    val lx = if (isNight) 0.66f else -0.64f
    val ly = if (isNight) -0.54f else -0.56f
    val lz = if (isNight) 0.522f else 0.525f

    val hiR = when {
        isNight -> 0.76f
        peak.isPinkAlpenglow -> 1.00f
        else -> 1.00f
    }
    val hiG = when {
        isNight -> 0.88f
        peak.isPinkAlpenglow -> 0.78f
        else -> 0.86f
    }
    val hiB = when {
        isNight -> 1.00f
        peak.isPinkAlpenglow -> 0.84f
        else -> 0.58f
    }

    val shoreNorm = peak.mirrorLakeMetrics?.shoreNorm?.toFloat()
    val fgSnowBase = peak.foregroundSnowBaseNorm?.toFloat()
    val bumpScale = 3.6f

    for (y in 3 until h - 3) {
        val yNorm = y.toFloat() / (h - 1)
        val regionGain = when {
            shoreNorm != null && yNorm > shoreNorm -> 0.06f
            fgSnowBase != null && yNorm > fgSnowBase -> 0.58f
            else -> 1.0f
        }
        val rowStrength = styleGain * regionGain
        if (rowStrength <= 0.01f) continue

        val rowOff = y * w
        val rowM1 = (y - 1) * w
        val rowP1 = (y + 1) * w
        val rowM3 = (y - 3) * w
        val rowP3 = (y + 3) * w

        for (x in 3 until w - 3) {
            val idx = rowOff + x
            val argb = pixels[idx]
            val a = (argb ushr 24) and 0xFF
            if (a < 24) continue

            // Fade relief smoothly near silhouette boundary to prevent outline haloing
            val aL = (pixels[rowOff + x - 3] ushr 24) and 0xFF
            val aR = (pixels[rowOff + x + 3] ushr 24) and 0xFF
            val aU = (pixels[rowM3 + x] ushr 24) and 0xFF
            val aD = (pixels[rowP3 + x] ushr 24) and 0xFF
            val minEdgeA = min(min(aL, aR), min(aU, aD))
            if (minEdgeA < 24) continue
            val edgeWeight = (minEdgeA / 255f) * (a / 255f)

            val gxFine = (height[rowM1 + x + 1] + 2f * height[rowOff + x + 1] + height[rowP1 + x + 1]) -
                (height[rowM1 + x - 1] + 2f * height[rowOff + x - 1] + height[rowP1 + x - 1])
            val gyFine = (height[rowP1 + x - 1] + 2f * height[rowP1 + x] + height[rowP1 + x + 1]) -
                (height[rowM1 + x - 1] + 2f * height[rowM1 + x] + height[rowM1 + x + 1])

            val gxCoarse = (height[rowM3 + x + 3] + 2f * height[rowOff + x + 3] + height[rowP3 + x + 3]) -
                (height[rowM3 + x - 3] + 2f * height[rowOff + x - 3] + height[rowP3 + x - 3])
            val gyCoarse = (height[rowP3 + x - 3] + 2f * height[rowP3 + x] + height[rowP3 + x + 3]) -
                (height[rowM3 + x - 3] + 2f * height[rowM3 + x] + height[rowM3 + x + 3])

            val gx = 0.52f * gxFine + 0.48f * gxCoarse
            val gy = 0.52f * gyFine + 0.48f * gyCoarse

            val nx = -gx * bumpScale
            val ny = -gy * bumpScale
            val invLen = 1f / sqrt(nx * nx + ny * ny + 1f)
            val ndotl = (nx * lx + ny * ly + lz) * invLen
            val diff = (ndotl - lz).coerceIn(-0.65f, 0.65f)
            val eff = diff * rowStrength * edgeWeight

            var r = ((argb ushr 16) and 0xFF) / 255f
            var g = ((argb ushr 8) and 0xFF) / 255f
            var b = (argb and 0xFF) / 255f

            if (eff > 0f) {
                val lift = eff * 0.44f
                r += (hiR - r * 0.35f) * lift
                g += (hiG - g * 0.35f) * lift
                b += (hiB - b * 0.35f) * lift
            } else {
                // Cool alpine indigo crevice occlusion preserves color saturation instead of dull grey
                val shade = -eff
                r *= (1f - shade * 0.40f).coerceAtLeast(0.58f)
                g *= (1f - shade * 0.35f).coerceAtLeast(0.62f)
                b *= (1f - shade * 0.24f).coerceAtLeast(0.70f)
            }

            pixels[idx] = (a shl 24) or
                ((r.coerceIn(0f, 1f) * 255f).roundToInt() shl 16) or
                ((g.coerceIn(0f, 1f) * 255f).roundToInt() shl 8) or
                (b.coerceIn(0f, 1f) * 255f).roundToInt()
        }
    }

    target.setPixels(pixels, 0, w, 0, 0, w, h)
}

/**
 * Renders the monumental `104m` mountain-distance sky typography (`1w · 56%` / `5h · 56%`) as a
 * **dual-pass Liquid Glass pair** matching macOS `LiquidGlassSplitHeroText` (`Sources/MountainViews.swift`):
 * - `first` (`BlendingMode.TRANSPARENT`): hollow-core frosted glass body whose middle stroke alpha dips
 *   to ~`0.26` so the live alpine sky shines straight through, framed by a delicate etched crystal rim.
 * - `second` (`BlendingMode.ADD` GPU additive light fusion): calibrated atmospheric sun/moon halo +
 *   upper/lower-bevel specular catchlight physically fused into the sky without clipping to flat white.
 */
private fun renderHeroTypographyDualPass(
    window: PrimaryMetricWindow,
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float,
    quotaPct: Int
): Pair<Bitmap, Bitmap> {
    val w = 1536
    val h = 480
    val baseBmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val glowBmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val baseCanvas = Canvas(baseBmp)
    val glowCanvas = Canvas(glowBmp)

    val (topColor, midColor, horizonColor) = macOsSkyStops(style, isPinkAlpenglow, daylight)
    val skyTop = RgbF(topColor.red, topColor.green, topColor.blue)
    val skyMid = RgbF(midColor.red, midColor.green, midColor.blue)
    val skyHorizon = RgbF(horizonColor.red, horizonColor.green, horizonColor.blue)

    val warmLight = if (isPinkAlpenglow) {
        daylight3Rgb(
            night = RgbF(0.80f, 0.86f, 1.00f),
            dusk = RgbF(1.00f, 0.78f, 0.84f),
            dawn = RgbF(1.00f, 0.88f, 0.78f),
            level = daylight
        )
    } else {
        daylight3Rgb(
            night = RgbF(0.76f, 0.87f, 1.00f),
            dusk = RgbF(1.00f, 0.84f, 0.50f),
            dawn = RgbF(1.00f, 0.92f, 0.66f),
            level = daylight
        )
    }

    val isPureLiquidGlass = style == MountainRenderStyle.LIQUID_GLASS
    val isInkWashDay = style == MountainRenderStyle.INK_WASH && daylight >= 0.30f
    val skyRef = lerpRgb(skyTop, skyMid, 0.38f)
    val skyLuma = 0.2126f * skyRef.r + 0.7152f * skyRef.g + 0.0722f * skyRef.b

    val prefixTint = when {
        isInkWashDay -> RgbF(0.24f, 0.26f, 0.29f)
        isPureLiquidGlass -> {
            if (isPinkAlpenglow) {
                daylight3Rgb(
                    night = RgbF(0.88f, 0.91f, 1.00f),
                    dusk = RgbF(0.99f, 0.90f, 0.94f),
                    dawn = RgbF(1.00f, 0.95f, 0.96f),
                    level = daylight
                )
            } else {
                daylight3Rgb(
                    night = RgbF(0.86f, 0.92f, 1.00f),
                    dusk = RgbF(0.98f, 0.91f, 0.80f),
                    dawn = RgbF(1.00f, 0.96f, 0.88f),
                    level = daylight
                )
            }
        }
        else -> {
            val targetL = (skyLuma + 0.38f).coerceIn(0.70f, 0.88f)
            val chromaGain = 1.55f
            val lifted = RgbF(
                r = (targetL + (skyRef.r - skyLuma) * chromaGain).coerceIn(0f, 1f),
                g = (targetL + (skyRef.g - skyLuma) * chromaGain).coerceIn(0f, 1f),
                b = (targetL + (skyRef.b - skyLuma) * chromaGain).coerceIn(0f, 1f)
            )
            val hiMix = 0.12f + 0.08f * daylight.coerceIn(0f, 1f)
            lerpRgb(lifted, warmLight, hiMix)
        }
    }

    val isDimmed = daylight < 0.05f
    val thinFace = Typeface.create("sans-serif-thin", Typeface.NORMAL)
    val lightFace = Typeface.create("sans-serif-light", Typeface.NORMAL)

    fun makePaint(face: Typeface, size: Float, tracking: Float): Paint =
        Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            typeface = face
            textSize = size
            letterSpacing = tracking
            textAlign = Paint.Align.LEFT
        }

    // Monumental architectural 3-tier proportions at 104m mountain scale
    val tagPaintRef = makePaint(lightFace, 154f, 0.16f)
    val dotPaintRef = makePaint(lightFace, 136f, 0.10f)
    val numPaintRef = makePaint(thinFace, 240f, 0.09f)
    val pctPaintRef = makePaint(lightFace, 118f, 0.06f)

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

    val numFm = numPaintRef.fontMetrics
    val numBaselineY = h * 0.56f - (numFm.ascent + numFm.descent) * 0.5f
    val numTopY = numBaselineY + numFm.ascent
    val numBotY = numBaselineY + numFm.descent
    // Vertically balance sleek prefix & jewel dot with the monumental numeral optical midline
    val tagBaselineY = numBaselineY - 14f
    val dotBaselineY = numBaselineY - 18f
    val pctBaselineY = numBaselineY - 68f

    val tagX = startX
    val dotX = tagX + wTag
    val numX = dotX + wDot
    val pctX = numX + wNum + 10f

    // --- PASS 1: Hollow-core Frosted Liquid Glass body + etched crystal rim (BlendingMode.TRANSPARENT) ---
    // Whisper-soft ambient separation ONLY when sky is bright so letters read cleanly without dark muddiness
    val softSepAlpha = when {
        isInkWashDay -> 0.0f
        skyLuma > 0.55f -> 0.12f
        else -> 0.06f
    }
    if (softSepAlpha > 0.01f) {
        val shadowOffset = 4f
        baseCanvas.drawText(
            tagText, tagX, tagBaselineY + shadowOffset,
            Paint(tagPaintRef).apply {
                color = AndroidColor.argb((softSepAlpha * 255f).roundToInt(), 12, 20, 36)
                maskFilter = BlurMaskFilter(12f, BlurMaskFilter.Blur.NORMAL)
            }
        )
        baseCanvas.drawText(
            numText, numX, numBaselineY + shadowOffset,
            Paint(numPaintRef).apply {
                color = AndroidColor.argb((softSepAlpha * 255f).roundToInt(), 12, 20, 36)
                maskFilter = BlurMaskFilter(14f, BlurMaskFilter.Blur.NORMAL)
            }
        )
    }

    val coreLight = if (isInkWashDay) RgbF(0.18f, 0.20f, 0.24f) else RgbF(1f, 1f, 1f)
    val midHollowColor = if (isInkWashDay) RgbF(0.34f, 0.36f, 0.40f) else lerpRgb(skyMid, skyHorizon, 0.55f)
    val rimStrokeColor = if (isInkWashDay) RgbF(0.22f, 0.24f, 0.28f) else RgbF(1f, 1f, 1f)

    // Hollow-center vertical gradient: crisp luminous top -> translucent sky-filled middle -> soft horizon bottom
    baseCanvas.drawText(
        tagText, tagX, tagBaselineY,
        Paint(tagPaintRef).apply {
            shader = LinearGradient(
                0f, numTopY, 0f, numBotY,
                intArrayOf(
                    prefixTint.toArgb(0.84f),
                    prefixTint.toArgb(0.30f),
                    prefixTint.toArgb(0.64f)
                ),
                floatArrayOf(0f, 0.50f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    baseCanvas.drawText(
        dotText, dotX, dotBaselineY,
        Paint(dotPaintRef).apply {
            color = prefixTint.toArgb(0.56f)
        }
    )
    baseCanvas.drawText(
        numText, numX, numBaselineY,
        Paint(numPaintRef).apply {
            shader = LinearGradient(
                0f, numTopY, 0f, numBotY,
                intArrayOf(
                    coreLight.toArgb(0.90f),
                    midHollowColor.toArgb(0.26f),
                    coreLight.toArgb(0.74f)
                ),
                floatArrayOf(0f, 0.50f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    baseCanvas.drawText(
        pctText, pctX, pctBaselineY,
        Paint(pctPaintRef).apply {
            shader = LinearGradient(
                0f, numTopY, 0f, numBotY,
                intArrayOf(
                    prefixTint.toArgb(0.82f),
                    midHollowColor.toArgb(0.28f),
                    coreLight.toArgb(0.66f)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )

    // Delicate etched crystal glass border (top-lit rim refraction)
    fun drawEtchedRim(text: String, x: Float, y: Float, ref: Paint, strokePx: Float) {
        baseCanvas.drawText(
            text, x, y,
            Paint(ref).apply {
                this.style = Paint.Style.STROKE
                strokeWidth = strokePx
                shader = LinearGradient(
                    0f, numTopY, 0f, numBotY,
                    intArrayOf(
                        rimStrokeColor.toArgb(0.72f),
                        rimStrokeColor.toArgb(0.18f),
                        warmLight.toArgb(0.46f)
                    ),
                    floatArrayOf(0f, 0.52f, 1f),
                    Shader.TileMode.CLAMP
                )
            }
        )
    }
    drawEtchedRim(tagText, tagX, tagBaselineY, tagPaintRef, 2.0f)
    drawEtchedRim(numText, numX, numBaselineY, numPaintRef, 2.5f)
    drawEtchedRim(pctText, pctX, pctBaselineY, pctPaintRef, 1.8f)

    // --- PASS 2: Calibrated GPU Additive Light-Fusion Glow (BlendingMode.ADD) ---
    // Keeps stroke interior airy while casting genuine optical sky bloom & upper-bevel catchlight
    val glowGain = when {
        isInkWashDay -> 0.40f
        isDimmed -> 0.62f
        else -> 1.0f
    }

    // 2a. Soft wide atmospheric sun/moon halo fused into sky behind monumental letters
    glowCanvas.drawText(
        tagText, tagX, tagBaselineY,
        Paint(tagPaintRef).apply {
            color = prefixTint.toArgb(0.24f * glowGain)
            maskFilter = BlurMaskFilter(30f, BlurMaskFilter.Blur.NORMAL)
        }
    )
    glowCanvas.drawText(
        numText, numX, numBaselineY,
        Paint(numPaintRef).apply {
            color = warmLight.toArgb(0.32f * glowGain)
            maskFilter = BlurMaskFilter(36f, BlurMaskFilter.Blur.NORMAL)
        }
    )
    glowCanvas.drawText(
        pctText, pctX, pctBaselineY,
        Paint(pctPaintRef).apply {
            color = warmLight.toArgb(0.22f * glowGain)
            maskFilter = BlurMaskFilter(24f, BlurMaskFilter.Blur.NORMAL)
        }
    )

    // 2b. Hollow-center additive specular catchlight (top & bottom crystal bevels glow, center stays clear)
    glowCanvas.drawText(
        tagText, tagX, tagBaselineY,
        Paint(tagPaintRef).apply {
            shader = LinearGradient(
                0f, numTopY, 0f, numBotY,
                intArrayOf(
                    prefixTint.toArgb(0.42f * glowGain),
                    prefixTint.toArgb(0.08f * glowGain),
                    prefixTint.toArgb(0.24f * glowGain)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    glowCanvas.drawText(
        dotText, dotX, dotBaselineY,
        Paint(dotPaintRef).apply {
            color = prefixTint.toArgb(0.30f * glowGain)
        }
    )
    glowCanvas.drawText(
        numText, numX, numBaselineY,
        Paint(numPaintRef).apply {
            shader = LinearGradient(
                0f, numTopY, 0f, numBotY,
                intArrayOf(
                    RgbF(1f, 1f, 1f).toArgb(0.50f * glowGain),
                    warmLight.toArgb(0.10f * glowGain),
                    warmLight.toArgb(0.28f * glowGain)
                ),
                floatArrayOf(0f, 0.50f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )
    glowCanvas.drawText(
        pctText, pctX, pctBaselineY,
        Paint(pctPaintRef).apply {
            shader = LinearGradient(
                0f, numTopY, 0f, numBotY,
                intArrayOf(
                    RgbF(1f, 1f, 1f).toArgb(0.44f * glowGain),
                    warmLight.toArgb(0.10f * glowGain),
                    warmLight.toArgb(0.24f * glowGain)
                ),
                floatArrayOf(0f, 0.52f, 1f),
                Shader.TileMode.CLAMP
            )
        }
    )

    return baseBmp to glowBmp
}

/**
 * Renders delicate translucent mid-altitude alpine valley cloud wisps floating at `42m`
 * right through the valley between the `26m` foreground terrain and the `100m` snow summit
 * for rich panoramic depth stratification without clouding the summit or meadow.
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
 * Renders shimmering floating alpine snow crystals / golden sunlight dust motes on the `14m`
 * near-field shell (`BlendingMode.ADD`) for crisp foreground-to-background stereo depth.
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
        // Keep central summit & monumental typography corridor cleaner so motes frame depth without clutter
        val dxCenter = (u - 0.5f) * 2f
        val dyCenter = (v - 0.42f) * 2f
        val centerClear = sqrt(dxCenter * dxCenter + dyCenter * dyCenter)
        val densityGain = (0.35f + 0.65f * ((centerClear - 0.18f) / 0.55f).coerceIn(0f, 1f))

        val cx = u * w
        val cy = v * h
        val coreR = 1.1f + nextRand() * 2.1f
        val glowR = coreR * 3.6f
        val baseA = ((0.35f + nextRand() * 0.65f) * densityGain * 225f).roundToInt().coerceIn(0, 255)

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

    // Soft radial vignette so no mote sits near the rectangular shell edge
    val edgeMask = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = RadialGradient(
            w * 0.5f, h * 0.5f, max(w, h) * 0.48f,
            intArrayOf(AndroidColor.WHITE, AndroidColor.WHITE, AndroidColor.TRANSPARENT),
            floatArrayOf(0f, 0.68f, 1f),
            Shader.TileMode.CLAMP
        )
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), edgeMask)

    return bmp
}
