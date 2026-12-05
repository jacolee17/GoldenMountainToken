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

