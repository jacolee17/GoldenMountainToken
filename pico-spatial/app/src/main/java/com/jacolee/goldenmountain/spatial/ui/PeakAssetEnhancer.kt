package com.jacolee.goldenmountain.spatial.ui

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color as AndroidColor
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.util.Log
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

private const val ENHANCER_TAG = "PeakAssetEnhancer"

/**
 * Unified PICO-side asset repair, anti-aliasing, multi-stage `2×`/`4×` upscaling, interior
 * luminance sharpening, and visionOS Spatial Photo blurred-perimeter synthesis:
 *
 * 1. **Repairs source mountain defects without touching root macOS `Resources/`**:
 *    - Fills internal transparent holes across all 11 peaks/styles (e.g. `yangmaiyong_ukiyoe`,
 *      `matterhorn_gongbi`/`inkwash`/`monet`, `chomolonzo_ukiyoe`).
 *    - Clips Matterhorn's jagged blue-grey side-ridge comb cutouts cleanly using
 *      `matterhorn_monet_prism`'s clean silhouette mask.
 *    - Shaves Yangmaiyong's vertical right-slope sky-cutout spikes and repairs its smeared
 *      far-left / far-right pixel-stretch bands with smooth mirrored alpine continuity.
 *    - Smooths 1-bit hard binary silhouette steps (`hardJumps`) into silky anti-aliased edges.
 * 2. **Crisp native resolution scaling**:
 *    - Widget mode: `1536×1536` (`2×` supersampled over 400×560dp micro-OLED card).
 *    - Expanded 3D mode: **`3072×3072` (`4×` native resolution of 768px assets)**.
 * 3. **visionOS Spatial Photo soft-blur edge transition**:
 *    - Keeps the central mountain/sky subject razor-sharp while softly crossfading the outer
 *      perimeter into Gaussian-blurred luminous atmosphere + smooth alpha-to-passthrough.
 */
object PeakAssetEnhancer {

    const val WIDGET_RENDER_SIZE = 1536
    const val EXPANDED_4X_SIZE = 3072

    /**
     * Loads and repairs a source asset PNG at its native source resolution (`768` or `800`),
     * applying Matterhorn clean-mask clipping, internal hole filling, spike shaving, Yangmaiyong
     * side-band repair, and silhouette anti-aliasing.
     */
    fun loadRepairedSource(
        context: Context,
        peak: FamousMountainPeak,
        suffix: String
    ): Bitmap? {
        // Matterhorn & Yangmaiyong source ridge PNGs have comb spikes / broken dotted slopes:
        // synthesize a silky unbroken ridge contour directly from their repaired golden silhouette.
        if (suffix == "ridge" && (peak == FamousMountainPeak.MATTERHORN || peak == FamousMountainPeak.YANGMAIYONG)) {
            val repairedGolden = loadRepairedSource(context, peak, "golden")
            if (repairedGolden != null) {
                val ridge = synthesizeCleanRidgeFromSilhouette(repairedGolden)
                if (!repairedGolden.isRecycled) repairedGolden.recycle()
                return ridge
            }
        }

        val raw = runCatching {
            context.assets.open(peak.assetPath(suffix)).use { BitmapFactory.decodeStream(it) }
        }.onFailure {
            Log.w(ENHANCER_TAG, "Missing asset ${peak.assetPath(suffix)}: ${it.message}")
        }.getOrNull() ?: return null

        val cleanRefMask: Bitmap? = if (
            peak == FamousMountainPeak.MATTERHORN &&
            suffix in listOf("golden", "cold", "void", "ridge")
        ) {
            runCatching {
                context.assets.open(peak.assetPath("monet_prism")).use { BitmapFactory.decodeStream(it) }
            }.getOrNull()
        } else {
            null
        }

        val repaired = repairSourceBitmap(peak, suffix, raw, cleanRefMask)
        if (cleanRefMask != null && !cleanRefMask.isRecycled) {
            cleanRefMask.recycle()
        }
        if (repaired !== raw && !raw.isRecycled) {
            raw.recycle()
        }
        return repaired
    }

    /**
     * Pure pixel-level silhouette repair routine (runs in `<5ms` on 768×768).
     */
    fun repairSourceBitmap(
        peak: FamousMountainPeak,
        suffix: String,
        source: Bitmap,
        cleanRefMask: Bitmap? = null
    ): Bitmap {
        val w = source.width
        val h = source.height
        val out = source.copy(Bitmap.Config.ARGB_8888, true)
        val isRidge = suffix == "ridge"

        // 1. Matterhorn photo layers: intersect with clean monet_prism silhouette to remove blue comb spikes
        if (cleanRefMask != null) {
            val cleanRefFilled = fillHolesOnly(cleanRefMask)
            val canvas = Canvas(out)
            val maskPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply {
                xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
            }
            canvas.drawBitmap(cleanRefFilled, null, RectF(0f, 0f, w.toFloat(), h.toFloat()), maskPaint)
            cleanRefFilled.recycle()
        }

        if (isRidge) {
            return out
        }

        val px = IntArray(w * h)
        out.getPixels(px, 0, w, 0, 0, w, h)

        // 2. Compute per-column top skyline y (first pixel with alpha >= 120)
        val topY = IntArray(w) { h }
        for (x in 0 until w) {
            for (y in 0 until h) {
                if (((px[y * w + x] ushr 24) and 0xFF) >= 120) {
                    topY[x] = y
                    break
                }
            }
        }

        // 3. Fill internal transparent holes below the true mountain skyline (fixes ukiyoe/gongbi/inkwash holes)
        for (x in 0 until w) {
            val ty = topY[x]
            if (ty >= h - 3) continue
            for (y in (ty + 2) until h) {
                val idx = y * w + x
                val a = (px[idx] ushr 24) and 0xFF
                if (a < 248) {
                    // Pick nearest opaque neighbor (above, left, right, below) to seamlessly bridge missing pixels
                    val fill = findNearestOpaque(px, w, h, x, y)
                    if (fill != 0) {
                        val r = (fill ushr 16) and 0xFF
                        val g = (fill ushr 8) and 0xFF
                        val b = fill and 0xFF
                        px[idx] = (0xFF shl 24) or (r shl 16) or (g shl 8) or b
                    }
                }
            }
        }

        // 4. Shave narrow vertical sky-cutout spikes & barcode combs using rolling median skyline
        val spikeRadius = if (peak == FamousMountainPeak.YANGMAIYONG || peak == FamousMountainPeak.MATTERHORN) 8 else 5
        val medY = IntArray(w)
        val windowBuf = IntArray(spikeRadius * 2 + 1)
        for (x in 0 until w) {
            var count = 0
            val x0 = max(0, x - spikeRadius)
            val x1 = min(w - 1, x + spikeRadius)
            for (xx in x0..x1) {
                windowBuf[count++] = topY[xx]
            }
            windowBuf.sort(0, count)
            medY[x] = windowBuf[count / 2]
        }

        for (x in 0 until w) {
            val ty = topY[x]
            val targetY = medY[x]
            if (ty < targetY - 2) {
                // Trim narrow vertical spike cleanly down to the smooth ridge envelope with a 2px feather
                for (y in max(0, ty - 1) until min(h, targetY + 2)) {
                    val idx = y * w + x
                    val c = px[idx]
                    val a = (c ushr 24) and 0xFF
                    if (a == 0) continue
                    val newA = when {
                        y < targetY -> 0
                        y == targetY -> (a * 0.45f).roundToInt()
                        else -> (a * 0.85f).roundToInt()
                    }.coerceIn(0, 255)
                    px[idx] = (newA shl 24) or (c and 0x00FFFFFF)
                }
                topY[x] = targetY
            }
        }

        // 5. Repair Yangmaiyong horizontally-stretched smear bands at far left & far right edges
        if (peak == FamousMountainPeak.YANGMAIYONG && suffix in listOf("golden", "cold", "void")) {
            val leftSeam = (w * 0.072f).roundToInt()
            val rightSeam = (w * 0.902f).roundToInt()
            for (y in 0 until h) {
                val row = y * w
                for (x in 0 until leftSeam) {
                    val srcX = (leftSeam + (leftSeam - x)).coerceIn(leftSeam, w - 1)
                    val t = smootherstep(0f, leftSeam.toFloat(), x.toFloat())
                    val blend = 0.5f * (1f - cos(t * PI.toFloat()))
                    px[row + x] = lerpArgb(px[row + srcX], px[row + x], blend * 0.35f)
                }
                for (x in rightSeam until w) {
                    val srcX = (rightSeam - (x - rightSeam)).coerceIn(0, rightSeam)
                    val t = smootherstep(rightSeam.toFloat(), (w - 1).toFloat(), x.toFloat())
                    val blend = 0.5f * (1f - cos(t * PI.toFloat()))
                    px[row + x] = lerpArgb(px[row + x], px[row + srcX], 0.65f + 0.35f * blend)
                }
            }
            // Refresh topY across the repaired flanks so step 6 anti-aliases them cleanly too
            for (x in 0 until w) {
                var ty = h
                for (y in 0 until h) {
                    if (((px[y * w + x] ushr 24) and 0xFF) >= 120) {
                        ty = y
                        break
                    }
                }
                topY[x] = ty
            }
        }

        // 6. Smooth 1-bit jagged silhouette boundaries strictly along ±2px around topY[x]
        val alphaCopy = IntArray(w * h) { (px[it] ushr 24) and 0xFF }
        for (x in 1 until w - 1) {
            val ty = topY[x]
            if (ty >= h - 2) continue
            val yStart = max(1, ty - 2)
            val yEnd = min(h - 2, ty + 2)
            for (y in yStart..yEnd) {
                val idx = y * w + x
                val aC = alphaCopy[idx]
                // Only soften hard transitions next to transparent sky
                val hasSkyNeighbor = alphaCopy[idx - 1] < 20 || alphaCopy[idx + 1] < 20 ||
                    alphaCopy[idx - w] < 20 || alphaCopy[idx + w] < 20
                if (!hasSkyNeighbor) continue
                val smoothA = (
                    aC * 4 +
                        alphaCopy[idx - 1] * 2 + alphaCopy[idx + 1] * 2 +
                        alphaCopy[idx - w] * 2 + alphaCopy[idx + w] * 2 +
                        alphaCopy[idx - w - 1] + alphaCopy[idx - w + 1] +
                        alphaCopy[idx + w - 1] + alphaCopy[idx + w + 1]
                    ) / 16
                val rgb = if (aC > 10) (px[idx] and 0x00FFFFFF) else (findNearestOpaque(px, w, h, x, y) and 0x00FFFFFF)
                px[idx] = (smoothA.coerceIn(0, 255) shl 24) or rgb
            }
        }

        out.setPixels(px, 0, w, 0, 0, w, h)
        return out
    }

    /**
     * Synthesizes a silky, unbroken anti-aliased alpine ridge contour from a repaired peak
     * silhouette (eliminating dotted slope gaps on Yangmaiyong and comb spikes on Matterhorn).
     */
    private fun synthesizeCleanRidgeFromSilhouette(repairedPeak: Bitmap): Bitmap {
        val w = repairedPeak.width
        val h = repairedPeak.height
        val px = IntArray(w * h)
        repairedPeak.getPixels(px, 0, w, 0, 0, w, h)

        val rawY = FloatArray(w) { h.toFloat() }
        for (x in 0 until w) {
            for (y in 0 until h) {
                if (((px[y * w + x] ushr 24) and 0xFF) >= 120) {
                    rawY[x] = y.toFloat()
                    break
                }
            }
        }

        // Light 5-tap binomial smooth so single-pixel staircase jaggies vanish
        val smoothY = FloatArray(w) { x ->
            val yM2 = rawY[max(0, x - 2)]
            val yM1 = rawY[max(0, x - 1)]
            val y0 = rawY[x]
            val yP1 = rawY[min(w - 1, x + 1)]
            val yP2 = rawY[min(w - 1, x + 2)]
            (yM2 + 4f * yM1 + 6f * y0 + 4f * yP1 + yP2) / 16f
        }

        val ridgeBmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(ridgeBmp)
        val path = Path()
        var started = false
        for (x in 0 until w) {
            val y = smoothY[x]
            if (y < h - 2f) {
                if (!started) {
                    path.moveTo(x.toFloat(), y + 0.8f)
                    started = true
                } else {
                    path.lineTo(x.toFloat(), y + 0.8f)
                }
            }
        }
        if (started) {
            val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
                strokeWidth = 4.4f
                color = AndroidColor.argb(92, 186, 220, 255)
            }
            val corePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
                strokeWidth = 1.75f
                color = AndroidColor.argb(232, 236, 246, 255)
            }
            canvas.drawPath(path, glowPaint)
            canvas.drawPath(path, corePaint)
        }
        return ridgeBmp
    }

    private fun fillHolesOnly(source: Bitmap): Bitmap {
        val w = source.width
        val h = source.height
        val out = source.copy(Bitmap.Config.ARGB_8888, true)
        val px = IntArray(w * h)
        out.getPixels(px, 0, w, 0, 0, w, h)
        for (x in 0 until w) {
            var ty = h
            for (y in 0 until h) {
                if (((px[y * w + x] ushr 24) and 0xFF) >= 120) {
                    ty = y
                    break
                }
            }
            for (y in (ty + 2) until h) {
                val idx = y * w + x
                if (((px[idx] ushr 24) and 0xFF) < 250) {
                    px[idx] = 0xFFFFFFFF.toInt()
                }
            }
        }
        out.setPixels(px, 0, w, 0, 0, w, h)
        return out
    }

    private fun findNearestOpaque(px: IntArray, w: Int, h: Int, x: Int, y: Int): Int {
        for (r in 1..10) {
            val candidates = arrayOf(
                x to (y - r),
                x to (y + r),
                (x - r) to y,
                (x + r) to y
            )
            for ((cx, cy) in candidates) {
                if (cx in 0 until w && cy in 0 until h) {
                    val c = px[cy * w + cx]
                    if (((c ushr 24) and 0xFF) >= 245) return c
                }
            }
        }
        return 0
    }

    private fun lerpArgb(c0: Int, c1: Int, t: Float): Int {
        val k = t.coerceIn(0f, 1f)
        val a0 = (c0 ushr 24) and 0xFF
        val a1 = (c1 ushr 24) and 0xFF
        val outA = (a0 + (a1 - a0) * k).roundToInt().coerceIn(0, 255)
        if (outA == 0) return 0
        val r0 = (c0 ushr 16) and 0xFF
        val g0 = (c0 ushr 8) and 0xFF
        val b0 = c0 and 0xFF
        val r1 = (c1 ushr 16) and 0xFF
        val g1 = (c1 ushr 8) and 0xFF
        val b1 = c1 and 0xFF
        val w0 = a0 * (1f - k)
        val w1 = a1 * k
        val wSum = max(1e-4f, w0 + w1)
        val r = ((r0 * w0 + r1 * w1) / wSum).roundToInt().coerceIn(0, 255)
        val g = ((g0 * w0 + g1 * w1) / wSum).roundToInt().coerceIn(0, 255)
        val b = ((b0 * w0 + b1 * w1) / wSum).roundToInt().coerceIn(0, 255)
        return (outA shl 24) or (r shl 16) or (g shl 8) or b
    }

    /**
     * Multi-stage progressive smooth upscaling (`768/800 -> ... -> targetSize`) that avoids
     * single-jump bilinear blockiness and recycles every transient step immediately.
     */
    fun upscaleMultiStage(source: Bitmap, targetSize: Int): Bitmap {
        if (source.isRecycled) {
            Log.w(ENHANCER_TAG, "upscaleMultiStage received recycled source; returning transparent fallback")
            return Bitmap.createBitmap(targetSize, targetSize, Bitmap.Config.ARGB_8888)
        }
        if (source.width == targetSize && source.height == targetSize) {
            return source.copy(Bitmap.Config.ARGB_8888, true)
        }
        val stages = when {
            targetSize >= 3000 -> intArrayOf(1344, 2160, targetSize)
            targetSize >= 1800 -> intArrayOf(1344, targetSize)
            else -> intArrayOf(targetSize)
        }
        var current = source
        for (dim in stages) {
            if (current.width >= dim && current.height >= dim && dim != targetSize) continue
            val next = Bitmap.createScaledBitmap(current, dim, dim, true)
            if (current !== source && current !== next && !current.isRecycled) {
                current.recycle()
            }
            current = next
        }
        return if (current === source) source.copy(Bitmap.Config.ARGB_8888, true) else current
    }

    /**
     * Edge-safe interior-only multi-scale luminance Unsharp Mask (USM):
     * - Enhances snow facets, alpine rock ridges, and painterly brush texture strictly on Rec.601
     *   luminance (`L`), preserving 100% original art hue/chroma.
     * - Skips alpha boundaries (`alpha < 245`) and clamps deltas with a `±3` noise deadzone so
     *   zero black dots or bright silhouette halos can ever appear.
     */
    fun applyLuminanceSharpen(bmp: Bitmap, scale4x: Boolean = false) {
        val w = bmp.width
        val h = bmp.height
        val pad = if (scale4x) 3 else 2
        if (w <= pad * 2 + 2 || h <= pad * 2 + 2) return

        val src = IntArray(w * h)
        bmp.getPixels(src, 0, w, 0, 0, w, h)
        val dst = src.copyOf()

        fun lum(px: Int): Int =
            (((px ushr 16) and 0xFF) * 77 + ((px ushr 8) and 0xFF) * 150 + (px and 0xFF) * 29) shr 8

        for (y in pad until h - pad) {
            val row = y * w
            val rU1 = row - w
            val rD1 = row + w
            val rU2 = row - 2 * w
            val rD2 = row + 2 * w
            val rU3 = row - pad * w
            val rD3 = row + pad * w
            for (x in pad until w - pad) {
                val idx = row + x
                val c = src[idx]
                val a = (c ushr 24) and 0xFF
                if (a < 245) continue

                val cL = src[idx - 1]
                val cR = src[idx + 1]
                val cU = src[rU1 + x]
                val cD = src[rD1 + x]
                if (((cL ushr 24) and 0xFF) < 245 ||
                    ((cR ushr 24) and 0xFF) < 245 ||
                    ((cU ushr 24) and 0xFF) < 245 ||
                    ((cD ushr 24) and 0xFF) < 245
                ) continue

                val r = (c ushr 16) and 0xFF
                val g = (c ushr 8) and 0xFF
                val b = c and 0xFF
                val lC = (r * 77 + g * 150 + b * 29) shr 8
                val avg1 = (lum(cL) + lum(cR) + lum(cU) + lum(cD)) shr 2

                val cUL2 = src[rU2 + x - 2]
                val cUR2 = src[rU2 + x + 2]
                val cDL2 = src[rD2 + x - 2]
                val cDR2 = src[rD2 + x + 2]
                val avg2 = if (((cUL2 ushr 24) and 0xFF) >= 245 &&
                    ((cUR2 ushr 24) and 0xFF) >= 245 &&
                    ((cDL2 ushr 24) and 0xFF) >= 245 &&
                    ((cDR2 ushr 24) and 0xFF) >= 245
                ) {
                    (lum(cUL2) + lum(cUR2) + lum(cDL2) + lum(cDR2)) shr 2
                } else {
                    avg1
                }

                val rawDelta = if (scale4x) {
                    val cL3 = src[row + x - pad]
                    val cR3 = src[row + x + pad]
                    val cU3 = src[rU3 + x]
                    val cD3 = src[rD3 + x]
                    val avg3 = if (((cL3 ushr 24) and 0xFF) >= 245 &&
                        ((cR3 ushr 24) and 0xFF) >= 245 &&
                        ((cU3 ushr 24) and 0xFF) >= 245 &&
                        ((cD3 ushr 24) and 0xFF) >= 245
                    ) {
                        (lum(cL3) + lum(cR3) + lum(cU3) + lum(cD3)) shr 2
                    } else {
                        avg2
                    }
                    ((lC - avg1) * 5 + (lC - avg2) * 4 + (lC - avg3) * 3) / 7
                } else {
                    ((lC - avg1) * 5 + (lC - avg2) * 3) / 6
                }

                if (abs(rawDelta) <= 3) continue
                val delta = rawDelta.coerceIn(-20, 28)
                val nr = (r + delta).coerceIn(0, 255)
                val ng = (g + delta).coerceIn(0, 255)
                val nb = (b + delta).coerceIn(0, 255)
                dst[idx] = (a shl 24) or (nr shl 16) or (ng shl 8) or nb
            }
        }
        bmp.setPixels(dst, 0, w, 0, 0, w, h)
    }

    /**
     * Synthesizes the **visionOS Photos Spatial Photo soft-blur outer perimeter**:
     * - Central rounded-rect core stays 100% razor-sharp.
     * - Extended outer regions (revealed when peeking sideways through the window Portal)
     *   crossfade smoothly from sharp -> multi-pass Gaussian blur -> optional feathered alpha.
     * - Set `fadeAlphaToZero = false` for the recessed Portal sky so peeking at steep angles
     *   always transitions smoothly through dreamy bokeh blur without exposing black Portal void.
     */
    fun applyVisionOsBlurredPerimeter(
        sharpSource: Bitmap,
        cornerRadiusNorm: Float = 0.14f,
        blurStartNorm: Float = 0.66f,
        fadeStartNorm: Float = 0.84f,
        fadeAlphaToZero: Boolean = true
    ): Bitmap {
        val w = sharpSource.width
        val h = sharpSource.height

        // Fast silky Gaussian-like blur pyramid (`w -> w/10 -> w/22 -> w/6 -> w`)
        val s1 = Bitmap.createScaledBitmap(sharpSource, max(16, w / 10), max(16, h / 10), true)
        val s2 = Bitmap.createScaledBitmap(s1, max(12, w / 22), max(12, h / 22), true)
        val s3 = Bitmap.createScaledBitmap(s2, max(24, w / 6), max(24, h / 6), true)
        val blurred = Bitmap.createScaledBitmap(s3, w, h, true)
        s1.recycle()
        s2.recycle()
        s3.recycle()

        val sharpPx = IntArray(w * h)
        val blurPx = IntArray(w * h)
        sharpSource.getPixels(sharpPx, 0, w, 0, 0, w, h)
        blurred.getPixels(blurPx, 0, w, 0, 0, w, h)
        blurred.recycle()

        val outPx = IntArray(w * h)
        val halfW = w * 0.5f
        val halfH = h * 0.5f
        val minDim = min(w, h).toFloat()
        val rPx = minDim * cornerRadiusNorm
        val hx = halfW * 0.96f
        val hy = halfH * 0.96f
        val blurSpanPx = minDim * (0.5f - blurStartNorm * 0.5f).coerceAtLeast(0.05f)
        val fadeSpanPx = minDim * (0.5f - fadeStartNorm * 0.5f).coerceAtLeast(0.04f)

        for (y in 0 until h) {
            val py = y - halfH
            val row = y * w
            for (x in 0 until w) {
                val px = x - halfW
                val sd = sdRoundedBox(px, py, hx, hy, rPx)
                val distIn = -sd // positive inside, 0 at perimeter, negative outside

                val idx = row + x
                if (distIn >= blurSpanPx) {
                    outPx[idx] = sharpPx[idx]
                } else {
                    val blurMix = 1f - smootherstep(0f, blurSpanPx, distIn)
                    val cSharp = sharpPx[idx]
                    val cBlur = blurPx[idx]
                    val blended = lerpArgb(cSharp, cBlur, blurMix * 0.92f)
                    if (fadeAlphaToZero) {
                        val outerAlpha = smootherstep(-fadeSpanPx * 0.12f, fadeSpanPx, distIn)
                        val baseA = (blended ushr 24) and 0xFF
                        val finalA = (baseA * outerAlpha).roundToInt().coerceIn(0, 255)
                        outPx[idx] = (finalA shl 24) or (blended and 0x00FFFFFF)
                    } else {
                        outPx[idx] = blended
                    }
                }
            }
        }

        val out = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        out.setPixels(outPx, 0, w, 0, 0, w, h)
        return out
    }

    private fun sdRoundedBox(px: Float, py: Float, hx: Float, hy: Float, r: Float): Float {
        val qx = abs(px) - (hx - r)
        val qy = abs(py) - (hy - r)
        val ox = max(qx, 0f)
        val oy = max(qy, 0f)
        return sqrt(ox * ox + oy * oy) + min(max(qx, qy), 0f) - r
    }

    private fun smootherstep(edge0: Float, edge1: Float, x: Float): Float {
        val t = ((x - edge0) / max(1e-5f, edge1 - edge0)).coerceIn(0f, 1f)
        return t * t * t * (t * (t * 6f - 15f) + 10f)
    }
}
