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
            case .monetPrism:
                // Prism Monet × Colored Glass: ultra-clear crystal lavender-periwinkle glaze so desktop refraction shines brightly!
                let g = glassDensity
                let d = glassDarkness
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.058, g: 0.072, b: 0.175, a: 0.12 + 0.34 * g + 0.20 * d),
                    dusk:  RGBColor(r: 0.225, g: 0.215, b: 0.435, a: 0.13 + 0.34 * g + 0.16 * d),
                    dawn:  RGBColor(r: 0.245, g: 0.345, b: 0.595, a: 0.12 + 0.34 * g + 0.14 * d),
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
        case .monetPrism:
            // Prism Monet Colored-Glass Zenith ("琉璃莫奈"): Crystal Aqua-Sapphire -> Amethyst Dusk -> Venetian Nocturne
            let g = glassDensity
            let d = glassDarkness
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.048, g: 0.075, b: 0.185, a: 0.12 + 0.34 * g + 0.20 * d),
                dusk:  RGBColor(r: 0.185, g: 0.245, b: 0.465, a: 0.13 + 0.34 * g + 0.16 * d),
                dawn:  RGBColor(r: 0.185, g: 0.375, b: 0.625, a: 0.12 + 0.34 * g + 0.14 * d),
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
            case .monetPrism:
                let g = glassDensity
                let d = glassDarkness
                return RGBColor.daylight3RGB(
                    night: RGBColor(r: 0.098, g: 0.115, b: 0.255, a: 0.10 + 0.34 * g + 0.18 * d),
                    dusk:  RGBColor(r: 0.785, g: 0.565, b: 0.765, a: 0.10 + 0.34 * g + 0.14 * d),
                    dawn:  RGBColor(r: 0.885, g: 0.765, b: 0.885, a: 0.09 + 0.34 * g + 0.12 * d),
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
        case .monetPrism:
            // Iridescent Opalescent Aqua-Lavender Mid-Sky -> Amethyst Dusk -> Crystal Periwinkle Night
            let g = glassDensity
            let d = glassDarkness
            return RGBColor.daylight3RGB(
                night: RGBColor(r: 0.088, g: 0.130, b: 0.265, a: 0.10 + 0.34 * g + 0.18 * d),
                dusk:  RGBColor(r: 0.705, g: 0.615, b: 0.805, a: 0.10 + 0.34 * g + 0.14 * d),
                dawn:  RGBColor(r: 0.805, g: 0.845, b: 0.925, a: 0.09 + 0.34 * g + 0.12 * d),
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
            case .monetPrism:
                let g = glassDensity
                let d = glassDarkness
                return RGBColor.daylight3(
                    night: RGBColor(r: 0.145, g: 0.165, b: 0.335, a: 0.12 + 0.34 * g + 0.18 * d),
                    dusk:  RGBColor(r: 0.965, g: 0.655, b: 0.745, a: 0.13 + 0.34 * g + 0.14 * d),
                    dawn:  RGBColor(r: 1.000, g: 0.745, b: 0.755, a: 0.14 + 0.34 * g + 0.12 * d),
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
        case .monetPrism:
            // Prism Monet Venetian Coral-Apricot Glass Horizon -> Iridescent Lavender Dusk -> Aqua-Cobalt Nocturne
            let g = glassDensity
            let d = glassDarkness
            return RGBColor.daylight3(
                night: RGBColor(r: 0.135, g: 0.195, b: 0.345, a: 0.12 + 0.34 * g + 0.18 * d),
                dusk:  RGBColor(r: 0.955, g: 0.675, b: 0.665, a: 0.13 + 0.34 * g + 0.14 * d),
                dawn:  RGBColor(r: 1.000, g: 0.765, b: 0.585, a: 0.14 + 0.34 * g + 0.12 * d),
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
    /// - On Photo, Monet × Glass, Prism Monet, Thangka, Ukiyo-e, Ink-Wash, and Gongbi: dynamically samples the upper sky directly behind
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
        case .monetPrism:
            // Translucent Venetian Amethyst-Sapphire Colored Glass HUD veil
            let veil = pow(glassDarkness, 0.92)
            return RGBColor.daylight3(
                night: RGBColor(r: 0.042, g: 0.056, b: 0.148, a: 0.08 + 0.44 * veil),
                dusk:  RGBColor(r: 0.118, g: 0.105, b: 0.242, a: 0.08 + 0.42 * veil),
                dawn:  RGBColor(r: 0.095, g: 0.155, b: 0.285, a: 0.08 + 0.40 * veil),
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
        case .monetPrism:
            let veil = pow(glassDarkness, 0.92)
            return RGBColor.daylight3(
                night: RGBColor(r: 0.028, g: 0.046, b: 0.118, a: 0.09 + 0.50 * veil),
                dusk:  RGBColor(r: 0.158, g: 0.098, b: 0.205, a: 0.09 + 0.48 * veil),
                dawn:  RGBColor(r: 0.185, g: 0.125, b: 0.195, a: 0.09 + 0.46 * veil),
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
        case .monetPrism:      return Color(red: 0.92, green: 0.92, blue: 1.00).opacity(0.088)
        }
    }

    var isPureLiquidGlass: Bool {
        style.renderStyle == .liquidGlass
    }

    var isMonet: Bool {
        style.renderStyle == .easternShanShui || style.renderStyle == .monetPrism
    }

    var isMonetPrism: Bool {
        style.renderStyle == .monetPrism
    }

    /// True for styles that mount native macOS Liquid Glass lens refraction + analytical SDF optical rims (C Glass, B Monet & H Prism Monet).
    var usesGlassSurface: Bool {
        style.renderStyle == .liquidGlass || style.renderStyle == .easternShanShui || style.renderStyle == .monetPrism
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
    let monetPrismBase: NSImage?
    let peakTopNormalized: Double
}

struct UkiyoEArtworkSet {
    let lit: NSImage?
    let twilight: NSImage?
    let night: NSImage?
    let peakTopNormalized: Double
}

struct LiquidGlassSculptSet {
    let darkDepth: NSImage?
    let coolBody: NSImage?
    let warmBody: NSImage?
    let peakTopNormalized: Double
}

enum StylizedArtKind: Hashable {
    case ukiyoE
    case inkWash
    case gongbi
    case monet
    case monetPrism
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

    // Cached optical re-light renders for Ukiyo-e, Ink-Wash, Gongbi, Monet × Glass & Prism Monet (LRU-capped)
    private var artCache: [ArtCacheKey: UkiyoEArtworkSet] = [:]
    private var artLRU: [ArtCacheKey] = []
    private let maxStyleCacheEntries = 14

    // Cached line-free volumetric sculpted Liquid Glass optical maps (LRU-capped)
    private var liquidGlassCache: [FamousMountainPeak: LiquidGlassSculptSet] = [:]
    private var liquidGlassLRU: [FamousMountainPeak] = []
    private let maxLiquidGlassEntries = 12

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
            monetPrismBase: NSImage(contentsOfFile: "\(baseDir)/\(id)_monet_prism.png"),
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

    /// Returns cached Ultra-Impressionist Colored-Glass Prism Monet ("琉璃莫奈 · 彩色折射玻璃") renders (Sunlit Crystal / Twilight Glass / Venetian Nocturne).
    func monetPrismArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        stylizedArtwork(for: peak, kind: .monetPrism)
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
        case .ukiyoE:     primaryBase = photo.ukiyoeBase
        case .inkWash:    primaryBase = photo.inkwashBase
        case .gongbi:     primaryBase = photo.gongbiBase
        case .monet:      primaryBase = photo.monetBase
        case .monetPrism: primaryBase = photo.monetPrismBase
        }
        guard let baseImage = primaryBase ?? photo.monetBase ?? photo.golden,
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
        let mirrorMetrics = peak.mirrorLakeMetrics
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
        if kind == .monetPrism {
            return Self.relightMonetPrismGlass(
                source: source,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: mode
            )
        }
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
                    // === QI BAISHI BOLD XIEYI INK-AND-COLOR (齐白石山水 · 朝阳朱砂花青 / 花青暮岚 / 松烟花青暗朱) ===
                    let maxC = max(r, max(g, b))
                    let minC = min(r, min(g, b))
                    let chroma: Float = maxC - minC
                    let neutralMask: Float = 1.0 - smoothstepf(0.07, 0.24, chroma)
                    let warmPigment = smoothstepf(0.08, 0.28, r - b)
                    let cinnabar = smoothstepf(0.14, 0.36, r - g) * smoothstepf(0.12, 0.30, r - b)
                    let flowerBlue = smoothstepf(0.05, 0.20, b - r)

                    if mode == 0 {
                        // Preserve Qi Baishi's iconic Flower-Blue (花青), Burnt Ochre (赭石), Cinnabar (朱砂) & pitch-black Jiao-Mo (焦墨)
                        // while kissing untouched neutral Xuan-paper snow/lake with subtle golden-rose sunrise warmth!
                        let isRefl = isMirrorLake && ny > shoreNorm
                        let isSnow = (isRefl ? smoothstepf(0.50, 0.88, lum) : smoothstepf(0.60, 0.92, lum)) * neutralMask
                        let heightWarm: Float
                        if isMirrorLake {
                            if ny <= shoreNorm {
                                heightWarm = (1.0 - smoothstepf(shoreNorm - 0.07, shoreNorm + 0.01, ny)) * 0.92
                            } else {
                                heightWarm = smoothstepf(shoreNorm, shoreNorm + 0.08, ny)
                                    * (1.0 - smoothstepf(0.84, 0.98, ny)) * 0.72
                            }
                        } else {
                            heightWarm = (1.0 - smoothstepf(0.56, 0.88, ny)) * 0.88 + 0.14
                        }
                        let goldW = clampf(isSnow * 0.36 * heightWarm * (1.0 - inkDark), 0.0, 0.36)
                        if isPink {
                            outR = lerpf(outR, clampf(lerpf(0.97, 1.00, lum), 0.0, 1.0), goldW)
                            outG = lerpf(outG, clampf(lerpf(0.79, 0.90, lum), 0.0, 1.0), goldW)
                            outB = lerpf(outB, clampf(lerpf(0.76, 0.87, lum), 0.0, 1.0), goldW)
                        } else {
                            outR = lerpf(outR, clampf(lerpf(0.97, 1.00, lum), 0.0, 1.0), goldW)
                            outG = lerpf(outG, clampf(lerpf(0.84, 0.93, lum), 0.0, 1.0), goldW)
                            outB = lerpf(outB, clampf(lerpf(0.64, 0.79, lum), 0.0, 1.0), goldW)
                        }
                        let warmLift: Float = (warmPigment * 0.045 + cinnabar * 0.040) * heightWarm
                        outR = clampf(outR + warmLift, 0.0, 1.0)
                        outG = clampf(outG + warmLift * 0.32, 0.0, 1.0)
                    } else if mode == 1 {
                        // Cool poetic Flower-Blue Dusk ("花青暮岚 · 淡绛"): preserves Cinnabar warmth & pitch-black Jiao-Mo crispness
                        let coolT: Float = (1.0 - inkDark * 0.62) * (1.0 - cinnabar * 0.35)
                        outR = lerpf(outR, outR * 0.82 + 0.022, coolT * 0.56)
                        outG = lerpf(outG, outG * 0.87 + 0.032, coolT * 0.56)
                        outB = lerpf(outB, clampf(outB * 0.96 + 0.056, 0.0, 1.0), coolT * 0.56)
                    } else {
                        // Moonlit Qi Baishi Night ("松烟花青月夜 · 暗朱"): silver-indigo Xuan moonlight + Flower-Blue & subtle Cinnabar ember
                        let t = clampf(pow(lum, Float(1.16)), 0.0, 1.0)
                        if t > 0.58 {
                            let u = (t - 0.58) / 0.42
                            outR = lerpf(0.19, 0.52, u)
                            outG = lerpf(0.24, 0.58, u)
                            outB = lerpf(0.32, 0.67, u)
                        } else if t > 0.20 {
                            let u = (t - 0.20) / 0.38
                            outR = lerpf(0.050, 0.19, u)
                            outG = lerpf(0.068, 0.24, u)
                            outB = lerpf(0.102, 0.32, u)
                        } else {
                            let u = t / 0.20
                            outR = lerpf(0.020, 0.050, u)
                            outG = lerpf(0.026, 0.068, u)
                            outB = lerpf(0.042, 0.102, u)
                        }
                        let notInk: Float = 1.0 - inkDark * 0.80
                        outR = clampf(outR + (warmPigment * 0.110 + cinnabar * 0.160) * notInk, 0.0, 1.0)
                        outG = clampf(outG + (warmPigment * 0.045 + flowerBlue * 0.032) * notInk, 0.0, 1.0)
                        outB = clampf(outB + (flowerBlue * 0.105 - warmPigment * 0.040) * notInk, 0.0, 1.0)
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

                case .monetPrism:
                    break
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

    // MARK: - Prism Monet Colored-Glass Optical Engine ("琉璃莫奈 · 彩色玻璃折射与反射")
    // Converts ultra-Impressionist broken-color impasto brushstrokes into smoothly polished 3D convex
    // colored art glass (Murano / Tiffany stained crystal) where high-chroma regions physically:
    //   1. Refract & disperse internal R/G/B wavelengths (Cauchy chromatic dispersion along brush dome normals)
    //   2. Reflect dual glossy curved sky-window & internal jewel-tinted reflections (Schlick Fresnel F0=0.08)
    //   3. Transmit live macOS Liquid Glass backdrop light through Beer-Lambert translucent jewel alpha (0.60..0.97)

    private static func boxBlurFloat(
        src: UnsafeBufferPointer<Float>,
        dst: UnsafeMutableBufferPointer<Float>,
        tmp: UnsafeMutableBufferPointer<Float>,
        w: Int,
        h: Int,
        rad: Int
    ) {
        let inv: Float = 1.0 / Float(2 * rad + 1)
        for y in 0..<h {
            let row = y * w
            var acc: Float = 0.0
            for dx in -rad...rad {
                let cx = dx < 0 ? 0 : (dx >= w ? w - 1 : dx)
                acc += src[row + cx]
            }
            tmp[row] = acc * inv
            if w > 1 {
                for x in 1..<w {
                    let xAdd = x + rad < w ? x + rad : w - 1
                    let xSub = x - rad - 1 >= 0 ? x - rad - 1 : 0
                    acc += src[row + xAdd] - src[row + xSub]
                    tmp[row + x] = acc * inv
                }
            }
        }
        for x in 0..<w {
            var acc: Float = 0.0
            for dy in -rad...rad {
                let cy = dy < 0 ? 0 : (dy >= h ? h - 1 : dy)
                acc += tmp[cy * w + x]
            }
            dst[x] = acc * inv
            if h > 1 {
                for y in 1..<h {
                    let yAdd = y + rad < h ? y + rad : h - 1
                    let ySub = y - rad - 1 >= 0 ? y - rad - 1 : 0
                    acc += tmp[yAdd * w + x] - tmp[ySub * w + x]
                    dst[y * w + x] = acc * inv
                }
            }
        }
    }

    @inline(__always)
    private static func samplePreparedBilinear(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        w: Int,
        h: Int,
        fx: Float,
        fy: Float
    ) -> (r: Float, g: Float, b: Float, a: Float) {
        let cx = clampf(fx, 0.0, Float(w - 1))
        let cy = clampf(fy, 0.0, Float(h - 1))
        let x0 = Int(cx)
        let y0 = Int(cy)
        let x1 = x0 + 1 < w ? x0 + 1 : w - 1
        let y1 = y0 + 1 < h ? y0 + 1 : h - 1
        let tx = cx - Float(x0)
        let ty = cy - Float(y0)

        let w00 = (1.0 - tx) * (1.0 - ty)
        let w10 = tx * (1.0 - ty)
        let w01 = (1.0 - tx) * ty
        let w11 = tx * ty

        let i00 = y0 * w + x0
        let i10 = y0 * w + x1
        let i01 = y1 * w + x0
        let i11 = y1 * w + x1

        let p00 = i00 * 3
        let p10 = i10 * 3
        let p01 = i01 * 3
        let p11 = i11 * 3

        let r = rgbPtr[p00 + 0] * w00 + rgbPtr[p10 + 0] * w10 + rgbPtr[p01 + 0] * w01 + rgbPtr[p11 + 0] * w11
        let g = rgbPtr[p00 + 1] * w00 + rgbPtr[p10 + 1] * w10 + rgbPtr[p01 + 1] * w01 + rgbPtr[p11 + 1] * w11
        let b = rgbPtr[p00 + 2] * w00 + rgbPtr[p10 + 2] * w10 + rgbPtr[p01 + 2] * w01 + rgbPtr[p11 + 2] * w11
        let a = (Float(aPtr[i00]) * w00 + Float(aPtr[i10]) * w10 + Float(aPtr[i01]) * w01 + Float(aPtr[i11]) * w11) / 255.0
        return (r, g, b, a)
    }

    @inline(__always)
    private static func evalColoredGlassEnv(
        rx: Float,
        ry: Float,
        rz: Float,
        mode: Int,
        isPink: Bool
    ) -> (r: Float, g: Float, b: Float) {
        let sunX: Float = (mode == 2) ? 0.44 : -0.42
        let sunY: Float = -0.60
        let sunZ: Float = 0.66
        let dotSun: Float = max(0.0, rx * sunX + ry * sunY + rz * sunZ)
        // Razor-crisp wet-glass micro-sparkle + studio softbox reflection
        let specWindow: Float = pow(dotSun, Float(48.0)) * 0.90
            + pow(dotSun, Float(20.0)) * 1.38
            + pow(dotSun, Float(7.0)) * 0.28

        // Dual counter-curved bent-glass mirror reflection ribbons
        let band1Arg: Float = rx * 0.64 + ry * 0.84 + 0.16
        let band2Arg: Float = rx * -0.58 + ry * 0.80 - 0.32
        let skyRibbon: Float = exp(-band1Arg * band1Arg * Float(36.0)) * 0.68
            + exp(-band2Arg * band2Arg * Float(44.0)) * 0.42

        // Opposing horizon iridescent sky bounce
        let bounceDot: Float = max(0.0, rx * (-sunX) + ry * 0.44 + rz * 0.56)
        let bounceGlow: Float = pow(bounceDot, Float(9.0)) * 0.42

        if mode == 0 {
            let wG: Float = isPink ? 0.88 : 0.95
            let wB: Float = isPink ? 0.90 : 0.82
            return (
                specWindow * 1.00 + skyRibbon * 0.98 + bounceGlow * 0.66,
                specWindow * wG   + skyRibbon * 0.97 + bounceGlow * 0.90,
                specWindow * wB   + skyRibbon * 1.00 + bounceGlow * 1.00
            )
        } else if mode == 1 {
            return (
                specWindow * 0.92 + skyRibbon * 0.82 + bounceGlow * 0.90,
                specWindow * 0.94 + skyRibbon * 0.88 + bounceGlow * 0.76,
                specWindow * 1.00 + skyRibbon * 1.00 + bounceGlow * 0.98
            )
        } else {
            return (
                specWindow * 0.82 + skyRibbon * 0.70 + bounceGlow * 0.70,
                specWindow * 0.92 + skyRibbon * 0.86 + bounceGlow * 0.82,
                specWindow * 1.00 + skyRibbon * 1.00 + bounceGlow * 1.00
            )
        }
    }

    private static func relightMonetPrismGlass(
        source: PreparedStylizedBase,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) -> NSImage? {
        let w = source.w
        let h = source.h
        let n = w * h

        var hRaw = [Float](repeating: 0.0, count: n)
        var hGlass = [Float](repeating: 0.0, count: n)
        var aRaw = [Float](repeating: 0.0, count: n)
        var aBlur = [Float](repeating: 0.0, count: n)
        var tmp = [Float](repeating: 0.0, count: n)
        var outBytes = [UInt8](repeating: 0, count: n * 4)

        source.rawRGB.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                // Pass 1: Build sculpted glass heightfield from Impressionist impasto strokes & chromatic intensity
                for i in 0..<n {
                    let aF: Float = Float(aPtr[i]) / 255.0
                    aRaw[i] = aF
                    if aF < 0.01 { continue }
                    let p3 = i * 3
                    let r = rgbPtr[p3 + 0]
                    let g = rgbPtr[p3 + 1]
                    let b = rgbPtr[p3 + 2]
                    let lum: Float = 0.299 * r + 0.587 * g + 0.114 * b
                    let maxC = max(r, max(g, b))
                    let minC = min(r, min(g, b))
                    let sat: Float = (maxC > 0.001) ? (maxC - minC) / maxC : 0.0
                    hRaw[i] = (lum * 0.62 + sat * 0.38) * aF
                }

                // Pass 2: Two-stage separable blur turns rough brush grain into liquid-polished convex glass lenslets
                hRaw.withUnsafeBufferPointer { srcPtr in
                    hGlass.withUnsafeMutableBufferPointer { dstPtr in
                        tmp.withUnsafeMutableBufferPointer { tmpPtr in
                            Self.boxBlurFloat(src: srcPtr, dst: dstPtr, tmp: tmpPtr, w: w, h: h, rad: 3)
                        }
                    }
                }
                hGlass.withUnsafeBufferPointer { srcPtr in
                    hRaw.withUnsafeMutableBufferPointer { dstPtr in
                        tmp.withUnsafeMutableBufferPointer { tmpPtr in
                            Self.boxBlurFloat(src: srcPtr, dst: dstPtr, tmp: tmpPtr, w: w, h: h, rad: 2)
                        }
                    }
                }
                aRaw.withUnsafeBufferPointer { srcPtr in
                    aBlur.withUnsafeMutableBufferPointer { dstPtr in
                        tmp.withUnsafeMutableBufferPointer { tmpPtr in
                            Self.boxBlurFloat(src: srcPtr, dst: dstPtr, tmp: tmpPtr, w: w, h: h, rad: 5)
                        }
                    }
                }

                // Pass 2.5: Normalize smoothed glass height by blurred alpha to prevent artificial sky-cliff rim artifacts
                for i in 0..<n {
                    let ab = aBlur[i]
                    hGlass[i] = (ab > 0.04) ? clampf(hRaw[i] / max(ab, 0.12), 0.0, 1.0) : 0.0
                }

                // Pass 3: Per-pixel boosted Snell/Cauchy chromatic dispersion, Beer-Lambert crystal depth & Fresnel reflection
                hGlass.withUnsafeBufferPointer { hNormPtr in
                    aBlur.withUnsafeBufferPointer { aBlurPtr in
                        outBytes.withUnsafeMutableBufferPointer { outPtr in
                            let invH: Float = 1.0 / Float(h)
                            let gPow: Float = (mode == 0) ? 1.15 : ((mode == 1) ? 1.21 : 1.28)
                            let satGain: Float = (mode == 0) ? 0.84 : ((mode == 1) ? 0.74 : 0.66)
                            let modeReflGain: Float = (mode == 0) ? 1.10 : ((mode == 1) ? 0.98 : 0.92)
                            let edgeGain: Float = (mode == 0) ? 0.34 : 0.30
                            let lightDirX: Float = (mode == 2) ? 0.68 : -0.68
                            let lightDirY: Float = -0.73

                            for y in 0..<h {
                                let nyPos: Float = Float(y) * invH
                                let row = y * w
                                let ym2 = y > 1 ? y - 2 : 0
                                let yp2 = y + 2 < h ? y + 2 : h - 1
                                let rowM2 = ym2 * w
                                let rowP2 = yp2 * w

                                for x in 0..<w {
                                    let i = row + x
                                    let aByte = aPtr[i]
                                    if aByte < 2 {
                                        let o = i * 4
                                        outPtr[o + 0] = 0
                                        outPtr[o + 1] = 0
                                        outPtr[o + 2] = 0
                                        outPtr[o + 3] = 0
                                        continue
                                    }

                                    let baseA: Float = Float(aByte) / 255.0
                                    let p3 = i * 3
                                    let r0 = rgbPtr[p3 + 0]
                                    let g0 = rgbPtr[p3 + 1]
                                    let b0 = rgbPtr[p3 + 2]
                                    let lum: Float = 0.299 * r0 + 0.587 * g0 + 0.114 * b0
                                    let maxC = max(r0, max(g0, b0))
                                    let minC = min(r0, min(g0, b0))
                                    let sat: Float = (maxC > 0.001) ? (maxC - minC) / maxC : 0.0

                                    // Chromaticity gate: high-chroma regions act as vivid crystal-translucent Murano glass
                                    let chromaGate = smoothstepf(0.07, 0.32, sat)
                                    let interiorMask = smoothstepf(0.55, 0.96, aBlurPtr[i])

                                    let xm2 = x > 1 ? x - 2 : 0
                                    let xp2 = x + 2 < w ? x + 2 : w - 1

                                    let igx: Float = (hNormPtr[row + xp2] - hNormPtr[row + xm2]) * interiorMask
                                    let igy: Float = (hNormPtr[rowP2 + x] - hNormPtr[rowM2 + x]) * interiorMask
                                    let interiorGrad: Float = (igx * igx + igy * igy).squareRoot()

                                    let egx: Float = (aBlurPtr[row + xp2] - aBlurPtr[row + xm2]) * 0.22
                                    let egy: Float = (aBlurPtr[rowP2 + x] - aBlurPtr[rowM2 + x]) * 0.22
                                    let gx: Float = igx * 0.98 + egx
                                    let gy: Float = igy * 0.98 + egy

                                    let bump = lerpf(6.5, 15.5, chromaGate)
                                    var nx: Float = -gx * bump
                                    var ny: Float = -gy * bump
                                    var nz: Float = 1.0
                                    let invNLen: Float = 1.0 / (nx * nx + ny * ny + nz * nz).squareRoot()
                                    nx *= invNLen
                                    ny *= invNLen
                                    nz *= invNLen

                                    // 1. Boosted Snell + Cauchy R/G/B Chromatic Dispersion Refraction along polished lenslet normal
                                    let disp: Float = 2.8 + 7.6 * chromaGate
                                    let fx = Float(x)
                                    let fy = Float(y)
                                    let sR = Self.samplePreparedBilinear(rgbPtr: rgbPtr, aPtr: aPtr, w: w, h: h, fx: fx + nx * disp * 1.65, fy: fy + ny * disp * 1.65)
                                    let sG = Self.samplePreparedBilinear(rgbPtr: rgbPtr, aPtr: aPtr, w: w, h: h, fx: fx + nx * disp * 0.35, fy: fy + ny * disp * 0.35)
                                    let sB = Self.samplePreparedBilinear(rgbPtr: rgbPtr, aPtr: aPtr, w: w, h: h, fx: fx - nx * disp * 1.60, fy: fy - ny * disp * 1.60)
                                    let rRef = sR.a >= 0.45 ? sR.r : r0
                                    let gRef = sG.a >= 0.45 ? sG.g : g0
                                    let bRef = sB.a >= 0.45 ? sB.b : b0

                                    let refMix = lerpf(0.32, 0.88, chromaGate)
                                    var outR = lerpf(r0, rRef, refMix)
                                    var outG = lerpf(g0, gRef, refMix)
                                    var outB = lerpf(b0, bRef, refMix)

                                    // 2. Beer-Lambert Jewel Stained-Glass Depth & High-Clarity Saturation
                                    outR = pow(clampf(outR, 0.001, 1.0), gPow)
                                    outG = pow(clampf(outG, 0.001, 1.0), gPow)
                                    outB = pow(clampf(outB, 0.001, 1.0), gPow)

                                    let avgC: Float = (outR + outG + outB) / 3.0
                                    let satBoost: Float = 1.0 + satGain * chromaGate
                                    outR = clampf(avgC + (outR - avgC) * satBoost, 0.0, 1.0)
                                    outG = clampf(avgC + (outG - avgC) * satBoost, 0.0, 1.0)
                                    outB = clampf(avgC + (outB - avgC) * satBoost, 0.0, 1.0)

                                    let maxV = max(outR, max(outG, outB))
                                    let tintR: Float = maxV > 0.05 ? clampf(outR / maxV, 0.0, 1.0) : 0.72
                                    let tintG: Float = maxV > 0.05 ? clampf(outG / maxV, 0.0, 1.0) : 0.82
                                    let tintB: Float = maxV > 0.05 ? clampf(outB / maxV, 0.0, 1.0) : 0.96

                                    // 3. Mode-Specific Stained-Glass Transmission & Internal TIR Jewel Caustics (all 3 modes!)
                                    let caustic = smoothstepf(0.025, 0.16, interiorGrad) * (0.24 + 0.68 * chromaGate)
                                    if mode == 0 {
                                        let heightWarm: Float = isMirrorLake
                                            ? ((nyPos <= shoreNorm) ? 0.96 : 0.82)
                                            : ((1.0 - smoothstepf(0.56, 0.96, nyPos)) * 0.82 + 0.24)
                                        let sunGlow = clampf(smoothstepf(0.42, 0.90, lum) * 0.24 * heightWarm, 0.0, 0.28)
                                        if isPink {
                                            outR = lerpf(outR, 1.00, sunGlow)
                                            outG = lerpf(outG, 0.72, sunGlow * 0.65)
                                            outB = lerpf(outB, 0.76, sunGlow * 0.55)
                                        } else {
                                            outR = lerpf(outR, 1.00, sunGlow)
                                            outG = lerpf(outG, 0.82, sunGlow * 0.72)
                                            outB = lerpf(outB, 0.52, sunGlow * 0.45)
                                        }
                                        outR = clampf(outR + tintR * caustic * 0.66, 0.0, 1.0)
                                        outG = clampf(outG + tintG * caustic * 0.58, 0.0, 1.0)
                                        outB = clampf(outB + tintB * caustic * 0.62, 0.0, 1.0)
                                    } else if mode == 1 {
                                        outR = clampf(outR * 0.66 + 0.024 + tintR * (0.10 * chromaGate + caustic * 0.36), 0.0, 1.0)
                                        outG = clampf(outG * 0.76 + 0.036 + tintG * (0.12 * chromaGate + caustic * 0.38), 0.0, 1.0)
                                        outB = clampf(outB * 0.96 + 0.088 + tintB * (0.14 * chromaGate + caustic * 0.42), 0.0, 1.0)
                                    } else {
                                        let warmKeep = smoothstepf(0.05, 0.22, r0 - b0) * chromaGate
                                        let tealKeep = smoothstepf(0.04, 0.19, g0 - r0) * chromaGate
                                        outR = clampf(outR * 0.36 + 0.028 + warmKeep * 0.34 + tintR * caustic * 0.32, 0.0, 1.0)
                                        outG = clampf(outG * 0.48 + 0.044 + tealKeep * 0.28 + warmKeep * 0.12 + tintG * caustic * 0.32, 0.0, 1.0)
                                        outB = clampf(outB * 0.78 + 0.125 + tealKeep * 0.18 + tintB * caustic * 0.38, 0.0, 1.0)
                                    }

                                    // 4. High-IOR Schlick Fresnel + Crisp Dual-Ribbon Curved-Glass Environment Reflection
                                    let rx: Float = 2.0 * nz * nx
                                    let ry: Float = 2.0 * nz * ny
                                    let rz: Float = 2.0 * nz * nz - 1.0
                                    let env = Self.evalColoredGlassEnv(rx: rx, ry: ry, rz: rz, mode: mode, isPink: isPink)

                                    let fresnel: Float = 0.12 + 0.88 * pow(1.0 - clampf(nz, 0.0, 1.0), Float(2.8))
                                    let reflWeight: Float = (0.18 + 0.82 * chromaGate)
                                        * clampf(fresnel * (0.55 + 1.15 * interiorMask) + smoothstepf(0.022, 0.15, interiorGrad) * 0.65, 0.0, 1.0)
                                    let envAvg: Float = max(0.0, env.r * 0.33 + env.g * 0.34 + env.b * 0.33)
                                    let frontSpec: Float = pow(envAvg, Float(1.45)) * 0.84

                                    let colReflR = lerpf(env.r, env.r * tintR * 1.42, 0.46 * chromaGate) + frontSpec
                                    let colReflG = lerpf(env.g, env.g * tintG * 1.42, 0.46 * chromaGate) + frontSpec * 0.98
                                    let colReflB = lerpf(env.b, env.b * tintB * 1.42, 0.46 * chromaGate) + frontSpec * 0.96

                                    outR = clampf(outR + colReflR * reflWeight * modeReflGain, 0.0, 1.0)
                                    outG = clampf(outG + colReflG * reflWeight * modeReflGain, 0.0, 1.0)
                                    outB = clampf(outB + colReflB * reflWeight * modeReflGain, 0.0, 1.0)

                                    // 5. Subtle Organic Jewel-Tinted Chamfered Glass Edge Refraction (zero uniform white outline!)
                                    let softEdge = smoothstepf(0.22, 0.94, 1.0 - aBlurPtr[i]) * baseA
                                    let dirCatch: Float = max(0.0, nx * lightDirX + ny * lightDirY - 0.15)
                                    let edgeGlow = softEdge * dirCatch * (0.24 + 0.56 * chromaGate) * edgeGain
                                    outR = clampf(outR + lerpf(1.00, tintR, 0.88) * edgeGlow, 0.0, 1.0)
                                    outG = clampf(outG + lerpf(0.96, tintG, 0.88) * edgeGlow, 0.0, 1.0)
                                    outB = clampf(outB + lerpf(0.92, tintB, 0.88) * edgeGlow, 0.0, 1.0)

                                    // 6. High-Translucency Crystal Alpha (0.38..0.98): crystal-clear colored glass interiors
                                    //    lifting sharply to glossy 0.94..0.98 on specular crests & thick internal facet bevels!
                                    let specAlphaLift = clampf(
                                        frontSpec * reflWeight * 1.12 * (0.35 + 0.65 * interiorMask)
                                            + smoothstepf(0.025, 0.16, interiorGrad) * 0.40,
                                        0.0,
                                        0.56
                                    )
                                    let glassAlpha = lerpf(0.60, 0.38, chromaGate) + specAlphaLift
                                    let outA = clampf(baseA * clampf(glassAlpha, 0.38, 0.98), 0.0, 1.0)

                                    let o = i * 4
                                    outPtr[o + 0] = UInt8(clampf(outR * outA * 255.0 + 0.5, 0.0, 255.0))
                                    outPtr[o + 1] = UInt8(clampf(outG * outA * 255.0 + 0.5, 0.0, 255.0))
                                    outPtr[o + 2] = UInt8(clampf(outB * outA * 255.0 + 0.5, 0.0, 255.0))
                                    outPtr[o + 3] = UInt8(clampf(outA * 255.0 + 0.5, 0.0, 255.0))
                                }
                            }
                        }
                    }
                }
            }
        }

        return makePremultipliedNSImage(bytes: outBytes, w: w, h: h)
    }

    // MARK: - Zero-Line Volumetric Sculpted Pure Liquid Glass Optical Engine ("无痕液态琉璃山雕")
    // Synthesizes 3 line-free volumetric crystal maps (darkDepth / coolBody / warmBody) directly from
    // each peak's real RGBA photographic topography: zero stroked outlines, zero wireframe ridge lines,
    // zero horizontal ripple lines — pure molded K9 optical crystal planes, soft meniscus depth & wet specular!

    func liquidGlassSculptArtwork(for peak: FamousMountainPeak) -> LiquidGlassSculptSet {
        if let hit = liquidGlassCache[peak] {
            if let idx = liquidGlassLRU.firstIndex(of: peak) {
                liquidGlassLRU.remove(at: idx)
            }
            liquidGlassLRU.append(peak)
            return hit
        }

        let photo = assets(for: peak)
        guard let goldenImg = photo.golden,
              let prepGold = Self.prepareStylizedBase(goldenImg, targetDim: 640, fallbackTop: photo.peakTopNormalized) else {
            return LiquidGlassSculptSet(
                darkDepth: nil,
                coolBody: photo.cold,
                warmBody: photo.golden,
                peakTopNormalized: photo.peakTopNormalized
            )
        }
        let prepCold: PreparedStylizedBase
        if let coldImg = photo.cold,
           let decodedCold = Self.prepareStylizedBase(coldImg, targetDim: 640, fallbackTop: photo.peakTopNormalized) {
            prepCold = decodedCold
        } else {
            prepCold = prepGold
        }

        let isPink = peak.isPinkAlpenglow
        let mirrorMetrics = peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)

        let built = Self.buildLiquidGlassSculptMaps(
            golden: prepGold,
            cold: prepCold,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm
        )

        liquidGlassCache[peak] = built
        liquidGlassLRU.append(peak)
        while liquidGlassLRU.count > maxLiquidGlassEntries {
            let evicted = liquidGlassLRU.removeFirst()
            liquidGlassCache.removeValue(forKey: evicted)
        }
        return built
    }

    private static func gauss2BlurFloat(
        src: [Float],
        dst: inout [Float],
        bufA: inout [Float],
        bufB: inout [Float],
        w: Int,
        h: Int,
        rad: Int
    ) {
        src.withUnsafeBufferPointer { sPtr in
            bufA.withUnsafeMutableBufferPointer { aPtr in
                bufB.withUnsafeMutableBufferPointer { bPtr in
                    Self.boxBlurFloat(src: sPtr, dst: aPtr, tmp: bPtr, w: w, h: h, rad: rad)
                }
            }
        }
        bufA.withUnsafeBufferPointer { aPtr in
            dst.withUnsafeMutableBufferPointer { dPtr in
                bufB.withUnsafeMutableBufferPointer { bPtr in
                    Self.boxBlurFloat(src: aPtr, dst: dPtr, tmp: bPtr, w: w, h: h, rad: rad)
                }
            }
        }
    }

    private static func computeSkylineDistance(
        maskF: [Float],
        dist: inout [Float],
        w: Int,
        h: Int
    ) {
        let n = w * h
        let infVal: Float = 1e6
        let d1: Float = 1.0
        let d2: Float = 1.41421356

        maskF.withUnsafeBufferPointer { mPtr in
            dist.withUnsafeMutableBufferPointer { dPtr in
                for i in 0..<n {
                    dPtr[i] = (mPtr[i] < 0.48) ? 0.0 : infVal
                }

                // Forward pass (top-left -> bottom-right)
                for y in 0..<h {
                    let row = y * w
                    let upRow = (y - 1) * w
                    for x in 0..<w {
                        var d = dPtr[row + x]
                        if d == 0.0 { continue }
                        if x > 0 {
                            let c = dPtr[row + x - 1] + d1
                            if c < d { d = c }
                        }
                        if y > 0 {
                            let c = dPtr[upRow + x] + d1
                            if c < d { d = c }
                            if x > 0 {
                                let c2 = dPtr[upRow + x - 1] + d2
                                if c2 < d { d = c2 }
                            }
                            if x + 1 < w {
                                let c3 = dPtr[upRow + x + 1] + d2
                                if c3 < d { d = c3 }
                            }
                        }
                        dPtr[row + x] = d
                    }
                }

                // Backward pass (bottom-right -> top-left)
                for y in stride(from: h - 1, through: 0, by: -1) {
                    let row = y * w
                    let dnRow = (y + 1) * w
                    for x in stride(from: w - 1, through: 0, by: -1) {
                        var d = dPtr[row + x]
                        if d == 0.0 { continue }
                        if x + 1 < w {
                            let c = dPtr[row + x + 1] + d1
                            if c < d { d = c }
                        }
                        if y + 1 < h {
                            let c = dPtr[dnRow + x] + d1
                            if c < d { d = c }
                            if x + 1 < w {
                                let c2 = dPtr[dnRow + x + 1] + d2
                                if c2 < d { d = c2 }
                            }
                            if x > 0 {
                                let c3 = dPtr[dnRow + x - 1] + d2
                                if c3 < d { d = c3 }
                            }
                        }
                        dPtr[row + x] = d
                    }
                }
            }
        }
    }

    private static func buildLiquidGlassSculptMaps(
        golden: PreparedStylizedBase,
        cold: PreparedStylizedBase,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float
    ) -> LiquidGlassSculptSet {
        let w = golden.w
        let h = golden.h
        let n = w * h

        var alphaF = [Float](repeating: 0.0, count: n)
        var lumG = [Float](repeating: 0.0, count: n)

        golden.rawRGB.withUnsafeBufferPointer { gRGB in
            cold.rawRGB.withUnsafeBufferPointer { cRGB in
                golden.alpha.withUnsafeBufferPointer { aPtr in
                    for i in 0..<n {
                        let a: Float = Float(aPtr[i]) / 255.0
                        alphaF[i] = a
                        if a < 0.01 { continue }
                        let p3 = i * 3
                        let gl: Float = 0.36 * gRGB[p3 + 0] + 0.52 * gRGB[p3 + 1] + 0.12 * gRGB[p3 + 2]
                        let cl: Float = 0.28 * cRGB[p3 + 0] + 0.54 * cRGB[p3 + 1] + 0.18 * cRGB[p3 + 2]
                        lumG[i] = clampf(0.65 * gl + 0.35 * cl, 0.0, 1.0) * a
                    }
                }
            }
        }

        let sc: Float = Float(w) / 640.0
        let rClean  = max(1, Int((2.0 * sc).rounded()))
        let rSculpt = max(4, Int((8.0 * sc).rounded()))
        let rWide   = max(8, Int((20.0 * sc).rounded()))
        let rMacro  = max(8, Int((22.0 * sc).rounded()))
        let rPolish = max(2, Int((5.0 * sc).rounded()))

        var aClean   = [Float](repeating: 0.0, count: n)
        var aSculpt  = [Float](repeating: 0.0, count: n)
        var aWide    = [Float](repeating: 0.0, count: n)
        var macroLum = [Float](repeating: 0.0, count: n)
        var dist     = [Float](repeating: 0.0, count: n)
        var zCrystal = [Float](repeating: 0.0, count: n)
        var zSmooth  = [Float](repeating: 0.0, count: n)
        var bufA     = [Float](repeating: 0.0, count: n)
        var bufB     = [Float](repeating: 0.0, count: n)

        Self.gauss2BlurFloat(src: alphaF, dst: &aClean,   bufA: &bufA, bufB: &bufB, w: w, h: h, rad: rClean)
        Self.gauss2BlurFloat(src: alphaF, dst: &aSculpt,  bufA: &bufA, bufB: &bufB, w: w, h: h, rad: rSculpt)
        Self.gauss2BlurFloat(src: alphaF, dst: &aWide,    bufA: &bufA, bufB: &bufB, w: w, h: h, rad: rWide)
        Self.gauss2BlurFloat(src: lumG,   dst: &macroLum, bufA: &bufA, bufB: &bufB, w: w, h: h, rad: rMacro)

        // Exact 2D Skyline Distance Transform on macro-sculpted silhouette -> sweeping 3D crystal planes, ZERO pleats!
        Self.computeSkylineDistance(maskF: aSculpt, dist: &dist, w: w, h: h)

        let dRef: Float = 128.0 * sc
        let dMax: Float = 260.0 * sc

        for i in 0..<n {
            let a = alphaF[i]
            if a < 0.01 {
                zCrystal[i] = 0.0
                macroLum[i] = 0.0
                continue
            }
            let aw = aWide[i]
            let mN: Float = (aw > 0.04) ? clampf(macroLum[i] / max(aw, 0.14), 0.0, 1.0) : 0.5
            macroLum[i] = mN

            let dClamped: Float = min(dist[i], dMax)
            let uNorm: Float = clampf(dClamped / (dClamped + dRef), 0.0, 1.0)
            let zGeom: Float = pow(uNorm, Float(0.72))
            let inner: Float = smoothstepf(0.20, 0.80, aw)
            let zTopo: Float = (mN - 0.45) * 0.12 * inner
            let edgeGate: Float = smoothstepf(0.02, 0.40, aClean[i])
            zCrystal[i] = clampf(zGeom + zTopo, 0.0, 1.0) * edgeGate
        }

        // Fire-polish optical smoothing -> silky molded/blown K9 crystal arêtes (zero aliasing)
        Self.gauss2BlurFloat(src: zCrystal, dst: &zSmooth, bufA: &bufA, bufB: &bufB, w: w, h: h, rad: rPolish)

        var outDark = [UInt8](repeating: 0, count: n * 4)
        var outCool = [UInt8](repeating: 0, count: n * 4)
        var outWarm = [UInt8](repeating: 0, count: n * 4)
        let peakTopF = Float(golden.peakTopNormalized)
        let gradStep = max(1, Int((2.5 * sc).rounded()))

        alphaF.withUnsafeBufferPointer { aPtr in
            aClean.withUnsafeBufferPointer { aCPtr in
                aWide.withUnsafeBufferPointer { aWPtr in
                    dist.withUnsafeBufferPointer { distPtr in
                        zSmooth.withUnsafeBufferPointer { zPtr in
                            macroLum.withUnsafeBufferPointer { mPtr in
                                outDark.withUnsafeMutableBufferPointer { dPtr in
                                    outCool.withUnsafeMutableBufferPointer { cPtr in
                                        outWarm.withUnsafeMutableBufferPointer { wPtr in
                                            Self.runLiquidGlassSculptLoop(
                                                aPtr: aPtr,
                                                aCPtr: aCPtr,
                                                aWPtr: aWPtr,
                                                distPtr: distPtr,
                                                zPtr: zPtr,
                                                mPtr: mPtr,
                                                outDark: dPtr,
                                                outCool: cPtr,
                                                outWarm: wPtr,
                                                w: w,
                                                h: h,
                                                sc: sc,
                                                step: gradStep,
                                                peakTopNorm: peakTopF,
                                                isPink: isPink,
                                                isMirrorLake: isMirrorLake,
                                                shoreNorm: shoreNorm
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        return LiquidGlassSculptSet(
            darkDepth: makePremultipliedNSImage(bytes: outDark, w: w, h: h),
            coolBody: makePremultipliedNSImage(bytes: outCool, w: w, h: h),
            warmBody: makePremultipliedNSImage(bytes: outWarm, w: w, h: h),
            peakTopNormalized: golden.peakTopNormalized
        )
    }

    private static func runLiquidGlassSculptLoop(
        aPtr: UnsafeBufferPointer<Float>,
        aCPtr: UnsafeBufferPointer<Float>,
        aWPtr: UnsafeBufferPointer<Float>,
        distPtr: UnsafeBufferPointer<Float>,
        zPtr: UnsafeBufferPointer<Float>,
        mPtr: UnsafeBufferPointer<Float>,
        outDark: UnsafeMutableBufferPointer<UInt8>,
        outCool: UnsafeMutableBufferPointer<UInt8>,
        outWarm: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        sc: Float,
        step: Int,
        peakTopNorm: Float,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float
    ) {
        let lx: Float = -0.68
        let ly: Float = -0.42
        let lz: Float = 0.601
        let invH: Float = 1.0 / Float(h)
        let invRimSpan: Float = 1.0 / (26.0 * sc)

        for y in 0..<h {
            let ny: Float = Float(y) * invH
            let row = y * w
            let ym = y >= step ? y - step : 0
            let yp = y + step < h ? y + step : h - 1
            let rowM = ym * w
            let rowP = yp * w

            let summitWeight: Float = 1.0 - smoothstepf(peakTopNorm + 0.02, 0.90, ny)
            let baseFade: Float = 1.0 - 0.56 * smoothstepf(0.60, 1.00, ny)
            let lakeSoft: Float = (isMirrorLake && ny > shoreNorm - 0.03)
                ? lerpf(1.0, 0.70, smoothstepf(shoreNorm - 0.03, shoreNorm + 0.10, ny))
                : 1.0
            let atten: Float = baseFade * lakeSoft
            let darkAtten: Float = lakeSoft * (0.50 + 0.50 * baseFade)

            for x in 0..<w {
                let i = row + x
                // Fire-polished silhouette alpha (removes 1px rock crag speckles while staying crisp!)
                let aRaw: Float = 0.68 * aPtr[i] + 0.32 * aCPtr[i]
                let a: Float = smoothstepf(0.08, 0.88, aRaw)
                if a < 0.008 { continue }

                let xm = x >= step ? x - step : 0
                let xp = x + step < w ? x + step : w - 1

                let gx: Float = zPtr[row + xp] - zPtr[row + xm]
                let gy: Float = zPtr[rowP + x] - zPtr[rowM + x]

                var nx: Float = -gx * 16.0
                var nyN: Float = -gy * 16.0
                var nz: Float = 1.0
                let invL: Float = 1.0 / (nx * nx + nyN * nyN + nz * nz).squareRoot()
                nx *= invL
                nyN *= invL
                nz *= invL

                // Broad optical crystal facet crown (zero drawn lines, zero curtain pleats)
                let zC = zPtr[i]
                let zNeighbors: Float = zPtr[row + xm] + zPtr[row + xp] + zPtr[rowM + x] + zPtr[rowP + x]
                let zAvg: Float = 0.25 * zNeighbors
                let areteGlow: Float = clampf((zC - zAvg) * 20.0, 0.0, 1.0) * smoothstepf(0.14, 0.62, aWPtr[i])

                let ndotl: Float = nx * lx + nyN * ly + nz * lz
                let litFace: Float = smoothstepf(-0.08, 0.70, ndotl)
                let shadFace: Float = smoothstepf(0.00, 0.74, -ndotl)
                let snowWhisper: Float = smoothstepf(0.18, 0.86, mPtr[i])

                // Physical Schlick Fresnel + tapered soft optical skyline bevel thickness
                let fresBase: Float = 1.0 - clampf(nz, 0.0, 1.0)
                let fresnel: Float = pow(fresBase, Float(1.90))
                let dNorm: Float = distPtr[i] * invRimSpan
                let rimThickness: Float = exp(-dNorm * dNorm * Float(1.35)) * smoothstepf(0.10, 0.65, aCPtr[i])
                let sunlitRim: Float = rimThickness * (0.18 + 0.82 * litFace)
                let shadowRim: Float = rimThickness * (0.14 + 0.86 * shadFace)

                // Wet optical glass reflection R = 2(N·V)N - V
                let rx: Float = 2.0 * nz * nx
                let ry: Float = 2.0 * nz * nyN
                let rz: Float = 2.0 * nz * nz - 1.0
                let envSun: Float = max(0.0, rx * (-0.46) + ry * (-0.52) + rz * 0.720)
                let envOpp: Float = max(0.0, rx * 0.58 + ry * 0.22 + rz * 0.784)
                let specRazor: Float = pow(envSun, Float(52.0)) * 0.84
                let specSheet: Float = pow(envSun, Float(11.0)) * 0.44
                let ribbonArg: Float = rx * 0.56 + ry * 0.78 + 0.12
                let skyRibbon: Float = exp(-ribbonArg * ribbonArg * Float(22.0)) * 0.24 * (0.30 + 0.70 * fresnel)
                let oppBounce: Float = pow(envOpp, Float(6.0)) * 0.24 * shadFace
                let specTotal: Float = specRazor + specSheet + skyRibbon + oppBounce

                let o = i * 4

                // 1. Dark Optical Depth (.multiply Beer-Lambert crystal absorption — premultiplied RGBA)
                let dTerm1: Float = shadFace * 0.82 * (0.56 + 0.44 * summitWeight) + shadowRim * 0.34
                let dTerm2: Float = (1.0 - litFace) * 0.16
                let darkEnergy: Float = (dTerm1 + dTerm2) * darkAtten
                let darkSoft: Float = smoothstepf(0.05, 0.45, aCPtr[i])
                let darkA: Float = clampf(a * darkSoft * clampf(darkEnergy * 0.56, 0.0, 0.46), 0.0, 1.0)
                outDark[o + 0] = UInt8(clampf(0.08 * darkA * 255.0 + 0.5, 0.0, 255.0))
                outDark[o + 1] = UInt8(clampf(0.18 * darkA * 255.0 + 0.5, 0.0, 255.0))
                outDark[o + 2] = UInt8(clampf(0.38 * darkA * 255.0 + 0.5, 0.0, 255.0))
                outDark[o + 3] = UInt8(clampf(darkA * 255.0 + 0.5, 0.0, 255.0))

                // 2. Cool Unlit Crystal Body (premultiplied RGBA)
                let cLumA: Float = 0.26 + litFace * 0.34 + snowWhisper * 0.10 + areteGlow * 0.24
                let cLumB: Float = sunlitRim * 0.34 + fresnel * 0.28 + specTotal * 0.85
                let coolLum: Float = clampf(cLumA + cLumB, 0.0, 1.0)
                let cAlphaA: Float = 0.048 + litFace * 0.145 + snowWhisper * 0.04 + areteGlow * 0.12
                let cAlphaB: Float = sunlitRim * (0.22 + 0.12 * summitWeight) + fresnel * 0.15 + specTotal * 0.32
                let coolA: Float = clampf((cAlphaA + cAlphaB) * atten, 0.040, 0.58) * a
                let cR: Float = clampf(lerpf(0.74, 0.99, coolLum), 0.0, 1.0)
                let cG: Float = clampf(lerpf(0.87, 0.995, coolLum), 0.0, 1.0)
                let cB: Float = clampf(lerpf(0.99, 1.00, coolLum), 0.0, 1.0)
                outCool[o + 0] = UInt8(clampf(cR * coolA * 255.0 + 0.5, 0.0, 255.0))
                outCool[o + 1] = UInt8(clampf(cG * coolA * 255.0 + 0.5, 0.0, 255.0))
                outCool[o + 2] = UInt8(clampf(cB * coolA * 255.0 + 0.5, 0.0, 255.0))
                outCool[o + 3] = UInt8(clampf(coolA * 255.0 + 0.5, 0.0, 255.0))

                // 3. Warm Sunlit Alpenglow / Rose-Quartz Crystal Body (premultiplied RGBA)
                let warmMixSrc: Float = litFace * 0.72 + snowWhisper * 0.16 + areteGlow * 0.22 + sunlitRim * 0.24
                let warmth: Float = smoothstepf(0.10, 0.72, warmMixSrc)
                let gEnA: Float = litFace * 0.38 + snowWhisper * 0.10 + areteGlow * 0.26
                let gEnB: Float = sunlitRim * (0.38 + 0.16 * summitWeight) + fresnel * 0.26 + specTotal * 0.90
                let glowEnergy: Float = clampf(gEnA + gEnB, 0.0, 1.0)
                let hiMix: Float = smoothstepf(0.54, 1.00, glowEnergy)

                let wR: Float
                let wG: Float
                let wB: Float
                if isPink {
                    let baseR: Float = lerpf(0.72, 1.00, warmth)
                    let baseG: Float = lerpf(0.82, 0.72, warmth)
                    let baseB: Float = lerpf(0.98, 0.84, warmth)
                    wR = lerpf(baseR, 1.00, hiMix * 0.82)
                    wG = lerpf(baseG, 0.96, hiMix * 0.82)
                    wB = lerpf(baseB, 0.99, hiMix * 0.82)
                } else {
                    let baseR: Float = lerpf(0.70, 1.00, warmth)
                    let baseG: Float = lerpf(0.83, 0.81, warmth)
                    let baseB: Float = lerpf(0.99, 0.45, warmth)
                    wR = lerpf(baseR, 1.00, hiMix * 0.84)
                    wG = lerpf(baseG, 0.98, hiMix * 0.84)
                    wB = lerpf(baseB, 0.90, hiMix * 0.84)
                }

                let wAlphaA: Float = 0.052 + litFace * 0.195 + snowWhisper * 0.05 + areteGlow * 0.14
                let wAlphaB: Float = sunlitRim * (0.26 + 0.14 * summitWeight) + fresnel * 0.17 + specTotal * 0.36
                let warmA: Float = clampf((wAlphaA + wAlphaB) * atten, 0.044, 0.64) * a
                outWarm[o + 0] = UInt8(clampf(wR * warmA * 255.0 + 0.5, 0.0, 255.0))
                outWarm[o + 1] = UInt8(clampf(wG * warmA * 255.0 + 0.5, 0.0, 255.0))
                outWarm[o + 2] = UInt8(clampf(wB * warmA * 255.0 + 0.5, 0.0, 255.0))
                outWarm[o + 3] = UInt8(clampf(warmA * 255.0 + 0.5, 0.0, 255.0))
            }
        }
    }
}



