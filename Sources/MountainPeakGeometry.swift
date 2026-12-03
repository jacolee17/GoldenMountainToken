import SwiftUI
import AppKit

// MARK: - Handcrafted Architectural Vector Profiles for All 7 Famous World Peaks
// Used for Sculpted Glass, Eastern Shan-Shui, Liquid Glass, Thangka, and Hollow Mountain Wireframe modes!

struct PeakVectorProfile {
    struct Facet {
        let pts: [(Double, Double)]
        let warmGlass: Color
        let coldGlass: Color
        let shanShuiDawn: RGBColor
        let shanShuiDusk: RGBColor
    }

    let peakTopRatio: Double
    let silhouette: [(Double, Double)]
    let facets: [Facet]
    let ridgeLines: [[(Double, Double)]]

    func silhouettePath(in size: CGSize) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: silhouette[0].0 * size.width, y: silhouette[0].1 * size.height))
        for pt in silhouette.dropFirst() {
            p.addLine(to: CGPoint(x: pt.0 * size.width, y: pt.1 * size.height))
        }
        p.closeSubpath()
        return p
    }
}

enum FamousPeakGeometryCatalog {
    static func profile(for peak: FamousMountainPeak) -> PeakVectorProfile {
        switch peak {
        case .meili:       return meiliProfile
        case .fuji:        return fujiProfile
        case .everest:     return everestProfile
        case .matterhorn:  return matterhornProfile
        case .gongga:      return gonggaProfile
        case .yangmaiyong: return yangmaiyongProfile
        case .kingspeak:   return kingspeakProfile
        }
    }

    // 1. 梅里雪山 · 卡瓦格博 (Kawagarbo 6740m — Broad convex left snow shoulder, fluted main summit, twin right ridges & sharp right sentinel peak)
    private static let meiliProfile = PeakVectorProfile(
        peakTopRatio: 0.328,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.517), (0.05, 0.507), (0.12, 0.483), (0.19, 0.470),
            (0.26, 0.448), (0.34, 0.422), (0.40, 0.400), (0.45, 0.362),
            (0.506, 0.328), // Authentic Kawagarbo main summit apex
            (0.56, 0.384), (0.63, 0.428), (0.69, 0.456), (0.75, 0.456),
            (0.80, 0.461), (0.85, 0.448), (0.90, 0.493), (0.955, 0.465),
            (1.02, 0.495), (1.02, 1.02)
        ],
        facets: [
            // Base shadowed Himalayan massif & forested lower valleys
            .init(pts: [(-0.02, 1.02), (-0.02, 0.517), (0.34, 0.422), (0.506, 0.328), (0.85, 0.448), (0.955, 0.465), (1.02, 0.495), (1.02, 1.02)],
                  warmGlass: Color(red: 0.58, green: 0.34, blue: 0.16), coldGlass: Color(red: 0.24, green: 0.30, blue: 0.44),
                  shanShuiDawn: RGBColor(r: 0.72, g: 0.38, b: 0.22), shanShuiDusk: RGBColor(r: 0.32, g: 0.23, b: 0.21)),
            // 1. Blazing golden sunlit Kawagarbo fluted central pyramid crest
            .init(pts: [(0.506, 0.328), (0.56, 0.384), (0.63, 0.428), (0.61, 0.65), (0.49, 0.68), (0.45, 0.362)],
                  warmGlass: Color(red: 1.00, green: 0.88, blue: 0.48), coldGlass: Color(red: 0.64, green: 0.70, blue: 0.82),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.96, b: 0.82), shanShuiDusk: RGBColor(r: 0.96, g: 0.78, b: 0.42)),
            // 2. Deeply fluted left-central granite & ice ribs below main summit
            .init(pts: [(0.45, 0.362), (0.49, 0.68), (0.36, 0.64), (0.34, 0.422), (0.40, 0.400)],
                  warmGlass: Color(red: 0.92, green: 0.60, blue: 0.26), coldGlass: Color(red: 0.48, green: 0.54, blue: 0.68),
                  shanShuiDawn: RGBColor(r: 0.92, g: 0.56, b: 0.28), shanShuiDusk: RGBColor(r: 0.54, g: 0.36, b: 0.26)),
            // 3. Signature broad sweeping convex left snow shoulder (卡瓦格博左肩)
            .init(pts: [(0.12, 0.483), (0.19, 0.470), (0.26, 0.448), (0.34, 0.422), (0.36, 0.64), (0.16, 0.59)],
                  warmGlass: Color(red: 1.00, green: 0.82, blue: 0.44), coldGlass: Color(red: 0.58, green: 0.64, blue: 0.78),
                  shanShuiDawn: RGBColor(r: 0.99, g: 0.88, b: 0.60), shanShuiDusk: RGBColor(r: 0.84, g: 0.58, b: 0.32)),
            // 4. Twin golden snow-crested right ridges (右翼双肩峰)
            .init(pts: [(0.63, 0.428), (0.69, 0.456), (0.75, 0.456), (0.80, 0.461), (0.85, 0.448), (0.90, 0.493), (0.84, 0.66), (0.61, 0.65)],
                  warmGlass: Color(red: 0.98, green: 0.74, blue: 0.34), coldGlass: Color(red: 0.52, green: 0.58, blue: 0.72),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.78, b: 0.46), shanShuiDusk: RGBColor(r: 0.70, g: 0.48, b: 0.28)),
            // 5. Lower Mingyong Glacier basin & sunlit golden icefall
            .init(pts: [(0.36, 0.64), (0.61, 0.65), (0.72, 0.92), (0.48, 0.94), (0.30, 0.82)],
                  warmGlass: Color(red: 0.90, green: 0.72, blue: 0.44), coldGlass: Color(red: 0.44, green: 0.50, blue: 0.64),
                  shanShuiDawn: RGBColor(r: 0.92, g: 0.78, b: 0.54), shanShuiDusk: RGBColor(r: 0.58, g: 0.44, b: 0.30)),
            // 6. Sharp dark right sentinel peak & far-left snowy foreground ridge
            .init(pts: [(0.90, 0.493), (0.955, 0.465), (1.02, 0.495), (1.02, 0.84), (0.82, 0.78), (0.84, 0.66)],
                  warmGlass: Color(red: 0.78, green: 0.46, blue: 0.22), coldGlass: Color(red: 0.34, green: 0.40, blue: 0.54),
                  shanShuiDawn: RGBColor(r: 0.78, g: 0.44, b: 0.24), shanShuiDusk: RGBColor(r: 0.30, g: 0.24, b: 0.26))
        ],
        ridgeLines: [
            [(0.506, 0.328), (0.47, 0.48), (0.50, 0.66)],  // Main Kawagarbo fluted central spine
            [(0.45, 0.362), (0.41, 0.52), (0.45, 0.67)],   // Parallel fluted left ice rib
            [(0.506, 0.328), (0.57, 0.47), (0.62, 0.64)],  // Right summit crest descending to glacier
            [(0.05, 0.507), (0.22, 0.57), (0.44, 0.74)]    // Dark snow-streaked foreground ridge
        ]
    )

    // 2. 富士山 · Mt. Fuji (Graceful symmetrical volcanic cone with iconic flat crater summit!)
    private static let fujiProfile = PeakVectorProfile(
        peakTopRatio: 0.40,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.84), (0.12, 0.78), (0.26, 0.67), (0.37, 0.52),
            (0.43, 0.41), (0.47, 0.40), (0.53, 0.40), (0.57, 0.41),
            (0.63, 0.52), (0.74, 0.67), (0.88, 0.78), (1.02, 0.84), (1.02, 1.02)
        ],
        facets: [
            .init(pts: [(-0.02, 1.02), (-0.02, 0.84), (0.47, 0.40), (0.53, 0.40), (1.02, 0.84), (1.02, 1.02)],
                  warmGlass: Color(red: 0.72, green: 0.34, blue: 0.18), coldGlass: Color(red: 0.30, green: 0.36, blue: 0.49),
                  shanShuiDawn: RGBColor(r: 0.78, g: 0.32, b: 0.20), shanShuiDusk: RGBColor(r: 0.32, g: 0.24, b: 0.26)),
            // Iconic sunlit Fuji snow cap (left & center)
            .init(pts: [(0.43, 0.41), (0.47, 0.40), (0.53, 0.40), (0.57, 0.41), (0.64, 0.56), (0.56, 0.61), (0.49, 0.57), (0.41, 0.61), (0.35, 0.55)],
                  warmGlass: Color(red: 1.00, green: 0.93, blue: 0.74), coldGlass: Color(red: 0.74, green: 0.79, blue: 0.88),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.95, b: 0.85), shanShuiDusk: RGBColor(r: 0.92, g: 0.76, b: 0.44)),
            // Right sunlit golden slope
            .init(pts: [(0.53, 0.40), (0.57, 0.41), (0.74, 0.67), (1.02, 0.84), (1.02, 1.02), (0.55, 1.02), (0.49, 0.57)],
                  warmGlass: Color(red: 0.96, green: 0.64, blue: 0.26), coldGlass: Color(red: 0.48, green: 0.54, blue: 0.66),
                  shanShuiDawn: RGBColor(r: 0.95, g: 0.60, b: 0.26), shanShuiDusk: RGBColor(r: 0.66, g: 0.44, b: 0.24)),
            // Center warm highlight ridge
            .init(pts: [(0.47, 0.40), (0.53, 0.40), (0.58, 0.76), (0.66, 1.02), (0.38, 1.02), (0.44, 0.72)],
                  warmGlass: Color(red: 0.99, green: 0.78, blue: 0.36), coldGlass: Color(red: 0.56, green: 0.62, blue: 0.74),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.80, b: 0.42), shanShuiDusk: RGBColor(r: 0.82, g: 0.58, b: 0.28)),
            // Left deep scarlet/ochre slope
            .init(pts: [(-0.02, 0.84), (0.26, 0.67), (0.41, 0.61), (0.44, 0.78), (0.34, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.82, green: 0.42, blue: 0.18), coldGlass: Color(red: 0.38, green: 0.43, blue: 0.56),
                  shanShuiDawn: RGBColor(r: 0.80, g: 0.42, b: 0.22), shanShuiDusk: RGBColor(r: 0.40, g: 0.28, b: 0.24))
        ],
        ridgeLines: [
            [(0.47, 0.40), (0.44, 0.58), (0.34, 0.82)],
            [(0.53, 0.40), (0.58, 0.58), (0.72, 0.82)],
            [(0.35, 0.55), (0.41, 0.61), (0.49, 0.57), (0.56, 0.61), (0.64, 0.56)]
        ]
    )

    // 3. 珠穆朗玛峰 · Everest (Massive broad pyramidal massif with West Shoulder & South Col!)
    private static let everestProfile = PeakVectorProfile(
        peakTopRatio: 0.36,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.72), (0.10, 0.66), (0.20, 0.56), (0.30, 0.53),
            (0.41, 0.46), (0.51, 0.36), (0.59, 0.47), (0.68, 0.55), (0.77, 0.52),
            (0.87, 0.64), (1.02, 0.74), (1.02, 1.02)
        ],
        facets: [
            .init(pts: [(-0.02, 1.02), (-0.02, 0.72), (0.51, 0.36), (1.02, 0.74), (1.02, 1.02)],
                  warmGlass: Color(red: 0.68, green: 0.36, blue: 0.15), coldGlass: Color(red: 0.30, green: 0.35, blue: 0.47),
                  shanShuiDawn: RGBColor(r: 0.78, g: 0.38, b: 0.20), shanShuiDusk: RGBColor(r: 0.34, g: 0.24, b: 0.22)),
            // Broad dramatic West Shoulder
            .init(pts: [(0.10, 0.66), (0.20, 0.56), (0.30, 0.53), (0.41, 0.46), (0.45, 0.68), (0.22, 0.88), (-0.02, 0.92)],
                  warmGlass: Color(red: 0.90, green: 0.58, blue: 0.24), coldGlass: Color(red: 0.45, green: 0.51, blue: 0.63),
                  shanShuiDawn: RGBColor(r: 0.86, g: 0.60, b: 0.28), shanShuiDusk: RGBColor(r: 0.50, g: 0.36, b: 0.24)),
            // Blazing Everest Triangular Summit Pyramid
            .init(pts: [(0.51, 0.36), (0.59, 0.47), (0.65, 0.70), (0.46, 0.72), (0.41, 0.46)],
                  warmGlass: Color(red: 1.00, green: 0.89, blue: 0.52), coldGlass: Color(red: 0.66, green: 0.71, blue: 0.82),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.95, b: 0.82), shanShuiDusk: RGBColor(r: 0.95, g: 0.76, b: 0.40)),
            // Sunlit Kangshung / East Ridge
            .init(pts: [(0.59, 0.47), (0.68, 0.55), (0.77, 0.52), (0.87, 0.64), (0.78, 0.92), (0.56, 0.88)],
                  warmGlass: Color(red: 0.96, green: 0.68, blue: 0.29), coldGlass: Color(red: 0.50, green: 0.56, blue: 0.68),
                  shanShuiDawn: RGBColor(r: 0.94, g: 0.70, b: 0.38), shanShuiDusk: RGBColor(r: 0.64, g: 0.46, b: 0.26)),
            // Lower Glacial Buttress
            .init(pts: [(0.45, 0.68), (0.65, 0.70), (0.74, 1.02), (0.30, 1.02)],
                  warmGlass: Color(red: 0.98, green: 0.78, blue: 0.38), coldGlass: Color(red: 0.54, green: 0.60, blue: 0.72),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.82, b: 0.46), shanShuiDusk: RGBColor(r: 0.80, g: 0.58, b: 0.28))
        ],
        ridgeLines: [
            [(0.51, 0.36), (0.45, 0.62), (0.34, 0.86)],
            [(0.51, 0.36), (0.60, 0.58), (0.72, 0.86)],
            [(0.20, 0.56), (0.31, 0.68), (0.20, 0.86)]
        ]
    )

    // 4. 马特洪峰 · Matterhorn (Iconic razor-sharp curved alpine horn spire!)
    private static let matterhornProfile = PeakVectorProfile(
        peakTopRatio: 0.33,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.86), (0.14, 0.79), (0.28, 0.67), (0.38, 0.51),
            (0.45, 0.38), (0.52, 0.33), // Signature hooked apex leaning right!
            (0.57, 0.42), (0.62, 0.55), (0.72, 0.68), (0.85, 0.79), (1.02, 0.86), (1.02, 1.02)
        ],
        facets: [
            .init(pts: [(-0.02, 1.02), (-0.02, 0.86), (0.52, 0.33), (1.02, 0.86), (1.02, 1.02)],
                  warmGlass: Color(red: 0.70, green: 0.38, blue: 0.16), coldGlass: Color(red: 0.32, green: 0.37, blue: 0.49),
                  shanShuiDawn: RGBColor(r: 0.80, g: 0.40, b: 0.22), shanShuiDusk: RGBColor(r: 0.35, g: 0.24, b: 0.22)),
            // Iconic Sunlit East Face (blazing gold!)
            .init(pts: [(0.52, 0.33), (0.57, 0.42), (0.62, 0.55), (0.72, 0.68), (0.52, 0.84), (0.47, 0.56)],
                  warmGlass: Color(red: 1.00, green: 0.88, blue: 0.48), coldGlass: Color(red: 0.64, green: 0.69, blue: 0.81),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.95, b: 0.80), shanShuiDusk: RGBColor(r: 0.96, g: 0.76, b: 0.40)),
            // Iconic Steep Shadowed North Face (dramatic contrast split along Hörnli ridge!)
            .init(pts: [(0.52, 0.33), (0.47, 0.56), (0.42, 0.82), (0.20, 0.92), (0.28, 0.67), (0.38, 0.51), (0.45, 0.38)],
                  warmGlass: Color(red: 0.80, green: 0.45, blue: 0.19), coldGlass: Color(red: 0.38, green: 0.44, blue: 0.57),
                  shanShuiDawn: RGBColor(r: 0.78, g: 0.46, b: 0.24), shanShuiDusk: RGBColor(r: 0.42, g: 0.30, b: 0.26)),
            // Lower Illuminated Apron
            .init(pts: [(0.42, 0.82), (0.52, 0.84), (0.72, 0.68), (0.85, 0.79), (0.78, 1.02), (0.34, 1.02)],
                  warmGlass: Color(red: 0.96, green: 0.72, blue: 0.32), coldGlass: Color(red: 0.52, green: 0.58, blue: 0.70),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.76, b: 0.42), shanShuiDusk: RGBColor(r: 0.72, g: 0.52, b: 0.26))
        ],
        ridgeLines: [
            [(0.52, 0.33), (0.47, 0.56), (0.42, 0.82), (0.36, 0.94)], // Iconic Hörnli ridge!
            [(0.52, 0.33), (0.57, 0.45), (0.64, 0.64), (0.76, 0.86)],
            [(0.38, 0.51), (0.32, 0.68), (0.20, 0.86)]
        ]
    )

    // 5. 贡嘎雪山 · Minya Konka ("蜀山之王" — Towering sharp central glacial spire with dramatic twin shoulders!)
    private static let gonggaProfile = PeakVectorProfile(
        peakTopRatio: 0.35,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.74), (0.09, 0.62), (0.17, 0.67), (0.26, 0.52),
            (0.35, 0.58), (0.49, 0.35), // Towering Gongga Main Spire
            (0.61, 0.54), (0.70, 0.49), (0.79, 0.63), (0.89, 0.59), (1.02, 0.75), (1.02, 1.02)
        ],
        facets: [
            .init(pts: [(-0.02, 1.02), (-0.02, 0.74), (0.49, 0.35), (1.02, 0.75), (1.02, 1.02)],
                  warmGlass: Color(red: 0.72, green: 0.38, blue: 0.16), coldGlass: Color(red: 0.33, green: 0.39, blue: 0.51),
                  shanShuiDawn: RGBColor(r: 0.82, g: 0.42, b: 0.22), shanShuiDusk: RGBColor(r: 0.36, g: 0.25, b: 0.22)),
            .init(pts: [(0.49, 0.35), (0.61, 0.54), (0.58, 0.78), (0.44, 0.76), (0.42, 0.56)],
                  warmGlass: Color(red: 1.00, green: 0.90, blue: 0.54), coldGlass: Color(red: 0.66, green: 0.71, blue: 0.82),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.96, b: 0.84), shanShuiDusk: RGBColor(r: 0.96, g: 0.78, b: 0.42)),
            .init(pts: [(0.26, 0.52), (0.35, 0.58), (0.42, 0.56), (0.38, 0.82), (0.18, 0.84), (0.17, 0.67)],
                  warmGlass: Color(red: 0.94, green: 0.66, blue: 0.28), coldGlass: Color(red: 0.48, green: 0.54, blue: 0.66),
                  shanShuiDawn: RGBColor(r: 0.86, g: 0.64, b: 0.30), shanShuiDusk: RGBColor(r: 0.54, g: 0.38, b: 0.24)),
            .init(pts: [(0.70, 0.49), (0.79, 0.63), (0.89, 0.59), (0.94, 0.88), (0.64, 0.86), (0.61, 0.54)],
                  warmGlass: Color(red: 0.96, green: 0.64, blue: 0.26), coldGlass: Color(red: 0.46, green: 0.52, blue: 0.64),
                  shanShuiDawn: RGBColor(r: 0.95, g: 0.70, b: 0.40), shanShuiDusk: RGBColor(r: 0.62, g: 0.44, b: 0.26)),
            .init(pts: [(0.44, 0.76), (0.58, 0.78), (0.68, 1.02), (0.32, 1.02)],
                  warmGlass: Color(red: 0.99, green: 0.82, blue: 0.42), coldGlass: Color(red: 0.55, green: 0.61, blue: 0.73),
                  shanShuiDawn: RGBColor(r: 0.99, g: 0.84, b: 0.48), shanShuiDusk: RGBColor(r: 0.84, g: 0.60, b: 0.28))
        ],
        ridgeLines: [
            [(0.49, 0.35), (0.42, 0.56), (0.32, 0.82)],
            [(0.49, 0.35), (0.58, 0.56), (0.68, 0.84)],
            [(0.26, 0.52), (0.21, 0.70), (0.10, 0.86)],
            [(0.70, 0.49), (0.75, 0.70), (0.88, 0.86)]
        ]
    )

    // 6. 央迈勇 · 波拥措视角 (Mount Jambeyang — Authentic Boyongcuo silhouette: sharp snow pyramid + left twin peak + dark foreground ridge + calm mirror lake!)
    private static let yangmaiyongProfile = PeakVectorProfile(
        peakTopRatio: 0.32,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.42), (0.08, 0.44), (0.19, 0.45), (0.28, 0.45),
            (0.32, 0.44), (0.37, 0.47), (0.43, 0.46), (0.48, 0.40),
            (0.55, 0.32), // Authentic Jambeyang razor-sharp central snow pyramid apex
            (0.61, 0.39), (0.68, 0.46), (0.76, 0.49), (0.83, 0.53),
            (0.90, 0.51), (1.02, 0.49), (1.02, 1.02)
        ],
        facets: [
            // Base deep shadow silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.42), (0.32, 0.44), (0.55, 0.32), (0.76, 0.49), (1.02, 0.49), (1.02, 1.02)],
                  warmGlass: Color(red: 0.46, green: 0.36, blue: 0.42), coldGlass: Color(red: 0.24, green: 0.30, blue: 0.42),
                  shanShuiDawn: RGBColor(r: 0.72, g: 0.44, b: 0.34), shanShuiDusk: RGBColor(r: 0.28, g: 0.24, b: 0.32)),
            // Jambeyang left sunlit rose-gold snow pyramid face (iconic primary light face from Boyongcuo)
            .init(pts: [(0.55, 0.32), (0.46, 0.44), (0.38, 0.65), (0.56, 0.65)],
                  warmGlass: Color(red: 1.00, green: 0.86, blue: 0.72), coldGlass: Color(red: 0.70, green: 0.76, blue: 0.86),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.92, b: 0.84), shanShuiDusk: RGBColor(r: 0.94, g: 0.74, b: 0.62)),
            // Jambeyang right sculpted ice facet + stepped shoulder
            .init(pts: [(0.55, 0.32), (0.63, 0.42), (0.76, 0.49), (0.84, 0.65), (0.56, 0.65)],
                  warmGlass: Color(red: 0.92, green: 0.70, blue: 0.58), coldGlass: Color(red: 0.52, green: 0.60, blue: 0.74),
                  shanShuiDawn: RGBColor(r: 0.92, g: 0.72, b: 0.58), shanShuiDusk: RGBColor(r: 0.56, g: 0.46, b: 0.50)),
            // Secondary snow shoulder peeking on the left
            .init(pts: [(0.26, 0.47), (0.32, 0.44), (0.40, 0.49), (0.38, 0.60), (0.24, 0.60)],
                  warmGlass: Color(red: 0.94, green: 0.78, blue: 0.68), coldGlass: Color(red: 0.58, green: 0.66, blue: 0.78),
                  shanShuiDawn: RGBColor(r: 0.94, g: 0.80, b: 0.70), shanShuiDusk: RGBColor(r: 0.54, g: 0.46, b: 0.52)),
            // Foreground dark craggy left ridge cradling Jambeyang
            .init(pts: [(-0.02, 0.65), (-0.02, 0.42), (0.14, 0.45), (0.30, 0.49), (0.46, 0.55), (0.64, 0.65)],
                  warmGlass: Color(red: 0.22, green: 0.24, blue: 0.32), coldGlass: Color(red: 0.16, green: 0.20, blue: 0.29),
                  shanShuiDawn: RGBColor(r: 0.28, g: 0.26, b: 0.32), shanShuiDusk: RGBColor(r: 0.14, g: 0.16, b: 0.24)),
            // Foreground dark low right slope
            .init(pts: [(0.68, 0.65), (0.82, 0.54), (1.02, 0.49), (1.02, 0.65)],
                  warmGlass: Color(red: 0.20, green: 0.22, blue: 0.30), coldGlass: Color(red: 0.15, green: 0.19, blue: 0.28),
                  shanShuiDawn: RGBColor(r: 0.26, g: 0.24, b: 0.30), shanShuiDusk: RGBColor(r: 0.13, g: 0.15, b: 0.22)),
            // Boyongcuo (波拥措) serene twilight steel-blue mirror lake (bottom 35%)
            .init(pts: [(-0.02, 0.65), (1.02, 0.65), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.14, green: 0.21, blue: 0.32), coldGlass: Color(red: 0.10, green: 0.16, blue: 0.26),
                  shanShuiDawn: RGBColor(r: 0.16, g: 0.24, b: 0.34), shanShuiDusk: RGBColor(r: 0.09, g: 0.13, b: 0.22)),
            // Soft inverted rose-gold pyramid reflection of Jambeyang in Boyongcuo lake!
            .init(pts: [(0.40, 0.65), (0.76, 0.65), (0.55, 0.94)],
                  warmGlass: Color(red: 0.78, green: 0.60, blue: 0.54), coldGlass: Color(red: 0.36, green: 0.44, blue: 0.58),
                  shanShuiDawn: RGBColor(r: 0.76, g: 0.58, b: 0.50), shanShuiDusk: RGBColor(r: 0.42, g: 0.36, b: 0.44))
        ],
        ridgeLines: [
            [(0.55, 0.32), (0.56, 0.65)], // Central vertical ice arête of Jambeyang
            [(0.55, 0.32), (0.46, 0.44), (0.39, 0.56)],
            [(0.55, 0.32), (0.63, 0.42), (0.76, 0.49)],
            [(-0.02, 0.42), (0.30, 0.49), (0.64, 0.65)], // Left craggy foreground ridge
            [(0.02, 0.65), (0.98, 0.65)]                 // Boyongcuo shoreline mirror line
        ]
    )

    // 7. 国王峰 · 普拉喜琼 (King's Peak / Phola Kyung 6530m — Pure equilateral pyramid + front-left twin snow tooth + sweeping Qulonggamu glacier, pink-gold alpenglow!)
    private static let kingspeakProfile = PeakVectorProfile(
        peakTopRatio: 0.326,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.574), (0.04, 0.582), (0.08, 0.576), (0.14, 0.598),
            (0.21, 0.583), (0.27, 0.551), (0.34, 0.483), (0.42, 0.398),
            (0.496, 0.326), // Authentic King's Peak sharp equilateral pyramid apex
            (0.57, 0.396), (0.65, 0.483), (0.73, 0.547), (0.80, 0.585),
            (0.86, 0.607), (0.92, 0.592), (1.02, 0.582), (1.02, 1.02)
        ],
        facets: [
            // Base twilight periwinkle-indigo shadow silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.574), (0.21, 0.583), (0.496, 0.326), (0.86, 0.607), (1.02, 0.582), (1.02, 1.02)],
                  warmGlass: Color(red: 0.44, green: 0.36, blue: 0.54), coldGlass: Color(red: 0.24, green: 0.30, blue: 0.46),
                  shanShuiDawn: RGBColor(r: 0.68, g: 0.48, b: 0.56), shanShuiDusk: RGBColor(r: 0.28, g: 0.24, b: 0.38)),
            // 1. Blazing coral-gold alpenglow left summit crest & granite ridge (日照金山)
            .init(pts: [(0.496, 0.326), (0.42, 0.398), (0.34, 0.483), (0.27, 0.551), (0.28, 0.66), (0.405, 0.465), (0.465, 0.47)],
                  warmGlass: Color(red: 1.00, green: 0.78, blue: 0.48), coldGlass: Color(red: 0.64, green: 0.72, blue: 0.88),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.84, b: 0.56), shanShuiDusk: RGBColor(r: 0.94, g: 0.66, b: 0.46)),
            // 2. Striated rose-coral-gold right face of the pyramid
            .init(pts: [(0.496, 0.326), (0.57, 0.396), (0.65, 0.483), (0.73, 0.547), (0.80, 0.585), (0.66, 0.64), (0.465, 0.47)],
                  warmGlass: Color(red: 0.98, green: 0.72, blue: 0.68), coldGlass: Color(red: 0.54, green: 0.62, blue: 0.78),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.74, b: 0.68), shanShuiDusk: RGBColor(r: 0.64, g: 0.46, b: 0.56)),
            // 3. Signature front-left sharp snow-tooth ridge & blush-pink snow face (国王峰粉调雪坡)
            .init(pts: [(0.405, 0.465), (0.455, 0.52), (0.58, 0.68), (0.38, 0.68), (0.31, 0.63)],
                  warmGlass: Color(red: 1.00, green: 0.80, blue: 0.84), coldGlass: Color(red: 0.70, green: 0.76, blue: 0.90),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.84, b: 0.86), shanShuiDusk: RGBColor(r: 0.88, g: 0.66, b: 0.76)),
            // 4. Gentle sunlit blush-pink snow swell on far left saddle
            .init(pts: [(-0.02, 0.574), (0.08, 0.576), (0.14, 0.598), (0.27, 0.551), (0.24, 0.63), (-0.02, 0.63)],
                  warmGlass: Color(red: 0.98, green: 0.78, blue: 0.80), coldGlass: Color(red: 0.58, green: 0.66, blue: 0.82),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.82, b: 0.82), shanShuiDusk: RGBColor(r: 0.66, g: 0.54, b: 0.66)),
            // 5. Sweeping rose-blush & periwinkle upper Qulonggamu snow plateau (曲龙嘎木粉调雪原)
            .init(pts: [(-0.02, 0.62), (0.34, 0.63), (0.64, 0.65), (0.90, 0.64), (1.02, 0.63), (1.02, 0.82), (-0.02, 0.82)],
                  warmGlass: Color(red: 0.94, green: 0.76, blue: 0.84), coldGlass: Color(red: 0.58, green: 0.66, blue: 0.84),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.78, b: 0.84), shanShuiDusk: RGBColor(r: 0.70, g: 0.56, b: 0.70)),
            // 6. Lower twilight crevassed alpine steel-blue glacier tongue
            .init(pts: [(-0.02, 0.80), (0.48, 0.79), (1.02, 0.80), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.54, green: 0.60, blue: 0.78), coldGlass: Color(red: 0.34, green: 0.42, blue: 0.60),
                  shanShuiDawn: RGBColor(r: 0.58, g: 0.62, b: 0.80), shanShuiDusk: RGBColor(r: 0.28, g: 0.34, b: 0.52)),
            // 7. Low sunlit warm-ochre rock saddle framing the right horizon
            .init(pts: [(0.80, 0.585), (0.86, 0.607), (0.92, 0.592), (1.02, 0.582), (1.02, 0.66), (0.82, 0.65)],
                  warmGlass: Color(red: 0.84, green: 0.60, blue: 0.56), coldGlass: Color(red: 0.40, green: 0.46, blue: 0.60),
                  shanShuiDawn: RGBColor(r: 0.84, g: 0.62, b: 0.58), shanShuiDusk: RGBColor(r: 0.42, g: 0.34, b: 0.44))
        ],
        ridgeLines: [
            [(0.496, 0.326), (0.465, 0.47), (0.58, 0.66)],  // Main pyramid spine
            [(0.405, 0.465), (0.37, 0.57), (0.45, 0.68)],   // Iconic front-left sharp snow-tooth ridge
            [(0.496, 0.326), (0.57, 0.43), (0.70, 0.61)],   // Striated right granite-snow ridge
            [(0.06, 0.66), (0.42, 0.73), (0.74, 0.88)]      // Sweeping Qulonggamu glacier flow curve
        ]
    )
}
