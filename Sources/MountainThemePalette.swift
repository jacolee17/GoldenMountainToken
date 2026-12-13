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
    let peakTopNormalized: Double
}

struct UkiyoEArtworkSet {
    let lit: NSImage?
    let twilight: NSImage?
    let night: NSImage?
}

private struct PreparedUkiyoEBase {
    let w: Int
    let h: Int
    let rawRGB: [Float]   // 3 floats per pixel (un-premultiplied base)
    let rawLum: [Float]   // 1 float per pixel
    let brRGB: [Float]    // 3 floats per pixel (flow-aligned Anisotropic Kuwahara painterly brushed RGB)
    let brLum: [Float]    // 1 float per pixel (brushed luminance for speckle-free calligraphic edges)
    let tx: [Float]       // 1 float per pixel (structure-tensor local ridge/slope tangent X)
    let ty: [Float]       // 1 float per pixel (structure-tensor local ridge/slope tangent Y)
    let coh: [Float]      // 1 float per pixel (local stroke coherence 0..1)
    let gmag: [Float]     // 1 float per pixel (edge gradient magnitude on brushed luminance)
    let alpha: [UInt8]    // 1 byte per pixel
    let skyY: [Int]       // 1 int per column (exact alpha mountain skyline)
}

final class MountainAssetRegistry {
    static let shared = MountainAssetRegistry()

    private let baseDir: String
    private var cache: [FamousMountainPeak: PeakPhotoAssets] = [:]
    private var metaMap: [String: Double] = [:]

    // Cached Edo Ukiyo-e Woodblock Print renders with flow-guided painterly brushwork (LRU-capped)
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
            peakTopNormalized: metaMap[id] ?? 0.35
        )
        cache[peak] = loaded
        return loaded
    }

    /// Returns cached Edo Ukiyo-e Woodblock Print renders (Nishiki-e / Red-Fuji Dawn, Twilight,
    /// and Ai-zuri-e Monochrome Prussian-Blue Moonlit Night) synthesized via Flow-Aligned Anisotropic
    /// Kuwahara painterly brushwork, horsehair bristle streaks, cherrywood mokume woodgrain, carved
    /// slope hatching, dry-brush kasure, and variable-width calligraphic Sumi-e keyblock outlines.
    func ukiyoEArtwork(for peak: FamousMountainPeak) -> UkiyoEArtworkSet {
        if let hit = ukiyoECache[peak] {
            if let idx = ukiyoELRU.firstIndex(of: peak) {
                ukiyoELRU.remove(at: idx)
            }
            ukiyoELRU.append(peak)
            return hit
        }

        let photo = assets(for: peak)
        guard let baseImage = photo.thangkaBase ?? photo.golden,
              let prepared = Self.prepareUkiyoEBase(baseImage, targetDim: 512) else {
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

    // MARK: - Edo Ukiyo-e Flow-Guided Painterly Brushwork & Woodblock Print Engine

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
    private static func hash2f(_ ix: Int, _ iy: Int) -> Float {
        let ux = UInt32(bitPattern: Int32(truncatingIfNeeded: ix))
        let uy = UInt32(bitPattern: Int32(truncatingIfNeeded: iy))
        var h = ux &* 374761393 &+ uy &* 668265263
        h = (h ^ (h >> 13)) &* 1274126177
        h = h ^ (h >> 16)
        return Float(h & 0xFFFF) / 65535.0
    }

    @inline(__always)
    private static func vnoise2f(_ x: Float, _ y: Float) -> Float {
        let fx0 = floor(x)
        let fy0 = floor(y)
        let ix = Int(fx0)
        let iy = Int(fy0)
        let fx = x - fx0
        let fy = y - fy0
        let ux = fx * fx * (3.0 - 2.0 * fx)
        let uy = fy * fy * (3.0 - 2.0 * fy)
        let a = hash2f(ix, iy)
        let b = hash2f(ix + 1, iy)
        let c = hash2f(ix, iy + 1)
        let d = hash2f(ix + 1, iy + 1)
        return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)
    }

    @inline(__always)
    private static func fbm2f(_ x: Float, _ y: Float) -> Float {
        0.65 * vnoise2f(x, y) + 0.35 * vnoise2f(x * 2.09 + 11.3, y * 2.09 + 7.1)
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

    /// Precomputes Structure Tensor tangent flow `(tx, ty)`, coherence, and Flow-Aligned Anisotropic
    /// Kuwahara painterly brush flattening ONCE per peak (512×512) and shares across Dawn / Dusk / Night.
    private static func prepareUkiyoEBase(_ image: NSImage, targetDim: Int) -> PreparedUkiyoEBase? {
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
        var rawLum = [Float](repeating: 0, count: n)
        var alpha = [UInt8](repeating: 0, count: n)

        raw.withUnsafeBufferPointer { rPtr in
            rawRGB.withUnsafeMutableBufferPointer { rgbPtr in
                rawLum.withUnsafeMutableBufferPointer { lPtr in
                    alpha.withUnsafeMutableBufferPointer { alPtr in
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

        // Step 1: Structure Tensor (Sobel + separable 5-tap smoothing) for local ridge/slope flow
        var jxx = [Float](repeating: 0, count: n)
        var jxy = [Float](repeating: 0, count: n)
        var jyy = [Float](repeating: 0, count: n)
        rawLum.withUnsafeBufferPointer { lPtr in
            alpha.withUnsafeBufferPointer { alPtr in
                jxx.withUnsafeMutableBufferPointer { xxPtr in
                    jxy.withUnsafeMutableBufferPointer { xyPtr in
                        jyy.withUnsafeMutableBufferPointer { yyPtr in
                            for y in 1..<(h - 1) {
                                let rb = y * w
                                for x in 1..<(w - 1) {
                                    let i = rb + x
                                    if alPtr[i] < 4 { continue }
                                    let gx = (lPtr[i + 1] - lPtr[i - 1]) * 0.5
                                        + (lPtr[i - w + 1] - lPtr[i - w - 1]) * 0.25
                                        + (lPtr[i + w + 1] - lPtr[i + w - 1]) * 0.25
                                    let gy = (lPtr[i + w] - lPtr[i - w]) * 0.5
                                        + (lPtr[i + w - 1] - lPtr[i - w - 1]) * 0.25
                                        + (lPtr[i + w + 1] - lPtr[i - w + 1]) * 0.25
                                    xxPtr[i] = gx * gx
                                    xyPtr[i] = gx * gy
                                    yyPtr[i] = gy * gy
                                }
                            }
                        }
                    }
                }
            }
        }

        var txx = [Float](repeating: 0, count: n)
        var txy = [Float](repeating: 0, count: n)
        var tyy = [Float](repeating: 0, count: n)
        jxx.withUnsafeBufferPointer { xxIn in
            jxy.withUnsafeBufferPointer { xyIn in
                jyy.withUnsafeBufferPointer { yyIn in
                    txx.withUnsafeMutableBufferPointer { xxOut in
                        txy.withUnsafeMutableBufferPointer { xyOut in
                            tyy.withUnsafeMutableBufferPointer { yyOut in
                                for y in 0..<h {
                                    let rb = y * w
                                    for x in 2..<(w - 2) {
                                        let i = rb + x
                                        xxOut[i] = (xxIn[i - 2] + xxIn[i - 1] + xxIn[i] + xxIn[i + 1] + xxIn[i + 2]) * 0.2
                                        xyOut[i] = (xyIn[i - 2] + xyIn[i - 1] + xyIn[i] + xyIn[i + 1] + xyIn[i + 2]) * 0.2
                                        yyOut[i] = (yyIn[i - 2] + yyIn[i - 1] + yyIn[i] + yyIn[i + 1] + yyIn[i + 2]) * 0.2
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        var tx = [Float](repeating: 1.0, count: n)
        var ty = [Float](repeating: 0.0, count: n)
        var coh = [Float](repeating: 0.0, count: n)
        txx.withUnsafeBufferPointer { xxIn in
            txy.withUnsafeBufferPointer { xyIn in
                tyy.withUnsafeBufferPointer { yyIn in
                    alpha.withUnsafeBufferPointer { alPtr in
                        tx.withUnsafeMutableBufferPointer { txOut in
                            ty.withUnsafeMutableBufferPointer { tyOut in
                                coh.withUnsafeMutableBufferPointer { cOut in
                                    let w2 = w * 2
                                    for y in 2..<(h - 2) {
                                        let rb = y * w
                                        for x in 2..<(w - 2) {
                                            let i = rb + x
                                            if alPtr[i] < 4 { continue }
                                            let sx = (xxIn[i - w2] + xxIn[i - w] + xxIn[i] + xxIn[i + w] + xxIn[i + w2]) * 0.2
                                            let sxy = (xyIn[i - w2] + xyIn[i - w] + xyIn[i] + xyIn[i + w] + xyIn[i + w2]) * 0.2
                                            let sy = (yyIn[i - w2] + yyIn[i - w] + yyIn[i] + yyIn[i + w] + yyIn[i + w2]) * 0.2
                                            let diff = sx - sy
                                            let disc = sqrt(diff * diff + 4.0 * sxy * sxy)
                                            let l1 = 0.5 * (sx + sy + disc)
                                            let l2 = 0.5 * (sx + sy - disc)
                                            let vx = l2 - sy
                                            let vy = sxy
                                            let vlen = sqrt(vx * vx + vy * vy)
                                            if vlen < 1e-6 {
                                                txOut[i] = 1.0
                                                tyOut[i] = 0.0
                                                cOut[i] = 0.0
                                            } else {
                                                txOut[i] = vx / vlen
                                                tyOut[i] = vy / vlen
                                                cOut[i] = (l1 + l2 > 1e-6) ? clampf((l1 - l2) / (l1 + l2), 0.0, 1.0) : 0.0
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

        // Step 2: Flow-Aligned Anisotropic Kuwahara Painterly Brush Flattening (Kyprianidis 2010)
        // Flattens interior pigments into bold directional woodblock strokes while sharpening mountain ridges!
        var brRGB = [Float](repeating: 0, count: n * 3)
        var brLum = [Float](repeating: 0, count: n)
        rawRGB.withUnsafeBufferPointer { rgbPtr in
            rawLum.withUnsafeBufferPointer { lPtr in
                alpha.withUnsafeBufferPointer { alPtr in
                    tx.withUnsafeBufferPointer { txPtr in
                        ty.withUnsafeBufferPointer { tyPtr in
                            brRGB.withUnsafeMutableBufferPointer { brPtr in
                                brLum.withUnsafeMutableBufferPointer { blPtr in
                                    for y in 0..<h {
                                        let rb = y * w
                                        for x in 0..<w {
                                            let i = rb + x
                                            if alPtr[i] < 2 { continue }
                                            let fx = Float(x)
                                            let fy = Float(y)
                                            let ltx = txPtr[i]
                                            let lty = tyPtr[i]
                                            let lnx = -lty
                                            let lny = ltx

                                            var mR0: Float = 0, mG0: Float = 0, mB0: Float = 0, mL0: Float = 0, mL20: Float = 0, wS0: Float = 0
                                            var mR1: Float = 0, mG1: Float = 0, mB1: Float = 0, mL1: Float = 0, mL21: Float = 0, wS1: Float = 0

                                            var dt = -4
                                            while dt <= 4 {
                                                let dtf = Float(dt) * 1.05
                                                let wt: Float = 1.0 / (1.0 + 0.06 * dtf * dtf)
                                                let bx = fx + ltx * dtf
                                                let by = fy + lty * dtf
                                                for dn in 0...2 {
                                                    let dnf = Float(dn) * 1.15
                                                    let sx0 = Int((bx - lnx * dnf).rounded())
                                                    let sy0 = Int((by - lny * dnf).rounded())
                                                    if sx0 >= 0 && sx0 < w && sy0 >= 0 && sy0 < h {
                                                        let j = sy0 * w + sx0
                                                        if alPtr[j] >= 32 {
                                                            let j3 = j * 3
                                                            let lv = lPtr[j]
                                                            mR0 += rgbPtr[j3] * wt
                                                            mG0 += rgbPtr[j3 + 1] * wt
                                                            mB0 += rgbPtr[j3 + 2] * wt
                                                            mL0 += lv * wt
                                                            mL20 += lv * lv * wt
                                                            wS0 += wt
                                                        }
                                                    }
                                                    let sx1 = Int((bx + lnx * dnf).rounded())
                                                    let sy1 = Int((by + lny * dnf).rounded())
                                                    if sx1 >= 0 && sx1 < w && sy1 >= 0 && sy1 < h {
                                                        let j = sy1 * w + sx1
                                                        if alPtr[j] >= 32 {
                                                            let j3 = j * 3
                                                            let lv = lPtr[j]
                                                            mR1 += rgbPtr[j3] * wt
                                                            mG1 += rgbPtr[j3 + 1] * wt
                                                            mB1 += rgbPtr[j3 + 2] * wt
                                                            mL1 += lv * wt
                                                            mL21 += lv * lv * wt
                                                            wS1 += wt
                                                        }
                                                    }
                                                }
                                                dt += 2
                                            }

                                            let p3 = i * 3
                                            var bestR = rgbPtr[p3]
                                            var bestG = rgbPtr[p3 + 1]
                                            var bestB = rgbPtr[p3 + 2]
                                            if wS0 > 0.5 && wS1 > 0.5 {
                                                let mean0 = mL0 / wS0
                                                let mean1 = mL1 / wS1
                                                let v0 = max(Float(0.0), mL20 / wS0 - mean0 * mean0)
                                                let v1 = max(Float(0.0), mL21 / wS1 - mean1 * mean1)
                                                let w0: Float = 1.0 / (0.00025 + v0 * v0 * 420.0)
                                                let w1: Float = 1.0 / (0.00025 + v1 * v1 * 420.0)
                                                let inv = 1.0 / (w0 + w1)
                                                bestR = ((mR0 / wS0) * w0 + (mR1 / wS1) * w1) * inv
                                                bestG = ((mG0 / wS0) * w0 + (mG1 / wS1) * w1) * inv
                                                bestB = ((mB0 / wS0) * w0 + (mB1 / wS1) * w1) * inv
                                            }
                                            let fr = lerpf(rgbPtr[p3], bestR, 0.88)
                                            let fg = lerpf(rgbPtr[p3 + 1], bestG, 0.88)
                                            let fb = lerpf(rgbPtr[p3 + 2], bestB, 0.88)
                                            brPtr[p3] = fr
                                            brPtr[p3 + 1] = fg
                                            brPtr[p3 + 2] = fb
                                            blPtr[i] = 0.299 * fr + 0.587 * fg + 0.114 * fb
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Step 3: Clean speckle-free edge magnitude computed on the brush-flattened luminance
        var gmag = [Float](repeating: 0, count: n)
        brLum.withUnsafeBufferPointer { blPtr in
            alpha.withUnsafeBufferPointer { alPtr in
                gmag.withUnsafeMutableBufferPointer { gmPtr in
                    for y in 1..<(h - 1) {
                        let rb = y * w
                        for x in 1..<(w - 1) {
                            let i = rb + x
                            if alPtr[i] < 4 { continue }
                            let gx = (blPtr[i + 1] - blPtr[i - 1]) * 0.5
                                + (blPtr[i - w + 1] - blPtr[i - w - 1]) * 0.25
                                + (blPtr[i + w + 1] - blPtr[i + w - 1]) * 0.25
                            let gy = (blPtr[i + w] - blPtr[i - w]) * 0.5
                                + (blPtr[i + w - 1] - blPtr[i - w - 1]) * 0.25
                                + (blPtr[i + w + 1] - blPtr[i - w + 1]) * 0.25
                            gmPtr[i] = sqrt(gx * gx + gy * gy)
                        }
                    }
                }
            }
        }

        return PreparedUkiyoEBase(
            w: w,
            h: h,
            rawRGB: rawRGB,
            rawLum: rawLum,
            brRGB: brRGB,
            brLum: brLum,
            tx: tx,
            ty: ty,
            coh: coh,
            gmag: gmag,
            alpha: alpha,
            skyY: skyY
        )
    }

    /// Re-lights a flow-brushed stylized base into authentic Edo Ukiyo-e Woodblock Print (浮世绘版画):
    /// mode 0 = Nishiki-e / Red-Fuji Dawn, mode 1 = Indigo Bokashi Twilight, mode 2 = Ai-zuri-e Monochrome Night (蓝摺绘).
    private static func relightUkiyoEBase(
        source: PreparedUkiyoEBase,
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

        source.rawRGB.withUnsafeBufferPointer { rawRGBPtr in
            source.rawLum.withUnsafeBufferPointer { rawLumPtr in
                source.brRGB.withUnsafeBufferPointer { brRGBPtr in
                    source.brLum.withUnsafeBufferPointer { brLumPtr in
                        source.tx.withUnsafeBufferPointer { txPtr in
                            source.ty.withUnsafeBufferPointer { tyPtr in
                                source.coh.withUnsafeBufferPointer { cohPtr in
                                    source.gmag.withUnsafeBufferPointer { gmPtr in
                                        source.alpha.withUnsafeBufferPointer { aPtr in
                                            source.skyY.withUnsafeBufferPointer { skyPtr in
                                                outBytes.withUnsafeMutableBufferPointer { outPtr in
                                                    Self.runUkiyoERelightLoop(
                                                        rawRGBPtr: rawRGBPtr,
                                                        rawLumPtr: rawLumPtr,
                                                        brRGBPtr: brRGBPtr,
                                                        brLumPtr: brLumPtr,
                                                        txPtr: txPtr,
                                                        tyPtr: tyPtr,
                                                        cohPtr: cohPtr,
                                                        gmPtr: gmPtr,
                                                        aPtr: aPtr,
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
                            }
                        }
                    }
                }
            }
        }

        return makePremultipliedNSImage(bytes: outBytes, w: w, h: h)
    }

    private static func runUkiyoERelightLoop(
        rawRGBPtr: UnsafeBufferPointer<Float>,
        rawLumPtr: UnsafeBufferPointer<Float>,
        brRGBPtr: UnsafeBufferPointer<Float>,
        brLumPtr: UnsafeBufferPointer<Float>,
        txPtr: UnsafeBufferPointer<Float>,
        tyPtr: UnsafeBufferPointer<Float>,
        cohPtr: UnsafeBufferPointer<Float>,
        gmPtr: UnsafeBufferPointer<Float>,
        aPtr: UnsafeBufferPointer<UInt8>,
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
            let fy = Float(y)

            for x in 0..<w {
                let i = rowBase + x
                let aByte = aPtr[i]
                if aByte < 2 { continue }

                let p3 = i * 3
                let r = brRGBPtr[p3 + 0]
                let g = brRGBPtr[p3 + 1]
                let b = brRGBPtr[p3 + 2]
                let l = brLumPtr[i]
                let rawR = rawRGBPtr[p3 + 0]
                let rawG = rawRGBPtr[p3 + 1]
                let rawB = rawRGBPtr[p3 + 2]
                let rawL = rawLumPtr[i]

                let warmth = r - b
                let greenness = g - max(r, b)
                let blueness = b - r

                let fx = Float(x)
                let ltx = txPtr[i]
                let lty = tyPtr[i]
                let lcoh = cohPtr[i]

                // A. Directional Horsehair Brush Bristle Strokes (毛笔/刷毛笔触) flowing along mountain slopes
                let uFlow = fx * ltx + fy * lty
                let vPerp = -fx * lty + fy * ltx
                let bristleCoarse = fbm2f(uFlow * 0.036, vPerp * 0.24)
                let bristleFine = vnoise2f(uFlow * 0.075 + 13.7, vPerp * 0.48 + 4.1)
                let brushStroke = ((bristleCoarse * 0.68 + bristleFine * 0.32) - 0.5) * (0.145 + 0.115 * lcoh)

                // B. Cherrywood Mokume Plank Woodgrain (木目摺り) & Mulberry Washi Paper Tooth
                let woodWarp = fbm2f(fx * 0.010, fy * 0.028) * 4.2
                let mokumeWave = sin(fy * 0.30 + woodWarp + sin(fx * 0.018) * 1.5) * 0.5 + 0.5
                let woodGrain = (smoothstepf(0.58, 0.94, mokumeWave) - 0.34) * 0.078
                let washi = (vnoise2f(fx * 0.10, fy * 0.58) - 0.5) * 0.048

                // C. Carved Woodblock Koma-giri Slope Hatching (刀法皴笔) on shadowed ridges & foothills
                let hatchWave = sin(vPerp * 0.56 + fbm2f(fx * 0.045, fy * 0.045) * 2.6)
                let hatchMask = smoothstepf(0.54, 0.88, hatchWave)
                    * smoothstepf(0.16, 0.54, lcoh)
                    * (1.0 - smoothstepf(0.50, 0.72, l))
                    * smoothstepf(0.06, 0.24, l)
                let hatchDash = smoothstepf(0.24, 0.64, vnoise2f(uFlow * 0.055 + 3.0, vPerp * 0.22))
                let lakeAtten: Float = (isMirrorLake && ny > shoreNorm) ? 0.35 : 1.0
                let carvedHatch = hatchMask * hatchDash * 0.34 * lakeAtten

                // Dry-brush Kasure (飞白亮笔) catchlights along crisp sunlit snow crests
                let kasureHi = smoothstepf(0.68, 0.92, bristleCoarse)
                    * smoothstepf(0.32, 0.72, lcoh)
                    * smoothstepf(0.54, 0.86, l) * 0.095

                // D. Expressive Variable-Width Calligraphic Sumi-e Keyblock Lines (肥痩抑揚の墨線主版)
                var sumiInk: Float = 0.0
                var pigmentPool: Float = 0.0
                if x >= 2 && x < w - 2 && y >= 2 && y < h - 2 {
                    let bL1 = brLumPtr[rowBase + x - 1], bR1 = brLumPtr[rowBase + x + 1]
                    let bU1 = brLumPtr[(y - 1) * w + x], bD1 = brLumPtr[(y + 1) * w + x]
                    let bL2 = brLumPtr[rowBase + x - 2], bR2 = brLumPtr[rowBase + x + 2]
                    let bU2 = brLumPtr[(y - 2) * w + x], bD2 = brLumPtr[(y + 2) * w + x]
                    let rL1 = rawLumPtr[rowBase + x - 1], rR1 = rawLumPtr[rowBase + x + 1]
                    let rU1 = rawLumPtr[(y - 1) * w + x], rD1 = rawLumPtr[(y + 1) * w + x]
                    let rL2 = rawLumPtr[rowBase + x - 2], rR2 = rawLumPtr[rowBase + x + 2]
                    let rU2 = rawLumPtr[(y - 2) * w + x], rD2 = rawLumPtr[(y + 2) * w + x]

                    let gm = gmPtr[i]
                    let val1 = max(min(bL1 - l, bR1 - l), min(bU1 - l, bD1 - l))
                    let val2 = max(min(bL2 - l, bR2 - l), min(bU2 - l, bD2 - l))

                    // Convert ALL legacy gilded lines in base artwork cleanly into bold Sumi-e black ink!
                    let rawWarmth = rawR - rawB
                    let ridgeHi1 = max(min(rawL - rL1, rawL - rR1), min(rawL - rU1, rawL - rD1))
                    let ridgeHi2 = max(min(rawL - rL2, rawL - rR2), min(rawL - rU2, rawL - rD2))
                    let goldToInk = smoothstepf(0.10, 0.28, rawWarmth)
                        * smoothstepf(0.02, 0.15, rawG - rawB)
                        * smoothstepf(0.025, 0.11, max(ridgeHi1, ridgeHi2))

                    // Calligraphic brush pressure swell & dry-brush kasure micro-texture
                    let press = 0.58 + 0.66 * fbm2f(uFlow * 0.028 + 7.3, vPerp * 0.028 + 2.1)
                    let kasureBreak = lerpf(0.72, 1.0, smoothstepf(0.16, 0.52, bristleCoarse))

                    let edgeCore = smoothstepf(0.12, 0.38, gm) * 0.80
                    let valleyCore = smoothstepf(0.030, 0.12, max(val1, val2 * 0.92)) * 0.96
                    sumiInk = clampf((max(edgeCore, valleyCore) + goldToInk * 0.88) * press * kasureBreak, 0.0, 0.96)

                    // Water-based Mokuhanga pigment edge pooling right beside ink boundaries
                    pigmentPool = smoothstepf(0.09, 0.28, gm) * (1.0 - sumiInk) * 0.16
                }

                // E. Stepped 4.5-Plate Woodblock Tonal Separation (版画分色套印感)
                let qL = floor(l * 4.5 + 0.5) / 4.5
                let plateShift = (qL - l) * 0.40

                var outR = clampf(r + plateShift * 0.92, 0.0, 1.0) * (1.0 - pigmentPool)
                var outG = clampf(g + plateShift * 0.92, 0.0, 1.0) * (1.0 - pigmentPool * 0.92)
                var outB = clampf(b + plateShift * 0.92, 0.0, 1.0) * (1.0 - pigmentPool * 0.80)

                if mode == 0 {
                    // === MODE 0: EDO NISHIKI-E / RED-FUJI DAWN WITH EXPRESSIVE WOODBLOCK BRUSHWORK ===
                    let isSun = smoothstepf(0.07, 0.28, warmth) * smoothstepf(0.28, 0.72, l)
                    let isSnow = (1.0 - smoothstepf(0.05, 0.22, abs(r - b))) * smoothstepf(0.62, 0.86, l)
                    let isCool = smoothstepf(0.02, 0.18, blueness)
                    let isGreen = smoothstepf(0.01, 0.13, greenness)

                    let vermStrength: Float = isFuji ? 0.86 : (isPink ? 0.72 : 0.68)
                    let sunR = clampf(lerpf(0.78, 0.97, l), 0.0, 1.0)
                    let sunG = isPink ? clampf(lerpf(0.38, 0.72, l), 0.0, 1.0) : clampf(lerpf(0.29, 0.60, l), 0.0, 1.0)
                    let sunB = isPink ? clampf(lerpf(0.42, 0.68, l), 0.0, 1.0) : clampf(lerpf(0.16, 0.38, l), 0.0, 1.0)
                    outR = lerpf(outR, sunR, isSun * vermStrength)
                    outG = lerpf(outG, sunG, isSun * vermStrength)
                    outB = lerpf(outB, sunB, isSun * vermStrength)

                    // Authentic Red-Fuji (赤富士) warm roasted-terracotta volcanic cone (zero purple cast!)
                    if isFuji && ny > 0.36 && ny < 0.74 {
                        let coneBlue = smoothstepf(0.03, 0.20, blueness) * (1.0 - smoothstepf(0.54, 0.76, l))
                        let rf = coneBlue * (1.0 - smoothstepf(0.60, 0.74, ny)) * 0.88
                        outR = lerpf(outR, lerpf(0.58, 0.84, l), rf)
                        outG = lerpf(outG, lerpf(0.20, 0.34, l), rf)
                        outB = lerpf(outB, lerpf(0.12, 0.20, l), rf)
                    }

                    // Berō-ai Prussian Blue (ベロ藍) shadows (attenuated on Fuji red cone so cone stays pure vermilion)
                    let coolGain: Float = (isFuji && ny > 0.36 && ny < 0.68) ? 0.14 : 0.56
                    outR = lerpf(outR, lerpf(0.06, 0.32, l), isCool * coolGain)
                    outG = lerpf(outG, lerpf(0.19, 0.50, l), isCool * coolGain)
                    outB = lerpf(outB, lerpf(0.33, 0.68, l), isCool * coolGain)

                    // Woodblock mineral pine-verdigris foothills
                    outR = lerpf(outR, r * 0.86 + 0.02, isGreen * 0.52)
                    outG = lerpf(outG, g * 0.88 + 0.02, isGreen * 0.52)
                    outB = lerpf(outB, b * 0.88 + 0.03, isGreen * 0.52)

                    // Warm chalky Washi cream snow highlights
                    outR = lerpf(outR, 0.96, isSnow * 0.44)
                    outG = lerpf(outG, 0.93, isSnow * 0.44)
                    outB = lerpf(outB, 0.83, isSnow * 0.44)

                    // Carved woodblock indigo slope hatching
                    outR = lerpf(outR, 0.07, carvedHatch)
                    outG = lerpf(outG, 0.14, carvedHatch)
                    outB = lerpf(outB, 0.26, carvedHatch)

                    // Bold calligraphic Sumi-e keyblock outlines
                    let ink = sumiInk * ((isMirrorLake && ny > shoreNorm) ? 0.48 : 0.90)
                    outR = lerpf(outR, 0.06, ink)
                    outG = lerpf(outG, 0.09, ink)
                    outB = lerpf(outB, 0.14, ink)
                } else if mode == 1 {
                    // === MODE 1: UKIYO-E INDIGO BOKASHI TWILIGHT + BOLD SUMI BRUSHWORK ===
                    let t = clampf(pow(l, Float(0.92)), 0.0, 1.0)
                    outR = lerpf(0.10, 0.88, t * t * 0.45 + t * 0.55)
                    outG = lerpf(0.19, 0.91, t * t * 0.35 + t * 0.65)
                    outB = lerpf(0.31, 0.93, t * t * 0.22 + t * 0.78)
                    let gKeep = smoothstepf(0.01, 0.14, greenness) * (1.0 - smoothstepf(0.58, 0.84, l)) * 0.46
                    outR = lerpf(outR, r * 0.48, gKeep)
                    outG = lerpf(outG, g * 0.68, gKeep)
                    outB = lerpf(outB, clampf(b * 0.88 + 0.05, 0.0, 1.0), gKeep)

                    outR = lerpf(outR, 0.05, carvedHatch * 1.05)
                    outG = lerpf(outG, 0.11, carvedHatch * 1.05)
                    outB = lerpf(outB, 0.22, carvedHatch * 1.05)

                    let ink = sumiInk * ((isMirrorLake && ny > shoreNorm) ? 0.52 : 0.90)
                    outR = lerpf(outR, 0.05, ink)
                    outG = lerpf(outG, 0.09, ink)
                    outB = lerpf(outB, 0.17, ink)
                } else {
                    // === MODE 2: AUTHENTIC AI-ZURI-E (蓝摺绘 · 普鲁士蓝单色月夜木版画) ===
                    let t = clampf(pow(l, Float(0.96)), 0.0, 1.0)
                    if t > 0.56 {
                        let u = (t - 0.56) / 0.44
                        outR = lerpf(0.32, 0.90, u)
                        outG = lerpf(0.49, 0.93, u)
                        outB = lerpf(0.66, 0.96, u)
                    } else if t > 0.20 {
                        let u = (t - 0.20) / 0.36
                        outR = lerpf(0.080, 0.32, u)
                        outG = lerpf(0.170, 0.49, u)
                        outB = lerpf(0.300, 0.66, u)
                    } else {
                        let u = t / 0.20
                        outR = lerpf(0.035, 0.080, u)
                        outG = lerpf(0.080, 0.170, u)
                        outB = lerpf(0.160, 0.300, u)
                    }
                    outR = lerpf(outR, 0.035, carvedHatch * 1.15)
                    outG = lerpf(outG, 0.085, carvedHatch * 1.15)
                    outB = lerpf(outB, 0.180, carvedHatch * 1.15)

                    let ink = sumiInk * ((isMirrorLake && ny > shoreNorm) ? 0.55 : 0.94)
                    outR = lerpf(outR, 0.025, ink)
                    outG = lerpf(outG, 0.055, ink)
                    outB = lerpf(outB, 0.125, ink)
                }

                // Expressive variable-width calligraphic Sumi-e mountain skyline contour (肥痩山脊主墨线)
                let sy = skyPtr[x]
                if sy < h - 4 {
                    let dy = Float(y - sy)
                    if dy >= 0.0 && dy < 5.5 {
                        let syL = (x > 2) ? skyPtr[x - 3] : sy
                        let syR = (x < w - 3) ? skyPtr[x + 3] : sy
                        let slope = abs(Float(syR - syL)) / 6.0
                        let brushSwell = 0.72 + 0.56 * sin(fx * 0.085 + fbm2f(fx * 0.04, 1.0) * 3.0)
                        let thick = (2.15 * brushSwell) * sqrt(1.0 + slope * slope)
                        if dy < thick {
                            let tRim = clampf((1.0 - dy / thick) * 1.45, 0.0, 1.0) * 0.95
                            outR = lerpf(outR, 0.04, tRim)
                            outG = lerpf(outG, 0.07, tRim)
                            outB = lerpf(outB, 0.13, tRim)
                        }
                    }
                }

                // Combine tactile horsehair brush streaks + mokume woodgrain + washi tooth + kasure catchlights
                let tex = brushStroke + woodGrain + washi + kasureHi
                outR = clampf(outR + tex, 0.0, 1.0)
                outG = clampf(outG + tex * 0.94, 0.0, 1.0)
                outB = clampf(outB + tex * 0.80, 0.0, 1.0)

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
