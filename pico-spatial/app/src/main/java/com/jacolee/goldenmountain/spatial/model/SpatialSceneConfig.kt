package com.jacolee.goldenmountain.spatial.model

/**
 * Two-tier optical glass strategy designed around PICO OS 6's real VST boundaries:
 * - TIER1_SYSTEM_VIBRANT: Zero-permission 90Hz system frosted glass (`backgroundMaterial` + `Vibrant`),
 *   real-room VST-driven IBL in Stage, and `SceneCaptureComponent` -> `ShaderGraphMaterial` refraction.
 * - TIER2_SPATIALML_VST: Optional physical-device enhancement running `SpatialML` (SecureMR) on a
 *   384x384 rectified VST feed inside the privacy sandbox to supply a low-frequency room color field.
 */
enum class GlassTier(val zhLabel: String, val requiresPhysicalDevice: Boolean) {
    TIER1_SYSTEM_VIBRANT("系统毛玻璃 + 光学色散 (Tier 1)", requiresPhysicalDevice = false),
    TIER2_SPATIALML_VST("SpatialML VST 实景琉璃 (Tier 2)", requiresPhysicalDevice = true)
}

data class GlassOpticsParams(
    val tier: GlassTier = GlassTier.TIER1_SYSTEM_VIBRANT,
    /** Controls frosted haze / PBR roughness (0.04 clear crystal .. 0.55 heavy frosted). */
    val haze: Float = 0.20f,
    /** Controls Cauchy RGB prism dispersion offset inside ShaderGraphMaterial. */
    val dispersionStrength: Float = 0.35f,
    /** Dark obsidian tint base for Control-Center-style dark liquid glass. */
    val darkTint: Float = 0.28f,
    /** Beer-Lambert internal transmission transparency (0.38 = high transmission like Monet Prism). */
    val internalAlpha: Float = 0.42f
)

enum class PortalTransitionPhase {
    SHARED_SPACE_CARD,
    OPENING_STAGE,
    PORTAL_EXPANDING,
    FULL_IMMERSIVE_DOME,
    COLLAPSING
}

/**
 * Runtime state shared between Shared Space cards, the immersive Stage, and the floating HUD.
 */
data class PortalSceneState(
    val isVolumeOpen: Boolean = false,
    val isStageOpen: Boolean = false,
    val phase: PortalTransitionPhase = PortalTransitionPhase.SHARED_SPACE_CARD,
    /** 0f = initial mist bloom aperture, 1f = expanded 2.5D curved panorama vista. */
    val expansionProgress: Float = 0f,
    /** PICO OS 6 Stage Progressive immersion parameter: 0..100. */
    val stageImmersion: Int = 0,
    /** Feathered mist rim alpha multiplier driven during transition (0..1). */
    val mistRimAlpha: Float = 0f,
    /** Ambient wind audio fade level (0..1). */
    val ambientWindVolume: Float = 0f,
    val activePeak: FamousMountainPeak = FamousMountainPeak.MEILI,
    val activeStyle: MountainRenderStyle = MountainRenderStyle.MONET_PRISM,
    val activeWindow: PrimaryMetricWindow = PrimaryMetricWindow.ONE_WEEK,
    val quotaFraction: Float = 0.65f,
    /** Incremented on each immersive entry or manual replay to run the feathered mist-bloom opening. */
    val portalPlayToken: Int = 0,
    /** True while the automatic bloom animation owns expansionProgress; cleared on manual slider drag. */
    val autoExpandActive: Boolean = false,
    val glassOptics: GlassOpticsParams = GlassOpticsParams(),
    val spatialMlAvailable: Boolean = false,
    val spatialMlActive: Boolean = false
)

/**
 * Geometric specification for the 2.5D curved panorama / dome in Full Space Stage.
 * Placed at 30m distance (safely inside physical PICO Space Pro `swan` 50m camera farClip) for
 * relaxed ~0.12° optical-infinity stereo vergence with a refined 62.4°×62.4° (-20%) angular FOV
 * packing +25% higher micro-OLED PPD.
 */
data class DomeGeometrySpec(
    val radiusMeters: Float = 30.0f,
    val horizontalArcDegrees: Float = 62.4f,
    val verticalArcDegrees: Float = 62.4f,
    val radialSegments: Int = 48,
    val verticalSegments: Int = 24,
    /** Radial offsets (meters): foreground mist 28m, hero mountain 30m, reserve 32.5m, alpenglow halo 34m. */
    val layerOffsetsMeters: List<Float> = listOf(2.0f, 0.0f, -2.5f, -4.0f),
    val portalApertureWidthMeters: Float = 1.24f,
    val portalApertureHeightMeters: Float = 2.15f,
    val mistRingInnerRatio: Float = 0.82f,
    val mistRingOuterRatio: Float = 1.48f
)
