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
            case .cinematicPhoto:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.04, g: 0.045, b: 0.10),
                    dusk:  RGBColor(r: 0.14, g: 0.18, b: 0.37),
                    dawn:  RGBColor(r: 0.25, g: 0.35, b: 0.59),
                    level: daylight
                )
            case .easternShanShui:
                // Monet Impressionism × Translucent Liquid Glass: luminous lavender-rose sky glaze letting native glass refraction breathe through!
                let g = glassDensity
                let d = glassDarkness
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.068, g: 0.078, b: 0.175, a: 0.34 + 0.36 * g + 0.20 * d),
                    dusk:  RGBColor(r: 0.245, g: 0.240, b: 0.425, a: 0.38 + 0.34 * g + 0.16 * d),
                    dawn:  RGBColor(r: 0.265, g: 0.345, b: 0.565, a: 0.40 + 0.34 * g + 0.14 * d),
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
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.03, g: 0.025, b: 0.045),
                    dusk:  RGBColor(r: 0.12, g: 0.12, b: 0.26),
                    dawn:  RGBColor(r: 0.14, g: 0.20, b: 0.40),
                    level: daylight
                )
            case .ukiyoE:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.052, g: 0.115, b: 0.215),
                    dusk:  RGBColor(r: 0.680, g: 0.365, b: 0.375),
                    dawn:  RGBColor(r: 0.125, g: 0.315, b: 0.465),
                    level: daylight
                )
            case .inkWash:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.048, g: 0.054, b: 0.072),
                    dusk:  RGBColor(r: 0.215, g: 0.220, b: 0.242),
                    dawn:  RGBColor(r: 0.235, g: 0.248, b: 0.260),
                    level: daylight
                )
            case .gongbi:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.045, g: 0.085, b: 0.135),
                    dusk:  RGBColor(r: 0.195, g: 0.215, b: 0.285),
                    dawn:  RGBColor(r: 0.135, g: 0.245, b: 0.305),
                    level: daylight
                )
            case .bauhaus:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.040, g: 0.048, b: 0.078),
                    dusk:  RGBColor(r: 0.132, g: 0.190, b: 0.305),
                    dawn:  RGBColor(r: 0.125, g: 0.210, b: 0.345),
                    level: daylight
                )
            }
        }
        switch style.renderStyle {
        case .cinematicPhoto:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.02, g: 0.04, b: 0.08),
                dusk:  RGBColor(r: 0.09, g: 0.22, b: 0.45),
                dawn:  RGBColor(r: 0.07, g: 0.28, b: 0.52),
                level: daylight
            )
        case .easternShanShui:
            // Monet Impressionism × Liquid Glass ("莫奈印象 × 流动玻璃"): Periwinkle-Cerulean Zenith -> Cobalt-Violet Dusk -> Giverny Nocturne
            let g = glassDensity
            let d = glassDarkness
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.055, g: 0.078, b: 0.175, a: 0.34 + 0.36 * g + 0.20 * d),
                dusk:  RGBColor(r: 0.205, g: 0.255, b: 0.445, a: 0.38 + 0.34 * g + 0.16 * d),
                dawn:  RGBColor(r: 0.215, g: 0.365, b: 0.595, a: 0.40 + 0.34 * g + 0.14 * d),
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
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.025, g: 0.025, b: 0.040),
                dusk:  RGBColor(r: 0.07, g: 0.11, b: 0.24),
                dawn:  RGBColor(r: 0.08, g: 0.16, b: 0.36),
                level: daylight
            )
        case .ukiyoE:
            // Edo Woodblock Bokashi Sky: Berō-ai Prussian Blue zenith -> Persimmon Dusk -> Ai-zuri-e Indigo Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.050, g: 0.125, b: 0.235),
                dusk:  RGBColor(r: 0.785, g: 0.425, b: 0.345),
                dawn:  RGBColor(r: 0.105, g: 0.295, b: 0.445),
                level: daylight
            )
        case .inkWash:
            // Abstract Da-Xieyi Ran-Tian ("大写意染天留白") airy smoky ink zenith -> crisp Hero legibility!
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.046, g: 0.054, b: 0.070),
                dusk:  RGBColor(r: 0.212, g: 0.228, b: 0.240),
                dawn:  RGBColor(r: 0.235, g: 0.252, b: 0.258),
                level: daylight
            )
        case .gongbi:
            // Imperial Song Dynasty Gongbi silk-celadon & lapis-teal zenith -> Deep Lapis Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.042, g: 0.092, b: 0.135),
                dusk:  RGBColor(r: 0.165, g: 0.235, b: 0.285),
                dawn:  RGBColor(r: 0.125, g: 0.258, b: 0.298),
                level: daylight
            )
        case .bauhaus:
            // Constructivist-Cubist Bauhaus Prussian-Cobalt Zenith -> Dessau Nocturnal Blueprint
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.038, g: 0.048, b: 0.074),
                dusk:  RGBColor(r: 0.112, g: 0.188, b: 0.295),
                dawn:  RGBColor(r: 0.105, g: 0.205, b: 0.325),
                level: daylight
            )
        }
    }

    var skyTop: Color { skyTopRGB.color }

    var skyMidRGB: RGBColor {
        if isPinkAlpenglow {
            switch style.renderStyle {
            case .cinematicPhoto:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.065, g: 0.07, b: 0.14),
                    dusk:  RGBColor(r: 0.36, g: 0.30, b: 0.48),
                    dawn:  RGBColor(r: 0.51, g: 0.52, b: 0.70),
                    level: daylight
                )
            case .easternShanShui:
                let g = glassDensity
                let d = glassDarkness
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.105, g: 0.115, b: 0.235, a: 0.28 + 0.36 * g + 0.20 * d),
                    dusk:  RGBColor(r: 0.745, g: 0.585, b: 0.725, a: 0.32 + 0.36 * g + 0.14 * d),
                    dawn:  RGBColor(r: 0.875, g: 0.785, b: 0.865, a: 0.34 + 0.36 * g + 0.12 * d),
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
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.045, g: 0.035, b: 0.06),
                    dusk:  RGBColor(r: 0.22, g: 0.14, b: 0.28),
                    dawn:  RGBColor(r: 0.26, g: 0.24, b: 0.44),
                    level: daylight
                )
            case .ukiyoE:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.095, g: 0.195, b: 0.325),
                    dusk:  RGBColor(r: 0.915, g: 0.655, b: 0.605),
                    dawn:  RGBColor(r: 0.895, g: 0.855, b: 0.785),
                    level: daylight
                )
            case .inkWash:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.092, g: 0.112, b: 0.148),
                    dusk:  RGBColor(r: 0.815, g: 0.790, b: 0.782),
                    dawn:  RGBColor(r: 0.935, g: 0.915, b: 0.898),
                    level: daylight
                )
            case .gongbi:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.095, g: 0.170, b: 0.235),
                    dusk:  RGBColor(r: 0.825, g: 0.685, b: 0.650),
                    dawn:  RGBColor(r: 0.875, g: 0.795, b: 0.735),
                    level: daylight
                )
            case .bauhaus:
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.082, g: 0.105, b: 0.175),
                    dusk:  RGBColor(r: 0.815, g: 0.725, b: 0.715),
                    dawn:  RGBColor(r: 0.935, g: 0.882, b: 0.848),
                    level: daylight
                )
            }
        }
        switch style.renderStyle {
        case .cinematicPhoto:
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.05, g: 0.08, b: 0.14),
                dusk:  RGBColor(r: 0.24, g: 0.25, b: 0.38),
                dawn:  RGBColor(r: 0.22, g: 0.46, b: 0.66),
                level: daylight
            )
        case .easternShanShui:
            // Translucent Monet Lavender-Mist Glass Mid-Sky -> Rose-Violet Dusk -> Periwinkle Night
            let g = glassDensity
            let d = glassDarkness
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.095, g: 0.125, b: 0.245, a: 0.28 + 0.36 * g + 0.20 * d),
                dusk:  RGBColor(r: 0.685, g: 0.615, b: 0.745, a: 0.32 + 0.36 * g + 0.14 * d),
                dawn:  RGBColor(r: 0.835, g: 0.805, b: 0.875, a: 0.34 + 0.36 * g + 0.12 * d),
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
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.035, g: 0.032, b: 0.052),
                dusk:  RGBColor(r: 0.15, g: 0.13, b: 0.26),
                dawn:  RGBColor(r: 0.12, g: 0.28, b: 0.44),
                level: daylight
            )
        case .ukiyoE:
            // Classic Hiroshige/Hokusai warm Washi Cream mid-sky -> Persimmon Apricot Dusk -> Ai-zuri-e Indigo Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.095, g: 0.215, b: 0.355),
                dusk:  RGBColor(r: 0.945, g: 0.725, b: 0.515),
                dawn:  RGBColor(r: 0.885, g: 0.870, b: 0.770),
                level: daylight
            )
        case .inkWash:
            // Seamless luminous Raw Xuan Paper ("生宣大留白") mid-sky -> Jiangnan Misty Gray -> Pine-Soot Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.092, g: 0.114, b: 0.148),
                dusk:  RGBColor(r: 0.810, g: 0.802, b: 0.775),
                dawn:  RGBColor(r: 0.935, g: 0.922, b: 0.888),
                level: daylight
            )
        case .gongbi:
            // Warm Antique Song Imperial Silk ("古熟绢") mid-sky -> Celadon-Ochre Dusk -> Lapis Silk Night
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.095, g: 0.180, b: 0.235),
                dusk:  RGBColor(r: 0.795, g: 0.715, b: 0.585),
                dawn:  RGBColor(r: 0.865, g: 0.810, b: 0.685),
                level: daylight
            )
        case .bauhaus:
            // 275g Warm Weimar Archival Poster Paper Mid-Sky -> Dessau Twilight -> Cobalt Midnight
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.075, g: 0.108, b: 0.172),
                dusk:  RGBColor(r: 0.765, g: 0.750, b: 0.715),
                dawn:  RGBColor(r: 0.925, g: 0.895, b: 0.828),
                level: daylight
            )
        }
    }

    var skyMid: Color { skyMidRGB.color }

    var skyHorizon: Color {
        if isPinkAlpenglow {
            switch style.renderStyle {
            case .cinematicPhoto:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.10, g: 0.09, b: 0.18),
                    dusk:  RGBColor(r: 0.65, g: 0.45, b: 0.54),
                    dawn:  RGBColor(r: 0.81, g: 0.65, b: 0.70),
                    level: daylight
                )
            case .easternShanShui:
                let g = glassDensity
                let d = glassDarkness
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.155, g: 0.170, b: 0.305, a: 0.32 + 0.36 * g + 0.20 * d),
                    dusk:  RGBColor(r: 0.945, g: 0.675, b: 0.715, a: 0.36 + 0.34 * g + 0.14 * d),
                    dawn:  RGBColor(r: 0.985, g: 0.765, b: 0.735, a: 0.38 + 0.34 * g + 0.12 * d),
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
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.055, g: 0.04, b: 0.065),
                    dusk:  RGBColor(r: 0.46, g: 0.20, b: 0.28),
                    dawn:  RGBColor(r: 0.86, g: 0.56, b: 0.50),
                    level: daylight
                )
            case .ukiyoE:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.155, g: 0.285, b: 0.415),
                    dusk:  RGBColor(r: 0.955, g: 0.785, b: 0.725),
                    dawn:  RGBColor(r: 0.945, g: 0.675, b: 0.615),
                    level: daylight
                )
            case .inkWash:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.145, g: 0.172, b: 0.222),
                    dusk:  RGBColor(r: 0.885, g: 0.835, b: 0.818),
                    dawn:  RGBColor(r: 0.958, g: 0.885, b: 0.858),
                    level: daylight
                )
            case .gongbi:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.145, g: 0.245, b: 0.315),
                    dusk:  RGBColor(r: 0.915, g: 0.695, b: 0.645),
                    dawn:  RGBColor(r: 0.955, g: 0.715, b: 0.645),
                    level: daylight
                )
            case .bauhaus:
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.122, g: 0.168, b: 0.262),
                    dusk:  RGBColor(r: 0.915, g: 0.705, b: 0.655),
                    dawn:  RGBColor(r: 0.960, g: 0.765, b: 0.695),
                    level: daylight
                )
            }
        }
        switch style.renderStyle {
        case .cinematicPhoto:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.07, g: 0.11, b: 0.18),
                dusk:  RGBColor(r: 0.48, g: 0.36, b: 0.38),
                dawn:  RGBColor(r: 0.95, g: 0.74, b: 0.44),
                level: daylight
            )
        case .easternShanShui:
            // Impression, Sunrise Peach-Gold Horizon -> Mauve-Apricot Dusk -> Silver-Periwinkle Nocturne
            let g = glassDensity
            let d = glassDarkness
            return RGBColor.daylight3(
                night: RGBColor(r: 0.145, g: 0.185, b: 0.315, a: 0.32 + 0.36 * g + 0.20 * d),
                dusk:  RGBColor(r: 0.925, g: 0.695, b: 0.635, a: 0.36 + 0.34 * g + 0.14 * d),
                dawn:  RGBColor(r: 0.985, g: 0.785, b: 0.595, a: 0.38 + 0.34 * g + 0.12 * d),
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
            return RGBColor.daylight3(
                night: RGBColor(r: 0.045, g: 0.038, b: 0.055),
                dusk:  RGBColor(r: 0.36, g: 0.18, b: 0.18),
                dawn:  RGBColor(r: 0.82, g: 0.56, b: 0.26),
                level: daylight
            )
        case .ukiyoE:
            // Dawn Persimmon-Vermilion Bokashi Horizon -> Golden Washi Dusk -> Ai-zuri-e Mist
            return RGBColor.daylight3(
                night: RGBColor(r: 0.160, g: 0.300, b: 0.430),
                dusk:  RGBColor(r: 0.960, g: 0.855, b: 0.690),
                dawn:  RGBColor(r: 0.950, g: 0.640, b: 0.480),
                level: daylight
            )
        case .inkWash:
            // Poetic Qianjiang ("浅绛淡金") Warm Xuan Horizon -> Misty Ink Dusk -> Pine-Soot Lunar Mist
            return RGBColor.daylight3(
                night: RGBColor(r: 0.145, g: 0.175, b: 0.222),
                dusk:  RGBColor(r: 0.880, g: 0.855, b: 0.805),
                dawn:  RGBColor(r: 0.955, g: 0.915, b: 0.835),
                level: daylight
            )
        case .gongbi:
            // Imperial 24K Mud-Gold Dawn Horizon -> Ochre-Silk Dusk -> Deep Celadon-Lapis Mist
            return RGBColor.daylight3(
                night: RGBColor(r: 0.145, g: 0.255, b: 0.315),
                dusk:  RGBColor(r: 0.905, g: 0.685, b: 0.475),
                dawn:  RGBColor(r: 0.955, g: 0.750, b: 0.455),
                level: daylight
            )
        case .bauhaus:
            // Bauhaus Cadmium Ochre Horizon -> Warm Architectural Dusk -> Deep Cobalt Blueprint
            return RGBColor.daylight3(
                night: RGBColor(r: 0.115, g: 0.172, b: 0.265),
                dusk:  RGBColor(r: 0.875, g: 0.745, b: 0.565),
                dawn:  RGBColor(r: 0.955, g: 0.815, b: 0.515),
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
    /// - On Photo, Monet × Glass, Thangka, Ukiyo-e, Ink-Wash, Gongbi, and Bauhaus: dynamically samples the upper sky directly behind
    ///   the typography (`skyTopRGB` -> `skyMidRGB` at y ≈ 0.18), lifts Rec.709 luminance for reliable legibility, preserves & enriches the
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
        if isPinkAlpenglow && !usesGlassSurface {
            return RGBColor.daylight3(
                night: RGBColor(r: 0.05, g: 0.05, b: 0.11, a: 0.96),
                dusk:  RGBColor(r: 0.16, g: 0.11, b: 0.22, a: 0.95),
                dawn:  RGBColor(r: 0.15, g: 0.13, b: 0.25, a: 0.95),
                level: daylight
            )
        }
        switch style.renderStyle {
        case .cinematicPhoto:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.04, g: 0.05, b: 0.09, a: 0.96),
                dusk:  RGBColor(r: 0.09, g: 0.12, b: 0.21, a: 0.96),
                dawn:  RGBColor(r: 0.09, g: 0.15, b: 0.24, a: 0.95),
                level: daylight
            )
        case .easternShanShui:
            // Translucent Monet Lavender-Indigo Liquid Glass HUD veil (matches widget glass seamlessly!)
            let veil = pow(glassDarkness, 0.92)
            return RGBColor.daylight3(
                night: RGBColor(r: 0.045, g: 0.055, b: 0.135, a: 0.14 + 0.46 * veil),
                dusk:  RGBColor(r: 0.115, g: 0.110, b: 0.225, a: 0.14 + 0.44 * veil),
                dawn:  RGBColor(r: 0.105, g: 0.145, b: 0.265, a: 0.14 + 0.42 * veil),
                level: daylight
            )
        case .liquidGlass:
            // Smooth 60fps GPU-composited Control Center obsidian veil (0% = 0.005 hit-claim floor only;
            // 42% default = sleek translucent Control Center dark; 100% = deep smoked obsidian).
            // Driven strictly via SwiftUI/CoreGraphics alpha so NSGlassEffectView never rebuilds or flickers!
            let veil = pow(glassDarkness, 0.92)
            return Color(.sRGB, red: 0.022, green: 0.032, blue: 0.056, opacity: 0.005 + 0.50 * veil)
        case .thangka:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.03, g: 0.03, b: 0.05, a: 0.97),
                dusk:  RGBColor(r: 0.10, g: 0.11, b: 0.21, a: 0.96),
                dawn:  RGBColor(r: 0.11, g: 0.16, b: 0.29, a: 0.95),
                level: daylight
            )
        case .ukiyoE:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.045, g: 0.095, b: 0.165, a: 0.97),
                dusk:  RGBColor(r: 0.225, g: 0.145, b: 0.140, a: 0.96),
                dawn:  RGBColor(r: 0.085, g: 0.175, b: 0.255, a: 0.95),
                level: daylight
            )
        case .inkWash:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.048, g: 0.058, b: 0.072, a: 0.97),
                dusk:  RGBColor(r: 0.105, g: 0.118, b: 0.135, a: 0.96),
                dawn:  RGBColor(r: 0.118, g: 0.128, b: 0.140, a: 0.95),
                level: daylight
            )
        case .gongbi:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.038, g: 0.082, b: 0.112, a: 0.97),
                dusk:  RGBColor(r: 0.098, g: 0.145, b: 0.175, a: 0.96),
                dawn:  RGBColor(r: 0.086, g: 0.162, b: 0.184, a: 0.95),
                level: daylight
            )
        case .bauhaus:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.042, g: 0.048, b: 0.068, a: 0.97),
                dusk:  RGBColor(r: 0.088, g: 0.138, b: 0.225, a: 0.96),
                dawn:  RGBColor(r: 0.082, g: 0.145, b: 0.238, a: 0.95),
                level: daylight
            )
        }
    }

    var panelBgBottom: Color {
        if isPinkAlpenglow && !usesGlassSurface {
            return RGBColor.daylight3(
                night: RGBColor(r: 0.03, g: 0.03, b: 0.06, a: 0.97),
                dusk:  RGBColor(r: 0.20, g: 0.11, b: 0.17, a: 0.97),
                dawn:  RGBColor(r: 0.24, g: 0.14, b: 0.17, a: 0.96),
                level: daylight
            )
        }
        switch style.renderStyle {
        case .cinematicPhoto:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.02, g: 0.03, b: 0.05, a: 0.97),
                dusk:  RGBColor(r: 0.12, g: 0.10, b: 0.14, a: 0.97),
                dawn:  RGBColor(r: 0.18, g: 0.13, b: 0.10, a: 0.96),
                level: daylight
            )
        case .easternShanShui:
            let veil = pow(glassDarkness, 0.92)
            return RGBColor.daylight3(
                night: RGBColor(r: 0.032, g: 0.042, b: 0.105, a: 0.16 + 0.52 * veil),
                dusk:  RGBColor(r: 0.155, g: 0.105, b: 0.185, a: 0.16 + 0.50 * veil),
                dawn:  RGBColor(r: 0.185, g: 0.125, b: 0.175, a: 0.16 + 0.48 * veil),
                level: daylight
            )
        case .liquidGlass:
            let veil = pow(glassDarkness, 0.92)
            return Color(.sRGB, red: 0.014, green: 0.022, blue: 0.042, opacity: 0.005 + 0.60 * veil)
        case .thangka:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.02, g: 0.02, b: 0.03, a: 0.98),
                dusk:  RGBColor(r: 0.22, g: 0.10, b: 0.10, a: 0.96),
                dawn:  RGBColor(r: 0.28, g: 0.12, b: 0.09, a: 0.95),
                level: daylight
            )
        case .ukiyoE:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.032, g: 0.068, b: 0.125, a: 0.98),
                dusk:  RGBColor(r: 0.165, g: 0.120, b: 0.115, a: 0.97),
                dawn:  RGBColor(r: 0.135, g: 0.155, b: 0.155, a: 0.96),
                level: daylight
            )
        case .inkWash:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.032, g: 0.038, b: 0.048, a: 0.98),
                dusk:  RGBColor(r: 0.088, g: 0.094, b: 0.102, a: 0.97),
                dawn:  RGBColor(r: 0.125, g: 0.118, b: 0.102, a: 0.96),
                level: daylight
            )
        case .gongbi:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.026, g: 0.058, b: 0.082, a: 0.98),
                dusk:  RGBColor(r: 0.118, g: 0.122, b: 0.112, a: 0.97),
                dawn:  RGBColor(r: 0.135, g: 0.148, b: 0.118, a: 0.96),
                level: daylight
            )
        case .bauhaus:
            return RGBColor.daylight3(
                night: RGBColor(r: 0.028, g: 0.032, b: 0.046, a: 0.98),
                dusk:  RGBColor(r: 0.115, g: 0.095, b: 0.115, a: 0.97),
                dawn:  RGBColor(r: 0.148, g: 0.108, b: 0.088, a: 0.96),
                level: daylight
            )
        }
    }

    var cardSurface: Color {
        switch style.renderStyle {
        case .cinematicPhoto:  return Color.white.opacity(0.065)
        case .easternShanShui: return Color(red: 0.94, green: 0.90, blue: 0.98).opacity(0.085)
        case .liquidGlass:     return Color.white.opacity(0.075)
        case .thangka:         return Color(red: 0.96, green: 0.80, blue: 0.38).opacity(0.07)
        case .ukiyoE:          return Color(red: 0.94, green: 0.89, blue: 0.78).opacity(0.075)
        case .inkWash:         return Color(red: 0.93, green: 0.91, blue: 0.86).opacity(0.072)
        case .gongbi:          return Color(red: 0.94, green: 0.86, blue: 0.64).opacity(0.076)
        case .bauhaus:         return Color(red: 0.95, green: 0.92, blue: 0.85).opacity(0.075)
        }
    }

    var isPureLiquidGlass: Bool {
        style.renderStyle == .liquidGlass
    }

    var isMonet: Bool {
        style.renderStyle == .easternShanShui
    }

    /// True for styles that mount native macOS Liquid Glass lens refraction + analytical SDF optical rims (C Glass & B Monet × Glass).
    var usesGlassSurface: Bool {
        style.renderStyle == .liquidGlass || style.renderStyle == .easternShanShui
    }

    var isThangka: Bool {
        style.renderStyle == .thangka
    }

    var isUkiyoE: Bool {
        style.renderStyle == .ukiyoE
    }

    var isInkWash: Bool {
        style.renderStyle == .inkWash
    }

    var isGongbi: Bool {
        style.renderStyle == .gongbi
    }

    var isBauhaus: Bool {
        style.renderStyle == .bauhaus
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
    let ukiyoeBase: NSImage?
    let inkwashBase: NSImage?
    let gongbiBase: NSImage?
    let monetBase: NSImage?
    let bauhausBase: NSImage?
    let peakTopNormalized: Double
}

struct UkiyoEArtworkSet {
    let lit: NSImage?
    let twilight: NSImage?
    let night: NSImage?
    let peakTopNormalized: Double
}

enum StylizedArtKind: Hashable {
    case ukiyoE
    case inkWash
    case gongbi
    case monet
    case bauhaus
}

private struct ArtCacheKey: Hashable {
    let peak: FamousMountainPeak
    let kind: StylizedArtKind
}

private struct PreparedStylizedBase {
    let w: Int
    let h: Int
    let rawRGB: [Float]          // 3 floats per pixel (un-premultiplied Nano Banana RGBA base)
    let alpha: [UInt8]           // 1 byte per pixel
    let peakTopNormalized: Double // exact alpha-measured summit height of this artwork
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached zero-blur optical re-light renders for Ukiyo-e, Ink-Wash, Gongbi, Monet × Glass & Bauhaus (LRU-capped)
    private var artCache: [ArtCacheKey: UkiyoEArtworkSet] = [:]
    private var artLRU: [ArtCacheKey] = []
    private let maxStyleCacheEntries = 14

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
            ukiyoeBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_ukiyoe.png"),
            inkwashBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_inkwash.png"),
            gongbiBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_gongbi.png"),
            monetBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_monet.png"),
            bauhausBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_bauhaus.png"),
            peakTopNormalized: metaMap[id] ?? 0.35
        )
        cache[peak] = loaded
        return loaded
    }

    /// Returns cached Hokusai-Fractal Ukiyo-e Woodblock Print renders (Dawn / Twilight / Ai-zuri-e Night).
    func ukiyoEArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        stylizedArtwork(for: peak, kind: .ukiyoE)
    }

    /// Returns cached Chinese Abstract Da-Xieyi Ink-Wash ("大写意泼墨") renders (Qianjiang Dawn / Misty Ink / Pine-Soot Night).
    func inkWashArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        stylizedArtwork(for: peak, kind: .inkWash)
    }

    /// Returns cached Imperial Song Gongbi ("工笔画 · 青绿金碧") renders (Mud-Gold Dawn / Azurite Twilight / Lapis Silk Night).
    func gongbiArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        stylizedArtwork(for: peak, kind: .gongbi)
    }

    /// Returns cached Claude Monet Impressionist oil ("莫奈印象 × 玻璃") renders (Rose-Gold Dawn / Violet Twilight / Giverny Moonlight).
    func monetArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        stylizedArtwork(for: peak, kind: .monet)
    }

    /// Returns cached non-figurative Constructivist-Cubist Bauhaus ("包豪斯") renders (Weimar Dawn / Dessau Dusk / Midnight Blueprint).
    func bauhausArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        stylizedArtwork(for: peak, kind: .bauhaus)
    }

    private func stylizedArtwork(for peak: FamousMountainPeak, kind: StylizedArtKind) -> UkiyoEArtworkSet {
        let key = ArtCacheKey(peak: peak, kind: kind)
        if let hit = artCache[key] {
            if let idx = artLRU.firstIndex(of: key) {
                artLRU.remove(at: idx)
            }
            artLRU.append(key)
            return hit
        }

        let photo = assets(for: peak)
        let primaryBase: NSImage?
        switch kind {
        case .ukiyoE:  primaryBase = photo.ukiyoeBase
        case .inkWash: primaryBase = photo.inkwashBase
        case .gongbi:  primaryBase = photo.gongbiBase
        case .monet:   primaryBase = photo.monetBase
        case .bauhaus: primaryBase = photo.bauhausBase
        }
        guard let baseImage = primaryBase ?? photo.thangkaBase ?? photo.golden,
              let prepared = Self.prepareStylizedBase(
                baseImage,
                targetDim: 640,
                fallbackTop: photo.peakTopNormalized
              ) else {
            return UkiyoEArtworkSet(
                lit: primaryBase ?? photo.golden,
                twilight: photo.cold,
                night: photo.cold,
                peakTopNormalized: photo.peakTopNormalized
            )
        }

        let isPink = peak.isPinkAlpenglow
        let mirrorMetrics = (kind == .bauhaus) ? peak.bauhausMirrorLakeMetrics : peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)

        let litImg = Self.relightStylizedBase(
            source: prepared,
            kind: kind,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 0
        ) ?? baseImage

        let twilightImg = Self.relightStylizedBase(
            source: prepared,
            kind: kind,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 1
        ) ?? photo.cold

        let nightImg = Self.relightStylizedBase(
            source: prepared,
            kind: kind,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 2
        ) ?? photo.cold

        let built = UkiyoEArtworkSet(
            lit: litImg,
            twilight: twilightImg,
            night: nightImg,
            peakTopNormalized: prepared.peakTopNormalized
        )
        artCache[key] = built
        artLRU.append(key)
        while artLRU.count > maxStyleCacheEntries {
            let evicted = artLRU.removeFirst()
            artCache.removeValue(forKey: evicted)
        }
        return built
    }

    // MARK: - Zero-Blur Optical Re-Lighting Engine (Ukiyo-e / Ink-Wash / Song Gongbi)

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

    /// Decodes a peak's dedicated Nano Banana RGBA cutout at crisp Retina resolution
    /// and measures its exact alpha summit height once per peak for framing & optical re-lighting.
    private static func prepareStylizedBase(
        _ image: NSImage,
        targetDim: Int,
        fallbackTop: Double
    ) -> PreparedStylizedBase? {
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

        var rawRGB = [Float](repeating: 0, count: n * 3)
        var alpha = [UInt8](repeating: 0, count: n)
        var detectedTopRow = -1

        raw.withUnsafeBufferPointer { rPtr in
            rawRGB.withUnsafeMutableBufferPointer { rgbPtr in
                alpha.withUnsafeMutableBufferPointer { alPtr in
                    for y in 0..<h {
                        let rb = y * w
                        var opaqueInRow = 0
                        for x in 0..<w {
                            let i = rb + x
                            let o = i * 4
                            let aByte = rPtr[o + 3]
                            alPtr[i] = aByte
                            if aByte >= 120 {
                                opaqueInRow += 1
                            }
                            if aByte >= 4 {
                                let invA: Float = 255.0 / Float(aByte)
                                let p3 = i * 3
                                rgbPtr[p3 + 0] = min(1.0, (Float(rPtr[o + 0]) / 255.0) * invA)
                                rgbPtr[p3 + 1] = min(1.0, (Float(rPtr[o + 1]) / 255.0) * invA)
                                rgbPtr[p3 + 2] = min(1.0, (Float(rPtr[o + 2]) / 255.0) * invA)
                            }
                        }
                        if detectedTopRow < 0 && opaqueInRow >= 4 {
                            detectedTopRow = y
                        }
                    }
                }
            }
        }

        let peakTopNorm: Double = (detectedTopRow >= 0)
            ? min(0.55, max(0.15, Double(detectedTopRow) / Double(h)))
            : fallbackTop

        return PreparedStylizedBase(
            w: w,
            h: h,
            rawRGB: rawRGB,
            alpha: alpha,
            peakTopNormalized: peakTopNorm
        )
    }

    private static func relightStylizedBase(
        source: PreparedStylizedBase,
        kind: StylizedArtKind,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) -> NSImage? {
        let w = source.w
        let h = source.h
        let n = w * h
        var outBytes = [UInt8](repeating: 0, count: n * 4)

        source.rawRGB.withUnsafeBufferPointer { rawRGBPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                outBytes.withUnsafeMutableBufferPointer { outPtr in
                    Self.runStylizedRelightLoop(
                        rawRGBPtr: rawRGBPtr,
                        aPtr: aPtr,
                        outPtr: outPtr,
                        w: w,
                        h: h,
                        kind: kind,
                        isPink: isPink,
                        isMirrorLake: isMirrorLake,
                        shoreNorm: shoreNorm,
                        mode: mode
                    )
                }
            }
        }

        return makePremultipliedNSImage(bytes: outBytes, w: w, h: h)
    }

    private static func runStylizedRelightLoop(
        rawRGBPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        outPtr: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        kind: StylizedArtKind,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) {
        let invH: Float = 1.0 / Float(h)
        let grainAmp: Float = (kind == .inkWash) ? 0.025 : (kind == .gongbi ? 0.016 : 0.022)

        for y in 0..<h {
            let ny = Float(y) * invH
            let rowBase = y * w
            let uy = UInt32(y) &* 668265263

            for x in 0..<w {
                let i = rowBase + x
                let aByte = aPtr[i]
                if aByte < 2 { continue }

                let p3 = i * 3
                let r = rawRGBPtr[p3 + 0]
                let g = rawRGBPtr[p3 + 1]
                let b = rawRGBPtr[p3 + 2]
                let lum = 0.299 * r + 0.587 * g + 0.114 * b
                let blueDom = b - r
                let inkDark = 1.0 - smoothstepf(0.14, 0.34, lum)

                // Whisper-subtle deterministic paper / silk micro-tooth (Washi / Raw Xuan / Imperial Silk)
                var h1 = UInt32(x) &* 374761393 &+ uy
                h1 = (h1 ^ (h1 >> 13)) &* 1274126177
                let paperGrain = (Float((h1 >> 24) & 0xFF) / 255.0 - 0.5) * grainAmp

                var outR = r
                var outG = g
                var outB = b

                switch kind {
                case .ukiyoE:
                    if mode == 0 {
                        let isReflectionZone = isMirrorLake && ny > shoreNorm
                        let isSnowFoam = isReflectionZone
                            ? smoothstepf(0.42, 0.80, lum) * (1.0 - smoothstepf(0.14, 0.32, blueDom))
                            : smoothstepf(0.56, 0.88, lum) * (1.0 - smoothstepf(0.10, 0.28, blueDom))
                        let isMidLight = smoothstepf(0.32, 0.68, lum) * (1.0 - smoothstepf(0.14, 0.34, blueDom))

                        let heightWarm: Float
                        if isMirrorLake {
                            if ny <= shoreNorm {
                                heightWarm = (1.0 - smoothstepf(shoreNorm - 0.06, shoreNorm + 0.01, ny)) * 0.96
                            } else {
                                heightWarm = smoothstepf(shoreNorm, shoreNorm + 0.09, ny)
                                    * (1.0 - smoothstepf(0.84, 0.97, ny)) * 0.88
                            }
                        } else {
                            heightWarm = (1.0 - smoothstepf(0.54, 0.86, ny)) * 0.92 + 0.22
                        }

                        let sunW = clampf((isSnowFoam * 0.74 + isMidLight * 0.28) * heightWarm * (1.0 - inkDark), 0.0, 0.84)
                        if isPink {
                            outR = lerpf(outR, clampf(lerpf(0.96, 1.00, lum), 0.0, 1.0), sunW)
                            outG = lerpf(outG, clampf(lerpf(0.62, 0.82, lum), 0.0, 1.0), sunW)
                            outB = lerpf(outB, clampf(lerpf(0.60, 0.78, lum), 0.0, 1.0), sunW)
                        } else {
                            outR = lerpf(outR, clampf(lerpf(0.95, 1.00, lum), 0.0, 1.0), sunW)
                            outG = lerpf(outG, clampf(lerpf(0.64, 0.86, lum), 0.0, 1.0), sunW)
                            outB = lerpf(outB, clampf(lerpf(0.34, 0.56, lum), 0.0, 1.0), sunW)
                        }
                        let isWave = smoothstepf(0.06, 0.24, blueDom) * (1.0 - smoothstepf(0.55, 0.80, lum))
                        outR = lerpf(outR, outR * 0.86, isWave * 0.45)
                        outG = lerpf(outG, outG * 0.94, isWave * 0.45)
                        outB = lerpf(outB, clampf(outB * 1.06 + 0.02, 0.0, 1.0), isWave * 0.45)
                    } else if mode == 1 {
                        let coolT = 1.0 - inkDark * 0.60
                        outR = lerpf(outR, outR * 0.72 + 0.03, coolT * 0.65)
                        outG = lerpf(outG, outG * 0.83 + 0.04, coolT * 0.65)
                        outB = lerpf(outB, clampf(outB * 0.96 + 0.07, 0.0, 1.0), coolT * 0.65)
                    } else {
                        let t = clampf(pow(lum, Float(1.04)), 0.0, 1.0)
                        if t > 0.58 {
                            let u = (t - 0.58) / 0.42
                            outR = lerpf(0.30, 0.84, u)
                            outG = lerpf(0.46, 0.90, u)
                            outB = lerpf(0.64, 0.95, u)
                        } else if t > 0.20 {
                            let u = (t - 0.20) / 0.38
                            outR = lerpf(0.065, 0.30, u)
                            outG = lerpf(0.145, 0.46, u)
                            outB = lerpf(0.275, 0.64, u)
                        } else {
                            let u = t / 0.20
                            outR = lerpf(0.025, 0.065, u)
                            outG = lerpf(0.058, 0.145, u)
                            outB = lerpf(0.130, 0.275, u)
                        }
                    }

                case .inkWash:
                    // === CLASSICAL CHINESE SHAN-SHUI INK-WASH (中国传统水墨山水 · 浅绛淡金 / 烟岚淡墨 / 松烟月夜) ===
                    if mode == 0 {
                        // Subtle poetic Qianjiang ("浅绛淡金") dawn glaze kissing sunlit ridges while keeping 80%+ pure Song/Yuan Shuimo ink character!
                        let isRefl = isMirrorLake && ny > shoreNorm
                        let isSnow = isRefl ? smoothstepf(0.46, 0.86, lum) : smoothstepf(0.56, 0.90, lum)
                        let isMid = smoothstepf(0.30, 0.68, lum)
                        let heightWarm: Float
                        if isMirrorLake {
                            if ny <= shoreNorm {
                                heightWarm = (1.0 - smoothstepf(shoreNorm - 0.07, shoreNorm + 0.01, ny)) * 0.95
                            } else {
                                heightWarm = smoothstepf(shoreNorm, shoreNorm + 0.08, ny)
                                    * (1.0 - smoothstepf(0.84, 0.98, ny)) * 0.78
                            }
                        } else {
                            heightWarm = (1.0 - smoothstepf(0.56, 0.88, ny)) * 0.90 + 0.16
                        }
                        let goldW = clampf((isSnow * 0.42 + isMid * 0.15) * heightWarm * (1.0 - inkDark), 0.0, 0.44)
                        if isPink {
                            outR = lerpf(outR, clampf(lerpf(0.96, 0.99, lum), 0.0, 1.0), goldW)
                            outG = lerpf(outG, clampf(lerpf(0.76, 0.89, lum), 0.0, 1.0), goldW)
                            outB = lerpf(outB, clampf(lerpf(0.74, 0.86, lum), 0.0, 1.0), goldW)
                        } else {
                            outR = lerpf(outR, clampf(lerpf(0.95, 0.99, lum), 0.0, 1.0), goldW)
                            outG = lerpf(outG, clampf(lerpf(0.81, 0.92, lum), 0.0, 1.0), goldW)
                            outB = lerpf(outB, clampf(lerpf(0.58, 0.76, lum), 0.0, 1.0), goldW)
                        }
                        // Whisper of aged raw Xuan-paper warmth
                        outR = clampf(outR * 1.008, 0.0, 1.0)
                        outB = clampf(outB * 0.975, 0.0, 1.0)
                    } else if mode == 1 {
                        // Cool Jiangnan misty ink shadow below sunlight terminator
                        let coolT = 1.0 - inkDark * 0.52
                        outR = lerpf(outR, outR * 0.83 + 0.025, coolT * 0.56)
                        outG = lerpf(outG, outG * 0.88 + 0.035, coolT * 0.56)
                        outB = lerpf(outB, clampf(outB * 0.95 + 0.055, 0.0, 1.0), coolT * 0.56)
                    } else {
                        // Contemplative Moonlit Pine-Soot Ink Night ("松烟月夜" — vast Liubai glows softly as misty silver-indigo!)
                        let t = clampf(pow(lum, Float(1.18)), 0.0, 1.0)
                        if t > 0.58 {
                            let u = (t - 0.58) / 0.42
                            outR = lerpf(0.20, 0.54, u)
                            outG = lerpf(0.25, 0.60, u)
                            outB = lerpf(0.33, 0.68, u)
                        } else if t > 0.20 {
                            let u = (t - 0.20) / 0.38
                            outR = lerpf(0.052, 0.20, u)
                            outG = lerpf(0.070, 0.25, u)
                            outB = lerpf(0.102, 0.33, u)
                        } else {
                            let u = t / 0.20
                            outR = lerpf(0.022, 0.052, u)
                            outG = lerpf(0.028, 0.070, u)
                            outB = lerpf(0.044, 0.102, u)
                        }
                    }

                case .gongbi:
                    // === IMPERIAL SONG GONGBI (工笔画 · 金碧日照 / 青绿暮色 / 深青绢夜) ===
                    let mineralCool = max(b - r, g - r)
                    if mode == 0 {
                        // Imperial 24K Mud-Gold Sunrise warming clam-shell snow & ochre while keeping Malachite & Azurite jewel-vivid!
                        let isRefl = isMirrorLake && ny > shoreNorm
                        let isSnow = (isRefl ? smoothstepf(0.44, 0.84, lum) : smoothstepf(0.56, 0.88, lum))
                            * (1.0 - smoothstepf(0.08, 0.24, mineralCool))
                        let isOchre = smoothstepf(0.04, 0.22, r - b) * smoothstepf(0.28, 0.72, lum)
                        let heightWarm: Float
                        if isMirrorLake {
                            if ny <= shoreNorm {
                                heightWarm = (1.0 - smoothstepf(shoreNorm - 0.06, shoreNorm + 0.01, ny)) * 0.96
                            } else {
                                heightWarm = smoothstepf(shoreNorm, shoreNorm + 0.09, ny)
                                    * (1.0 - smoothstepf(0.84, 0.97, ny)) * 0.88
                            }
                        } else {
                            heightWarm = (1.0 - smoothstepf(0.56, 0.88, ny)) * 0.92 + 0.24
                        }
                        let sunW = clampf((isSnow * 0.74 + isOchre * 0.34) * heightWarm * (1.0 - inkDark), 0.0, 0.82)
                        if isPink {
                            outR = lerpf(outR, clampf(lerpf(0.96, 1.00, lum), 0.0, 1.0), sunW)
                            outG = lerpf(outG, clampf(lerpf(0.64, 0.84, lum), 0.0, 1.0), sunW)
                            outB = lerpf(outB, clampf(lerpf(0.60, 0.78, lum), 0.0, 1.0), sunW)
                        } else {
                            outR = lerpf(outR, clampf(lerpf(0.96, 1.00, lum), 0.0, 1.0), sunW)
                            outG = lerpf(outG, clampf(lerpf(0.68, 0.88, lum), 0.0, 1.0), sunW)
                            outB = lerpf(outB, clampf(lerpf(0.32, 0.54, lum), 0.0, 1.0), sunW)
                        }
                        let isMineral = smoothstepf(0.05, 0.22, mineralCool) * (1.0 - inkDark)
                        outR = lerpf(outR, outR * 0.90, isMineral * 0.38)
                        outG = lerpf(outG, clampf(outG * 1.05 + 0.01, 0.0, 1.0), isMineral * 0.38)
                        outB = lerpf(outB, clampf(outB * 1.06 + 0.01, 0.0, 1.0), isMineral * 0.38)
                    } else if mode == 1 {
                        let coolT = 1.0 - inkDark * 0.55
                        outR = lerpf(outR, outR * 0.70 + 0.02, coolT * 0.62)
                        outG = lerpf(outG, outG * 0.86 + 0.04, coolT * 0.62)
                        outB = lerpf(outB, clampf(outB * 0.98 + 0.06, 0.0, 1.0), coolT * 0.62)
                    } else {
                        let t = clampf(pow(lum, Float(1.06)), 0.0, 1.0)
                        let gKeep = smoothstepf(0.02, 0.16, g - r) * 0.45
                        if t > 0.58 {
                            let u = (t - 0.58) / 0.42
                            outR = lerpf(0.24, 0.80, u)
                            outG = lerpf(0.42, 0.88, u)
                            outB = lerpf(0.54, 0.92, u)
                        } else if t > 0.20 {
                            let u = (t - 0.20) / 0.38
                            outR = lerpf(0.055, 0.24, u)
                            outG = lerpf(0.145, 0.42, u)
                            outB = lerpf(0.220, 0.54, u)
                        } else {
                            let u = t / 0.20
                            outR = lerpf(0.022, 0.055, u)
                            outG = lerpf(0.062, 0.145, u)
                            outB = lerpf(0.105, 0.220, u)
                        }
                        outG = clampf(outG + gKeep * 0.06, 0.0, 1.0)
                    }

                case .monet:
                    // === CLAUDE MONET IMPRESSIONISM × LIQUID GLASS (莫奈印象 · 玫瑰晨曦 / 丁香暮色 / 吉维尼月夜) ===
                    if mode == 0 {
                        // En plein air Impression, Sunrise / Mont Kolsaas Dawn: warm rose-gold & apricot sunlight
                        // kissing snow impasto while keeping cobalt-violet & viridian-teal shadows singing!
                        let isRefl = isMirrorLake && ny > shoreNorm
                        let isSunlitImpasto = isRefl ? smoothstepf(0.46, 0.86, lum) : smoothstepf(0.54, 0.90, lum)
                        let isWarmTache = smoothstepf(0.04, 0.24, r - b) * smoothstepf(0.32, 0.84, lum)
                        let heightWarm: Float
                        if isMirrorLake {
                            if ny <= shoreNorm {
                                heightWarm = (1.0 - smoothstepf(shoreNorm - 0.06, shoreNorm + 0.01, ny)) * 0.96
                            } else {
                                heightWarm = smoothstepf(shoreNorm, shoreNorm + 0.08, ny)
                                    * (1.0 - smoothstepf(0.86, 0.98, ny)) * 0.88
                            }
                        } else {
                            heightWarm = (1.0 - smoothstepf(0.58, 0.92, ny)) * 0.90 + 0.22
                        }
                        let sunW = clampf((isSunlitImpasto * 0.44 + isWarmTache * 0.30) * heightWarm, 0.0, 0.54)
                        if isPink {
                            outR = lerpf(outR, clampf(lerpf(0.98, 1.00, lum), 0.0, 1.0), sunW)
                            outG = lerpf(outG, clampf(lerpf(0.72, 0.87, lum), 0.0, 1.0), sunW)
                            outB = lerpf(outB, clampf(lerpf(0.74, 0.88, lum), 0.0, 1.0), sunW)
                        } else {
                            outR = lerpf(outR, clampf(lerpf(0.98, 1.00, lum), 0.0, 1.0), sunW)
                            outG = lerpf(outG, clampf(lerpf(0.74, 0.90, lum), 0.0, 1.0), sunW)
                            outB = lerpf(outB, clampf(lerpf(0.54, 0.76, lum), 0.0, 1.0), sunW)
                        }
                        // Monet chromatic shadow vibrancy (ultramarine / lavender-violet / viridian — NEVER muddy black!)
                        let isCoolShadow = smoothstepf(0.02, 0.20, b - r) * (1.0 - smoothstepf(0.62, 0.88, lum))
                        outR = lerpf(outR, clampf(outR * 0.96 + 0.025, 0.0, 1.0), isCoolShadow * 0.36)
                        outG = lerpf(outG, clampf(outG * 0.97 + 0.012, 0.0, 1.0), isCoolShadow * 0.36)
                        outB = lerpf(outB, clampf(outB * 1.08 + 0.035, 0.0, 1.0), isCoolShadow * 0.36)
                    } else if mode == 1 {
                        // Dreamy Rouen Cathedral Cobalt-Violet & Periwinkle Impressionist Twilight below terminator
                        let softT: Float = 0.68
                        outR = lerpf(outR, clampf(outR * 0.72 + 0.085, 0.0, 1.0), softT)
                        outG = lerpf(outG, clampf(outG * 0.74 + 0.070, 0.0, 1.0), softT)
                        outB = lerpf(outB, clampf(outB * 0.94 + 0.145, 0.0, 1.0), softT)
                    } else {
                        // Poetic Giverny Moonlit Nocturne ("吉维尼月夜") — French Ultramarine, Cobalt-Violet & Silver-Lavender!
                        let t = clampf(pow(lum, Float(1.06)), 0.0, 1.0)
                        let tealKeep = smoothstepf(0.02, 0.16, g - r) * 0.38
                        if t > 0.60 {
                            let u = (t - 0.60) / 0.40
                            outR = lerpf(0.32, 0.76, u)
                            outG = lerpf(0.38, 0.81, u)
                            outB = lerpf(0.62, 0.94, u)
                        } else if t > 0.22 {
                            let u = (t - 0.22) / 0.38
                            outR = lerpf(0.095, 0.32, u)
                            outG = lerpf(0.120, 0.38, u)
                            outB = lerpf(0.285, 0.62, u)
                        } else {
                            let u = t / 0.22
                            outR = lerpf(0.042, 0.095, u)
                            outG = lerpf(0.052, 0.120, u)
                            outB = lerpf(0.145, 0.285, u)
                        }
                        outG = clampf(outG + tealKeep * 0.08, 0.0, 1.0)
                        outB = clampf(outB + tealKeep * 0.05, 0.0, 1.0)
                    }

                case .bauhaus:
                    // === CONSTRUCTIVIST-CUBIST BAUHAUS (包豪斯 · 毕加索立体主义拼贴 × 俄国构成主义 · 晨曦 / 暮色 / 极夜蓝图) ===
                    let maxC = max(r, max(g, b))
                    let minC = min(r, min(g, b))
                    let sat = (maxC > 0.001) ? (maxC - minC) / maxC : 0.0
                    let isPrimaryAccent = smoothstepf(0.24, 0.54, sat) * (1.0 - inkDark)
                    if mode == 0 {
                        // Crisp Weimar-Picasso Morning Light: warms chalk-ivory & papier-colle collage planes
                        // with golden raw-ochre glow while keeping thick Constructivist black ink beams razor-crisp!
                        let isPaperPlane = smoothstepf(0.62, 0.90, lum) * (1.0 - smoothstepf(0.14, 0.30, sat)) * (1.0 - inkDark)
                        let heightWarm: Float = isMirrorLake
                            ? ((ny <= shoreNorm) ? 0.94 : 0.80)
                            : ((1.0 - smoothstepf(0.58, 0.92, ny)) * 0.88 + 0.18)
                        let sunW = clampf(isPaperPlane * 0.38 * heightWarm, 0.0, 0.40)
                        if isPink {
                            outR = lerpf(outR, 0.99, sunW)
                            outG = lerpf(outG, 0.84, sunW)
                            outB = lerpf(outB, 0.79, sunW)
                        } else {
                            outR = lerpf(outR, 0.99, sunW)
                            outG = lerpf(outG, 0.88, sunW)
                            outB = lerpf(outB, 0.64, sunW)
                        }
                        // Preserve rich matte burnt-vermilion / raw-ochre / Prussian-cobalt collage blocks & velvet black girders
                        outR = lerpf(outR, clampf(outR * 1.045, 0.0, 1.0), isPrimaryAccent * 0.36)
                        outG = lerpf(outG, clampf(outG * 1.015, 0.0, 1.0), isPrimaryAccent * 0.36)
                        outB = lerpf(outB, clampf(outB * 1.035, 0.0, 1.0), isPrimaryAccent * 0.36)
                        outR = lerpf(outR, outR * 0.84, inkDark * 0.55)
                        outG = lerpf(outG, outG * 0.86, inkDark * 0.55)
                        outB = lerpf(outB, outB * 0.90, inkDark * 0.55)
                    } else if mode == 1 {
                        // Cool Dessau Prussian-Cobalt Twilight keeping every charcoal beam & geometric paper seam crystal crisp
                        let coolT = 1.0 - inkDark * 0.70
                        outR = lerpf(outR, outR * 0.66 + 0.025, coolT * 0.64)
                        outG = lerpf(outG, outG * 0.78 + 0.036, coolT * 0.64)
                        outB = lerpf(outB, clampf(outB * 0.95 + 0.072, 0.0, 1.0), coolT * 0.64)
                    } else {
                        // Constructivist Nocturnal Blueprint ("构成主义极夜蓝图") — Velvet Obsidian Girders, Prussian Blueprint Slabs & Restrained Vermilion Ember
                        let isRedPlane = smoothstepf(0.20, 0.44, r - max(g, b)) * (1.0 - inkDark)
                        let isCobaltPlane = smoothstepf(0.10, 0.30, b - r) * (1.0 - inkDark)
                        let t = clampf(pow(lum, Float(1.10)), 0.0, 1.0)
                        if t > 0.60 {
                            let u = (t - 0.60) / 0.40
                            outR = lerpf(0.22, 0.70, u)
                            outG = lerpf(0.32, 0.77, u)
                            outB = lerpf(0.46, 0.85, u)
                        } else if t > 0.20 {
                            let u = (t - 0.20) / 0.40
                            outR = lerpf(0.048, 0.22, u)
                            outG = lerpf(0.095, 0.32, u)
                            outB = lerpf(0.195, 0.46, u)
                        } else {
                            let u = t / 0.20
                            outR = lerpf(0.018, 0.048, u)
                            outG = lerpf(0.026, 0.095, u)
                            outB = lerpf(0.048, 0.195, u)
                        }
                        outB = lerpf(outB, clampf(outB + 0.15, 0.0, 1.0), isCobaltPlane * 0.65)
                        outR = lerpf(outR, 0.44, isRedPlane * 0.50)
                        outG = lerpf(outG, 0.15, isRedPlane * 0.50)
                        outB = lerpf(outB, 0.17, isRedPlane * 0.50)
                    }
                }

                outR = clampf(outR + paperGrain, 0.0, 1.0)
                outG = clampf(outG + paperGrain * 0.95, 0.0, 1.0)
                outB = clampf(outB + paperGrain * 0.82, 0.0, 1.0)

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

extension FamousMountainPeak {
    /// Pixel-verified horizontal Constructivist bar & reflection extents for the 4 non-figurative abstract Bauhaus lake peaks.
    var bauhausMirrorLakeMetrics: PeakMirrorLakeMetrics? {
        switch self {
        case .yangmaiyong:
            return PeakMirrorLakeMetrics(shoreNorm: 0.634, snowBaseNorm: nil, reflBottomNorm: 0.945)
        case .chomolonzo:
            return PeakMirrorLakeMetrics(shoreNorm: 0.606, snowBaseNorm: 0.595, reflBottomNorm: 0.915)
        case .cuoxuerenma:
            return PeakMirrorLakeMetrics(shoreNorm: 0.611, snowBaseNorm: 0.598, reflBottomNorm: 0.905)
        case .zhudongco:
            return PeakMirrorLakeMetrics(shoreNorm: 0.690, snowBaseNorm: 0.678, reflBottomNorm: 0.990)
        default:
            return nil
        }
    }
}

