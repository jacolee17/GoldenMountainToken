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
    let facetBucket: Int
}

private struct PreparedBaseKey: Hashable {
    let peak: FamousMountainPeak
    let kind: StylizedArtKind
    let targetDim: Int
}

private struct PreparedStylizedBase {
    let w: Int
    let h: Int
    let rawRGB: [Float]          // 3 floats per pixel (un-premultiplied Nano Banana RGBA base)
    let alpha: [UInt8]           // 1 byte per pixel
    let peakTopNormalized: Double // exact alpha-measured summit height of this artwork
}

private struct MonetPrismPreparedFields {
    let w: Int
    let h: Int
    let hGlass: [Float]
    let aBlur: [Float]
    let glassRGB: [Float]
    let edgePx: [Float]
    let bNx: [Float]
    let bNy: [Float]
    let sTx: [Float]
    let sTy: [Float]
    let shardCoord: [Float]
    let facetScale: Float
    let facetBlend: Float
    let cellSize: Float
    let hasFacets: Bool
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached optical re-light renders for Ukiyo-e, Ink-Wash, Gongbi, Monet × Glass & Prism Monet (LRU-capped)
    private var artCache: [ArtCacheKey: UkiyoEArtworkSet] = [:]
    private var artLRU: [ArtCacheKey] = []
    private let maxStyleCacheEntries = 24

    // Cached decoded RGBA base pixels so scrubbing Prism Monet shard size never re-decodes PNGs
    private var preparedBaseCache: [PreparedBaseKey: PreparedStylizedBase] = [:]
    private var preparedBaseLRU: [PreparedBaseKey] = []
    private let maxPreparedBaseEntries = 8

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

    /// Returns cached Ultra-Impressionist Colored-Glass Prism Monet ("琉璃莫奈 · 彩色折射玻璃") renders.
    /// `facetScale` 0.00 preserves the exact original blown-glass Monet look; 0.05..1.00 morphs into irregular rainbow crystal shards.
    func monetPrismArtwork(for peak: FamousMountainPeak, facetScale: Double = 0.0) -> UkiyoEArtworkSet {
        let clamped = min(1.0, max(0.0, facetScale))
        let bucket = Int((clamped * 20.0).rounded())
        return stylizedArtwork(for: peak, kind: .monetPrism, facetBucket: bucket)
    }

    private func cachedPreparedBase(
        peak: FamousMountainPeak,
        kind: StylizedArtKind,
        baseImage: NSImage,
        targetDim: Int,
        fallbackTop: Double
    ) -> PreparedStylizedBase? {
        let bKey = PreparedBaseKey(peak: peak, kind: kind, targetDim: targetDim)
        if let hit = preparedBaseCache[bKey] {
            if let idx = preparedBaseLRU.firstIndex(of: bKey) {
                preparedBaseLRU.remove(at: idx)
            }
            preparedBaseLRU.append(bKey)
            return hit
        }
        guard let prepared = Self.prepareStylizedBase(
            baseImage,
            targetDim: targetDim,
            fallbackTop: fallbackTop
        ) else { return nil }
        preparedBaseCache[bKey] = prepared
        preparedBaseLRU.append(bKey)
        while preparedBaseLRU.count > maxPreparedBaseEntries {
            let evicted = preparedBaseLRU.removeFirst()
            preparedBaseCache.removeValue(forKey: evicted)
        }
        return prepared
    }

    private func stylizedArtwork(
        for peak: FamousMountainPeak,
        kind: StylizedArtKind,
        facetBucket: Int = 0
    ) -> UkiyoEArtworkSet {
        let effectiveBucket = (kind == .monetPrism) ? max(0, min(20, facetBucket)) : 0
        let key = ArtCacheKey(peak: peak, kind: kind, facetBucket: effectiveBucket)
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
        let targetDim = (kind == .monetPrism && effectiveBucket > 0) ? 512 : 640
        guard let baseImage = primaryBase ?? photo.monetBase ?? photo.golden,
              let prepared = cachedPreparedBase(
                peak: peak,
                kind: kind,
                baseImage: baseImage,
                targetDim: targetDim,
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

        let litImg: NSImage?
        let twilightImg: NSImage?
        let nightImg: NSImage?

        if kind == .monetPrism {
            let prismFields = Self.prepareMonetPrismFields(
                source: prepared,
                facetScale: Float(effectiveBucket) / 20.0
            )
            litImg = Self.relightMonetPrismGlass(
                source: prepared,
                fields: prismFields,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: 0
            ) ?? baseImage
            twilightImg = Self.relightMonetPrismGlass(
                source: prepared,
                fields: prismFields,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: 1
            ) ?? photo.cold
            nightImg = Self.relightMonetPrismGlass(
                source: prepared,
                fields: prismFields,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: 2
            ) ?? photo.cold
        } else {
            litImg = Self.relightStylizedBase(
                source: prepared,
                kind: kind,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: 0
            ) ?? baseImage

            twilightImg = Self.relightStylizedBase(
                source: prepared,
                kind: kind,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: 1
            ) ?? photo.cold

            nightImg = Self.relightStylizedBase(
                source: prepared,
                kind: kind,
                isPink: isPink,
                isMirrorLake: isMirrorLake,
                shoreNorm: shoreNorm,
                mode: 2
            ) ?? photo.cold
        }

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
            let fields = Self.prepareMonetPrismFields(source: source, facetScale: 0.0)
            return Self.relightMonetPrismGlass(
                source: source,
                fields: fields,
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

    @inline(__always)
    private static func hash2f(_ ix: Int, _ iy: Int, _ seed: UInt32) -> Float {
        let ux = UInt32(bitPattern: Int32(truncatingIfNeeded: ix))
        let uy = UInt32(bitPattern: Int32(truncatingIfNeeded: iy))
        var n: UInt32 = ux &* 374761393 &+ uy &* 668265263 &+ seed &* 1442695041
        n = (n ^ (n >> 13)) &* 1274126177
        n = n ^ (n >> 16)
        return Float(n & 0xFFFF) / 65535.0
    }

    @inline(__always)
    private static func hash1f(_ c: UInt32, _ m1: UInt32, _ m2: UInt32) -> Float {
        var n: UInt32 = c &* m1 &+ m2
        n = (n ^ (n >> 11)) &* 2246822519
        n = n ^ (n >> 15)
        return Float(n & 0xFFFF) / 65535.0
    }

    @inline(__always)
    private static func rgbToHSV(_ r: Float, _ g: Float, _ b: Float) -> (h: Float, s: Float, v: Float) {
        let mx = max(r, max(g, b))
        let mn = min(r, min(g, b))
        let d = mx - mn
        let s: Float = mx > 0.001 ? d / mx : 0.0
        if d < 0.0001 { return (0.0, s, mx) }
        let hRaw: Float
        if mx == r {
            hRaw = (g - b) / d + (g < b ? 6.0 : 0.0)
        } else if mx == g {
            hRaw = (b - r) / d + 2.0
        } else {
            hRaw = (r - g) / d + 4.0
        }
        return (hRaw / 6.0, s, mx)
    }

    @inline(__always)
    private static func hsvToRGB(_ h: Float, _ s: Float, _ v: Float) -> (r: Float, g: Float, b: Float) {
        let hh = h - h.rounded(.down)
        let h6 = hh * 6.0
        let idx = Int(h6) % 6
        let frac = h6 - h6.rounded(.down)
        let p = v * (1.0 - s)
        let q = v * (1.0 - frac * s)
        let t = v * (1.0 - (1.0 - frac) * s)
        switch idx {
        case 0: return (v, t, p)
        case 1: return (q, v, p)
        case 2: return (p, v, t)
        case 3: return (p, q, v)
        case 4: return (t, p, v)
        default: return (v, p, q)
        }
    }

    private static func runMonetPrismVoronoiPass(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        hPtr: UnsafeBufferPointer<Float>,
        cidPtr: UnsafeMutableBufferPointer<Int>,
        edgePtr: UnsafeMutableBufferPointer<Float>,
        bNxPtr: UnsafeMutableBufferPointer<Float>,
        bNyPtr: UnsafeMutableBufferPointer<Float>,
        scPtr: UnsafeMutableBufferPointer<Float>,
        sumR: inout [Float],
        sumG: inout [Float],
        sumB: inout [Float],
        sumNY: inout [Float],
        sumW: inout [Float],
        w: Int,
        h: Int,
        cellSize: Float,
        gridOrigin: Int,
        stride: Int
    ) {
        let rotC: Float = 0.946
        let rotS: Float = 0.326
        let warpAmp: Float = cellSize * 0.032
        let freq1: Float = 6.2831853 / (cellSize * 4.2)
        let invH: Float = 1.0 / Float(h)
        let cellSq: Float = cellSize * cellSize
        let relScale: Float = max(cellSize * 0.55, 4.0)

        for y in 0..<h {
            let fy = Float(y)
            let nyN = fy * invH
            let row = y * w
            for x in 0..<w {
                let i = row + x
                let fx = Float(x)
                let hv = hPtr[i]
                let rx0 = fx * rotC - fy * rotS
                let ry0 = (fx * rotS + fy * rotC) * 1.18
                let argX: Float = ry0 * freq1 + hv * Float(1.4)
                let argY: Float = rx0 * freq1 - hv * Float(1.4)
                let wx: Float = rx0 + warpAmp * sin(argX)
                let wy: Float = ry0 + warpAmp * cos(argY)
                let gx = Int((wx / cellSize).rounded(.down))
                let gy = Int((wy / cellSize).rounded(.down))

                var d1: Float = 1e20
                var d2: Float = 1e20
                var sx1: Float = 0.0
                var sy1: Float = 0.0
                var sx2: Float = 0.0
                var sy2: Float = 0.0
                var bestCid = 0

                for oy in -1...1 {
                    let nyg = gy + oy
                    let cyIdx = min(stride - 1, max(0, nyg + gridOrigin))
                    let rowCidBase = cyIdx * stride
                    for ox in -1...1 {
                        let nxg = gx + ox
                        let jx = 0.05 + 0.90 * Self.hash2f(nxg, nyg, 17)
                        let jy = 0.05 + 0.90 * Self.hash2f(nxg, nyg, 43)
                        // Asymmetric Laguerre power weight: mixes bold hero panes with slender crystal wedges
                        let rw = Self.hash2f(nxg, nyg, 89)
                        let jw = (rw * rw * rw - 0.24) * 0.80 * cellSq
                        let px = (Float(nxg) + jx) * cellSize
                        let py = (Float(nyg) + jy) * cellSize
                        let dx = wx - px
                        let dy = wy - py
                        let dd = dx * dx + dy * dy - jw
                        let cxIdx = min(stride - 1, max(0, nxg + gridOrigin))
                        let cid = rowCidBase + cxIdx
                        if dd < d1 {
                            d2 = d1; sx2 = sx1; sy2 = sy1
                            d1 = dd; sx1 = px; sy1 = py; bestCid = cid
                        } else if dd < d2 {
                            d2 = dd; sx2 = px; sy2 = py
                        }
                    }
                }

                cidPtr[i] = bestCid
                let bdx = sx2 - sx1
                let bdy = sy2 - sy1
                let blen = max((bdx * bdx + bdy * bdy).squareRoot(), 1.0)
                edgePtr[i] = max(0.0, (d2 - d1) / (2.0 * blen))

                let bnRx = bdx / blen
                let bnRy = (bdy / blen) * 1.18
                let bnX = bnRx * rotC + bnRy * rotS
                let bnY = -bnRx * rotS + bnRy * rotC
                let bnL = max((bnX * bnX + bnY * bnY).squareRoot(), 1e-4)
                bNxPtr[i] = bnX / bnL
                bNyPtr[i] = bnY / bnL

                let relX = (wx - sx1) / relScale
                let relY = (wy - sy1) / relScale
                scPtr[i] = clampf(relX * 0.68 + relY * 0.73, -1.2, 1.2)

                let aByte = aPtr[i]
                if aByte > 18 {
                    let aw = Float(aByte) / 255.0
                    let p3 = i * 3
                    sumR[bestCid] += rgbPtr[p3 + 0] * aw
                    sumG[bestCid] += rgbPtr[p3 + 1] * aw
                    sumB[bestCid] += rgbPtr[p3 + 2] * aw
                    sumNY[bestCid] += nyN * aw
                    sumW[bestCid] += aw
                }
            }
        }
    }

    private static func runMonetPrismShardColorPass(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        cidPtr: UnsafeBufferPointer<Int>,
        scPtr: UnsafeBufferPointer<Float>,
        gRGBPtr: UnsafeMutableBufferPointer<Float>,
        sTxPtr: UnsafeMutableBufferPointer<Float>,
        sTyPtr: UnsafeMutableBufferPointer<Float>,
        sumR: [Float],
        sumG: [Float],
        sumB: [Float],
        sumNY: [Float],
        sumW: [Float],
        n: Int,
        f: Float,
        facetBlend: Float
    ) {
        let tiltStrength: Float = 0.28 + 0.36 * f
        let flatMix: Float = (0.46 + 0.38 * f) * facetBlend
        let jewelMix: Float = (0.30 + 0.46 * f) * facetBlend

        for i in 0..<n {
            if aPtr[i] < 2 { continue }
            let cid = cidPtr[i]
            let wSum = sumW[cid]
            let p3 = i * 3
            let rawR = rgbPtr[p3 + 0]
            let rawG = rgbPtr[p3 + 1]
            let rawB = rgbPtr[p3 + 2]

            let sr: Float
            let sg: Float
            let sb: Float
            let sNY: Float
            if wSum > 1e-4 {
                let invW = 1.0 / wSum
                sr = sumR[cid] * invW
                sg = sumG[cid] * invW
                sb = sumB[cid] * invW
                sNY = sumNY[cid] * invW
            } else {
                sr = rawR; sg = rawG; sb = rawB; sNY = 0.5
            }

            let uCid = UInt32(bitPattern: Int32(truncatingIfNeeded: cid))
            let r1 = Self.hash1f(uCid, 747796405, 2891336453)
            let r2 = Self.hash1f(uCid, 2654435761, 1013904223)
            let r3 = Self.hash1f(uCid, 1103515245, 12345)
            sTxPtr[i] = (r1 * 2.0 - 1.0) * tiltStrength
            sTyPtr[i] = (r2 * 2.0 - 1.0) * tiltStrength

            let pixLum = 0.299 * rawR + 0.587 * rawG + 0.114 * rawB
            let sLum = 0.299 * sr + 0.587 * sg + 0.114 * sb
            let reliefLum = lerpf(pixLum, sLum, 0.55)

            let hsv = Self.rgbToHSV(sr, sg, sb)
            let isSummit = 1.0 - smoothstepf(0.28, 0.68, sNY)
            let warmSpread = (r3 - 0.5) * (0.24 + 0.44 * f)
            let fullSpread = (r3 - 0.5) * (0.34 + 0.66 * f)
            let newH = hsv.h + lerpf(fullSpread, warmSpread, isSummit * 0.62)
            let newS = clampf(max(hsv.s, 0.34 + 0.42 * f), 0.0, 0.90)
            let newV = clampf(0.30 + 0.84 * reliefLum, 0.14, 1.0)
            let irid = Self.hsvToRGB(newH, newS, newV)

            let br = lerpf(rawR, sr, flatMix * 0.72)
            let bg = lerpf(rawG, sg, flatMix * 0.72)
            let bb = lerpf(rawB, sb, flatMix * 0.72)
            let paneDepth = 1.0 - clampf(scPtr[i] * 0.16, -0.15, 0.18)

            gRGBPtr[p3 + 0] = clampf(lerpf(br, irid.r, jewelMix) * paneDepth, 0.0, 1.0)
            gRGBPtr[p3 + 1] = clampf(lerpf(bg, irid.g, jewelMix) * paneDepth, 0.0, 1.0)
            gRGBPtr[p3 + 2] = clampf(lerpf(bb, irid.b, jewelMix) * paneDepth, 0.0, 1.0)
        }
    }

    /// Precomputes shared glass heightfield, blurred alpha, and (when `facetScale > 0.01`)
    /// an organic irregular Laguerre Voronoi rainbow stained-glass shard geometry once per (peak, facetBucket).
    private static func prepareMonetPrismFields(
        source: PreparedStylizedBase,
        facetScale rawFacetScale: Float
    ) -> MonetPrismPreparedFields {
        let w = source.w
        let h = source.h
        let n = w * h
        let f = clampf(rawFacetScale, 0.0, 1.0)
        let hasFacets = f > 0.01

        var hRaw = [Float](repeating: 0.0, count: n)
        var hGlass = [Float](repeating: 0.0, count: n)
        var aRaw = [Float](repeating: 0.0, count: n)
        var aBlur = [Float](repeating: 0.0, count: n)
        var tmp = [Float](repeating: 0.0, count: n)

        source.rawRGB.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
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
            }
        }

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
        for i in 0..<n {
            let ab = aBlur[i]
            hGlass[i] = (ab > 0.04) ? clampf(hRaw[i] / max(ab, 0.12), 0.0, 1.0) : 0.0
        }

        guard hasFacets else {
            return MonetPrismPreparedFields(
                w: w,
                h: h,
                hGlass: hGlass,
                aBlur: aBlur,
                glassRGB: source.rawRGB,
                edgePx: [],
                bNx: [],
                bNy: [],
                sTx: [],
                sTy: [],
                shardCoord: [],
                facetScale: 0.0,
                facetBlend: 0.0,
                cellSize: 16.0,
                hasFacets: false
            )
        }

        // Scale shard size cleanly relative to buffer resolution (15..87px at 512px -> bold irregular rainbow stained glass!)
        let dimScale: Float = Float(w) / 440.0
        let cellSize: Float = (15.0 + 72.0 * pow(f, Float(1.28))) * dimScale
        let facetBlend: Float = smoothstepf(0.0, 0.18, f)

        var glassRGB = source.rawRGB
        var edgePx = [Float](repeating: 999.0, count: n)
        var bNx = [Float](repeating: 0.0, count: n)
        var bNy = [Float](repeating: 0.0, count: n)
        var sTx = [Float](repeating: 0.0, count: n)
        var sTy = [Float](repeating: 0.0, count: n)
        var shardCoord = [Float](repeating: 0.0, count: n)

        let maxDimF = Float(max(w, h))
        let gridOrigin = Int((maxDimF * 0.55 / cellSize).rounded(.up)) + 6
        let stride = Int((maxDimF * 2.25 / cellSize).rounded(.up)) + 20
        let maxCells = stride * stride

        var cidArr = [Int](repeating: 0, count: n)
        var sumR = [Float](repeating: 0.0, count: maxCells)
        var sumG = [Float](repeating: 0.0, count: maxCells)
        var sumB = [Float](repeating: 0.0, count: maxCells)
        var sumNY = [Float](repeating: 0.0, count: maxCells)
        var sumW = [Float](repeating: 0.0, count: maxCells)

        source.rawRGB.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                hGlass.withUnsafeBufferPointer { hPtr in
                    cidArr.withUnsafeMutableBufferPointer { cidPtr in
                        edgePx.withUnsafeMutableBufferPointer { edgePtr in
                            bNx.withUnsafeMutableBufferPointer { bNxPtr in
                                bNy.withUnsafeMutableBufferPointer { bNyPtr in
                                    shardCoord.withUnsafeMutableBufferPointer { scPtr in
                                        Self.runMonetPrismVoronoiPass(
                                            rgbPtr: rgbPtr,
                                            aPtr: aPtr,
                                            hPtr: hPtr,
                                            cidPtr: cidPtr,
                                            edgePtr: edgePtr,
                                            bNxPtr: bNxPtr,
                                            bNyPtr: bNyPtr,
                                            scPtr: scPtr,
                                            sumR: &sumR,
                                            sumG: &sumG,
                                            sumB: &sumB,
                                            sumNY: &sumNY,
                                            sumW: &sumW,
                                            w: w,
                                            h: h,
                                            cellSize: cellSize,
                                            gridOrigin: gridOrigin,
                                            stride: stride
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        source.rawRGB.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                cidArr.withUnsafeBufferPointer { cidPtr in
                    shardCoord.withUnsafeBufferPointer { scPtr in
                        glassRGB.withUnsafeMutableBufferPointer { gRGBPtr in
                            sTx.withUnsafeMutableBufferPointer { sTxPtr in
                                sTy.withUnsafeMutableBufferPointer { sTyPtr in
                                    Self.runMonetPrismShardColorPass(
                                        rgbPtr: rgbPtr,
                                        aPtr: aPtr,
                                        cidPtr: cidPtr,
                                        scPtr: scPtr,
                                        gRGBPtr: gRGBPtr,
                                        sTxPtr: sTxPtr,
                                        sTyPtr: sTyPtr,
                                        sumR: sumR,
                                        sumG: sumG,
                                        sumB: sumB,
                                        sumNY: sumNY,
                                        sumW: sumW,
                                        n: n,
                                        f: f,
                                        facetBlend: facetBlend
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }

        return MonetPrismPreparedFields(
            w: w,
            h: h,
            hGlass: hGlass,
            aBlur: aBlur,
            glassRGB: glassRGB,
            edgePx: edgePx,
            bNx: bNx,
            bNy: bNy,
            sTx: sTx,
            sTy: sTy,
            shardCoord: shardCoord,
            facetScale: f,
            facetBlend: facetBlend,
            cellSize: cellSize,
            hasFacets: true
        )
    }

    private static func runMonetPrismRelightLoop(
        rgbPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        hNormPtr: UnsafeBufferPointer<Float>,
        aBlurPtr: UnsafeBufferPointer<Float>,
        edgePtr: UnsafeBufferPointer<Float>,
        bNxPtr: UnsafeBufferPointer<Float>,
        bNyPtr: UnsafeBufferPointer<Float>,
        sTxPtr: UnsafeBufferPointer<Float>,
        sTyPtr: UnsafeBufferPointer<Float>,
        scPtr: UnsafeBufferPointer<Float>,
        outPtr: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        f: Float,
        facetBlend: Float,
        cellSize: Float,
        hasFacets: Bool,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) {
        let invH: Float = 1.0 / Float(h)
        let gPow: Float = (mode == 0) ? 1.15 : ((mode == 1) ? 1.21 : 1.28)
        let satGain: Float = ((mode == 0) ? 0.84 : ((mode == 1) ? 0.74 : 0.66))
            + (hasFacets ? 0.24 * f * facetBlend : 0.0)
        let modeReflGain: Float = (mode == 0) ? 1.10 : ((mode == 1) ? 0.98 : 0.92)
        let edgeGain: Float = (mode == 0) ? 0.34 : 0.30
        let lightDirX: Float = (mode == 2) ? 0.68 : -0.68
        let lightDirY: Float = -0.73

        let bevelW: Float = 1.45 + 0.088 * cellSize
        let seamW: Float = 0.62 + 0.012 * cellSize
        let bevelVis: Float = 0.52 + 0.48 * f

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

                var bevelProf: Float = 0.0
                var seamGroove: Float = 0.0
                var innerEcho: Float = 0.0
                var bLight: Float = 0.0
                var paneShiftX: Float = 0.0
                var paneShiftY: Float = 0.0
                var shardTiltX: Float = 0.0
                var shardTiltY: Float = 0.0

                if hasFacets {
                    let ep = edgePtr[i]
                    bevelProf = (1.0 - smoothstepf(seamW * 0.60, bevelW, ep)) * interiorMask
                    seamGroove = (1.0 - smoothstepf(0.0, seamW, ep)) * interiorMask
                    let echoCenter = bevelW * 1.18
                    let echoArg = (ep - echoCenter) / max(bevelW * 0.30, 0.9)
                    innerEcho = exp(-echoArg * echoArg) * interiorMask * facetBlend * bevelVis

                    let bx = bNxPtr[i]
                    let by = bNyPtr[i]
                    bLight = bx * lightDirX + by * lightDirY
                    shardTiltX = sTxPtr[i]
                    shardTiltY = sTyPtr[i]

                    let bevelStr = (1.05 + 0.95 * f) * facetBlend
                    nx = nx * (1.0 - 0.68 * facetBlend) + shardTiltX * 1.75 * facetBlend + bx * (bevelProf * bevelStr)
                    ny = ny * (1.0 - 0.68 * facetBlend) + shardTiltY * 1.75 * facetBlend + by * (bevelProf * bevelStr)

                    paneShiftX = shardTiltX * (cellSize * 0.28) * facetBlend
                    paneShiftY = shardTiltY * (cellSize * 0.28) * facetBlend
                }

                var nz: Float = 1.0
                let invNLen: Float = 1.0 / (nx * nx + ny * ny + nz * nz).squareRoot()
                nx *= invNLen
                ny *= invNLen
                nz *= invNLen

                // 1. Snell + Cauchy R/G/B Chromatic Dispersion Refraction along polished lenslet / beveled shard normal
                let disp: Float = hasFacets
                    ? (2.8 + 7.6 * chromaGate) * (1.0 + 0.55 * f * facetBlend + 1.45 * bevelProf * facetBlend)
                    : (2.8 + 7.6 * chromaGate)
                let rMult: Float = hasFacets ? 1.80 : 1.65
                let gMult: Float = hasFacets ? 0.30 : 0.35
                let bMult: Float = hasFacets ? 1.75 : 1.60
                let fx = Float(x) + paneShiftX
                let fy = Float(y) + paneShiftY
                let sR = Self.samplePreparedBilinear(rgbPtr: rgbPtr, aPtr: aPtr, w: w, h: h, fx: fx + nx * disp * rMult, fy: fy + ny * disp * rMult)
                let sG = Self.samplePreparedBilinear(rgbPtr: rgbPtr, aPtr: aPtr, w: w, h: h, fx: fx + nx * disp * gMult, fy: fy + ny * disp * gMult)
                let sB = Self.samplePreparedBilinear(rgbPtr: rgbPtr, aPtr: aPtr, w: w, h: h, fx: fx - nx * disp * bMult, fy: fy - ny * disp * bMult)
                let rRef = sR.a >= 0.45 ? sR.r : r0
                let gRef = sG.a >= 0.45 ? sG.g : g0
                let bRef = sB.a >= 0.45 ? sB.b : b0

                let refMix = lerpf(0.32, 0.88, hasFacets ? max(chromaGate, bevelProf * 0.90) : chromaGate)
                var outR = lerpf(r0, rRef, refMix)
                var outG = lerpf(g0, gRef, refMix)
                var outB = lerpf(b0, bRef, refMix)

                // 2. Beer-Lambert Jewel Stained-Glass Depth & High-Clarity Saturation
                outR = pow(clampf(outR, 0.001, 1.0), gPow)
                outG = pow(clampf(outG, 0.001, 1.0), gPow)
                outB = pow(clampf(outB, 0.001, 1.0), gPow)

                let avgC: Float = (outR + outG + outB) / 3.0
                let satBoost: Float = 1.0 + satGain * (hasFacets ? max(chromaGate, 0.42 * facetBlend) : chromaGate)
                outR = clampf(avgC + (outR - avgC) * satBoost, 0.0, 1.0)
                outG = clampf(avgC + (outG - avgC) * satBoost, 0.0, 1.0)
                outB = clampf(avgC + (outB - avgC) * satBoost, 0.0, 1.0)

                let maxV = max(outR, max(outG, outB))
                let tintR: Float = maxV > 0.05 ? clampf(outR / maxV, 0.0, 1.0) : 0.72
                let tintG: Float = maxV > 0.05 ? clampf(outG / maxV, 0.0, 1.0) : 0.82
                let tintB: Float = maxV > 0.05 ? clampf(outB / maxV, 0.0, 1.0) : 0.96

                // 3. Mode-Specific Stained-Glass Transmission, Directional Bevels & Internal TIR Jewel Caustics
                let litBevel: Float = hasFacets ? pow(max(0.0, bLight), Float(2.4)) * bevelProf * facetBlend * bevelVis : 0.0
                let oppBevel: Float = hasFacets ? pow(max(0.0, -bLight), Float(1.6)) * bevelProf * facetBlend * bevelVis : 0.0
                let sideDisp: Float = hasFacets ? (1.0 - abs(bLight)) * bevelProf * facetBlend * bevelVis : 0.0

                let caustic: Float = hasFacets
                    ? smoothstepf(0.025, 0.16, interiorGrad) * (0.24 + 0.68 * chromaGate) * (1.0 - 0.35 * facetBlend)
                        + oppBevel * (0.50 + 0.30 * f)
                        + innerEcho * (0.14 + 0.12 * f)
                    : smoothstepf(0.025, 0.16, interiorGrad) * (0.24 + 0.68 * chromaGate)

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
                    if hasFacets {
                        let bR: Float = lerpf(1.00, tintR, 0.48) * litBevel * 0.68 + sideDisp * 0.24
                        let bG: Float = lerpf(0.96, tintG, 0.48) * litBevel * 0.62 + sideDisp * 0.14
                        let bB: Float = lerpf(0.92, tintB, 0.48) * litBevel * 0.58 + sideDisp * 0.30
                        outR = clampf(outR + tintR * caustic * 0.62 + bR, 0.0, 1.0)
                        outG = clampf(outG + tintG * caustic * 0.54 + bG, 0.0, 1.0)
                        outB = clampf(outB + tintB * caustic * 0.64 + bB, 0.0, 1.0)
                    } else {
                        outR = clampf(outR + tintR * caustic * 0.66, 0.0, 1.0)
                        outG = clampf(outG + tintG * caustic * 0.58, 0.0, 1.0)
                        outB = clampf(outB + tintB * caustic * 0.62, 0.0, 1.0)
                    }
                } else if mode == 1 {
                    let bR: Float = lerpf(0.92, tintR, 0.46) * litBevel * 0.52 + sideDisp * 0.18
                    let bG: Float = lerpf(0.95, tintG, 0.46) * litBevel * 0.54 + sideDisp * 0.18
                    let bB: Float = lerpf(1.00, tintB, 0.46) * litBevel * 0.60 + sideDisp * 0.28
                    let cR: Float = tintR * (0.10 * chromaGate + caustic * 0.36)
                    let cG: Float = tintG * (0.12 * chromaGate + caustic * 0.38)
                    let cB: Float = tintB * (0.14 * chromaGate + caustic * 0.42)
                    outR = clampf(outR * 0.66 + 0.024 + cR + bR, 0.0, 1.0)
                    outG = clampf(outG * 0.76 + 0.036 + cG + bG, 0.0, 1.0)
                    outB = clampf(outB * 0.96 + 0.088 + cB + bB, 0.0, 1.0)
                } else {
                    let warmKeep = smoothstepf(0.05, 0.22, r0 - b0) * chromaGate
                    let tealKeep = smoothstepf(0.04, 0.19, g0 - r0) * chromaGate
                    let cGainRG: Float = hasFacets ? 0.42 : 0.32
                    let cGainB: Float = hasFacets ? 0.50 : 0.38
                    let bR: Float = lerpf(0.88, tintR, 0.45) * litBevel * 0.44 + sideDisp * 0.16
                    let bG: Float = lerpf(0.94, tintG, 0.45) * litBevel * 0.50 + sideDisp * 0.18
                    let bB: Float = lerpf(1.00, tintB, 0.45) * litBevel * 0.58 + sideDisp * 0.28
                    let baseR: Float = outR * 0.36 + 0.028 + warmKeep * 0.34
                    let baseG: Float = outG * 0.48 + 0.044 + tealKeep * 0.28 + warmKeep * 0.12
                    let baseB: Float = outB * 0.78 + 0.125 + tealKeep * 0.18
                    outR = clampf(baseR + tintR * caustic * cGainRG + bR, 0.0, 1.0)
                    outG = clampf(baseG + tintG * caustic * cGainRG + bG, 0.0, 1.0)
                    outB = clampf(baseB + tintB * caustic * cGainB + bB, 0.0, 1.0)
                }

                // Translucent fused-glass hairline seam absorption between rainbow shards
                if hasFacets {
                    let gd = 1.0 - seamGroove * (0.36 + 0.16 * f) * facetBlend * bevelVis
                    outR *= gd
                    outG *= gd
                    outB = clampf(outB * (gd + 0.06 * seamGroove * facetBlend), 0.0, 1.0)
                }

                // 4. High-IOR Schlick Fresnel + Curved/Tilted-Shard Environment Reflection
                let rx: Float = 2.0 * nz * nx
                let ry: Float = 2.0 * nz * ny
                let rz: Float = 2.0 * nz * nz - 1.0
                let env = Self.evalColoredGlassEnv(rx: rx, ry: ry, rz: rz, mode: mode, isPink: isPink)

                let fresPow: Float = pow(1.0 - clampf(nz, 0.0, 1.0), Float(2.8))
                let fresnel: Float = hasFacets ? (0.10 + 0.90 * fresPow) : (0.12 + 0.88 * fresPow)

                var paneGlint: Float = 0.0
                if hasFacets {
                    let tiltCatch = max(0.0, shardTiltX * lightDirX + shardTiltY * lightDirY + 0.14)
                    let sArg: Float = scPtr[i] + 0.22 - tiltCatch * 0.85
                    let sheenBand: Float = exp(-sArg * sArg * Float(3.4))
                    paneGlint = (0.14 + 0.66 * tiltCatch) * sheenBand * (1.0 - bevelProf * 0.4) * facetBlend * interiorMask
                }

                let gradRefl: Float = smoothstepf(0.022, 0.15, interiorGrad)
                let reflWeight: Float
                if hasFacets {
                    let gateW: Float = 0.18 + 0.82 * max(chromaGate, 0.40 * facetBlend)
                    let rawR: Float = fresnel * (0.50 + 1.08 * interiorMask) + gradRefl * 0.56 * (1.0 - 0.35 * facetBlend) + litBevel * 0.55
                    reflWeight = gateW * clampf(rawR, 0.0, 1.0)
                } else {
                    let gateW: Float = 0.18 + 0.82 * chromaGate
                    let rawR: Float = fresnel * (0.55 + 1.15 * interiorMask) + gradRefl * 0.65
                    reflWeight = gateW * clampf(rawR, 0.0, 1.0)
                }
                let envAvg: Float = max(0.0, env.r * 0.33 + env.g * 0.34 + env.b * 0.33)
                let frontSpec: Float = hasFacets
                    ? (pow(envAvg, Float(1.50)) * 0.80 + litBevel * 0.36)
                    : (pow(envAvg, Float(1.45)) * 0.84)

                let tintReflMix: Float = (hasFacets ? 0.48 : 0.46) * chromaGate
                let colReflR = lerpf(env.r, env.r * tintR * 1.42, tintReflMix) + frontSpec
                let colReflG = lerpf(env.g, env.g * tintG * 1.42, tintReflMix) + frontSpec * 0.98
                let colReflB = lerpf(env.b, env.b * tintB * 1.42, tintReflMix) + frontSpec * 0.96

                let reflGain: Float = reflWeight * modeReflGain
                outR = clampf(outR + colReflR * reflGain + paneGlint * lerpf(0.96, tintR, 0.34) * 0.54, 0.0, 1.0)
                outG = clampf(outG + colReflG * reflGain + paneGlint * lerpf(0.98, tintG, 0.34) * 0.54, 0.0, 1.0)
                outB = clampf(outB + colReflB * reflGain + paneGlint * lerpf(1.00, tintB, 0.34) * 0.58, 0.0, 1.0)

                // 5. Subtle Organic Jewel-Tinted Chamfered Outer Silhouette Glass Refraction
                let softEdge = smoothstepf(0.22, 0.94, 1.0 - aBlurPtr[i]) * baseA
                let dirCatch: Float = max(0.0, nx * lightDirX + ny * lightDirY - 0.15)
                let edgeGlow = softEdge * dirCatch * (0.24 + 0.56 * chromaGate) * edgeGain
                outR = clampf(outR + lerpf(1.00, tintR, 0.88) * edgeGlow, 0.0, 1.0)
                outG = clampf(outG + lerpf(0.96, tintG, 0.88) * edgeGlow, 0.0, 1.0)
                outB = clampf(outB + lerpf(0.92, tintB, 0.88) * edgeGlow, 0.0, 1.0)

                // 6. High-Translucency Crystal Alpha: sheer colored glass interiors lifting to 0.94..0.98 on glossy crests & lit bevels
                let outA: Float
                if hasFacets {
                    let liftBase: Float = frontSpec * reflWeight * 1.05 * (0.35 + 0.65 * interiorMask)
                    let liftGrad: Float = smoothstepf(0.025, 0.16, interiorGrad) * 0.36 * (1.0 - 0.35 * facetBlend)
                    let liftFacet: Float = litBevel * 0.48 + oppBevel * 0.24 + paneGlint * 0.40
                    let liftSeam: Float = seamGroove * 0.28 * facetBlend * bevelVis
                    let specAlphaLift = clampf(liftBase + liftGrad + liftFacet + liftSeam, 0.0, 0.64)
                    let baseGlassA: Float = lerpf(0.58, 0.34, max(chromaGate, 0.44 * facetBlend)) * (1.0 - 0.14 * f * facetBlend)
                    let glassAlpha: Float = baseGlassA + specAlphaLift
                    outA = clampf(baseA * clampf(glassAlpha, 0.30, 0.98), 0.0, 1.0)
                } else {
                    let liftBase: Float = frontSpec * reflWeight * 1.12 * (0.35 + 0.65 * interiorMask)
                    let liftGrad: Float = smoothstepf(0.025, 0.16, interiorGrad) * 0.40
                    let specAlphaLift = clampf(liftBase + liftGrad, 0.0, 0.56)
                    let glassAlpha: Float = lerpf(0.60, 0.38, chromaGate) + specAlphaLift
                    outA = clampf(baseA * clampf(glassAlpha, 0.38, 0.98), 0.0, 1.0)
                }

                let o = i * 4
                outPtr[o + 0] = UInt8(clampf(outR * outA * 255.0 + 0.5, 0.0, 255.0))
                outPtr[o + 1] = UInt8(clampf(outG * outA * 255.0 + 0.5, 0.0, 255.0))
                outPtr[o + 2] = UInt8(clampf(outB * outA * 255.0 + 0.5, 0.0, 255.0))
                outPtr[o + 3] = UInt8(clampf(outA * 255.0 + 0.5, 0.0, 255.0))
            }
        }
    }

    private static func relightMonetPrismGlass(
        source: PreparedStylizedBase,
        fields: MonetPrismPreparedFields,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) -> NSImage? {
        let w = fields.w
        let h = fields.h
        var outBytes = [UInt8](repeating: 0, count: w * h * 4)

        fields.glassRGB.withUnsafeBufferPointer { rgbPtr in
            source.alpha.withUnsafeBufferPointer { aPtr in
                fields.hGlass.withUnsafeBufferPointer { hNormPtr in
                    fields.aBlur.withUnsafeBufferPointer { aBlurPtr in
                        fields.edgePx.withUnsafeBufferPointer { edgePtr in
                            fields.bNx.withUnsafeBufferPointer { bNxPtr in
                                fields.bNy.withUnsafeBufferPointer { bNyPtr in
                                    fields.sTx.withUnsafeBufferPointer { sTxPtr in
                                        fields.sTy.withUnsafeBufferPointer { sTyPtr in
                                            fields.shardCoord.withUnsafeBufferPointer { scPtr in
                                                outBytes.withUnsafeMutableBufferPointer { outPtr in
                                                    Self.runMonetPrismRelightLoop(
                                                        rgbPtr: rgbPtr,
                                                        aPtr: aPtr,
                                                        hNormPtr: hNormPtr,
                                                        aBlurPtr: aBlurPtr,
                                                        edgePtr: edgePtr,
                                                        bNxPtr: bNxPtr,
                                                        bNyPtr: bNyPtr,
                                                        sTxPtr: sTxPtr,
                                                        sTyPtr: sTyPtr,
                                                        scPtr: scPtr,
                                                        outPtr: outPtr,
                                                        w: w,
                                                        h: h,
                                                        f: fields.facetScale,
                                                        facetBlend: fields.facetBlend,
                                                        cellSize: fields.cellSize,
                                                        hasFacets: fields.hasFacets,
                                                        isPink: isPink,
                                                        isMirrorLake: isMirrorLake,
                                                        shoreNorm: shoreNorm,
                                                        mode: mode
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
            }
        }

        return makePremultipliedNSImage(bytes: outBytes, w: w, h: h)
    }
}


