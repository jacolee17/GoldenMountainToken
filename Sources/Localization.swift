import Foundation

// MARK: - Trilingual Language Preference & Runtime Resolver (Simplified Chinese, Traditional Chinese & English)

enum AppLanguagePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en     = "en"

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .system:
            return L10n.pick(
                zh: "跟随系统 (自动)",
                zhHant: "跟隨系統 (自動)",
                en: "Follow System (Auto)"
            )
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .en:     return "English"
        }
    }

    var shortChipTitle: String {
        switch self {
        case .system: return L10n.pick(zh: "自动", zhHant: "自動", en: "Auto")
        case .zhHans: return "简体"
        case .zhHant: return "繁體"
        case .en:     return "EN"
        }
    }

    func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        switch self {
        case .zhHans:
            return .zhHans
        case .zhHant:
            return .zhHant
        case .en:
            return .en
        case .system:
            for lang in preferredLanguages {
                let lower = lang.lowercased()
                if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh_hant") ||
                   lower.hasPrefix("zh-tw") || lower.hasPrefix("zh_tw") ||
                   lower.hasPrefix("zh-hk") || lower.hasPrefix("zh_hk") ||
                   lower.hasPrefix("zh-mo") || lower.hasPrefix("zh_mo") {
                    return .zhHant
                }
                if lower.hasPrefix("zh") {
                    return .zhHans
                }
                if lower.hasPrefix("en") {
                    return .en
                }
            }
            return .en
        }
    }

    static func fromCLI(_ raw: String) -> AppLanguagePreference? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "system", "auto":
            return .system
        case "zh-hant", "zh_hant", "zh-tw", "zh_tw", "zh-hk", "zh_hk", "zh-mo", "zh_mo", "tw", "hk", "hant", "traditional":
            return .zhHant
        case "zh", "zh-hans", "zh_hans", "zh_cn", "zh-cn", "cn", "hans", "simplified", "chinese":
            return .zhHans
        case "en", "en-us", "en_us", "english":
            return .en
        default:
            return nil
        }
    }
}

enum ResolvedLanguage: String, Equatable, Sendable {
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case en     = "en"

    var isEnglish: Bool { self == .en }
    var isChinese: Bool { self == .zhHans || self == .zhHant }
    var isTraditionalChinese: Bool { self == .zhHant }
}

private final class LanguageStateBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _preference: AppLanguagePreference = .system
    private var _cliOverride: AppLanguagePreference? = nil

    var preference: AppLanguagePreference {
        lock.lock()
        defer { lock.unlock() }
        return _cliOverride ?? _preference
    }

    var hasCLIOverride: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _cliOverride != nil
    }

    func setCLIOverride(_ pref: AppLanguagePreference?) {
        lock.lock()
        _cliOverride = pref
        lock.unlock()
    }

    func setPreference(_ pref: AppLanguagePreference, clearCLIOverride: Bool) {
        lock.lock()
        _preference = pref
        if clearCLIOverride {
            _cliOverride = nil
        }
        lock.unlock()
    }
}

// MARK: - Centralized Type-Safe Trilingual String Table (简体中文 / 繁體中文 / English)

enum L10n {
    private static let state = LanguageStateBox()

    static var preference: AppLanguagePreference { state.preference }
    static var hasCLIOverride: Bool { state.hasCLIOverride }
    static var current: ResolvedLanguage { state.preference.resolve() }
    static var isEnglish: Bool { current == .en }
    static var isChinese: Bool { current.isChinese }
    static var isTraditionalChinese: Bool { current == .zhHant }

    static func setCLIOverride(_ pref: AppLanguagePreference?) {
        state.setCLIOverride(pref)
    }

    static func setPreference(_ pref: AppLanguagePreference, clearCLIOverride: Bool = false) {
        state.setPreference(pref, clearCLIOverride: clearCLIOverride)
    }

    static func pick(zh: String, zhHant: String, en: String, lang: ResolvedLanguage? = nil) -> String {
        switch lang ?? current {
        case .zhHans: return zh
        case .zhHant: return zhHant
        case .en:     return en
        }
    }

    // MARK: Menu Bar

    static func menuTitle(count: Int, platform: String) -> String {
        pick(
            zh: "日照金山 · 桌面群峰 (\(count) 座 · \(platform))",
            zhHant: "日照金山 · 桌面群峰 (\(count) 座 · \(platform))",
            en: "Golden Mountain · Peaks (\(count) · \(platform))"
        )
    }

    static var menuAddPeak: String {
        pick(
            zh: "+ 在桌面新建一座山峰",
            zhHant: "+ 在桌面新增一座山峰",
            en: "+ Add Desktop Peak"
        )
    }

    static var menuRefreshNow: String {
        pick(
            zh: "立即刷新数据",
            zhHant: "立即重新整理資料",
            en: "Refresh Data Now"
        )
    }

    static func menuPlatform(_ current: String) -> String {
        pick(
            zh: "切换平台：\(current)",
            zhHant: "切換平台：\(current)",
            en: "Platform: \(current)"
        )
    }

    static var menuAutoConnectAgents: String {
        pick(
            zh: "一键扫描并接入本机 Agent...",
            zhHant: "一鍵掃描並接入本機 Agent...",
            en: "Auto-Scan & Connect Agents..."
        )
    }

    static func menuLanguage(_ current: String) -> String {
        pick(
            zh: "语言：\(current)",
            zhHant: "語言：\(current)",
            en: "Language: \(current)"
        )
    }

    static func menuPeakRow(index: Int, peakName: String, windowTag: String, percentText: String) -> String {
        pick(
            zh: "山峰 \(index)：\(peakName) · \(windowTag) (\(percentText))",
            zhHant: "山峰 \(index)：\(peakName) · \(windowTag) (\(percentText))",
            en: "Peak \(index): \(peakName) · \(windowTag) (\(percentText))"
        )
    }

    static var menuFeedback: String {
        pick(
            zh: "反馈与建议...",
            zhHant: "意見回饋與建議...",
            en: "Feedback & Suggestions..."
        )
    }

    static var menuQuit: String {
        pick(
            zh: "退出 日照金山表盘",
            zhHant: "結束 日照金山錶盤",
            en: "Quit Golden Mountain"
        )
    }

    // MARK: Compact Widget Tooltips & Canvas

    static func helpSwitchPeak(current: String, next: String) -> String {
        pick(
            zh: "切换名山：\(current) → \(next)",
            zhHant: "切換名山：\(current) → \(next)",
            en: "Switch Peak: \(current) → \(next)"
        )
    }

    static var helpPinToDesktop: String {
        pick(
            zh: "切回桌面壁纸层",
            zhHant: "切回桌面桌布層",
            en: "Pin to Desktop Layer"
        )
    }

    static var helpFloatOnTop: String {
        pick(
            zh: "置顶悬浮",
            zhHant: "置頂懸浮",
            en: "Float on Top"
        )
    }

    static var helpToggleStudio: String {
        pick(
            zh: "展开混搭与多山峰控制面板",
            zhHant: "展開混搭與多山峰控制面板",
            en: "Toggle Studio & Multi-Peak Panel"
        )
    }

    static var helpToggleMetricWindow: String {
        pick(
            zh: "点击文字直接切换 5h / 1w",
            zhHant: "點擊文字直接切換 5h / 1w",
            en: "Click to toggle 5h / 1w"
        )
    }

    static func countdownToDawn(_ resetText: String) -> String {
        pick(
            zh: "距日出 \(resetText)",
            zhHant: "距日出 \(resetText)",
            en: "\(resetText) to dawn"
        )
    }

    // MARK: Expanded HUD

    static var syncing: String {
        pick(zh: "同步中...", zhHant: "同步中...", en: "Syncing...")
    }

    static var justNow: String {
        pick(zh: "刚刚", zhHant: "剛剛", en: "Just now")
    }

    static func helpSyncPlatform(_ platform: String) -> String {
        pick(
            zh: "立即同步 \(platform) 实时配额",
            zhHant: "立即同步 \(platform) 即時配額",
            en: "Sync \(platform) live quota now"
        )
    }

    static var addPeakButton: String {
        pick(zh: "加一座山", zhHant: "加一座山", en: "Add Peak")
    }

    static var helpAddPeak: String {
        pick(
            zh: "在桌面再放一座独立山峰",
            zhHant: "在桌面再放一座獨立山峰",
            en: "Add another independent peak widget"
        )
    }

    static var heroMetricLabel: String {
        pick(zh: "大字指标", zhHant: "大字指標", en: "Hero Metric")
    }

    static var famousPeaksHeader: String {
        pick(
            zh: "世界名山 · FAMOUS PEAKS",
            zhHant: "世界名山 · FAMOUS PEAKS",
            en: "FAMOUS PEAKS"
        )
    }

    static var presetsAndMixHeader: String {
        pick(
            zh: "皮肤预设 & 自由混搭",
            zhHant: "外觀預設 & 自由混搭",
            en: "PRESETS & MIX"
        )
    }

    static var hideMixButton: String {
        pick(zh: "收起混搭 ▴", zhHant: "收合混搭 ▴", en: "Hide Mix ▴")
    }

    static var showMixButton: String {
        pick(zh: "自由混搭 ▾", zhHant: "自由混搭 ▾", en: "Customize ▾")
    }

    static var mixLabelFrame: String { pick(zh: "外框", zhHant: "外框", en: "Frame") }
    static var mixLabelStyle: String { pick(zh: "画风", zhHant: "畫風", en: "Style") }
    static var mixLabelEmpty: String { pick(zh: "空山", zhHant: "空山", en: "Empty") }
    static var mixLabelSky: String { pick(zh: "天象", zhHant: "天象", en: "Sky") }
    static var mixLabelGlow: String { pick(zh: "微光", zhHant: "微光", en: "Glow") }
    static var mixLabelThangka: String { pick(zh: "画派", zhHant: "畫派", en: "School") }
    static var mixLabelHalo: String { pick(zh: "日轮", zhHant: "日輪", en: "Halo") }
    static var lightBladeOnTitle: String { pick(zh: "开启 · 分割微光", zhHant: "開啟 · 分割微光", en: "On · Shimmer") }
    static var lightBladeOffTitle: String { pick(zh: "关闭 · 纯净消隐", zhHant: "關閉 · 純淨消隱", en: "Off · Pure Fade") }

    static var liquidGlassSectionTitle: String {
        pick(
            zh: "控制中心深色玻璃 · 自定义光学",
            zhHant: "控制中心深色玻璃 · 自訂光學",
            en: "Control Center Dark Glass · Optics"
        )
    }

    static var liquidGlassResetButton: String {
        pick(zh: "重置", zhHant: "重設", en: "Reset")
    }

    static var liquidGlassFrostShortTitle: String {
        pick(zh: "通透磨砂", zhHant: "通透磨砂", en: "Frost")
    }

    static var liquidGlassRefractionShortTitle: String {
        pick(zh: "边缘折射", zhHant: "邊緣折射", en: "Refract")
    }

    static var liquidGlassDarknessShortTitle: String {
        pick(zh: "深色基底", zhHant: "深色基底", en: "Darkness")
    }

    static var liquidGlassSliderTitle: String {
        pick(
            zh: "通透磨砂 · 晶透 ↔ 雾面",
            zhHant: "通透磨砂 · 晶透 ↔ 霧面",
            en: "Frost · Clear ↔ Velvet"
        )
    }

    static var liquidGlassRefractionTitle: String {
        pick(
            zh: "边缘折射 · 平直 ↔ 强折射",
            zhHant: "邊緣折射 · 平直 ↔ 強折射",
            en: "Refraction · Flat ↔ Prism"
        )
    }

    static var liquidGlassDarknessTitle: String {
        pick(
            zh: "深色基底 · 极透 ↔ 曜黑",
            zhHant: "深色基底 · 極透 ↔ 曜黑",
            en: "Dark Tint · Sheer ↔ Obsidian"
        )
    }

    static var kpiAtmosphereTitle: String {
        pick(zh: "山色天时", zhHant: "山色天時", en: "ATMOSPHERE")
    }

    static var kpiDesktopPeaksTitle: String {
        pick(zh: "桌面群峰", zhHant: "桌面群峰", en: "DESKTOP PEAKS")
    }

    static func kpiPeakCount(_ count: Int) -> String {
        pick(
            zh: "\(count) 座",
            zhHant: "\(count) 座",
            en: count == 1 ? "1 Peak" : "\(count) Peaks"
        )
    }

    static var daylightPreviewTitle: String {
        pick(
            zh: "此山昼夜预览 (0% 极夜 ↔ 100% 日照金山)",
            zhHant: "此山晝夜預覽 (0% 極夜 ↔ 100% 日照金山)",
            en: "Daylight Preview (0% Night ↔ 100% Alpenglow)"
        )
    }

    static var restoreAutoButton: String {
        pick(zh: "恢复自动", zhHant: "恢復自動", en: "Auto")
    }

    static var autoConnectButton: String {
        pick(zh: "一键接入", zhHant: "一鍵接入", en: "Auto-Connect")
    }

    static var helpAutoConnect: String {
        pick(
            zh: "自动扫描本机已安装的 Agent 并配置桥接",
            zhHant: "自動掃描本機已安裝的 Agent 並設定橋接",
            en: "Auto-scan installed agents and configure hooks"
        )
    }

    static func helpSwitchPlatform(_ platform: String) -> String {
        pick(
            zh: "切换到 \(platform)",
            zhHant: "切換至 \(platform)",
            en: "Switch to \(platform)"
        )
    }

    static func waitingPlatformData(_ platform: String) -> String {
        pick(
            zh: "等待 \(platform) 数据",
            zhHant: "等待 \(platform) 資料",
            en: "Waiting for \(platform)"
        )
    }

    static var clickToBindPeak: String {
        pick(zh: "点选绑定此山峰", zhHant: "點選綁定此山峰", en: "Click to bind peak")
    }

    static func noLiveQuotaFromPlatform(_ platform: String) -> String {
        pick(
            zh: "暂未收到 \(platform) 实时配额",
            zhHant: "暫未收到 \(platform) 即時配額",
            en: "No live quota from \(platform) yet"
        )
    }

    static func connectPlatformChip(_ shortLabel: String) -> String {
        pick(
            zh: "一键接入 \(shortLabel)",
            zhHant: "一鍵接入 \(shortLabel)",
            en: "Connect \(shortLabel)"
        )
    }

    static var viewAllPlatformsChip: String {
        pick(zh: "查看全部平台", zhHant: "檢視全部平台", en: "All Platforms")
    }

    static func connectedAccountStatus(email: String, updated: String) -> String {
        pick(
            zh: "已连账号 \(email) · 快照 \(updated)",
            zhHant: "已連帳號 \(email) · 快照 \(updated)",
            en: "Account \(email) · Snapshot \(updated)"
        )
    }

    static func waitingForData(_ platform: String) -> String {
        pick(
            zh: "等待接入数据（\(platform)）",
            zhHant: "等待接入資料（\(platform)）",
            en: "Waiting for data (\(platform))"
        )
    }

    static var autoConnectLocalAgentsChip: String {
        pick(
            zh: "一键接入本机 Agent",
            zhHant: "一鍵接入本機 Agent",
            en: "Auto-Connect Agents"
        )
    }

    static var refreshNowChip: String {
        pick(zh: "立即刷新", zhHant: "立即重新整理", en: "Refresh Now")
    }

    static var removePeakButton: String {
        pick(
            zh: "移除这座桌面山峰",
            zhHant: "移除這座桌面山峰",
            en: "Remove This Peak"
        )
    }

    static var languageRowLabel: String {
        pick(zh: "界面语言", zhHant: "介面語言", en: "Language")
    }

    // MARK: Settings & Calibration Drawer

    static var hideSettingsButton: String {
        pick(zh: "收起设置 ▴", zhHant: "收合設定 ▴", en: "Hide Settings ▴")
    }

    static var setupCalibrateButton: String {
        pick(zh: "接入 / 校准 ▾", zhHant: "接入 / 校準 ▾", en: "Setup / Calibrate ▾")
    }

    static func liveWaitingData(_ platform: String) -> String {
        pick(
            zh: "LIVE 模式等待数据（\(platform)）",
            zhHant: "LIVE 模式等待資料（\(platform)）",
            en: "Waiting for LIVE data (\(platform))"
        )
    }

    static var manualCalibrateChip: String {
        pick(zh: "手动校准", zhHant: "手動校準", en: "Calibrate")
    }

    static var hideCalibrateChip: String {
        pick(zh: "收起校准", zhHant: "收合校準", en: "Hide Calibrate")
    }

    static var menuBarIconLabel: String {
        pick(zh: "菜单栏图标:", zhHant: "選單列圖示:", en: "Menu Bar Icon:")
    }

    static var menuBarVisibleButton: String {
        pick(
            zh: "显示中（点击隐身）",
            zhHant: "顯示中（點擊隱藏）",
            en: "Visible (Hide)"
        )
    }

    static var menuBarHiddenButton: String {
        pick(
            zh: "已隐身（点击显示）",
            zhHant: "已隱藏（點擊顯示）",
            en: "Hidden (Show)"
        )
    }

    static var controlLawLabel: String {
        pick(zh: "控制律:", zhHant: "控制律:", en: "Filter Law:")
    }

    static var filterAsymmetricShort: String {
        pick(zh: "非对称阻尼", zhHant: "非對稱阻尼", en: "Asymmetric")
    }

    static var filterRawShort: String {
        pick(zh: "原始直出", zhHant: "原始直出", en: "Raw")
    }

    static var customCommandPlaceholder: String {
        pick(
            zh: "输入输出 JSON 的命令",
            zhHant: "輸入輸出 JSON 的指令",
            en: "Enter command outputting JSON"
        )
    }

    static var applyButton: String {
        pick(zh: "应用", zhHant: "套用", en: "Apply")
    }

    static var autoConnectShortChip: String {
        pick(zh: "一键接入 Agent", zhHant: "一鍵接入 Agent", en: "Auto-Connect")
    }

    static var snapshotDirChip: String {
        pick(zh: "快照目录", zhHant: "快照目錄", en: "Config Dir")
    }

    static var writeLiveAndSwitchButton: String {
        pick(
            zh: "写入 LIVE 快照并切换",
            zhHant: "寫入 LIVE 快照並切換",
            en: "Write LIVE Snapshot & Switch"
        )
    }

    // MARK: TelemetryHub Status & Error Messages

    static func switchedPlatform(_ platform: String) -> String {
        pick(
            zh: "已切换到 \(platform)",
            zhHant: "已切換至 \(platform)",
            en: "Switched to \(platform)"
        )
    }

    static func switchedPlatformScanning(_ platform: String) -> String {
        pick(
            zh: "已切换到 \(platform)，正在自动检测并接入...",
            zhHant: "已切換至 \(platform)，正在自動偵測並接入...",
            en: "Switched to \(platform), scanning & connecting..."
        )
    }

    static func switchedPlatformInMode(_ platform: String, modeBadge: String) -> String {
        pick(
            zh: "已切换到 \(platform)（当前为 \(modeBadge) 模式）",
            zhHant: "已切換至 \(platform)（目前為 \(modeBadge) 模式）",
            en: "Switched to \(platform) (\(modeBadge) mode)"
        )
    }

    static var syncScriptNotFound: String {
        pick(
            zh: "未找到 agent-hub-sync.py 同步脚本",
            zhHant: "找不到 agent-hub-sync.py 同步腳本",
            en: "Sync script agent-hub-sync.py not found"
        )
    }

    static func syncingPlatformQuota(_ platform: String) -> String {
        pick(
            zh: "正在同步 \(platform) 实时配额...",
            zhHant: "正在同步 \(platform) 即時配額...",
            en: "Syncing \(platform) live quota..."
        )
    }

    static func syncedWithSources(_ sources: String, time: String) -> String {
        pick(
            zh: "已同步 [\(sources)] (\(time))",
            zhHant: "已同步 [\(sources)] (\(time))",
            en: "Synced [\(sources)] (\(time))"
        )
    }

    static func syncedLatest(time: String) -> String {
        pick(
            zh: "已同步最新配额 (\(time))",
            zhHant: "已同步最新配額 (\(time))",
            en: "Synced latest quota (\(time))"
        )
    }

    static var agyLoginRequired: String {
        pick(
            zh: "agy CLI 未登录（请在终端运行 agy 登录，或切换其他平台）",
            zhHant: "agy CLI 未登入（請在終端機執行 agy 登入，或切換其他平台）",
            en: "agy CLI not signed in (run 'agy' in Terminal or switch platform)"
        )
    }

    static func noSourceDetected(_ platform: String) -> String {
        pick(
            zh: "未检测到 \(platform) 数据源，点「一键接入」自动配置",
            zhHant: "未偵測到 \(platform) 資料來源，點擊「一鍵接入」自動設定",
            en: "No \(platform) data source detected — click 'Auto-Connect'"
        )
    }

    static func syncTimedOut(code: Int32, platform: String) -> String {
        pick(
            zh: "同步超时 (code=\(code))，请检查网络代理或 \(platform) 登录状态",
            zhHant: "同步逾時 (code=\(code))，請檢查網路代理或 \(platform) 登入狀態",
            en: "Sync timed out (code=\(code)) — check proxy or \(platform) login"
        )
    }

    static var connectorScriptNotFound: String {
        pick(
            zh: "未找到 connect-agents.py 接入向导",
            zhHant: "找不到 connect-agents.py 接入精靈",
            en: "Connector script connect-agents.py not found"
        )
    }

    static func scanningAndConnecting(_ platform: String) -> String {
        pick(
            zh: "正在扫描并接入 \(platform)...",
            zhHant: "正在掃描並接入 \(platform)...",
            en: "Scanning & connecting \(platform)..."
        )
    }

    static var scanCompleted: String {
        pick(
            zh: "接入扫描已完成",
            zhHant: "接入掃描已完成",
            en: "Agent scan completed"
        )
    }

    static func noInstalledAgents(hint: String) -> String {
        pick(
            zh: "未检测到已安装 Agent（\(hint)）",
            zhHant: "未偵測到已安裝的 Agent（\(hint)）",
            en: "No installed agents detected (\(hint))"
        )
    }

    static func detectedAndConnected(_ agents: String) -> String {
        pick(
            zh: "已检测并接入：\(agents)",
            zhHant: "已偵測並接入：\(agents)",
            en: "Detected & connected: \(agents)"
        )
    }

    static func scanFailed(_ error: String) -> String {
        pick(
            zh: "接入扫描失败：\(error)",
            zhHant: "接入掃描失敗：\(error)",
            en: "Agent scan failed: \(error)"
        )
    }

    static var snapshotWrittenSwitchedLive: String {
        pick(
            zh: "已写入快照并切到 LIVE",
            zhHant: "已寫入快照並切換至 LIVE",
            en: "Snapshot written & switched to LIVE"
        )
    }

    static var bridgeScriptGenerated: String {
        pick(
            zh: "桥接脚本已生成：~/.config/agy-fsd-dial/agy-statusline-bridge.sh",
            zhHant: "橋接腳本已產生：~/.config/agy-fsd-dial/agy-statusline-bridge.sh",
            en: "Bridge script created: ~/.config/agy-fsd-dial/agy-statusline-bridge.sh"
        )
    }

    static func generationFailed(_ error: String) -> String {
        pick(
            zh: "生成失败：\(error)",
            zhHant: "產生失敗：\(error)",
            en: "Creation failed: \(error)"
        )
    }

    static var waitingForSnapshotFile: String {
        pick(
            zh: "等待快照：~/.config/agy-fsd-dial/quota_snapshot.json",
            zhHant: "等待快照：~/.config/agy-fsd-dial/quota_snapshot.json",
            en: "Waiting for snapshot: ~/.config/agy-fsd-dial/quota_snapshot.json"
        )
    }

    static var cannotReadSnapshotFile: String {
        pick(
            zh: "无法读取快照文件",
            zhHant: "無法讀取快照檔案",
            en: "Unable to read snapshot file"
        )
    }

    static func unrecognizedJsonFormat(_ reason: String) -> String {
        pick(
            zh: "JSON 格式未识别：\(reason)",
            zhHant: "JSON 格式無法辨識：\(reason)",
            en: "Unrecognized JSON format: \(reason)"
        )
    }

    static var emptyCustomCommandError: String {
        pick(
            zh: "请在展开面板中填写输出 JSON 的自定义命令",
            zhHant: "請在展開面板中填寫輸出 JSON 的自訂指令",
            en: "Please enter a custom command outputting JSON in the panel"
        )
    }

    static var invalidCommandJsonError: String {
        pick(
            zh: "命令输出非合法配额 JSON",
            zhHant: "指令輸出非合法配額 JSON",
            en: "Command output is not valid quota JSON"
        )
    }

    static func commandExecFailed(_ error: String) -> String {
        pick(
            zh: "命令执行失败：\(error)",
            zhHant: "指令執行失敗：\(error)",
            en: "Command execution failed: \(error)"
        )
    }

    // MARK: Feedback Sheet

    static var feedbackTitle: String {
        pick(zh: "反馈与建议", zhHant: "意見回饋與建議", en: "Feedback & Suggestions")
    }

    static func feedbackSubtitle(version: String) -> String {
        pick(
            zh: "日照金山 v\(version) · 欢迎提交问题或新平台需求",
            zhHant: "日照金山 v\(version) · 歡迎回報問題或提出新平台需求",
            en: "Golden Mountain v\(version) · Report issues or request new platforms"
        )
    }

    static var feedbackTitleFieldLabel: String {
        pick(zh: "标题（选填）", zhHant: "標題（選填）", en: "Title (Optional)")
    }

    static var feedbackTitlePlaceholder: String {
        pick(
            zh: "一句话概括遇到的问题或建议",
            zhHant: "一句話簡述遇到的問題或建議",
            en: "Briefly summarize your issue or suggestion"
        )
    }

    static var feedbackBodyFieldLabel: String {
        pick(zh: "详细描述", zhHant: "詳細說明", en: "Details")
    }

    static var feedbackBodyPlaceholder: String {
        pick(
            zh: "请描述复现步骤、使用的 Agent 平台，或希望新增的功能...",
            zhHant: "請描述重現步驟、使用的 Agent 平台，或希望新增的功能...",
            en: "Describe steps to reproduce, the Agent platform you use, or the feature you'd like..."
        )
    }

    static var feedbackContactFieldLabel: String {
        pick(
            zh: "联系方式（选填，方便回复你）",
            zhHant: "聯絡方式（選填，方便回覆您）",
            en: "Contact (Optional, for follow-up)"
        )
    }

    static var feedbackContactPlaceholder: String {
        pick(
            zh: "邮箱 / GitHub / 微信",
            zhHant: "電子郵件 / GitHub / WeChat",
            en: "Email / GitHub / WeChat"
        )
    }

    static var feedbackDiagnosticsToggle: String {
        pick(
            zh: "附带匿名环境信息（macOS 版本、当前平台、山峰数，不含账号与 Token）",
            zhHant: "附帶匿名環境資訊（macOS 版本、目前平台、山峰數，不含帳號與 Token）",
            en: "Include anonymous environment info (macOS version, platform, peak count — no account/tokens)"
        )
    }

    static var feedbackSending: String {
        pick(zh: "正在提交...", zhHant: "正在提交...", en: "Submitting...")
    }

    static var feedbackSendDirect: String {
        pick(zh: "提交反馈", zhHant: "提交回饋", en: "Submit Feedback")
    }

    static var feedbackSubmitted: String {
        pick(zh: "已提交", zhHant: "已提交", en: "Submitted")
    }

    static var feedbackDefaultSubjectSuffix: String {
        pick(
            zh: "日照金山桌面小部件反馈",
            zhHant: "日照金山桌面小工具意見回饋",
            en: "Golden Mountain Widget Feedback"
        )
    }

    static var feedbackTemplateCategoryHeading: String {
        pick(zh: "### 反馈类型", zhHant: "### 回饋類型", en: "### Category")
    }

    static var feedbackTemplateDetailsHeading: String {
        pick(zh: "### 详细描述", zhHant: "### 詳細說明", en: "### Details")
    }

    static var feedbackTemplateNotProvided: String {
        pick(zh: "（未填写）", zhHant: "（未填寫）", en: "(Not provided)")
    }

    static var feedbackTemplateContactHeading: String {
        pick(zh: "### 联系方式", zhHant: "### 聯絡方式", en: "### Contact")
    }

    static var feedbackTemplateDiagnosticsHeading: String {
        pick(zh: "### 匿名环境信息", zhHant: "### 匿名環境資訊", en: "### Anonymous Environment")
    }

    static func feedbackDiagAppVersion(_ version: String, flavor: String) -> String {
        pick(
            zh: "- App 版本: \(version) (flavor=\(flavor))",
            zhHant: "- App 版本: \(version) (flavor=\(flavor))",
            en: "- App Version: \(version) (flavor=\(flavor))"
        )
    }

    static func feedbackDiagOSVersion(_ osVer: String) -> String {
        pick(
            zh: "- 系统版本: \(osVer)",
            zhHant: "- 系統版本: \(osVer)",
            en: "- macOS Version: \(osVer)"
        )
    }

    static func feedbackDiagPlatform(_ platform: String) -> String {
        pick(
            zh: "- 当前平台: \(platform)",
            zhHant: "- 目前平台: \(platform)",
            en: "- Active Platform: \(platform)"
        )
    }

    static func feedbackDiagPeaks(_ count: Int) -> String {
        pick(
            zh: "- 桌面山峰数: \(count)",
            zhHant: "- 桌面山峰數: \(count)",
            en: "- Desktop Peaks: \(count)"
        )
    }

    static func feedbackDiagSnapshot(_ status: String) -> String {
        pick(
            zh: "- 快照状态: \(status)",
            zhHant: "- 快照狀態: \(status)",
            en: "- Snapshot Status: \(status)"
        )
    }

    static var feedbackEmptyBodyWarning: String {
        pick(
            zh: "请先填写一点反馈描述再提交",
            zhHant: "請先填寫一些回饋說明再提交",
            en: "Please enter a brief description before submitting"
        )
    }

    static var feedbackSendingBanner: String {
        pick(zh: "正在提交反馈...", zhHant: "正在提交回饋...", en: "Submitting feedback...")
    }

    static func feedbackIssueCreatedBanner(_ issueNumber: Int?) -> String {
        if let num = issueNumber {
            return pick(
                zh: "已自动提交至 GitHub Issue #\(num)，感谢你的支持！",
                zhHant: "已自動提交至 GitHub Issue #\(num)，感謝您的支持！",
                en: "Created GitHub Issue #\(num) — thank you!"
            )
        }
        return pick(
            zh: "已自动提交至 GitHub Issue，感谢你的支持！",
            zhHant: "已自動提交至 GitHub Issue，感謝您的支持！",
            en: "Created GitHub Issue — thank you!"
        )
    }

    static var feedbackSendFailedBanner: String {
        pick(
            zh: "提交 GitHub Issue 失败，请检查网络或代理设置后重试",
            zhHant: "提交 GitHub Issue 失敗，請檢查網路或代理設定後重試",
            en: "Failed to create GitHub Issue — please check your network or proxy and try again"
        )
    }

    // MARK: Software Update, Push Prompts & In-Widget Liquid Glass Pill

    static var updateWidgetButtonTitle: String {
        pick(zh: "更新", zhHant: "更新", en: "Update")
    }

    static var updateWidgetInstallingLabel: String {
        pick(zh: "安装中", zhHant: "安裝中", en: "Installing")
    }

    static var updateWidgetRestartLabel: String {
        pick(zh: "重启", zhHant: "重啟", en: "Restart")
    }

    static var updateWidgetRetryLabel: String {
        pick(zh: "重试", zhHant: "重試", en: "Retry")
    }

    static func updateWidgetTooltip(version: String) -> String {
        pick(
            zh: "发现新版本 v\(version) · 点击后台自动下载安装",
            zhHant: "發現新版本 v\(version) · 點擊後台自動下載安裝",
            en: "New version v\(version) available · Click to update silently"
        )
    }

    static var updateSnoozeTooltip: String {
        pick(zh: "稍后提醒（隐藏小组件提示）", zhHant: "稍後提醒（隱藏小工具提示）", en: "Remind me later (hide badge)")
    }

    static func menuUpdateAvailable(_ version: String) -> String {
        pick(
            zh: "✨ 更新可用：v\(version) — 立即更新",
            zhHant: "✨ 更新可用：v\(version) — 立即更新",
            en: "✨ Update Available: v\(version) — Update Now"
        )
    }

    static func menuCheckUpdates(currentVersion: String) -> String {
        pick(
            zh: "检查更新... (v\(currentVersion))",
            zhHant: "檢查更新... (v\(currentVersion))",
            en: "Check for Updates... (v\(currentVersion))"
        )
    }

    static var menuCheckingUpdates: String {
        pick(zh: "正在检查更新...", zhHant: "正在檢查更新...", en: "Checking for Updates...")
    }

    static func hudUpdateAvailableBanner(_ version: String) -> String {
        pick(
            zh: "发现新版本 v\(version)",
            zhHant: "發現新版本 v\(version)",
            en: "Update v\(version) Available"
        )
    }

    static var hudUpdateActionPill: String {
        pick(zh: "更新", zhHant: "更新", en: "Update")
    }

    static var hudCheckUpdatesLabel: String {
        pick(zh: "检查更新", zhHant: "檢查更新", en: "Check Updates")
    }

    static var hudCheckingUpdatesLabel: String {
        pick(zh: "检查中...", zhHant: "檢查中...", en: "Checking...")
    }

    static var hudUpToDateBadge: String {
        pick(zh: "已是最新", zhHant: "已是最新", en: "Up to Date")
    }

    static var updateSheetTitle: String {
        pick(zh: "软件更新", zhHant: "軟體更新", en: "Software Update")
    }

    static func updateCurrentVersionLine(_ ver: String) -> String {
        pick(
            zh: "当前版本 \(ver)",
            zhHant: "目前版本 \(ver)",
            en: "Current version \(ver)"
        )
    }

    static var updateCheckingNow: String {
        pick(zh: "正在检查最新版本...", zhHant: "正在檢查最新版本...", en: "Checking for the latest version...")
    }

    static var updateUpToDateTitle: String {
        pick(zh: "当前已是最新版本", zhHant: "目前已是最新版本", en: "You're Up to Date")
    }

    static func updateUpToDateSubtitle(version: String, timeText: String) -> String {
        pick(
            zh: "\(version) 已是最新版 · 上次检查 \(timeText)",
            zhHant: "\(version) 已是最新版 · 上次檢查 \(timeText)",
            en: "\(version) is the newest version · Checked at \(timeText)"
        )
    }

    static var updateReadyToCheckTitle: String {
        pick(zh: "检查新版本", zhHant: "檢查新版本", en: "Check for Updates")
    }

    static var updateReadyToCheckHint: String {
        pick(
            zh: "点击下方按钮检测最新推送版本与更新日志",
            zhHant: "點擊下方按鈕偵測最新推送版本與更新日誌",
            en: "Click below to check for newly pushed releases and notes"
        )
    }

    static var updateMandatoryBadge: String {
        pick(zh: "推荐更新", zhHant: "推薦更新", en: "Recommended")
    }

    static var updateNotesSectionLabel: String {
        pick(zh: "更新内容", zhHant: "更新內容", en: "What's New")
    }

    static func updateDefaultNotes(version: String) -> String {
        pick(
            zh: "版本 v\(version) 已发布，包含体验优化与稳定性提升。",
            zhHant: "版本 v\(version) 已發布，包含體驗優化與穩定性提升。",
            en: "Version v\(version) is available with visual polish and stability improvements."
        )
    }

    static var updateDownloadingStatus: String {
        pick(zh: "正在下载更新包...", zhHant: "正在下載更新檔...", en: "Downloading update...")
    }

    static var updateVerifyingStatus: String {
        pick(zh: "正在校验安装包完整性...", zhHant: "正在校驗安裝包完整性...", en: "Verifying package integrity...")
    }

    static var updateInstallingStatus: String {
        pick(zh: "正在替换应用并准备重启...", zhHant: "正在替換應用程式並準備重啟...", en: "Installing update & preparing relaunch...")
    }

    static var updateReadyRelaunchStatus: String {
        pick(zh: "更新已就绪，即将自动重启...", zhHant: "更新已就緒，即將自動重啟...", en: "Update ready — relaunching shortly...")
    }

    static var updateDoNotCloseHint: String {
        pick(zh: "请稍候，升级完成后将自动重新打开小组件", zhHant: "請稍候，升級完成後將自動重新開啟小工具", en: "Please wait — the widget will relaunch automatically")
    }

    static var updateInstallNowButton: String {
        pick(zh: "立即下载并更新", zhHant: "立即下載並更新", en: "Download & Install")
    }

    static var updateOpenDownloadPageButton: String {
        pick(zh: "前往下载更新", zhHant: "前往下載更新", en: "Open Download Page")
    }

    static var updateRelaunchNowButton: String {
        pick(zh: "立即重启完成更新", zhHant: "立即重啟完成更新", en: "Restart to Finish Update")
    }

    static var updateViewReleaseNotesButton: String {
        pick(zh: "发布页", zhHant: "發布頁", en: "Release Page")
    }

    static var updateRemindLaterButton: String {
        pick(zh: "稍后提醒", zhHant: "稍後提醒", en: "Later")
    }

    static var updateSkipVersionButton: String {
        pick(zh: "跳过此版本", zhHant: "略過此版本", en: "Skip Version")
    }

    static var updateCancelDownloadButton: String {
        pick(zh: "取消下载", zhHant: "取消下載", en: "Cancel")
    }

    static var updateHideWindowButton: String {
        pick(zh: "后台继续", zhHant: "背景繼續", en: "Background")
    }

    static var updateCloseButton: String {
        pick(zh: "关闭", zhHant: "關閉", en: "Close")
    }

    static var updateRetryButton: String {
        pick(zh: "重试更新", zhHant: "重試更新", en: "Retry Update")
    }

    static var updateRetryCheckButton: String {
        pick(zh: "重新检查", zhHant: "重新檢查", en: "Try Again")
    }

    static var updateCheckAgainButton: String {
        pick(zh: "立即检查", zhHant: "立即檢查", en: "Check Now")
    }

    static var updateOpenReleasesButton: String {
        pick(zh: "查看历史版本", zhHant: "查看歷史版本", en: "All Releases")
    }

    static var updateErrorHeader: String {
        pick(zh: "检查更新失败", zhHant: "檢查更新失敗", en: "Update Check Failed")
    }

    static func updateCheckFailed(_ detail: String) -> String {
        pick(
            zh: "无法连接更新服务（\(detail)），请检查网络或代理设置。",
            zhHant: "無法連線更新服務（\(detail)），請檢查網路或代理設定。",
            en: "Unable to reach update service (\(detail)). Please check your network or proxy."
        )
    }

    static func updateDownloadFailed(_ detail: String) -> String {
        pick(
            zh: "下载更新包失败（\(detail)），可点击重试或前往发布页手动下载。",
            zhHant: "下載更新檔失敗（\(detail)），可點擊重試或前往發布頁手動下載。",
            en: "Download failed (\(detail)). Retry or open the release page manually."
        )
    }

    static func updateInstallFailed(_ detail: String) -> String {
        pick(
            zh: "安装更新失败（\(detail)），可前往发布页手动安装。",
            zhHant: "安裝更新失敗（\(detail)），可前往發布頁手動安裝。",
            en: "Installation failed (\(detail)). You can install manually from the release page."
        )
    }

    static var updateManualDragHint: String {
        pick(
            zh: "已在访达中打开新版应用，请将其拖入「应用程序」替换即可完成更新。",
            zhHant: "已在 Finder 中開啟新版應用程式，請將其拖入「應用程式」取代即可完成更新。",
            en: "Revealed the new app in Finder — drag it into Applications to complete the update."
        )
    }
}
