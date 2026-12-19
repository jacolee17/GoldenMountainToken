package com.jacolee.goldenmountain.spatial.spatial

import com.jacolee.goldenmountain.spatial.BuildConfig

/**
 * Optional Tier 2 VST color-field backend backed by PICO SpatialML (SecureMR).
 *
 * Design rationale (verified against PICO OS 6 docs & `picoxr/stylization-pipeline`):
 * - Standard Android Camera paths cannot access VST passthrough frames.
 * - `SpatialML` accesses rectified left-eye RGB frames (`RectifiedVstAccessOperator`) in
 *   Spatial mode (`"supported_modes": ["spatial"]`, e.g. 384x384 inside a Volumetric container).
 * - Keeping the low-frequency blurred color field inside SecureMR avoids exposing raw room pixels
 *   to app code and masks 1-2 frame pipeline latency & monocular parallax behind thick prism glass.
 * - PICO Emulator DOES NOT execute SpatialML workloads; this stub cleanly falls back to Tier 1.
 *
 * TODO(pico-sdk-verify): When building with `-PenableSpatialMlVst=true` on a physical PICO Space Pro,
 * wire `SpatialMLInstance` / `SpatialMLSession` (`com.pico.spatial.ml.securemr`) and request
 * `android.permission.CAMERA` + `com.picovr.permission.SPATIAL_DATA` at runtime, then load the
 * packaged pipeline with `session.loadPipelinePackageFromAssets("SpatialML/glass-color-field")`.
 */
class SpatialMLVstGlassPipeline {
    @Volatile
    private var running: Boolean = false

    fun isSupportedAndReady(): Boolean {
        return BuildConfig.ENABLE_SPATIAL_ML_VST
    }

    fun start(): Boolean {
        if (!BuildConfig.ENABLE_SPATIAL_ML_VST) {
            running = false
            return false
        }
        // TODO(pico-sdk-verify): Initialize SpatialMLInstance -> SpatialMLSession (384x384),
        // load schema-v2 pipeline package from assets, bind dynamic RGB texture to
        // `SceneGraphProperty.PBRMaterials[0].BaseColorTexture`, and submit chained frame tasks.
        running = true
        return true
    }

    fun stop() {
        if (!running) return
        // TODO(pico-sdk-verify): Release pending frame task, global tensors, and SpatialMLSession.
        running = false
    }

    fun isRunning(): Boolean = running
}
