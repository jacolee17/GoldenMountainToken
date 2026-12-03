    private static let meiliProfile = PeakVectorProfile(
        peakTopRatio: 0.37,
        silhouette: [
            (-0.02, 1.02), (-0.02, 0.82), (0.08, 0.76), (0.16, 0.66), (0.23, 0.68),
            (0.32, 0.54), (0.38, 0.56), (0.50, 0.37), (0.58, 0.50), (0.64, 0.48),
            (0.73, 0.64), (0.80, 0.61), (0.90, 0.76), (1.02, 0.84), (1.02, 1.02)
        ],
        facets: [
            .init(pts: [(-0.02, 1.02), (-0.02, 0.82), (0.50, 0.37), (1.02, 0.84), (1.02, 1.02)],
                  warmGlass: Color(red: 0.74, green: 0.41, blue: 0.16), coldGlass: Color(red: 0.35, green: 0.40, blue: 0.52),
                  shanShuiDawn: RGBColor(r: 0.84, g: 0.44, b: 0.24), shanShuiDusk: RGBColor(r: 0.40, g: 0.27, b: 0.21)),
            .init(pts: [(0.50, 0.37), (0.58, 0.50), (0.64, 0.68), (0.47, 0.76), (0.44, 0.56)],
                  warmGlass: Color(red: 1.00, green: 0.88, blue: 0.50), coldGlass: Color(red: 0.64, green: 0.69, blue: 0.80),
                  shanShuiDawn: RGBColor(r: 1.00, g: 0.96, b: 0.84), shanShuiDusk: RGBColor(r: 0.96, g: 0.78, b: 0.42)),
            .init(pts: [(0.50, 0.37), (0.44, 0.56), (0.37, 0.71), (0.32, 0.54), (0.38, 0.56)],
                  warmGlass: Color(red: 0.84, green: 0.48, blue: 0.20), coldGlass: Color(red: 0.42, green: 0.47, blue: 0.60),
                  shanShuiDawn: RGBColor(r: 0.82, g: 0.37, b: 0.20), shanShuiDusk: RGBColor(r: 0.36, g: 0.25, b: 0.24)),
            .init(pts: [(0.32, 0.54), (0.39, 0.67), (0.28, 0.86), (0.16, 0.66), (0.23, 0.68)],
                  warmGlass: Color(red: 0.96, green: 0.70, blue: 0.32), coldGlass: Color(red: 0.52, green: 0.57, blue: 0.69),
                  shanShuiDawn: RGBColor(r: 0.80, g: 0.62, b: 0.28), shanShuiDusk: RGBColor(r: 0.54, g: 0.40, b: 0.22)),
            .init(pts: [(0.44, 0.56), (0.56, 0.74), (0.64, 1.02), (0.34, 1.02)],
                  warmGlass: Color(red: 0.99, green: 0.82, blue: 0.42), coldGlass: Color(red: 0.56, green: 0.61, blue: 0.73),
                  shanShuiDawn: RGBColor(r: 0.99, g: 0.86, b: 0.52), shanShuiDusk: RGBColor(r: 0.88, g: 0.64, b: 0.28)),
            .init(pts: [(0.64, 0.48), (0.73, 0.64), (0.71, 0.86), (0.56, 0.74), (0.58, 0.50)],
                  warmGlass: Color(red: 0.94, green: 0.60, blue: 0.25), coldGlass: Color(red: 0.48, green: 0.53, blue: 0.65),
                  shanShuiDawn: RGBColor(r: 0.96, g: 0.74, b: 0.46), shanShuiDusk: RGBColor(r: 0.64, g: 0.48, b: 0.28)),
            .init(pts: [(0.80, 0.61), (0.90, 0.76), (1.02, 0.84), (1.02, 1.02), (0.68, 1.02), (0.73, 0.64)],
                  warmGlass: Color(red: 0.82, green: 0.46, blue: 0.20), coldGlass: Color(red: 0.36, green: 0.41, blue: 0.54),
                  shanShuiDawn: RGBColor(r: 0.80, g: 0.42, b: 0.24), shanShuiDusk: RGBColor(r: 0.28, g: 0.22, b: 0.26))
        ],
        ridgeLines: [
            [(0.50, 0.37), (0.44, 0.56), (0.34, 0.76), (0.26, 0.88)],
            [(0.50, 0.37), (0.58, 0.52), (0.64, 0.70), (0.73, 0.86)],
            [(0.32, 0.54), (0.27, 0.69), (0.16, 0.82)]
        ]
    )

