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
import kotlinx.coroutines.withContext
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sin

private const val TAG = "PortalStage"
private const val EYE_HEIGHT_METERS = 1.55f
private const val PORTAL_Z_METERS = -2.20f
private const val MIST_RIM_Z_OFFSET = 0.018f
private const val SKY_DOME_RADIUS_METERS = 14.0f
// Keep false to match CurvedDomeGeometry's bottom-up UV; flip to true if textures render vertically inverted on device.
private const val FLIP_MOUNTAIN_UV_V = false

private data class PreparedLayerBitmaps(
    val key: String,
    val sky: Bitmap,
    val mist: Bitmap,
    val voidLayer: Bitmap?,
    val baseLayer: Bitmap?,
    val litLayer: Bitmap?,
    val ridgeLayer: Bitmap?,
    val litOpacity: Float,
    val baseOpacity: Float,
    val ridgeOpacity: Float,
    val voidOpacity: Float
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
 * Implements proper teardown via [close] so container exit never leaks native resources.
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
    val voidShellEntity = Entity().apply { setName("mountain_layer_void") }
    val baseShellEntity = Entity().apply { setName("mountain_layer_base") }
    val litShellEntity = Entity().apply { setName("mountain_layer_lit") }
    val ridgeShellEntity = Entity().apply { setName("mountain_layer_ridge") }

    private val ownedMeshes = mutableListOf<MeshResource>()
    private val ownedMaterials = mutableListOf<UnlitMaterial>()
    private var portalMaterial: PortalMaterial? = null

    private var skyTexture: TextureResource? = null
    private var mistTexture: TextureResource? = null
    private var voidTexture: TextureResource? = null
    private var baseTexture: TextureResource? = null
    private var litTexture: TextureResource? = null
    private var ridgeTexture: TextureResource? = null

    var skyMaterial: UnlitMaterial? = null
    var mistMaterial: UnlitMaterial? = null
    var voidMaterial: UnlitMaterial? = null
    var baseMaterial: UnlitMaterial? = null
    var litMaterial: UnlitMaterial? = null
    var ridgeMaterial: UnlitMaterial? = null

    fun setup(controller: PortalSceneController, initialPrepared: PreparedLayerBitmaps?) {
        if (initialized || closed) return
        initialized = true

        runCatching {
            val drawGroup = DrawOrderGroup.create()

            // 1. Portal World root holding the 360 sky dome + 4 curved depth-staggered mountain shells
            portalWorldEntity.components.set(PortalWorldComponent())
            sceneRoot.addChild(portalWorldEntity)

            // 2. 360° starlit sky dome (inside-out sphere centered at eye height)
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
                setBaseColor(Color4(0.08f, 0.14f, 0.28f, 1f))
                ownedMaterials.add(this)
            }
            skyMaterial = sMat
            skyDomeEntity.components.set(ModelComponent(skyMesh, sMat))
            skyDomeEntity.components.set(DrawOrderGroupComponent(drawGroup, 10))
            skyDomeEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, EYE_HEIGHT_METERS, 0f))
            }
            portalWorldEntity.addChild(skyDomeEntity)

            // 3. Four depth-staggered 2.5D curved mountain shells (ridge=0, lit=1, base=2, void=3)
            val shells = controller.domeLayerMeshes
            val shellSpecs = listOf(
                Triple(voidShellEntity, shells.getOrNull(3), 8),
                Triple(baseShellEntity, shells.getOrNull(2), 6),
                Triple(litShellEntity, shells.getOrNull(1), 4),
                Triple(ridgeShellEntity, shells.getOrNull(0), 2)
            )

            shellSpecs.forEachIndexed { idx, (entity, meshData, drawOrder) ->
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
                    setOpacity(0f) // Revealed as soon as textures upload
                    setBaseColor(Color4(1f, 1f, 1f, 1f))
                    ownedMaterials.add(this)
                }
                when (idx) {
                    0 -> voidMaterial = mat
                    1 -> baseMaterial = mat
                    2 -> litMaterial = mat
                    3 -> ridgeMaterial = mat
                }
                entity.components.set(ModelComponent(mesh, mat))
                entity.components.set(DrawOrderGroupComponent(drawGroup, drawOrder))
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
                PortalComponent().apply {
                    setTargetEntity(portalWorldEntity)
                    setEnable(true)
                    setDoubleSide(true)
                    setAllowClipping(true)
                    setAllowEntityCrossing(true)
                }
            )
            portalApertureEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, EYE_HEIGHT_METERS, PORTAL_Z_METERS))
            }
            sceneRoot.addChild(portalApertureEntity)

            // 5. Feathered mist annulus slightly in front of the portal aperture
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
            mistMaterial = mMat
            mistRimEntity.components.set(ModelComponent(mistMesh, mMat))
            mistRimEntity.components.set(DrawOrderGroupComponent(drawGroup, 1))
            mistRimEntity.components[TransformComponent::class.java]?.apply {
                setPosition(Vector3(0f, EYE_HEIGHT_METERS, PORTAL_Z_METERS + MIST_RIM_Z_OFFSET))
            }
            sceneRoot.addChild(mistRimEntity)

            Log.i(
                TAG,
                "PortalStage initialized: meshes=${ownedMeshes.size}, shells=${shells.size}, apertureZ=$PORTAL_Z_METERS"
            )
            if (initialPrepared != null) {
                applyTextures(initialPrepared)
            }
        }.onFailure { err ->
            Log.e(TAG, "Failed to initialize PortalStage scene", err)
        }
    }

    fun applyTextures(prepared: PreparedLayerBitmaps) {
        if (!initialized || closed || appliedTextureKey == prepared.key) return
        appliedTextureKey = prepared.key

        runCatching {
            skyTexture = replaceTexture(skyMaterial, skyTexture, prepared.sky, opacity = 1f)
            mistTexture = replaceTexture(mistMaterial, mistTexture, prepared.mist, opacity = mistCurrentAlpha)
            voidTexture = replaceTexture(voidMaterial, voidTexture, prepared.voidLayer, opacity = prepared.voidOpacity)
            baseTexture = replaceTexture(baseMaterial, baseTexture, prepared.baseLayer, opacity = prepared.baseOpacity)
            litTexture = replaceTexture(litMaterial, litTexture, prepared.litLayer, opacity = prepared.litOpacity)
            ridgeTexture = replaceTexture(ridgeMaterial, ridgeTexture, prepared.ridgeLayer, opacity = prepared.ridgeOpacity)
            Log.i(TAG, "Applied textures key=${prepared.key}")
        }.onFailure { err ->
            Log.e(TAG, "Failed to upload portal textures for key=${prepared.key}", err)
        }
    }

    private var mistCurrentAlpha = 0.9f

    fun updateDynamicParams(portalScale: Float, mistRimAlpha: Float) {
        if (!initialized || closed) return
        val clampedScale = portalScale.coerceAtLeast(0.5f)
        val scaleVec = Vector3(clampedScale, clampedScale, 1f)
        portalApertureEntity.components.get<TransformComponent>()?.scaleVector = scaleVec
        mistRimEntity.components.get<TransformComponent>()?.scaleVector = scaleVec

        mistCurrentAlpha = mistRimAlpha.coerceIn(0f, 1f)
        mistMaterial?.setOpacity(mistCurrentAlpha)
        mistRimEntity.enabled = mistCurrentAlpha > 0.01f
    }

    private fun replaceTexture(
        material: UnlitMaterial?,
        previous: TextureResource?,
        bitmap: Bitmap?,
        opacity: Float
    ): TextureResource? {
        if (material == null) return previous
        if (bitmap == null) {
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
            listOf(skyTexture, mistTexture, voidTexture, baseTexture, litTexture, ridgeTexture).forEach {
                it?.close()
            }
            skyTexture = null
            mistTexture = null
            voidTexture = null
            baseTexture = null
            litTexture = null
            ridgeTexture = null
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
 * 2. `mountain_portal_world`: `PortalWorldComponent` root holding a 360° starlit twilight/dawn sky dome
 *    plus 4 depth-staggered 2.5D curved mountain shells generated by [CurvedDomeGeometry].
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
    var preparedBitmaps by remember { mutableStateOf<PreparedLayerBitmaps?>(null) }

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

            composePortalBitmaps(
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
        preparedBitmaps = next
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
            sceneHolder.setup(controller, preparedBitmaps)
            sceneHolder.updateDynamicParams(portalScale, state.mistRimAlpha)
        },
        update = { _, _ ->
            preparedBitmaps?.let { sceneHolder.applyTextures(it) }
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
        indices = this.indices.toList(),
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

private fun composePortalBitmaps(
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
): PreparedLayerBitmaps {
    val sky = renderSkyDomeBitmap(style, peak.isPinkAlpenglow, quotaFraction)
    val mist = renderMistRimBitmap(peak.isPinkAlpenglow)

    val mirror = peak.mirrorLakeMetrics
    val warmStops = buildAlpenglowMaskStops(
        fraction = quotaFraction.toDouble(),
        effectivePeakTop = peak.peakTopNormalized,
        isMirrorLake = mirror != null,
        shoreNorm = mirror?.shoreNorm ?: 0.654,
        snowBaseNorm = mirror?.snowBaseNorm ?: peak.foregroundSnowBaseNorm,
        reflBottomNorm = mirror?.reflBottomNorm,
        inverted = false
    )
    val unlitStops = buildAlpenglowMaskStops(
        fraction = quotaFraction.toDouble(),
        effectivePeakTop = peak.peakTopNormalized,
        isMirrorLake = mirror != null,
        shoreNorm = mirror?.shoreNorm ?: 0.654,
        snowBaseNorm = mirror?.snowBaseNorm ?: peak.foregroundSnowBaseNorm,
        reflBottomNorm = mirror?.reflBottomNorm,
        inverted = true
    )

    return when (style) {
        MountainRenderStyle.CINEMATIC_PHOTO -> {
            val coldVis = (quotaFraction / 0.14f).coerceIn(0f, 1f)
            val litMasked = if (quotaFraction > 0.005f) goldenBmp?.let { applyVerticalAlphaMask(it, warmStops) } else null
            val rimAlpha = if (quotaFraction < 0.85f) ((0.85f - quotaFraction) / 0.85f) * 0.72f else 0f
            val ridgeMasked = if (rimAlpha > 0.01f) ridgeBmp?.let { applyVerticalAlphaMask(it, unlitStops) } else null
            PreparedLayerBitmaps(
                key = key,
                sky = sky,
                mist = mist,
                voidLayer = voidBmp,
                baseLayer = if (coldVis > 0.01f) coldBmp else null,
                litLayer = litMasked,
                ridgeLayer = ridgeMasked,
                voidOpacity = 1f,
                baseOpacity = coldVis,
                litOpacity = if (litMasked != null) 1f else 0f,
                ridgeOpacity = rimAlpha
            )
        }

        MountainRenderStyle.LIQUID_GLASS -> {
            val litMasked = if (quotaFraction > 0.005f) goldenBmp?.let { applyVerticalAlphaMask(it, warmStops) } else null
            PreparedLayerBitmaps(
                key = key,
                sky = sky,
                mist = mist,
                voidLayer = frostBodyBmp ?: voidBmp,
                baseLayer = null,
                litLayer = litMasked,
                ridgeLayer = ridgeBmp,
                voidOpacity = 0.42f,
                baseOpacity = 0f,
                litOpacity = if (litMasked != null) 0.58f else 0f,
                ridgeOpacity = 0.86f
            )
        }

        else -> {
            // Painterly/woodblock styles (B/D/E/F/G/H): pair with twilight copy of the SAME artwork PNG!
            val litAlpha = when (style) {
                MountainRenderStyle.MONET_PRISM -> 0.86f
                MountainRenderStyle.EASTERN_SHANSHUI -> 0.92f
                else -> 1f
            }
            val litMasked = if (quotaFraction > 0.005f) artworkBmp?.let { applyVerticalAlphaMask(it, warmStops) } else null
            val ridgeMasked = if (style.usesOpticalGlass) ridgeBmp?.let { applyVerticalAlphaMask(it, unlitStops) } else null
            PreparedLayerBitmaps(
                key = key,
                sky = sky,
                mist = mist,
                voidLayer = null,
                baseLayer = twilightBaseBmp ?: artworkBmp,
                litLayer = litMasked,
                ridgeLayer = ridgeMasked,
                voidOpacity = 0f,
                baseOpacity = 0.92f * litAlpha,
                litOpacity = if (litMasked != null) litAlpha else 0f,
                ridgeOpacity = if (ridgeMasked != null) 0.34f else 0f
            )
        }
    }
}

private fun applyVerticalAlphaMask(
    source: Bitmap,
    stops: Array<Pair<Float, androidx.compose.ui.graphics.Color>>
): Bitmap {
    val w = source.width
    val h = source.height
    val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(out)
    val sat = 1.22f
    val invSat = 1f - sat
    val rW = 0.213f * invSat
    val gW = 0.715f * invSat
    val bW = 0.072f * invSat
    val c = 1.07f
    val t = -128f * (c - 1f) + 3f
    val vividPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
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
    canvas.drawBitmap(source, 0f, 0f, vividPaint)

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
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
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
    val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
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
 * Generates an opaque 360° equirectangular alpine sky dome matching macOS sky palettes,
 * enriched with high-altitude stars and a gentle solar horizon glow behind the mountain.
 */
private fun renderSkyDomeBitmap(
    style: MountainRenderStyle,
    isPinkAlpenglow: Boolean,
    daylight: Float
): Bitmap {
    val w = 1024
    val h = 512
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bmp)
    val (topColor, midColor, horizonColor) = macOsSkyStops(style, isPinkAlpenglow, daylight)

    // Force opaque sky inside the 360° VR sphere so the dome reads richly instead of fading to black.
    val top = topColor.copy(alpha = 1f).toArgb()
    val mid = midColor.copy(alpha = 1f).toArgb()
    val horizon = horizonColor.copy(alpha = 1f).toArgb()
    val nadir = AndroidColor.rgb(
        (AndroidColor.red(top) * 0.45f).toInt(),
        (AndroidColor.green(top) * 0.45f).toInt(),
        (AndroidColor.blue(top) * 0.52f).toInt()
    )

    val skyPaint = Paint().apply {
        shader = LinearGradient(
            0f, 0f, 0f, h.toFloat(),
            intArrayOf(top, mid, horizon, nadir),
            floatArrayOf(0.0f, 0.34f, 0.56f, 1.0f),
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), skyPaint)

    // Soft atmospheric dawn corona glow
    val glowColor = if (isPinkAlpenglow) AndroidColor.rgb(255, 168, 198) else AndroidColor.rgb(255, 208, 134)
    val coronaAlpha = (45 + (daylight * 85f)).toInt().coerceIn(0, 140)
    val coronaPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        shader = RadialGradient(
            w * 0.5f, h * 0.46f, w * 0.22f,
            intArrayOf(
                AndroidColor.argb(coronaAlpha, AndroidColor.red(glowColor), AndroidColor.green(glowColor), AndroidColor.blue(glowColor)),
                AndroidColor.argb(0, AndroidColor.red(glowColor), AndroidColor.green(glowColor), AndroidColor.blue(glowColor))
            ),
            null,
            Shader.TileMode.CLAMP
        )
    }
    canvas.drawCircle(w * 0.5f, h * 0.46f, w * 0.22f, coronaPaint)

    // Crisp deterministic alpine starfield across upper hemisphere (fades gently at bright dawn)
    val starVisibility = (1.0f - daylight * 0.62f).coerceIn(0.28f, 1.0f)
    val starPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    var seed = 0x5F3759DF
    fun nextRand(): Float {
        seed = seed * 1664525 + 1013904223
        return ((seed ushr 8) and 0xFFFFFF) / 16777215f
    }
    for (i in 0 until 240) {
        val sx = nextRand() * w
        val sy = nextRand() * h * 0.44f
        val r = 0.8f + nextRand() * 1.9f
        val alpha = ((0.35f + nextRand() * 0.65f) * starVisibility * 255f).toInt().coerceIn(0, 255)
        starPaint.color = AndroidColor.argb(alpha, 240, 245, 255)
        canvas.drawCircle(sx, sy, r, starPaint)
    }
    return bmp
}

/**
 * Generates a smooth cloud-feathered annulus strip (`v=0` inner aperture edge -> `v=1` outer mist edge)
 * with subtle organic harmonic ripple around `u` so the Portal dissolves into warm alpine haze.
 */
private fun renderMistRimBitmap(isPinkAlpenglow: Boolean): Bitmap {
    val w = 128
    val h = 128
    val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
    val pixels = IntArray(w * h)
    val rCol = 255
    val gCol = if (isPinkAlpenglow) 202 else 224
    val bCol = if (isPinkAlpenglow) 216 else 182

    for (y in 0 until h) {
        val v = y.toFloat() / (h - 1)
        // Smooth bell curve peaking around v = 0.42 (just outside the portal aperture)
        val rawBell = when {
            v < 0.42f -> sin((v / 0.42f) * (PI * 0.5)).toFloat()
            else -> sin(((1f - v) / 0.58f) * (PI * 0.5)).toFloat()
        }
        val verticalAlpha = rawBell * rawBell
        for (x in 0 until w) {
            val u = x.toFloat() / w
            val wave = 0.84f + 0.16f * sin(u * 2.0 * PI * 5.0).toFloat() *
                cos(u * 2.0 * PI * 3.0 + v * 2.2).toFloat()
            val a = (verticalAlpha * wave * 235f).toInt().coerceIn(0, 255)
            pixels[y * w + x] = AndroidColor.argb(a, rCol, gCol, bCol)
        }
    }
    bmp.setPixels(pixels, 0, w, 0, 0, w, h)
    return bmp
}
