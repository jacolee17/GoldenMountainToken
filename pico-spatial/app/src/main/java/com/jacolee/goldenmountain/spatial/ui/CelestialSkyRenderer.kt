package com.jacolee.goldenmountain.spatial.ui

import android.graphics.Bitmap
import android.graphics.BlurMaskFilter
import android.graphics.Paint
import android.graphics.Path as AndroidPath
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import com.jacolee.goldenmountain.spatial.model.CelestialAccentStyle
import com.jacolee.goldenmountain.spatial.model.FamousMountainPeak
import com.jacolee.goldenmountain.spatial.model.FrameShapeStyle
import com.jacolee.goldenmountain.spatial.model.MountainRenderStyle
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Astronomical lunar phase state mirroring `LunarPhaseState` in macOS `Sources/MountainViews.swift`.
 * - `cycleFraction`: `0.00 = New (朔)`, `0.25 = First Quarter (上弦)`, `0.50 = Full (望)`, `0.75 = Last Quarter (下弦)`.
 */
data class LunarPhaseState(
    val cycleFraction: Double
) {
    val normalizedCycle: Double = ((cycleFraction % 1.0) + 1.0) % 1.0
    val illumination: Double = 0.5 * (1.0 - cos(2.0 * PI * normalizedCycle))
    val isWaxing: Boolean = normalizedCycle < 0.5
    val ageDays: Double = normalizedCycle * 29.530588853
}

/**
 * Pure-math Meeus astronomical lunar elongation ephemeris (Chapters 47/48, `<0.08°` accuracy).
 */
object LunarEphemeris {
    fun stateForEpochMillis(epochMillis: Long = System.currentTimeMillis()): LunarPhaseState {
        val jd = epochMillis / 86_400_000.0 + 2440587.5
        val t = (jd - 2451545.0) / 36525.0
        val t2 = t * t
        val t3 = t2 * t
        val t4 = t3 * t

        val dDeg = 297.8501921 + 445267.1114034 * t - 0.0018819 * t2 + t3 / 545868.0 - t4 / 113065000.0
        val mDeg = 357.5291092 + 35999.0502909 * t - 0.0001536 * t2 + t3 / 24490000.0
        val mpDeg = 134.9633964 + 477198.8675055 * t + 0.0087414 * t2 + t3 / 69699.0 - t4 / 14712000.0
        val fDeg = 93.2720950 + 483202.0175233 * t - 0.0036539 * t2 - t3 / 3526000.0 + t4 / 863310000.0

        val toRad = PI / 180.0
        val dr = dDeg * toRad
        val mr = mDeg * toRad
        val mpr = mpDeg * toRad
        val fr = fDeg * toRad

        val dLMoon = 6.288774 * sin(mpr) +
            1.274027 * sin(2.0 * dr - mpr) +
            0.658314 * sin(2.0 * dr) +
            0.213618 * sin(2.0 * mpr) -
            0.185116 * sin(mr) -
            0.114332 * sin(2.0 * fr) +
            0.058793 * sin(2.0 * dr - 2.0 * mpr) +
            0.057066 * sin(2.0 * dr - mr - mpr) +
            0.053322 * sin(2.0 * dr + mpr) +
            0.045758 * sin(2.0 * dr - mr)

        val dLSun = 1.914602 * sin(mr) + 0.019993 * sin(2.0 * mr)
        val rawElong = (dDeg + dLMoon - dLSun) % 360.0
        val elongation = if (rawElong < 0.0) rawElong + 360.0 else rawElong
        return LunarPhaseState(elongation / 360.0)
    }
}

private data class MareSpec(
    val lon: Double,
    val lat: Double,
    val rx: Double,
    val ry: Double,
    val rotDeg: Double,
    val depth: Double
)

private data class RayCraterSpec(
    val lon: Double,
    val lat: Double,
    val coreR: Double,
    val coreBright: Double,
    val rayLen: Double,
    val rayStrength: Double,
    val seed: Double
)

private data class TopoCraterSpec(
    val lon: Double,
    val lat: Double,
    val radius: Double
)

private data class SurfaceSample(val albedo: Double, val height: Double)

/**
 * Cached 3D spherical lunar disc synthesizer faithfully ported from macOS `RealisticLunarDiscCache`:
 * authentic nearside lunar maria ("清影"), regolith highlands, Tycho/Copernicus ray craters,
 * grazing terminator topographic relief, Lommel-Seeliger scattering, mid-latitude parallactic tilt,
 * and translucent earthshine ("新月抱旧月").
 */
object RealisticLunarDiscCache {
    private val maria = listOf(
        MareSpec(-44.0, 16.0, 26.0, 30.0, -16.0, 0.72), // Oceanus Procellarum N
        MareSpec(-37.0, -8.0, 20.0, 21.0, 12.0, 0.66),  // Oceanus Procellarum S
        MareSpec(-18.0, 33.0, 23.0, 19.5, -8.0, 0.80),  // Mare Imbrium
        MareSpec(18.0, 27.0, 14.5, 13.5, 6.0, 0.82),    // Mare Serenitatis
        MareSpec(31.0, 8.0, 16.5, 14.5, -14.0, 0.90),   // Mare Tranquillitatis
        MareSpec(51.0, -7.0, 11.5, 15.5, 14.0, 0.78),   // Mare Fecunditatis
        MareSpec(59.0, 17.0, 9.2, 7.6, 10.0, 0.92),     // Mare Crisium
        MareSpec(34.0, -15.0, 8.8, 8.5, 0.0, 0.76),     // Mare Nectaris
        MareSpec(3.0, 12.0, 10.5, 8.5, -10.0, 0.58),    // Mare Vaporum / Sinus Medii
        MareSpec(-16.0, -21.0, 15.5, 12.5, 14.0, 0.74), // Mare Nubium
        MareSpec(-39.0, -24.0, 9.5, 9.0, 0.0, 0.82),    // Mare Humorum
        MareSpec(1.0, 56.0, 30.0, 5.8, -3.0, 0.65),     // Mare Frigoris
        MareSpec(-66.0, -5.0, 5.0, 6.2, 0.0, 0.88),     // Grimaldi
        MareSpec(-9.0, 51.0, 4.2, 4.0, 0.0, 0.76)       // Plato
    )

    private val rayCraters = listOf(
        RayCraterSpec(-11.0, -43.0, 3.2, 0.22, 48.0, 0.14, 1.3), // Tycho
        RayCraterSpec(-20.0, 10.0, 3.6, 0.19, 26.0, 0.11, 2.7),  // Copernicus
        RayCraterSpec(-38.0, 8.0, 2.5, 0.15, 16.0, 0.08, 4.1),   // Kepler
        RayCraterSpec(-47.0, 24.0, 2.2, 0.20, 11.0, 0.07, 5.5),  // Aristarchus
        RayCraterSpec(47.0, 16.0, 2.2, 0.15, 14.0, 0.07, 3.4),   // Proclus
        RayCraterSpec(61.0, -9.0, 2.8, 0.12, 12.0, 0.05, 6.2)    // Langrenus
    )

    private val topoCraters = listOf(
        TopoCraterSpec(-11.0, -43.0, 5.0), TopoCraterSpec(-20.0, 10.0, 5.2),
        TopoCraterSpec(-14.0, -58.0, 8.0), TopoCraterSpec(-2.0, -9.0, 5.5),
        TopoCraterSpec(26.0, -11.0, 4.4), TopoCraterSpec(60.0, -25.0, 5.2),
        TopoCraterSpec(38.0, 38.0, 4.8), TopoCraterSpec(-31.0, 45.0, 5.5),
        TopoCraterSpec(20.0, -48.0, 6.2), TopoCraterSpec(42.0, -42.0, 5.4),
        TopoCraterSpec(-28.0, -34.0, 4.2), TopoCraterSpec(6.0, -32.0, 5.0),
        TopoCraterSpec(52.0, 38.0, 4.8), TopoCraterSpec(-52.0, -40.0, 5.6),
        TopoCraterSpec(-4.0, -20.0, 4.8), TopoCraterSpec(14.0, -26.0, 4.6),
        TopoCraterSpec(30.0, -30.0, 4.5), TopoCraterSpec(-22.0, -46.0, 5.4),
        TopoCraterSpec(12.0, 44.0, 4.4), TopoCraterSpec(-36.0, 34.0, 4.6),
        TopoCraterSpec(45.0, 2.0, 3.8), TopoCraterSpec(-48.0, -16.0, 4.5),
        TopoCraterSpec(64.0, 4.0, 4.2), TopoCraterSpec(-60.0, 18.0, 4.4)
    )

    private val cache = HashMap<Int, ImageBitmap>()

    @Synchronized
    fun discImage(lunar: LunarPhaseState): ImageBitmap {
        val bucket = ((lunar.normalizedCycle * 360.0).roundToInt() % 360 + 360) % 360
        cache[bucket]?.let { return it }
        val img = renderLunarDisc(bucket / 360.0).asImageBitmap()
        if (cache.size > 12) cache.clear()
        cache[bucket] = img
        return img
    }

    private fun smoothstep(e0: Double, e1: Double, x: Double): Double {
        val t = ((x - e0) / (e1 - e0)).coerceIn(0.0, 1.0)
        return (t * t * (3.0 - 2.0 * t)).coerceIn(0.0, 1.0)
    }

    private fun hash2(ix: Double, iy: Double): Double {
        val n = sin(ix * 127.1 + iy * 311.7) * 43758.5453123
        return n - floor(n)
    }

    private fun vnoise(x: Double, y: Double): Double {
        val ix = floor(x)
        val iy = floor(y)
        val fx = x - ix
        val fy = y - iy
        val ux = fx * fx * (3.0 - 2.0 * fx)
        val uy = fy * fy * (3.0 - 2.0 * fy)
        val a = hash2(ix, iy)
        val b = hash2(ix + 1.0, iy)
        val c = hash2(ix, iy + 1.0)
        val d = hash2(ix + 1.0, iy + 1.0)
        return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy
    }

    private fun fbm(x: Double, y: Double, octaves: Int): Double {
        var value = 0.0
        var amp = 0.5
        var freq = 1.0
        for (i in 0 until octaves) {
            value += amp * vnoise(x * freq, y * freq)
            freq *= 2.07
            amp *= 0.5
        }
        return value
    }

    private fun sampleLunarSurface(lon: Double, lat: Double): SurfaceSample {
        val w1 = (fbm(lon * 0.042 + 3.1, lat * 0.042 + 7.4, 3) - 0.5) * 16.0
        val w2 = (fbm(lon * 0.042 + 19.7, lat * 0.042 - 5.2, 3) - 0.5) * 16.0
        val w3 = (fbm(lon * 0.13 - 4.4, lat * 0.13 + 9.1, 2) - 0.5) * 4.5
        val w4 = (fbm(lon * 0.13 + 12.8, lat * 0.13 - 8.3, 2) - 0.5) * 4.5
        val wl = lon + w1 + w3
        val wb = lat + w2 + w4

        var mare = 0.0
        val toRad = PI / 180.0
        for (spec in maria) {
            val dl = wl - spec.lon
            val db = wb - spec.lat
            val rad = spec.rotDeg * toRad
            val c = cos(rad)
            val s = sin(rad)
            val x = (dl * c - db * s) / spec.rx
            val y = (dl * s + db * c) / spec.ry
            val d = hypot(x, y)
            if (d < 1.35) {
                val m = (1.0 - smoothstep(0.42, 1.18, d)) * spec.depth
                mare = 1.0 - (1.0 - mare) * (1.0 - m * 0.85)
            }
        }
        mare = min(1.0, mare * 1.12)

        val nMacro = fbm(lon * 0.065 + 5.2, lat * 0.065 - 2.9, 4)
        val nMed = fbm(lon * 0.16 + 11.3, lat * 0.16 - 4.7, 4)
        val nFine = fbm(lon * 0.38 - 8.2, lat * 0.38 + 13.5, 3)
        val nMicro = vnoise(lon * 0.64 + 6.7, lat * 0.64 - 11.4)
        val rawRidge = 1.0 - abs(vnoise(lon * 0.19 + 2.1, lat * 0.19 - 6.3) * 2.0 - 1.0)
        val ridge = rawRidge * rawRidge

        var albedo = 0.90 - mare * 0.54
        albedo += (nMacro - 0.5) * 0.18
        albedo += (nMed - 0.5) * if (mare < 0.4) 0.20 else 0.15
        albedo += (nFine - 0.5) * 0.12
        albedo += (nMicro - 0.5) * 0.07

        val apDist = hypot((lon + 3.0) / 13.0, (lat - 19.0) / 6.5)
        albedo += (1.0 - smoothstep(0.3, 1.1, apDist)) * 0.12 * (0.5 + 0.5 * ridge)
        val caucDist = hypot((lon - 8.5) / 5.5, (lat - 35.0) / 8.5)
        albedo += (1.0 - smoothstep(0.35, 1.1, caucDist)) * 0.10 * (0.5 + 0.5 * ridge)
        if (lat < -26.0) {
            val southT = smoothstep(-26.0, -65.0, lat)
            albedo += southT * (0.06 + 0.08 * (ridge - 0.35))
        }

        var height = (1.0 - mare) * 0.48 + nMed * 0.28 + nFine * 0.22 + (1.0 - mare) * ridge * 0.16

        for (cr in topoCraters) {
            val dist = hypot(lon - cr.lon, lat - cr.lat)
            if (dist < cr.radius * 1.6) {
                val rn = dist / cr.radius
                if (rn < 0.85) {
                    val u = rn / 0.85
                    val bowl = 1.0 - u * u
                    height -= bowl * 0.30
                    albedo -= bowl * 0.035
                }
                val dr = rn - 0.96
                val rim = exp(-(dr * dr) / (2.0 * 0.20 * 0.20))
                height += rim * 0.18
            }
        }

        for (rc in rayCraters) {
            val dl = lon - rc.lon
            val db = lat - rc.lat
            val dist = hypot(dl, db)
            if (dist < rc.coreR * 2.5) {
                val u = dist / rc.coreR
                albedo += exp(-(u * u) * 1.1) * rc.coreBright
            }
            if (dist > rc.coreR * 0.4 && dist < rc.rayLen) {
                val ang = atan2(db, dl)
                val ray1 = max(0.0, sin(ang * 5.0 + rc.seed) * cos(ang * 3.0 - rc.seed * 0.7))
                val ray2 = max(0.0, sin(ang * 11.0 - rc.seed * 1.9))
                val rays = ray1.pow(3.2) * 0.75 + ray2.pow(5.0) * 0.35
                val fall = (1.0 - smoothstep(rc.coreR * 0.5, rc.rayLen, dist)).coerceIn(0.0, 1.0).pow(1.4)
                albedo += rays * fall * rc.rayStrength
            }
        }

        return SurfaceSample(albedo.coerceIn(0.22, 1.04), height)
    }

    private fun renderLunarDisc(cycleFraction: Double): Bitmap {
        val sizePx = 160
        val cx = sizePx * 0.5
        val cy = sizePx * 0.5
        val discR = sizePx * 0.45

        val phi = 2.0 * PI * cycleFraction
        val lx = sin(phi)
        val lz = -cos(phi)
        val illum = 0.5 * (1.0 - cos(phi))

        // Mid-latitude Northern Hemisphere parallactic tilt (~±19° at crescent/quarter, upright at full)
        val tilt = 0.33 * sin(phi)
        val ct = cos(tilt)
        val st = sin(tilt)

        val total = sizePx * sizePx
        val albedoGrid = DoubleArray(total)
        val heightGrid = DoubleArray(total)
        val validGrid = BooleanArray(total)
        val sxGrid = DoubleArray(total)
        val syGrid = DoubleArray(total)
        val szGrid = DoubleArray(total)
        val edgeGrid = DoubleArray(total)

        val radToDeg = 180.0 / PI
        for (iy in 0 until sizePx) {
            val ny = (cy - (iy + 0.5)) / discR
            val row = iy * sizePx
            for (ix in 0 until sizePx) {
                val nx = ((ix + 0.5) - cx) / discR
                val r = hypot(nx, ny)
                if (r > 1.0 + 1.5 / discR) continue
                val rc = min(r, 0.9995)
                val scale = if (r > 1e-6) rc / r else 1.0
                val rx = nx * scale
                val ry = ny * scale
                val sx = rx * ct - ry * st
                val sy = rx * st + ry * ct
                val sz = sqrt(max(0.0, 1.0 - sx * sx - sy * sy))
                val lat = asin(sy.coerceIn(-1.0, 1.0)) * radToDeg
                val lon = atan2(sx, sz) * radToDeg
                val sample = sampleLunarSurface(lon, lat)
                val idx = row + ix
                albedoGrid[idx] = sample.albedo
                heightGrid[idx] = sample.height
                validGrid[idx] = true
                sxGrid[idx] = sx
                syGrid[idx] = sy
                szGrid[idx] = sz
                edgeGrid[idx] = ((1.0 - r) / (1.3 / discR)).coerceIn(0.0, 1.0)
            }
        }

        val earthshineBase = 0.018 + 0.050 * (1.0 - illum).pow(1.75)
        val crescentSparkle = if (illum < 0.22) 1.0 + 0.08 * (1.0 - illum / 0.22) else 1.0
        val outPixels = IntArray(total)

        for (iy in 1 until sizePx - 1) {
            val row = iy * sizePx
            val fy = iy.toDouble()
            for (ix in 1 until sizePx - 1) {
                val idx = row + ix
                if (!validGrid[idx]) continue
                val edgeA = edgeGrid[idx]
                if (edgeA <= 0.001) continue

                val sx = sxGrid[idx]
                val sy = syGrid[idx]
                val sz = szGrid[idx]
                val alb = albedoGrid[idx]

                val dhx = (heightGrid[idx + 1] - heightGrid[idx - 1]) * 0.5
                val dhy = (heightGrid[idx - sizePx] - heightGrid[idx + sizePx]) * 0.5
                val gx = dhx * ct - dhy * st
                val gy = dhx * st + dhy * ct
                val bumpK = 0.62
                var bx = sx - gx * bumpK
                var by = sy - gy * bumpK
                var bz = sz
                val blen = sqrt(bx * bx + by * by + bz * bz) + 1e-6
                bx /= blen
                by /= blen
                bz /= blen

                val ndotlMacro = sx * lx + sz * lz
                val ndotlBump = bx * lx + bz * lz
                val reliefEnv = smoothstep(-0.04, 0.06, ndotlMacro) * (1.0 - smoothstep(0.10, 0.58, ndotlMacro))
                val ndotl = ndotlMacro + (ndotlBump - ndotlMacro) * (0.68 * reliefEnv)

                // Lommel-Seeliger lunar reflectance
                val mu0 = max(0.0, ndotl)
                val mu = max(0.14, sz)
                val ls = (mu0 / (mu0 + 0.34 * mu)) * 1.16
                val termMask = smoothstep(-0.035, 0.11, ndotl) * smoothstep(-0.08, 0.03, ndotlMacro)
                val lit = min(1.0, ls) * termMask
                val limb = 0.90 + 0.10 * sz.pow(0.30)

                val tAlb = ((alb - 0.25) / 0.72).coerceIn(0.0, 1.0)
                val tContrast = (tAlb * tAlb * (3.0 - 2.0 * tAlb)) * 0.45 + tAlb * 0.55
                val mr = 0.36 + 0.62 * tContrast
                val mg = 0.45 + 0.54 * tContrast
                val mb = 0.62 + 0.38 * tContrast

                val termCool = smoothstep(0.0, 0.24, max(0.0, ndotlMacro))
                val litR = mr * (0.85 + 0.15 * termCool) * limb
                val litG = mg * (0.91 + 0.09 * termCool) * limb
                val litB = mb * (0.97 + 0.03 * termCool) * limb

                var rimHint = 0.0
                if (illum < 0.025) {
                    val rimRing = smoothstep(0.85, 0.98, hypot(sx, sy))
                    rimHint = rimRing * (1.0 - illum / 0.025) * 0.20
                }

                val esAlpha = earthshineBase * (0.48 + 0.52 * tContrast) + rimHint
                val esR = 0.55 + 0.18 * tContrast
                val esG = 0.66 + 0.17 * tContrast
                val esB = 0.86 + 0.10 * tContrast

                val sunA = min(1.0, termMask * (0.28 + 0.72 * min(1.0, ls * 1.12)))
                val outA = max(sunA, esAlpha) * edgeA
                if (outA <= 0.001) continue

                val wSun = (sunA / max(outA / edgeA, 1e-5)).coerceIn(0.0, 1.0)
                val boost = (0.93 + 0.12 * lit) * (1.0 + (crescentSparkle - 1.0) * wSun)
                val rCol = min(1.0, (litR * wSun + esR * (1.0 - wSun)) * boost)
                val gCol = min(1.0, (litG * wSun + esG * (1.0 - wSun)) * boost)
                val bCol = min(1.0, (litB * wSun + esB * (1.0 - wSun)) * boost)

                // Sub-LSB IGN dither written as straight (un-premultiplied) ARGB for Android Bitmap.setPixels
                val n1 = 0.06711056 * ix + 0.00583715 * fy
                val f1 = n1 - floor(n1)
                val n2 = 52.9829189 * f1
                val ign = (n2 - floor(n2)) - 0.5

                val qa = (outA * 255.0 + ign * 0.75).roundToInt().coerceIn(0, 255)
                if (qa == 0) continue
                val qr = (rCol * 255.0 + ign * 0.5).roundToInt().coerceIn(0, 255)
                val qg = (gCol * 255.0 + ign * 0.5).roundToInt().coerceIn(0, 255)
                val qb = (bCol * 255.0 + ign * 0.5).roundToInt().coerceIn(0, 255)
                outPixels[idx] = (qa shl 24) or (qr shl 16) or (qg shl 8) or qb
            }
        }

        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        bmp.setPixels(outPixels, 0, sizePx, 0, 0, sizePx, sizePx)
        return bmp
    }
}

/**
 * Unified macOS-parity celestial renderer (`Sources/MountainViews.swift` `SkyAndCelestialLayer`):
 * - `STARRY_SKY`: twinkling astronomical starfield with subtle Airy diffraction glints.
 * - `SUN_AND_MOON`:
 *   - Pure Liquid Glass: diffuse subsurface sunlight/moonlight pour (zero floating disc).
 *   - Rendered & Optical Styles: rising behind-summit alpine sun (`>55%`) with 3-pass additive
 *     corona + real astronomical phase textured moon (`<52%`) following the `"上上上西西，下下下东东"`
 *     sky arc while cleanly clearing top hero typography and the active mountain summit.
 * - `MINIMAL`: pure sky gradient without celestial objects.
 */
object CelestialSkyRenderer {

    fun drawCelestialAccent(
        drawScope: DrawScope,
        celestialStyle: CelestialAccentStyle,
        renderStyle: MountainRenderStyle,
        frameShape: FrameShapeStyle,
        peak: FamousMountainPeak,
        quotaFraction: Float,
        animPhase: Float,
        lunar: LunarPhaseState
    ) {
        val fraction = quotaFraction.coerceIn(0f, 1f)
        val starOpacity = if (fraction >= 0.45f) 0f else ((0.45f - fraction) / 0.45f).pow(1.25f)

        when (celestialStyle) {
            CelestialAccentStyle.MINIMAL -> Unit

            CelestialAccentStyle.STARRY_SKY -> {
                if (starOpacity > 0.02f) {
                    drawAstronomicalStarfield(
                        drawScope = drawScope,
                        opacity = starOpacity,
                        phase = animPhase,
                        maxYRatio = 0.56f,
                        seedOffset = 29,
                        sparkleStars = true,
                        avoidCenter = null,
                        avoidRadius = 0f
                    )
                }
            }

            CelestialAccentStyle.SUN_AND_MOON -> {
                val isPureLiquidGlass = renderStyle == MountainRenderStyle.LIQUID_GLASS
                val isMonet = renderStyle == MountainRenderStyle.MONET_PRISM ||
                    renderStyle == MountainRenderStyle.EASTERN_SHANSHUI

                if (isPureLiquidGlass) {
                    drawLiquidGlassCelestialLightPour(
                        drawScope = drawScope,
                        fraction = fraction,
                        lunar = lunar,
                        frameShape = frameShape,
                        isPink = peak.isPinkAlpenglow,
                        phase = animPhase,
                        opacityScale = 1.0f
                    )
                    return
                }

                if (isMonet) {
                    drawLiquidGlassCelestialLightPour(
                        drawScope = drawScope,
                        fraction = fraction,
                        lunar = lunar,
                        frameShape = frameShape,
                        isPink = peak.isPinkAlpenglow,
                        phase = animPhase,
                        opacityScale = if (renderStyle == MountainRenderStyle.MONET_PRISM) 0.62f else 0.42f
                    )
                }

                // 1. Rising Alpine Sun emerging behind the summit when quota > 55%
                if (fraction > 0.55f) {
                    val sunScale = when (renderStyle) {
                        MountainRenderStyle.INK_WASH -> 0.42f
                        MountainRenderStyle.MONET_PRISM, MountainRenderStyle.EASTERN_SHANSHUI -> 0.66f
                        MountainRenderStyle.UKIYO_E, MountainRenderStyle.GONGBI -> 0.56f
                        else -> 1.0f
                    }
                    drawRisingAlpineSun(
                        drawScope = drawScope,
                        peak = peak,
                        fraction = fraction,
                        isPink = peak.isPinkAlpenglow,
                        isThangka = renderStyle == MountainRenderStyle.THANGKA,
                        intensityScale = sunScale
                    )
                }

                // 2. Real Astronomical Phase Moon + avoiding night starfield when quota < 52%
                val twilightMoon = if (fraction < 0.52f) {
                    ((0.52f - fraction) / 0.52f).pow(1.35f) * 0.72f
                } else {
                    0f
                }
                val moonOpacity = max(starOpacity, twilightMoon) * 0.96f
                if (moonOpacity > 0.015f || starOpacity > 0.02f) {
                    val moonRadius = drawScope.size.minDimension * 0.044f
                    val moonCenter = lunarSkyPosition(
                        lunar = lunar,
                        peak = peak,
                        frameShape = frameShape,
                        size = drawScope.size,
                        moonRadius = moonRadius
                    )
                    if (starOpacity > 0.02f) {
                        drawAstronomicalStarfield(
                            drawScope = drawScope,
                            opacity = starOpacity,
                            phase = animPhase,
                            maxYRatio = 0.48f,
                            seedOffset = 73,
                            sparkleStars = true,
                            avoidCenter = moonCenter,
                            avoidRadius = moonRadius * 2.5f
                        )
                    }
                    if (moonOpacity > 0.015f) {
                        drawRealPhaseMoon(
                            drawScope = drawScope,
                            lunar = lunar,
                            center = moonCenter,
                            radius = moonRadius,
                            opacity = moonOpacity,
                            haloScale = 1.0f
                        )
                    }
                }
            }
        }
    }

    private fun lunarSkyPosition(
        lunar: LunarPhaseState,
        peak: FamousMountainPeak,
        frameShape: FrameShapeStyle,
        size: Size,
        moonRadius: Float
    ): Offset {
        val w = max(1f, size.width).toDouble()
        val h = max(1f, size.height).toDouble()
        val rx = moonRadius / w
        val ry = moonRadius / h

        // Match MountainLayersCanvas square-bottom mountain placement inside Tall Card / Squircle
        val squareSide = min(w, h)
        val mountainTopOffset = (h - squareSide) / h
        val peakTopCardNorm = mountainTopOffset + peak.peakTopNormalized * (squareSide / h)

        val subBottom = when (frameShape) {
            FrameShapeStyle.CIRCLE -> 0.322
            FrameShapeStyle.TALL_CARD -> 0.278
            FrameShapeStyle.SQUIRCLE -> 0.300
        }
        val textHalfW = (if (frameShape == FrameShapeStyle.TALL_CARD) 0.225 else 0.210) + rx * 1.15

        val gapTop = subBottom + ry * 1.25
        val gapBot = peakTopCardNorm - ry * 1.35
        val canCulminateCenter = gapBot >= gapTop

        // u = +1 at New Moon (West / Right) -> 0 at Full Moon (South / High) -> -1 at New Moon (East / Left)
        val u = 1.0 - 2.0 * lunar.normalizedCycle
        val alt = cos(u * PI * 0.5)

        var xNorm: Double
        var yNorm: Double
        if (canCulminateCenter) {
            xNorm = 0.50 + 0.33 * sin(u * PI * 0.5)
            val yCenter = (gapTop + (gapBot - gapTop) * 0.42).coerceIn(gapTop, gapBot)
            val yHorizon = min(0.415, yCenter + 0.065)
            yNorm = yHorizon - (yHorizon - yCenter) * max(0.0, alt).pow(0.85)
        } else {
            val side = if (u >= 0.0) 1.0 else -1.0
            val au = abs(u)
            val xHigh = 0.50 + side * max(textHalfW + 0.015, 0.265)
            val xLow = 0.50 + side * if (frameShape != FrameShapeStyle.TALL_CARD) 0.340 else 0.365
            xNorm = xHigh + (xLow - xHigh) * au.pow(0.82)
            val yHigh = when (frameShape) {
                FrameShapeStyle.CIRCLE -> 0.222
                FrameShapeStyle.SQUIRCLE -> 0.185
                FrameShapeStyle.TALL_CARD -> 0.175
            }
            val yLow = 0.365
            yNorm = yHigh + (yLow - yHigh) * au.pow(1.08)
        }

        val maxY = peakTopCardNorm - ry * 1.35
        if (yNorm > maxY) {
            yNorm = max(if (frameShape == FrameShapeStyle.CIRCLE) 0.215 else 0.165, maxY)
        }

        if (frameShape == FrameShapeStyle.CIRCLE) {
            val dx = xNorm - 0.5
            val dy = yNorm - 0.5
            val dist = hypot(dx, dy)
            val maxR = 0.50 - max(rx, ry) * 1.55 - 0.025
            if (dist > maxR && dist > 1e-6) {
                xNorm = 0.5 + dx * (maxR / dist)
                yNorm = 0.5 + dy * (maxR / dist)
            }
        }

        return Offset((w * xNorm).toFloat(), (h * yNorm).toFloat())
    }

    private fun drawRealPhaseMoon(
        drawScope: DrawScope,
        lunar: LunarPhaseState,
        center: Offset,
        radius: Float,
        opacity: Float,
        haloScale: Float
    ) {
        if (opacity <= 0.01f) return
        val illum = lunar.illumination.toFloat()
        val phi = (2.0 * PI * lunar.normalizedCycle).toFloat()

        // 1. Restrained cool-silver atmospheric "清辉" halo biased gently toward the sunlit limb
        val haloBiasX = sin(phi) * radius * 0.20f
        val haloBiasY = abs(sin(phi)) * radius * 0.08f
        val haloCenter = Offset(center.x + haloBiasX, center.y + haloBiasY)
        val haloStrength = (0.28f + 0.72f * illum.pow(0.72f)) * opacity * haloScale

        val outerHaloR = radius * (2.6f + 1.0f * illum)
        drawScope.drawCircle(
            brush = Brush.radialGradient(
                0.00f to Color(0.78f, 0.88f, 1.00f, (0.14f * haloStrength).coerceIn(0f, 1f)),
                0.34f to Color(0.72f, 0.84f, 0.99f, (0.060f * haloStrength).coerceIn(0f, 1f)),
                0.68f to Color(0.66f, 0.79f, 0.96f, (0.016f * haloStrength).coerceIn(0f, 1f)),
                1.00f to Color.Transparent,
                center = haloCenter,
                radius = outerHaloR
            ),
            radius = outerHaloR,
            center = haloCenter,
            blendMode = BlendMode.Plus
        )

        val innerHaloR = radius * 1.52f
        drawScope.drawCircle(
            brush = Brush.radialGradient(
                0.00f to Color(0.95f, 0.97f, 1.00f, (0.18f * haloStrength).coerceIn(0f, 1f)),
                0.56f to Color(0.86f, 0.92f, 1.00f, (0.055f * haloStrength).coerceIn(0f, 1f)),
                1.00f to Color.Transparent,
                center = haloCenter,
                radius = innerHaloR
            ),
            radius = innerHaloR,
            center = haloCenter,
            blendMode = BlendMode.Plus
        )

        // 2. High-DPI cached 3D lunar disc (discR = 0.45 * imageWidth -> draw half = radius / 0.45)
        val discImg = RealisticLunarDiscCache.discImage(lunar)
        val drawHalf = radius / 0.45f
        val left = (center.x - drawHalf).roundToInt()
        val top = (center.y - drawHalf).roundToInt()
        val side = (drawHalf * 2f).roundToInt().coerceAtLeast(2)
        drawScope.drawImage(
            image = discImg,
            srcSize = IntSize(discImg.width, discImg.height),
            dstOffset = IntOffset(left, top),
            dstSize = IntSize(side, side),
            alpha = opacity.coerceIn(0f, 1f),
            filterQuality = FilterQuality.High
        )
    }

    private fun drawRisingAlpineSun(
        drawScope: DrawScope,
        peak: FamousMountainPeak,
        fraction: Float,
        isPink: Boolean,
        isThangka: Boolean,
        intensityScale: Float
    ) {
        if (fraction <= 0.55f || intensityScale <= 0.01f) return
        val w = drawScope.size.width
        val h = drawScope.size.height
        val squareSide = min(w, h)
        val mountainTopOffset = (h - squareSide) / max(1f, h)
        val peakTopCardNorm = mountainTopOffset + peak.peakTopNormalized.toFloat() * (squareSide / max(1f, h))
        val sunT = ((fraction - 0.55f) / 0.45f).coerceIn(0f, 1f)
        val sunR = w * if (isThangka) 0.084f else 0.068f
        val baseSunNormY = (peakTopCardNorm + 0.012f).coerceIn(0.41f, 0.52f)
        val sunCenter = Offset(w * 0.50f, h * (baseSunNormY - 0.052f * sunT))

        val coronaR = sunR * 3.8f
        val coreR = sunR * 1.15f
        val bloomAlpha = 0.46f * sunT * intensityScale

        // 1. Additive atmospheric golden/lotus-pink corona (never turns gray at 60..85% dawn!)
        val coronaStops = if (isPink) {
            arrayOf(
                0.00f to Color(1.00f, 0.86f, 0.82f, bloomAlpha.coerceIn(0f, 1f)),
                0.28f to Color(0.98f, 0.64f, 0.68f, (bloomAlpha * 0.42f).coerceIn(0f, 1f)),
                0.60f to Color(0.95f, 0.50f, 0.60f, (bloomAlpha * 0.11f).coerceIn(0f, 1f)),
                0.84f to Color(0.92f, 0.44f, 0.56f, (bloomAlpha * 0.015f).coerceIn(0f, 1f)),
                1.00f to Color.Transparent
            )
        } else {
            arrayOf(
                0.00f to Color(1.00f, 0.90f, 0.66f, bloomAlpha.coerceIn(0f, 1f)),
                0.28f to Color(1.00f, 0.77f, 0.40f, (bloomAlpha * 0.42f).coerceIn(0f, 1f)),
                0.60f to Color(0.98f, 0.62f, 0.26f, (bloomAlpha * 0.11f).coerceIn(0f, 1f)),
                0.84f to Color(0.94f, 0.52f, 0.20f, (bloomAlpha * 0.015f).coerceIn(0f, 1f)),
                1.00f to Color.Transparent
            )
        }
        drawScope.drawCircle(
            brush = Brush.radialGradient(colorStops = coronaStops, center = sunCenter, radius = coronaR),
            radius = coronaR,
            center = sunCenter,
            blendMode = BlendMode.Plus
        )

        // 2. Feathered luminous solar disc
        val coreAlpha = 0.74f * sunT.pow(0.72f) * intensityScale
        val coreStops = if (isPink) {
            arrayOf(
                0.00f to Color(1.00f, 0.97f, 0.94f, coreAlpha.coerceIn(0f, 1f)),
                0.56f to Color(1.00f, 0.92f, 0.86f, (coreAlpha * 0.92f).coerceIn(0f, 1f)),
                0.80f to Color(0.99f, 0.74f, 0.74f, (coreAlpha * 0.44f).coerceIn(0f, 1f)),
                1.00f to Color.Transparent
            )
        } else {
            arrayOf(
                0.00f to Color(1.00f, 0.98f, 0.90f, coreAlpha.coerceIn(0f, 1f)),
                0.56f to Color(1.00f, 0.93f, 0.72f, (coreAlpha * 0.92f).coerceIn(0f, 1f)),
                0.80f to Color(0.98f, 0.79f, 0.45f, (coreAlpha * 0.44f).coerceIn(0f, 1f)),
                1.00f to Color.Transparent
            )
        }
        drawScope.drawCircle(
            brush = Brush.radialGradient(colorStops = coreStops, center = sunCenter, radius = coreR),
            radius = coreR,
            center = sunCenter
        )

        // 3. Incandescent inner solar core highlight
        drawScope.drawCircle(
            brush = Brush.radialGradient(
                0.00f to Color(1.00f, 0.98f, 0.92f, (0.32f * sunT * intensityScale).coerceIn(0f, 1f)),
                0.62f to Color(1.00f, 0.92f, 0.74f, (0.14f * sunT * intensityScale).coerceIn(0f, 1f)),
                1.00f to Color.Transparent,
                center = sunCenter,
                radius = coreR
            ),
            radius = coreR,
            center = sunCenter,
            blendMode = BlendMode.Plus
        )
    }

    private fun drawLiquidGlassCelestialLightPour(
        drawScope: DrawScope,
        fraction: Float,
        lunar: LunarPhaseState,
        frameShape: FrameShapeStyle,
        isPink: Boolean,
        phase: Float,
        opacityScale: Float
    ) {
        fun smoothstepF(e0: Float, e1: Float, x: Float): Float {
            val t = ((x - e0) / (e1 - e0)).coerceIn(0f, 1f)
            return t * t * (3f - 2f * t)
        }

        val sunWeight = smoothstepF(0.24f, 0.86f, fraction)
        val moonWeight = smoothstepF(0.66f, 0.08f, fraction)
        val w = drawScope.size.width
        val h = drawScope.size.height
        val frostScatter = 0.94f * opacityScale

        fun renderDiffuseScatter(
            srcXNorm: Float,
            weight: Float,
            core: Color,
            mid: Color,
            deep: Color,
            isMoon: Boolean
        ) {
            if (weight <= 0.005f) return
            val srcX = w * srcXNorm
            val endX = w * (0.5f + (0.5f - srcXNorm) * 0.40f)
            val scatterGain = weight * frostScatter

            // 1. Deep subsurface chromatic body pouring gently from above the top glass rim
            val originY = -h * 0.34f
            val scatterR = max(w, h) * 1.12f
            val bodyA = (if (isMoon) 0.048f else 0.058f) * scatterGain
            drawScope.withTransform({
                translate(left = srcX, top = originY)
                scale(scaleX = 1.42f, scaleY = 1.0f, pivot = Offset.Zero)
            }) {
                drawCircle(
                    brush = Brush.radialGradient(
                        0.00f to core.copy(alpha = (bodyA * 0.55f).coerceIn(0f, 1f)),
                        0.36f to mid.copy(alpha = bodyA.coerceIn(0f, 1f)),
                        0.64f to deep.copy(alpha = (bodyA * 0.48f).coerceIn(0f, 1f)),
                        0.86f to deep.copy(alpha = (bodyA * 0.10f).coerceIn(0f, 1f)),
                        1.00f to Color.Transparent,
                        center = Offset.Zero,
                        radius = scatterR
                    ),
                    radius = scatterR,
                    center = Offset.Zero
                )
            }

            // 2. Soft blurred volumetric light plumes drifting through the glass volume
            val slant = if (isMoon) (if (srcXNorm >= 0.50f) -0.18f else 0.18f) else (0.50f - srcXNorm) * 0.55f
            val plumes = listOf(
                floatArrayOf(-0.17f, -0.26f + slant, 0.13f, 0.29f, 0.76f, 0.22f),
                floatArrayOf(0.00f, slant, 0.17f, 0.35f, 0.86f, 0.28f),
                floatArrayOf(0.17f, 0.26f + slant, 0.13f, 0.29f, 0.74f, 0.21f)
            )
            val nc = drawScope.drawContext.canvas.nativeCanvas
            val plumeBlur = (min(w, h) * 0.075f).coerceIn(14f, 44f)
            val scaleFactor = if (isMoon) 0.19f else 0.21f
            plumes.forEachIndexed { idx, spec ->
                val breathe = 0.92f + 0.08f * sin(phase * 0.24f + idx * 1.5f + if (isMoon) 1f else 0f)
                val drift = sin(phase * 0.14f + idx * 1.3f) * 0.012f
                val tx = w * (srcXNorm + spec[0] + drift * 0.5f)
                val bx = w * (srcXNorm + spec[1] + drift)
                val tw = w * spec[2]
                val bw = w * spec[3]
                val y0 = -h * 0.10f
                val y1 = h * spec[4]
                val alpha = (spec[5] * scatterGain * breathe * scaleFactor).coerceIn(0f, 0.35f)
                val path = AndroidPath().apply {
                    moveTo(tx - tw, y0)
                    lineTo(tx + tw, y0)
                    quadTo((tx + bx) * 0.5f + (tw + bw) * 0.56f, (y0 + y1) * 0.52f, bx + bw, y1)
                    lineTo(bx - bw, y1)
                    quadTo((tx + bx) * 0.5f - (tw + bw) * 0.56f, (y0 + y1) * 0.52f, tx - tw, y0)
                    close()
                }
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = mid.copy(alpha = alpha).toArgb()
                    maskFilter = BlurMaskFilter(plumeBlur, BlurMaskFilter.Blur.NORMAL)
                    blendMode = android.graphics.BlendMode.SCREEN
                }
                nc.drawPath(path, paint)
            }

            // 3. Soft-light directional glass coupling
            val softA = (if (isMoon) 0.055f else 0.072f) * scatterGain
            drawScope.drawRect(
                brush = Brush.linearGradient(
                    0.00f to core.copy(alpha = (softA * 0.65f).coerceIn(0f, 1f)),
                    0.22f to mid.copy(alpha = (softA * 0.90f).coerceIn(0f, 1f)),
                    0.50f to mid.copy(alpha = (softA * 0.44f).coerceIn(0f, 1f)),
                    0.78f to deep.copy(alpha = (softA * 0.12f).coerceIn(0f, 1f)),
                    1.00f to Color.Transparent,
                    start = Offset(srcX, 0f),
                    end = Offset(endX, h * 0.80f)
                ),
                blendMode = BlendMode.Softlight
            )
        }

        if (sunWeight > 0.005f) {
            val sunX = 0.43f + 0.03f * sunWeight + sin(phase * 0.15f) * 0.008f
            if (isPink) {
                renderDiffuseScatter(
                    srcXNorm = sunX,
                    weight = sunWeight,
                    core = Color(1.00f, 0.93f, 0.92f),
                    mid = Color(0.99f, 0.69f, 0.77f),
                    deep = Color(0.92f, 0.46f, 0.62f),
                    isMoon = false
                )
            } else {
                renderDiffuseScatter(
                    srcXNorm = sunX,
                    weight = sunWeight,
                    core = Color(1.00f, 0.95f, 0.80f),
                    mid = Color(0.99f, 0.77f, 0.34f),
                    deep = Color(0.94f, 0.56f, 0.18f),
                    isMoon = false
                )
            }
        }

        if (moonWeight > 0.005f) {
            val u = (1.0 - 2.0 * lunar.normalizedCycle).toFloat()
            val spread = if (frameShape == FrameShapeStyle.CIRCLE) 0.14f else 0.19f
            val moonX = 0.50f + spread * sin(u * PI.toFloat() * 0.5f) + sin(phase * 0.13f) * 0.008f
            val phaseLum = 0.56f + 0.44f * lunar.illumination.toFloat().pow(0.72f)
            renderDiffuseScatter(
                srcXNorm = moonX,
                weight = moonWeight * phaseLum,
                core = Color(0.90f, 0.95f, 1.00f),
                mid = Color(0.54f, 0.76f, 1.00f),
                deep = Color(0.32f, 0.52f, 0.90f),
                isMoon = true
            )
        }
    }

    private fun drawAstronomicalStarfield(
        drawScope: DrawScope,
        opacity: Float,
        phase: Float,
        maxYRatio: Float,
        seedOffset: Int,
        sparkleStars: Boolean,
        avoidCenter: Offset?,
        avoidRadius: Float
    ) {
        val w = drawScope.size.width
        val h = drawScope.size.height
        val count = 42
        for (i in 0 until count) {
            val s = (i + seedOffset).toDouble()
            val h1 = sin(s * 12.9898 + 78.233) * 43758.5453
            val h2 = sin(s * 93.9898 + 67.345) * 24634.6345
            val h3 = sin(s * 41.2312 + 11.713) * 19283.4712
            val nx = (h1 - floor(h1)).toFloat()
            val ny = ((h2 - floor(h2)) * maxYRatio).toFloat()
            val nr = (h3 - floor(h3)).toFloat()

            val x = nx * w
            val y = ny * h
            if (avoidCenter != null && hypot((x - avoidCenter.x).toDouble(), (y - avoidCenter.y).toDouble()) < avoidRadius) {
                continue
            }

            val twinkle = 0.55f + 0.45f * sin(phase * (1.2f + nr * 1.8f) + i.toFloat())
            val starAlpha = (opacity * (0.35f + 0.65f * nr) * twinkle).coerceIn(0f, 1f)
            val center = Offset(x, y)

            if (sparkleStars && i % 6 == 0) {
                val haloR = (3.4f + nr * 1.6f)
                drawScope.drawCircle(
                    brush = Brush.radialGradient(
                        0f to Color(0.86f, 0.92f, 1.00f, starAlpha * 0.34f),
                        1f to Color.Transparent,
                        center = center,
                        radius = haloR
                    ),
                    radius = haloR,
                    center = center,
                    blendMode = BlendMode.Plus
                )
                val arm = 3.0f + nr * 1.6f
                val glintColor = Color(0.95f, 0.97f, 1.00f, starAlpha * 0.48f)
                drawScope.drawLine(
                    brush = Brush.horizontalGradient(
                        0f to Color.Transparent,
                        0.5f to glintColor,
                        1f to Color.Transparent,
                        startX = x - arm,
                        endX = x + arm
                    ),
                    start = Offset(x - arm, y),
                    end = Offset(x + arm, y),
                    strokeWidth = 0.8f,
                    blendMode = BlendMode.Plus
                )
                drawScope.drawLine(
                    brush = Brush.verticalGradient(
                        0f to Color.Transparent,
                        0.5f to glintColor,
                        1f to Color.Transparent,
                        startY = y - arm,
                        endY = y + arm
                    ),
                    start = Offset(x, y - arm),
                    end = Offset(x, y + arm),
                    strokeWidth = 0.8f,
                    blendMode = BlendMode.Plus
                )
                drawScope.drawCircle(
                    color = Color(0.98f, 0.99f, 1.00f, starAlpha * 0.92f),
                    radius = 1.1f + nr * 0.55f,
                    center = center
                )
            } else {
                drawScope.drawCircle(
                    color = Color(0.93f, 0.96f, 1.00f, starAlpha * 0.86f),
                    radius = 0.75f + nr * 0.95f,
                    center = center
                )
            }
        }
    }
}
