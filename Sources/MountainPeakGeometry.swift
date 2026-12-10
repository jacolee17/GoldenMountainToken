import SwiftUI
import AppKit

// MARK: - Handcrafted Architectural Vector Profiles for All 11 Famous World Peaks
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

    /// Open mountain skyline points excluding bottom-left/bottom-right polygon closure vertices.
    func skylinePoints(in size: CGSize) -> [CGPoint] {
        guard silhouette.count >= 4 else { return [] }
        return silhouette[1..<(silhouette.count - 1)].map {
            CGPoint(x: $0.0 * size.width, y: $0.1 * size.height)
        }
    }

    /// Open skyline ridge path (left-to-right contour only, zero bottom/side polygon edges).
    func skylinePath(in size: CGSize) -> Path {
        let pts = skylinePoints(in: size)
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: first)
        for pt in pts.dropFirst() {
            p.addLine(to: pt)
        }
        return p
    }

    /// Samples the normalized skyline y-coordinate (0 = top, 1 = bottom) of this peak at normalized `xRatio`.
    func ridgeY(atX xRatio: Double) -> Double {
        guard silhouette.count >= 4 else { return peakTopRatio }
        let ridge = silhouette[1..<(silhouette.count - 1)]
        guard let first = ridge.first, let last = ridge.last else { return peakTopRatio }
        if xRatio <= first.0 { return first.1 }
        if xRatio >= last.0 { return last.1 }
        var prev = first
        for pt in ridge.dropFirst() {
            if xRatio <= pt.0 {
                let span = max(1e-6, pt.0 - prev.0)
                let t = (xRatio - prev.0) / span
                return prev.1 + (pt.1 - prev.1) * t
            }
            prev = pt
        }
        return last.1
    }

    /// Returns the highest (smallest y) skyline point across horizontal span `[x0, x1]`.
    func minRidgeY(fromX x0: Double, toX x1: Double) -> Double {
        let lo = min(x0, x1)
        let hi = max(x0, x1)
        var best = 1.0
        for i in 0...8 {
            let x = lo + (hi - lo) * (Double(i) / 8.0)
            best = min(best, ridgeY(atX: x))
        }
        return best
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
        case .chomolonzo:  return chomolonzoProfile
        case .cuoxuerenma: return cuoxuerenmaProfile
        case .zhudongco:   return zhudongcoProfile
        case .genyen:      return genyenProfile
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

    // 8. 珠穆朗卓峰 · 措学仁玛镜湖 (Chomo Lonzo 7804m — Tsho Shurima SW Mirror Lake: South 7804m + Central 7565m + North 7200m + Obsidian Moraine Shore + Symmetric Diamond Reflection!)
    private static let chomolonzoProfile = PeakVectorProfile(
        peakTopRatio: 0.320,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.393), (0.04, 0.414), (0.086, 0.396), (0.13, 0.421),
            (0.19, 0.440), (0.27, 0.424), (0.34, 0.378),
            (0.410, 0.332), // Chomo Lonzo South Main Peak (7804m)
            (0.453, 0.341),
            (0.493, 0.323), // Chomo Lonzo Central Sharp Crown (7565m)
            (0.545, 0.353),
            (0.594, 0.346), // Chomo Lonzo North Fluted Snow Peak (7200m)
            (0.66, 0.395), (0.72, 0.423), (0.77, 0.464), (0.831, 0.462),
            (0.88, 0.483), (0.922, 0.464), (1.02, 0.454), (1.02, 1.02)
        ],
        facets: [
            // Base deep pre-dawn slate silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.393), (0.086, 0.396), (0.27, 0.424), (0.410, 0.332), (0.493, 0.323), (0.594, 0.346), (0.77, 0.464), (1.02, 0.454), (1.02, 1.02)],
                  warmGlass: Color(red: 0.40, green: 0.32, blue: 0.32), coldGlass: Color(red: 0.21, green: 0.28, blue: 0.41),
                  shanShuiDawn: RGBColor(r: 0.64, g: 0.42, b: 0.28), shanShuiDusk: RGBColor(r: 0.24, g: 0.22, b: 0.30)),
            // idx 0: Left flanking snow-rock spur & shadowed lower apron
            .init(pts: [(-0.02, 0.393), (0.086, 0.396), (0.19, 0.440), (0.27, 0.424), (0.31, 0.515), (-0.02, 0.525)],
                  warmGlass: Color(red: 0.72, green: 0.60, blue: 0.54), coldGlass: Color(red: 0.46, green: 0.54, blue: 0.68),
                  shanShuiDawn: RGBColor(r: 0.76, g: 0.64, b: 0.56), shanShuiDusk: RGBColor(r: 0.40, g: 0.46, b: 0.58)),
            // idx 1: South Main Peak (7804m) & Central Peak (7565m) radiant 24K golden-amber sunlit crown
            .init(pts: [(0.27, 0.424), (0.34, 0.378), (0.410, 0.332), (0.453, 0.341), (0.493, 0.323), (0.51, 0.515), (0.28, 0.515)],
                  warmGlass: Color(red: 1.00, green: 0.85, blue: 0.50), coldGlass: Color(red: 0.68, green: 0.76, blue: 0.88),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.90, b: 0.62), shanShuiDusk: RGBColor(r: 0.92, g: 0.70, b: 0.40)),
            // idx 2: North Peak (7200m) fluted east wall & right golden ridge crest
            .init(pts: [(0.493, 0.323), (0.545, 0.353), (0.594, 0.346), (0.66, 0.395), (0.77, 0.464), (1.02, 0.454), (1.02, 0.510), (0.51, 0.515)],
                  warmGlass: Color(red: 1.00, green: 0.80, blue: 0.44), coldGlass: Color(red: 0.64, green: 0.72, blue: 0.85),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.84, b: 0.52), shanShuiDusk: RGBColor(r: 0.86, g: 0.64, b: 0.36)),
            // idx 3: Sculpted central granite buttress shadow carving 3D alpine relief
            .init(pts: [(0.410, 0.332), (0.493, 0.323), (0.505, 0.44), (0.44, 0.515), (0.38, 0.515)],
                  warmGlass: Color(red: 0.62, green: 0.48, blue: 0.44), coldGlass: Color(red: 0.38, green: 0.46, blue: 0.60),
                  shanShuiDawn: RGBColor(r: 0.64, g: 0.52, b: 0.48), shanShuiDusk: RGBColor(r: 0.34, g: 0.38, b: 0.50)),
            // idx 4: Dark unlit obsidian glacial moraine shoreline bar (y = 0.515 ~ 0.598)
            .init(pts: [(-0.02, 0.598), (-0.02, 0.525), (0.35, 0.512), (0.72, 0.508), (1.02, 0.495), (1.02, 0.598)],
                  warmGlass: Color(red: 0.16, green: 0.17, blue: 0.23), coldGlass: Color(red: 0.12, green: 0.15, blue: 0.22),
                  shanShuiDawn: RGBColor(r: 0.20, g: 0.20, b: 0.26), shanShuiDusk: RGBColor(r: 0.11, g: 0.13, b: 0.20)),
            // idx 5: Tsho Shurima glass-calm deep cobalt-indigo mirror tarn (y = 0.598 ~ 1.02)
            .init(pts: [(-0.02, 0.598), (1.02, 0.598), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.08, green: 0.18, blue: 0.34), coldGlass: Color(red: 0.06, green: 0.14, blue: 0.28),
                  shanShuiDawn: RGBColor(r: 0.10, g: 0.22, b: 0.40), shanShuiDusk: RGBColor(r: 0.06, g: 0.12, b: 0.24)),
            // idx 6: Symmetric golden diamond reflection of Chomo Lonzo three peaks in mirror lake!
            .init(pts: [(0.24, 0.625), (0.76, 0.625), (0.594, 0.778), (0.493, 0.802), (0.410, 0.790)],
                  warmGlass: Color(red: 0.92, green: 0.68, blue: 0.38), coldGlass: Color(red: 0.28, green: 0.40, blue: 0.60),
                  shanShuiDawn: RGBColor(r: 0.90, g: 0.68, b: 0.40), shanShuiDusk: RGBColor(r: 0.36, g: 0.34, b: 0.46))
        ],
        ridgeLines: [
            [(0.410, 0.332), (0.39, 0.43), (0.36, 0.51)],   // South Main Peak 7804m west buttress
            [(0.493, 0.323), (0.505, 0.42), (0.515, 0.51)], // Central Peak 7565m sharp rocky spine
            [(0.594, 0.346), (0.64, 0.44), (0.69, 0.51)],   // North Peak 7200m fluted east arête
            [(0.02, 0.598), (0.98, 0.598)]                  // Tsho Shurima mirror waterline
        ]
    )

    // 9. 措学仁玛 · 喜马拉雅东坡 100° 全景镜湖 (Tsho Shurima 4980m — Unstretched Wide Panorama: Chomo Lonzo Left + Shartse/Lhotse/Everest Kangshung Center + Kharta & 303° North-Wall Spire Right!)
    private static let cuoxuerenmaProfile = PeakVectorProfile(
        peakTopRatio: 0.417,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.503), (0.05, 0.483), (0.10, 0.470),
            (0.143, 0.451), // Left wing: Chomo Lonzo South (7804m)
            (0.190, 0.454), // Chomo Lonzo Central (7565m)
            (0.234, 0.470), // Chomo Lonzo North (7200m)
            (0.28, 0.504), (0.315, 0.518), (0.345, 0.508), (0.37, 0.522), // Gama Valley gap & Pethangtse
            (0.415, 0.496), // Shartse (7459m)
            (0.460, 0.488), // Lhotse (8516m)
            (0.521, 0.460), // Mount Everest East Kangshung Face (8848.86m)
            (0.585, 0.488), (0.626, 0.479), (0.69, 0.484), (0.753, 0.462), // Lhakpa Ri & Khartaphu snow wall
            (0.80, 0.478), (0.844, 0.448),
            (0.915, 0.419), // Towering 303° North-Wall Guardian Spire
            (0.96, 0.479), (1.02, 0.477), (1.02, 1.02)
        ],
        facets: [
            // Base deep Himalayan twilight shadow silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.503), (0.143, 0.451), (0.37, 0.522), (0.521, 0.460), (0.753, 0.462), (0.915, 0.419), (1.02, 0.477), (1.02, 1.02)],
                  warmGlass: Color(red: 0.42, green: 0.34, blue: 0.32), coldGlass: Color(red: 0.21, green: 0.28, blue: 0.42),
                  shanShuiDawn: RGBColor(r: 0.66, g: 0.44, b: 0.28), shanShuiDusk: RGBColor(r: 0.24, g: 0.23, b: 0.30)),
            // idx 0: Left Wing — Chomo Lonzo three-peak massif (24K warm amber-gold)
            .init(pts: [(0.01, 0.51), (0.10, 0.470), (0.143, 0.451), (0.190, 0.454), (0.234, 0.470), (0.31, 0.542), (0.01, 0.542)],
                  warmGlass: Color(red: 1.00, green: 0.84, blue: 0.48), coldGlass: Color(red: 0.64, green: 0.73, blue: 0.86),
                  shanShuiDawn: RGBColor(r: 0.99, g: 0.86, b: 0.54), shanShuiDusk: RGBColor(r: 0.88, g: 0.66, b: 0.38)),
            // idx 1: Center — Shartse, Lhotse & Mount Everest Kangshung Face luminous platinum-gold crown
            .init(pts: [(0.37, 0.522), (0.415, 0.496), (0.460, 0.488), (0.521, 0.460), (0.585, 0.488), (0.62, 0.542), (0.37, 0.542)],
                  warmGlass: Color(red: 1.00, green: 0.90, blue: 0.60), coldGlass: Color(red: 0.70, green: 0.78, blue: 0.90),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.93, b: 0.70), shanShuiDusk: RGBColor(r: 0.94, g: 0.74, b: 0.46)),
            // idx 2: Right Wing — Kharta snow wall & towering 303° guardian rock-snow spire
            .init(pts: [(0.626, 0.479), (0.753, 0.462), (0.844, 0.448), (0.915, 0.419), (0.96, 0.479), (1.02, 0.477), (1.02, 0.542), (0.62, 0.542)],
                  warmGlass: Color(red: 0.98, green: 0.79, blue: 0.44), coldGlass: Color(red: 0.62, green: 0.71, blue: 0.84),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.80, b: 0.48), shanShuiDusk: RGBColor(r: 0.84, g: 0.62, b: 0.36)),
            // idx 3: Signature dark foreground rock pyramid wedged in front of South Col + cool right flank shadows
            .init(pts: [(0.44, 0.542), (0.488, 0.492), (0.525, 0.542), (0.74, 0.542), (0.86, 0.49), (0.96, 0.542)],
                  warmGlass: Color(red: 0.48, green: 0.44, blue: 0.46), coldGlass: Color(red: 0.32, green: 0.40, blue: 0.54),
                  shanShuiDawn: RGBColor(r: 0.52, g: 0.46, b: 0.48), shanShuiDusk: RGBColor(r: 0.28, g: 0.34, b: 0.46)),
            // idx 4: Low dark moraine shoreline strip (y = 0.538 ~ 0.562)
            .init(pts: [(-0.02, 0.562), (-0.02, 0.515), (0.28, 0.542), (0.68, 0.542), (1.02, 0.520), (1.02, 0.562)],
                  warmGlass: Color(red: 0.16, green: 0.17, blue: 0.24), coldGlass: Color(red: 0.12, green: 0.15, blue: 0.22),
                  shanShuiDawn: RGBColor(r: 0.20, g: 0.20, b: 0.26), shanShuiDusk: RGBColor(r: 0.11, g: 0.13, b: 0.20)),
            // idx 5: Expansive Tsho Shurima obsidian-cobalt mirror lake (y = 0.562 ~ 1.02)
            .init(pts: [(-0.02, 0.562), (1.02, 0.562), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.08, green: 0.19, blue: 0.36), coldGlass: Color(red: 0.06, green: 0.14, blue: 0.28),
                  shanShuiDawn: RGBColor(r: 0.10, g: 0.23, b: 0.42), shanShuiDusk: RGBColor(r: 0.06, g: 0.12, b: 0.24)),
            // idx 6: Full-width panoramic golden skyline reflection across mirror lake (y = 0.57 ~ 0.706)!
            .init(pts: [(0.02, 0.578), (0.98, 0.578), (0.915, 0.706), (0.75, 0.655), (0.521, 0.665), (0.34, 0.615), (0.143, 0.674)],
                  warmGlass: Color(red: 0.90, green: 0.68, blue: 0.40), coldGlass: Color(red: 0.28, green: 0.40, blue: 0.62),
                  shanShuiDawn: RGBColor(r: 0.90, g: 0.68, b: 0.42), shanShuiDusk: RGBColor(r: 0.36, g: 0.35, b: 0.48))
        ],
        ridgeLines: [
            [(0.143, 0.451), (0.17, 0.50), (0.21, 0.54)],   // Chomo Lonzo main ridge
            [(0.488, 0.492), (0.46, 0.52), (0.52, 0.54)],   // Foreground dark rock pyramid spine
            [(0.521, 0.460), (0.55, 0.50), (0.59, 0.54)],   // Everest Kangshung Face east rib
            [(0.915, 0.419), (0.89, 0.48), (0.86, 0.54)],   // 303° north-wall spire arête
            [(0.02, 0.562), (0.98, 0.562)]                  // Tsho Shurima panoramic shoreline
        ]
    )

    // 10. 珠东措 · 珠峰东坡康雄壁 + 洛子峰镜湖 (Zhudong Co 5650m — Unobstructed Close-Up: Far-Left Peak + Shartse 7459m + Lhotse 8516m + Mount Everest Kangshung East Face 8848.86m + Ice-Rim Mirror Lake!)
    private static let zhudongcoProfile = PeakVectorProfile(
        peakTopRatio: 0.331,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.440), (0.035, 0.430),
            (0.064, 0.400), // Far-left snowy flank peak
            (0.125, 0.461), (0.155, 0.469), (0.21, 0.426),
            (0.270, 0.378), // Shartse (7459m) fluted snow crest
            (0.33, 0.387), (0.39, 0.397), (0.445, 0.387), (0.505, 0.371),
            (0.533, 0.354), // Lhotse Shar (8383m)
            (0.579, 0.354), // Lhotse Main Peak (8516m)
            (0.650, 0.384), // Everest South Col (7906m)
            (0.715, 0.355),
            (0.760, 0.332), // Mount Everest East Kangshung Summit (8848.86m)
            (0.818, 0.339), // Everest Northeast Shoulder (8393m)
            (0.885, 0.363), (0.95, 0.402), (1.02, 0.426), (1.02, 1.02)
        ],
        facets: [
            // Base cool glacier-blue twilight silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.440), (0.064, 0.400), (0.270, 0.378), (0.533, 0.354), (0.650, 0.384), (0.760, 0.332), (1.02, 0.426), (1.02, 1.02)],
                  warmGlass: Color(red: 0.44, green: 0.36, blue: 0.36), coldGlass: Color(red: 0.22, green: 0.30, blue: 0.44),
                  shanShuiDawn: RGBColor(r: 0.68, g: 0.46, b: 0.32), shanShuiDusk: RGBColor(r: 0.25, g: 0.24, b: 0.32)),
            // idx 0: Far-left peak & Shartse (7459m) fluted sunlit snow wall
            .init(pts: [(0.02, 0.45), (0.064, 0.400), (0.14, 0.47), (0.270, 0.378), (0.39, 0.397), (0.41, 0.514), (0.04, 0.514)],
                  warmGlass: Color(red: 0.98, green: 0.84, blue: 0.58), coldGlass: Color(red: 0.66, green: 0.74, blue: 0.87),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.86, b: 0.62), shanShuiDusk: RGBColor(r: 0.86, g: 0.68, b: 0.44)),
            // idx 1: Lhotse Shar & Lhotse (8516m) golden upper serrated ridge
            .init(pts: [(0.39, 0.397), (0.505, 0.371), (0.533, 0.354), (0.579, 0.354), (0.650, 0.384), (0.64, 0.514), (0.41, 0.514)],
                  warmGlass: Color(red: 1.00, green: 0.84, blue: 0.50), coldGlass: Color(red: 0.68, green: 0.76, blue: 0.88),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.88, b: 0.58), shanShuiDusk: RGBColor(r: 0.90, g: 0.70, b: 0.42)),
            // idx 2: Mount Everest (8848.86m) colossal East Kangshung Face blazing 24K peach-gold summit!
            .init(pts: [(0.650, 0.384), (0.715, 0.355), (0.760, 0.332), (0.818, 0.339), (0.885, 0.363), (0.98, 0.42), (0.98, 0.514), (0.64, 0.514)],
                  warmGlass: Color(red: 1.00, green: 0.87, blue: 0.52), coldGlass: Color(red: 0.70, green: 0.78, blue: 0.90),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.92, b: 0.64), shanShuiDusk: RGBColor(r: 0.94, g: 0.74, b: 0.44)),
            // idx 3: Cool glacier-blue lower Kangshung & Lhotse snow wall shadows (3D depth below sunlit crests)
            .init(pts: [(0.16, 0.514), (0.28, 0.44), (0.45, 0.44), (0.62, 0.43), (0.80, 0.43), (0.92, 0.514)],
                  warmGlass: Color(red: 0.70, green: 0.64, blue: 0.68), coldGlass: Color(red: 0.48, green: 0.56, blue: 0.70),
                  shanShuiDawn: RGBColor(r: 0.74, g: 0.66, b: 0.68), shanShuiDusk: RGBColor(r: 0.40, g: 0.46, b: 0.60)),
            // idx 4: Dark unlit brown-charcoal moraine hills flanking Zhudong Co + thin frozen white shoreline rim
            .init(pts: [(-0.02, 0.542), (-0.02, 0.435), (0.14, 0.518), (0.50, 0.512), (0.78, 0.462), (1.02, 0.430), (1.02, 0.542)],
                  warmGlass: Color(red: 0.22, green: 0.19, blue: 0.22), coldGlass: Color(red: 0.14, green: 0.17, blue: 0.24),
                  shanShuiDawn: RGBColor(r: 0.26, g: 0.22, b: 0.24), shanShuiDusk: RGBColor(r: 0.12, g: 0.14, b: 0.21)),
            // idx 5: Zhudong Co (5650m) serene deep alpine cobalt-sapphire mirror lake (y = 0.542 ~ 1.02)
            .init(pts: [(-0.02, 0.542), (1.02, 0.542), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.08, green: 0.20, blue: 0.37), coldGlass: Color(red: 0.06, green: 0.15, blue: 0.29),
                  shanShuiDawn: RGBColor(r: 0.11, g: 0.24, b: 0.42), shanShuiDusk: RGBColor(r: 0.06, g: 0.13, b: 0.25)),
            // idx 6: Crystal-clear golden upside-down reflection of Everest, Lhotse & Shartse in Zhudong Co!
            .init(pts: [(0.04, 0.565), (0.95, 0.565), (0.760, 0.742), (0.555, 0.715), (0.270, 0.692), (0.064, 0.665)],
                  warmGlass: Color(red: 0.92, green: 0.69, blue: 0.42), coldGlass: Color(red: 0.30, green: 0.42, blue: 0.64),
                  shanShuiDawn: RGBColor(r: 0.92, g: 0.70, b: 0.44), shanShuiDusk: RGBColor(r: 0.38, g: 0.36, b: 0.48))
        ],
        ridgeLines: [
            [(0.270, 0.378), (0.31, 0.45), (0.35, 0.51)],   // Shartse fluted snow spine
            [(0.533, 0.354), (0.48, 0.44), (0.45, 0.51)],   // Lhotse rock buttress rib
            [(0.760, 0.332), (0.72, 0.42), (0.68, 0.51)],   // Everest Kangshung Face central rib
            [(0.760, 0.332), (0.84, 0.41), (0.90, 0.48)],   // Everest Northeast Shoulder ridge
            [(0.02, 0.542), (0.98, 0.542)]                  // Zhudong Co icy mirror shoreline
        ]
    )

    // 11. 格聂神山 · 泽巴一棵树 (Mount Genyen 6175m — South 200mm Full 3-Dome Massif: Heavy Mid-Winter Snow-Blanketed West Dome, Frosted West Shield, 6175m Flat-Top Ancient Ice-Cap Main Peak, 1300m Hanging Glacier & East Dome + Summer Arched Zeba Meadow & Centered Lone Cypress!)
    private static let genyenProfile = PeakVectorProfile(
        peakTopRatio: 0.292,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.464), (0.042, 0.436), (0.088, 0.392), (0.140, 0.352),
            (0.208, 0.309), (0.250, 0.311), // West Snow Dome (西雪穹)
            (0.292, 0.342), (0.333, 0.333), (0.375, 0.329),
            (0.417, 0.302), (0.440, 0.292), (0.465, 0.298), (0.500, 0.310),
            (0.555, 0.301), (0.585, 0.303), // True 6175m Flat-Top Ancient Ice-Cap Main Peak (平顶古冰帽主穹)
            (0.625, 0.329), (0.680, 0.356), (0.745, 0.390), (0.790, 0.402), // East Col
            (0.835, 0.363), (0.890, 0.336), (0.935, 0.341), (0.975, 0.352), // East Snow Dome (东雪穹)
            (1.02, 0.366), (1.02, 1.02)
        ],
        facets: [
            // Base deep winter-alpine slate silhouette
            .init(pts: [(-0.02, 1.02), (-0.02, 0.464), (0.208, 0.309), (0.292, 0.342), (0.440, 0.292), (0.585, 0.303), (0.790, 0.402), (0.890, 0.336), (1.02, 0.366), (1.02, 1.02)],
                  warmGlass: Color(red: 0.58, green: 0.48, blue: 0.40), coldGlass: Color(red: 0.30, green: 0.38, blue: 0.54),
                  shanShuiDawn: RGBColor(r: 0.76, g: 0.56, b: 0.38), shanShuiDusk: RGBColor(r: 0.32, g: 0.33, b: 0.42)),
            // idx 0: West Snow Dome (西雪穹) radiant 24K golden winter snow crown meeting West Saddle seamlessly
            .init(pts: [(-0.02, 0.464), (0.088, 0.392), (0.208, 0.309), (0.250, 0.311), (0.292, 0.342), (0.36, 0.50), (0.28, 0.685), (-0.02, 0.785)],
                  warmGlass: Color(red: 1.00, green: 0.87, blue: 0.54), coldGlass: Color(red: 0.70, green: 0.78, blue: 0.90),
                  shanShuiDawn: RGBColor(r: 0.99, g: 0.90, b: 0.62), shanShuiDusk: RGBColor(r: 0.90, g: 0.72, b: 0.44)),
            // idx 1: Snow-Frosted West Granite Shield & Winter Snow Chutes (覆雪挂霜西岩脊护盾)
            .init(pts: [(-0.02, 0.785), (-0.02, 0.515), (0.115, 0.425), (0.225, 0.505), (0.265, 0.688)],
                  warmGlass: Color(red: 0.76, green: 0.64, blue: 0.50), coldGlass: Color(red: 0.46, green: 0.56, blue: 0.72),
                  shanShuiDawn: RGBColor(r: 0.78, g: 0.68, b: 0.54), shanShuiDusk: RGBColor(r: 0.44, g: 0.48, b: 0.58)),
            // idx 2: True 6175m Flat-Top Ancient Ice-Cap Main Peak (平顶古冰帽主穹 — spanning full West Saddle to East Col!)
            .init(pts: [(0.292, 0.342), (0.333, 0.333), (0.375, 0.329), (0.417, 0.302), (0.440, 0.292), (0.465, 0.298), (0.500, 0.310), (0.555, 0.301), (0.585, 0.303), (0.625, 0.329), (0.680, 0.356), (0.745, 0.390), (0.790, 0.402), (0.795, 0.52), (0.34, 0.51)],
                  warmGlass: Color(red: 1.00, green: 0.90, blue: 0.58), coldGlass: Color(red: 0.74, green: 0.81, blue: 0.92),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.95, b: 0.76), shanShuiDusk: RGBColor(r: 0.96, g: 0.78, b: 0.46)),
            // idx 3: Colossal 1300m Deep-Winter Snow-Blanketed Hanging Glacier Icefall (盛冬厚雪南壁悬冰川)
            .init(pts: [(0.25, 0.50), (0.78, 0.49), (0.82, 0.655), (0.24, 0.692)],
                  warmGlass: Color(red: 0.97, green: 0.84, blue: 0.56), coldGlass: Color(red: 0.66, green: 0.76, blue: 0.89),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.86, b: 0.64), shanShuiDusk: RGBColor(r: 0.78, g: 0.68, b: 0.56)),
            // idx 4: East Snow Dome (东雪穹 ~5920m) sunlit golden winter snow crown & deep snow apron
            .init(pts: [(0.790, 0.402), (0.835, 0.363), (0.890, 0.336), (0.935, 0.341), (1.02, 0.366), (1.02, 0.678), (0.76, 0.646)],
                  warmGlass: Color(red: 0.99, green: 0.84, blue: 0.50), coldGlass: Color(red: 0.68, green: 0.76, blue: 0.88),
                  shanShuiDawn: RGBColor(r: 0.98, g: 0.86, b: 0.56), shanShuiDusk: RGBColor(r: 0.86, g: 0.68, b: 0.42)),
            // idx 5: Arched Zeba Alpine Emerald Meadow (泽巴拱形高山绿草坡 — Mood B low-angle golden-emerald!)
            .init(pts: [(-0.02, 0.782), (0.125, 0.734), (0.250, 0.689), (0.375, 0.661), (0.500, 0.646), (0.688, 0.641), (0.875, 0.659), (1.02, 0.678), (1.02, 1.02), (-0.02, 1.02)],
                  warmGlass: Color(red: 0.34, green: 0.54, blue: 0.22), coldGlass: Color(red: 0.10, green: 0.22, blue: 0.26),
                  shanShuiDawn: RGBColor(r: 0.24, g: 0.48, b: 0.34), shanShuiDusk: RGBColor(r: 0.09, g: 0.19, b: 0.22)),
            // idx 6: Centered Ancient Round Cypress — "The Lone Tree" perched right on the Zeba hill crest (泽巴一棵树 · 古圆柏)
            .init(pts: [(0.509, 0.706), (0.509, 0.686), (0.484, 0.680), (0.478, 0.656), (0.494, 0.631), (0.517, 0.625), (0.540, 0.633), (0.552, 0.656), (0.544, 0.680), (0.521, 0.686), (0.521, 0.706)],
                  warmGlass: Color(red: 0.10, green: 0.20, blue: 0.11), coldGlass: Color(red: 0.05, green: 0.12, blue: 0.16),
                  shanShuiDawn: RGBColor(r: 0.08, g: 0.18, b: 0.14), shanShuiDusk: RGBColor(r: 0.04, g: 0.09, b: 0.13))
        ],
        ridgeLines: [
            [(0.208, 0.309), (0.23, 0.44), (0.27, 0.68)],   // West Dome descending ice spine
            [(0.115, 0.425), (0.06, 0.56), (0.01, 0.76)],   // Dark granite shield west arête
            [(0.115, 0.425), (0.20, 0.52), (0.26, 0.68)],   // Dark granite shield east arête
            [(0.440, 0.292), (0.49, 0.45), (0.52, 0.64)],   // Main Peak 6175m hanging glacier rib
            [(0.890, 0.336), (0.84, 0.48), (0.78, 0.64)],   // East Dome glacier ridge
            [(0.00, 0.779), (0.25, 0.689), (0.50, 0.646), (0.69, 0.641), (1.00, 0.676)] // Arched Zeba meadow crest
        ]
    )
}
