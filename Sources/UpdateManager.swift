import Foundation
import AppKit
import Combine
import CommonCrypto

// MARK: - App Update Configuration & Push Manifest Models

enum UpdateConfig {
    static let defaultEndpointURLString = "https://goldenmountaintoken.vercel.app/api/update"

    static var isProEdition: Bool {
        Bundle.main.bundleIdentifier == "com.goldentoken.app"
    }

    static var editionCode: String {
        isProEdition ? "pro" : "oss"
    }

    static var defaultReleaseRepo: String {
        isProEdition ? "jacolee17/goldentoken-releases" : "jacolee17/GoldenMountainToken"
    }

    static var releaseRepo: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "GTReleaseRepo") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "GMTReleaseRepo") as? String)
        if let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty {
            return trimmed
        }
        return defaultReleaseRepo
    }

    static var endpointBaseURL: URL? {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "GTUpdateEndpoint") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "GMTUpdateEndpoint") as? String)
        if let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
           !trimmed.isEmpty,
           let custom = URL(string: trimmed) {
            return custom
        }
        return URL(string: defaultEndpointURLString)
    }

    static var currentVersion: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.1.0"
        return normalizeVersion(raw)
    }

    static var currentBuild: Int {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
           let num = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return num
        }
        return 1
    }

    static var currentVersionDisplay: String {
        "v\(currentVersion) (\(currentBuild))"
    }

    static var localPreviewManifestPath: String {
        "\(DialPaths.configDir)/update_preview.json"
    }

    static var fallbackReleasesPageURL: URL {
        URL(string: "https://github.com/\(releaseRepo)/releases")!
    }

    static func normalizeVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        return s
    }

    /// Semantic version comparison returning -1, 0, or 1.
    static func compareSemver(_ aRaw: String, _ bRaw: String) -> Int {
        let aStr = normalizeVersion(aRaw)
        let bStr = normalizeVersion(bRaw)
        if aStr.isEmpty && bStr.isEmpty { return 0 }
        if aStr.isEmpty { return -1 }
        if bStr.isEmpty { return 1 }

        let aSplit = aStr.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let bSplit = bStr.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let aCore = aSplit[0].split(separator: ".").map { Int($0) ?? 0 }
        let bCore = bSplit[0].split(separator: ".").map { Int($0) ?? 0 }
        let len = max(max(aCore.count, bCore.count), 3)

        for i in 0..<len {
            let av = i < aCore.count ? aCore[i] : 0
            let bv = i < bCore.count ? bCore[i] : 0
            if av > bv { return 1 }
            if av < bv { return -1 }
        }

        let aPre = aSplit.count > 1 ? String(aSplit[1]) : ""
        let bPre = bSplit.count > 1 ? String(bSplit[1]) : ""
        if aPre.isEmpty && !bPre.isEmpty { return 1 }
        if !aPre.isEmpty && bPre.isEmpty { return -1 }
        if aPre != bPre { return aPre > bPre ? 1 : -1 }
        return 0
    }

    static func isNewer(
        remoteVersion: String,
        remoteBuild: Int?,
        thanLocalVersion localVersion: String = currentVersion,
        localBuild: Int = currentBuild
    ) -> Bool {
        let cmp = compareSemver(remoteVersion, localVersion)
        if cmp > 0 { return true }
        if cmp < 0 { return false }
        if let rb = remoteBuild, rb > 0, localBuild > 0 {
            return rb > localBuild
        }
        return false
    }
}

struct UpdateReleaseInfo: Codable, Equatable, Sendable {
    var version: String
    var build: Int?
    var publishedAt: String?
    var titleZh: String
    var titleZhHant: String
    var titleEn: String
    var notesZh: String
    var notesZhHant: String
    var notesEn: String
    var downloadURL: URL?
    var dmgURL: URL?
    var releaseURL: URL
    var sha256: String?
    var mandatory: Bool
    var showWidgetBadge: Bool
    var pushId: String
    var source: String

    var localizedTitle: String {
        L10n.pick(zh: titleZh, zhHant: titleZhHant, en: titleEn)
    }

    var localizedNotes: String {
        let chosen = L10n.pick(zh: notesZh, zhHant: notesZhHant, en: notesEn)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !chosen.isEmpty { return chosen }
        return L10n.updateDefaultNotes(version: version)
    }

    var formattedPublishedDate: String? {
        guard let raw = publishedAt?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let parsed = iso.date(from: raw) ?? ISO8601DateFormatter().date(from: raw)
        guard let date = parsed else {
            return String(raw.prefix(10))
        }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: date)
    }

    var preferredDownloadURL: URL? {
        downloadURL ?? dmgURL
    }
}

enum UpdateState: Equatable, Sendable {
    case idle
    case checking
    case upToDate(checkedAt: Date)
    case available(UpdateReleaseInfo)
    case downloading(UpdateReleaseInfo, progress: Double, bytesReceived: Int64, bytesExpected: Int64)
    case verifying(UpdateReleaseInfo)
    case installing(UpdateReleaseInfo)
    case readyToRelaunch(UpdateReleaseInfo)
    case failed(message: String, release: UpdateReleaseInfo?)

    var isBusy: Bool {
        switch self {
        case .checking, .downloading, .verifying, .installing:
            return true
        default:
            return false
        }
    }
}

// MARK: - Download Delegate Bridge (Background Thread -> @MainActor)

private final class UpdateDownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Double, Int64, Int64) -> Void
    private let onComplete: @Sendable (Result<URL, Error>) -> Void
    private var lastProgressEmit: TimeInterval = 0
    private var completed = false
    private let lock = NSLock()

    init(
        onProgress: @escaping @Sendable (Double, Int64, Int64) -> Void,
        onComplete: @escaping @Sendable (Result<URL, Error>) -> Void
    ) {
        self.onProgress = onProgress
        self.onComplete = onComplete
    }

    private func finishOnce(_ result: Result<URL, Error>) {
        lock.lock()
        guard !completed else {
            lock.unlock()
            return
        }
        completed = true
        lock.unlock()
        onComplete(result)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        lock.lock()
        let shouldEmit = (now - lastProgressEmit >= 0.08) || (totalBytesExpectedToWrite > 0 && totalBytesWritten >= totalBytesExpectedToWrite)
        if shouldEmit { lastProgressEmit = now }
        lock.unlock()
        guard shouldEmit else { return }

        let progress: Double
        if totalBytesExpectedToWrite > 0 {
            progress = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        } else {
            progress = 0.0
        }
        onProgress(progress, totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let err = NSError(
                domain: "UpdateDownload",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"]
            )
            finishOnce(.failure(err))
            return
        }

        // Move immediately out of URLSession's ephemeral temp location before delegate returns
        let fm = FileManager.default
        let stagingDir = fm.temporaryDirectory.appendingPathComponent("gt_update_\(UUID().uuidString)", isDirectory: true)
        do {
            try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
            let suggested = downloadTask.response?.suggestedFilename
                ?? downloadTask.originalRequest?.url?.lastPathComponent
                ?? "update.zip"
            let safeName = suggested.isEmpty ? "update.zip" : suggested
            let dst = stagingDir.appendingPathComponent(safeName)
            try? fm.removeItem(at: dst)
            try fm.moveItem(at: location, to: dst)
            finishOnce(.success(dst))
        } catch {
            finishOnce(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            finishOnce(.failure(error))
        }
    }
}

// MARK: - App Update Manager (Background Push Polling + One-Click Self-Updater)

@MainActor
final class AppUpdateManager: ObservableObject {
    @Published var state: UpdateState = .idle {
        didSet {
            switch state {
            case .downloading, .verifying, .installing, .readyToRelaunch:
                break
            default:
                if activeUpdateWidgetId != nil {
                    activeUpdateWidgetId = nil
                }
            }
        }
    }
    @Published var availableRelease: UpdateReleaseInfo? = nil
    @Published var lastCheckedAt: Date? = nil
    @Published var skippedVersion: String?
    @Published var dismissedPushId: String?
    @Published var activeUpdateWidgetId: String? = nil

    var onPersistenceChanged: ((String?, String?) -> Void)?
    var onBeforeRelaunch: (() -> Void)?
    var onRequestGracefulTerminate: (() -> Void)?

    private var periodicTimer: Timer?
    private var initialCheckTask: Task<Void, Never>?
    private var previewUpdateTask: Task<Void, Never>?
    private var activeDownloadSession: URLSession?
    private var activeDownloadTask: URLSessionDownloadTask?
    private var downloadDelegate: UpdateDownloadDelegate?
    private var stagedInstallAppURL: URL?
    private var stagedCleanupDirURL: URL?
    private var isPreviewMode: Bool = false

    init(
        skippedVersion: String? = nil,
        dismissedPushId: String? = nil,
        autoStart: Bool = true
    ) {
        self.skippedVersion = skippedVersion
        self.dismissedPushId = dismissedPushId
        if autoStart {
            startBackgroundChecks()
        }
    }

    func stopBackgroundChecks() {
        periodicTimer?.invalidate()
        periodicTimer = nil
        initialCheckTask?.cancel()
        initialCheckTask = nil
        previewUpdateTask?.cancel()
        previewUpdateTask = nil
    }

    // MARK: - Derived UI Flags

    var hasAvailableUpdate: Bool {
        availableRelease != nil
    }

    var shouldShowWidgetPrompt: Bool {
        switch state {
        case .downloading, .verifying, .installing, .readyToRelaunch:
            return true
        default:
            break
        }
        guard let rel = availableRelease, rel.showWidgetBadge else { return false }
        if !rel.mandatory {
            if let skipped = skippedVersion, UpdateConfig.compareSemver(rel.version, skipped) == 0 {
                return false
            }
            if let dismissed = dismissedPushId, dismissed == rel.pushId {
                return false
            }
        }
        return true
    }

    var isDownloadingOrInstalling: Bool {
        switch state {
        case .downloading, .verifying, .installing:
            return true
        default:
            return false
        }
    }

    var isUpdateInFlight: Bool {
        switch state {
        case .downloading, .verifying, .installing, .readyToRelaunch:
            return true
        default:
            return false
        }
    }

    /// Returns true for all OTHER mountain widgets once one widget has started updating,
    /// so sibling Update buttons turn grayed-out and non-clickable.
    func isWidgetDisabledDuringUpdate(_ widgetId: String) -> Bool {
        guard isUpdateInFlight, let activeId = activeUpdateWidgetId else { return false }
        return activeId != widgetId
    }

    // MARK: - Scheduling & Preview

    func startBackgroundChecks() {
        initialCheckTask?.cancel()
        initialCheckTask = Task { [weak self] in
            // Delay initial check slightly so launch & widget animation start at 120fps without contention
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard !Task.isCancelled else { return }
            await self?.checkForUpdates(userInitiated: false)
        }

        periodicTimer?.invalidate()
        // Poll every 2 hours so server-pushed updates appear on desktop widgets automatically
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 7200.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.checkForUpdates(userInitiated: false)
            }
        }
    }

    /// Injects a synthetic local preview release (invoked via `--preview-update` CLI flag)
    func enablePreviewUpdate(version: String = "1.9.9") {
        isPreviewMode = true
        let rel = UpdateReleaseInfo(
            version: version,
            build: 999,
            publishedAt: ISO8601DateFormatter().string(from: Date()),
            titleZh: UpdateConfig.isProEdition ? "算力群峰 Pro v\(version)" : "日照金山 v\(version)",
            titleZhHant: UpdateConfig.isProEdition ? "算力群峰 Pro v\(version)" : "日照金山 v\(version)",
            titleEn: UpdateConfig.isProEdition ? "GoldenToken Pro v\(version)" : "Golden Mountain v\(version)",
            notesZh: "• 纯液态玻璃三层纵深山脊线与镜湖倒影光痕\n• 新增桌面小组件中央液态玻璃「更新」按钮与悬停点击微光效\n• 支持一键自动下载、校验并无感重启升级",
            notesZhHant: "• 純液態玻璃三層縱深山脊線與鏡湖倒影光痕\n• 新增桌面小工具中央液態玻璃「更新」按鈕與懸停點擊微光效\n• 支援一鍵自動下載、校驗並無感重啟升級",
            notesEn: "• 3-tier sculpted Liquid Glass mountain depth lines & mirror-lake echoes\n• New centered Liquid Glass Update button with tactile hover & click optics\n• One-click in-app download, SHA-256 verification & seamless relaunch",
            downloadURL: nil,
            dmgURL: nil,
            releaseURL: UpdateConfig.fallbackReleasesPageURL,
            sha256: nil,
            mandatory: false,
            showWidgetBadge: true,
            pushId: "preview-\(version)",
            source: "cli_preview"
        )
        self.dismissedPushId = nil
        self.skippedVersion = nil
        self.availableRelease = rel
        self.state = .available(rel)
        self.lastCheckedAt = Date()
    }

    // MARK: - Update Check (Local Preview -> Push API -> GitHub Releases Fallback)

    func checkForUpdates(userInitiated: Bool) async {
        if isDownloadingOrInstalling { return }
        if isPreviewMode && !userInitiated { return }

        if userInitiated {
            // Manual check clears any previous version skip so user can always re-discover updates
            if skippedVersion != nil {
                skippedVersion = nil
                onPersistenceChanged?(nil, dismissedPushId)
            }
            state = .checking
        }

        // 1. Optional local developer preview manifest (`~/.config/.../update_preview.json`)
        if let localRel = loadLocalPreviewManifest() {
            lastCheckedAt = Date()
            if UpdateConfig.isNewer(remoteVersion: localRel.version, remoteBuild: localRel.build) || localRel.source == "local_preview" {
                availableRelease = localRel
                state = .available(localRel)
                return
            }
        }

        // 2. Primary Vercel Push-Update Relay (`/api/update`) with automatic fallback to GitHub Releases API
        do {
            let fetched: UpdateReleaseInfo?
            if let pushRel = try? await fetchFromPushEndpoint() {
                fetched = pushRel
            } else {
                fetched = try await fetchFromGitHubReleases()
            }

            let now = Date()
            lastCheckedAt = now

            guard let rel = fetched,
                  UpdateConfig.isNewer(remoteVersion: rel.version, remoteBuild: rel.build) else {
                availableRelease = nil
                if userInitiated || state == .checking {
                    state = .upToDate(checkedAt: now)
                } else {
                    state = .idle
                }
                return
            }

            // If this is a brand-new pushId, automatically un-dismiss the widget prompt
            if let dismissed = dismissedPushId, dismissed != rel.pushId {
                dismissedPushId = nil
                onPersistenceChanged?(skippedVersion, nil)
            }

            availableRelease = rel
            state = .available(rel)
        } catch {
            lastCheckedAt = Date()
            if userInitiated {
                state = .failed(message: L10n.updateCheckFailed(error.localizedDescription), release: availableRelease)
            }
        }
    }

    // MARK: - User Actions (Snooze / Skip / Open Release Page / Download & Install)

    func dismissWidgetPrompt() {
        guard let rel = availableRelease, !rel.mandatory else { return }
        dismissedPushId = rel.pushId
        onPersistenceChanged?(skippedVersion, dismissedPushId)
    }

    func skipCurrentVersion() {
        guard let rel = availableRelease, !rel.mandatory else { return }
        skippedVersion = rel.version
        dismissedPushId = rel.pushId
        onPersistenceChanged?(skippedVersion, dismissedPushId)
    }

    func openReleasePage() {
        let url = availableRelease?.releaseURL ?? UpdateConfig.fallbackReleasesPageURL
        NSWorkspace.shared.open(url)
    }

    func cancelDownload() {
        previewUpdateTask?.cancel()
        previewUpdateTask = nil
        activeDownloadTask?.cancel()
        activeDownloadTask = nil
        activeDownloadSession?.invalidateAndCancel()
        activeDownloadSession = nil
        downloadDelegate = nil
        if let rel = availableRelease {
            state = .available(rel)
        } else {
            state = .idle
        }
    }

    /// Invoked directly when the user clicks the centered Liquid Glass "更新" button on any desktop widget.
    /// Starts silent background download & install with zero modal popup whenever a payload is available;
    /// records the initiating widget so all other mountains' update buttons turn grayed-out and non-clickable.
    func startSilentWidgetUpdate(fromWidgetId: String? = nil, onNeedsSheet: () -> Void) {
        if let wid = fromWidgetId, isWidgetDisabledDuringUpdate(wid) {
            return
        }
        if isDownloadingOrInstalling {
            onNeedsSheet()
            return
        }
        if case .readyToRelaunch = state, let rel = availableRelease, stagedInstallAppURL != nil {
            applyStagedUpdateAndRelaunch(release: rel)
            return
        }
        if case .failed = state {
            onNeedsSheet()
            return
        }
        guard let rel = availableRelease else {
            onNeedsSheet()
            return
        }
        if rel.preferredDownloadURL != nil {
            activeUpdateWidgetId = fromWidgetId
            startDownloadAndInstall()
            return
        }
        if rel.source == "local_preview" || rel.source == "cli_preview" {
            activeUpdateWidgetId = fromWidgetId
            runSilentPreviewSelfUpdate(release: rel)
            return
        }
        onNeedsSheet()
    }

    private func runSilentPreviewSelfUpdate(release: UpdateReleaseInfo) {
        previewUpdateTask?.cancel()
        state = .downloading(release, progress: 0.04, bytesReceived: 0, bytesExpected: 12_582_912)
        previewUpdateTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let totalBytes: Int64 = 12_582_912
            let steps = 20
            for i in 1...steps {
                try? await Task.sleep(nanoseconds: 75_000_000)
                guard !Task.isCancelled else { return }
                let frac = Double(i) / Double(steps)
                self.state = .downloading(release, progress: frac, bytesReceived: Int64(Double(totalBytes) * frac), bytesExpected: totalBytes)
            }
            self.state = .verifying(release)
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }

            self.state = .installing(release)
            try? await Task.sleep(nanoseconds: 320_000_000)
            guard !Task.isCancelled else { return }

            // Clear local preview override so the relaunched app comes up cleanly in its exact position
            try? FileManager.default.removeItem(atPath: UpdateConfig.localPreviewManifestPath)

            let currentBundlePath = Bundle.main.bundlePath
            if currentBundlePath.hasSuffix(".app") {
                self.relaunchCurrentBundleInPlace(bundlePath: currentBundlePath, release: release)
            } else {
                self.isPreviewMode = false
                self.availableRelease = nil
                self.state = .upToDate(checkedAt: Date())
            }
        }
    }

    private func relaunchCurrentBundleInPlace(bundlePath: String, release: UpdateReleaseInfo) {
        let pid = ProcessInfo.processInfo.processIdentifier
        let script = """
        OLD_PID=\(pid)
        APP=\(Self.shellQuote(bundlePath))
        i=0
        while kill -0 "$OLD_PID" 2>/dev/null; do
          sleep 0.08
          i=$((i + 1))
          [ "$i" -ge 125 ] && break
        done
        /usr/bin/open -g -n "$APP"
        """
        onBeforeRelaunch?()
        onRequestGracefulTerminate?()
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "/usr/bin/nohup /bin/sh -c \(Self.shellQuote(script)) >/dev/null 2>&1 &"]
        if (try? p.run()) != nil {
            state = .readyToRelaunch(release)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 60_000_000)
                NSApp.terminate(nil)
            }
        } else {
            isPreviewMode = false
            availableRelease = nil
            state = .upToDate(checkedAt: Date())
        }
    }

    func startDownloadAndInstall() {
        guard let rel = availableRelease else { return }
        if case .readyToRelaunch = state, stagedInstallAppURL != nil {
            applyStagedUpdateAndRelaunch(release: rel)
            return
        }
        guard !isDownloadingOrInstalling else { return }

        guard let downloadURL = rel.preferredDownloadURL else {
            if rel.source == "local_preview" || rel.source == "cli_preview" {
                runSilentPreviewSelfUpdate(release: rel)
                return
            }
            // Release has no direct downloadable archive -> gracefully open release page in browser
            NSWorkspace.shared.open(rel.releaseURL)
            return
        }

        state = .downloading(rel, progress: 0.0, bytesReceived: 0, bytesExpected: -1)

        // Direct local archive support (`file://...zip` or `.dmg`) for end-to-end offline testing
        if downloadURL.isFileURL {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let stagedResult: Result<URL, Error> = await Task.detached(priority: .userInitiated) {
                    do {
                        let fm = FileManager.default
                        let stagingDir = fm.temporaryDirectory.appendingPathComponent("gt_update_\(UUID().uuidString)", isDirectory: true)
                        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
                        let dst = stagingDir.appendingPathComponent(downloadURL.lastPathComponent)
                        try fm.copyItem(at: downloadURL, to: dst)
                        return .success(dst)
                    } catch {
                        return .failure(error)
                    }
                }.value
                switch stagedResult {
                case .success(let stagedFile):
                    self.state = .downloading(rel, progress: 1.0, bytesReceived: 0, bytesExpected: 0)
                    await self.verifyAndPrepareArchive(fileURL: stagedFile, release: rel)
                case .failure(let error):
                    self.state = .failed(message: L10n.updateDownloadFailed(error.localizedDescription), release: rel)
                }
            }
            return
        }

        let delegate = UpdateDownloadDelegate(
            onProgress: { [weak self] progress, received, expected in
                Task { @MainActor [weak self] in
                    guard let self, case .downloading(let activeRel, _, _, _) = self.state else { return }
                    self.state = .downloading(activeRel, progress: progress, bytesReceived: received, bytesExpected: expected)
                }
            },
            onComplete: { [weak self] result in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.activeDownloadTask = nil
                    self.activeDownloadSession?.finishTasksAndInvalidate()
                    self.activeDownloadSession = nil
                    self.downloadDelegate = nil
                    switch result {
                    case .success(let fileURL):
                        await self.verifyAndPrepareArchive(fileURL: fileURL, release: rel)
                    case .failure(let error):
                        let nsErr = error as NSError
                        if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
                            self.state = .available(rel)
                        } else {
                            self.state = .failed(message: L10n.updateDownloadFailed(error.localizedDescription), release: rel)
                        }
                    }
                }
            }
        )

        let cfg = URLSessionConfiguration.default
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 600
        let session = URLSession(configuration: cfg, delegate: delegate, delegateQueue: nil)
        var req = URLRequest(url: downloadURL)
        req.setValue("GoldenMountainToken-Updater/\(UpdateConfig.currentVersion)", forHTTPHeaderField: "User-Agent")

        let task = session.downloadTask(with: req)
        self.downloadDelegate = delegate
        self.activeDownloadSession = session
        self.activeDownloadTask = task
        task.resume()
    }

    // MARK: - Verification, Extraction & Atomic App Bundle Swap

    private struct StagedArchive: Sendable {
        let appURL: URL
        let cleanupDir: URL
    }

    private func verifyAndPrepareArchive(fileURL: URL, release: UpdateReleaseInfo) async {
        state = .verifying(release)
        let expectedSha = release.sha256?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let expectedBundleId = Bundle.main.bundleIdentifier ?? (UpdateConfig.isProEdition ? "com.goldentoken.app" : "com.antigravity.fsd.dial")
        let expectedAppName = UpdateConfig.isProEdition ? "GoldenToken.app" : "AntigravityFSD.app"

        let prepResult: Result<StagedArchive, Error> = await Task.detached(priority: .userInitiated) {
            do {
                if let sha = expectedSha, sha.count == 64 {
                    let actual = try Self.sha256Hex(of: fileURL)
                    if actual != sha {
                        throw NSError(
                            domain: "UpdateVerify",
                            code: 1,
                            userInfo: [NSLocalizedDescriptionKey: "SHA-256 mismatch"]
                        )
                    }
                }

                let parentDir = fileURL.deletingLastPathComponent()
                let extractDir = parentDir.appendingPathComponent("extracted", isDirectory: true)
                try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)

                let lowerName = fileURL.lastPathComponent.lowercased()
                if lowerName.hasSuffix(".zip") {
                    try Self.runProcess("/usr/bin/ditto", args: ["-xk", fileURL.path, extractDir.path])
                } else if lowerName.hasSuffix(".dmg") {
                    let mountDir = parentDir.appendingPathComponent("dmg_mount", isDirectory: true)
                    try FileManager.default.createDirectory(at: mountDir, withIntermediateDirectories: true)
                    try Self.runProcess("/usr/bin/hdiutil", args: ["attach", "-nobrowse", "-readonly", "-mountpoint", mountDir.path, fileURL.path])
                    defer {
                        _ = try? Self.runProcess("/usr/bin/hdiutil", args: ["detach", "-quiet", mountDir.path])
                    }
                    guard let mountedApp = Self.findAppBundle(in: mountDir, expectedBundleId: expectedBundleId, expectedAppName: expectedAppName) else {
                        throw NSError(domain: "UpdateExtract", code: 2, userInfo: [NSLocalizedDescriptionKey: "App bundle not found in DMG"])
                    }
                    let copiedApp = extractDir.appendingPathComponent(mountedApp.lastPathComponent)
                    try Self.runProcess("/usr/bin/ditto", args: [mountedApp.path, copiedApp.path])
                } else {
                    throw NSError(domain: "UpdateExtract", code: 3, userInfo: [NSLocalizedDescriptionKey: "Unsupported archive format"])
                }

                guard let extractedApp = Self.findAppBundle(in: extractDir, expectedBundleId: expectedBundleId, expectedAppName: expectedAppName) else {
                    throw NSError(domain: "UpdateExtract", code: 4, userInfo: [NSLocalizedDescriptionKey: "App bundle not found in archive"])
                }

                return .success(StagedArchive(appURL: extractedApp, cleanupDir: parentDir))
            } catch {
                return .failure(error)
            }
        }.value

        switch prepResult {
        case .success(let payload):
            self.stagedInstallAppURL = payload.appURL
            self.stagedCleanupDirURL = payload.cleanupDir
            applyStagedUpdateAndRelaunch(release: release)
        case .failure(let error):
            state = .failed(message: L10n.updateInstallFailed(error.localizedDescription), release: release)
        }
    }

    private func applyStagedUpdateAndRelaunch(release: UpdateReleaseInfo) {
        guard let newAppURL = stagedInstallAppURL else {
            state = .failed(message: L10n.updateInstallFailed("Missing staged app"), release: release)
            return
        }
        let cleanupDir = stagedCleanupDirURL ?? newAppURL.deletingLastPathComponent()

        let currentBundlePath = Bundle.main.bundlePath
        guard currentBundlePath.hasSuffix(".app") else {
            // Running from bare CLI binary instead of .app bundle -> reveal extracted .app in Finder
            NSWorkspace.shared.activateFileViewerSelecting([newAppURL])
            state = .readyToRelaunch(release)
            return
        }

        let targetAppURL = URL(fileURLWithPath: currentBundlePath)
        let targetParent = targetAppURL.deletingLastPathComponent()
        let fm = FileManager.default

        state = .installing(release)

        let pid = ProcessInfo.processInfo.processIdentifier
        let cfgDir = DialPaths.configDir
        let scriptURL = cleanupDir.appendingPathComponent("apply_update.sh")

        let swapScript = """
        #!/bin/sh
        OLD_PID=\(pid)
        SRC=\(Self.shellQuote(newAppURL.path))
        DST=\(Self.shellQuote(targetAppURL.path))
        BAK="${DST}.prev_backup"
        CFG_DIR=\(Self.shellQuote(cfgDir))
        CLEANUP=\(Self.shellQuote(cleanupDir.path))

        i=0
        while kill -0 "$OLD_PID" 2>/dev/null; do
          sleep 0.08
          i=$((i + 1))
          [ "$i" -ge 125 ] && break
        done

        rm -rf "$BAK"
        if [ -d "$DST" ]; then
          mv "$DST" "$BAK" || exit 1
        fi
        if mv "$SRC" "$DST"; then
          xattr -dr com.apple.quarantine "$DST" 2>/dev/null || true
          mkdir -p "$CFG_DIR"
          for s in agent-hub-sync.py agent-statusline-bridge.py connect-agents.py agy-live-sync.py agy-statusline-bridge.sh; do
            if [ -f "$DST/Contents/Resources/$s" ]; then
              cp -f "$DST/Contents/Resources/$s" "$CFG_DIR/$s" 2>/dev/null || true
              chmod +x "$CFG_DIR/$s" 2>/dev/null || true
            fi
          done
          rm -rf "$BAK"
          /usr/bin/open -g -n "$DST"
          rm -rf "$CLEANUP"
          exit 0
        else
          [ -d "$BAK" ] && mv "$BAK" "$DST"
          exit 1
        fi
        """

        do {
            try swapScript.write(to: scriptURL, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)
        } catch {
            state = .failed(message: L10n.updateInstallFailed(error.localizedDescription), release: release)
            return
        }

        if fm.isWritableFile(atPath: targetParent.path) {
            do {
                onBeforeRelaunch?()
                onRequestGracefulTerminate?()
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/bin/sh")
                p.arguments = ["-c", "/usr/bin/nohup /bin/sh \(Self.shellQuote(scriptURL.path)) >/dev/null 2>&1 &"]
                try p.run()
                state = .readyToRelaunch(release)
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 60_000_000)
                    NSApp.terminate(nil)
                }
            } catch {
                state = .failed(message: L10n.updateInstallFailed(error.localizedDescription), release: release)
            }
        } else {
            // Non-writable /Applications: use native macOS privilege prompt or fall back to Finder reveal
            Task { @MainActor [weak self] in
                guard let self else { return }
                let elevatedOK = await Task.detached(priority: .userInitiated) {
                    let appleScript = "do shell script \"/usr/bin/nohup /bin/sh \(scriptURL.path.replacingOccurrences(of: "\"", with: "\\\"")) >/dev/null 2>&1 &\" with administrator privileges"
                    return (try? Self.runProcess("/usr/bin/osascript", args: ["-e", appleScript])) != nil
                }.value
                if elevatedOK {
                    self.onBeforeRelaunch?()
                    self.onRequestGracefulTerminate?()
                    self.state = .readyToRelaunch(release)
                    try? await Task.sleep(nanoseconds: 60_000_000)
                    NSApp.terminate(nil)
                } else {
                    NSWorkspace.shared.activateFileViewerSelecting([newAppURL])
                    self.state = .failed(message: L10n.updateManualDragHint, release: release)
                }
            }
        }
    }

    // MARK: - Network Fetchers & Parsers

    private func loadLocalPreviewManifest() -> UpdateReleaseInfo? {
        let path = UpdateConfig.localPreviewManifestPath
        guard FileManager.default.fileExists(atPath: path),
              let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else {
            return nil
        }
        return parsePushManifestJSON(data: data)
    }

    private func fetchFromPushEndpoint() async throws -> UpdateReleaseInfo? {
        guard let base = UpdateConfig.endpointBaseURL,
              var comps = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            return nil
        }
        var items = comps.queryItems ?? []
        items.append(URLQueryItem(name: "edition", value: UpdateConfig.editionCode))
        items.append(URLQueryItem(name: "current", value: UpdateConfig.currentVersion))
        items.append(URLQueryItem(name: "build", value: "\(UpdateConfig.currentBuild)"))
        items.append(URLQueryItem(name: "flavor", value: AppEditionFlavor.current.rawValue))
        comps.queryItems = items
        guard let url = comps.url else { return nil }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("GoldenMountainToken/\(UpdateConfig.currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "UpdateAPI", code: (resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return parsePushManifestJSON(data: data)
    }

    private func parsePushManifestJSON(data: Data) -> UpdateReleaseInfo? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let enabled = obj["enabled"] as? Bool, !enabled {
            return nil
        }
        let rawVer = (obj["latestVersion"] as? String) ?? (obj["version"] as? String) ?? ""
        let ver = UpdateConfig.normalizeVersion(rawVer)
        guard !ver.isEmpty else { return nil }

        let buildNum: Int? = {
            if let n = obj["latestBuild"] as? Int { return n }
            if let s = obj["latestBuild"] as? String { return Int(s) }
            if let n = obj["build"] as? Int { return n }
            return nil
        }()

        let titleZh = (obj["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "v\(ver)"
        let titleZhHant = (obj["titleZhHant"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? titleZh
        let titleEn = (obj["titleEn"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? titleZh
        let notesZh = (obj["notesZh"] as? String) ?? (obj["notes"] as? String) ?? ""
        let notesZhHant = (obj["notesZhHant"] as? String) ?? notesZh
        let notesEn = (obj["notesEn"] as? String) ?? notesZh

        let dlStr = (obj["downloadUrl"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let dmgStr = (obj["dmgUrl"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let relStr = (obj["releaseUrl"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let shaStr = (obj["sha256"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        return UpdateReleaseInfo(
            version: ver,
            build: buildNum,
            publishedAt: obj["publishedAt"] as? String,
            titleZh: titleZh,
            titleZhHant: titleZhHant,
            titleEn: titleEn,
            notesZh: notesZh,
            notesZhHant: notesZhHant,
            notesEn: notesEn,
            downloadURL: dlStr.isEmpty ? nil : URL(string: dlStr),
            dmgURL: dmgStr.isEmpty ? nil : URL(string: dmgStr),
            releaseURL: URL(string: relStr) ?? UpdateConfig.fallbackReleasesPageURL,
            sha256: (shaStr?.isEmpty == false) ? shaStr : nil,
            mandatory: (obj["mandatory"] as? Bool) ?? false,
            showWidgetBadge: (obj["showWidgetBadge"] as? Bool) ?? true,
            pushId: (obj["pushId"] as? String) ?? "manifest-\(ver)",
            source: (obj["source"] as? String) ?? "push_api"
        )
    }

    private func fetchFromGitHubReleases() async throws -> UpdateReleaseInfo? {
        let repo = UpdateConfig.releaseRepo
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            return nil
        }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("GoldenMountainToken/\(UpdateConfig.currentVersion)", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode == 404 {
            return nil
        }
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = obj["tag_name"] as? String else {
            throw NSError(domain: "GitHubReleases", code: (resp as? HTTPURLResponse)?.statusCode ?? -1)
        }
        if (obj["draft"] as? Bool) == true || (obj["prerelease"] as? Bool) == true {
            return nil
        }

        let ver = UpdateConfig.normalizeVersion(tag)
        let name = (obj["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (name?.isEmpty == false) ? name! : "v\(ver)"
        let body = (obj["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let htmlURL = (obj["html_url"] as? String).flatMap(URL.init(string:)) ?? UpdateConfig.fallbackReleasesPageURL
        let assets = (obj["assets"] as? [[String: Any]]) ?? []
        let flavor = AppEditionFlavor.current.rawValue.lowercased()

        func matchesFlavor(_ fileName: String) -> Bool {
            let lower = fileName.lowercased()
            if flavor == "universal" {
                return !["-claude-", "-codex-", "-grok-", "-workbuddy-", "-muse-", "-doubao-"].contains { lower.contains($0) }
            }
            return lower.contains(flavor)
        }

        let zips = assets.filter { (($0["name"] as? String)?.lowercased().hasSuffix(".zip") == true) }
        let dmgs = assets.filter { (($0["name"] as? String)?.lowercased().hasSuffix(".dmg") == true) }
        let chosenZip = zips.first { matchesFlavor(($0["name"] as? String) ?? "") } ?? zips.first
        let chosenDmg = dmgs.first { matchesFlavor(($0["name"] as? String) ?? "") } ?? dmgs.first

        let zipURL = (chosenZip?["browser_download_url"] as? String).flatMap(URL.init(string:))
        let dmgURL = (chosenDmg?["browser_download_url"] as? String).flatMap(URL.init(string:))

        return UpdateReleaseInfo(
            version: ver,
            build: nil,
            publishedAt: (obj["published_at"] as? String) ?? (obj["created_at"] as? String),
            titleZh: title,
            titleZhHant: title,
            titleEn: title,
            notesZh: body,
            notesZhHant: body,
            notesEn: body,
            downloadURL: zipURL ?? dmgURL,
            dmgURL: dmgURL,
            releaseURL: htmlURL,
            sha256: nil,
            mandatory: false,
            showWidgetBadge: true,
            pushId: "gh-\(tag)",
            source: "github_releases"
        )
    }

    // MARK: - Static Utilities (Background-Safe)

    private nonisolated static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var ctx = CC_SHA256_CTX()
        CC_SHA256_Init(&ctx)
        while true {
            let chunk = try handle.read(upToCount: 65_536) ?? Data()
            if chunk.isEmpty { break }
            chunk.withUnsafeBytes { ptr in
                if let base = ptr.baseAddress {
                    CC_SHA256_Update(&ctx, base, CC_LONG(chunk.count))
                }
            }
        }
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        CC_SHA256_Final(&digest, &ctx)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    @discardableResult
    private nonisolated static func runProcess(_ executablePath: String, args: [String]) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: executablePath)
        p.arguments = args
        let outPipe = Pipe()
        let errPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = errPipe
        try p.run()
        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if p.terminationStatus != 0 {
            let msg = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "exit \(p.terminationStatus)"
            throw NSError(domain: "UpdateProcess", code: Int(p.terminationStatus), userInfo: [NSLocalizedDescriptionKey: msg])
        }
        return String(data: outData, encoding: .utf8) ?? ""
    }

    private nonisolated static func findAppBundle(in rootDir: URL, expectedBundleId: String, expectedAppName: String) -> URL? {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: rootDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        var fallbackMatch: URL? = nil
        for case let itemURL as URL in enumerator {
            guard itemURL.pathExtension.lowercased() == "app" else { continue }
            enumerator.skipDescendants()
            let plistURL = itemURL.appendingPathComponent("Contents/Info.plist")
            if let data = try? Data(contentsOf: plistURL),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let bid = plist["CFBundleIdentifier"] as? String,
               bid == expectedBundleId {
                return itemURL
            }
            if itemURL.lastPathComponent == expectedAppName {
                fallbackMatch = itemURL
            } else if fallbackMatch == nil {
                fallbackMatch = itemURL
            }
        }
        return fallbackMatch
    }

    private nonisolated static func shellQuote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }
}
