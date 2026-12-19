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

// MARK: - Pure Liquid Glass Sculptural Depth Profiles (All 11 Famous Peaks)
// 3-tier architectural glass linework: Tier 1 authentic smoothed skyline contour,
// Tier 2 curved geological summit arêtes, Tier 3 overlapping foreground terrain sweeps,
// plus authentic vertically-mirrored skyline echoes on mirror-lake peaks (zero clutter).

struct GlassDepthCurve {
    enum Kind {
        /// Descending summit/shoulder arête spine (strong at apex, tapers smoothly to 0 at base).
        case arete
        /// Overlapping foreground/midground terrain ridge separating 3D planes (fades at both ends + soft downward depth veil).
        case layer
    }

    let kind: Kind
    let weight: Double
    let p0: (Double, Double)
    let control: (Double, Double)
    let p2: (Double, Double)
}

struct GlassMainlineProfile {
    let visiblePeakTop: Double
    let peakX: Double
    let skyline: [(Double, Double)]
    /// Purposeful 3D depth curves (Tier 2 summit arêtes + Tier 3 overlapping foreground terrain sweeps).
    let depthCurves: [GlassDepthCurve]
    /// Normalized shoreline Y for authentic vertically-mirrored skyline echo on mirror-lake peaks (nil on dry peaks).
    let mirrorShoreNorm: Double?
}

extension FamousPeakGeometryCatalog {
    static func glassMainline(for peak: FamousMountainPeak) -> GlassMainlineProfile {
        switch peak {
        case .meili: return meiliGlassMainline
        case .fuji: return fujiGlassMainline
        case .everest: return everestGlassMainline
        case .matterhorn: return matterhornGlassMainline
        case .gongga: return gonggaGlassMainline
        case .yangmaiyong: return yangmaiyongGlassMainline
        case .kingspeak: return kingspeakGlassMainline
        case .chomolonzo: return chomolonzoGlassMainline
        case .cuoxuerenma: return cuoxuerenmaGlassMainline
        case .zhudongco: return zhudongcoGlassMainline
        case .genyen: return genyenGlassMainline
        }
    }

    private static let meiliGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.2903,
        peakX: 0.5079,
        skyline: [
            (-0.0200, 0.4857), (0.0000, 0.4857), (0.0209, 0.4885), (0.0471, 0.4877), (0.0681, 0.4785), (0.0890, 0.4671),
            (0.1152, 0.4589), (0.1361, 0.4548), (0.1571, 0.4488), (0.1832, 0.4395), (0.2042, 0.4341), (0.2251, 0.4287),
            (0.2513, 0.4201), (0.2723, 0.4115), (0.2932, 0.4038), (0.3194, 0.3985), (0.3403, 0.3926), (0.3613, 0.3804),
            (0.3874, 0.3594), (0.4084, 0.3412), (0.4293, 0.3309), (0.4555, 0.3242), (0.4764, 0.3112), (0.5079, 0.2903),
            (0.5236, 0.2982), (0.5445, 0.3228), (0.5707, 0.3573), (0.5916, 0.3769), (0.6126, 0.3935), (0.6387, 0.4068),
            (0.6597, 0.4140), (0.6806, 0.4209), (0.7068, 0.4342), (0.7277, 0.4468), (0.7487, 0.4523), (0.7749, 0.4625),
            (0.7958, 0.4655), (0.8168, 0.4572), (0.8429, 0.4501), (0.8639, 0.4564), (0.8848, 0.4581), (0.9110, 0.4524),
            (0.9319, 0.4477), (0.9529, 0.4443), (0.9791, 0.4555), (1.0000, 0.4672), (1.0200, 0.4672)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.80, p0: (0.5079, 0.2903), control: (0.5450, 0.4600), p2: (0.6180, 0.6800)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.3720, 0.3730), control: (0.3350, 0.4950), p2: (0.2520, 0.6400)),
            GlassDepthCurve(kind: .arete, weight: 0.58, p0: (0.6180, 0.4150), control: (0.6780, 0.5250), p2: (0.7680, 0.6450)),
            GlassDepthCurve(kind: .layer, weight: 0.62, p0: (0.0400, 0.5650), control: (0.2800, 0.6450), p2: (0.5300, 0.7800)),
            GlassDepthCurve(kind: .layer, weight: 0.56, p0: (0.9600, 0.5750), control: (0.7550, 0.6650), p2: (0.5450, 0.7900))
        ],
        mirrorShoreNorm: nil
    )

    private static let fujiGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.4014,
        peakX: 0.5445,
        skyline: [
            (-0.0200, 0.6340), (0.0000, 0.6340), (0.0209, 0.6286), (0.0471, 0.6186), (0.0681, 0.6098), (0.0890, 0.6005),
            (0.1152, 0.5885), (0.1361, 0.5786), (0.1571, 0.5678), (0.1832, 0.5549), (0.2042, 0.5451), (0.2251, 0.5342),
            (0.2513, 0.5208), (0.2723, 0.5093), (0.2932, 0.4972), (0.3194, 0.4818), (0.3403, 0.4694), (0.3613, 0.4563),
            (0.3874, 0.4394), (0.4084, 0.4252), (0.4293, 0.4129), (0.4555, 0.4063), (0.4764, 0.4055), (0.5026, 0.4041),
            (0.5236, 0.4043), (0.5445, 0.4014), (0.5707, 0.4112), (0.5916, 0.4228), (0.6126, 0.4368), (0.6387, 0.4531),
            (0.6597, 0.4659), (0.6806, 0.4788), (0.7068, 0.4944), (0.7277, 0.5065), (0.7487, 0.5186), (0.7749, 0.5333),
            (0.7958, 0.5442), (0.8168, 0.5548), (0.8429, 0.5689), (0.8639, 0.5804), (0.8848, 0.5911), (0.9110, 0.6034),
            (0.9319, 0.6129), (0.9529, 0.6216), (0.9791, 0.6315), (1.0000, 0.6356), (1.0200, 0.6356)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.72, p0: (0.5445, 0.4014), control: (0.6020, 0.5600), p2: (0.7480, 0.7700)),
            GlassDepthCurve(kind: .arete, weight: 0.68, p0: (0.4800, 0.4055), control: (0.4150, 0.5550), p2: (0.2620, 0.7650)),
            GlassDepthCurve(kind: .arete, weight: 0.50, p0: (0.5120, 0.4045), control: (0.4950, 0.5600), p2: (0.4550, 0.7400)),
            GlassDepthCurve(kind: .arete, weight: 0.46, p0: (0.4350, 0.4350), control: (0.3100, 0.5750), p2: (0.1450, 0.7200)),
            GlassDepthCurve(kind: .arete, weight: 0.46, p0: (0.5880, 0.4350), control: (0.7050, 0.5700), p2: (0.8750, 0.7100))
        ],
        mirrorShoreNorm: nil
    )

    private static let everestGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.3814,
        peakX: 0.5183,
        skyline: [
            (-0.0200, 0.5778), (0.0000, 0.5778), (0.0209, 0.5722), (0.0471, 0.5541), (0.0681, 0.5412), (0.0890, 0.5358),
            (0.1152, 0.5315), (0.1361, 0.5259), (0.1571, 0.5190), (0.1832, 0.5077), (0.2042, 0.4914), (0.2251, 0.4771),
            (0.2513, 0.4639), (0.2723, 0.4546), (0.2932, 0.4457), (0.3194, 0.4409), (0.3403, 0.4387), (0.3613, 0.4359),
            (0.3874, 0.4301), (0.4084, 0.4231), (0.4293, 0.4187), (0.4555, 0.4115), (0.4764, 0.4046), (0.5026, 0.3880),
            (0.5183, 0.3814), (0.5445, 0.3902), (0.5707, 0.4089), (0.5916, 0.4234), (0.6126, 0.4361), (0.6387, 0.4502),
            (0.6597, 0.4681), (0.6806, 0.4900), (0.7068, 0.5113), (0.7277, 0.5288), (0.7487, 0.5503), (0.7749, 0.5629),
            (0.7958, 0.5675), (0.8168, 0.5710), (0.8429, 0.5753), (0.8639, 0.5810), (0.8848, 0.5808), (0.9110, 0.5779),
            (0.9319, 0.5758), (0.9529, 0.5728), (0.9791, 0.5730), (1.0000, 0.5750), (1.0200, 0.5750)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.80, p0: (0.5183, 0.3814), control: (0.5550, 0.5150), p2: (0.6380, 0.6650)),
            GlassDepthCurve(kind: .arete, weight: 0.64, p0: (0.3620, 0.4365), control: (0.4250, 0.5250), p2: (0.5080, 0.6180)),
            GlassDepthCurve(kind: .arete, weight: 0.52, p0: (0.6450, 0.4880), control: (0.6950, 0.5650), p2: (0.7720, 0.6520)),
            GlassDepthCurve(kind: .layer, weight: 0.66, p0: (0.0400, 0.5680), control: (0.3450, 0.6200), p2: (0.6500, 0.7900)),
            GlassDepthCurve(kind: .layer, weight: 0.58, p0: (0.9600, 0.6000), control: (0.7600, 0.6750), p2: (0.5700, 0.7950))
        ],
        mirrorShoreNorm: nil
    )

    private static let matterhornGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.2708,
        peakX: 0.4764,
        skyline: [
            (-0.0200, 0.7083), (0.0000, 0.7083), (0.0209, 0.7069), (0.0471, 0.7033), (0.0681, 0.7003), (0.0890, 0.6960),
            (0.1152, 0.6939), (0.1361, 0.6939), (0.1571, 0.6929), (0.1832, 0.7034), (0.2042, 0.7046), (0.2251, 0.6758),
            (0.2513, 0.6132), (0.2723, 0.5836), (0.2932, 0.5663), (0.3194, 0.5432), (0.3403, 0.5171), (0.3613, 0.4798),
            (0.3874, 0.4159), (0.4084, 0.3805), (0.4293, 0.3441), (0.4555, 0.2869), (0.4764, 0.2708), (0.5026, 0.2812),
            (0.5236, 0.2994), (0.5445, 0.3212), (0.5707, 0.3489), (0.5916, 0.3828), (0.6126, 0.4302), (0.6387, 0.4935),
            (0.6597, 0.5164), (0.6806, 0.5355), (0.7068, 0.5458), (0.7277, 0.5520), (0.7487, 0.5667), (0.7749, 0.5852),
            (0.7958, 0.5968), (0.8168, 0.6065), (0.8429, 0.6145), (0.8639, 0.6213), (0.8848, 0.6254), (0.9110, 0.6286),
            (0.9319, 0.6341), (0.9529, 0.6358), (0.9791, 0.6367), (1.0000, 0.6373), (1.0200, 0.6373)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.82, p0: (0.4764, 0.2708), control: (0.4450, 0.4650), p2: (0.3650, 0.6850)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.4920, 0.2880), control: (0.5580, 0.4650), p2: (0.6600, 0.6550)),
            GlassDepthCurve(kind: .arete, weight: 0.48, p0: (0.3980, 0.4750), control: (0.3350, 0.5850), p2: (0.2450, 0.6950)),
            GlassDepthCurve(kind: .layer, weight: 0.56, p0: (0.1800, 0.7350), control: (0.3800, 0.6550), p2: (0.6200, 0.7650)),
            GlassDepthCurve(kind: .layer, weight: 0.56, p0: (0.5750, 0.5450), control: (0.7300, 0.6300), p2: (0.9100, 0.7450))
        ],
        mirrorShoreNorm: nil
    )

    private static let gonggaGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.2851,
        peakX: 0.5026,
        skyline: [
            (-0.0200, 0.3883), (0.0000, 0.3883), (0.0209, 0.3916), (0.0471, 0.4052), (0.0681, 0.4189), (0.0890, 0.4318),
            (0.1152, 0.4467), (0.1361, 0.4512), (0.1571, 0.4499), (0.1832, 0.4423), (0.2042, 0.4373), (0.2251, 0.4383),
            (0.2513, 0.4319), (0.2723, 0.4197), (0.2932, 0.4069), (0.3194, 0.3874), (0.3403, 0.3657), (0.3613, 0.3432),
            (0.3874, 0.3197), (0.4084, 0.3142), (0.4293, 0.3115), (0.4555, 0.2990), (0.4764, 0.2896), (0.5026, 0.2851),
            (0.5236, 0.2926), (0.5445, 0.3090), (0.5707, 0.3276), (0.5916, 0.3433), (0.6126, 0.3527), (0.6387, 0.3681),
            (0.6597, 0.3824), (0.6806, 0.3923), (0.7068, 0.4011), (0.7277, 0.4153), (0.7487, 0.4278), (0.7749, 0.4477),
            (0.7958, 0.4630), (0.8168, 0.4727), (0.8429, 0.4821), (0.8639, 0.4947), (0.8848, 0.5105), (0.9110, 0.5294),
            (0.9319, 0.5336), (0.9529, 0.5262), (0.9791, 0.5147), (1.0000, 0.5060), (1.0200, 0.5060)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.78, p0: (0.5026, 0.2851), control: (0.4800, 0.4650), p2: (0.4620, 0.6700)),
            GlassDepthCurve(kind: .arete, weight: 0.60, p0: (0.3720, 0.3400), control: (0.3450, 0.4850), p2: (0.3080, 0.6400)),
            GlassDepthCurve(kind: .arete, weight: 0.60, p0: (0.6020, 0.3490), control: (0.6500, 0.4900), p2: (0.6920, 0.6400)),
            GlassDepthCurve(kind: .layer, weight: 0.64, p0: (0.0400, 0.5850), control: (0.2600, 0.6750), p2: (0.4450, 0.8000)),
            GlassDepthCurve(kind: .layer, weight: 0.64, p0: (0.9600, 0.5250), control: (0.7550, 0.6550), p2: (0.5600, 0.8000))
        ],
        mirrorShoreNorm: nil
    )

    private static let yangmaiyongGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.3278,
        peakX: 0.5288,
        skyline: [
            (-0.0200, 0.3756), (0.0000, 0.3756), (0.0209, 0.3715), (0.0471, 0.3651), (0.0681, 0.3669), (0.0890, 0.3719),
            (0.1152, 0.3777), (0.1361, 0.3876), (0.1571, 0.4004), (0.1832, 0.4078), (0.2042, 0.4053), (0.2251, 0.4007),
            (0.2513, 0.4039), (0.2723, 0.4085), (0.2932, 0.4057), (0.3194, 0.4080), (0.3403, 0.4187), (0.3613, 0.4318),
            (0.3874, 0.4440), (0.4084, 0.4454), (0.4293, 0.4282), (0.4555, 0.3960), (0.4764, 0.3712), (0.5026, 0.3436),
            (0.5288, 0.3278), (0.5445, 0.3397), (0.5707, 0.3741), (0.5916, 0.4004), (0.6126, 0.4258), (0.6387, 0.4503),
            (0.6597, 0.4641), (0.6806, 0.4718), (0.7068, 0.4804), (0.7277, 0.4829), (0.7487, 0.4871), (0.7749, 0.5067),
            (0.7958, 0.5222), (0.8168, 0.5359), (0.8429, 0.5373), (0.8639, 0.5319), (0.8848, 0.5276), (0.9110, 0.5240),
            (0.9319, 0.5257), (0.9529, 0.5294), (0.9791, 0.5340), (1.0000, 0.5364), (1.0200, 0.5364)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.80, p0: (0.5288, 0.3278), control: (0.5520, 0.4680), p2: (0.5980, 0.6250)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.5288, 0.3278), control: (0.4550, 0.4480), p2: (0.3720, 0.5650)),
            GlassDepthCurve(kind: .layer, weight: 0.66, p0: (0.0400, 0.4550), control: (0.3050, 0.5300), p2: (0.5850, 0.6400)),
            GlassDepthCurve(kind: .layer, weight: 0.54, p0: (0.9600, 0.5680), control: (0.7850, 0.6050), p2: (0.6350, 0.6450))
        ],
        mirrorShoreNorm: 0.6520
    )

    private static let kingspeakGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.3281,
        peakX: 0.4974,
        skyline: [
            (-0.0200, 0.5769), (0.0000, 0.5769), (0.0209, 0.5785), (0.0471, 0.5802), (0.0681, 0.5754), (0.0890, 0.5743),
            (0.1152, 0.5826), (0.1361, 0.5933), (0.1571, 0.5929), (0.1832, 0.5880), (0.2042, 0.5843), (0.2251, 0.5771),
            (0.2513, 0.5654), (0.2723, 0.5473), (0.2932, 0.5252), (0.3194, 0.5005), (0.3403, 0.4824), (0.3613, 0.4623),
            (0.3874, 0.4377), (0.4084, 0.4153), (0.4293, 0.3896), (0.4555, 0.3604), (0.4764, 0.3376), (0.4974, 0.3281),
            (0.5236, 0.3457), (0.5445, 0.3669), (0.5707, 0.3954), (0.5916, 0.4192), (0.6126, 0.4407), (0.6387, 0.4685),
            (0.6597, 0.4909), (0.6806, 0.5092), (0.7068, 0.5280), (0.7277, 0.5435), (0.7487, 0.5585), (0.7749, 0.5707),
            (0.7958, 0.5816), (0.8168, 0.5943), (0.8429, 0.6052), (0.8639, 0.6057), (0.8848, 0.6018), (0.9110, 0.5952),
            (0.9319, 0.5931), (0.9529, 0.5929), (0.9791, 0.5879), (1.0000, 0.5831), (1.0200, 0.5831)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.80, p0: (0.4974, 0.3281), control: (0.4720, 0.4800), p2: (0.5480, 0.6500)),
            GlassDepthCurve(kind: .arete, weight: 0.58, p0: (0.4974, 0.3281), control: (0.5950, 0.4680), p2: (0.7250, 0.6150)),
            GlassDepthCurve(kind: .arete, weight: 0.66, p0: (0.4020, 0.4780), control: (0.3400, 0.5400), p2: (0.2500, 0.6080)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.4020, 0.4780), control: (0.4550, 0.5620), p2: (0.5280, 0.6600)),
            GlassDepthCurve(kind: .layer, weight: 0.54, p0: (0.0400, 0.6550), control: (0.3800, 0.6820), p2: (0.8400, 0.8050))
        ],
        mirrorShoreNorm: nil
    )

    private static let chomolonzoGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.3258,
        peakX: 0.5026,
        skyline: [
            (-0.0200, 0.3964), (0.0000, 0.3964), (0.0209, 0.4029), (0.0471, 0.4130), (0.0681, 0.4093), (0.0890, 0.4008),
            (0.1152, 0.4098), (0.1361, 0.4247), (0.1571, 0.4329), (0.1832, 0.4365), (0.2042, 0.4383), (0.2251, 0.4400),
            (0.2513, 0.4325), (0.2723, 0.4237), (0.2932, 0.4153), (0.3194, 0.3953), (0.3403, 0.3765), (0.3613, 0.3609),
            (0.3874, 0.3481), (0.4084, 0.3380), (0.4293, 0.3394), (0.4555, 0.3428), (0.4764, 0.3401), (0.5026, 0.3258),
            (0.5236, 0.3365), (0.5445, 0.3495), (0.5707, 0.3527), (0.5916, 0.3495), (0.6126, 0.3568), (0.6387, 0.3760),
            (0.6597, 0.3942), (0.6806, 0.4111), (0.7068, 0.4196), (0.7277, 0.4267), (0.7487, 0.4393), (0.7749, 0.4637),
            (0.7958, 0.4727), (0.8168, 0.4694), (0.8429, 0.4712), (0.8639, 0.4818), (0.8848, 0.4815), (0.9110, 0.4725),
            (0.9319, 0.4680), (0.9529, 0.4714), (0.9791, 0.4635), (1.0000, 0.4560), (1.0200, 0.4560)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.78, p0: (0.5026, 0.3258), control: (0.5000, 0.4350), p2: (0.4850, 0.5600)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.4084, 0.3380), control: (0.3600, 0.4400), p2: (0.2950, 0.5500)),
            GlassDepthCurve(kind: .arete, weight: 0.60, p0: (0.5916, 0.3495), control: (0.6480, 0.4450), p2: (0.7180, 0.5500)),
            GlassDepthCurve(kind: .layer, weight: 0.58, p0: (0.0600, 0.4650), control: (0.2650, 0.5200), p2: (0.4450, 0.5750)),
            GlassDepthCurve(kind: .layer, weight: 0.54, p0: (0.9400, 0.4950), control: (0.7550, 0.5380), p2: (0.5650, 0.5750))
        ],
        mirrorShoreNorm: 0.5960
    )

    private static let cuoxuerenmaGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.4489,
        peakX: 0.9162,
        skyline: [
            (-0.0200, 0.5063), (0.0000, 0.5063), (0.0209, 0.5008), (0.0471, 0.4847), (0.0681, 0.4757), (0.0890, 0.4697),
            (0.1152, 0.4635), (0.1361, 0.4577), (0.1571, 0.4570), (0.1832, 0.4599), (0.2042, 0.4647), (0.2251, 0.4726),
            (0.2513, 0.4832), (0.2723, 0.4997), (0.2932, 0.5107), (0.3194, 0.5156), (0.3403, 0.5117), (0.3613, 0.5149),
            (0.3874, 0.5131), (0.4084, 0.5016), (0.4293, 0.4975), (0.4555, 0.4892), (0.4764, 0.4785), (0.5026, 0.4690),
            (0.5236, 0.4647), (0.5445, 0.4740), (0.5707, 0.4893), (0.5916, 0.4900), (0.6126, 0.4859), (0.6387, 0.4815),
            (0.6597, 0.4825), (0.6806, 0.4838), (0.7068, 0.4827), (0.7277, 0.4757), (0.7487, 0.4678), (0.7749, 0.4775),
            (0.7958, 0.4762), (0.8168, 0.4621), (0.8429, 0.4512), (0.8639, 0.4489), (0.8848, 0.4463), (0.9162, 0.4273),
            (0.9319, 0.4417), (0.9529, 0.4706), (0.9791, 0.4757), (1.0000, 0.4751), (1.0200, 0.4751)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.68, p0: (0.5236, 0.4647), control: (0.5580, 0.5150), p2: (0.6100, 0.5660)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.1571, 0.4570), control: (0.1980, 0.5120), p2: (0.2520, 0.5640)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.8429, 0.4512), control: (0.7980, 0.5120), p2: (0.7400, 0.5660)),
            GlassDepthCurve(kind: .arete, weight: 0.60, p0: (0.4820, 0.5020), control: (0.4350, 0.5380), p2: (0.3750, 0.5680)),
            GlassDepthCurve(kind: .arete, weight: 0.56, p0: (0.4820, 0.5020), control: (0.5220, 0.5380), p2: (0.5680, 0.5680))
        ],
        mirrorShoreNorm: 0.5700
    )

    private static let zhudongcoGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.3344,
        peakX: 0.7644,
        skyline: [
            (-0.0200, 0.4427), (0.0000, 0.4427), (0.0209, 0.4421), (0.0471, 0.4172), (0.0681, 0.4060), (0.0890, 0.4184),
            (0.1152, 0.4482), (0.1361, 0.4638), (0.1571, 0.4644), (0.1832, 0.4442), (0.2042, 0.4296), (0.2251, 0.4145),
            (0.2513, 0.3945), (0.2723, 0.3831), (0.2932, 0.3818), (0.3194, 0.3839), (0.3403, 0.3896), (0.3613, 0.3952),
            (0.3874, 0.3965), (0.4084, 0.3913), (0.4293, 0.3852), (0.4555, 0.3872), (0.4764, 0.3837), (0.5026, 0.3731),
            (0.5236, 0.3620), (0.5445, 0.3572), (0.5707, 0.3569), (0.5916, 0.3611), (0.6126, 0.3693), (0.6387, 0.3775),
            (0.6597, 0.3813), (0.6806, 0.3754), (0.7068, 0.3618), (0.7277, 0.3481), (0.7487, 0.3373), (0.7644, 0.3344),
            (0.7958, 0.3403), (0.8168, 0.3405), (0.8429, 0.3479), (0.8639, 0.3572), (0.8848, 0.3648), (0.9110, 0.3824),
            (0.9319, 0.3941), (0.9529, 0.4035), (0.9791, 0.4206), (1.0000, 0.4255), (1.0200, 0.4255)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.78, p0: (0.7644, 0.3344), control: (0.7280, 0.4350), p2: (0.6780, 0.5480)),
            GlassDepthCurve(kind: .arete, weight: 0.64, p0: (0.5445, 0.3572), control: (0.5020, 0.4480), p2: (0.4520, 0.5480)),
            GlassDepthCurve(kind: .arete, weight: 0.60, p0: (0.2723, 0.3831), control: (0.3180, 0.4600), p2: (0.3680, 0.5480)),
            GlassDepthCurve(kind: .layer, weight: 0.56, p0: (0.0400, 0.4700), control: (0.1850, 0.5180), p2: (0.3350, 0.5580)),
            GlassDepthCurve(kind: .layer, weight: 0.58, p0: (0.9600, 0.4680), control: (0.8250, 0.5080), p2: (0.7050, 0.5580))
        ],
        mirrorShoreNorm: 0.5620
    )

    private static let genyenGlassMainline = GlassMainlineProfile(
        visiblePeakTop: 0.2946,
        peakX: 0.4450,
        skyline: [
            (-0.0200, 0.4558), (0.0000, 0.4558), (0.0209, 0.4489), (0.0471, 0.4335), (0.0681, 0.4171), (0.0890, 0.3947),
            (0.1152, 0.3766), (0.1361, 0.3603), (0.1571, 0.3388), (0.1832, 0.3187), (0.2042, 0.3117), (0.2251, 0.3081),
            (0.2513, 0.3120), (0.2723, 0.3233), (0.2932, 0.3397), (0.3194, 0.3391), (0.3403, 0.3365), (0.3613, 0.3342),
            (0.3874, 0.3237), (0.4084, 0.3089), (0.4293, 0.2987), (0.4450, 0.2946), (0.4764, 0.3024), (0.5026, 0.3075),
            (0.5236, 0.3053), (0.5445, 0.3025), (0.5707, 0.3026), (0.5916, 0.3101), (0.6126, 0.3224), (0.6387, 0.3374),
            (0.6597, 0.3465), (0.6806, 0.3556), (0.7068, 0.3710), (0.7277, 0.3829), (0.7487, 0.3927), (0.7749, 0.3998),
            (0.7958, 0.3985), (0.8168, 0.3825), (0.8429, 0.3576), (0.8639, 0.3462), (0.8848, 0.3395), (0.9110, 0.3412),
            (0.9319, 0.3423), (0.9529, 0.3445), (0.9791, 0.3530), (1.0000, 0.3595), (1.0200, 0.3595)
        ],
        depthCurves: [
            GlassDepthCurve(kind: .arete, weight: 0.78, p0: (0.4450, 0.2946), control: (0.4820, 0.4550), p2: (0.5180, 0.6120)),
            GlassDepthCurve(kind: .arete, weight: 0.64, p0: (0.2251, 0.3081), control: (0.2520, 0.4550), p2: (0.2920, 0.6250)),
            GlassDepthCurve(kind: .arete, weight: 0.62, p0: (0.8848, 0.3395), control: (0.8180, 0.4720), p2: (0.7420, 0.6180)),
            GlassDepthCurve(kind: .arete, weight: 0.56, p0: (0.1550, 0.4580), control: (0.2050, 0.5450), p2: (0.2650, 0.6350)),
            GlassDepthCurve(kind: .layer, weight: 0.66, p0: (0.0200, 0.7450), control: (0.5000, 0.5780), p2: (0.9800, 0.6850))
        ],
        mirrorShoreNorm: nil
    )

}
