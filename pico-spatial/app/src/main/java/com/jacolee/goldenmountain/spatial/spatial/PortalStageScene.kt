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

private const val TAG = "PortalStage"
private const val EYE_HEIGHT_METERS = 1.55f
private const val MIST_RIM_CENTER_Y_METERS = EYE_HEIGHT_METERS + 0.10f
private const val PORTAL_Z_METERS = -2.20f
private const val FLIP_MOUNTAIN_UV_V = false

private data class PreparedPortalTextures(
    val key: String,
    val portalSky: Bitmap,
    val mistRim: Bitmap,
    val alpenglowHalo: Bitmap,
    val heroMountain: Bitmap?,
    val haloOpacity: Float,
    val heroOpacity: Float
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
 * Owns all ECS entities, meshes, materials, and global GPU textures for the `StageStyle.Mixed`
 * feathered Portal vista.
 *
 * Rendering design (empirically verified on PICO OS 6.3.1):
 * - Runs in `StageStyle.Mixed` where `alpha = 0` shows 100% crisp real-room passthrough and
 *   `0 < alpha < 1` delivers genuine GPU alpha-to-passthrough feathering directly into the user's
 *   real walls, ceiling, and floor (without OS Progressive ceiling/floor blur or a hard 1-bit stencil).
 * - All 4 transparent layers share one `DrawOrderGroup` in strict back-to-front ascending order (`1 -> 4`):
 *   1. `portal_feathered_sky_shell` (`order = 1`, `R = 108m`, `88°` W × `-39°..+51°` H): alpine sky
 *      gradient + night stars multiplied by an anisotropic superellipse alpha-to-passthrough feather mask
 *      (lush wide side feathering into real walls, high clear sky above the summit, tight bottom lip).
 *   2. `alpenglow_halo_shell` (`order = 2`, `R = 106m`): soft sunrise/moonlight glow behind the summit.
 *   3. `hero_mountain_shell` (`order = 3`, `R = 100m`, exact `78°×78°` FOV): macOS-parity multi-blend
 *      mountain multiplied by a matching flank & short bottom-lip feather mask so the summit and 92% of
 *      the meadow/grass stay 100% razor-sharp while edges dissolve organically into the room.
 *   4. `feathered_mist_rim` (`order = 4`, `z = -2.20m`): luminous cloud-mist doorway rim framing the
 *      compact floating Portal (`t = 0`), expanding and dissolving seamlessly as `portalVistaRoot`
 *      blooms from `(0.48×, 0.62×)` to full `1.0×` (`100m`, exact `78°×78°` FOV).
 */
private class PortalSceneHolder : AutoCloseable {
    var initialized = false
    var closed = false
    var appliedTextureKey: String? = null

    val sceneRoot = Entity().apply { setName("golden_mountain_stage_root") }
    val portalVistaRoot = Entity().apply { setName("mountain_portal_vista_root") }
    val portalSkyEntity = Entity().apply { setName("portal_feathered_sky_shell") }
    val alpenglowHaloEntity = Entity().apply { setName("alpenglow_halo_shell") }
    val heroMountainEntity = Entity().apply { setName("hero_mountain_shell") }
    val mistRimEntity = Entity().apply { setName("feathered_mist_rim") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()

    private var skyTexture: TextureResource? = null
    private var haloTexture: TextureResource? = null
    private var heroTexture: TextureResource? = null
    private var mistRimTexture: TextureResource? = null

    private var skyMaterial: UnlitMaterial? = null
    private var haloMaterial: UnlitMaterial? = null
    private var heroMaterial: UnlitMaterial? = null
    private var mistRimMaterial: UnlitMaterial? = null

    private var mistCurrentAlpha = 0.92f

    fun setup(controller: PortalSceneController, initialPrepared: PreparedPortalTextures?) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val portalDrawGroup = DrawOrderGroup.create()

            // 1. Vista root positioned at eye height so Portal opening scales cleanly around sightline
            portalVistaRoot.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, EYE_HEIGHT_METERS, 0f))
            }
            sceneRoot.addChild(portalVistaRoot)

            // 2. Three back-to-front alpha-feathered curved shells (108m sky -> 106m halo -> 100m hero)
            val shells = controller.domeLayerMeshes
            val vistaSpecs = listOf(
                Triple(portalSkyEntity, controller.portalSkyShellMesh, 1),
                Triple(alpenglowHaloEntity, shells.getOrNull(3), 2),
                Triple(heroMountainEntity, shells.getOrNull(1), 3)
            )

            vistaSpecs.forEachIndexed { idx, (entity, meshData, drawOrder) ->
                if (meshData == null) return@forEachIndexed
                val mesh = meshData.toMeshResource(
                    flipV = FLIP_MOUNTAIN_UV_V,
                    yOffset = -EYE_HEIGHT_METERS
                ).also {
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
                    2 -> heroMaterial = mat
                }
                entity.components.set(ModelComponent(mesh, mat))
                entity.components.set(DrawOrderGroupComponent(portalDrawGroup, drawOrder))
                portalVistaRoot.addChild(entity)
            }

            // 3. Foreground glowing cloud-mist rim framing the opening Portal doorway at z = -2.20m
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
                setOpacity(0.92f)
                setBaseColor(Color4(1f, 0.90f, 0.72f, 1f))
                ownedMaterials.add(this)
            }
            mistRimMaterial = mMat
            mistRimEntity.components.set(ModelComponent(mistMesh, mMat))
            mistRimEntity.components.set(DrawOrderGroupComponent(portalDrawGroup, 4))
            mistRimEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, MIST_RIM_CENTER_Y_METERS, PORTAL_Z_METERS))
            }
            sceneRoot.addChild(mistRimEntity)

            Log.i(
                TAG,
                "Feathered PortalStage initialized: meshes=${ownedMeshes.size}, vistaRadius=100m"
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
            skyTexture = replaceTexture(skyMaterial, skyTexture, prepared.portalSky, opacity = 1f)
            haloTexture = replaceTexture(haloMaterial, haloTexture, prepared.alpenglowHalo, opacity = prepared.haloOpacity)
            heroTexture = replaceTexture(heroMaterial, heroTexture, prepared.heroMountain, opacity = prepared.heroOpacity)
            mistRimTexture = replaceTexture(mistRimMaterial, mistRimTexture, prepared.mistRim, opacity = mistCurrentAlpha)
            alpenglowHaloEntity.enabled = prepared.haloOpacity > 0.01f
            heroMountainEntity.enabled = prepared.heroMountain != null && prepared.heroOpacity > 0.01f
            Log.i(
                TAG,
                "Applied feathered portal textures key=${prepared.key} hero=${prepared.heroMountain != null} haloAlpha=${prepared.haloOpacity}"
            )
        }.onFailure { err ->
            Log.e(TAG, "Failed to upload portal textures for key=${prepared.key}", err)
        }
    }

    fun updateDynamicParams(
        vistaScaleX: Float,
        vistaScaleY: Float,
        mistScaleX: Float,
        mistScaleY: Float,
        mistRimAlpha: Float
    ) {
        if (!initialized || closed) return
        portalVistaRoot.components.get<TransformComponent>()?.scaleVector =
            Vector3(vistaScaleX.coerceIn(0.35f, 1.25f), vistaScaleY.coerceIn(0.45f, 1.25f), 1f)
        mistRimEntity.components.get<TransformComponent>()?.scaleVector =
            Vector3(mistScaleX.coerceAtLeast(0.5f), mistScaleY.coerceAtLeast(0.5f), 1f)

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
            listOf(skyTexture, mistRimTexture, haloTexture, heroTexture).forEach {
                it?.close()
            }
            skyTexture = null
            mistRimTexture = null
            haloTexture = null
            heroTexture = null
            ownedMeshes.forEach { it.close() }
            ownedMeshes.clear()
            ownedMaterials.forEach { it.close() }
            ownedMaterials.clear()
            Log.i(TAG, "PortalStage resources released")
        }.onFailure { err ->
            Log.w(TAG, "Error releasing PortalStage resources", err)
        }
    }
}

/**
 * Full Space `Stage` (`StageStyle.Mixed`) ECS scene hosting a true GPU alpha-to-passthrough
 * feathered Portal into the 100m curved alpine panorama, plus a luminous doorway mist rim that
 * frames the initial Portal opening and dissolves smoothly into the permanent feathered horizon.
 */
@Composable
fun PortalStageScene(
    state: PortalSceneState,
    controller: PortalSceneController,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    val (vistaScaleX, vistaScaleY) = controller.currentVistaScaleXY(state.expansionProgress)
    val (mistScaleX, mistScaleY) = controller.currentMistRimScaleXY(state.expansionProgress)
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
    // holding the compact floating Portal visibly in the room before smoothly blooming to 100m.
    LaunchedEffect(texturesUploaded, state.portalPlayToken) {
        if (!texturesUploaded) return@LaunchedEffect
        if (!controller.state.value.autoExpandActive) return@LaunchedEffect

        controller.applyExpansionProgress(0.0f)
        delay(1_300L)

        val steps = 65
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
            sceneHolder.updateDynamicParams(vistaScaleX, vistaScaleY, mistScaleX, mistScaleY, state.mistRimAlpha)
        },
        update = { _, _ ->
            preparedTextures?.let {
                sceneHolder.applyTextures(it)
                if (sceneHolder.appliedTextureKey != null && !texturesUploaded) {
                    texturesUploaded = true
                }
            }
            sceneHolder.updateDynamicParams(vistaScaleX, vistaScaleY, mistScaleX, mistScaleY, state.mistRimAlpha)
        }
    )
}

private fun MeshData.toMeshResource(flipV: Boolean, yOffset: Float = 0f): MeshResource {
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
        val y = positions[i * 3 + 1] + yOffset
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

    return PreparedPortalTextures(
        key = key,
        portalSky = portalSky,
        mistRim = mistRim,
        alpenglowHalo = halo,
        heroMountain = hero,
        haloOpacity = haloAlpha,
        heroOpacity = heroAlpha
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

    // 5. Soft flank & short bottom-lip alpha-to-passthrough feathering so summit & 92% of meadow
    //    stay razor-sharp while outer edges melt seamlessly into the feathered sky & real room floor.
    val edgeFeatherPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
        xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
    }
    canvas.drawBitmap(heroMountainFeatherMaskBmp, null, fullRect, edgeFeatherPaint)

    return out
}

private fun smoothstep(edge0: Float, edge1: Float, x: Float): Float {
    val t = ((x - edge0) / (edge1 - edge0)).coerceIn(0f, 1f)
    return t * t * (3f - 2f * t)
}

/**
 * Cached 1024×1024 anisotropic superellipse alpha-to-passthrough feather mask for the 108m
 * `portal_feathered_sky_shell` (`88°` W × `-39°..+51°` H):
 * - Left/right (`±22° -> ±41°±wisp`): lush, organic cloud-feathered Portal edges into real walls.
 * - Top (`+32° -> +49.8°`): extended far above the summit (+8°..+17°) with gentle sky-to-ceiling feather.
 * - Bottom (`-32.2° -> -38.6°`): tight gentle bottom lip aligned with the meadow edge so no sky peeks under grass.
 */
private val portalSkyFeatherMaskBmp: Bitmap by lazy {
    val w = 1024
    val h = 1024
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val pixels = IntArray(w * h)
    for (y in 0 until h) {
        val vTopDown = y.toFloat() / (h - 1)
        val pitchDeg = 51.0f - vTopDown * 90.0f
        val nyTop = ((pitchDeg - 32.0f) / (49.8f - 32.0f)).coerceAtLeast(0f)
        val nyBot = ((-pitchDeg - 32.2f) / (38.6f - 32.2f)).coerceAtLeast(0f)
        val ny = max(nyTop, nyBot)
        val nyPow = ny.toDouble().pow(2.6)
        val pitchCentered = (pitchDeg - 6.0f) / 45.0f

        for (x in 0 until w) {
            val u = x.toFloat() / (w - 1)
            val yawDeg = (u - 0.5f) * 88.0f
            val angle = atan2(pitchCentered, yawDeg / 44.0f)
            val cosA = cos(angle)
            val sideWeight = cosA * cosA
            val wispDeg = (2.1f * sin(angle * 5f + 0.4f) + 1.1f * cos(angle * 9f - 0.8f)) * sideWeight
            val outerYaw = (41.0f + wispDeg).coerceIn(38.0f, 43.5f)
            val nx = ((abs(yawDeg) - 25.0f) / (outerYaw - 25.0f)).coerceAtLeast(0f)
            val edgeD = (nx.toDouble().pow(2.6) + nyPow).pow(1.0 / 2.6).toFloat()
            val alpha = 1f - smoothstep(0f, 1f, edgeD)
            pixels[y * w + x] = AndroidColor.argb((alpha * 255f).roundToInt().coerceIn(0, 255), 255, 255, 255)
        }
    }
    bmp.setPixels(pixels, 0, w, 0, 0, w, h)
    bmp
}

/**
 * Cached 768×768 flank & short bottom-lip feather mask for the 100m `hero_mountain_shell` (`78°×78°`):
 * - Left/right (`±26° -> ±38.6°`): dissolves mountain flanks gracefully into the feathered sky & room walls.
 * - Top: 0% attenuation so peaks and ridges stay 100% razor-sharp.
 * - Bottom (`-33.0° -> -38.6°`): keeps >92% of the mountain/grass/lake 100% sharp with a gentle 5.6° floor melt.
 */
private val heroMountainFeatherMaskBmp: Bitmap by lazy {
    val w = 768
    val h = 768
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val pixels = IntArray(w * h)
    for (y in 0 until h) {
        val vTopDown = y.toFloat() / (h - 1)
        val pitchDeg = 39.0f - vTopDown * 78.0f
        val nyBot = ((-pitchDeg - 33.0f) / (38.6f - 33.0f)).coerceAtLeast(0f)
        val nyPow = nyBot.toDouble().pow(2.6)

        for (x in 0 until w) {
            val u = x.toFloat() / (w - 1)
            val yawDeg = (u - 0.5f) * 78.0f
            val nx = ((abs(yawDeg) - 26.0f) / (38.6f - 26.0f)).coerceAtLeast(0f)
            val edgeD = (nx.toDouble().pow(2.6) + nyPow).pow(1.0 / 2.6).toFloat()
            val alpha = 1f - smoothstep(0f, 1f, edgeD)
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
 * Generates a 256×256 luminous cloud-mist rim framing the compact floating Portal doorway (`t = 0`),
 * with lush cloud glow on left/right doorway sides and delicate 28% whisper glow along top/bottom
 * before dissolving cleanly into the permanent alpha-to-passthrough feathered vista at `t = 1`.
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
            val vertWeight = abs(sin(angle)).toDouble().pow(1.12).toFloat()
            val bellPower = 1.45f + 1.10f * vertWeight
            val verticalAlpha = rawBell.pow(bellPower)
            val dirOpacity = 1.0f - 0.72f * vertWeight
            val wave1 = sin(u * 2.0 * PI * 5.0 + v * 1.4).toFloat()
            val wave2 = cos(u * 2.0 * PI * 9.0 - v * 2.6).toFloat()
            val cloudMix = (0.86f + 0.10f * wave1 + 0.06f * wave2).coerceIn(0.68f, 1.0f)
            val a = (verticalAlpha * dirOpacity * cloudMix * 238f).roundToInt().coerceIn(0, 255)
            pixels[y * w + x] = AndroidColor.argb(a, rCol, gCol, bCol)
        }
    }
    bmp.setPixels(pixels, 0, w, 0, 0, w, h)
    return bmp
}
