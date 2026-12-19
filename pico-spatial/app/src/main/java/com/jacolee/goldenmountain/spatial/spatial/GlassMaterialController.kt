package com.jacolee.goldenmountain.spatial.spatial

import com.jacolee.goldenmountain.spatial.model.GlassOpticsParams
import com.jacolee.goldenmountain.spatial.model.GlassTier
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle

/**
 * Coordinates the two-tier optical glass strategy:
 *
 * - **Tier 1 (Default, zero permission, Emulator + Device)**:
 *   - 2D/UI glass shell uses PICO OS 6 `Modifier.backgroundMaterial(...)` + `Vibrant` for real-time
 *     system-composited frosted VST behind cards (matching macOS `NSGlassEffectView`).
 *   - 3D mountain `C 玻璃` / `H 琉璃莫奈` uses `ShaderGraphMaterial` (`PrismMonetGlass` in
 *     `:editor-asset`) sampling `SceneCaptureComponent` / `RenderTexture` for crisp zero-lag
 *     micro-lens refraction and Cauchy RGB dispersion, while Stage `Mixed`/`Progressive` drives IBL
 *     reflections from the real room VST automatically.
 *
 * - **Tier 2 (Optional physical-device enhancement)**:
 *   - Activates [SpatialMLVstGlassPipeline] to feed a low-frequency blurred 384x384 VST room color
 *     field (kept inside the SecureMR sandbox) into Beer-Lambert glass transmission.
 */
class GlassMaterialController(
    private val spatialMlPipeline: SpatialMLVstGlassPipeline = SpatialMLVstGlassPipeline()
) {
    fun resolveEffectiveTier(requested: GlassTier): GlassTier {
        return if (requested == GlassTier.TIER2_SPATIALML_VST && spatialMlPipeline.isSupportedAndReady()) {
            GlassTier.TIER2_SPATIALML_VST
        } else {
            GlassTier.TIER1_SYSTEM_VIBRANT
        }
    }

    fun recommendedParamsFor(style: MountainRenderStyle, current: GlassOpticsParams): GlassOpticsParams {
        return when (style) {
            MountainRenderStyle.LIQUID_GLASS -> current.copy(
                haze = 0.24f,
                dispersionStrength = 0.42f,
                darkTint = 0.34f,
                internalAlpha = 0.44f
            )
            MountainRenderStyle.MONET_PRISM -> current.copy(
                haze = 0.10f,
                dispersionStrength = 0.62f,
                darkTint = 0.14f,
                internalAlpha = 0.38f
            )
            MountainRenderStyle.EASTERN_SHANSHUI -> current.copy(
                haze = 0.30f,
                dispersionStrength = 0.18f,
                darkTint = 0.18f,
                internalAlpha = 0.56f
            )
            else -> current.copy(
                haze = 0.18f,
                dispersionStrength = 0.12f,
                darkTint = 0.22f,
                internalAlpha = 0.72f
            )
        }
    }

    /**
     * Parameters pushed to the Spatial Editor `PrismMonetGlass` `ShaderGraphMaterial` once
     * `skipEditorAsset=false` is enabled on macOS.
     */
    fun shaderUniformSnapshot(params: GlassOpticsParams): Map<String, Float> {
        val effectiveTier = resolveEffectiveTier(params.tier)
        return mapOf(
            "Roughness" to params.haze.coerceIn(0.04f, 0.55f),
            "CauchyDispersion" to params.dispersionStrength.coerceIn(0f, 1f),
            "DarkBaseTint" to params.darkTint.coerceIn(0f, 0.85f),
            "InternalAlpha" to params.internalAlpha.coerceIn(0.25f, 1f),
            "VstColorFieldMix" to if (effectiveTier == GlassTier.TIER2_SPATIALML_VST) 0.55f else 0.0f
        )
    }

    fun startTier2IfEnabled(requested: GlassTier): Boolean {
        if (requested != GlassTier.TIER2_SPATIALML_VST) {
            spatialMlPipeline.stop()
            return false
        }
        return spatialMlPipeline.start()
    }

    fun release() {
        spatialMlPipeline.stop()
    }
}
