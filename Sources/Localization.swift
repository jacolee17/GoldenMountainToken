import Foundation

// MARK: - Bilingual Language Preference & Runtime Resolver (Simplified Chinese & English)

enum AppLanguagePreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case zhHans = "zh-Hans"
    case en     = "en"

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .system: return L10n.pick(zh: "跟随系统 (自动)", en: "Follow System (Auto)")
        case .zhHans: return "简体中文"
        case .en:     return "English"
        }
    }

    var shortChipTitle: String {
        switch self {
        case .system: return L10n.pick(zh: "自动", en: "Auto")
        case .zhHans: return "中文"
        case .en:     return "EN"
        }
    }

    func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        switch self {
        case .zhHans:
            return .zhHans
        case .en:
            return .en
        case .system:
            for lang in preferredLanguages {
                let lower = lang.lowercased()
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
        case "zh", "zh-hans", "zh_cn", "zh-cn", "cn", "chinese":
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
    case en     = "en"

    var isEnglish: Bool { self == .en }
    var isChinese: Bool { self == .zhHans }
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

// MARK: - Centralized Type-Safe Bilingual String Table

enum L10n {
    private static let state = LanguageStateBox()

    static var preference: AppLanguagePreference { state.preference }
    static var hasCLIOverride: Bool { state.hasCLIOverride }
    static var current: ResolvedLanguage { state.preference.resolve() }
    static var isEnglish: Bool { current == .en }
    static var isChinese: Bool { current == .zhHans }

    static func setCLIOverride(_ pref: AppLanguagePreference?) {
        state.setCLIOverride(pref)
    }

    static func setPreference(_ pref: AppLanguagePreference, clearCLIOverride: Bool = false) {
        state.setPreference(pref, clearCLIOverride: clearCLIOverride)
    }

    static func pick(zh: String, en: String, lang: ResolvedLanguage? = nil) -> String {
        let resolved = lang ?? current
        return resolved == .zhHans ? zh : en
    }

    // MARK: Menu Bar

    static func menuTitle(count: Int, platform: String) -> String {
        pick(
            zh: "日照金山 · 桌面群峰 (\(count) 座 · \(platform))",
            en: "Golden Mountain · Peaks (\(count) · \(platform))"
        )
    }

    static var menuAddPeak: String {
        pick(zh: "+ 在桌面新建一座山峰", en: "+ Add Desktop Peak")
    }

    static var menuRefreshNow: String {
        pick(zh: "立即刷新数据", en: "Refresh Data Now")
    }

    static func menuPlatform(_ current: String) -> String {
        pick(zh: "切换平台：\(current)", en: "Platform: \(current)")
    }

    static var menuAutoConnectAgents: String {
        pick(zh: "一键扫描并接入本机 Agent...", en: "Auto-Scan & Connect Agents...")
    }

    static func menuLanguage(_ current: String) -> String {
        pick(zh: "语言：\(current)", en: "Language: \(current)")
    }

    static func menuPeakRow(index: Int, peakName: String, windowTag: String, percent: Int) -> String {
        pick(
            zh: "山峰 \(index)：\(peakName) · \(windowTag) (\(percent)%)",
            en: "Peak \(index): \(peakName) · \(windowTag) (\(percent)%)"
        )
    }

    static var menuOpenConfigDir: String {
        pick(
            zh: "打开配置与日志目录 (~/.config/agy-fsd-dial)",
            en: "Open Config & Logs (~/.config/agy-fsd-dial)"
        )
    }

    static var menuFeedback: String {
        pick(zh: "反馈与建议...", en: "Feedback & Suggestions...")
    }

    static var menuQuit: String {
        pick(zh: "退出 日照金山表盘", en: "Quit Golden Mountain")
    }

    // MARK: Compact Widget Tooltips & Canvas

    static func helpSwitchPeak(current: String, next: String) -> String {
        pick(zh: "切换名山：\(current) → \(next)", en: "Switch Peak: \(current) → \(next)")
    }

    static var helpPinToDesktop: String {
        pick(zh: "切回桌面壁纸层", en: "Pin to Desktop Layer")
    }

    static var helpFloatOnTop: String {
        pick(zh: "置顶悬浮", en: "Float on Top")
    }

    static var helpToggleStudio: String {
        pick(zh: "展开混搭与多山峰控制面板", en: "Toggle Studio & Multi-Peak Panel")
    }

    static var helpToggleMetricWindow: String {
        pick(zh: "点击文字直接切换 5h / 1w", en: "Click to toggle 5h / 1w")
    }

    static func countdownToDawn(_ resetText: String) -> String {
        pick(zh: "距日出 \(resetText)", en: "\(resetText) to dawn")
    }

    // MARK: Expanded HUD

    static var syncing: String {
        pick(zh: "同步中...", en: "Syncing...")
    }

    static var justNow: String {
        pick(zh: "刚刚", en: "Just now")
    }

    static func helpSyncPlatform(_ platform: String) -> String {
        pick(zh: "立即同步 \(platform) 实时配额", en: "Sync \(platform) live quota now")
    }

    static var addPeakButton: String {
        pick(zh: "加一座山", en: "Add Peak")
    }

    static var helpAddPeak: String {
        pick(zh: "在桌面再放一座独立山峰", en: "Add another independent peak widget")
    }

    static var heroMetricLabel: String {
        pick(zh: "大字指标", en: "Hero Metric")
    }

    static var famousPeaksHeader: String {
        pick(zh: "世界名山 · FAMOUS PEAKS", en: "FAMOUS PEAKS")
    }

    static var presetsAndMixHeader: String {
        pick(zh: "皮肤预设 & 自由混搭", en: "PRESETS & MIX")
    }

    static var hideMixButton: String {
        pick(zh: "收起混搭 ▴", en: "Hide Mix ▴")
    }

    static var showMixButton: String {
        pick(zh: "自由混搭 ▾", en: "Customize ▾")
    }

    static var mixLabelFrame: String { pick(zh: "外框", en: "Frame") }
    static var mixLabelStyle: String { pick(zh: "画风", en: "Style") }
    static var mixLabelEmpty: String { pick(zh: "空山", en: "Empty") }
    static var mixLabelSky: String { pick(zh: "天象", en: "Sky") }

    static var liquidGlassSliderTitle: String {
        pick(zh: "液态玻璃 · Clear ↔ Regular", en: "Liquid Glass · Clear ↔ Regular")
    }

    static var kpiAtmosphereTitle: String {
        pick(zh: "山色天时", en: "ATMOSPHERE")
    }

    static var kpiDesktopPeaksTitle: String {
        pick(zh: "桌面群峰", en: "DESKTOP PEAKS")
    }

    static func kpiPeakCount(_ count: Int) -> String {
        pick(zh: "\(count) 座", en: count == 1 ? "1 Peak" : "\(count) Peaks")
    }

    static var daylightPreviewTitle: String {
        pick(
            zh: "此山昼夜预览 (0% 极夜 ↔ 100% 日照金山)",
            en: "Daylight Preview (0% Night ↔ 100% Alpenglow)"
        )
    }

    static var restoreAutoButton: String {
        pick(zh: "恢复自动", en: "Auto")
    }

    static var autoConnectButton: String {
        pick(zh: "一键接入", en: "Auto-Connect")
    }

    static var helpAutoConnect: String {
        pick(
            zh: "自动扫描本机已安装的 Agent 并配置桥接",
            en: "Auto-scan installed agents and configure hooks"
        )
    }

    static func helpSwitchPlatform(_ platform: String) -> String {
        pick(zh: "切换到 \(platform)", en: "Switch to \(platform)")
    }

    static func waitingPlatformData(_ platform: String) -> String {
        pick(zh: "等待 \(platform) 数据", en: "Waiting for \(platform)")
    }

    static var clickToBindPeak: String {
        pick(zh: "点选绑定此山峰", en: "Click to bind peak")
    }

    static func noLiveQuotaFromPlatform(_ platform: String) -> String {
        pick(
            zh: "暂未收到 \(platform) 实时配额",
            en: "No live quota from \(platform) yet"
        )
    }

    static func connectPlatformChip(_ shortLabel: String) -> String {
        pick(zh: "一键接入 \(shortLabel)", en: "Connect \(shortLabel)")
    }

    static var viewAllPlatformsChip: String {
        pick(zh: "查看全部平台", en: "All Platforms")
    }

    static func connectedAccountStatus(email: String, updated: String) -> String {
        pick(
            zh: "已连账号 \(email) · 快照 \(updated)",
            en: "Account \(email) · Snapshot \(updated)"
        )
    }

    static func waitingForData(_ platform: String) -> String {
        pick(
            zh: "等待接入数据（\(platform)）",
            en: "Waiting for data (\(platform))"
        )
    }

    static var autoConnectLocalAgentsChip: String {
        pick(zh: "一键接入本机 Agent", en: "Auto-Connect Agents")
    }

    static var refreshNowChip: String {
        pick(zh: "立即刷新", en: "Refresh Now")
    }

    static var removePeakButton: String {
        pick(zh: "移除这座桌面山峰", en: "Remove This Peak")
    }

    static var languageRowLabel: String {
        pick(zh: "界面语言", en: "Language")
    }

    // MARK: Settings & Calibration Drawer

    static var hideSettingsButton: String {
        pick(zh: "收起设置 ▴", en: "Hide Settings ▴")
    }

    static var setupCalibrateButton: String {
        pick(zh: "接入 / 校准 ▾", en: "Setup / Calibrate ▾")
    }

    static func liveWaitingData(_ platform: String) -> String {
        pick(
            zh: "LIVE 模式等待数据（\(platform)）",
            en: "Waiting for LIVE data (\(platform))"
        )
    }

    static var manualCalibrateChip: String {
        pick(zh: "手动校准", en: "Calibrate")
    }

    static var hideCalibrateChip: String {
        pick(zh: "收起校准", en: "Hide Calibrate")
    }

    static var menuBarIconLabel: String {
        pick(zh: "菜单栏图标:", en: "Menu Bar Icon:")
    }

    static var menuBarVisibleButton: String {
        pick(zh: "显示中（点击隐身）", en: "Visible (Hide)")
    }

    static var menuBarHiddenButton: String {
        pick(zh: "已隐身（点击显示）", en: "Hidden (Show)")
    }

    static var controlLawLabel: String {
        pick(zh: "控制律:", en: "Filter Law:")
    }

    static var filterAsymmetricShort: String {
        pick(zh: "非对称阻尼", en: "Asymmetric")
    }

    static var filterRawShort: String {
        pick(zh: "原始直出", en: "Raw")
    }

    static var customCommandPlaceholder: String {
        pick(zh: "输入输出 JSON 的命令", en: "Enter command outputting JSON")
    }

    static var applyButton: String {
        pick(zh: "应用", en: "Apply")
    }

    static var autoConnectShortChip: String {
        pick(zh: "一键接入 Agent", en: "Auto-Connect")
    }

    static var snapshotDirChip: String {
        pick(zh: "快照目录", en: "Config Dir")
    }

    static var writeLiveAndSwitchButton: String {
        pick(zh: "写入 LIVE 快照并切换", en: "Write LIVE Snapshot & Switch")
    }

    // MARK: TelemetryHub Status & Error Messages

    static func switchedPlatform(_ platform: String) -> String {
        pick(zh: "已切换到 \(platform)", en: "Switched to \(platform)")
    }

    static func switchedPlatformScanning(_ platform: String) -> String {
        pick(
            zh: "已切换到 \(platform)，正在自动检测并接入...",
            en: "Switched to \(platform), scanning & connecting..."
        )
    }

    static func switchedPlatformInMode(_ platform: String, modeBadge: String) -> String {
        pick(
            zh: "已切换到 \(platform)（当前为 \(modeBadge) 模式）",
            en: "Switched to \(platform) (\(modeBadge) mode)"
        )
    }

    static var syncScriptNotFound: String {
        pick(
            zh: "未找到 agent-hub-sync.py 同步脚本",
            en: "Sync script agent-hub-sync.py not found"
        )
    }

    static func syncingPlatformQuota(_ platform: String) -> String {
        pick(
            zh: "正在同步 \(platform) 实时配额...",
            en: "Syncing \(platform) live quota..."
        )
    }

    static func syncedWithSources(_ sources: String, time: String) -> String {
        pick(zh: "已同步 [\(sources)] (\(time))", en: "Synced [\(sources)] (\(time))")
    }

    static func syncedLatest(time: String) -> String {
        pick(zh: "已同步最新配额 (\(time))", en: "Synced latest quota (\(time))")
    }

    static var agyLoginRequired: String {
        pick(
            zh: "agy CLI 未登录（请在终端运行 agy 登录，或切换其他平台）",
            en: "agy CLI not signed in (run 'agy' in Terminal or switch platform)"
        )
    }

    static func noSourceDetected(_ platform: String) -> String {
        pick(
            zh: "未检测到 \(platform) 数据源，点「一键接入」自动配置",
            en: "No \(platform) data source detected — click 'Auto-Connect'"
        )
    }

    static func syncTimedOut(code: Int32, platform: String) -> String {
        pick(
            zh: "同步超时 (code=\(code))，请检查网络代理或 \(platform) 登录状态",
            en: "Sync timed out (code=\(code)) — check proxy or \(platform) login"
        )
    }

    static var connectorScriptNotFound: String {
        pick(
            zh: "未找到 connect-agents.py 接入向导",
            en: "Connector script connect-agents.py not found"
        )
    }

    static func scanningAndConnecting(_ platform: String) -> String {
        pick(
            zh: "正在扫描并接入 \(platform)...",
            en: "Scanning & connecting \(platform)..."
        )
    }

    static var scanCompleted: String {
        pick(zh: "接入扫描已完成", en: "Agent scan completed")
    }

    static func noInstalledAgents(hint: String) -> String {
        pick(
            zh: "未检测到已安装 Agent（\(hint)）",
            en: "No installed agents detected (\(hint))"
        )
    }

    static func detectedAndConnected(_ agents: String) -> String {
        pick(zh: "已检测并接入：\(agents)", en: "Detected & connected: \(agents)")
    }

    static func scanFailed(_ error: String) -> String {
        pick(zh: "接入扫描失败：\(error)", en: "Agent scan failed: \(error)")
    }

    static var snapshotWrittenSwitchedLive: String {
        pick(zh: "已写入快照并切到 LIVE", en: "Snapshot written & switched to LIVE")
    }

    static var bridgeScriptGenerated: String {
        pick(
            zh: "桥接脚本已生成：~/.config/agy-fsd-dial/agy-statusline-bridge.sh",
            en: "Bridge script created: ~/.config/agy-fsd-dial/agy-statusline-bridge.sh"
        )
    }

    static func generationFailed(_ error: String) -> String {
        pick(zh: "生成失败：\(error)", en: "Creation failed: \(error)")
    }

    static var waitingForSnapshotFile: String {
        pick(
            zh: "等待快照：~/.config/agy-fsd-dial/quota_snapshot.json",
            en: "Waiting for snapshot: ~/.config/agy-fsd-dial/quota_snapshot.json"
        )
    }

    static var cannotReadSnapshotFile: String {
        pick(zh: "无法读取快照文件", en: "Unable to read snapshot file")
    }

    static func unrecognizedJsonFormat(_ reason: String) -> String {
        pick(zh: "JSON 格式未识别：\(reason)", en: "Unrecognized JSON format: \(reason)")
    }

    static var emptyCustomCommandError: String {
        pick(
            zh: "请在展开面板中填写输出 JSON 的自定义命令",
            en: "Please enter a custom command outputting JSON in the panel"
        )
    }

    static var invalidCommandJsonError: String {
        pick(zh: "命令输出非合法配额 JSON", en: "Command output is not valid quota JSON")
    }

    static func commandExecFailed(_ error: String) -> String {
        pick(zh: "命令执行失败：\(error)", en: "Command execution failed: \(error)")
    }

    // MARK: Feedback Sheet

    static var feedbackTitle: String {
        pick(zh: "反馈与建议", en: "Feedback & Suggestions")
    }

    static func feedbackSubtitle(version: String) -> String {
        pick(
            zh: "日照金山 v\(version) · 欢迎提交问题或新平台需求",
            en: "Golden Mountain v\(version) · Report issues or request new platforms"
        )
    }

    static var feedbackTitleFieldLabel: String {
        pick(zh: "标题（选填）", en: "Title (Optional)")
    }

    static var feedbackTitlePlaceholder: String {
        pick(zh: "一句话概括遇到的问题或建议", en: "Briefly summarize your issue or suggestion")
    }

    static var feedbackBodyFieldLabel: String {
        pick(zh: "详细描述", en: "Details")
    }

    static var feedbackBodyPlaceholder: String {
        pick(
            zh: "请描述复现步骤、使用的 Agent 平台，或希望新增的功能...",
            en: "Describe steps to reproduce, the Agent platform you use, or the feature you'd like..."
        )
    }

    static var feedbackContactFieldLabel: String {
        pick(zh: "联系方式（选填，方便回复你）", en: "Contact (Optional, for follow-up)")
    }

    static var feedbackContactPlaceholder: String {
        pick(zh: "邮箱 / GitHub / 微信", en: "Email / GitHub / WeChat")
    }

    static var feedbackDiagnosticsToggle: String {
        pick(
            zh: "附带匿名环境信息（macOS 版本、当前平台、山峰数，不含账号与 Token）",
            en: "Include anonymous environment info (macOS version, platform, peak count — no account/tokens)"
        )
    }

    static var feedbackSending: String {
        pick(zh: "发送中...", en: "Sending...")
    }

    static var feedbackSendDirect: String {
        pick(zh: "直接发送", en: "Send Now")
    }

    static var feedbackSubmitGitHubIssue: String {
        pick(zh: "提交 GitHub Issue", en: "Open GitHub Issue")
    }

    static var feedbackHelpGitHubIssue: String {
        pick(
            zh: "自动预填内容并在浏览器打开 GitHub Issue（推荐）",
            en: "Pre-fill and open a GitHub Issue in your browser (Recommended)"
        )
    }

    static var feedbackSendEmail: String {
        pick(zh: "发邮件", en: "Email")
    }

    static func feedbackHelpEmail(_ email: String) -> String {
        pick(zh: "调用系统邮件发送至 \(email)", en: "Open default mail app to send to \(email)")
    }

    static var feedbackCopy: String {
        pick(zh: "复制", en: "Copy")
    }

    static var feedbackHelpCopy: String {
        pick(zh: "复制完整反馈内容到剪贴板", en: "Copy full feedback text to clipboard")
    }

    static var feedbackDefaultSubjectSuffix: String {
        pick(zh: "日照金山桌面小部件反馈", en: "Golden Mountain Widget Feedback")
    }

    static var feedbackTemplateCategoryHeading: String {
        pick(zh: "### 反馈类型", en: "### Category")
    }

    static var feedbackTemplateDetailsHeading: String {
        pick(zh: "### 详细描述", en: "### Details")
    }

    static var feedbackTemplateNotProvided: String {
        pick(zh: "（未填写）", en: "(Not provided)")
    }

    static var feedbackTemplateContactHeading: String {
        pick(zh: "### 联系方式", en: "### Contact")
    }

    static var feedbackTemplateDiagnosticsHeading: String {
        pick(zh: "### 匿名环境信息", en: "### Anonymous Environment")
    }

    static func feedbackDiagAppVersion(_ version: String, flavor: String) -> String {
        pick(
            zh: "- App 版本: \(version) (flavor=\(flavor))",
            en: "- App Version: \(version) (flavor=\(flavor))"
        )
    }

    static func feedbackDiagOSVersion(_ osVer: String) -> String {
        pick(zh: "- 系统版本: \(osVer)", en: "- macOS Version: \(osVer)")
    }

    static func feedbackDiagPlatform(_ platform: String) -> String {
        pick(zh: "- 当前平台: \(platform)", en: "- Active Platform: \(platform)")
    }

    static func feedbackDiagPeaks(_ count: Int) -> String {
        pick(zh: "- 桌面山峰数: \(count)", en: "- Desktop Peaks: \(count)")
    }

    static func feedbackDiagSnapshot(_ status: String) -> String {
        pick(zh: "- 快照状态: \(status)", en: "- Snapshot Status: \(status)")
    }

    static var feedbackOpenedGitHubBanner: String {
        pick(
            zh: "已在浏览器打开 GitHub Issue 提交页（内容已自动预填）",
            en: "Opened GitHub Issue form in browser (pre-filled)"
        )
    }

    static func feedbackOpenedMailBanner(_ email: String) -> String {
        pick(
            zh: "已调起邮件客户端（收件人：\(email)）",
            en: "Opened mail composer (To: \(email))"
        )
    }

    static func feedbackMailFallbackCopiedBanner(_ email: String) -> String {
        pick(
            zh: "未检测到默认邮件客户端，已自动复制到剪贴板，可发至 \(email)",
            en: "No default mail app found — copied to clipboard; please send to \(email)"
        )
    }

    static func feedbackCopiedBanner(_ email: String) -> String {
        pick(
            zh: "已复制反馈内容到剪贴板（收件邮箱：\(email)）",
            en: "Copied feedback to clipboard (Contact: \(email))"
        )
    }

    static var feedbackEmptyBodyWarning: String {
        pick(zh: "请先填写一点反馈描述再发送", en: "Please enter a brief description before sending")
    }

    static var feedbackSendingBanner: String {
        pick(zh: "正在发送反馈...", en: "Sending feedback...")
    }

    static var feedbackSentSuccessBanner: String {
        pick(zh: "反馈已直接发送成功，感谢！", en: "Feedback sent successfully — thank you!")
    }

    static var feedbackSendFailedBanner: String {
        pick(
            zh: "直发失败，请改用「发邮件」或「复制」提交",
            en: "Direct send failed — please use Email or Copy instead"
        )
    }
}
