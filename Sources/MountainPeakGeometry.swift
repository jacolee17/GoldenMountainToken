import SwiftUI
import AppKit

// MARK: - Handcrafted Architectural Vector Profiles for All 8 Famous World Peaks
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
        case .kulagangri:  return kulagangriProfile
        }
    }

    // 1. 梅里雪山 · 卡瓦格博 (Kawagarbo 6740m — Authentic Feilaisi silhouette: sweeping convex left snow shoulder, stepped fluted east face, twin right snow ridges & cool valley mist!)
    private static let meiliProfile = PeakVectorProfile(
        peakTopRatio: 0.29,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.48), (0.06, 0.49), (0.12, 0.46), (0.18, 0.44),
            (0.25, 0.42), (0.32, 0.40), (0.39, 0.36), (0.45, 0.325),
            (0.50, 0.288), // Authentic prominent Kawagarbo stepped summit crown
            (0.55, 0.334), (0.62, 0.40), (0.70, 0.43), (0.78, 0.465),
            (0.85, 0.45), (0.92, 0.448), (1.02, 0.47), (1.02, 1.02)
        ],
        facets: [
            // Base deep warm-bronze silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.48), (0.32, 0.40), (0.50, 0.288), (0.70, 0.43), (0.92, 0.448), (1.02, 0.47), (1.02, 1.02)],
                  warmGlass: Color(red: 0.54, green: 0.31, blue: 0.16), coldGlass: Color(red: 0.27, green: 0.33, blue: 0.45),
                  shanShuiDawn: RGBColor(r: 0.78, g: 0.40, b: 0.22), shanShuiDusk: RGBColor(r: 0.32, g: 0.24, b: 0.22)),
            // Broad sweeping smooth convex left snow shoulder (blazing sunrise gold)
            .init(pts: [(-0.02, 0.48), (0.18, 0.44), (0.32, 0.40), (0.41, 0.62), (0.22, 0.70), (-0.02, 0.63)],
                  warmGlass: Color(red: 1.00, green: 0.82, blue: 0.44), coldGlass: Color(red: 0.60, green: 0.66, blue: 0.78),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.76, b: 0.40), shanShuiDusk: RGBColor(r: 0.62, g: 0.46, b: 0.26)),
            // Kawagarbo deeply fluted central east wall (brightest 24K molten gold!)
            .init(pts: [(0.50, 0.288), (0.55, 0.334), (0.62, 0.40), (0.66, 0.67), (0.45, 0.70), (0.32, 0.40), (0.45, 0.325)],
                  warmGlass: Color(red: 1.00, green: 0.88, blue: 0.50), coldGlass: Color(red: 0.68, green: 0.74, blue: 0.85),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.95, b: 0.82), shanShuiDusk: RGBColor(r: 0.95, g: 0.76, b: 0.40)),
            // Sculpted fluted rock-and-ice shadow rib descending the east face
            .init(pts: [(0.44, 0.335), (0.49, 0.52), (0.56, 0.68), (0.46, 0.68), (0.38, 0.46)],
                  warmGlass: Color(red: 0.80, green: 0.46, blue: 0.20), coldGlass: Color(red: 0.40, green: 0.46, blue: 0.58),
                  shanShuiDawn: RGBColor(r: 0.82, g: 0.42, b: 0.22), shanShuiDusk: RGBColor(r: 0.38, g: 0.27, b: 0.24)),
            // Right descending twin snowy saddle ridge (warm golden-amber)
            .init(pts: [(0.62, 0.40), (0.70, 0.43), (0.78, 0.465), (0.92, 0.448), (1.02, 0.47), (1.02, 0.68), (0.64, 0.69)],
                  warmGlass: Color(red: 0.95, green: 0.66, blue: 0.28), coldGlass: Color(red: 0.50, green: 0.56, blue: 0.68),
                  shanShuiDawn: RGBColor(r: 0.94, g: 0.70, b: 0.38), shanShuiDusk: RGBColor(r: 0.64, g: 0.46, b: 0.26)),
            // Mingyong Glacier bowl & dark forested Lancang valley flanks
            .init(pts: [(-0.02, 0.66), (0.24, 0.65), (0.52, 0.72), (0.80, 0.66), (1.02, 0.70), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.24, green: 0.28, blue: 0.38), coldGlass: Color(red: 0.18, green: 0.22, blue: 0.32),
                  shanShuiDawn: RGBColor(r: 0.30, g: 0.34, b: 0.44), shanShuiDusk: RGBColor(r: 0.16, g: 0.19, b: 0.28)),
            // Cool pre-dawn silver-slate Lancang valley mist band (zero artificial orange!)
            .init(pts: [(-0.02, 0.83), (0.30, 0.81), (0.65, 0.84), (1.02, 0.80), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.48, green: 0.54, blue: 0.64), coldGlass: Color(red: 0.36, green: 0.42, blue: 0.54),
                  shanShuiDawn: RGBColor(r: 0.64, g: 0.70, b: 0.78), shanShuiDusk: RGBColor(r: 0.26, g: 0.31, b: 0.42))
        ],
        ridgeLines: [
            [(0.50, 0.288), (0.55, 0.48), (0.62, 0.67)],
            [(0.45, 0.325), (0.50, 0.52), (0.56, 0.69)],
            [(0.39, 0.36), (0.43, 0.54), (0.48, 0.69)],
            [(0.25, 0.42), (0.28, 0.56), (0.35, 0.68)],
            [(0.85, 0.45), (0.78, 0.59), (0.70, 0.70)]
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

    // 5. 贡嘎雪山 · 二层山东坡 ("蜀山之王" 7556m — Authentic Ercengshan East Face broad imperial crown, left shoulder step, Hailuogou Great Icefall & cool twilight gorge mist!)
    private static let gonggaProfile = PeakVectorProfile(
        peakTopRatio: 0.285,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.39), (0.04, 0.40), (0.10, 0.44), (0.18, 0.446),
            (0.25, 0.434), (0.32, 0.387), (0.39, 0.316), (0.44, 0.310),
            (0.50, 0.283), // Authentic broad imperial Gongga East Face crown (dead-centered)
            (0.55, 0.305), (0.62, 0.354), (0.70, 0.396), (0.78, 0.454),
            (0.84, 0.482), (0.91, 0.520), (0.96, 0.524), (1.02, 0.505), (1.02, 1.02)
        ],
        facets: [
            // Base deep canyon silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.39), (0.25, 0.434), (0.50, 0.283), (0.78, 0.454), (1.02, 0.505), (1.02, 1.02)],
                  warmGlass: Color(red: 0.50, green: 0.29, blue: 0.16), coldGlass: Color(red: 0.26, green: 0.32, blue: 0.44),
                  shanShuiDawn: RGBColor(r: 0.76, g: 0.38, b: 0.20), shanShuiDusk: RGBColor(r: 0.30, g: 0.23, b: 0.22)),
            // Left golden sunlit snow saddle & upper flank
            .init(pts: [(-0.02, 0.39), (0.18, 0.446), (0.25, 0.434), (0.30, 0.67), (-0.02, 0.66)],
                  warmGlass: Color(red: 0.98, green: 0.80, blue: 0.44), coldGlass: Color(red: 0.58, green: 0.64, blue: 0.76),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.76, b: 0.42), shanShuiDusk: RGBColor(r: 0.60, g: 0.44, b: 0.26)),
            // Monumental Gongga East Face broad imperial snow throne (blazing 24K molten gold!)
            .init(pts: [(0.50, 0.283), (0.44, 0.310), (0.39, 0.316), (0.25, 0.434), (0.24, 0.70), (0.68, 0.70), (0.78, 0.454), (0.62, 0.354), (0.55, 0.305)],
                  warmGlass: Color(red: 1.00, green: 0.88, blue: 0.52), coldGlass: Color(red: 0.70, green: 0.76, blue: 0.87),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.96, b: 0.84), shanShuiDusk: RGBColor(r: 0.96, g: 0.78, b: 0.42)),
            // Central sculpted sunlit snow crest descending the East Face
            .init(pts: [(0.50, 0.283), (0.55, 0.305), (0.64, 0.68), (0.45, 0.68)],
                  warmGlass: Color(red: 1.00, green: 0.93, blue: 0.64), coldGlass: Color(red: 0.76, green: 0.82, blue: 0.92),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.97, b: 0.88), shanShuiDusk: RGBColor(r: 0.98, g: 0.82, b: 0.48)),
            // Cascading 1,080m Hailuogou Great Icefall pouring down the center!
            .init(pts: [(0.28, 0.69), (0.64, 0.69), (0.60, 0.88), (0.31, 0.89)],
                  warmGlass: Color(red: 0.96, green: 0.68, blue: 0.32), coldGlass: Color(red: 0.56, green: 0.64, blue: 0.76),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.74, b: 0.44), shanShuiDusk: RGBColor(r: 0.72, g: 0.54, b: 0.30)),
            // Left & right dramatic framing canyon spurs
            .init(pts: [(-0.02, 0.62), (0.14, 0.63), (0.34, 0.76), (0.32, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.68, green: 0.40, blue: 0.22), coldGlass: Color(red: 0.24, green: 0.29, blue: 0.40),
                  shanShuiDawn: RGBColor(r: 0.66, g: 0.40, b: 0.26), shanShuiDusk: RGBColor(r: 0.22, g: 0.20, b: 0.26)),
            .init(pts: [(0.78, 0.454), (0.91, 0.520), (1.02, 0.505), (1.02, 1.02), (0.58, 1.02), (0.60, 0.76)],
                  warmGlass: Color(red: 0.76, green: 0.46, blue: 0.24), coldGlass: Color(red: 0.26, green: 0.31, blue: 0.42),
                  shanShuiDawn: RGBColor(r: 0.74, g: 0.44, b: 0.26), shanShuiDusk: RGBColor(r: 0.24, g: 0.22, b: 0.28)),
            // Cool pre-dawn silver-slate canyon fog across lower gorge (zero artificial orange!)
            .init(pts: [(-0.02, 0.85), (0.32, 0.88), (0.66, 0.87), (1.02, 0.84), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.46, green: 0.52, blue: 0.63), coldGlass: Color(red: 0.34, green: 0.40, blue: 0.52),
                  shanShuiDawn: RGBColor(r: 0.62, g: 0.68, b: 0.77), shanShuiDusk: RGBColor(r: 0.24, g: 0.29, b: 0.40))
        ],
        ridgeLines: [
            [(0.50, 0.283), (0.46, 0.48), (0.45, 0.69)],
            [(0.39, 0.316), (0.34, 0.50), (0.32, 0.69)],
            [(0.55, 0.305), (0.62, 0.50), (0.64, 0.69)],
            [(0.14, 0.63), (0.26, 0.71), (0.34, 0.79)],
            [(0.96, 0.524), (0.78, 0.66), (0.60, 0.76)]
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
                  warmGlass: Color(red: 0.48, green: 0.36, blue: 0.38), coldGlass: Color(red: 0.24, green: 0.30, blue: 0.42),
                  shanShuiDawn: RGBColor(r: 0.74, g: 0.44, b: 0.32), shanShuiDusk: RGBColor(r: 0.28, g: 0.24, b: 0.32)),
            // Jambeyang left sunlit warm apricot-gold snow pyramid face (hue-locked subtle sunrise gold!)
            .init(pts: [(0.55, 0.32), (0.46, 0.44), (0.38, 0.65), (0.56, 0.65)],
                  warmGlass: Color(red: 1.00, green: 0.82, blue: 0.60), coldGlass: Color(red: 0.70, green: 0.76, blue: 0.86),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.88, b: 0.70), shanShuiDusk: RGBColor(r: 0.94, g: 0.72, b: 0.54)),
            // Jambeyang right sculpted ice facet + stepped shoulder
            .init(pts: [(0.55, 0.32), (0.63, 0.42), (0.76, 0.49), (0.84, 0.65), (0.56, 0.65)],
                  warmGlass: Color(red: 0.91, green: 0.68, blue: 0.50), coldGlass: Color(red: 0.52, green: 0.60, blue: 0.74),
                  shanShuiDawn: RGBColor(r: 0.92, g: 0.70, b: 0.52), shanShuiDusk: RGBColor(r: 0.56, g: 0.45, b: 0.46)),
            // Secondary snow shoulder peeking on the left
            .init(pts: [(0.26, 0.47), (0.32, 0.44), (0.40, 0.49), (0.38, 0.60), (0.24, 0.60)],
                  warmGlass: Color(red: 0.95, green: 0.76, blue: 0.58), coldGlass: Color(red: 0.58, green: 0.66, blue: 0.78),
                  shanShuiDawn: RGBColor(r: 0.94, g: 0.78, b: 0.62), shanShuiDusk: RGBColor(r: 0.54, g: 0.45, b: 0.48)),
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
            // Hue-locked warm apricot-gold pyramid reflection of Jambeyang in Boyongcuo lake!
            .init(pts: [(0.40, 0.65), (0.76, 0.65), (0.55, 0.94)],
                  warmGlass: Color(red: 0.82, green: 0.62, blue: 0.48), coldGlass: Color(red: 0.36, green: 0.44, blue: 0.58),
                  shanShuiDawn: RGBColor(r: 0.82, g: 0.62, b: 0.46), shanShuiDusk: RGBColor(r: 0.42, g: 0.36, b: 0.42))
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

    // 8. 库拉岗日 · 普莫雍措北岸南望 (Kula Kangri 7538m — Authentic Pumo Yumco 5-Peak Snow Wall: Karjiang II 7216m + Karjiang I 7221m + V-Gap + Kula Kangri East Prow 7381m + Central 7418m + Main Fortress 7538m + Pumo Yumco Sacred Lake!)
    private static let kulagangriProfile = PeakVectorProfile(
        peakTopRatio: 0.328,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.503), (0.04, 0.479), (0.09, 0.441), (0.14, 0.405),
            (0.175, 0.392), // Karjiang II (7216m)
            (0.225, 0.412),
            (0.285, 0.369), // Karjiang I (7221m sharp needle pyramid)
            (0.34, 0.417), (0.39, 0.462), (0.425, 0.460), // Iconic V-shaped glacial valley gap
            (0.465, 0.394),
            (0.505, 0.362), // Kula Kangri East / III (7381m sheer vertical-left snow prow)
            (0.555, 0.374), (0.61, 0.386),
            (0.685, 0.346), // Kula Kangri Central / II (7418m broad snowy saddle)
            (0.75, 0.358),
            (0.826, 0.329), // Kula Kangri Main / I (7538m monumental fortress crown)
            (0.89, 0.360), (0.95, 0.402), (1.02, 0.420), (1.02, 1.02)
        ],
        facets: [
            // Base deep alpine twilight shadow silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.503), (0.175, 0.392), (0.285, 0.369), (0.425, 0.460), (0.505, 0.362), (0.685, 0.346), (0.826, 0.329), (1.02, 0.420), (1.02, 1.02)],
                  warmGlass: Color(red: 0.44, green: 0.34, blue: 0.32), coldGlass: Color(red: 0.22, green: 0.29, blue: 0.42),
                  shanShuiDawn: RGBColor(r: 0.68, g: 0.44, b: 0.28), shanShuiDusk: RGBColor(r: 0.25, g: 0.23, b: 0.30)),
            // idx 0: Karjiang II & I east-lit golden alpine twin peaks (left)
            .init(pts: [(0.02, 0.50), (0.14, 0.405), (0.175, 0.392), (0.225, 0.412), (0.285, 0.369), (0.37, 0.48), (0.41, 0.53), (0.04, 0.54)],
                  warmGlass: Color(red: 1.00, green: 0.84, blue: 0.52), coldGlass: Color(red: 0.64, green: 0.72, blue: 0.84),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.84, b: 0.56), shanShuiDusk: RGBColor(r: 0.86, g: 0.66, b: 0.40)),
            // idx 1: Kula Kangri East Peak (7381m) iconic sheer-left snow prow (blazing champagne platinum gold!)
            .init(pts: [(0.425, 0.460), (0.465, 0.394), (0.505, 0.362), (0.555, 0.374), (0.61, 0.386), (0.59, 0.50), (0.43, 0.52)],
                  warmGlass: Color(red: 1.00, green: 0.88, blue: 0.58), coldGlass: Color(red: 0.70, green: 0.77, blue: 0.88),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.92, b: 0.68), shanShuiDusk: RGBColor(r: 0.94, g: 0.74, b: 0.46)),
            // idx 2: Kula Kangri Central (7418m) & Main Peak (7538m) monumental east-lit fortress crown
            .init(pts: [(0.61, 0.386), (0.685, 0.346), (0.75, 0.358), (0.826, 0.329), (0.89, 0.360), (0.95, 0.402), (1.02, 0.420), (1.02, 0.51), (0.59, 0.50)],
                  warmGlass: Color(red: 1.00, green: 0.86, blue: 0.54), coldGlass: Color(red: 0.68, green: 0.75, blue: 0.86),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.90, b: 0.64), shanShuiDusk: RGBColor(r: 0.92, g: 0.72, b: 0.44)),
            // idx 3: Cool slate-blue shadowed glacier facets carving Karjiang & Main Peak 3D relief
            .init(pts: [(0.19, 0.42), (0.285, 0.369), (0.31, 0.50), (0.20, 0.52)],
                  warmGlass: Color(red: 0.68, green: 0.56, blue: 0.52), coldGlass: Color(red: 0.42, green: 0.50, blue: 0.64),
                  shanShuiDawn: RGBColor(r: 0.70, g: 0.58, b: 0.54), shanShuiDusk: RGBColor(r: 0.38, g: 0.42, b: 0.54)),
            // idx 4: Dark pre-dawn Tibetan plateau foothills & far-left rocky shoreline promontory (zero orange bleed)
            .init(pts: [(-0.02, 0.654), (-0.02, 0.52), (0.17, 0.55), (0.38, 0.54), (0.62, 0.44), (0.86, 0.49), (1.02, 0.52), (1.02, 0.654)],
                  warmGlass: Color(red: 0.21, green: 0.22, blue: 0.30), coldGlass: Color(red: 0.16, green: 0.19, blue: 0.28),
                  shanShuiDawn: RGBColor(r: 0.26, g: 0.25, b: 0.32), shanShuiDusk: RGBColor(r: 0.14, g: 0.16, b: 0.24)),
            // idx 5: Pumo Yumco (普莫雍措) deep sapphire-cobalt alpine lake (bottom 35%)
            .init(pts: [(-0.02, 0.654), (1.02, 0.654), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.10, green: 0.21, blue: 0.38), coldGlass: Color(red: 0.08, green: 0.16, blue: 0.30),
                  shanShuiDawn: RGBColor(r: 0.12, g: 0.24, b: 0.42), shanShuiDusk: RGBColor(r: 0.07, g: 0.13, b: 0.24)),
            // idx 6: Rippled warm golden five-peak reflection shimmer across Pumo Yumco lake!
            .init(pts: [(0.08, 0.67), (0.94, 0.67), (0.84, 0.93), (0.50, 0.91), (0.24, 0.90)],
                  warmGlass: Color(red: 0.88, green: 0.66, blue: 0.44), coldGlass: Color(red: 0.30, green: 0.42, blue: 0.62),
                  shanShuiDawn: RGBColor(r: 0.88, g: 0.68, b: 0.44), shanShuiDusk: RGBColor(r: 0.38, g: 0.36, b: 0.48))
        ],
        ridgeLines: [
            [(0.285, 0.369), (0.31, 0.46), (0.37, 0.53)],  // Karjiang I sharp pyramid spine
            [(0.505, 0.362), (0.47, 0.44), (0.45, 0.51)],  // Kula Kangri East sheer snow prow edge
            [(0.826, 0.329), (0.78, 0.42), (0.75, 0.49)],  // Kula Kangri Main 7538m east glacier arête
            [(0.22, 0.56), (0.62, 0.44), (0.98, 0.51)],    // Plateau foothill ridge crest
            [(0.02, 0.654), (0.98, 0.654)]                 // Pumo Yumco lakeshore horizon line
        ]
    )
}
