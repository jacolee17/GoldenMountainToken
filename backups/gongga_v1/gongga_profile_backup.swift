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
