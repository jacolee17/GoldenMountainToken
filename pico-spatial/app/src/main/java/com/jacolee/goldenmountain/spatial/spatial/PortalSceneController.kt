package com.jacolee.goldenmountain.spatial.spatial

import com.jacolee.goldenmountain.spatial.model.DomeGeometrySpec
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.GlassTier
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import com.jacolee.goldenmountain.spatial.model.PortalSceneState
import com.jacolee.goldenmountain.spatial.model.PortalTransitionPhase
import com.jacolee.goldenmountain.spatial.model.PrimaryMetricWindow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlin.math.roundToInt

/**
 * Orchestrates the Shared Space -> Full Space immersive expansion with a 6-plane 3D stereo depth
 * stack inside the feathered Portal (`115m` sky -> `106m` halo -> `103m` monumental Liquid Glass
 * typography -> `100m` mountain -> `54m` valley cloud wisps -> `8.5m` floating snow/sun-dust motes).
 */
class PortalSceneController(
    val domeSpec: DomeGeometrySpec = DomeGeometrySpec(),
    val glassController: GlassMaterialController = GlassMaterialController()
) {
    private val _state = MutableStateFlow(
        PortalSceneState(
            spatialMlAvailable = glassController.resolveEffectiveTier(GlassTier.TIER2_SPATIALML_VST) ==
                GlassTier.TIER2_SPATIALML_VST
        )
    )
    val state: StateFlow<PortalSceneState> = _state.asStateFlow()

    /** Precomputed pure-math meshes ready to upload via `RawMesh` / `MeshResource` in `SpatialView`. */
    val domeLayerMeshes: List<MeshData> = CurvedDomeGeometry.buildFourLayerMountainDome(domeSpec)
    val portalSkyShellMesh: MeshData = CurvedDomeGeometry.buildAsymmetricPanoramaShell(
        name = "portal_feathered_sky_shell",
        radiusMeters = domeSpec.radiusMeters + 8.0f,
        horizontalArcDegrees = 102.0f,
        minPitchDegrees = -39.0f,
        maxPitchDegrees = 55.0f,
        radialSegments = domeSpec.radialSegments,
        verticalSegments = domeSpec.verticalSegments
    )
    /** Mid-altitude alpine cloud wisps floating 14m in front of the 30m snow peak for stereo parallax. */
    val midgroundCloudShellMesh: MeshData = CurvedDomeGeometry.buildAsymmetricPanoramaShell(
        name = "midground_cloud_sea_shell",
        radiusMeters = 16.0f,
        horizontalArcDegrees = 82.0f,
        minPitchDegrees = -26.0f,
        maxPitchDegrees = 6.0f,
        radialSegments = 36,
        verticalSegments = 12
    )
    /** Monumental mountain-distance Liquid Glass hero typography (`1w · 56%`) suspended at 31.5m above the summit. */
    val heroTypographyShellMesh: MeshData = CurvedDomeGeometry.buildAsymmetricPanoramaShell(
        name = "hero_quota_typography_shell",
        radiusMeters = domeSpec.radiusMeters + 1.5f,
        horizontalArcDegrees = 62.0f,
        minPitchDegrees = 16.5f,
        maxPitchDegrees = 34.5f,
        radialSegments = 28,
        verticalSegments = 8
    )
    /** Delicate near-field alpine snow / golden sun-dust motes at 5.5m for foreground stereo depth. */
    val nearMotesShellMesh: MeshData = CurvedDomeGeometry.buildAsymmetricPanoramaShell(
        name = "near_atmosphere_motes_shell",
        radiusMeters = 5.5f,
        horizontalArcDegrees = 70.0f,
        minPitchDegrees = -24.0f,
        maxPitchDegrees = 38.0f,
        radialSegments = 28,
        verticalSegments = 16
    )
    val mistAnnulusMesh: MeshData = CurvedDomeGeometry.buildFeatheredMistAnnulus(
        innerWidthMeters = domeSpec.portalApertureWidthMeters,
        innerHeightMeters = domeSpec.portalApertureHeightMeters,
        outerScale = domeSpec.mistRingOuterRatio
    )
    val portalApertureMesh: MeshData = CurvedDomeGeometry.buildEllipticalPortalAperture(
        widthMeters = domeSpec.portalApertureWidthMeters,
        heightMeters = domeSpec.portalApertureHeightMeters
    )

    fun beginEnterSharedVolume(
        peak: FamousMountainPeak,
        style: MountainRenderStyle,
        window: PrimaryMetricWindow = _state.value.activeWindow,
        quotaFraction: Float = _state.value.quotaFraction
    ) {
        val nextGlass = glassController.recommendedParamsFor(style, _state.value.glassOptics)
        _state.update {
            it.copy(
                isVolumeOpen = true,
                activePeak = peak,
                activeStyle = style,
                activeWindow = window,
                quotaFraction = quotaFraction.coerceIn(0f, 1f),
                portalPlayToken = it.portalPlayToken + 1,
                autoExpandActive = true,
                glassOptics = nextGlass,
                expansionProgress = 0.0f,
                stageImmersion = 0,
                mistRimAlpha = 1.0f,
                ambientWindVolume = 0.15f
            )
        }
    }

    fun exitSharedVolume() {
        _state.update {
            it.copy(
                isVolumeOpen = false,
                autoExpandActive = false
            )
        }
    }

    fun beginEnterImmersive(
        peak: FamousMountainPeak,
        style: MountainRenderStyle,
        window: PrimaryMetricWindow = _state.value.activeWindow,
        quotaFraction: Float = _state.value.quotaFraction
    ) {
        val nextGlass = glassController.recommendedParamsFor(style, _state.value.glassOptics)
        _state.update {
            it.copy(
                isStageOpen = true,
                phase = PortalTransitionPhase.OPENING_STAGE,
                activePeak = peak,
                activeStyle = style,
                activeWindow = window,
                quotaFraction = quotaFraction.coerceIn(0f, 1f),
                portalPlayToken = it.portalPlayToken + 1,
                autoExpandActive = true,
                glassOptics = nextGlass,
                expansionProgress = 0.0f,
                stageImmersion = 0,
                mistRimAlpha = 1.0f,
                ambientWindVolume = 0.15f
            )
        }
    }

    /** Replays the feathered mist -> panoramic mountain bloom animation on demand. */
    fun replayPortalOpening() {
        _state.update {
            it.copy(
                phase = PortalTransitionPhase.OPENING_STAGE,
                portalPlayToken = it.portalPlayToken + 1,
                autoExpandActive = true,
                expansionProgress = 0.0f,
                stageImmersion = 0,
                mistRimAlpha = 1.0f,
                ambientWindVolume = 0.15f
            )
        }
    }

    /** Expands the Portal cleanly to the full 100m rounded-corner feathered panorama. */
    fun expandFullVista() {
        _state.update { it.copy(autoExpandActive = false) }
        applyExpansionProgress(1.0f)
    }

    fun updateMetricWindowAndQuota(window: PrimaryMetricWindow, fraction: Float) {
        val clamped = fraction.coerceIn(0f, 1f)
        _state.update { current ->
            if (current.activeWindow == window && kotlin.math.abs(current.quotaFraction - clamped) < 0.005f) {
                current
            } else {
                current.copy(activeWindow = window, quotaFraction = clamped)
            }
        }
    }

    fun updateQuotaFraction(fraction: Float) {
        val clamped = fraction.coerceIn(0f, 1f)
        _state.update { current ->
            if (kotlin.math.abs(current.quotaFraction - clamped) < 0.005f) current
            else current.copy(quotaFraction = clamped)
        }
    }

    /**
     * Updates transition curve from `t = 0f` (floating feathered elliptical Portal in the room)
     * to `t = 1f` (sweeping open Portal revealing the stationary 100m rounded-corner feathered vista).
     */
    fun applyExpansionProgress(rawProgress: Float) {
        val t = rawProgress.coerceIn(0f, 1f)
        // Smoothstep easing for cinematic aperture bloom
        val smooth = t * t * (3f - 2f * t)
        val immersion = (smooth * 100f).roundToInt().coerceIn(0, 100)
        // Keep doorway mist ring fully luminous while the Portal doorway opens, dissolving cleanly
        // once the aperture expands past peripheral vision into the permanent rounded-corner feather.
        val mistAlpha = if (t < 0.72f) {
            1.0f
        } else {
            ((1f - t) / 0.28f).coerceIn(0f, 1f)
        }
        val phase = when {
            t <= 0.01f -> PortalTransitionPhase.SHARED_SPACE_CARD
            t >= 0.99f -> PortalTransitionPhase.FULL_IMMERSIVE_DOME
            else -> PortalTransitionPhase.PORTAL_EXPANDING
        }

        _state.update {
            it.copy(
                phase = phase,
                expansionProgress = t,
                stageImmersion = immersion,
                mistRimAlpha = mistAlpha,
                ambientWindVolume = (0.15f + 0.75f * smooth).coerceIn(0f, 1f)
            )
        }
    }

    fun selectPeakAndStyle(peak: FamousMountainPeak, style: MountainRenderStyle) {
        val nextGlass = glassController.recommendedParamsFor(style, _state.value.glassOptics)
        _state.update {
            it.copy(activePeak = peak, activeStyle = style, glassOptics = nextGlass)
        }
    }

    fun setGlassTier(tier: GlassTier) {
        val activeTier2 = glassController.startTier2IfEnabled(tier)
        _state.update {
            it.copy(
                glassOptics = it.glassOptics.copy(tier = if (activeTier2) GlassTier.TIER2_SPATIALML_VST else GlassTier.TIER1_SYSTEM_VIBRANT),
                spatialMlActive = activeTier2
            )
        }
    }

    fun setStageImmersionManual(immersion: Int) {
        val clamped = immersion.coerceIn(0, 100)
        _state.update { it.copy(autoExpandActive = false) }
        applyExpansionProgress(clamped / 100f)
    }

    fun exitImmersive() {
        glassController.startTier2IfEnabled(GlassTier.TIER1_SYSTEM_VIBRANT)
        _state.update {
            it.copy(
                isStageOpen = false,
                phase = PortalTransitionPhase.SHARED_SPACE_CARD,
                autoExpandActive = false,
                expansionProgress = 0f,
                stageImmersion = 0,
                mistRimAlpha = 0f,
                ambientWindVolume = 0f,
                spatialMlActive = false
            )
        }
    }

    /**
     * Smoothly scales the elliptical Portal doorway + mist rim uniformly together from `1.0x` at `t = 0`
     * up to `13.0x` at `t = 1` over the stationary 100m mountain & rounded-corner feathered sky.
     */
    fun currentPortalScale(progress: Float): Float {
        val t = progress.coerceIn(0f, 1f)
        val smooth = t * t * (3f - 2f * t)
        return 1.0f + 2.2f * smooth + 9.8f * smooth * smooth
    }

    fun release() {
        glassController.release()
    }
}
