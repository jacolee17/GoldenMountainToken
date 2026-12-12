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
                        night: RGBColor(r: 0.018, g: 0.022, b: 0.042),
                        dusk:  RGBColor(r: 0.068, g: 0.110, b: 0.275),
                        dawn:  RGBColor(r: 0.085, g: 0.165, b: 0.365),
                        level: daylight
                    )
                case .royalLapis:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.016, g: 0.020, b: 0.040),
                        dusk:  RGBColor(r: 0.048, g: 0.080, b: 0.225),
                        dawn:  RGBColor(r: 0.055, g: 0.115, b: 0.305),
                        level: daylight
                    )
                case .brocadeWave:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.012, g: 0.014, b: 0.022),
                        dusk:  RGBColor(r: 0.018, g: 0.020, b: 0.032),
                        dawn:  RGBColor(r: 0.024, g: 0.026, b: 0.042),
                        level: daylight
                    )
                }
            case .ukiyoE:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.052, g: 0.115, b: 0.215),
                    dusk:  RGBColor(r: 0.680, g: 0.365, b: 0.375),
                    dawn:  RGBColor(r: 0.125, g: 0.315, b: 0.465),
                    level: daylight
                )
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
                // 1. 藻井金唐 · 盛彩重金: Deep ceremonial Tibetan temple lapis dome -> pitch-obsidian Nag-thang night
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.016, g: 0.020, b: 0.036),
                    dusk:  RGBColor(r: 0.055, g: 0.105, b: 0.255),
                    dawn:  RGBColor(r: 0.068, g: 0.148, b: 0.335),
                    level: daylight
                )
            case .royalLapis:
                // 2. 坛城青金 · 暮色宝盖: Ultra-deep royal sapphire-lapis Zaojing zenith
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.014, g: 0.018, b: 0.034),
                    dusk:  RGBColor(r: 0.042, g: 0.078, b: 0.215),
                    dawn:  RGBColor(r: 0.048, g: 0.112, b: 0.295),
                    level: daylight
                )
            case .brocadeWave:
                // 3. 描金黑唐 · 极夜藻井: Pure pitch-obsidian monastery lacquer ground (黑地描金)
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.010, g: 0.012, b: 0.018),
                    dusk:  RGBColor(r: 0.015, g: 0.018, b: 0.028),
                    dawn:  RGBColor(r: 0.020, g: 0.024, b: 0.038),
                    level: daylight
                )
            }
        case .ukiyoE:
            // Edo Woodblock Bokashi Sky: Berō-ai Prussian Blue zenith -> Persimmon Dusk -> Ai-zuri-e Indigo Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.050, g: 0.125, b: 0.235),
                dusk:  RGBColor(r: 0.785, g: 0.425, b: 0.345),
                dawn:  RGBColor(r: 0.105, g: 0.295, b: 0.445),
                level: daylight
            )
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
                        night: RGBColor(r: 0.024, g: 0.028, b: 0.055),
                        dusk:  RGBColor(r: 0.145, g: 0.175, b: 0.355),
                        dawn:  RGBColor(r: 0.195, g: 0.280, b: 0.470),
                        level: daylight
                    )
                case .royalLapis:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.020, g: 0.024, b: 0.048),
                        dusk:  RGBColor(r: 0.110, g: 0.145, b: 0.315),
                        dawn:  RGBColor(r: 0.145, g: 0.215, b: 0.415),
                        level: daylight
                    )
                case .brocadeWave:
                    return RGBColor.daylight3RGB(
                        night: RGBColor(r: 0.015, g: 0.017, b: 0.028),
                        dusk:  RGBColor(r: 0.024, g: 0.026, b: 0.042),
                        dawn:  RGBColor(r: 0.036, g: 0.038, b: 0.058),
                        level: daylight
                    )
                }
            case .ukiyoE:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.095, g: 0.195, b: 0.325),
                    dusk:  RGBColor(r: 0.915, g: 0.655, b: 0.605),
                    dawn:  RGBColor(r: 0.895, g: 0.855, b: 0.785),
                    level: daylight
                )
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
                // Deep ceremonial cobalt-lapis Zaojing mid-dome contrasting with polychrome lotus petals
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.022, g: 0.026, b: 0.048),
                    dusk:  RGBColor(r: 0.105, g: 0.175, b: 0.345),
                    dawn:  RGBColor(r: 0.145, g: 0.265, b: 0.445),
                    level: daylight
                )
            case .royalLapis:
                // Regal deep temple sapphire mid-dome
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.018, g: 0.022, b: 0.044),
                    dusk:  RGBColor(r: 0.085, g: 0.135, b: 0.300),
                    dawn:  RGBColor(r: 0.105, g: 0.195, b: 0.385),
                    level: daylight
                )
            case .brocadeWave:
                // Pure pitch-obsidian lacquer mid-field (黑地描金)
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.014, g: 0.016, b: 0.024),
                    dusk:  RGBColor(r: 0.022, g: 0.025, b: 0.038),
                    dawn:  RGBColor(r: 0.034, g: 0.036, b: 0.052),
                    level: daylight
                )
            }
        case .ukiyoE:
            // Classic Hiroshige/Hokusai warm Washi Cream mid-sky -> Persimmon Apricot Dusk -> Ai-zuri-e Indigo Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.095, g: 0.215, b: 0.355),
                dusk:  RGBColor(r: 0.945, g: 0.725, b: 0.515),
                dawn:  RGBColor(r: 0.885, g: 0.870, b: 0.770),
                level: daylight
            )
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
                        night: RGBColor(r: 0.032, g: 0.034, b: 0.062),
                        dusk:  RGBColor(r: 0.420, g: 0.255, b: 0.325),
                        dawn:  RGBColor(r: 0.725, g: 0.505, b: 0.465),
                        level: daylight
                    )
                case .royalLapis:
                    return RGBColor.daylight3(
                        night: RGBColor(r: 0.028, g: 0.030, b: 0.056),
                        dusk:  RGBColor(r: 0.345, g: 0.215, b: 0.285),
                        dawn:  RGBColor(r: 0.615, g: 0.425, b: 0.405),
                        level: daylight
                    )
                case .brocadeWave:
                    return RGBColor.daylight3(
                        night: RGBColor(r: 0.018, g: 0.020, b: 0.030),
                        dusk:  RGBColor(r: 0.048, g: 0.038, b: 0.045),
                        dawn:  RGBColor(r: 0.095, g: 0.068, b: 0.065),
                        level: daylight
                    )
                }
            case .ukiyoE:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.155, g: 0.285, b: 0.415),
                    dusk:  RGBColor(r: 0.955, g: 0.785, b: 0.725),
                    dawn:  RGBColor(r: 0.945, g: 0.675, b: 0.615),
                    level: daylight
                )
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
                // Warm antique-gold temple horizon below deep Zaojing lapis dome
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.028, g: 0.032, b: 0.056),
                    dusk:  RGBColor(r: 0.425, g: 0.285, b: 0.225),
                    dawn:  RGBColor(r: 0.745, g: 0.555, b: 0.305),
                    level: daylight
                )
            case .royalLapis:
                // Solemn burnished ochre-gold twilight horizon
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.024, g: 0.028, b: 0.050),
                    dusk:  RGBColor(r: 0.365, g: 0.245, b: 0.205),
                    dawn:  RGBColor(r: 0.635, g: 0.475, b: 0.265),
                    level: daylight
                )
            case .brocadeWave:
                // Subtle warm mud-gold breath rising along pitch-black lacquer horizon
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.016, g: 0.018, b: 0.028),
                    dusk:  RGBColor(r: 0.048, g: 0.042, b: 0.035),
                    dawn:  RGBColor(r: 0.098, g: 0.078, b: 0.045),
                    level: daylight
                )
            }
        case .ukiyoE:
            // Dawn Persimmon-Vermilion Bokashi Horizon -> Golden Washi Dusk -> Ai-zuri-e Mist
            return RGBColor.daylight3(
                night: RGBColor(r: 0.160, g: 0.300, b: 0.430),
                dusk:  RGBColor(r: 0.960, g: 0.855, b: 0.690),
                dawn:  RGBColor(r: 0.950, g: 0.640, b: 0.480),
                level: daylight
            )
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
    /// - On Sculpted Glass, Photo, Shan-Shui, Thangka, and Ukiyo-e: dynamically samples the upper sky directly behind the typography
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
                    night: RGBColor(r: 0.024, g: 0.028, b: 0.052, a: 0.97),
                    dusk:  RGBColor(r: 0.068, g: 0.105, b: 0.235, a: 0.96),
                    dawn:  RGBColor(r: 0.082, g: 0.145, b: 0.295, a: 0.95),
                    level: daylight
                )
            case .royalLapis:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.020, g: 0.024, b: 0.048, a: 0.97),
                    dusk:  RGBColor(r: 0.052, g: 0.082, b: 0.205, a: 0.96),
                    dawn:  RGBColor(r: 0.060, g: 0.112, b: 0.260, a: 0.95),
                    level: daylight
                )
            case .brocadeWave:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.016, g: 0.018, b: 0.026, a: 0.98),
                    dusk:  RGBColor(r: 0.022, g: 0.024, b: 0.036, a: 0.97),
                    dawn:  RGBColor(r: 0.028, g: 0.030, b: 0.045, a: 0.96),
                    level: daylight
                )
            }
        case .ukiyoE:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.045, g: 0.095, b: 0.165, a: 0.97),
                dusk:  RGBColor(r: 0.225, g: 0.145, b: 0.140, a: 0.96),
                dawn:  RGBColor(r: 0.085, g: 0.175, b: 0.255, a: 0.95),
                level: daylight
            )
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
                    night: RGBColor(r: 0.018, g: 0.020, b: 0.038, a: 0.98),
                    dusk:  RGBColor(r: 0.085, g: 0.095, b: 0.175, a: 0.96),
                    dawn:  RGBColor(r: 0.140, g: 0.120, b: 0.145, a: 0.95),
                    level: daylight
                )
            case .royalLapis:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.016, g: 0.018, b: 0.034, a: 0.98),
                    dusk:  RGBColor(r: 0.055, g: 0.075, b: 0.155, a: 0.97),
                    dawn:  RGBColor(r: 0.085, g: 0.105, b: 0.185, a: 0.96),
                    level: daylight
                )
            case .brocadeWave:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.012, g: 0.014, b: 0.020, a: 0.98),
                    dusk:  RGBColor(r: 0.020, g: 0.022, b: 0.030, a: 0.98),
                    dawn:  RGBColor(r: 0.032, g: 0.028, b: 0.030, a: 0.97),
                    level: daylight
                )
            }
        case .ukiyoE:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.032, g: 0.068, b: 0.125, a: 0.98),
                dusk:  RGBColor(r: 0.165, g: 0.120, b: 0.115, a: 0.97),
                dawn:  RGBColor(r: 0.135, g: 0.155, b: 0.155, a: 0.96),
                level: daylight
            )
        }
    }

    var cardSurface: Color {
        switch style.renderStyle {
        case .sculptedGlass:   return Color.white.opacity(0.085)
        case .cinematicPhoto:  return Color.white.opacity(0.065)
        case .easternShanShui: return Color.white.opacity(0.075)
        case .liquidGlass:     return Color.white.opacity(0.075)
        case .thangka:         return Color(red: 0.96, green: 0.80, blue: 0.38).opacity(0.07)
        case .ukiyoE:          return Color(red: 0.94, green: 0.89, blue: 0.78).opacity(0.075)
        }
    }

    var isPureLiquidGlass: Bool {
        style.renderStyle == .liquidGlass
    }

    var isThangka: Bool {
        style.renderStyle == .thangka
    }

    var isUkiyoE: Bool {
        style.renderStyle == .ukiyoE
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

struct UkiyoEArtworkSet {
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
    let rgb: [Float]      // 3 floats per pixel (un-premultiplied crisp stylized base)
    let alpha: [UInt8]    // 1 byte per pixel
    let lum: [Float]      // 1 float per pixel (Rec.601 luminance)
    let skyY: [Int]       // 1 int per column (exact alpha mountain skyline)
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached Zaojing Thangka & Edo Ukiyo-e re-lit renders derived from dedicated stylized base art (LRU-capped)
    private var thangkaCache: [ThangkaCacheKey: ThangkaArtworkSet] = [:]
    private var thangkaLRU: [ThangkaCacheKey] = []
    private var ukiyoECache: [FamousMountainPeak: UkiyoEArtworkSet] = [:]
    private var ukiyoELRU: [FamousMountainPeak] = []
    private let maxStyleCacheEntries = 6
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

    private func preparedStylizedBase(for peak: FamousMountainPeak, photo: PeakPhotoAssets) -> PreparedThangkaBase? {
        if lastPreparedPeak == peak, let existing = lastPreparedBase {
            return existing
        }
        guard let baseImage = photo.thangkaBase ?? photo.golden else { return nil }
        let prepared = Self.prepareBase(baseImage, targetDim: 576)
        lastPreparedPeak = peak
        lastPreparedBase = prepared
        return prepared
    }

    /// Returns cached Zaojing Thangka × V1 Mineral-Jewel / Obsidian 24K Gold-Engraved renders
    /// derived cleanly with zero blur from each peak's dedicated `<peak>_thangka.png` base.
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
        guard let prepared = preparedStylizedBase(for: peak, photo: photo) else {
            return ThangkaArtworkSet(lit: photo.golden, twilight: photo.cold, night: photo.cold)
        }

        let isPink = peak.isPinkAlpenglow
        let mirrorMetrics = peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)

        let litImg = Self.relightThangkaBase(
            source: prepared,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            subStyle: subStyle,
            mode: 0
        ) ?? photo.thangkaBase ?? photo.golden

        let twilightImg = Self.relightThangkaBase(
            source: prepared,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            subStyle: subStyle,
            mode: 1
        ) ?? photo.cold

        let nightImg = Self.relightThangkaBase(
            source: prepared,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            subStyle: subStyle,
            mode: 2
        ) ?? photo.cold

        let built = ThangkaArtworkSet(lit: litImg, twilight: twilightImg, night: nightImg)
        thangkaCache[key] = built
        thangkaLRU.append(key)
        while thangkaLRU.count > maxStyleCacheEntries {
            let evicted = thangkaLRU.removeFirst()
            thangkaCache.removeValue(forKey: evicted)
        }
        return built
    }

    /// Returns cached Edo Ukiyo-e Woodblock Print renders (Dawn Nishiki-e / Red-Fuji, Twilight,
    /// and Ai-zuri-e Prussian-Blue Moonlit Night) with crisp Sumi-e ink keyblock lines & Washi paper fiber.
    func ukiyoEArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        if let hit = ukiyoECache[peak] {
            if let idx = ukiyoELRU.firstIndex(of: peak) {
                ukiyoELRU.remove(at: idx)
            }
            ukiyoELRU.append(peak)
            return hit
        }

        let photo = assets(for: peak)
        guard let prepared = preparedStylizedBase(for: peak, photo: photo) else {
            return UkiyoEArtworkSet(lit: photo.golden, twilight: photo.cold, night: photo.cold)
        }

        let isPink = peak.isPinkAlpenglow
        let isFuji = (peak == .fuji)
        let mirrorMetrics = peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)

        let litImg = Self.relightUkiyoEBase(
            source: prepared,
            isPink: isPink,
            isFuji: isFuji,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 0
        ) ?? photo.thangkaBase ?? photo.golden

        let twilightImg = Self.relightUkiyoEBase(
            source: prepared,
            isPink: isPink,
            isFuji: isFuji,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 1
        ) ?? photo.cold

        let nightImg = Self.relightUkiyoEBase(
            source: prepared,
            isPink: isPink,
            isFuji: isFuji,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 2
        ) ?? photo.cold

        let built = UkiyoEArtworkSet(lit: litImg, twilight: twilightImg, night: nightImg)
        ukiyoECache[peak] = built
        ukiyoELRU.append(peak)
        while ukiyoELRU.count > maxStyleCacheEntries {
            let evicted = ukiyoELRU.removeFirst()
            ukiyoECache.removeValue(forKey: evicted)
        }
        return built
    }

    // MARK: - Zero-Blur Stylized Base Re-Lighting Engine (Zaojing Thangka & Edo Ukiyo-e)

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

    private static func makePremultipliedNSImage(bytes: [UInt8], w: Int, h: Int) -> NSImage? {
        let cs = CGColorSpaceCreateDeviceRGB()
        let data = Data(bytes)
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

    /// Re-lights a crisp stylized base into V1 Mineral-Jewel Thangka & Obsidian 24K Gold Engraving:
    /// mode 0 = Lit (V1 Jewel or Gold-Leaf Black-Gold), mode 1 = Temple Lapis Twilight, mode 2 = Pitch-Obsidian Nag-thang (黑地描金).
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

        return makePremultipliedNSImage(bytes: outBytes, w: w, h: h)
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
        let invH: Float = 1.0 / Float(h)

        for y in 0..<h {
            let ny = Float(y) * invH
            let heightFade: Float = 1.0 - smoothstepf(0.84, 0.96, ny)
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

                // 3-source V1 Thangka contour detector (gold lines + dark ink ridge seams + geometric facet edges)
                // so EVERY mountain ridge and foothill contour gleams in burnished 24K mud-gold filigree!
                var filigreeLine: Float = 0.0
                if x >= 2 && x < w - 2 && y >= 2 && y < h - 2 {
                    let lL1 = lumPtr[rowBase + x - 1]
                    let lR1 = lumPtr[rowBase + x + 1]
                    let lU1 = lumPtr[(y - 1) * w + x]
                    let lD1 = lumPtr[(y + 1) * w + x]
                    let lL2 = lumPtr[rowBase + x - 2]
                    let lR2 = lumPtr[rowBase + x + 2]
                    let lU2 = lumPtr[(y - 2) * w + x]
                    let lD2 = lumPtr[(y + 2) * w + x]

                    let isGold = smoothstepf(0.12, 0.30, warmth)
                        * smoothstepf(0.03, 0.16, g - b)
                        * smoothstepf(0.28, 0.56, lum)
                    let ridgeHi = max(min(lum - lL2, lum - lR2), min(lum - lU2, lum - lD2))
                    let goldStroke = isGold * smoothstepf(0.045, 0.16, ridgeHi)

                    let ridgeLo1 = max(min(lL1 - lum, lR1 - lum), min(lU1 - lum, lD1 - lum))
                    let ridgeLo2 = max(min(lL2 - lum, lR2 - lum), min(lU2 - lum, lD2 - lum))
                    let inkStroke = smoothstepf(0.055, 0.18, max(ridgeLo1, ridgeLo2 * 0.85))

                    let gx = lR1 - lL1
                    let gy = lD1 - lU1
                    let grad = sqrt(gx * gx + gy * gy)
                    let facetEdge = smoothstepf(0.18, 0.44, grad) * 0.72

                    filigreeLine = clampf(max(max(goldStroke, inkStroke * 0.92), facetEdge), 0.0, 1.0)
                }

                var outR = r
                var outG = g
                var outB = b

                if mode == 2 || (styleIdx == 2 && mode == 1) {
                    // === PURE PITCH-OBSIDIAN LACQUER + 24K MUD-GOLD ENGRAVING (极夜黑唐 · 藻井描金) ===
                    let relief = clampf(pow(lum, Float(1.55)), 0.0, 1.0)
                    outR = lerpf(0.012, 0.048, relief)
                    outG = lerpf(0.015, 0.058, relief)
                    outB = lerpf(0.024, 0.086, relief)

                    let lakeAtten: Float = (isMirrorLake && ny > shoreNorm) ? 0.55 : 1.0
                    let goldInk = clampf(filigreeLine * 0.90, 0.0, 0.92) * lakeAtten
                    outR = lerpf(outR, 0.98, goldInk)
                    outG = lerpf(outG, 0.82, goldInk)
                    outB = lerpf(outB, 0.40, goldInk)
                } else if styleIdx == 2 && mode == 0 {
                    // === 描金黑唐 LIT STATE: Pitch-Black Lacquer Mountain + Glowing Burnished 24K Gold-Leaf Sunlit Facets ===
                    let relief = clampf(pow(lum, Float(1.40)), 0.0, 1.0)
                    outR = lerpf(0.014, 0.065, relief)
                    outG = lerpf(0.018, 0.075, relief)
                    outB = lerpf(0.030, 0.110, relief)

                    let goldFace = smoothstepf(0.10, 0.30, warmth) * smoothstepf(0.42, 0.80, lum)
                    outR = lerpf(outR, lerpf(0.76, 1.00, lum), goldFace * 0.88)
                    outG = lerpf(outG, lerpf(0.56, 0.86, lum), goldFace * 0.88)
                    outB = lerpf(outB, lerpf(0.18, 0.44, lum), goldFace * 0.88)

                    let lakeAtten: Float = (isMirrorLake && ny > shoreNorm) ? 0.60 : 1.0
                    let goldInk = clampf(filigreeLine * 0.92, 0.0, 0.94) * lakeAtten
                    outR = lerpf(outR, 1.00, goldInk)
                    outG = lerpf(outG, 0.84, goldInk)
                    outB = lerpf(outB, 0.42, goldInk)
                } else if mode == 0 {
                    // === MODE 0: V1 MINERAL JEWEL THANGKA (藻井金唐 / 坛城青金) ===
                    let royal: Float = (styleIdx == 1) ? 1.0 : 0.0
                    let sh = 1.0 - smoothstepf(0.20, 0.64, lum)
                    let hiWarm = smoothstepf(0.08, 0.28, warmth) * smoothstepf(0.38, 0.85, lum)
                    let redCrag = smoothstepf(0.12, 0.28, r - g) * smoothstepf(0.16, 0.34, warmth)

                    // Deepen shadows into solemn Tibetan temple lapis-sapphire (distinct from airy Ukiyo-e)
                    outR = lerpf(outR, outR * lerpf(0.76, 0.64, royal), sh * 0.65)
                    outG = lerpf(outG, outG * lerpf(0.80, 0.72, royal), sh * 0.58)
                    outB = lerpf(outB, clampf(outB * lerpf(1.06, 1.14, royal) + 0.04, 0.0, 1.0), sh * 0.55)

                    // Enrich sunlit crests into burnished V1 24K mud-gold leaf (or lotus-coral gold for Chomolonzo)
                    if isPink {
                        outR = lerpf(outR, clampf(r * 1.05, 0.0, 1.0), hiWarm * 0.50)
                        outG = lerpf(outG, clampf(g * 0.88, 0.0, 1.0), hiWarm * 0.50)
                        outB = lerpf(outB, clampf(b * 1.15 + 0.12, 0.0, 1.0), hiWarm * 0.50)
                    } else {
                        outR = lerpf(outR, clampf(r * 1.06 + 0.02, 0.0, 1.0), hiWarm * 0.58)
                        outG = lerpf(outG, clampf(g * 0.94, 0.0, 1.0), hiWarm * 0.42)
                        outB = lerpf(outB, b * 0.72, hiWarm * 0.58)
                    }

                    // Deepen Tibetan cinnabar crimson rock spur richness (朱砂藏红)
                    outR = lerpf(outR, clampf(r * 1.12, 0.0, 1.0), redCrag * 0.55)
                    outG = lerpf(outG, g * 0.82, redCrag * 0.55)
                    outB = lerpf(outB, b * 0.78, redCrag * 0.55)

                    // Signature V1 24K Gold-Ink Filigree along ALL major facet outlines!
                    let fili = filigreeLine * ((isMirrorLake && ny > shoreNorm) ? 0.30 : 0.46)
                    outR = lerpf(outR, 0.99, fili)
                    outG = lerpf(outG, 0.84, fili)
                    outB = lerpf(outB, 0.42, fili)
                } else {
                    // === MODE 1: SOLEMN TEMPLE LAPIS TWILIGHT + 24K GOLD FILIGREE (坛城青金 · 暮色) ===
                    let t = clampf(pow(lum, Float(1.02)), 0.0, 1.0)
                    if t > 0.62 {
                        let u = (t - 0.62) / 0.38
                        outR = lerpf(0.32, 0.78, u)
                        outG = lerpf(0.48, 0.84, u)
                        outB = lerpf(0.72, 0.94, u)
                    } else if t > 0.22 {
                        let u = (t - 0.22) / 0.40
                        outR = lerpf(0.08, 0.32, u)
                        outG = lerpf(0.16, 0.48, u)
                        outB = lerpf(0.36, 0.72, u)
                    } else {
                        let u = t / 0.22
                        outR = lerpf(0.030, 0.08, u)
                        outG = lerpf(0.055, 0.16, u)
                        outB = lerpf(0.160, 0.36, u)
                    }

                    let gKeep = smoothstepf(0.01, 0.14, greenness) * (1.0 - smoothstepf(0.60, 0.84, lum)) * 0.42
                    outR = lerpf(outR, r * 0.45, gKeep)
                    outG = lerpf(outG, g * 0.66, gKeep)
                    outB = lerpf(outB, clampf(b * 1.08 + 0.06, 0.0, 1.0), gKeep)

                    // Gleaming 24K antique-gold contour filigree
                    let fili = filigreeLine * ((isMirrorLake && ny > shoreNorm) ? 0.35 : 0.56)
                    outR = lerpf(outR, 0.98, fili)
                    outG = lerpf(outG, 0.82, fili)
                    outB = lerpf(outB, 0.40, fili)
                }

                // Crisp pixel-exact 24K Mud-Gold Skyline Rim
                let sy = skyPtr[x]
                if sy < h - 4 {
                    let dy = Float(y - sy)
                    if dy >= 0.0 && dy < 4.5 {
                        let syL = (x > 1) ? skyPtr[x - 2] : sy
                        let syR = (x < w - 2) ? skyPtr[x + 2] : sy
                        let slope = abs(Float(syR - syL)) * 0.25
                        let baseThick: Float = (mode == 2 || styleIdx == 2) ? 2.2 : 1.9
                        let thickness = baseThick * sqrt(1.0 + slope * slope)
                        if dy < thickness {
                            let rim = clampf((1.0 - dy / thickness) * 1.15, 0.0, 1.0) * heightFade * 0.92
                            outR = lerpf(outR, 1.00, rim)
                            outG = lerpf(outG, 0.84, rim)
                            outB = lerpf(outB, 0.40, rim)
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

    /// Re-lights a crisp stylized base into authentic Edo Ukiyo-e Woodblock Print (浮世绘版画):
    /// mode 0 = Nishiki-e / Red-Fuji Dawn, mode 1 = Indigo Bokashi Twilight, mode 2 = Ai-zuri-e Monochrome Indigo Night (蓝摺绘).
    private static func relightUkiyoEBase(
        source: PreparedThangkaBase,
        isPink: Bool,
        isFuji: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) -> NSImage? {
        let w = source.w
        let h = source.h
        let n = w * h
        var outBytes = [UInt8](repeating: 0, count: n * 4)

        source.rgb.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                source.lum.withUnsafeBufferPointer { lumPtr in
                    source.skyY.withUnsafeBufferPointer { skyPtr in
                        outBytes.withUnsafeMutableBufferPointer { outPtr in
                            Self.runUkiyoERelightLoop(
                                rgbPtr: rgbPtr,
                                aPtr: aPtr,
                                lumPtr: lumPtr,
                                skyPtr: skyPtr,
                                outPtr: outPtr,
                                w: w,
                                h: h,
                                isPink: isPink,
                                isFuji: isFuji,
                                isMirrorLake: isMirrorLake,
                                shoreNorm: shoreNorm,
                                mode: mode
                            )
                        }
                    }
                }
            }
        }

        return makePremultipliedNSImage(bytes: outBytes, w: w, h: h)
    }

    private static func runUkiyoERelightLoop(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        lumPtr: UnsafeBufferPointer<Float>,
        skyPtr: UnsafeBufferPointer<Int>,
        outPtr: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        isPink: Bool,
        isFuji: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) {
        let invH: Float = 1.0 / Float(h)

        for y in 0..<h {
            let ny = Float(y) * invH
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
                let blueness = b - r

                // Detect crisp contour outlines (converting gilded edges & dark seams into Sumi-e woodblock keyblock ink lines!)
                var sumiLine: Float = 0.0
                if x >= 1 && x < w - 1 && y >= 1 && y < h - 1 {
                    let lL = lumPtr[rowBase + x - 1]
                    let lR = lumPtr[rowBase + x + 1]
                    let lU = lumPtr[(y - 1) * w + x]
                    let lD = lumPtr[(y + 1) * w + x]
                    let grad = sqrt((lR - lL) * (lR - lL) + (lD - lU) * (lD - lU))
                    let isGoldLine = smoothstepf(0.18, 0.36, warmth)
                        * smoothstepf(0.06, 0.20, g - b)
                        * smoothstepf(0.04, 0.14, max(min(lum - lL, lum - lR), min(lum - lU, lum - lD)))
                    let darkValley = smoothstepf(0.05, 0.16, max(min(lL - lum, lR - lum), min(lU - lum, lD - lum)))
                    sumiLine = clampf(
                        smoothstepf(0.24, 0.58, grad) * 0.42 + darkValley * 0.65 + isGoldLine * 0.55,
                        0.0,
                        0.78
                    )
                }

                // Subtle deterministic Japanese Mulberry Washi paper fiber weave (±2.0%)
                var h1 = UInt32(truncatingIfNeeded: x) &* 374761393 &+ UInt32(truncatingIfNeeded: y) &* 668265263
                h1 = (h1 ^ (h1 >> 13)) &* 1274126177
                let noiseF = (Float((h1 >> 24) & 0xFF) / 255.0 - 0.5) * 0.036
                let fiberF = sin(Float(y) * 0.85 + sin(Float(x) * 0.12)) * 0.008
                let washi = noiseF + fiberF

                var outR = r
                var outG = g
                var outB = b

                if mode == 0 {
                    // === MODE 0: EDO UKIYO-E NISHIKI-E (赤富士朱丹 + ベロ藍普鲁士蓝 + 青磁松绿 + 墨线) ===
                    let isSun = smoothstepf(0.10, 0.34, warmth) * smoothstepf(0.32, 0.74, lum)
                    let isSnow = (1.0 - smoothstepf(0.06, 0.22, abs(r - b))) * smoothstepf(0.68, 0.90, lum)
                    let isCool = smoothstepf(0.02, 0.20, blueness)
                    let isGreen = smoothstepf(0.01, 0.14, greenness)

                    let vermStrength: Float = isFuji ? 0.78 : (isPink ? 0.68 : 0.62)
                    let sunR = clampf(lerpf(0.76, 0.96, lum), 0.0, 1.0)
                    let sunG = isPink ? clampf(lerpf(0.38, 0.72, lum), 0.0, 1.0) : clampf(lerpf(0.32, 0.64, lum), 0.0, 1.0)
                    let sunB = isPink ? clampf(lerpf(0.42, 0.68, lum), 0.0, 1.0) : clampf(lerpf(0.20, 0.44, lum), 0.0, 1.0)
                    outR = lerpf(outR, sunR, isSun * vermStrength)
                    outG = lerpf(outG, sunG, isSun * vermStrength)
                    outB = lerpf(outB, sunB, isSun * vermStrength)

                    // Iconic Red-Fuji (赤富士) terracotta-vermilion volcanic cone wash
                    if isFuji && ny > 0.38 && ny < 0.72 {
                        let coneBlue = smoothstepf(0.04, 0.22, blueness) * (1.0 - smoothstepf(0.55, 0.76, lum))
                        let rf = coneBlue * (1.0 - smoothstepf(0.62, 0.72, ny)) * 0.72
                        outR = lerpf(outR, lerpf(0.54, 0.78, lum), rf)
                        outG = lerpf(outG, lerpf(0.24, 0.38, lum), rf)
                        outB = lerpf(outB, lerpf(0.20, 0.30, lum), rf)
                    }

                    // Berō-ai Prussian Blue (ベロ藍) shadows
                    let beroR = lerpf(0.09, 0.36, lum)
                    let beroG = lerpf(0.22, 0.54, lum)
                    let beroB = lerpf(0.34, 0.68, lum)
                    outR = lerpf(outR, beroR, isCool * 0.48)
                    outG = lerpf(outG, beroG, isCool * 0.48)
                    outB = lerpf(outB, beroB, isCool * 0.48)

                    // Woodblock mineral pine-verdigris foothills
                    outR = lerpf(outR, r * 0.94 + 0.02, isGreen * 0.45)
                    outG = lerpf(outG, g * 0.88 + 0.02, isGreen * 0.45)
                    outB = lerpf(outB, b * 0.92 + 0.03, isGreen * 0.45)

                    // Warm chalky Washi cream snow highlights
                    outR = lerpf(outR, 0.95, isSnow * 0.35)
                    outG = lerpf(outG, 0.93, isSnow * 0.35)
                    outB = lerpf(outB, 0.86, isSnow * 0.35)

                    let ink = sumiLine * ((isMirrorLake && ny > shoreNorm) ? 0.38 : 0.72)
                    outR = lerpf(outR, 0.10, ink)
                    outG = lerpf(outG, 0.14, ink)
                    outB = lerpf(outB, 0.20, ink)
                } else if mode == 1 {
                    // === MODE 1: UKIYO-E TWILIGHT (淡蓝摺暮色 + 墨线) ===
                    let t = clampf(pow(lum, Float(0.92)), 0.0, 1.0)
                    outR = lerpf(0.11, 0.86, t * t * 0.45 + t * 0.55)
                    outG = lerpf(0.20, 0.90, t * t * 0.35 + t * 0.65)
                    outB = lerpf(0.32, 0.92, t * t * 0.22 + t * 0.78)
                    let gKeep = smoothstepf(0.01, 0.14, greenness) * (1.0 - smoothstepf(0.60, 0.85, lum)) * 0.45
                    outR = lerpf(outR, r * 0.50, gKeep)
                    outG = lerpf(outG, g * 0.68, gKeep)
                    outB = lerpf(outB, b * 0.88 + 0.05, gKeep)

                    let ink = sumiLine * 0.75
                    outR = lerpf(outR, 0.07, ink)
                    outG = lerpf(outG, 0.12, ink)
                    outB = lerpf(outB, 0.21, ink)
                } else {
                    // === MODE 2: AUTHENTIC AI-ZURI-E (蓝摺绘 · 普鲁士蓝单色月夜版画) ===
                    let t = clampf(pow(lum, Float(0.98)), 0.0, 1.0)
                    if t > 0.58 {
                        let u = (t - 0.58) / 0.42
                        outR = lerpf(0.36, 0.86, u)
                        outG = lerpf(0.51, 0.91, u)
                        outB = lerpf(0.66, 0.95, u)
                    } else if t > 0.22 {
                        let u = (t - 0.22) / 0.36
                        outR = lerpf(0.095, 0.36, u)
                        outG = lerpf(0.185, 0.51, u)
                        outB = lerpf(0.305, 0.66, u)
                    } else {
                        let u = t / 0.22
                        outR = lerpf(0.045, 0.095, u)
                        outG = lerpf(0.095, 0.185, u)
                        outB = lerpf(0.175, 0.305, u)
                    }
                    let ink = sumiLine * 0.85
                    outR = lerpf(outR, 0.04, ink)
                    outG = lerpf(outG, 0.08, ink)
                    outB = lerpf(outB, 0.16, ink)
                }

                // Crisp Sumi-e woodblock keyblock skyline border
                let sy = skyPtr[x]
                if sy < h - 4 {
                    let dy = Float(y - sy)
                    if dy >= 0.0 && dy < 3.0 {
                        let syL = (x > 1) ? skyPtr[x - 2] : sy
                        let syR = (x < w - 2) ? skyPtr[x + 2] : sy
                        let slope = abs(Float(syR - syL)) * 0.25
                        let thick = 1.55 * sqrt(1.0 + slope * slope)
                        if dy < thick {
                            let tRim = (1.0 - dy / thick) * 0.78
                            outR = lerpf(outR, 0.06, tRim)
                            outG = lerpf(outG, 0.10, tRim)
                            outB = lerpf(outB, 0.18, tRim)
                        }
                    }
                }

                outR = clampf(outR + washi, 0.0, 1.0)
                outG = clampf(outG + washi * 0.92, 0.0, 1.0)
                outB = clampf(outB + washi * 0.72, 0.0, 1.0)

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
