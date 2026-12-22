package com.jacolee.goldenmountain.spatial.ui

import android.graphics.RuntimeShader
import androidx.compose.ui.graphics.Color

/**
 * Hardware-accelerated Android API 35 AGSL (`RuntimeShader`) optical shaders matching macOS
 * `GoldenMountainToken` (`Sources/MountainViews.swift`) on PICO Space Pro micro-OLED panels:
 * 1. [ALPINE_SKY_AGSL]: 3-stop smoothstep alpine sky + horizon scatter + solar/lunar corona +
 *    Interleaved Gradient Noise (IGN) sub-LSB dithering (zero 8-bit sky banding).
 * 2. [LIQUID_GLASS_RIM_AGSL]: Density-aware analytical SDF macOS hairline rim (`~0.95dp` on
 *    standard styles, refined `1.1dp` chamfer + subtle corner Cauchy prism on optical glass
 *    styles — zero thick milky glow band).
 */
object MountainOpticalShaders {

    private const val ALPINE_SKY_AGSL = """
        uniform float2 uRes;
        uniform float4 uTop;
        uniform float4 uMid;
        uniform float4 uHorizon;
        uniform float4 uAuraColor;
        uniform float uAuraStrength;
        uniform float uNightMilkyWay;

        float ignDither(float2 p) {
            return fract(52.9829189 * fract(dot(p, float2(0.06711056, 0.00583715)))) - 0.5;
        }

        half4 main(float2 fragCoord) {
            float2 uv = fragCoord / max(uRes, float2(1.0));
            float y = clamp(uv.y, 0.0, 1.0);

            float t1 = smoothstep(0.0, 0.54, y);
            float t2 = smoothstep(0.46, 0.96, y);
            float4 sky = mix(uTop, uMid, t1);
            sky = mix(sky, uHorizon, t2);

            // Soft horizon atmospheric scatter & solar/lunar summit corona
            float2 auraCenter = float2(0.50, 0.56);
            float2 aspect = float2(uRes.x / max(uRes.y, 1.0), 1.0);
            float dAura = length((uv - auraCenter) * aspect);
            float auraFalloff = exp(-dAura * dAura * 5.2) * uAuraStrength;
            sky.rgb = 1.0 - (1.0 - sky.rgb) * (1.0 - clamp(uAuraColor.rgb * auraFalloff, 0.0, 0.92));

            // Deep-indigo Milky Way night band in upper sky when quota is low
            if (uNightMilkyWay > 0.01) {
                float2 mwP = (uv - float2(0.52, 0.24)) * float2(1.3, 2.2);
                float mw = exp(-dot(mwP, mwP) * 3.8) * uNightMilkyWay;
                sky.rgb += float3(0.28, 0.42, 0.72) * mw;
            }

            // Sub-LSB IGN dither eliminates visible 8-bit banding on micro-OLED headsets
            float dither = ignDither(fragCoord) / 255.0;
            float3 rgb = clamp(sky.rgb + dither, 0.0, 1.0);
            float a = clamp(sky.a, 0.0, 1.0);
            return half4(rgb * a, a);
        }
    """

    private const val LIQUID_GLASS_RIM_AGSL = """
        uniform float2 uRes;
        uniform float uCornerRadius;
        uniform float uDensity;
        uniform float uGlassMode;
        uniform float uPhase;
        uniform float4 uAccent;

        float sdRoundBox(float2 p, float2 b, float r) {
            float2 q = abs(p) - b + float2(r);
            return length(max(q, float2(0.0))) + min(max(q.x, q.y), 0.0) - r;
        }

        half4 main(float2 fragCoord) {
            float2 halfSize = uRes * 0.5;
            float2 p = fragCoord - halfSize;
            float r = min(uCornerRadius, min(halfSize.x, halfSize.y) - 1.0);
            float sd = sdRoundBox(p, halfSize - float2(0.5), r);
            if (sd > 0.75) {
                return half4(0.0);
            }

            // Convert inward distance into exact dp so rim stays razor-thin like macOS 0.95pt hairline
            float distDp = max(0.0, -sd) / max(uDensity, 1.0);
            if (distDp > 6.0) {
                return half4(0.0);
            }

            float2 nUv = fragCoord / max(uRes, float2(1.0));
            float diag = clamp(1.0 - (nUv.x * 0.65 + nUv.y * 0.75), 0.0, 1.0);
            float lowerWarm = clamp((nUv.x * 0.50 + nUv.y * 0.85) - 0.58, 0.0, 1.0);

            // Standard styles: exact macOS 0.95dp hairline (`0.05..0.24` alpha, zero wide glow)
            // Optical glass styles: crisp 1.1dp chamfer + restrained 2.8dp Cauchy corner prism
            float hairlineW = mix(0.85, 1.10, uGlassMode);
            float hairline = smoothstep(hairlineW, 0.0, distDp);

            float causticWall = exp(-pow((distDp - 2.3) / 0.85, 2.0)) * uGlassMode * 0.14;
            float sweepPos = 0.26 + 0.12 * sin(uPhase * 0.45);
            float sweep = exp(-pow((nUv.x + nUv.y * 0.55) - sweepPos, 2.0) * 22.0) * uGlassMode * 0.12;

            float3 coolEdge = float3(0.92, 0.97, 1.00);
            float3 warmEdge = mix(float3(1.00, 0.90, 0.72), uAccent.rgb, 0.45);
            float3 rimColor = mix(coolEdge, warmEdge, lowerWarm * 0.75);

            float stdAlpha = hairline * (0.05 + 0.20 * diag + 0.06 * lowerWarm);
            float glassAlpha = hairline * (0.10 + 0.28 * diag + 0.12 * lowerWarm)
                + causticWall * (0.35 + 0.65 * diag + sweep);
            float finalA = clamp(mix(stdAlpha, glassAlpha, uGlassMode), 0.0, 0.44);

            return half4(rimColor * finalA, finalA);
        }
    """

    fun createAlpineSkyShader(
        widthPx: Float,
        heightPx: Float,
        top: Color,
        mid: Color,
        horizon: Color,
        auraColor: Color,
        auraStrength: Float,
        nightMilkyWay: Float
    ): RuntimeShader? = runCatching {
        RuntimeShader(ALPINE_SKY_AGSL).apply {
            setFloatUniform("uRes", widthPx.coerceAtLeast(1f), heightPx.coerceAtLeast(1f))
            setFloatUniform("uTop", top.red, top.green, top.blue, top.alpha)
            setFloatUniform("uMid", mid.red, mid.green, mid.blue, mid.alpha)
            setFloatUniform("uHorizon", horizon.red, horizon.green, horizon.blue, horizon.alpha)
            setFloatUniform("uAuraColor", auraColor.red, auraColor.green, auraColor.blue, 1f)
            setFloatUniform("uAuraStrength", auraStrength.coerceIn(0f, 1f))
            setFloatUniform("uNightMilkyWay", nightMilkyWay.coerceIn(0f, 1f))
        }
    }.getOrNull()

    fun createLiquidGlassRimShader(
        widthPx: Float,
        heightPx: Float,
        cornerRadiusPx: Float,
        densityPx: Float,
        glassMode: Float,
        phase: Float,
        accentColor: Color
    ): RuntimeShader? = runCatching {
        RuntimeShader(LIQUID_GLASS_RIM_AGSL).apply {
            setFloatUniform("uRes", widthPx.coerceAtLeast(1f), heightPx.coerceAtLeast(1f))
            setFloatUniform("uCornerRadius", cornerRadiusPx.coerceAtLeast(1f))
            setFloatUniform("uDensity", densityPx.coerceAtLeast(1f))
            setFloatUniform("uGlassMode", glassMode.coerceIn(0f, 1f))
            setFloatUniform("uPhase", phase)
            setFloatUniform("uAccent", accentColor.red, accentColor.green, accentColor.blue, 1f)
        }
    }.getOrNull()
}
