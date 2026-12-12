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
    let thangkaBase: NSImage?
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

private struct PreparedThangkaBase {
    let w: Int
    let h: Int
    let rgb: [Float]      // 3 floats per pixel (un-premultiplied crisp Nano Banana base)
    let alpha: [UInt8]    // 1 byte per pixel
    let lum: [Float]      // 1 float per pixel (Rec.601 luminance)
    let skyY: [Int]       // 1 int per column (exact alpha mountain skyline)
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached Karma Gadri & Nag-thang re-lit renders derived from dedicated Nano Banana base art (LRU-capped)
    private var thangkaCache: [ThangkaCacheKey: ThangkaArtworkSet] = [:]
    private var thangkaLRU: [ThangkaCacheKey] = []
    private let maxThangkaCacheEntries = 6
    private var lastPreparedPeak: FamousMountainPeak?
    private var lastPreparedBase: PreparedThangkaBase?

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
            thangkaBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_thangka.png"),
            peakTopNormalized: metaMap[id] ?? 0.35
        )
        cache[peak] = loaded
        return loaded
    }

    /// Returns cached Karma Gadri daylight, cool azurite twilight, and deep Nag-thang Black-Gold
    /// renders derived cleanly with zero blur from each peak's dedicated hand-painted `<peak>_thangka.png` base.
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
        guard let baseImage = photo.thangkaBase ?? photo.golden else {
            return ThangkaArtworkSet(lit: photo.golden, twilight: photo.cold, night: photo.cold)
        }

        if lastPreparedPeak != peak {
            lastPreparedPeak = peak
            lastPreparedBase = Self.prepareBase(baseImage, targetDim: 576)
        }

        let isPink = peak.isPinkAlpenglow
        let mirrorMetrics = peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)

        // For pure Karma Gadri on standard gold peaks, preserve native full-resolution Nano Banana base untouched!
        let litImg: NSImage?
        if subStyle == .karmaGadri && !isPink && photo.thangkaBase != nil {
            litImg = photo.thangkaBase
        } else {
            litImg = lastPreparedBase.flatMap {
                Self.relightThangkaBase(
                    source: $0,
                    isPink: isPink,
                    isMirrorLake: isMirrorLake,
                    shoreNorm: shoreNorm,
                    subStyle: subStyle,
                    mode: 0
                )
            } ?? baseImage
        }

        let twilightImg = lastPreparedBase.flatMap {
            Self.relightThangkaBase(
                source: $0,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                subStyle: subStyle,
                mode: 1
            )
        } ?? photo.cold

        let nightImg = lastPreparedBase.flatMap {
            Self.relightThangkaBase(
                source: $0,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                subStyle: subStyle,
                mode: 2
            )
        } ?? photo.cold

        let built = ThangkaArtworkSet(lit: litImg, twilight: twilightImg, night: nightImg)
        thangkaCache[key] = built
        thangkaLRU.append(key)
        while thangkaLRU.count > maxThangkaCacheEntries {
            let evicted = thangkaLRU.removeFirst()
            thangkaCache.removeValue(forKey: evicted)
        }
        return built
    }

    // MARK: - Zero-Blur Nano Banana Thangka Re-Lighting Engine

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

    private static func prepareBase(_ image: NSImage, targetDim: Int) -> PreparedThangkaBase? {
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

        var rgb = [Float](repeating: 0, count: n * 3)
        var alpha = [UInt8](repeating: 0, count: n)
        var lum = [Float](repeating: 0, count: n)

        raw.withUnsafeBufferPointer { rPtr in
            rgb.withUnsafeMutableBufferPointer { rgbPtr in
                alpha.withUnsafeMutableBufferPointer { alPtr in
                    lum.withUnsafeMutableBufferPointer { lPtr in
                        for i in 0..<n {
                            let o = i * 4
                            let aByte = rPtr[o + 3]
                            alPtr[i] = aByte
                            if aByte >= 4 {
                                let invA: Float = 255.0 / Float(aByte)
                                let p3 = i * 3
                                let r = min(1.0, (Float(rPtr[o + 0]) / 255.0) * invA)
                                let g = min(1.0, (Float(rPtr[o + 1]) / 255.0) * invA)
                                let b = min(1.0, (Float(rPtr[o + 2]) / 255.0) * invA)
                                rgbPtr[p3 + 0] = r
                                rgbPtr[p3 + 1] = g
                                rgbPtr[p3 + 2] = b
                                lPtr[i] = 0.299 * r + 0.587 * g + 0.114 * b
                            }
                        }
                    }
                }
            }
        }

        // Exact alpha-derived mountain skyline per column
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

        return PreparedThangkaBase(w: w, h: h, rgb: rgb, alpha: alpha, lum: lum, skyY: skyY)
    }

    /// Re-lights a crisp Nano Banana Karma Gadri base painting with ZERO blur:
    /// mode 0 = School-graded Lit Daylight, mode 1 = Cool Azurite-Gesso Twilight, mode 2 = Nag-thang Black-Gold Night.
    private static func relightThangkaBase(
        source: PreparedThangkaBase,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        subStyle: ThangkaSubStyle,
        mode: Int
    ) -> NSImage? {
        let w = source.w
        let h = source.h
        let n = w * h
        let styleIdx: Int = (subStyle == .royalLapis) ? 1 : ((subStyle == .brocadeWave) ? 2 : 0)

        var outBytes = [UInt8](repeating: 0, count: n * 4)

        source.rgb.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                source.lum.withUnsafeBufferPointer { lumPtr in
                    source.skyY.withUnsafeBufferPointer { skyPtr in
                        outBytes.withUnsafeMutableBufferPointer { outPtr in
                            Self.runRelightLoop(
                                rgbPtr: rgbPtr,
                                aPtr: aPtr,
                                lumPtr: lumPtr,
                                skyPtr: skyPtr,
                                outPtr: outPtr,
                                w: w,
                                h: h,
                                isPink: isPink,
                                isMirrorLake: isMirrorLake,
                                shoreNorm: shoreNorm,
                                styleIdx: styleIdx,
                                mode: mode
                            )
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

    private static func runRelightLoop(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        lumPtr: UnsafeBufferPointer<Float>,
        skyPtr: UnsafeBufferPointer<Int>,
        outPtr: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        styleIdx: Int,
        mode: Int
    ) {
        let invW: Float = 1.0 / Float(w)
        let invH: Float = 1.0 / Float(h)

        for y in 0..<h {
            let ny = Float(y) * invH
            let heightFade: Float = 1.0 - smoothstepf(0.76, 0.90, ny)
            let rowBase = y * w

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
                let greenness = g - max(r, b)

                // Zero-speckle 4-axis 1D ridge-crest detector isolating Nano Banana's continuous hand-painted 24K gold contours
                var paintedGoldStroke: Float = 0.0
                if mode != 0 && x >= 2 && x < w - 2 && y >= 2 && y < h - 2 {
                    let isGoldHue = smoothstepf(0.14, 0.34, warmth)
                        * smoothstepf(0.04, 0.18, g - b)
                        * smoothstepf(0.30, 0.58, lum)
                    if isGoldHue > 0.02 {
                        let lL = lumPtr[rowBase + x - 2]
                        let lR = lumPtr[rowBase + x + 2]
                        let lU = lumPtr[(y - 2) * w + x]
                        let lD = lumPtr[(y + 2) * w + x]
                        let lUL = lumPtr[(y - 2) * w + x - 2]
                        let lDR = lumPtr[(y + 2) * w + x + 2]
                        let lUR = lumPtr[(y - 2) * w + x + 2]
                        let lDL = lumPtr[(y + 2) * w + x - 2]
                        let rH = min(lum - lL, lum - lR)
                        let rV = min(lum - lU, lum - lD)
                        let rD1 = min(lum - lUL, lum - lDR)
                        let rD2 = min(lum - lUR, lum - lDL)
                        let ridge = max(max(rH, rV), max(rD1, rD2))
                        let avgNb = (lL + lR + lU + lD) * 0.25
                        let edgeStep = max(abs(lR - lL), abs(lD - lU)) * (1.0 - smoothstepf(0.66, 0.88, avgNb))
                        let lineStr = max(smoothstepf(0.055, 0.19, ridge), smoothstepf(0.18, 0.42, edgeStep) * 0.62)
                        paintedGoldStroke = isGoldHue * lineStr
                    }
                }

                var outR = r
                var outG = g
                var outB = b

                if mode == 0 {
                    // === MODE 0: LIT DAYLIGHT (Preserves 100% of Nano Banana painterly crispness) ===
                    if isPink {
                        // Delicate signature lotus-coral rose alpenglow kiss strictly on sunlit highlights (Chomolonzo)
                        let sunMask = smoothstepf(0.14, 0.42, warmth) * smoothstepf(0.45, 0.85, lum)
                        outR = lerpf(outR, clampf(r * 1.03, 0.0, 1.0), sunMask * 0.42)
                        outG = lerpf(outG, clampf(g * 0.90, 0.0, 1.0), sunMask * 0.42)
                        outB = lerpf(outB, clampf(b * 1.18 + 0.12, 0.0, 1.0), sunMask * 0.42)
                    }

                    if styleIdx == 1 {
                        // .royalLapis: Deepen shadows toward royal sapphire + enrich sunlit gold to burnished 24K antique gold
                        let sh = 1.0 - smoothstepf(0.22, 0.62, lum)
                        let hi = smoothstepf(0.42, 0.86, lum) * smoothstepf(0.08, 0.30, warmth)
                        outR = lerpf(outR, outR * 0.78, sh * 0.55)
                        outG = lerpf(outG, outG * 0.82, sh * 0.48)
                        outB = lerpf(outB, clampf(outB * 1.06 + 0.03, 0.0, 1.0), sh * 0.45)
                        outR = lerpf(outR, clampf(outR * 1.04, 0.0, 1.0), hi * 0.45)
                        outG = lerpf(outG, outG * 0.96, hi * 0.30)
                        outB = lerpf(outB, outB * 0.78, hi * 0.45)
                    } else if styleIdx == 2 {
                        // .brocadeWave: Warm cloisonne silk-gold glow + mineral jade vibrancy
                        let hi = smoothstepf(0.48, 0.88, lum) * smoothstepf(0.06, 0.28, warmth)
                        let jade = smoothstepf(0.02, 0.16, greenness)
                        outR = clampf(outR + hi * 0.035, 0.0, 1.0)
                        outG = clampf(outG + hi * 0.020 + jade * 0.030, 0.0, 1.0)
                        outB = clampf(outB - hi * 0.025 + jade * 0.015, 0.0, 1.0)
                    }
                } else if mode == 1 {
                    // === MODE 1: TWILIGHT UNLIT (Cool Karma Gadri Moonlit Azurite-Gesso Snow, zero blur!) ===
                    let royalCool: Float = (styleIdx == 1) ? 0.86 : 1.0
                    let t = clampf(pow(lum, Float(0.94)), 0.0, 1.0)
                    var azR: Float = 0.0
                    var azG: Float = 0.0
                    var azB: Float = 0.0
                    if t > 0.62 {
                        let u = (t - 0.62) / 0.38
                        azR = lerpf(0.46 * royalCool, 0.88, u)
                        azG = lerpf(0.62 * royalCool, 0.92, u)
                        azB = lerpf(0.78, 0.97, u)
                    } else if t > 0.22 {
                        let u = (t - 0.22) / 0.40
                        azR = lerpf(0.13 * royalCool, 0.46 * royalCool, u)
                        azG = lerpf(0.24 * royalCool, 0.62 * royalCool, u)
                        azB = lerpf(0.42, 0.78, u)
                    } else {
                        let u = t / 0.22
                        azR = lerpf(0.045, 0.13 * royalCool, u)
                        azG = lerpf(0.095, 0.24 * royalCool, u)
                        azB = lerpf(0.195, 0.42, u)
                    }

                    // Preserve cool mineral malachite on foothills / Genyen meadow & sapphire depth on mirror lakes
                    let greenKeep = smoothstepf(0.01, 0.14, greenness) * (1.0 - smoothstepf(0.65, 0.88, lum))
                    let lakeKeep: Float = (isMirrorLake && ny > shoreNorm) ? 0.48 : 0.0
                    let coolOrigR = r * 0.56
                    let coolOrigG = g * 0.76
                    let coolOrigB = clampf(b * 1.06 + 0.06, 0.0, 1.0)
                    let preserve = clampf(
                        greenKeep * 0.58 + lakeKeep * (1.0 - smoothstepf(0.08, 0.26, warmth)),
                        0.0,
                        0.68
                    )
                    outR = lerpf(azR, coolOrigR, preserve)
                    outG = lerpf(azG, coolOrigG, preserve)
                    outB = lerpf(azB, coolOrigB, preserve)

                    // Subtle antique-gold whisper along Nano Banana's painted contour strokes
                    let goldKeep = paintedGoldStroke * 0.42
                    outR = lerpf(outR, 0.94, goldKeep)
                    outG = lerpf(outG, 0.82, goldKeep)
                    outB = lerpf(outB, 0.52, goldKeep)
                } else {
                    // === MODE 2: DEEP NIGHT NAG-THANG (黑金唐卡: Obsidian-Indigo Snow + Clean 24K Gold Linework) ===
                    let t = clampf(pow(lum, Float(1.18)), 0.0, 1.0)
                    if t > 0.62 {
                        let u = (t - 0.62) / 0.38
                        outR = lerpf(0.085, 0.250, u)
                        outG = lerpf(0.135, 0.335, u)
                        outB = lerpf(0.245, 0.495, u)
                    } else if t > 0.24 {
                        let u = (t - 0.24) / 0.38
                        outR = lerpf(0.026, 0.085, u)
                        outG = lerpf(0.048, 0.135, u)
                        outB = lerpf(0.105, 0.245, u)
                    } else {
                        let u = t / 0.24
                        outR = lerpf(0.012, 0.026, u)
                        outG = lerpf(0.022, 0.048, u)
                        outB = lerpf(0.052, 0.105, u)
                    }

                    let greenHint = smoothstepf(0.02, 0.15, greenness) * 0.18
                    outG = clampf(outG + greenHint * 0.05, 0.0, 1.0)

                    // Gleaming continuous 24K gold contour gilding along stylized Thangka linework
                    let lakeAtten: Float = (isMirrorLake && ny > shoreNorm) ? 0.55 : 1.0
                    let gild = clampf(paintedGoldStroke * 0.78, 0.0, 0.78) * lakeAtten
                    outR = lerpf(outR, 0.98, gild)
                    outG = lerpf(outG, 0.80, gild)
                    outB = lerpf(outB, 0.36, gild)
                }

                // Crisp pixel-exact 24K gold skyline rim for Nag-thang / Twilight / Royal Lapis / Brocade
                let sy = skyPtr[x]
                if sy < h - 4 {
                    let dy = Float(y - sy)
                    if dy >= 0.0 && dy < 4.5 {
                        let syL = (x > 1) ? skyPtr[x - 2] : sy
                        let syR = (x < w - 2) ? skyPtr[x + 2] : sy
                        let slope = abs(Float(syR - syL)) * 0.25
                        let baseThick: Float = (mode == 2) ? 2.2 : ((styleIdx == 1) ? 1.85 : 1.45)
                        let thickness = baseThick * sqrt(1.0 + slope * slope)
                        let nx = Float(x) * invW
                        let edgeFade = smoothstepf(0.01, 0.10, nx) * (1.0 - smoothstepf(0.90, 0.99, nx))
                        if dy < thickness {
                            let tRim = 1.0 - dy / thickness
                            let rimStrength: Float = (mode == 2)
                                ? 0.92
                                : ((mode == 1) ? 0.42 : ((styleIdx == 0) ? 0.28 : 0.58))
                            let rimA = clampf(tRim * 1.15, 0.0, 1.0) * (0.45 + 0.55 * edgeFade) * heightFade * rimStrength
                            let gG: Float = (mode == 2 || styleIdx == 1) ? 0.84 : 0.92
                            let gB: Float = (mode == 2 || styleIdx == 1) ? 0.38 : 0.62
                            outR = lerpf(outR, 1.00, rimA)
                            outG = lerpf(outG, gG, rimA)
                            outB = lerpf(outB, gB, rimA)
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
