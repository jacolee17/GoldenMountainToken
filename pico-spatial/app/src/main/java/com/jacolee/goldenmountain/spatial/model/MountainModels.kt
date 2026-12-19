package com.jacolee.goldenmountain.spatial.model

import kotlinx.serialization.Serializable

/**
 * Mirror-lake reflection coordinates normalized to the 768x768 source PNGs.
 * Mirrors `PeakMirrorLakeMetrics` in `Sources/Models.swift`.
 */
@Serializable
data class PeakMirrorLakeMetrics(
    val shoreNorm: Double,
    val snowBaseNorm: Double? = null,
    val reflBottomNorm: Double? = null
)

/**
 * The 11 world-famous peaks shipped in `../Resources/` (110 aligned RGBA PNGs).
 */
@Serializable
enum class FamousMountainPeak(
    val assetKey: String,
    val zhName: String,
    val zhHantName: String,
    val enName: String,
    val subtitleZh: String,
    val elevationMeters: Int,
    val isPinkAlpenglow: Boolean = false,
    val mirrorLakeMetrics: PeakMirrorLakeMetrics? = null,
    val foregroundSnowBaseNorm: Double? = null,
    /** Approximate peak tip height (0 = top, 1 = bottom) from `peaks_meta.json`. */
    val peakTopNormalized: Double
) {
    MEILI(
        assetKey = "meili",
        zhName = "梅里雪山",
        zhHantName = "梅里雪山",
        enName = "Meili Snow Mtn",
        subtitleZh = "卡瓦格博 · 6740m",
        elevationMeters = 6740,
        peakTopNormalized = 0.2877
    ),
    FUJI(
        assetKey = "fuji",
        zhName = "富士山",
        zhHantName = "富士山",
        enName = "Mt. Fuji",
        subtitleZh = "Mt. Fuji · 3776m",
        elevationMeters = 3776,
        peakTopNormalized = 0.3984
    ),
    EVEREST(
        assetKey = "everest",
        zhName = "珠穆朗玛",
        zhHantName = "珠穆朗瑪",
        enName = "Mt. Everest",
        subtitleZh = "Everest · 8849m",
        elevationMeters = 8849,
        peakTopNormalized = 0.3776
    ),
    MATTERHORN(
        assetKey = "matterhorn",
        zhName = "马特洪峰",
        zhHantName = "馬特洪峰",
        enName = "Matterhorn",
        subtitleZh = "Matterhorn · 4478m",
        elevationMeters = 4478,
        peakTopNormalized = 0.2669
    ),
    GONGGA(
        assetKey = "gongga",
        zhName = "贡嘎雪山",
        zhHantName = "貢嘎雪山",
        enName = "Mt. Gongga",
        subtitleZh = "蜀山之王 · 7556m",
        elevationMeters = 7556,
        peakTopNormalized = 0.2832
    ),
    YANGMAIYONG(
        assetKey = "yangmaiyong",
        zhName = "央迈勇",
        zhHantName = "央邁勇",
        enName = "Jambeyang",
        subtitleZh = "波拥措 · 5958m",
        elevationMeters = 5958,
        mirrorLakeMetrics = PeakMirrorLakeMetrics(shoreNorm = 0.654),
        peakTopNormalized = 0.3223
    ),
    KINGSPEAK(
        assetKey = "kingspeak",
        zhName = "国王峰",
        zhHantName = "國王峰",
        enName = "King's Peak",
        subtitleZh = "普拉喜琼 · 6530m",
        elevationMeters = 6530,
        isPinkAlpenglow = true,
        peakTopNormalized = 0.3255
    ),
    CHOMOLONZO(
        assetKey = "chomolonzo",
        zhName = "珠穆朗卓",
        zhHantName = "珠穆朗卓",
        enName = "Chomo Lonzo",
        subtitleZh = "措学仁玛 · 7804m",
        elevationMeters = 7804,
        mirrorLakeMetrics = PeakMirrorLakeMetrics(0.598, 0.515, 0.802),
        peakTopNormalized = 0.3203
    ),
    CUOXUERENMA(
        assetKey = "cuoxuerenma",
        zhName = "措学仁玛",
        zhHantName = "措學仁瑪",
        enName = "Tsho Shurima",
        subtitleZh = "东坡全景 · 4980m",
        elevationMeters = 4980,
        mirrorLakeMetrics = PeakMirrorLakeMetrics(0.562, 0.542, 0.706),
        peakTopNormalized = 0.4167
    ),
    ZHUDONGCO(
        assetKey = "zhudongco",
        zhName = "珠东措",
        zhHantName = "珠東措",
        enName = "Zhudong Co",
        subtitleZh = "珠峰东坡 · 8848m",
        elevationMeters = 8848,
        mirrorLakeMetrics = PeakMirrorLakeMetrics(0.542, 0.514, 0.742),
        peakTopNormalized = 0.3307
    ),
    GENYEN(
        assetKey = "genyen",
        zhName = "格聂神山",
        zhHantName = "格聶神山",
        enName = "Mt. Genyen",
        subtitleZh = "一棵树 · 6175m",
        elevationMeters = 6175,
        foregroundSnowBaseNorm = 0.6475,
        peakTopNormalized = 0.2917
    );

    val isMirrorLake: Boolean get() = mirrorLakeMetrics != null

    fun assetPath(layerSuffix: String): String = "peaks/${assetKey}_$layerSuffix.png"

    fun next(): FamousMountainPeak {
        val all = entries
        return all[(ordinal + 1) % all.size]
    }
}

@Serializable
enum class FrameShapeStyle(val id: String, val zhName: String, val widthDp: Float, val heightDp: Float) {
    SQUIRCLE("squircle", "圆角方块", 320f, 320f),
    CIRCLE("circle", "圆形视窗", 332f, 332f),
    TALL_CARD("tall_card", "竖版画卡", 292f, 372f)
}

@Serializable
enum class MountainRenderStyle(
    val id: String,
    val code: String,
    val zhName: String,
    val assetSuffix: String,
    val usesOpticalGlass: Boolean = false
) {
    CINEMATIC_PHOTO("cinematic_photo", "A", "实景", "golden"),
    EASTERN_SHANSHUI("eastern_shanshui", "B", "莫奈", "monet", usesOpticalGlass = true),
    LIQUID_GLASS("liquid_glass", "C", "玻璃", "cold", usesOpticalGlass = true),
    THANGKA("thangka", "D", "唐卡", "thangka"),
    UKIYO_E("ukiyo_e", "E", "浮世绘", "ukiyoe"),
    INK_WASH("ink_wash", "F", "齐白石", "inkwash"),
    GONGBI("gongbi", "G", "工笔", "gongbi"),
    MONET_PRISM("monet_prism", "H", "琉璃莫奈", "monet_prism", usesOpticalGlass = true)
}

@Serializable
enum class ThangkaSubStyle(val id: String, val zhName: String) {
    KARMA_GADRI("karma_gadri", "藻井金唐"),
    ROYAL_LAPIS("royal_lapis", "坛城青金"),
    BROCADE_WAVE("brocade_wave", "描金黑唐")
}

@Serializable
enum class EmptyPeakStyle(val id: String, val zhName: String) {
    FROSTED_SNOW("frosted_snow", "冷霜暗雪"),
    HOLLOW_WIRE("hollow_wire", "镂空山骨"),
    OBSIDIAN_VOID("obsidian_void", "黑曜剪影")
}

@Serializable
enum class CelestialAccentStyle(val id: String, val zhName: String) {
    STARRY_SKY("starry_sky", "高原星空"),
    SUN_AND_MOON("sun_and_moon", "旭日弯月"),
    MINIMAL("minimal", "纯净无扰")
}

@Serializable
enum class PrimaryMetricWindow(val id: String, val shortTag: String) {
    FIVE_HOUR("5h", "5H"),
    ONE_WEEK("1w", "1W");

    fun toggled(): PrimaryMetricWindow = if (this == FIVE_HOUR) ONE_WEEK else FIVE_HOUR
}

@Serializable
enum class AgentProvider(
    val id: String,
    val displayTitle: String,
    val shortLabel: String,
    val defaultGroupId: String
) {
    UNIVERSAL("universal", "全部平台", "All", "gemini"),
    ANTIGRAVITY("antigravity", "Antigravity", "AGY", "gemini"),
    CLAUDE("claude", "Claude Code", "Claude", "claude"),
    CODEX("codex", "Codex", "Codex", "codex"),
    GROK("grok", "Grok", "Grok", "grok"),
    WORKBUDDY("workbuddy", "WorkBuddy", "WorkBuddy", "workbuddy");

    fun matches(group: ModelQuotaGroup): Boolean {
        if (this == UNIVERSAL) return true
        val p = group.provider.orEmpty().lowercase()
        val gid = group.id.lowercase()
        val name = group.displayName.lowercase()
        return when (this) {
            UNIVERSAL -> true
            ANTIGRAVITY -> p == "antigravity" || gid == "gemini" || gid == "gemini_flash" || gid == "3p" ||
                name.contains("antigravity") || name.contains("gemini")
            CLAUDE -> p == "claude" || gid == "claude" ||
                (name.contains("claude") && p != "antigravity" && gid != "3p")
            CODEX -> p == "codex" || gid == "codex" || name.contains("codex")
            GROK -> p == "grok" || gid == "grok" || name.contains("grok")
            WORKBUDDY -> p == "workbuddy" || gid == "workbuddy" ||
                name.contains("workbuddy") || name.contains("codebuddy")
        }
    }
}

@Serializable
data class PeakCardConfig(
    val cardId: String,
    val peak: FamousMountainPeak = FamousMountainPeak.MEILI,
    val renderStyle: MountainRenderStyle = MountainRenderStyle.CINEMATIC_PHOTO,
    val frameShape: FrameShapeStyle = FrameShapeStyle.TALL_CARD,
    val emptyPeakStyle: EmptyPeakStyle = EmptyPeakStyle.FROSTED_SNOW,
    val celestialStyle: CelestialAccentStyle = CelestialAccentStyle.STARRY_SKY,
    val thangkaSubStyle: ThangkaSubStyle = ThangkaSubStyle.KARMA_GADRI,
    val primaryWindow: PrimaryMetricWindow = PrimaryMetricWindow.FIVE_HOUR,
    val provider: AgentProvider = AgentProvider.ANTIGRAVITY
)
