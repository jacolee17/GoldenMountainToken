import Foundation

// MARK: - Telemetry Source & Control Modes

enum TelemetrySourceMode: String, Codable, CaseIterable, Identifiable {
    case liveFile = "live_file"
    case customCommand = "custom_command"
    case demoSimulation = "demo_simulation"

    var id: String { rawValue }

    var badgeText: String {
        switch self {
        case .liveFile: return "LIVE"
        case .customCommand: return "CMD"
        case .demoSimulation: return "DEMO"
        }
    }

    var displayName: String {
        switch self {
        case .liveFile: return L10n.pick(zh: "实时快照文件 (LIVE)", zhHant: "即時快照檔案 (LIVE)", en: "Live Snapshot File (LIVE)")
        case .customCommand: return L10n.pick(zh: "自定义命令 (CMD)", zhHant: "自訂指令 (CMD)", en: "Custom Command (CMD)")
        case .demoSimulation: return L10n.pick(zh: "昼夜演示 (DEMO)", zhHant: "晝夜展示 (DEMO)", en: "Daylight Demo (DEMO)")
        }
    }
}

enum ControlFilterMode: String, Codable, CaseIterable, Identifiable {
    case fsdCybernetic = "fsd_cybernetic"
    case baselineRaw = "baseline_raw"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fsdCybernetic: return L10n.pick(zh: "非对称阻尼 (Candidate)", zhHant: "非對稱阻尼 (Candidate)", en: "Asymmetric Damping (Candidate)")
        case .baselineRaw: return L10n.pick(zh: "原始直出 (Baseline)", zhHant: "原始直出 (Baseline)", en: "Raw Passthrough (Baseline)")
        }
    }
}

enum DesktopWindowLayer: String, Codable, CaseIterable, Identifiable {
    case desktopPinned = "desktop_pinned"
    case floatingTop = "floating_top"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .desktopPinned: return L10n.pick(zh: "贴壁纸层", zhHant: "貼桌布層", en: "Desktop Layer")
        case .floatingTop: return L10n.pick(zh: "置顶悬浮", zhHant: "置頂懸浮", en: "Floating on Top")
        }
    }
}

// MARK: - Primary Hero Metric Selection (5H vs 1W)

enum PrimaryMetricWindow: String, Codable, CaseIterable, Identifiable {
    case fiveHour = "5h"
    case oneWeek  = "1w"

    var id: String { rawValue }

    var shortTag: String {
        switch self {
        case .fiveHour: return "5H"
        case .oneWeek:  return "1W"
        }
    }

    var displayName: String {
        switch self {
        case .fiveHour: return L10n.pick(zh: "5H 冲刺配额", zhHant: "5H 衝刺配額", en: "5H Sprint Quota")
        case .oneWeek:  return L10n.pick(zh: "1W 周总额度", zhHant: "1W 週總額度", en: "1W Weekly Quota")
        }
    }

    var toggled: PrimaryMetricWindow {
        self == .fiveHour ? .oneWeek : .fiveHour
    }
}

// MARK: - 11 Iconic World-Famous Mountain Peaks

struct PeakMirrorLakeMetrics {
    let shoreNorm: Double
    let snowBaseNorm: Double?
    let reflBottomNorm: Double?
}

enum FamousMountainPeak: String, Codable, CaseIterable, Identifiable {
    case meili       = "meili"
    case fuji        = "fuji"
    case everest     = "everest"
    case matterhorn  = "matterhorn"
    case gongga      = "gongga"
    case yangmaiyong = "yangmaiyong"
    case kingspeak   = "kingspeak"
    case chomolonzo  = "chomolonzo"
    case cuoxuerenma = "cuoxuerenma"
    case zhudongco   = "zhudongco"
    case genyen      = "genyen"

    var id: String { rawValue }

    var isPinkAlpenglow: Bool {
        self == .kingspeak
    }

    var mirrorLakeMetrics: PeakMirrorLakeMetrics? {
        switch self {
        case .yangmaiyong:
            return PeakMirrorLakeMetrics(shoreNorm: 0.654, snowBaseNorm: nil, reflBottomNorm: nil)
        case .chomolonzo:
            return PeakMirrorLakeMetrics(shoreNorm: 0.598, snowBaseNorm: 0.515, reflBottomNorm: 0.802)
        case .cuoxuerenma:
            return PeakMirrorLakeMetrics(shoreNorm: 0.562, snowBaseNorm: 0.542, reflBottomNorm: 0.706)
        case .zhudongco:
            return PeakMirrorLakeMetrics(shoreNorm: 0.542, snowBaseNorm: 0.514, reflBottomNorm: 0.742)
        default:
            return nil
        }
    }

    /// Optional snowline base for non-mirror-lake peaks with an unlit/meadow foreground (e.g. Genyen Lone Tree),
    /// ensuring quota alpenglow fades cleanly across the snow wall while the foreground transitions smoothly.
    var foregroundSnowBaseNorm: Double? {
        switch self {
        case .genyen:
            return 0.6475
        default:
            return nil
        }
    }

    var isMirrorLake: Bool {
        mirrorLakeMetrics != nil
    }

    var chineseName: String {
        switch self {
        case .meili:       return "梅里雪山"
        case .fuji:        return "富士山"
        case .everest:     return "珠穆朗玛"
        case .matterhorn:  return "马特洪峰"
        case .gongga:      return "贡嘎雪山"
        case .yangmaiyong: return "央迈勇"
        case .kingspeak:   return "国王峰"
        case .chomolonzo:  return "珠穆朗卓"
        case .cuoxuerenma: return "措学仁玛"
        case .zhudongco:   return "珠东措"
        case .genyen:      return "格聂神山"
        }
    }

    var traditionalChineseName: String {
        switch self {
        case .meili:       return "梅里雪山"
        case .fuji:        return "富士山"
        case .everest:     return "珠穆朗瑪"
        case .matterhorn:  return "馬特洪峰"
        case .gongga:      return "貢嘎雪山"
        case .yangmaiyong: return "央邁勇"
        case .kingspeak:   return "國王峰"
        case .chomolonzo:  return "珠穆朗卓"
        case .cuoxuerenma: return "措學仁瑪"
        case .zhudongco:   return "珠東措"
        case .genyen:      return "格聶神山"
        }
    }

    var englishName: String {
        switch self {
        case .meili:       return "Meili Snow Mtn"
        case .fuji:        return "Mt. Fuji"
        case .everest:     return "Mt. Everest"
        case .matterhorn:  return "Matterhorn"
        case .gongga:      return "Mt. Gongga"
        case .yangmaiyong: return "Jambeyang"
        case .kingspeak:   return "King's Peak"
        case .chomolonzo:  return "Chomo Lonzo"
        case .cuoxuerenma: return "Tsho Shurima"
        case .zhudongco:   return "Zhudong Co"
        case .genyen:      return "Mt. Genyen"
        }
    }

    var localizedName: String {
        L10n.pick(zh: chineseName, zhHant: traditionalChineseName, en: englishName)
    }

    var shortChipName: String {
        switch self {
        case .meili:       return L10n.pick(zh: "梅里", zhHant: "梅里", en: "Meili")
        case .fuji:        return L10n.pick(zh: "富士", zhHant: "富士", en: "Fuji")
        case .everest:     return L10n.pick(zh: "珠峰", zhHant: "珠峰", en: "Everest")
        case .matterhorn:  return L10n.pick(zh: "马特洪", zhHant: "馬特洪", en: "Matterhorn")
        case .gongga:      return L10n.pick(zh: "贡嘎", zhHant: "貢嘎", en: "Gongga")
        case .yangmaiyong: return L10n.pick(zh: "央迈勇", zhHant: "央邁勇", en: "Jambeyang")
        case .kingspeak:   return L10n.pick(zh: "国王峰", zhHant: "國王峰", en: "King's Peak")
        case .chomolonzo:  return L10n.pick(zh: "珠穆朗卓", zhHant: "珠穆朗卓", en: "Chomo Lonzo")
        case .cuoxuerenma: return L10n.pick(zh: "措学仁玛", zhHant: "措學仁瑪", en: "Shurima")
        case .zhudongco:   return L10n.pick(zh: "珠东措", zhHant: "珠東措", en: "Zhudong Co")
        case .genyen:      return L10n.pick(zh: "格聂", zhHant: "格聶", en: "Genyen")
        }
    }

    var subtitle: String {
        switch self {
        case .meili:       return L10n.pick(zh: "卡瓦格博 · 6740m", zhHant: "卡瓦格博 · 6740m", en: "Kawagarbo · 6740m")
        case .fuji:        return L10n.pick(zh: "Mt. Fuji · 3776m", zhHant: "Mt. Fuji · 3776m", en: "Honshu · 3776m")
        case .everest:     return L10n.pick(zh: "Everest · 8849m", zhHant: "Everest · 8849m", en: "Himalayas · 8849m")
        case .matterhorn:  return L10n.pick(zh: "Matterhorn · 4478m", zhHant: "Matterhorn · 4478m", en: "Alps · 4478m")
        case .gongga:      return L10n.pick(zh: "蜀山之王 · 7556m", zhHant: "蜀山之王 · 7556m", en: "Minya Konka · 7556m")
        case .yangmaiyong: return L10n.pick(zh: "波拥措 · 5958m", zhHant: "波擁措 · 5958m", en: "Boyongcuo · 5958m")
        case .kingspeak:   return L10n.pick(zh: "普拉喜琼 · 6530m", zhHant: "普拉喜瓊 · 6530m", en: "Phola Kyung · 6530m")
        case .chomolonzo:  return L10n.pick(zh: "措学仁玛 · 7804m", zhHant: "措學仁瑪 · 7804m", en: "Tsho Shurima · 7804m")
        case .cuoxuerenma: return L10n.pick(zh: "东坡全景 · 4980m", zhHant: "東坡全景 · 4980m", en: "East Panorama · 4980m")
        case .zhudongco:   return L10n.pick(zh: "珠峰东坡 · 8848m", zhHant: "珠峰東坡 · 8848m", en: "Everest East · 8848m")
        case .genyen:      return L10n.pick(zh: "一棵树 · 6175m", zhHant: "一棵樹 · 6175m", en: "Lone Tree · 6175m")
        }
    }

    var next: FamousMountainPeak {
        let all = Self.allCases
        let idx = all.firstIndex(of: self) ?? 0
        return all[(idx + 1) % all.count]
    }
}

// MARK: - Orthogonal Mix-and-Match Skin Dimensions + Curated A/B/C Presets

enum FrameShapeStyle: String, Codable, CaseIterable, Identifiable {
    case squircle = "squircle"
    case circle   = "circle"
    case tallCard = "tall_card"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .squircle: return L10n.pick(zh: "圆角方块", zhHant: "圓角方塊", en: "Squircle")
        case .circle:   return L10n.pick(zh: "圆形视窗", zhHant: "圓形視窗", en: "Circle")
        case .tallCard: return L10n.pick(zh: "竖版画卡", zhHant: "豎版畫卡", en: "Tall Card")
        }
    }

    var compactSize: (width: Double, height: Double) {
        switch self {
        case .squircle: return (236, 236)
        case .circle:   return (246, 246)
        case .tallCard: return (216, 276)
        }
    }
}

enum MountainRenderStyle: String, Codable, CaseIterable, Identifiable {
    case cinematicPhoto = "cinematic_photo"
    case easternShanShui = "eastern_shanshui"
    case liquidGlass = "liquid_glass"
    case thangka = "thangka"
    case ukiyoE = "ukiyo_e"
    case inkWash = "ink_wash"
    case gongbi = "gongbi"
    case monetPrism = "monet_prism"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cinematicPhoto:  return L10n.pick(zh: "实景", zhHant: "實景", en: "Photo")
        case .easternShanShui: return L10n.pick(zh: "莫奈", zhHant: "莫內", en: "Monet")
        case .liquidGlass:     return L10n.pick(zh: "玻璃", zhHant: "玻璃", en: "Glass")
        case .thangka:         return L10n.pick(zh: "唐卡", zhHant: "唐卡", en: "Thangka")
        case .ukiyoE:          return L10n.pick(zh: "浮世绘", zhHant: "浮世繪", en: "Ukiyo-e")
        case .inkWash:         return L10n.pick(zh: "齐白石", zhHant: "齊白石", en: "Qi Baishi")
        case .gongbi:          return L10n.pick(zh: "工笔", zhHant: "工筆", en: "Gongbi")
        case .monetPrism:      return L10n.pick(zh: "琉璃莫奈", zhHant: "琉璃莫內", en: "Prism Monet")
        }
    }
}

enum ThangkaSubStyle: String, Codable, CaseIterable, Identifiable {
    case karmaGadri  = "karma_gadri"   // 1. 藻井金唐 · 盛彩重金 (Polychrome Zaojing Mandala + V1 Mineral Mountain)
    case royalLapis  = "royal_lapis"   // 2. 坛城青金 · 暮色宝盖 (Deep Lapis Zaojing Mandala + Gold Filigree)
    case brocadeWave = "brocade_wave"  // 3. 描金黑唐 · 极夜藻井 (Obsidian Lacquer Black-Gold Zaojing Engraving)

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .karmaGadri:  return L10n.pick(zh: "藻井金唐", zhHant: "藻井金唐", en: "Zaojing")
        case .royalLapis:  return L10n.pick(zh: "坛城青金", zhHant: "壇城青金", en: "Mandala")
        case .brocadeWave: return L10n.pick(zh: "描金黑唐", zhHant: "描金黑唐", en: "Nag-thang")
        }
    }
}

enum ThangkaHaloPattern: String, Codable, CaseIterable, Identifiable {
    case lotus     = "lotus"       // 1. 十六瓣对称仰莲 (16-petal pointed ogee Tibetan lotus)
    case pearlBelt = "pearl_belt"  // 2. 四十八颗金刚连珠 (48-bead Vajra Mani pearl belt)
    case ruyiArch  = "ruyi_arch"   // 3. 二十四瓣如意宝冠 (24-petal scalloped Ru-yi lotus arch crown)
    case sunburst  = "sunburst"    // 4. 七十二道泥金微芒 (72 silk-fine feathered golden sunbeams)

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lotus:     return L10n.pick(zh: "仰莲", zhHant: "仰蓮", en: "Lotus")
        case .pearlBelt: return L10n.pick(zh: "连珠", zhHant: "連珠", en: "Pearls")
        case .ruyiArch:  return L10n.pick(zh: "如意", zhHant: "如意", en: "Ru-yi")
        case .sunburst:  return L10n.pick(zh: "金芒", zhHant: "金芒", en: "Rays")
        }
    }
}

enum EmptyPeakStyle: String, Codable, CaseIterable, Identifiable {
    case frostedSnow  = "frosted_snow"
    case hollowWire   = "hollow_wire"
    case obsidianVoid = "obsidian_void"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .frostedSnow:  return L10n.pick(zh: "冷霜暗雪", zhHant: "冷霜暗雪", en: "Frosted")
        case .hollowWire:   return L10n.pick(zh: "镂空山骨", zhHant: "鏤空山骨", en: "Wireframe")
        case .obsidianVoid: return L10n.pick(zh: "黑曜剪影", zhHant: "黑曜剪影", en: "Obsidian")
        }
    }
}

enum CelestialAccentStyle: String, Codable, CaseIterable, Identifiable {
    case starrySky = "starry_sky"
    case sunAndMoon = "sun_and_moon"
    case minimal = "minimal"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .starrySky:  return L10n.pick(zh: "高原星空", zhHant: "高原星空", en: "Starry Sky")
        case .sunAndMoon: return L10n.pick(zh: "旭日弯月", zhHant: "旭日彎月", en: "Sun & Moon")
        case .minimal:    return L10n.pick(zh: "纯净无扰", zhHant: "純淨無擾", en: "Minimal")
        }
    }
}

enum DialVisualTheme: String, Codable, CaseIterable, Identifiable {
    case meiliPortholeB = "meili_porthole_b"
    case shanShuiC      = "shan_shui_c"
    case liquidGlassD   = "liquid_glass_d"
    case thangkaE       = "thangka_e"
    case ukiyoEF        = "ukiyo_e_f"
    case inkWashG       = "ink_wash_g"
    case gongbiH        = "gongbi_h"
    case monetPrismH    = "monet_prism_h"

    var id: String { rawValue }

    var shortBadge: String {
        switch self {
        case .meiliPortholeB: return L10n.pick(zh: "A 实景", zhHant: "A 實景", en: "A Photo")
        case .shanShuiC:      return L10n.pick(zh: "B 莫奈", zhHant: "B 莫內", en: "B Monet")
        case .liquidGlassD:   return L10n.pick(zh: "C 玻璃", zhHant: "C 玻璃", en: "C Glass")
        case .thangkaE:       return L10n.pick(zh: "D 唐卡", zhHant: "D 唐卡", en: "D Thangka")
        case .ukiyoEF:        return L10n.pick(zh: "E 浮世绘", zhHant: "E 浮世繪", en: "E Ukiyo-e")
        case .inkWashG:       return L10n.pick(zh: "F 齐白石", zhHant: "F 齊白石", en: "F Qi Baishi")
        case .gongbiH:        return L10n.pick(zh: "G 工笔", zhHant: "G 工筆", en: "G Gongbi")
        case .monetPrismH:    return L10n.pick(zh: "H 琉璃莫奈", zhHant: "H 琉璃莫內", en: "H Prism Monet")
        }
    }

    var shortCode: String {
        switch self {
        case .meiliPortholeB: return "A"
        case .shanShuiC:      return "B"
        case .liquidGlassD:   return "C"
        case .thangkaE:       return "D"
        case .ukiyoEF:        return "E"
        case .inkWashG:       return "F"
        case .gongbiH:        return "G"
        case .monetPrismH:    return "H"
        }
    }

    var next: DialVisualTheme {
        switch self {
        case .meiliPortholeB: return .shanShuiC
        case .shanShuiC:      return .liquidGlassD
        case .liquidGlassD:   return .thangkaE
        case .thangkaE:       return .ukiyoEF
        case .ukiyoEF:        return .inkWashG
        case .inkWashG:       return .gongbiH
        case .gongbiH:        return .monetPrismH
        case .monetPrismH:    return .meiliPortholeB
        }
    }
}

struct WidgetStyleMix: Codable, Equatable {
    var peak: FamousMountainPeak = .meili
    var frameShape: FrameShapeStyle = .circle
    var renderStyle: MountainRenderStyle = .cinematicPhoto
    var emptyStyle: EmptyPeakStyle = .frostedSnow
    var celestialStyle: CelestialAccentStyle = .starrySky
    var glassOpacity: Double = 0.32      // 0.00 (crystal clear) ... 1.00 (velvety frost)
    var glassRefraction: Double = 0.65   // 0.00 (flat glass) ... 0.50 (Control Center) ... 1.00 (strong liquid lensing)
    var glassDarkness: Double = 0.42     // 0.00 (sheer crystal) ... 0.42 (Control Center dark) ... 1.00 (deep obsidian)
    var showLightBlade: Bool = true      // Optional whisper-subtle horizontal alpenglow dividing shimmer
    var thangkaStyle: ThangkaSubStyle = .karmaGadri
    var thangkaHaloPattern: ThangkaHaloPattern = .lotus

    enum CodingKeys: String, CodingKey {
        case peak, frameShape, renderStyle, emptyStyle, celestialStyle, glassOpacity, glassRefraction, glassDarkness, showLightBlade, thangkaStyle, thangkaHaloPattern
    }

    init(
        peak: FamousMountainPeak = .meili,
        frameShape: FrameShapeStyle = .circle,
        renderStyle: MountainRenderStyle = .cinematicPhoto,
        emptyStyle: EmptyPeakStyle = .frostedSnow,
        celestialStyle: CelestialAccentStyle = .starrySky,
        glassOpacity: Double = 0.32,
        glassRefraction: Double = 0.65,
        glassDarkness: Double = 0.42,
        showLightBlade: Bool = true,
        thangkaStyle: ThangkaSubStyle = .karmaGadri,
        thangkaHaloPattern: ThangkaHaloPattern = .lotus
    ) {
        self.peak = peak
        self.frameShape = frameShape
        self.renderStyle = renderStyle
        self.emptyStyle = emptyStyle
        self.celestialStyle = celestialStyle
        self.glassOpacity = glassOpacity
        self.glassRefraction = glassRefraction
        self.glassDarkness = glassDarkness
        self.showLightBlade = showLightBlade
        self.thangkaStyle = thangkaStyle
        self.thangkaHaloPattern = thangkaHaloPattern
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Safely fall back to .meili if an older config references a removed peak rawValue
        peak = (try? c.decodeIfPresent(FamousMountainPeak.self, forKey: .peak)) ?? .meili
        frameShape = try c.decodeIfPresent(FrameShapeStyle.self, forKey: .frameShape) ?? .circle
        if let rawStyle = try? c.decodeIfPresent(String.self, forKey: .renderStyle), rawStyle == "bauhaus" {
            renderStyle = .monetPrism
        } else {
            renderStyle = (try? c.decodeIfPresent(MountainRenderStyle.self, forKey: .renderStyle)) ?? .cinematicPhoto
        }
        emptyStyle = try c.decodeIfPresent(EmptyPeakStyle.self, forKey: .emptyStyle) ?? .frostedSnow
        celestialStyle = try c.decodeIfPresent(CelestialAccentStyle.self, forKey: .celestialStyle) ?? .starrySky
        glassOpacity = try c.decodeIfPresent(Double.self, forKey: .glassOpacity) ?? 0.32
        glassRefraction = try c.decodeIfPresent(Double.self, forKey: .glassRefraction) ?? 0.65
        glassDarkness = try c.decodeIfPresent(Double.self, forKey: .glassDarkness) ?? 0.42
        showLightBlade = try c.decodeIfPresent(Bool.self, forKey: .showLightBlade) ?? true
        thangkaStyle = (try? c.decodeIfPresent(ThangkaSubStyle.self, forKey: .thangkaStyle)) ?? .karmaGadri
        thangkaHaloPattern = (try? c.decodeIfPresent(ThangkaHaloPattern.self, forKey: .thangkaHaloPattern)) ?? .lotus
    }

    static func preset(
        _ theme: DialVisualTheme,
        peak: FamousMountainPeak? = nil,
        glassOpacity: Double = 0.32,
        glassRefraction: Double = 0.65,
        glassDarkness: Double = 0.42,
        showLightBlade: Bool = true,
        thangkaStyle: ThangkaSubStyle = .karmaGadri,
        thangkaHaloPattern: ThangkaHaloPattern = .lotus
    ) -> WidgetStyleMix {
        switch theme {
        case .meiliPortholeB:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .circle,
                renderStyle: .cinematicPhoto,
                emptyStyle: .frostedSnow,
                celestialStyle: .starrySky,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .shanShuiC:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .squircle,
                renderStyle: .easternShanShui,
                emptyStyle: .frostedSnow,
                celestialStyle: .sunAndMoon,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .liquidGlassD:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .squircle,
                renderStyle: .liquidGlass,
                emptyStyle: .frostedSnow,
                celestialStyle: .starrySky,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .thangkaE:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .tallCard,
                renderStyle: .thangka,
                emptyStyle: .hollowWire,
                celestialStyle: .sunAndMoon,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .ukiyoEF:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .squircle,
                renderStyle: .ukiyoE,
                emptyStyle: .frostedSnow,
                celestialStyle: .sunAndMoon,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .inkWashG:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .squircle,
                renderStyle: .inkWash,
                emptyStyle: .frostedSnow,
                celestialStyle: .sunAndMoon,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .gongbiH:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .tallCard,
                renderStyle: .gongbi,
                emptyStyle: .frostedSnow,
                celestialStyle: .sunAndMoon,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        case .monetPrismH:
            return WidgetStyleMix(
                peak: peak ?? .meili,
                frameShape: .squircle,
                renderStyle: .monetPrism,
                emptyStyle: .frostedSnow,
                celestialStyle: .sunAndMoon,
                glassOpacity: glassOpacity,
                glassRefraction: glassRefraction,
                glassDarkness: glassDarkness,
                showLightBlade: showLightBlade,
                thangkaStyle: thangkaStyle,
                thangkaHaloPattern: thangkaHaloPattern
            )
        }
    }

    /// Best matching preset badge (nil if custom mix-and-match!)
    var matchedPreset: DialVisualTheme? {
        for preset in DialVisualTheme.allCases {
            let p = Self.preset(preset, peak: peak)
            if p.frameShape == frameShape &&
               p.renderStyle == renderStyle &&
               p.emptyStyle == emptyStyle &&
               p.celestialStyle == celestialStyle {
                return preset
            }
        }
        return nil
    }

    var shortLabel: String {
        if let m = matchedPreset { return m.shortCode }
        return "M" // Mix!
    }
}

// MARK: - Per-Widget Desktop Instance Configuration (Multi-Widget Support!)

struct WidgetInstanceConfig: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var selectedGroupId: String = "gemini"
    var primaryWindow: PrimaryMetricWindow = .fiveHour
    var windowLayer: DesktopWindowLayer = .desktopPinned
    var style: WidgetStyleMix = .preset(.meiliPortholeB, peak: .meili)
    var originX: Double? = nil
    var originY: Double? = nil
    var demoOverridePercent: Double? = nil
    var platform: AppEditionFlavor? = nil
}

// MARK: - Drive State & Quota Domain Models

enum FSDDriveState: String, Codable {
    case engagedOptimal = "ENGAGED_OPTIMAL"
    case cruisingModerate = "CRUISING_MODERATE"
    case takeoverWarning = "TAKEOVER_WARNING"
    case criticalDisengage = "CRITICAL_DISENGAGE"
    case signalLost = "SIGNAL_LOST"

    var shortLabel: String {
        switch self {
        case .engagedOptimal: return "ENGAGED"
        case .cruisingModerate: return "CRUISE"
        case .takeoverWarning: return "LOW"
        case .criticalDisengage: return "ALERT"
        case .signalLost: return "NO SIGNAL"
        }
    }
}

struct QuotaBucket: Codable, Identifiable, Equatable {
    var id: String
    var windowLabel: String
    var remainingFraction: Double
    var resetTime: Date?
    var resetInSeconds: Double?
    var descriptionText: String?
    var disabled: Bool

    var clampedFraction: Double {
        min(max(remainingFraction, 0.0), 1.0)
    }

    func formattedResetCountdown(now: Date = Date()) -> String {
        // Untouched 100% buckets from Antigravity return epoch 1970-01-01 / resetInSeconds == 0
        if let resetTime = resetTime, resetTime.timeIntervalSince1970 < 946684800 {
            return clampedFraction >= 0.999 ? "FULL" : "--"
        }
        let secs: Double
        if let resetTime = resetTime {
            secs = max(0, resetTime.timeIntervalSince(now))
        } else if let r = resetInSeconds {
            if r <= 0 && clampedFraction >= 0.999 { return "FULL" }
            secs = max(0, r)
        } else {
            return "--"
        }
        if secs < 60 { return clampedFraction >= 0.999 ? "FULL" : "\(Int(secs))s" }
        let totalMinutes = Int(secs / 60)
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let mins = totalMinutes % 60
        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(mins)m" }
        return "\(mins)m"
    }
}

enum AppEditionFlavor: String, Codable, CaseIterable, Identifiable {
    case universal
    case antigravity
    case claude
    case codex
    case grok
    case workbuddy
    case muse
    case doubao

    var id: String { rawValue }

    static var current: AppEditionFlavor {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GMTAEditionFlavor") as? String,
           let parsed = AppEditionFlavor(rawValue: raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            return parsed
        }
        return .universal
    }

    var displayTitle: String {
        switch self {
        case .universal:   return L10n.pick(zh: "全部平台", zhHant: "全部平台", en: "All Platforms")
        case .antigravity: return "Antigravity"
        case .claude:      return "Claude Code"
        case .codex:       return "Codex"
        case .grok:        return "Grok"
        case .workbuddy:   return "WorkBuddy"
        case .muse:        return "Muse"
        case .doubao:      return L10n.pick(zh: "豆包工作", zhHant: "豆包工作", en: "Doubao Work")
        }
    }

    var shortLabel: String {
        switch self {
        case .universal:   return L10n.pick(zh: "全部", zhHant: "全部", en: "All")
        case .antigravity: return "AGY"
        case .claude:      return "Claude"
        case .codex:       return "Codex"
        case .grok:        return "Grok"
        case .workbuddy:   return "WorkBuddy"
        case .muse:        return "Muse"
        case .doubao:      return L10n.pick(zh: "豆包工作", zhHant: "豆包工作", en: "Doubao")
        }
    }

    var defaultGroupId: String {
        switch self {
        case .universal, .antigravity: return "gemini"
        case .claude:                  return "claude"
        case .codex:                   return "codex"
        case .grok:                    return "grok"
        case .workbuddy:               return "workbuddy"
        case .muse:                    return "muse"
        case .doubao:                  return "doubao"
        }
    }

    var defaultGroupCode: String {
        switch self {
        case .universal, .antigravity: return "GEMINI"
        case .claude:                  return "CLAUDE"
        case .codex:                   return "CODEX"
        case .grok:                    return "GROK"
        case .workbuddy:               return "WORKBUDDY"
        case .muse:                    return "MUSE"
        case .doubao:                  return "DOUBAO"
        }
    }

    var connectHint: String {
        switch self {
        case .universal:
            return L10n.pick(
                zh: "点「一键接入」自动扫描本机已安装的 Agent（CodexBar / Magpie / Claude / Codex / WorkBuddy / Muse / 豆包工作 / agy）。",
                zhHant: "點擊「一鍵接入」自動掃描本機已安裝的 Agent（CodexBar / Magpie / Claude / Codex / WorkBuddy / Muse / 豆包工作 / agy）。",
                en: "Click 'Auto-Connect' to scan installed agents (CodexBar / Magpie / Claude / Codex / WorkBuddy / Muse / Doubao / agy)."
            )
        case .antigravity:
            return L10n.pick(
                zh: "在终端运行 agy 完成 Google OAuth 登录即可自动推送（已自动继承 macOS 系统代理）。",
                zhHant: "在終端機執行 agy 完成 Google OAuth 登入即可自動推送（已自動繼承 macOS 系統代理）。",
                en: "Run 'agy' in Terminal to sign in with Google OAuth for auto-sync (inherits macOS system proxy)."
            )
        case .claude:
            return L10n.pick(
                zh: "点「一键接入」自动挂接 Claude Code statusLine，或安装 CodexBar 实时同步。",
                zhHant: "點擊「一鍵接入」自動掛接 Claude Code statusLine，或安裝 CodexBar 即時同步。",
                en: "Click 'Auto-Connect' to attach Claude Code statusLine, or install CodexBar for live sync."
            )
        case .codex:
            return L10n.pick(
                zh: "启动过 Codex CLI 后自动直读 ~/.codex/sessions 日志，也可通过 CodexBar 同步。",
                zhHant: "啟動過 Codex CLI 後自動直讀 ~/.codex/sessions 日誌，亦可透過 CodexBar 同步。",
                en: "Reads ~/.codex/sessions logs automatically after running Codex CLI, or syncs via CodexBar."
            )
        case .grok:
            return L10n.pick(
                zh: "安装并启用 CodexBar（codexbar config enable --provider grok）即可自动同步。",
                zhHant: "安裝並啟用 CodexBar（codexbar config enable --provider grok）即可自動同步。",
                en: "Install and enable CodexBar (codexbar config enable --provider grok) for automatic sync."
            )
        case .workbuddy:
            return L10n.pick(
                zh: "点「一键接入」自动挂接 WorkBuddy / CodeBuddy Code statusLine 推流。",
                zhHant: "點擊「一鍵接入」自動掛接 WorkBuddy / CodeBuddy Code statusLine 推流。",
                en: "Click 'Auto-Connect' to attach the WorkBuddy / CodeBuddy Code statusLine stream."
            )
        case .muse:
            return L10n.pick(
                zh: "终端运行 muse login 登录 Muse Code（1.4.13+）后自动通过 muse usage --json 0-Token 同步，也支持 CodexBar。",
                zhHant: "終端機執行 muse login 登入 Muse Code（1.4.13+）後自動透過 muse usage --json 0-Token 同步，亦支援 CodexBar。",
                en: "Run 'muse login' in Terminal (Muse Code 1.4.13+) for automatic 0-token sync via 'muse usage --json', or use CodexBar."
            )
        case .doubao:
            return L10n.pick(
                zh: "支持通过 CodexBar / arkcli 或 Magpie（doubao 插件）同步，或在 ~/.config/agy-fsd-dial/doubao_cookie.txt 填入豆包工作只读网页 Cookie。",
                zhHant: "支援透過 CodexBar / arkcli 或 Magpie（doubao 外掛）同步，或在 ~/.config/agy-fsd-dial/doubao_cookie.txt 填入豆包工作唯讀網頁 Cookie。",
                en: "Sync via CodexBar / arkcli or Magpie (doubao plugin), or save a read-only Doubao Work web Cookie in ~/.config/agy-fsd-dial/doubao_cookie.txt."
            )
        }
    }

    func matches(_ group: ModelQuotaGroup) -> Bool {
        if self == .universal { return true }
        let p = (group.provider ?? "").lowercased()
        let gid = group.id.lowercased()
        let name = group.displayName.lowercased()
        switch self {
        case .universal:
            return true
        case .antigravity:
            return p == "antigravity" || gid == "gemini" || gid == "gemini_flash" || gid == "3p" || name.contains("antigravity") || name.contains("gemini")
        case .claude:
            return p == "claude" || gid == "claude" || (name.contains("claude") && p != "antigravity" && gid != "3p")
        case .codex:
            return p == "codex" || gid == "codex" || name.contains("codex")
        case .grok:
            return p == "grok" || gid == "grok" || name.contains("grok")
        case .workbuddy:
            return p == "workbuddy" || gid == "workbuddy" || name.contains("workbuddy") || name.contains("codebuddy")
        case .muse:
            return p == "muse" || gid == "muse" || name.contains("muse")
        case .doubao:
            return p == "doubao" || gid == "doubao" || name.contains("doubao") || name.contains("豆包")
        }
    }
}

struct ModelQuotaGroup: Codable, Identifiable, Equatable {
    var id: String
    var displayName: String
    var shortCode: String
    var sprintBucket: QuotaBucket?
    var weeklyBucket: QuotaBucket?
    var provider: String? = nil
    var updatedAt: Date? = nil

    var primaryFraction: Double {
        if let s = sprintBucket, let w = weeklyBucket {
            return min(s.clampedFraction, w.clampedFraction)
        }
        return sprintBucket?.clampedFraction ?? weeklyBucket?.clampedFraction ?? 0.0
    }

    var sprintFraction: Double {
        sprintBucket?.clampedFraction ?? primaryFraction
    }

    var weeklyFraction: Double {
        weeklyBucket?.clampedFraction ?? primaryFraction
    }
}

struct QuotaSnapshot: Codable, Equatable {
    var timestamp: Date
    var sourceLabel: String
    var isSynthetic: Bool
    var planTier: String
    var accountEmail: String? = nil
    var aiCreditsRemaining: Double?
    var useG1Credits: Bool
    var groups: [ModelQuotaGroup]
    var parseSchema: String
    var valid: Bool
    var invalidReason: String?

    static func emptyInvalid(source: String, reason: String) -> QuotaSnapshot {
        QuotaSnapshot(
            timestamp: Date(),
            sourceLabel: source,
            isSynthetic: false,
            planTier: "Antigravity",
            accountEmail: nil,
            aiCreditsRemaining: nil,
            useG1Credits: false,
            groups: [],
            parseSchema: "none",
            valid: false,
            invalidReason: reason
        )
    }
}

// MARK: - Global App Config (Shared Telemetry + Array of Desktop Widget Instances)

struct DialConfig: Codable, Equatable {
    var configId: String = "alpenglow-multi-v3"
    var sourceMode: TelemetrySourceMode = .liveFile
    var filterMode: ControlFilterMode = .fsdCybernetic
    var selectedGroupId: String = "gemini" // used by headless experiment controller
    var snapshotFilePath: String = DialPaths.defaultSnapshotPath
    var customCommand: String = ""
    var pollIntervalSeconds: Double = 10.0
    var staleThresholdSeconds: Double = 604800.0 // 7d weekly-bucket validity so overnight/passive agent snapshots stay visible
    var emaAlpha: Double = 0.35
    var hysteresisBand: Double = 0.03
    var warnThreshold: Double = 0.25
    var criticalThreshold: Double = 0.10
    var moderateThreshold: Double = 0.50
    var loggingEnabled: Bool = true
    var showMenuBarIcon: Bool = true
    var activePlatform: AppEditionFlavor = AppEditionFlavor.current
    var language: AppLanguagePreference = .system
    var skippedUpdateVersion: String? = nil
    var dismissedUpdatePushId: String? = nil
    var widgets: [WidgetInstanceConfig] = [WidgetInstanceConfig()]

    enum CodingKeys: String, CodingKey {
        case configId, sourceMode, filterMode, selectedGroupId, snapshotFilePath, customCommand
        case pollIntervalSeconds, staleThresholdSeconds, emaAlpha, hysteresisBand
        case warnThreshold, criticalThreshold, moderateThreshold, loggingEnabled, showMenuBarIcon
        case activePlatform, language, skippedUpdateVersion, dismissedUpdatePushId, widgets
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        configId = try c.decodeIfPresent(String.self, forKey: .configId) ?? "alpenglow-multi-v3"
        sourceMode = try c.decodeIfPresent(TelemetrySourceMode.self, forKey: .sourceMode) ?? .liveFile
        filterMode = try c.decodeIfPresent(ControlFilterMode.self, forKey: .filterMode) ?? .fsdCybernetic
        selectedGroupId = try c.decodeIfPresent(String.self, forKey: .selectedGroupId) ?? "gemini"
        let rawSnapPath = try c.decodeIfPresent(String.self, forKey: .snapshotFilePath) ?? DialPaths.defaultSnapshotPath
        if rawSnapPath.hasSuffix("/.config/agy-fsd-dial/quota_snapshot.json") && !rawSnapPath.hasPrefix(NSHomeDirectory()) {
            snapshotFilePath = DialPaths.defaultSnapshotPath
        } else {
            snapshotFilePath = rawSnapPath
        }
        customCommand = try c.decodeIfPresent(String.self, forKey: .customCommand) ?? ""
        pollIntervalSeconds = try c.decodeIfPresent(Double.self, forKey: .pollIntervalSeconds) ?? 10.0
        staleThresholdSeconds = try c.decodeIfPresent(Double.self, forKey: .staleThresholdSeconds) ?? 604800.0
        emaAlpha = try c.decodeIfPresent(Double.self, forKey: .emaAlpha) ?? 0.35
        hysteresisBand = try c.decodeIfPresent(Double.self, forKey: .hysteresisBand) ?? 0.03
        warnThreshold = try c.decodeIfPresent(Double.self, forKey: .warnThreshold) ?? 0.25
        criticalThreshold = try c.decodeIfPresent(Double.self, forKey: .criticalThreshold) ?? 0.10
        moderateThreshold = try c.decodeIfPresent(Double.self, forKey: .moderateThreshold) ?? 0.50
        loggingEnabled = try c.decodeIfPresent(Bool.self, forKey: .loggingEnabled) ?? true
        showMenuBarIcon = try c.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true
        activePlatform = try c.decodeIfPresent(AppEditionFlavor.self, forKey: .activePlatform) ?? AppEditionFlavor.current
        language = try c.decodeIfPresent(AppLanguagePreference.self, forKey: .language) ?? .system
        skippedUpdateVersion = try c.decodeIfPresent(String.self, forKey: .skippedUpdateVersion)
        dismissedUpdatePushId = try c.decodeIfPresent(String.self, forKey: .dismissedUpdatePushId)
        widgets = try c.decodeIfPresent([WidgetInstanceConfig].self, forKey: .widgets) ?? [WidgetInstanceConfig()]
    }
}

struct TelemetryOutput: Codable, Equatable {
    var displayedSprintFraction: Double
    var displayedWeeklyFraction: Double
    var rawSprintFraction: Double
    var rawWeeklyFraction: Double
    var burnRatePerHour: Double
    var estimatedMinutesToEmpty: Double?
    var steeringCurvature: Double
    var driveState: FSDDriveState
    var isStale: Bool
    var isSynthetic: Bool
}

struct EventValidity: Codable, Equatable {
    var valid: Bool
    var reason: String
}

struct TelemetryEventRecord: Codable {
    var runId: String
    var configId: String
    var sampleOrEventId: Int
    var monotonicTimeSeconds: Double
    var wallTimestampISO8601: String
    var inputRaw: [String: Double]
    var features: [String: Double]
    var stateBefore: String
    var decision: String
    var decisionReason: String
    var stateAfter: String
    var output: [String: Double]
    var validity: EventValidity
    var optionalUserLabel: String?

    enum CodingKeys: String, CodingKey {
        case runId = "run_id"
        case configId = "config_id"
        case sampleOrEventId = "sample_or_event_id"
        case monotonicTimeSeconds = "monotonic_time_seconds"
        case wallTimestampISO8601 = "wall_timestamp_iso8601"
        case inputRaw = "input_raw"
        case features = "features"
        case stateBefore = "state_before"
        case decision = "decision"
        case decisionReason = "decision_reason"
        case stateAfter = "state_after"
        case output = "output"
        case validity = "validity"
        case optionalUserLabel = "optional_user_label"
    }
}

enum DialPaths {
    static var configDir: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/.config/agy-fsd-dial"
    }

    static var defaultSnapshotPath: String { "\(configDir)/quota_snapshot.json" }
    static var configFilePath: String { "\(configDir)/config.json" }
    static var logDir: String { "\(configDir)/logs" }
    static var defaultEventsLogPath: String { "\(logDir)/events.jsonl" }

    static func ensureDirectories() {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: configDir, withIntermediateDirectories: true)
        try? fm.createDirectory(atPath: logDir, withIntermediateDirectories: true)
    }
}

// MARK: - Multi-Schema Antigravity Quota JSON Parser

enum AntigravityQuotaParser {
    private static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoBasic: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseDate(_ value: Any?) -> Date? {
        if let num = doubleVal(value), num > 0 {
            let secs = num > 100_000_000_000 ? (num / 1000.0) : num
            return Date(timeIntervalSince1970: secs)
        }
        guard let str = value as? String, !str.isEmpty else { return nil }
        return isoWithFractional.date(from: str) ?? isoBasic.date(from: str)
    }

    static func parse(data: Data, sourceLabel: String, now: Date = Date()) -> QuotaSnapshot {
        guard let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return .emptyInvalid(source: sourceLabel, reason: "invalid_json_object")
        }

        let synthetic = (raw["synthetic"] as? Bool) ?? (raw["is_synthetic"] as? Bool) ?? false
        let planTier = (raw["plan_tier"] as? String) ?? (raw["planTier"] as? String) ?? "Multi-Agent Hub"
        let accountEmail = (raw["email"] as? String) ?? (raw["account_email"] as? String)
        let useG1 = (raw["useG1Credits"] as? Bool) ?? (raw["use_g1_credits"] as? Bool) ?? false
        let credits = doubleVal(raw["ai_credits"]) ?? doubleVal(raw["aiCredits"]) ?? doubleVal(raw["remaining_credits"])
        let snapshotTime = parseDate(raw["timestamp"]) ?? parseDate(raw["updated_at"]) ?? now

        // Schema 1: Unified Multi-Agent / Antigravity Quota Summary (response.groups[])
        let summaryRoot = (raw["response"] as? [String: Any]) ?? (raw["summary"] as? [String: Any]) ?? raw
        if let rawGroups = summaryRoot["groups"] as? [[String: Any]], !rawGroups.isEmpty {
            var groups: [ModelQuotaGroup] = []
            for g in rawGroups {
                let rawId = (g["id"] as? String) ?? ""
                let name = (g["displayName"] as? String) ?? (g["display_name"] as? String) ?? (g["name"] as? String) ?? (rawId.isEmpty ? "Quota" : rawId)
                let provider = (g["provider"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let groupUpdatedAt = parseDate(g["updatedAt"] ?? g["updated_at"])
                let id = normalizeSummaryGroupId(rawId: rawId, displayName: name, provider: provider)
                let shortCode = deriveShortCode(id: id, displayName: name, provider: provider)
                let rawBuckets = (g["buckets"] as? [[String: Any]]) ?? []
                var sprint: QuotaBucket?
                var weekly: QuotaBucket?
                for b in rawBuckets {
                    let remDict = b["remaining"] as? [String: Any]
                    let nestedFrac = doubleVal(remDict?["remainingFraction"])
                        ?? doubleVal(remDict?["remaining_fraction"])
                        ?? ((remDict?["case"] as? String) == "remainingFraction" ? doubleVal(remDict?["value"]) : nil)
                    guard let frac = doubleVal(b["remainingFraction"]) ?? doubleVal(b["remaining_fraction"]) ?? nestedFrac else { continue }
                    let bid = (b["bucketId"] as? String) ?? (b["bucket_id"] as? String) ?? (b["id"] as? String) ?? "\(id)-bucket"
                    let bname = (b["displayName"] as? String) ?? (b["name"] as? String) ?? bid
                    let window = (b["window"] as? String) ?? inferWindow(bucketId: "\(bid) \(bname)")
                    let bucket = QuotaBucket(
                        id: bid,
                        windowLabel: window,
                        remainingFraction: frac,
                        resetTime: parseDate(b["resetTime"] ?? b["reset_time"]),
                        resetInSeconds: doubleVal(b["resetInSeconds"] ?? b["reset_in_seconds"]),
                        descriptionText: b["description"] as? String,
                        disabled: (b["disabled"] as? Bool) ?? false
                    )
                    let lowWin = "\(window) \(bid) \(bname)".lowercased()
                    if lowWin.contains("7d") || lowWin.contains("week") {
                        weekly = bucket
                    } else if lowWin.contains("30d") || lowWin.contains("month") || lowWin.contains("1m") {
                        if weekly == nil { weekly = bucket }
                    } else if lowWin.contains("5h") || lowWin.contains("session") {
                        sprint = bucket
                    } else if sprint == nil {
                        sprint = bucket
                    } else {
                        weekly = bucket
                    }
                }
                if sprint != nil || weekly != nil {
                    groups.append(ModelQuotaGroup(
                        id: id,
                        displayName: name,
                        shortCode: shortCode,
                        sprintBucket: sprint,
                        weeklyBucket: weekly,
                        provider: provider,
                        updatedAt: groupUpdatedAt
                    ))
                }
            }
            if !groups.isEmpty {
                return QuotaSnapshot(timestamp: snapshotTime, sourceLabel: sourceLabel, isSynthetic: synthetic, planTier: planTier, accountEmail: accountEmail, aiCreditsRemaining: credits, useG1Credits: useG1, groups: groups, parseSchema: "antigravity_quota_summary", valid: true, invalidReason: nil)
            }
        }

        // Schema 2: Antigravity CLI Statusline JSON
        if let quotaDict = raw["quota"] as? [String: Any], !quotaDict.isEmpty {
            var grouped: [String: (name: String, sprint: QuotaBucket?, weekly: QuotaBucket?)] = [:]
            var extractedCredits = credits
            for (bucketId, value) in quotaDict {
                guard let entry = value as? [String: Any] else { continue }
                if bucketId.lowercased().contains("credit") {
                    if let amt = doubleVal(entry["remaining_amount"]) ?? doubleVal(entry["remaining_fraction"]) {
                        extractedCredits = amt
                    }
                    continue
                }
                guard let frac = doubleVal(entry["remaining_fraction"]) ?? doubleVal(entry["remainingFraction"]) else { continue }
                let lower = bucketId.lowercased()
                let groupKey: String
                let groupName: String
                if lower.contains("flash") {
                    groupKey = "gemini_flash"; groupName = "Gemini Flash"
                } else if lower.contains("gemini") || lower.contains("pro") || lower.contains("neon") || lower.contains("argon") {
                    groupKey = "gemini"; groupName = "Gemini Models"
                } else if lower.contains("3p") || lower.contains("claude") || lower.contains("gpt") {
                    groupKey = "3p"; groupName = "Claude & GPT (3P)"
                } else {
                    groupKey = bucketId.components(separatedBy: CharacterSet(charactersIn: "-_")).first ?? bucketId
                    groupName = groupKey.capitalized
                }
                let isWeekly = lower.contains("week") || lower.contains("7d")
                let bucket = QuotaBucket(
                    id: bucketId,
                    windowLabel: isWeekly ? "7d" : "5h",
                    remainingFraction: frac,
                    resetTime: parseDate(entry["reset_time"] ?? entry["resetTime"]),
                    resetInSeconds: doubleVal(entry["reset_in_seconds"] ?? entry["resetInSeconds"]),
                    descriptionText: entry["description"] as? String,
                    disabled: (entry["disabled"] as? Bool) ?? false
                )
                var current = grouped[groupKey] ?? (groupName, nil, nil)
                if isWeekly { current.weekly = bucket } else { current.sprint = bucket }
                grouped[groupKey] = current
            }
            let orderedGroups = grouped.keys.sorted().compactMap { key -> ModelQuotaGroup? in
                guard let item = grouped[key] else { return nil }
                return ModelQuotaGroup(id: key, displayName: item.name, shortCode: deriveShortCode(id: key, displayName: item.name, provider: "antigravity"), sprintBucket: item.sprint, weeklyBucket: item.weekly, provider: "antigravity", updatedAt: snapshotTime)
            }
            if !orderedGroups.isEmpty {
                return QuotaSnapshot(timestamp: snapshotTime, sourceLabel: sourceLabel, isSynthetic: synthetic, planTier: planTier, accountEmail: accountEmail, aiCreditsRemaining: extractedCredits, useG1Credits: useG1, groups: orderedGroups, parseSchema: "antigravity_cli_statusline", valid: true, invalidReason: nil)
            }
        }

        // Schema 3: Legacy clientModelConfigs
        if let userStatus = raw["userStatus"] as? [String: Any],
           let cascade = userStatus["cascadeModelConfigData"] as? [String: Any],
           let configs = cascade["clientModelConfigs"] as? [[String: Any]] {
            var groups: [ModelQuotaGroup] = []
            for cfg in configs {
                guard let quotaInfo = cfg["quotaInfo"] as? [String: Any],
                      let frac = doubleVal(quotaInfo["remainingFraction"]) else { continue }
                let label = (cfg["label"] as? String) ?? "Model"
                let id = label.lowercased().replacingOccurrences(of: " ", with: "_")
                let bucket = QuotaBucket(id: "\(id)-5h", windowLabel: "5h", remainingFraction: frac, resetTime: parseDate(quotaInfo["resetTime"]), resetInSeconds: nil, descriptionText: nil, disabled: false)
                groups.append(ModelQuotaGroup(id: id, displayName: label, shortCode: deriveShortCode(id: id, displayName: label, provider: "antigravity"), sprintBucket: bucket, weeklyBucket: nil, provider: "antigravity", updatedAt: snapshotTime))
            }
            if !groups.isEmpty {
                let statusEmail = accountEmail ?? (userStatus["email"] as? String)
                return QuotaSnapshot(timestamp: snapshotTime, sourceLabel: sourceLabel, isSynthetic: synthetic, planTier: planTier, accountEmail: statusEmail, aiCreditsRemaining: credits, useG1Credits: useG1, groups: groups, parseSchema: "antigravity_client_model_configs", valid: true, invalidReason: nil)
            }
        }

        return .emptyInvalid(source: sourceLabel, reason: "unrecognized_or_empty_quota_schema")
    }

    private static func normalizeSummaryGroupId(rawId: String, displayName: String, provider: String?) -> String {
        let trimmed = rawId.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if let p = provider, !p.isEmpty, p.lowercased() != "antigravity" { return p.lowercased() }
        let combined = displayName.lowercased()
        if combined.contains("workbuddy") || combined.contains("codebuddy") { return "workbuddy" }
        if combined.contains("muse") { return "muse" }
        if combined.contains("doubao") || combined.contains("豆包") { return "doubao" }
        if combined.contains("codex") { return "codex" }
        if combined.contains("grok") { return "grok" }
        if combined.contains("flash") { return "gemini_flash" }
        if combined.contains("3p") || combined.contains("claude") || combined.contains("gpt") { return "3p" }
        if combined.contains("gemini") || combined.contains("neon") || combined.contains("argon") || combined.contains("pro") { return "gemini" }
        return displayName.lowercased().replacingOccurrences(of: " ", with: "_")
    }

    private static func doubleVal(_ any: Any?) -> Double? {
        if let d = any as? Double { return d.isFinite ? d : nil }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String, let d = Double(s) { return d.isFinite ? d : nil }
        return nil
    }

    private static func inferWindow(bucketId: String) -> String {
        let lower = bucketId.lowercased()
        if lower.contains("30d") || lower.contains("month") || lower.contains("1m") { return "30d" }
        if lower.contains("7d") || lower.contains("week") { return "7d" }
        return "5h"
    }

    private static func deriveShortCode(id: String, displayName: String, provider: String? = nil) -> String {
        let p = (provider ?? "").lowercased()
        let lower = "\(p) \(id) \(displayName)".lowercased()
        if p == "workbuddy" || lower.contains("workbuddy") || lower.contains("codebuddy") { return "WORKBUDDY" }
        if p == "muse" || lower.contains("muse") { return "MUSE" }
        if p == "doubao" || lower.contains("doubao") || lower.contains("豆包") { return "DOUBAO" }
        if p == "codex" || lower.contains("codex") { return "CODEX" }
        if p == "grok" || lower.contains("grok") { return "GROK" }
        if p == "cursor" || lower.contains("cursor") { return "CURSOR" }
        if p == "copilot" || lower.contains("copilot") { return "COPILOT" }
        if p == "claude" || (lower.contains("claude") && !lower.contains("3p") && !lower.contains("antigravity")) { return "CLAUDE" }
        if lower.contains("flash") { return "FLASH" }
        if lower.contains("3p") || lower.contains("claude") || lower.contains("gpt") { return "3P·CLAUDE" }
        if lower.contains("gemini") || lower.contains("neon") || lower.contains("pro") { return "GEMINI" }
        return String(displayName.prefix(9)).uppercased()
    }
}
