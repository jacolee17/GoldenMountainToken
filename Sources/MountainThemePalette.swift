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
    let ukiyoeBase: NSImage?
    let peakTopNormalized: Double
}

struct UkiyoEArtworkSet {
    let lit: NSImage?
    let twilight: NSImage?
    let night: NSImage?
    let peakTopNormalized: Double
}

private struct PreparedUkiyoEBase {
    let w: Int
    let h: Int
    let rawRGB: [Float]          // 3 floats per pixel (un-premultiplied Nano Banana Hokusai fractal base)
    let alpha: [UInt8]           // 1 byte per pixel
    let peakTopNormalized: Double // exact alpha-measured summit height of this _ukiyoe.png
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached Hokusai-Fractal Ukiyo-e Woodblock Print renders (LRU-capped)
    private var ukiyoECache: [FamousMountainPeak: UkiyoEArtworkSet] = [:]
    private var ukiyoELRU: [FamousMountainPeak] = []
    private let maxStyleCacheEntries = 6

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
            peakTopNormalized: metaMap[id] ?? 0.35
        )
        cache[peak] = loaded
        return loaded
    }

    /// Returns cached Hokusai-Fractal Ukiyo-e Woodblock Print renders (Golden-Apricot Dawn Alpenglow,
    /// Cool Hokusai Twilight Shadow, and Ai-zuri-e Monochrome Prussian-Blue Moonlit Night) synthesized
    /// directly from each peak's dedicated Nano Banana fractal woodblock base with zero blur so every
    /// recursive wave claw and Sumi-e ink outline stays razor-crisp.
    func ukiyoEArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        if let hit = ukiyoECache[peak] {
            if let idx = ukiyoELRU.firstIndex(of: peak) {
                ukiyoELRU.remove(at: idx)
            }
            ukiyoELRU.append(peak)
            return hit
        }

        let photo = assets(for: peak)
        guard let baseImage = photo.ukiyoeBase ?? photo.thangkaBase ?? photo.golden,
              let prepared = Self.prepareUkiyoEBase(
                baseImage,
                targetDim: 640,
                fallbackTop: photo.peakTopNormalized
              ) else {
            return UkiyoEArtworkSet(
                lit: photo.ukiyoeBase ?? photo.golden,
                twilight: photo.cold,
                night: photo.cold,
                peakTopNormalized: photo.peakTopNormalized
            )
        }

        let isPink = peak.isPinkAlpenglow
        let mirrorMetrics = peak.mirrorLakeMetrics
        let isMirrorLake = (mirrorMetrics != nil)
        let shoreNorm = Float(mirrorMetrics?.shoreNorm ?? 0.654)

        let litImg = Self.relightUkiyoEBase(
            source: prepared,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 0
        ) ?? baseImage

        let twilightImg = Self.relightUkiyoEBase(
            source: prepared,
            isPink: isPink,
            isMirrorLake: isMirrorLake,
            shoreNorm: shoreNorm,
            mode: 1
        ) ?? photo.cold

        let nightImg = Self.relightUkiyoEBase(
            source: prepared,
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
        ukiyoECache[peak] = built
        ukiyoELRU.append(peak)
        while ukiyoELRU.count > maxStyleCacheEntries {
            let evicted = ukiyoELRU.removeFirst()
            ukiyoECache.removeValue(forKey: evicted)
        }
        return built
    }

    // MARK: - Hokusai-Fractal Ukiyo-e Zero-Blur Optical Re-Lighting Engine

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

    /// Decodes a peak's dedicated Nano Banana Hokusai-fractal RGBA cutout at crisp Retina resolution
    /// and measures its exact alpha summit height once per peak for framing & optical re-lighting.
    private static func prepareUkiyoEBase(
        _ image: NSImage,
        targetDim: Int,
        fallbackTop: Double
    ) -> PreparedUkiyoEBase? {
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

        return PreparedUkiyoEBase(
            w: w,
            h: h,
            rawRGB: rawRGB,
            alpha: alpha,
            peakTopNormalized: peakTopNorm
        )
    }

    /// Zero-blur crisp re-lighting tailored to Nano Banana Hokusai-Fractal woodblock art:
    /// mode 0 = Golden-Apricot / Lotus-Coral Dawn Alpenglow bathing sunlit snow & curling fractal foam
    ///          while keeping Berō-ai Prussian-blue wave troughs and Sumi-e ink outlines crisp;
    /// mode 1 = Cool Hokusai Twilight Shadow below the sunlight terminator;
    /// mode 2 = Authentic Ai-zuri-e (蓝摺绘) Monochrome Prussian-Blue Moonlit Night.
    private static func relightUkiyoEBase(
        source: PreparedUkiyoEBase,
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
                    Self.runUkiyoERelightLoop(
                        rawRGBPtr: rawRGBPtr,
                        aPtr: aPtr,
                        outPtr: outPtr,
                        w: w,
                        h: h,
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

    private static func runUkiyoERelightLoop(
        rawRGBPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
        outPtr: UnsafeMutableBufferPointer<UInt8>,
        w: Int,
        h: Int,
        isPink: Bool,
        isMirrorLake: Bool,
        shoreNorm: Float,
        mode: Int
    ) {
        let invH: Float = 1.0 / Float(h)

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
                // Protects crisp dark Sumi-e ink outlines in every lighting mode
                let inkDark = 1.0 - smoothstepf(0.14, 0.34, lum)

                // Whisper-subtle deterministic Echizen Washi paper micro-tooth (±1.1%)
                var h1 = UInt32(x) &* 374761393 &+ uy
                h1 = (h1 ^ (h1 >> 13)) &* 1274126177
                let washi = (Float((h1 >> 24) & 0xFF) / 255.0 - 0.5) * 0.022

                var outR = r
                var outG = g
                var outB = b

                if mode == 0 {
                    // === MODE 0: GOLDEN-APRICOT SUNRISE ALPENGLOW ON HOKUSAI FRACTAL PEAK & FOAM ===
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
                        // Lotus-coral sunrise glow on King's Peak
                        outR = lerpf(outR, clampf(lerpf(0.96, 1.00, lum), 0.0, 1.0), sunW)
                        outG = lerpf(outG, clampf(lerpf(0.62, 0.82, lum), 0.0, 1.0), sunW)
                        outB = lerpf(outB, clampf(lerpf(0.60, 0.78, lum), 0.0, 1.0), sunW)
                    } else {
                        // Warm Edo Golden-Apricot / Persimmon-Gold Dawn Light (日照金山 × 浮世绘晨光)
                        outR = lerpf(outR, clampf(lerpf(0.95, 1.00, lum), 0.0, 1.0), sunW)
                        outG = lerpf(outG, clampf(lerpf(0.64, 0.86, lum), 0.0, 1.0), sunW)
                        outB = lerpf(outB, clampf(lerpf(0.34, 0.56, lum), 0.0, 1.0), sunW)
                    }

                    // Gently deepen Berō-ai Prussian-blue wave troughs for crisp sunlit woodblock contrast
                    let isWave = smoothstepf(0.06, 0.24, blueDom) * (1.0 - smoothstepf(0.55, 0.80, lum))
                    outR = lerpf(outR, outR * 0.86, isWave * 0.45)
                    outG = lerpf(outG, outG * 0.94, isWave * 0.45)
                    outB = lerpf(outB, clampf(outB * 1.06 + 0.02, 0.0, 1.0), isWave * 0.45)
                } else if mode == 1 {
                    // === MODE 1: COOL HOKUSAI TWILIGHT SHADOW (Shadowed portion below sunlight terminator) ===
                    let coolT = 1.0 - inkDark * 0.60
                    outR = lerpf(outR, outR * 0.72 + 0.03, coolT * 0.65)
                    outG = lerpf(outG, outG * 0.83 + 0.04, coolT * 0.65)
                    outB = lerpf(outB, clampf(outB * 0.96 + 0.07, 0.0, 1.0), coolT * 0.65)
                } else {
                    // === MODE 2: AUTHENTIC AI-ZURI-E (蓝摺绘 · 普鲁士蓝单色月夜版画) ===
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

                outR = clampf(outR + washi, 0.0, 1.0)
                outG = clampf(outG + washi * 0.94, 0.0, 1.0)
                outB = clampf(outB + washi * 0.78, 0.0, 1.0)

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
