import SwiftUI
import AppKit

// MARK: - Color Interpolation Utilities

struct RGBColor {
    var r: Double
    var g: Double
    var b: Double
    var a: Double = 1.0

    var color: Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    static func lerp(_ c0: RGBColor, _ c1: RGBColor, t: Double) -> RGBColor {
        let u = min(max(t, 0), 1)
        return RGBColor(
            r: c0.r + (c1.r - c0.r) * u,
            g: c0.g + (c1.g - c0.g) * u,
            b: c0.b + (c1.b - c0.b) * u,
            a: c0.a + (c1.a - c0.a) * u
        )
    }

    static func daylight3RGB(night: RGBColor, dusk: RGBColor, dawn: RGBColor, level: Double) -> RGBColor {
        let f = min(max(level, 0), 1)
        if f < 0.5 {
            return lerp(night, dusk, t: f * 2.0)
        } else {
            return lerp(dusk, dawn, t: (f - 0.5) * 2.0)
        }
    }

    static func daylight3(night: RGBColor, dusk: RGBColor, dawn: RGBColor, level: Double) -> Color {
        daylight3RGB(night: night, dusk: dusk, dawn: dawn, level: level).color
    }
}

// MARK: - Composable Daylight & Mix-and-Match Skin Tokens

struct MountainSkinTokens {
    let style: WidgetStyleMix
    let daylight: Double // 0.0 (midnight empty) ... 1.0 (100% golden alpenglow)

    var glassDensity: Double {
        min(max(style.glassOpacity, 0.00), 1.00)
    }

    var glassRefraction: Double {
        min(max(style.glassRefraction, 0.00), 1.00)
    }

    var glassDarkness: Double {
        min(max(style.glassDarkness, 0.00), 1.00)
    }

    var isPinkAlpenglow: Bool {
        style.peak.isPinkAlpenglow
    }

    var skyTopRGB: RGBColor {
        if isPinkAlpenglow {
            switch style.renderStyle {
            case .sculptedGlass:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.04, g: 0.045, b: 0.10),
                    dusk:  RGBColor(r: 0.18, g: 0.20, b: 0.38),
                    dawn:  RGBColor(r: 0.24, g: 0.33, b: 0.56),
                    level: daylight
                )
            case .cinematicPhoto:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.04, g: 0.045, b: 0.10),
                    dusk:  RGBColor(r: 0.14, g: 0.18, b: 0.37),
                    dawn:  RGBColor(r: 0.25, g: 0.35, b: 0.59),
                    level: daylight
                )
            case .easternShanShui:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.03, g: 0.035, b: 0.075),
                    dusk:  RGBColor(r: 0.26, g: 0.26, b: 0.39),
                    dawn:  RGBColor(r: 0.30, g: 0.36, b: 0.52),
                    level: daylight
                )
            case .liquidGlass:
                let g = glassDensity
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.04, g: 0.045, b: 0.10, a: 0.14 + 0.64 * g),
                    dusk:  RGBColor(r: 0.18, g: 0.20, b: 0.38, a: 0.38 * g),
                    dawn:  RGBColor(r: 0.28, g: 0.40, b: 0.66, a: 0.28 * g),
                    level: daylight
                )
            case .thangka:
                switch style.thangkaStyle {
                case .karmaGadri:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.050, g: 0.075, b: 0.155),
                        dusk:  RGBColor(r: 0.135, g: 0.190, b: 0.355),
                        dawn:  RGBColor(r: 0.195, g: 0.325, b: 0.515),
                        level: daylight
                    )
                case .royalLapis:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.028, g: 0.035, b: 0.082),
                        dusk:  RGBColor(r: 0.075, g: 0.105, b: 0.265),
                        dawn:  RGBColor(r: 0.090, g: 0.155, b: 0.375),
                        level: daylight
                    )
                case .brocadeWave:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.042, g: 0.068, b: 0.128),
                        dusk:  RGBColor(r: 0.125, g: 0.195, b: 0.310),
                        dawn:  RGBColor(r: 0.165, g: 0.325, b: 0.445),
                        level: daylight
                    )
                }
            }
        }
        switch style.renderStyle {
        case .sculptedGlass:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.03, g: 0.05, b: 0.09),
                dusk:  RGBColor(r: 0.20, g: 0.22, b: 0.36),
                dawn:  RGBColor(r: 0.06, g: 0.22, b: 0.42),
                level: daylight
            )
        case .cinematicPhoto:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.02, g: 0.04, b: 0.08),
                dusk:  RGBColor(r: 0.09, g: 0.22, b: 0.45),
                dawn:  RGBColor(r: 0.07, g: 0.28, b: 0.52),
                level: daylight
            )
        case .easternShanShui:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.02, g: 0.03, b: 0.06),
                dusk:  RGBColor(r: 0.24, g: 0.30, b: 0.38),
                dawn:  RGBColor(r: 0.30, g: 0.45, b: 0.50),
                level: daylight
            )
        case .liquidGlass:
            // At g=0: ZERO sky fog (100% crystal clear wallpaper pass-through!); smoothly blooms with g
            let g = glassDensity
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.02, g: 0.04, b: 0.09, a: 0.14 + 0.64 * g),
                dusk:  RGBColor(r: 0.16, g: 0.20, b: 0.34, a: 0.38 * g),
                dawn:  RGBColor(r: 0.24, g: 0.46, b: 0.72, a: 0.28 * g),
                level: daylight
            )
        case .thangka:
            switch style.thangkaStyle {
            case .karmaGadri:
                // 1. 青绿佛光 · 噶玛仪轨: Airy Karma Gadri celadon-azurite zenith
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.040, g: 0.075, b: 0.145),
                    dusk:  RGBColor(r: 0.095, g: 0.215, b: 0.355),
                    dawn:  RGBColor(r: 0.175, g: 0.395, b: 0.540),
                    level: daylight
                )
            case .royalLapis:
                // 2. 深蓝鎏金 · 皇家噶玛: Deep royal lapis-lazuli indigo zenith (classic V1 ceremonial depth)
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.025, g: 0.032, b: 0.075),
                    dusk:  RGBColor(r: 0.065, g: 0.105, b: 0.255),
                    dawn:  RGBColor(r: 0.075, g: 0.145, b: 0.355),
                    level: daylight
                )
            case .brocadeWave:
                // 3. 锦缎叠浪 · 设色金唐: Luminous mineral teal-azurite zenith
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.035, g: 0.065, b: 0.115),
                    dusk:  RGBColor(r: 0.095, g: 0.200, b: 0.285),
                    dawn:  RGBColor(r: 0.135, g: 0.345, b: 0.435),
                    level: daylight
                )
            }
        }
    }

    var skyTop: Color { skyTopRGB.color }

    var skyMidRGB: RGBColor {
        if isPinkAlpenglow {
            switch style.renderStyle {
            case .sculptedGlass:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.07, g: 0.075, b: 0.15),
                    dusk:  RGBColor(r: 0.38, g: 0.30, b: 0.48),
                    dawn:  RGBColor(r: 0.54, g: 0.50, b: 0.68),
                    level: daylight
                )
            case .cinematicPhoto:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.065, g: 0.07, b: 0.14),
                    dusk:  RGBColor(r: 0.36, g: 0.30, b: 0.48),
                    dawn:  RGBColor(r: 0.51, g: 0.52, b: 0.70),
                    level: daylight
                )
            case .easternShanShui:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.05, g: 0.055, b: 0.11),
                    dusk:  RGBColor(r: 0.46, g: 0.35, b: 0.46),
                    dawn:  RGBColor(r: 0.72, g: 0.64, b: 0.72),
                    level: daylight
                )
            case .liquidGlass:
                let g = glassDensity
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.06, g: 0.065, b: 0.14, a: 0.16 + 0.62 * g),
                    dusk:  RGBColor(r: 0.38, g: 0.28, b: 0.46, a: 0.32 * g),
                    dawn:  RGBColor(r: 0.78, g: 0.74, b: 0.86, a: 0.18 * g),
                    level: daylight
                )
            case .thangka:
                switch style.thangkaStyle {
                case .karmaGadri:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.090, g: 0.125, b: 0.230),
                        dusk:  RGBColor(r: 0.255, g: 0.270, b: 0.440),
                        dawn:  RGBColor(r: 0.435, g: 0.545, b: 0.685),
                        level: daylight
                    )
                case .royalLapis:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.048, g: 0.058, b: 0.130),
                        dusk:  RGBColor(r: 0.180, g: 0.175, b: 0.345),
                        dawn:  RGBColor(r: 0.215, g: 0.265, b: 0.465),
                        level: daylight
                    )
                case .brocadeWave:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.072, g: 0.112, b: 0.195),
                        dusk:  RGBColor(r: 0.245, g: 0.285, b: 0.405),
                        dawn:  RGBColor(r: 0.380, g: 0.525, b: 0.595),
                        level: daylight
                    )
                }
            }
        }
        switch style.renderStyle {
        case .sculptedGlass:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.06, g: 0.09, b: 0.16),
                dusk:  RGBColor(r: 0.29, g: 0.26, b: 0.40),
                dawn:  RGBColor(r: 0.35, g: 0.49, b: 0.61),
                level: daylight
            )
        case .cinematicPhoto:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.05, g: 0.08, b: 0.14),
                dusk:  RGBColor(r: 0.24, g: 0.25, b: 0.38),
                dawn:  RGBColor(r: 0.22, g: 0.46, b: 0.66),
                level: daylight
            )
        case .easternShanShui:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.03, g: 0.05, b: 0.09),
                dusk:  RGBColor(r: 0.36, g: 0.31, b: 0.39),
                dawn:  RGBColor(r: 0.66, g: 0.72, b: 0.66),
                level: daylight
            )
        case .liquidGlass:
            let g = glassDensity
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.03, g: 0.06, b: 0.13, a: 0.16 + 0.62 * g),
                dusk:  RGBColor(r: 0.28, g: 0.24, b: 0.38, a: 0.32 * g),
                dawn:  RGBColor(r: 0.78, g: 0.84, b: 0.92, a: 0.18 * g),
                level: daylight
            )
        case .thangka:
            switch style.thangkaStyle {
            case .karmaGadri:
                // Signature Karma Gadri airy pale celadon-azurite sky (三青天青)
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.070, g: 0.135, b: 0.225),
                    dusk:  RGBColor(r: 0.185, g: 0.340, b: 0.455),
                    dawn:  RGBColor(r: 0.385, g: 0.615, b: 0.680),
                    level: daylight
                )
            case .royalLapis:
                // Deep sapphire-indigo mid-sky contrasting with burnished antique gold
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.042, g: 0.055, b: 0.120),
                    dusk:  RGBColor(r: 0.135, g: 0.165, b: 0.325),
                    dawn:  RGBColor(r: 0.160, g: 0.255, b: 0.435),
                    level: daylight
                )
            case .brocadeWave:
                // Luminous mineral jade-teal mid-sky
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.060, g: 0.115, b: 0.180),
                    dusk:  RGBColor(r: 0.210, g: 0.335, b: 0.390),
                    dawn:  RGBColor(r: 0.340, g: 0.545, b: 0.575),
                    level: daylight
                )
            }
        }
    }

    var skyMid: Color { skyMidRGB.color }

    var skyHorizon: Color {
        if isPinkAlpenglow {
            switch style.renderStyle {
            case .sculptedGlass:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.12, g: 0.10, b: 0.20),
                    dusk:  RGBColor(r: 0.70, g: 0.48, b: 0.56),
                    dawn:  RGBColor(r: 0.88, g: 0.69, b: 0.72),
                    level: daylight
                )
            case .cinematicPhoto:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.10, g: 0.09, b: 0.18),
                    dusk:  RGBColor(r: 0.65, g: 0.45, b: 0.54),
                    dawn:  RGBColor(r: 0.81, g: 0.65, b: 0.70),
                    level: daylight
                )
            case .easternShanShui:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.08, g: 0.07, b: 0.13),
                    dusk:  RGBColor(r: 0.70, g: 0.48, b: 0.52),
                    dawn:  RGBColor(r: 0.90, g: 0.76, b: 0.74),
                    level: daylight
                )
            case .liquidGlass:
                let g = glassDensity
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.10, g: 0.08, b: 0.16, a: 0.18 + 0.62 * g),
                    dusk:  RGBColor(r: 0.74, g: 0.50, b: 0.58, a: 0.32 * g),
                    dawn:  RGBColor(r: 0.92, g: 0.74, b: 0.74, a: 0.28 * g),
                    level: daylight
                )
            case .thangka:
                switch style.thangkaStyle {
                case .karmaGadri:
                    return RGBColor.daylight3(
                        night: RGBColor(r: 0.125, g: 0.145, b: 0.245),
                        dusk:  RGBColor(r: 0.580, g: 0.365, b: 0.445),
                        dawn:  RGBColor(r: 0.945, g: 0.795, b: 0.755),
                        level: daylight
                    )
                case .royalLapis:
                    return RGBColor.daylight3(
                        night: RGBColor(r: 0.072, g: 0.075, b: 0.155),
                        dusk:  RGBColor(r: 0.490, g: 0.275, b: 0.355),
                        dawn:  RGBColor(r: 0.855, g: 0.615, b: 0.535),
                        level: daylight
                    )
                case .brocadeWave:
                    return RGBColor.daylight3(
                        night: RGBColor(r: 0.105, g: 0.135, b: 0.215),
                        dusk:  RGBColor(r: 0.605, g: 0.375, b: 0.415),
                        dawn:  RGBColor(r: 0.935, g: 0.755, b: 0.665),
                        level: daylight
                    )
                }
            }
        }
        switch style.renderStyle {
        case .sculptedGlass:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.09, g: 0.13, b: 0.22),
                dusk:  RGBColor(r: 0.42, g: 0.33, b: 0.38),
                dawn:  RGBColor(r: 0.94, g: 0.78, b: 0.56),
                level: daylight
            )
        case .cinematicPhoto:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.07, g: 0.11, b: 0.18),
                dusk:  RGBColor(r: 0.48, g: 0.36, b: 0.38),
                dawn:  RGBColor(r: 0.95, g: 0.74, b: 0.44),
                level: daylight
            )
        case .easternShanShui:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.04, g: 0.06, b: 0.11),
                dusk:  RGBColor(r: 0.44, g: 0.33, b: 0.34),
                dawn:  RGBColor(r: 0.93, g: 0.85, b: 0.67),
                level: daylight
            )
        case .liquidGlass:
            let g = glassDensity
            return RGBColor.daylight3(
                night: RGBColor(r: 0.04, g: 0.07, b: 0.15, a: 0.18 + 0.62 * g),
                dusk:  RGBColor(r: 0.55, g: 0.40, b: 0.36, a: 0.32 * g),
                dawn:  RGBColor(r: 1.00, g: 0.84, b: 0.52, a: 0.30 * g),
                level: daylight
            )
        case .thangka:
            switch style.thangkaStyle {
            case .karmaGadri:
                // Airy mineral parchment-gold dawn horizon (宣金晓霞)
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.105, g: 0.185, b: 0.275),
                    dusk:  RGBColor(r: 0.550, g: 0.390, b: 0.375),
                    dawn:  RGBColor(r: 0.945, g: 0.855, b: 0.665),
                    level: daylight
                )
            case .royalLapis:
                // Burnished antique-gold horizon glowing below deep royal lapis sky (古金晓霞)
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.068, g: 0.082, b: 0.155),
                    dusk:  RGBColor(r: 0.440, g: 0.255, b: 0.245),
                    dawn:  RGBColor(r: 0.815, g: 0.615, b: 0.340),
                    level: daylight
                )
            case .brocadeWave:
                // Warm apricot-gold silk horizon (杏金锦霞)
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.095, g: 0.160, b: 0.220),
                    dusk:  RGBColor(r: 0.580, g: 0.375, b: 0.325),
                    dawn:  RGBColor(r: 0.925, g: 0.750, b: 0.525),
                    level: daylight
                )
            }
        }
    }

    var primaryAccent: Color {
        if isPinkAlpenglow {
            return RGBColor.daylight3(
                night: RGBColor(r: 0.68, g: 0.74, b: 0.92),
                dusk:  RGBColor(r: 0.96, g: 0.56, b: 0.66),
                dawn:  RGBColor(r: 1.00, g: 0.72, b: 0.56),
                level: daylight
            )
        }
        return RGBColor.daylight3(
            night: RGBColor(r: 0.62, g: 0.74, b: 0.90),
            dusk:  RGBColor(r: 0.96, g: 0.66, b: 0.26),
            dawn:  RGBColor(r: 1.00, g: 0.78, b: 0.32),
            level: daylight
        )
    }

    /// Luminous, background-adaptive tint for "5h" / "1w" prefix tags.
    /// - On Pure Liquid Glass: high-luminance crystal glass tint so "5h" / "1w" stays bright and crisp beside the hero numeral.
    /// - On Sculpted Glass, Photo, Shan-Shui, and Thangka: dynamically samples the upper sky directly behind the typography
    ///   (`skyTopRGB` -> `skyMidRGB` at y ≈ 0.18), lifts Rec.709 luminance for reliable legibility, preserves & enriches the
    ///   sky hue, and blends a subtle touch of the active alpenglow/moonlight highlight.
    var deepPrefixTint: Color {
        if style.renderStyle == .liquidGlass {
            if isPinkAlpenglow {
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.88, g: 0.91, b: 1.00),
                    dusk:  RGBColor(r: 0.99, g: 0.90, b: 0.94),
                    dawn:  RGBColor(r: 1.00, g: 0.95, b: 0.96),
                    level: daylight
                )
            }
            return RGBColor.daylight3(
                night: RGBColor(r: 0.86, g: 0.92, b: 1.00),
                dusk:  RGBColor(r: 0.98, g: 0.91, b: 0.80),
                dawn:  RGBColor(r: 1.00, g: 0.96, b: 0.88),
                level: daylight
            )
        }

        // Sample exact upper-sky backdrop behind the hero typography row (y ≈ 0.18 on the 0...0.92 sky gradient).
        let bg = RGBColor.lerp(skyTopRGB, skyMidRGB, t: 0.38)
        let bgL = 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b
        let targetL = min(0.88, max(0.70, bgL + 0.38))
        let chromaGain = 1.55
        let lifted = RGBColor(
            r: min(max(targetL + (bg.r - bgL) * chromaGain, 0.0), 1.0),
            g: min(max(targetL + (bg.g - bgL) * chromaGain, 0.0), 1.0),
            b: min(max(targetL + (bg.b - bgL) * chromaGain, 0.0), 1.0)
        )
        let hiMix = 0.10 + 0.07 * min(max(daylight, 0.0), 1.0)
        return RGBColor.lerp(lifted, brightHighlightRGB, t: hiMix).color
    }

    var brightHighlightRGB: RGBColor {
        if isPinkAlpenglow {
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.82, g: 0.86, b: 0.98),
                dusk:  RGBColor(r: 1.00, g: 0.78, b: 0.82),
                dawn:  RGBColor(r: 1.00, g: 0.88, b: 0.76),
                level: daylight
            )
        }
        return RGBColor.daylight3RGB(
            night: RGBColor(r: 0.78, g: 0.87, b: 0.98),
            dusk:  RGBColor(r: 1.00, g: 0.84, b: 0.48),
            dawn:  RGBColor(r: 1.00, g: 0.92, b: 0.64),
            level: daylight
        )
    }

    var brightHighlight: Color { brightHighlightRGB.color }

    var secondaryBarColor: Color {
        if isPinkAlpenglow {
            return RGBColor.daylight3(
                night: RGBColor(r: 0.48, g: 0.54, b: 0.76),
                dusk:  RGBColor(r: 0.78, g: 0.58, b: 0.78),
                dawn:  RGBColor(r: 0.94, g: 0.68, b: 0.78),
                level: daylight
            )
        }
        return RGBColor.daylight3(
            night: RGBColor(r: 0.42, g: 0.54, b: 0.70),
            dusk:  RGBColor(r: 0.68, g: 0.64, b: 0.82),
            dawn:  RGBColor(r: 0.55, g: 0.77, b: 0.90),
            level: daylight
        )
    }

    var panelCornerRadius: CGFloat {
        switch style.frameShape {
        case .squircle: return 28
        case .circle:   return 24
        case .tallCard: return 24
        }
    }

    var panelBgTop: Color {
        if isPinkAlpenglow && style.renderStyle != .liquidGlass {
            return RGBColor.daylight3(
                night: RGBColor(r: 0.05, g: 0.05, b: 0.11, a: 0.96),
                dusk:  RGBColor(r: 0.16, g: 0.11, b: 0.22, a: 0.95),
                dawn:  RGBColor(r: 0.15, g: 0.13, b: 0.25, a: 0.95),
                level: daylight
            )
        }
        switch style.renderStyle {
        case .sculptedGlass:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.05, g: 0.07, b: 0.12, a: 0.94),
                dusk:  RGBColor(r: 0.14, g: 0.14, b: 0.24, a: 0.94),
                dawn:  RGBColor(r: 0.10, g: 0.18, b: 0.30, a: 0.93),
                level: daylight
            )
        case .cinematicPhoto:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.04, g: 0.05, b: 0.09, a: 0.96),
                dusk:  RGBColor(r: 0.09, g: 0.12, b: 0.21, a: 0.96),
                dawn:  RGBColor(r: 0.09, g: 0.15, b: 0.24, a: 0.95),
                level: daylight
            )
        case .easternShanShui:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.03, g: 0.04, b: 0.07, a: 0.96),
                dusk:  RGBColor(r: 0.16, g: 0.16, b: 0.22, a: 0.95),
                dawn:  RGBColor(r: 0.17, g: 0.24, b: 0.27, a: 0.94),
                level: daylight
            )
        case .liquidGlass:
            // Smooth 60fps GPU-composited Control Center obsidian veil (0% = 0.005 hit-claim floor only;
            // 42% default = sleek translucent Control Center dark; 100% = deep smoked obsidian).
            // Driven strictly via SwiftUI/CoreGraphics alpha so NSGlassEffectView never rebuilds or flickers!
            let veil = pow(glassDarkness, 0.92)
            return Color(.sRGB, red: 0.022, green: 0.032, blue: 0.056, opacity: 0.005 + 0.50 * veil)
        case .thangka:
            switch style.thangkaStyle {
            case .karmaGadri:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.045, g: 0.085, b: 0.150, a: 0.96),
                    dusk:  RGBColor(r: 0.090, g: 0.175, b: 0.295, a: 0.95),
                    dawn:  RGBColor(r: 0.105, g: 0.230, b: 0.365, a: 0.94),
                    level: daylight
                )
            case .royalLapis:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.028, g: 0.036, b: 0.085, a: 0.97),
                    dusk:  RGBColor(r: 0.060, g: 0.095, b: 0.235, a: 0.96),
                    dawn:  RGBColor(r: 0.070, g: 0.125, b: 0.285, a: 0.95),
                    level: daylight
                )
            case .brocadeWave:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.038, g: 0.072, b: 0.115, a: 0.96),
                    dusk:  RGBColor(r: 0.080, g: 0.165, b: 0.235, a: 0.95),
                    dawn:  RGBColor(r: 0.090, g: 0.225, b: 0.295, a: 0.94),
                    level: daylight
                )
            }
        }
    }

    var panelBgBottom: Color {
        if isPinkAlpenglow && style.renderStyle != .liquidGlass {
            return RGBColor.daylight3(
                night: RGBColor(r: 0.03, g: 0.03, b: 0.06, a: 0.97),
                dusk:  RGBColor(r: 0.20, g: 0.11, b: 0.17, a: 0.97),
                dawn:  RGBColor(r: 0.24, g: 0.14, b: 0.17, a: 0.96),
                level: daylight
            )
        }
        switch style.renderStyle {
        case .sculptedGlass:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.03, g: 0.04, b: 0.07, a: 0.96),
                dusk:  RGBColor(r: 0.16, g: 0.13, b: 0.19, a: 0.96),
                dawn:  RGBColor(r: 0.24, g: 0.18, b: 0.14, a: 0.95),
                level: daylight
            )
        case .cinematicPhoto:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.02, g: 0.03, b: 0.05, a: 0.97),
                dusk:  RGBColor(r: 0.12, g: 0.10, b: 0.14, a: 0.97),
                dawn:  RGBColor(r: 0.18, g: 0.13, b: 0.10, a: 0.96),
                level: daylight
            )
        case .easternShanShui:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.02, g: 0.03, b: 0.05, a: 0.97),
                dusk:  RGBColor(r: 0.15, g: 0.12, b: 0.16, a: 0.96),
                dawn:  RGBColor(r: 0.26, g: 0.19, b: 0.15, a: 0.95),
                level: daylight
            )
        case .liquidGlass:
            let veil = pow(glassDarkness, 0.92)
            return Color(.sRGB, red: 0.014, green: 0.022, blue: 0.042, opacity: 0.005 + 0.60 * veil)
        case .thangka:
            switch style.thangkaStyle {
            case .karmaGadri:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.035, g: 0.075, b: 0.115, a: 0.97),
                    dusk:  RGBColor(r: 0.080, g: 0.175, b: 0.205, a: 0.96),
                    dawn:  RGBColor(r: 0.095, g: 0.225, b: 0.220, a: 0.95),
                    level: daylight
                )
            case .royalLapis:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.022, g: 0.028, b: 0.062, a: 0.98),
                    dusk:  RGBColor(r: 0.065, g: 0.095, b: 0.175, a: 0.96),
                    dawn:  RGBColor(r: 0.082, g: 0.135, b: 0.195, a: 0.95),
                    level: daylight
                )
            case .brocadeWave:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.032, g: 0.062, b: 0.088, a: 0.97),
                    dusk:  RGBColor(r: 0.105, g: 0.165, b: 0.165, a: 0.96),
                    dawn:  RGBColor(r: 0.135, g: 0.215, b: 0.190, a: 0.95),
                    level: daylight
                )
            }
        }
    }

    var cardSurface: Color {
        switch style.renderStyle {
        case .sculptedGlass:   return Color.white.opacity(0.085)
        case .cinematicPhoto:  return Color.white.opacity(0.065)
        case .easternShanShui: return Color.white.opacity(0.075)
        case .liquidGlass:     return Color.white.opacity(0.075)
        case .thangka:         return Color(red: 0.96, green: 0.80, blue: 0.38).opacity(0.07)
        }
    }

    var isPureLiquidGlass: Bool {
        style.renderStyle == .liquidGlass
    }

    var isThangka: Bool {
        style.renderStyle == .thangka
    }

    var thangkaStyle: ThangkaSubStyle {
        style.thangkaStyle
    }

    var starOpacity: Double {
        if daylight >= 0.45 { return 0.0 }
        return pow((0.45 - daylight) / 0.45, 1.3)
    }

    var statusCaption: String {
        if daylight <= 0.01 { return L10n.pick(zh: "极夜空山", zhHant: "極夜空山", en: "Polar Night") }
        if daylight < 0.25  { return L10n.pick(zh: "残阳将尽", zhHant: "殘陽將盡", en: "Fading Dusk") }
        if daylight < 0.60  { return L10n.pick(zh: "暮色半山", zhHant: "暮色半山", en: "Twilight Ridge") }
        if daylight < 0.92  { return L10n.pick(zh: "金光漫峰", zhHant: "金光漫峰", en: "Golden Glow") }
        return L10n.pick(zh: "日照金山", zhHant: "日照金山", en: "Alpenglow")
    }
}

// MARK: - Multi-Peak Photorealistic Texture Bundle Loader (All 11 Famous Peaks!)

struct PeakPhotoAssets {
    let golden: NSImage?
    let cold: NSImage?
    let voidSilhouette: NSImage?
    let ridgeOutline: NSImage?
    let peakTopNormalized: Double
}

struct ThangkaArtworkSet {
    let lit: NSImage?
    let twilight: NSImage?
    let night: NSImage?
}

private struct ThangkaCacheKey: Hashable {
    let peak: FamousMountainPeak
    let subStyle: ThangkaSubStyle
}

private struct PreparedThangkaSource {
    let w: Int
    let h: Int
    let rgb: [Float]       // 3 floats per pixel (un-premultiplied, edge-preserved painterly gouache)
    let alpha: [UInt8]     // 1 byte per pixel
    let lumMap: [Float]
    let wideL: [Float]
    let sobelL: [Float]
    let skyY: [Int]
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached painterly Karma Gadri real-mountain renders (LRU-capped for low memory footprint)
    private var thangkaCache: [ThangkaCacheKey: ThangkaArtworkSet] = [:]
    private var thangkaLRU: [ThangkaCacheKey] = []
    private let maxThangkaCacheEntries = 6
    private var lastPreparedPeak: FamousMountainPeak?
    private var lastPreparedGolden: PreparedThangkaSource?
    private var lastPreparedCold: PreparedThangkaSource?

    private init() {
        let candidates: [String] = [
            Bundle.main.resourcePath ?? "",
            FileManager.default.currentDirectoryPath + "/Resources"
        ]
        var found = ""
        for dir in candidates where !dir.isEmpty {
            if FileManager.default.fileExists(atPath: "\(dir)/meili_golden.png") {
                found = dir
                break
            }
        }
        self.baseDir = found

        if let data = try? Data(contentsOf: URL(fileURLWithPath: "\(found)/peaks_meta.json")),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: [String: Any]] {
            for (k, v) in json {
                if let top = v["peakTopNormalized"] as? Double {
                    metaMap[k] = top
                }
            }
        }
    }

    func assets(for peak: FamousMountainPeak) -> PeakPhotoAssets {
        if let existing = cache[peak] { return existing }
        let id = peak.rawValue
        let loaded = PeakPhotoAssets(
            golden: NSImage(contentsOfFile: "\(baseDir)/\(id)_golden.png"),
            cold: NSImage(contentsOfFile: "\(baseDir)/\(id)_cold.png"),
            voidSilhouette: NSImage(contentsOfFile: "\(baseDir)/\(id)_void.png"),
            ridgeOutline: NSImage(contentsOfFile: "\(baseDir)/\(id)_ridge.png"),
            peakTopNormalized: metaMap[id] ?? 0.35
        )
        cache[peak] = loaded
        return loaded
    }

    /// Returns cached Karma Gadri mineral-pigment painterly renders (lit daylight, cool twilight,
    /// and deep Nag-thang night) generated directly from each peak's real high-resolution alpine asset.
    func thangkaArtwork(for peak: FamousMountainPeak, subStyle: ThangkaSubStyle) -> ThangkaArtworkSet {
        let key = ThangkaCacheKey(peak: peak, subStyle: subStyle)
        if let hit = thangkaCache[key] {
            if let idx = thangkaLRU.firstIndex(of: key) {
                thangkaLRU.remove(at: idx)
            }
            thangkaLRU.append(key)
            return hit
        }

        let photo = assets(for: peak)
        if lastPreparedPeak != peak {
            lastPreparedPeak = peak
            lastPreparedGolden = photo.golden.flatMap { Self.prepareSource($0, targetDim: 448) }
            lastPreparedCold = photo.cold.flatMap { Self.prepareSource($0, targetDim: 448) }
        }

        let peakTop = Float(photo.peakTopNormalized)
        let isPink = peak.isPinkAlpenglow
        let mirrorMetrics = peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)
        let isGenyen = (peak == .genyen)

        let litImg = lastPreparedGolden.flatMap {
            Self.shadeThangkaMountain(
                source: $0,
                peakTop: peakTop,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                isGenyen: isGenyen,
                subStyle: subStyle,
                mode: 0
            )
        }
        let twilightImg = lastPreparedCold.flatMap {
            Self.shadeThangkaMountain(
                source: $0,
                peakTop: peakTop,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                isGenyen: isGenyen,
                subStyle: subStyle,
                mode: 1
            )
        }
        let nightImg = lastPreparedCold.flatMap {
            Self.shadeThangkaMountain(
                source: $0,
                peakTop: peakTop,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                isGenyen: isGenyen,
                subStyle: subStyle,
                mode: 2
            )
        }

        let built = ThangkaArtworkSet(lit: litImg, twilight: twilightImg, night: nightImg)
        thangkaCache[key] = built
        thangkaLRU.append(key)
        while thangkaLRU.count > maxThangkaCacheEntries {
            let evicted = thangkaLRU.removeFirst()
            thangkaCache.removeValue(forKey: evicted)
        }
        return built
    }

    // MARK: - Painterly Karma Gadri Mineral-Pigment Real-Mountain Shader

    @inline(__always)
    private static func clampf(_ x: Float, _ lo: Float, _ hi: Float) -> Float {
        x < lo ? lo : (x > hi ? hi : x)
    }

    @inline(__always)
    private static func lerpf(_ a: Float, _ b: Float, _ t: Float) -> Float {
        a + (b - a) * t
    }

    @inline(__always)
    private static func smoothstepf(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        let t = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)
    }

    @inline(__always)
    private static func fastExpNeg(_ x: Float) -> Float {
        let d: Float = 1.0 + x + 0.48 * x * x + 0.16 * x * x * x
        return 1.0 / d
    }

    private static func bilateral1D(
        src: [Float],
        dst: inout [Float],
        alpha: [UInt8],
        w: Int,
        h: Int,
        radius: Int,
        sigmaS: Float,
        sigmaR: Float,
        vertical: Bool
    ) {
        let inv2s: Float = 0.5 / (sigmaS * sigmaS)
        let inv2r: Float = 0.5 / (sigmaR * sigmaR)
        var spW = [Float](repeating: 1.0, count: radius + 1)
        for k in 0...radius {
            spW[k] = exp(-Float(k * k) * inv2s)
        }

        src.withUnsafeBufferPointer { sPtr in
            dst.withUnsafeMutableBufferPointer { dPtr in
                alpha.withUnsafeBufferPointer { aPtr in
                    for y in 0..<h {
                        let rowBase = y * w
                        for x in 0..<w {
                            let idx = rowBase + x
                            let p3 = idx * 3
                            if aPtr[idx] < 6 {
                                dPtr[p3 + 0] = sPtr[p3 + 0]
                                dPtr[p3 + 1] = sPtr[p3 + 1]
                                dPtr[p3 + 2] = sPtr[p3 + 2]
                                continue
                            }
                            let cr = sPtr[p3 + 0]
                            let cg = sPtr[p3 + 1]
                            let cb = sPtr[p3 + 2]
                            var sr = cr
                            var sg = cg
                            var sb = cb
                            var sw: Float = 1.0

                            for d in -radius...radius where d != 0 {
                                let nx = vertical ? x : (x + d)
                                let ny = vertical ? (y + d) : y
                                if nx < 0 || nx >= w || ny < 0 || ny >= h { continue }
                                let nidx = ny * w + nx
                                if aPtr[nidx] < 24 { continue }
                                let np3 = nidx * 3
                                let nr = sPtr[np3 + 0]
                                let ng = sPtr[np3 + 1]
                                let nb = sPtr[np3 + 2]
                                let dr = nr - cr
                                let dg = ng - cg
                                let db = nb - cb
                                let col2 = (dr * dr + dg * dg + db * db) * inv2r
                                let wt = spW[d < 0 ? -d : d] * fastExpNeg(col2)
                                sr += nr * wt
                                sg += ng * wt
                                sb += nb * wt
                                sw += wt
                            }
                            let invW: Float = 1.0 / sw
                            dPtr[p3 + 0] = sr * invW
                            dPtr[p3 + 1] = sg * invW
                            dPtr[p3 + 2] = sb * invW
                        }
                    }
                }
            }
        }
    }

    private static func boxBlur1D(
        src: [Float],
        dst: inout [Float],
        alpha: [UInt8],
        w: Int,
        h: Int,
        radius: Int,
        vertical: Bool
    ) {
        src.withUnsafeBufferPointer { sPtr in
            dst.withUnsafeMutableBufferPointer { dPtr in
                alpha.withUnsafeBufferPointer { aPtr in
                    for y in 0..<h {
                        let rowBase = y * w
                        for x in 0..<w {
                            let idx = rowBase + x
                            if aPtr[idx] < 6 {
                                dPtr[idx] = sPtr[idx]
                                continue
                            }
                            var sum: Float = 0.0
                            var cnt: Int = 0
                            for d in -radius...radius {
                                let nx = vertical ? x : (x + d)
                                let ny = vertical ? (y + d) : y
                                if nx < 0 || nx >= w || ny < 0 || ny >= h { continue }
                                let nidx = ny * w + nx
                                if aPtr[nidx] < 24 { continue }
                                sum += sPtr[nidx]
                                cnt += 1
                            }
                            dPtr[idx] = cnt > 0 ? (sum / Float(cnt)) : sPtr[idx]
                        }
                    }
                }
            }
        }
    }

    private static func prepareSource(_ image: NSImage, targetDim: Int) -> PreparedThangkaSource? {
        guard let cgImg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = targetDim
        let h = targetDim
        let n = w * h
        let cs = CGColorSpaceCreateDeviceRGB()

        var raw = [UInt8](repeating: 0, count: n * 4)
        let drawn: Bool = raw.withUnsafeMutableBytes { ptr in
            guard let base = ptr.baseAddress,
                  let ctx = CGContext(
                    data: base,
                    width: w,
                    height: h,
                    bitsPerComponent: 8,
                    bytesPerRow: w * 4,
                    space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  ) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { return nil }

        var bufA = [Float](repeating: 0, count: n * 3)
        var bufB = [Float](repeating: 0, count: n * 3)
        var alpha = [UInt8](repeating: 0, count: n)

        raw.withUnsafeBufferPointer { rPtr in
            bufA.withUnsafeMutableBufferPointer { aBuf in
                alpha.withUnsafeMutableBufferPointer { alPtr in
                    for i in 0..<n {
                        let o = i * 4
                        let aByte = rPtr[o + 3]
                        alPtr[i] = aByte
                        if aByte >= 4 {
                            let invA: Float = 255.0 / Float(aByte)
                            let p3 = i * 3
                            aBuf[p3 + 0] = min(1.0, (Float(rPtr[o + 0]) / 255.0) * invA)
                            aBuf[p3 + 1] = min(1.0, (Float(rPtr[o + 1]) / 255.0) * invA)
                            aBuf[p3 + 2] = min(1.0, (Float(rPtr[o + 2]) / 255.0) * invA)
                        }
                    }
                }
            }
        }

        // Two separable passes of edge-preserving mineral-gouache smoothing (melts camera noise, keeps ridges razor-crisp)
        bilateral1D(src: bufA, dst: &bufB, alpha: alpha, w: w, h: h, radius: 3, sigmaS: 2.2, sigmaR: 0.11, vertical: false)
        bilateral1D(src: bufB, dst: &bufA, alpha: alpha, w: w, h: h, radius: 3, sigmaS: 2.2, sigmaR: 0.11, vertical: true)
        bilateral1D(src: bufA, dst: &bufB, alpha: alpha, w: w, h: h, radius: 2, sigmaS: 1.6, sigmaR: 0.08, vertical: false)
        bilateral1D(src: bufB, dst: &bufA, alpha: alpha, w: w, h: h, radius: 2, sigmaS: 1.6, sigmaR: 0.08, vertical: true)

        var lumMap = [Float](repeating: 0, count: n)
        var tmpL = [Float](repeating: 0, count: n)
        var sobelL = [Float](repeating: 0, count: n)
        var wideL = [Float](repeating: 0, count: n)

        bufA.withUnsafeBufferPointer { aBuf in
            lumMap.withUnsafeMutableBufferPointer { lPtr in
                for i in 0..<n {
                    let p3 = i * 3
                    lPtr[i] = 0.299 * aBuf[p3 + 0] + 0.587 * aBuf[p3 + 1] + 0.114 * aBuf[p3 + 2]
                }
            }
        }

        boxBlur1D(src: lumMap, dst: &tmpL, alpha: alpha, w: w, h: h, radius: 1, vertical: false)
        boxBlur1D(src: tmpL, dst: &sobelL, alpha: alpha, w: w, h: h, radius: 1, vertical: true)
        boxBlur1D(src: sobelL, dst: &tmpL, alpha: alpha, w: w, h: h, radius: 9, vertical: false)
        boxBlur1D(src: tmpL, dst: &wideL, alpha: alpha, w: w, h: h, radius: 9, vertical: true)

        // Exact alpha-derived mountain skyline per column (free of noisy lower-edge ridge artifacts)
        var skyY = [Int](repeating: h, count: w)
        alpha.withUnsafeBufferPointer { alPtr in
            for x in 0..<w {
                for y in 0..<h {
                    if alPtr[y * w + x] >= 120 {
                        skyY[x] = y
                        break
                    }
                }
            }
        }

        return PreparedThangkaSource(
            w: w,
            h: h,
            rgb: bufA,
            alpha: alpha,
            lumMap: lumMap,
            wideL: wideL,
            sobelL: sobelL,
            skyY: skyY
        )
    }

    /// Maps a prepared real alpine mountain into Karma Gadri mineral pigments:
    /// mode 0 = Lit Daylight Karma Gadri, mode 1 = Twilight Cool Azurite Snow, mode 2 = Deep Night Nag-thang Black-Gold.
    private static func shadeThangkaMountain(
        source: PreparedThangkaSource,
        peakTop: Float,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        isGenyen: Bool,
        subStyle: ThangkaSubStyle,
        mode: Int
    ) -> NSImage? {
        let w = source.w
        let h = source.h
        let n = w * h
        let styleIdx: Int = (subStyle == .royalLapis) ? 1 : ((subStyle == .brocadeWave) ? 2 : 0)
        let royalFlag: Float = (styleIdx == 1) ? 1.0 : 0.0

        var outBytes = [UInt8](repeating: 0, count: n * 4)

        source.rgb.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                source.lumMap.withUnsafeBufferPointer { lumPtr in
                    source.wideL.withUnsafeBufferPointer { widePtr in
                        source.sobelL.withUnsafeBufferPointer { sobelPtr in
                            source.skyY.withUnsafeBufferPointer { skyPtr in
                                outBytes.withUnsafeMutableBufferPointer { outPtr in
                                    Self.runThangkaShadeLoop(
                                        rgbPtr: rgbPtr,
                                        aPtr: aPtr,
                                        lumPtr: lumPtr,
                                        widePtr: widePtr,
                                        sobelPtr: sobelPtr,
                                        skyPtr: skyPtr,
                                        outPtr: outPtr,
                                        w: w,
                                        h: h,
                                        peakTop: peakTop,
                                        isPink: isPink,
                                        isMirrorLake: isMirrorLake,
                                        shoreNorm: shoreNorm,
                                        isGenyen: isGenyen,
                                        styleIdx: styleIdx,
                                        royalFlag: royalFlag,
                                        mode: mode
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        let data = Data(outBytes)
        guard let provider = CGDataProvider(data: data as CFData),
              let outCG = CGImage(
                width: w,
                height: h,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: w * 4,
                space: cs,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else { return nil }
        return NSImage(cgImage: outCG, size: NSSize(width: w, height: h))
    }

    private static func runThangkaShadeLoop(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        lumPtr: UnsafeBufferPointer<Float>,
        widePtr: UnsafeBufferPointer<Float>,
        sobelPtr: UnsafeBufferPointer<Float>,
        skyPtr: UnsafeBufferPointer<Int>,
        outPtr: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        peakTop: Float,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        isGenyen: Bool,
        styleIdx: Int,
        royalFlag: Float,
        mode: Int
    ) {
        let invH: Float = 1.0 / Float(h)
        let invW: Float = 1.0 / Float(w)
        let denomY: Float = max(0.15, 1.0 - peakTop)

        for y in 0..<h {
            let ny = Float(y) * invH
            let relY = clampf((ny - peakTop) / denomY, 0.0, 1.0)
            let rowBase = y * w
            let heightFade: Float = 1.0 - smoothstepf(0.76, 0.90, ny)

            for x in 0..<w {
                let i = rowBase + x
                let aByte = aPtr[i]
                if aByte < 2 { continue }

                let p3 = i * 3
                let r = rgbPtr[p3 + 0]
                let g = rgbPtr[p3 + 1]
                let b = rgbPtr[p3 + 2]
                let lum = lumPtr[i]
                let warmth = r - b
                let redness = r - g

                // Local 3D relief micro-sculpting (keeps fluted snow/ice walls vivid even on bright Gongga)
                let localRelief = clampf((lum - widePtr[i]) * 2.15, -0.32, 0.24)
                let brightPull = smoothstepf(0.70, 0.96, lum) * 0.12
                let sculptedLum = clampf(lum - brightPull + localRelief * 0.85, 0.0, 1.0)
                let lifted = pow(sculptedLum, Float(0.88))
                let tLum = clampf(lifted * lifted * (3.0 - 2.0 * lifted) * 0.34 + lifted * 0.66, 0.0, 1.0)

                // Clean major-ridge Sobel magnitude on pre-smoothed luminance
                var ridgeStr: Float = 0.0
                if x > 2 && x < w - 3 && y > 2 && y < h - 3
                    && aPtr[(y - 2) * w + x] > 200 && aPtr[(y + 2) * w + x] > 200
                    && aPtr[rowBase + x - 2] > 200 && aPtr[rowBase + x + 2] > 200 {
                    let rUp = (y - 1) * w
                    let rDn = (y + 1) * w
                    let tl = sobelPtr[rUp + x - 1], tc = sobelPtr[rUp + x], tr = sobelPtr[rUp + x + 1]
                    let ml = sobelPtr[rowBase + x - 1], mr = sobelPtr[rowBase + x + 1]
                    let bl = sobelPtr[rDn + x - 1], bc = sobelPtr[rDn + x], br = sobelPtr[rDn + x + 1]
                    let gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br
                    let gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br
                    let grad = sqrt(gx * gx + gy * gy)
                    ridgeStr = smoothstepf(0.28, 0.84, grad)
                }

                var outR: Float = 0.0
                var outG: Float = 0.0
                var outB: Float = 0.0

                if mode == 0 {
                    // === LIT DAYLIGHT KARMA GADRI MINERAL PAINTING ===
                    if isMirrorLake && ny > shoreNorm {
                        let warmRefl = smoothstepf(0.05, 0.28, warmth) * smoothstepf(0.20, 0.68, lum)
                        let wR = lerpf(0.05, 0.20, tLum)
                        let wG = lerpf(0.21, 0.56, tLum)
                        let wB = lerpf(0.32, 0.62, tLum)
                        let gR = isPink ? lerpf(0.86, 1.00, tLum) : lerpf(0.84, 1.00, tLum)
                        let gG = isPink ? lerpf(0.56, 0.88, tLum) : lerpf(0.62, 0.90, tLum)
                        let gB = isPink ? lerpf(0.58, 0.76, tLum) : lerpf(0.26, 0.58, tLum)
                        outR = lerpf(wR, gR, warmRefl)
                        outG = lerpf(wG, gG, warmRefl)
                        outB = lerpf(wB, gB, warmRefl)
                    } else {
                        // 1. Sunlit 24K Mineral Gold (or Coral-Lotus Rose for Chomolonzo)
                        var goldR: Float = 0.0
                        var goldG: Float = 0.0
                        var goldB: Float = 0.0
                        if isPink {
                            if tLum > 0.64 {
                                let u = (tLum - 0.64) / 0.36
                                goldR = lerpf(0.95, 1.00, u)
                                goldG = lerpf(0.60, 0.92, u)
                                goldB = lerpf(0.60, 0.74, u)
                            } else if tLum > 0.28 {
                                let u = (tLum - 0.28) / 0.36
                                goldR = lerpf(0.46, 0.95, u)
                                goldG = lerpf(0.26, 0.60, u)
                                goldB = lerpf(0.38, 0.60, u)
                            } else {
                                let u = tLum / 0.28
                                goldR = lerpf(0.14, 0.46, u)
                                goldG = lerpf(0.14, 0.26, u)
                                goldB = lerpf(0.26, 0.38, u)
                            }
                        } else {
                            let midG = lerpf(0.78, 0.72, royalFlag)
                            let topG = lerpf(0.95, 0.92, royalFlag)
                            let midB = lerpf(0.36, 0.24, royalFlag)
                            let topB = lerpf(0.74, 0.58, royalFlag)
                            let lowG = lerpf(0.45, 0.40, royalFlag)
                            let lowB = lerpf(0.19, 0.13, royalFlag)
                            if tLum > 0.80 {
                                let u = (tLum - 0.80) / 0.20
                                goldR = lerpf(0.97, 1.00, u)
                                goldG = lerpf(midG, topG, u)
                                goldB = lerpf(midB, topB, u)
                            } else if tLum > 0.44 {
                                let u = (tLum - 0.44) / 0.36
                                goldR = lerpf(0.70, 0.97, u)
                                goldG = lerpf(lowG, midG, u)
                                goldB = lerpf(lowB, midB, u)
                            } else if tLum > 0.20 {
                                let u = (tLum - 0.20) / 0.24
                                goldR = lerpf(0.26, 0.70, u)
                                goldG = lerpf(0.21, lowG, u)
                                goldB = lerpf(0.24, lowB, u)
                            } else {
                                let u = tLum / 0.20
                                goldR = lerpf(0.08, 0.26, u)
                                goldG = lerpf(0.15, 0.21, u)
                                goldB = lerpf(0.24, 0.24, u)
                            }
                            // Sculpt warm ochre-umber crevices inside bright sunlit walls
                            if localRelief < -0.015 && lum > 0.50 {
                                let crev = clampf((-localRelief - 0.015) * 3.0, 0.0, 0.55)
                                goldR = lerpf(goldR, 0.56, crev)
                                goldG = lerpf(goldG, 0.36, crev)
                                goldB = lerpf(goldB, 0.20, crev)
                            }
                        }

                        // 2. Cool alpine snow & glaciers: Karma Gadri Mineral Azurite Blue & Gesso-White
                        let azMidR = lerpf(0.42, 0.30, royalFlag)
                        let azMidG = lerpf(0.69, 0.57, royalFlag)
                        let azMidB = lerpf(0.83, 0.80, royalFlag)
                        let azLowR = lerpf(0.15, 0.10, royalFlag)
                        let azLowG = lerpf(0.34, 0.25, royalFlag)
                        let azLowB = lerpf(0.52, 0.50, royalFlag)
                        var azR: Float = 0.0
                        var azG: Float = 0.0
                        var azB: Float = 0.0
                        if tLum > 0.64 {
                            let u = (tLum - 0.64) / 0.36
                            azR = lerpf(azMidR, 0.92, u)
                            azG = lerpf(azMidG, 0.96, u)
                            azB = lerpf(azMidB, 0.97, u)
                        } else if tLum > 0.24 {
                            let u = (tLum - 0.24) / 0.40
                            azR = lerpf(azLowR, azMidR, u)
                            azG = lerpf(azLowG, azMidG, u)
                            azB = lerpf(azLowB, azMidB, u)
                        } else {
                            let u = tLum / 0.24
                            azR = lerpf(0.06, azLowR, u)
                            azG = lerpf(0.17, azLowG, u)
                            azB = lerpf(0.28, azLowB, u)
                        }

                        // 3. Lower foothills: Iconic Karma Gadri Peacock Malachite Green
                        var malR: Float = 0.0
                        var malG: Float = 0.0
                        var malB: Float = 0.0
                        if tLum > 0.52 {
                            let u = (tLum - 0.52) / 0.48
                            malR = lerpf(0.24, 0.62, u)
                            malG = lerpf(0.63, 0.84, u)
                            malB = lerpf(0.50, 0.72, u)
                        } else if tLum > 0.20 {
                            let u = (tLum - 0.20) / 0.32
                            malR = lerpf(0.08, 0.24, u)
                            malG = lerpf(0.36, 0.63, u)
                            malB = lerpf(0.31, 0.50, u)
                        } else {
                            let u = tLum / 0.20
                            malR = lerpf(0.04, 0.08, u)
                            malG = lerpf(0.17, 0.36, u)
                            malB = lerpf(0.20, 0.31, u)
                        }

                        let malStart: Float = isMirrorLake ? 0.22 : 0.46
                        let malEnd: Float = isMirrorLake ? 0.50 : 0.76
                        var malZone = smoothstepf(malStart, malEnd, relY)
                        if isMirrorLake { malZone *= 0.68 }

                        let valleyFogSuppress: Float = (!isMirrorLake && !isGenyen)
                            ? (1.0 - smoothstepf(0.76, 0.88, relY) * 0.78)
                            : 1.0
                        let warmWeight = smoothstepf(0.06, 0.28, warmth) * smoothstepf(0.16, 0.46, lum) * valleyFogSuppress
                        let coolR = lerpf(azR, malR, malZone)
                        let coolG = lerpf(azG, malG, malZone)
                        let coolB = lerpf(azB, malB, malZone)

                        outR = lerpf(coolR, goldR, warmWeight)
                        outG = lerpf(coolG, goldG, warmWeight)
                        outB = lerpf(coolB, goldB, warmWeight)

                        // 4. Restrained ~8% Tibetan Mineral Crimson kiss strictly on warm reddish granite crags
                        let elevBand = smoothstepf(0.34, 0.48, relY) * (1.0 - smoothstepf(0.68, 0.80, relY))
                        let rockRed = smoothstepf(0.045, 0.16, redness) * smoothstepf(0.08, 0.24, warmth)
                        let rockLum = smoothstepf(0.14, 0.28, lum) * (1.0 - smoothstepf(0.42, 0.58, lum))
                        let crimsonMask = elevBand * rockRed * rockLum * 0.58
                        if crimsonMask > 0.01 {
                            let cU = clampf(sculptedLum * 1.75, 0.0, 1.0)
                            outR = lerpf(outR, lerpf(0.50, 0.82, cU), crimsonMask)
                            outG = lerpf(outG, lerpf(0.13, 0.25, cU), crimsonMask)
                            outB = lerpf(outB, lerpf(0.15, 0.24, cU), crimsonMask)
                        }

                        // Seamless Genyen Zeba Malachite Meadow + Ancient Pine Lone Cypress
                        if isGenyen && ny > 0.638 {
                            let meadowBlend = smoothstepf(0.638, 0.672, ny)
                            let isTree = 1.0 - smoothstepf(0.14, 0.28, lum)
                            var mR = lerpf(0.06, 0.36, tLum)
                            var mG = lerpf(0.26, 0.72, tLum)
                            var mB = lerpf(0.20, 0.44, tLum)
                            let sunKiss = smoothstepf(0.35, 0.75, lum) * smoothstepf(0.06, 0.24, warmth) * 0.36
                            mR = lerpf(mR, 0.78, sunKiss)
                            mG = lerpf(mG, 0.72, sunKiss)
                            mB = lerpf(mB, 0.34, sunKiss)
                            mR = lerpf(mR, 0.05, isTree * 0.70)
                            mG = lerpf(mG, 0.22, isTree * 0.70)
                            mB = lerpf(mB, 0.17, isTree * 0.70)
                            outR = lerpf(outR, mR, meadowBlend)
                            outG = lerpf(outG, mG, meadowBlend)
                            outB = lerpf(outB, mB, meadowBlend)
                        }

                        // 5. Airy Karma Gadri celadon-pearl lower valley mist
                        if !isMirrorLake && !isGenyen && relY > 0.78 && lum > 0.34 {
                            let mistMask = smoothstepf(0.78, 0.92, relY) * smoothstepf(0.34, 0.62, lum) * 0.58
                            outR = lerpf(outR, 0.88, mistMask)
                            outG = lerpf(outG, 0.92, mistMask)
                            outB = lerpf(outB, 0.88, mistMask)
                        }

                        // 6. Clean Major-Ridge Brushwork (24K gold sunlit ridges, mineral-indigo ink shadow ridges)
                        if ridgeStr > 0.01 && !(isGenyen && ny > 0.64) {
                            let goldRidgeBoost: Float = (styleIdx == 1) ? 0.52 : ((styleIdx == 2) ? 0.48 : 0.32)
                            let isSunRidge = smoothstepf(0.38, 0.72, lum) * (0.45 + 0.55 * warmWeight)
                            let gLine = ridgeStr * isSunRidge * goldRidgeBoost
                            let rGoldG: Float = (styleIdx == 1) ? 0.86 : 0.92
                            let rGoldB: Float = (styleIdx == 1) ? 0.42 : 0.62
                            outR = lerpf(outR, 1.00, gLine)
                            outG = lerpf(outG, rGoldG, gLine)
                            outB = lerpf(outB, rGoldB, gLine)

                            let inkLine = ridgeStr * (1.0 - isSunRidge) * 0.24
                            outR = lerpf(outR, 0.05, inkLine)
                            outG = lerpf(outG, 0.13, inkLine)
                            outB = lerpf(outB, 0.24, inkLine)
                        }
                    }
                } else if mode == 1 {
                    // === TWILIGHT UNLIT: COOL KARMA GADRI GESSO-WHITE & AZURITE SNOW ===
                    let royalCool: Float = (styleIdx == 1) ? 0.86 : 1.0
                    if tLum > 0.60 {
                        let u = (tLum - 0.60) / 0.40
                        outR = lerpf(0.46 * royalCool, 0.92, u)
                        outG = lerpf(0.65 * royalCool, 0.95, u)
                        outB = lerpf(0.80, 0.97, u)
                    } else if tLum > 0.24 {
                        let u = (tLum - 0.24) / 0.36
                        outR = lerpf(0.14 * royalCool, 0.46 * royalCool, u)
                        outG = lerpf(0.28 * royalCool, 0.65 * royalCool, u)
                        outB = lerpf(0.46, 0.80, u)
                    } else {
                        let u = tLum / 0.24
                        outR = lerpf(0.05, 0.14 * royalCool, u)
                        outG = lerpf(0.11, 0.28 * royalCool, u)
                        outB = lerpf(0.22, 0.46, u)
                    }
                    if ridgeStr > 0.01 {
                        let gLine = ridgeStr * smoothstepf(0.46, 0.80, lum) * 0.26
                        outR = lerpf(outR, 0.98, gLine)
                        outG = lerpf(outG, 0.88, gLine)
                        outB = lerpf(outB, 0.60, gLine)
                    }
                } else {
                    // === DEEP NIGHT NAG-THANG: OBSIDIAN-INDIGO MOONLIT RELIEF + 24K GOLD RIDGES ===
                    if tLum > 0.60 {
                        let u = (tLum - 0.60) / 0.40
                        outR = lerpf(0.14, 0.44, u)
                        outG = lerpf(0.22, 0.54, u)
                        outB = lerpf(0.36, 0.68, u)
                    } else if tLum > 0.25 {
                        let u = (tLum - 0.25) / 0.35
                        outR = lerpf(0.04, 0.14, u)
                        outG = lerpf(0.08, 0.22, u)
                        outB = lerpf(0.16, 0.36, u)
                    } else {
                        let u = tLum / 0.25
                        outR = lerpf(0.02, 0.04, u)
                        outG = lerpf(0.04, 0.08, u)
                        outB = lerpf(0.08, 0.16, u)
                    }
                    if ridgeStr > 0.01 && ny < 0.84 {
                        let gLine = ridgeStr * smoothstepf(0.42, 0.78, sobelPtr[i]) * 0.48
                        outR = lerpf(outR, 0.96, gLine)
                        outG = lerpf(outG, 0.80, gLine)
                        outB = lerpf(outB, 0.40, gLine)
                    }
                }

                // 7. Pixel-Exact 24K Gold Skyline Rim directly from alpha silhouette
                let sy = skyPtr[x]
                if sy < h - 4 {
                    let dy = Float(y - sy)
                    if dy >= 0.0 && dy < 5.0 {
                        let syL = (x > 1) ? skyPtr[x - 2] : sy
                        let syR = (x < w - 2) ? skyPtr[x + 2] : sy
                        let slope = abs(Float(syR - syL)) * 0.25
                        let baseThick: Float = (styleIdx == 1) ? 2.4 : ((styleIdx == 2) ? 2.1 : 1.85)
                        let thickness = baseThick * sqrt(1.0 + slope * slope)
                        let nx = Float(x) * invW
                        let edgeFade = smoothstepf(0.01, 0.12, nx) * (1.0 - smoothstepf(0.88, 0.99, nx))
                        if dy < thickness {
                            let tRim = 1.0 - dy / thickness
                            let rimAlpha = clampf(tRim * 1.15, 0.0, 1.0) * (0.45 + 0.55 * edgeFade) * heightFade
                            let gG: Float = (styleIdx == 1 || mode == 2) ? 0.86 : 0.93
                            let gB: Float = (styleIdx == 1 || mode == 2) ? 0.44 : 0.66
                            outR = lerpf(outR, 1.00, rimAlpha * 0.92)
                            outG = lerpf(outG, gG, rimAlpha * 0.92)
                            outB = lerpf(outB, gB, rimAlpha * 0.92)
                        } else if dy < thickness + 1.5 {
                            let tInk = (1.0 - (dy - thickness) / 1.5) * 0.34 * heightFade
                            outR = lerpf(outR, 0.05, tInk)
                            outG = lerpf(outG, 0.12, tInk)
                            outB = lerpf(outB, 0.22, tInk)
                        }
                    }
                }

                // Write premultiplied RGBA matching CGImageAlphaInfo.premultipliedLast
                let aF = Float(aByte) / 255.0
                let o = i * 4
                outPtr[o + 0] = UInt8(clampf(outR * aF * 255.0 + 0.5, 0.0, 255.0))
                outPtr[o + 1] = UInt8(clampf(outG * aF * 255.0 + 0.5, 0.0, 255.0))
                outPtr[o + 2] = UInt8(clampf(outB * aF * 255.0 + 0.5, 0.0, 255.0))
                outPtr[o + 3] = aByte
            }
        }
    }
}
