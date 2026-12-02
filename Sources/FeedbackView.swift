import SwiftUI
import AppKit
import Foundation

// Aliasing SwiftUI.State avoids macOS 27 Command Line Tools macro plugin dependency.
private typealias ViewState<Value> = SwiftUI.State<Value>

enum FeedbackConfig {
    static var repoURLString: String {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GMTFeedbackRepoURL") as? String,
           !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return raw.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "https://github.com/jacolee17/GoldenMountainToken"
    }

    static var repoSlug: String {
        let cleaned = repoURLString
            .replacingOccurrences(of: "https://github.com/", with: "")
            .replacingOccurrences(of: "http://github.com/", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        return cleaned.isEmpty ? "jacolee17/GoldenMountainToken" : cleaned
    }

    static var contactEmail: String {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GMTFeedbackEmail") as? String,
           !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return raw.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return "anivilds@gmail.com"
    }

    /// Cloudflare Worker / webhook relay URL that creates a GitHub Issue on `repoSlug`.
    static var endpointURL: URL? {
        if let raw = Bundle.main.object(forInfoDictionaryKey: "GMTFeedbackEndpoint") as? String,
           !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(string: raw.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    static var appVersion: String {
        let shortVer = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.1.0"
        let buildVer = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
        return "\(shortVer) (\(buildVer))"
    }
}

enum FeedbackCategory: String, CaseIterable, Identifiable {
    case bug
    case feature
    case platform
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bug:      return L10n.pick(zh: "Bug 反馈", zhHant: "Bug 回報", en: "Bug Report")
        case .feature:  return L10n.pick(zh: "功能建议", zhHant: "功能建議", en: "Feature")
        case .platform: return L10n.pick(zh: "平台适配", zhHant: "平台適配", en: "Platform")
        case .other:    return L10n.pick(zh: "其他", zhHant: "其他", en: "Other")
        }
    }

    var githubLabel: String {
        switch self {
        case .bug:      return "bug"
        case .feature:  return "enhancement"
        case .platform: return "enhancement"
        case .other:    return "question"
        }
    }
}

private final class FeedbackModalPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.keyCode == 53 {
            onEscape?()
            return true
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, let key = event.charactersIgnoringModifiers?.lowercased() {
            switch key {
            case "w":
                onEscape?()
                return true
            case "c":
                if NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self) { return true }
            case "v":
                if NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self) { return true }
            case "x":
                if NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self) { return true }
            case "a":
                if NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self) { return true }
            case "z":
                if NSApp.sendAction(Selector(("undo:")), to: nil, from: self) { return true }
            default:
                break
            }
        }
        if flags == [.command, .shift], event.charactersIgnoringModifiers?.lowercased() == "z" {
            if NSApp.sendAction(Selector(("redo:")), to: nil, from: self) { return true }
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class FeedbackPanelController {
    private unowned let hub: TelemetryHub
    private var panel: FeedbackModalPanel?

    init(hub: TelemetryHub) {
        self.hub = hub
    }

    func show() {
        if let existing = panel {
            existing.center()
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let size = NSSize(width: 416, height: 472)
        let p = FeedbackModalPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.colorSpace = .sRGB
        p.hasShadow = true
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.isMovableByWindowBackground = true
        p.canHide = false
        p.hidesOnDeactivate = false
        p.isExcludedFromWindowsMenu = true
        p.onEscape = { [weak self] in
            self?.close()
        }

        let root = FeedbackSheetView(hub: hub) { [weak self] in
            self?.close()
        }
        let hosting = NSHostingView(rootView: root)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        p.contentView = hosting

        if let screen = NSScreen.main {
            let vf = screen.visibleFrame
            let origin = NSPoint(
                x: vf.midX - size.width * 0.5,
                y: vf.midY - size.height * 0.5
            )
            p.setFrame(NSRect(origin: origin, size: size), display: true)
        } else {
            p.center()
        }

        self.panel = p
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.orderOut(nil)
        panel = nil
    }
}

struct FeedbackSheetView: View {
    @ObservedObject var hub: TelemetryHub
    let onClose: () -> Void

    @ViewState private var category: FeedbackCategory = .bug
    @ViewState private var titleText: String = ""
    @ViewState private var bodyText: String = ""
    @ViewState private var contactText: String = ""
    @ViewState private var includeDiagnostics: Bool = true
    @ViewState private var statusBanner: String? = nil
    @ViewState private var isErrorBanner: Bool = false
    @ViewState private var isSending: Bool = false
    @ViewState private var isSubmitted: Bool = false

    private let accent = Color(red: 0.96, green: 0.68, blue: 0.28)
    private let highlight = Color(red: 1.00, green: 0.85, blue: 0.48)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        VStack(alignment: .leading, spacing: 11) {
            // Header
            HStack(spacing: 8) {
                Image(systemName: "mountain.2.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(highlight)
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.feedbackTitle)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(L10n.feedbackSubtitle(version: FeedbackConfig.appVersion))
                        .font(.system(size: 9.2))
                        .foregroundColor(Color.white.opacity(0.54))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.72))
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
            }

            // Category pills
            HStack(spacing: 6) {
                ForEach(FeedbackCategory.allCases) { item in
                    let on = (category == item)
                    Button(action: { category = item }) {
                        Text(item.title)
                            .font(.system(size: 10, weight: on ? .bold : .medium, design: .rounded))
                            .foregroundColor(on ? .white : Color.white.opacity(0.68))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(on ? accent.opacity(0.34) : Color.white.opacity(0.06))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(on ? highlight.opacity(0.72) : Color.white.opacity(0.08), lineWidth: 0.8)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Title input
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.feedbackTitleFieldLabel)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.56))
                TextField(L10n.feedbackTitlePlaceholder, text: $titleText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.black.opacity(0.32))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8))
                    )
            }

            // Body TextEditor
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.feedbackBodyFieldLabel)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.56))
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $bodyText)
                        .scrollContentBackground(.hidden)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white)
                        .padding(6)
                        .frame(height: 118)
                    if bodyText.isEmpty {
                        Text(L10n.feedbackBodyPlaceholder)
                            .font(.system(size: 11))
                            .foregroundColor(Color.white.opacity(0.34))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 12)
                            .allowsHitTesting(false)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.black.opacity(0.32))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8))
                )
            }

            // Contact input
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.feedbackContactFieldLabel)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(Color.white.opacity(0.56))
                TextField(L10n.feedbackContactPlaceholder, text: $contactText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6.5)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.black.opacity(0.32))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8))
                    )
            }

            // Diagnostics toggle
            Toggle(isOn: $includeDiagnostics) {
                Text(L10n.feedbackDiagnosticsToggle)
                    .font(.system(size: 9.4))
                    .foregroundColor(Color.white.opacity(0.68))
            }
            .toggleStyle(.checkbox)

            if let msg = statusBanner, !msg.isEmpty {
                Text(msg)
                    .font(.system(size: 9.8, weight: .medium))
                    .foregroundColor(isErrorBanner ? Color(red: 1.00, green: 0.56, blue: 0.48) : Color(red: 0.48, green: 0.92, blue: 0.64))
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            // Single direct in-app submit button (no external browser / mail redirects)
            Button(action: submitDirect) {
                HStack(spacing: 6) {
                    if isSending {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.72)
                            .colorScheme(.light)
                    } else {
                        Image(systemName: isSubmitted ? "checkmark.circle.fill" : "paperplane.fill")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    Text(isSending ? L10n.feedbackSending : (isSubmitted ? L10n.feedbackSubmitted : L10n.feedbackSendDirect))
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSubmitted ? Color(red: 0.48, green: 0.90, blue: 0.62) : highlight)
                )
            }
            .buttonStyle(.plain)
            .disabled(isSending || isSubmitted)
            .opacity(isSending ? 0.78 : 1.0)
        }
        .padding(18)
        .frame(width: 416, height: 472)
        .background(
            ZStack {
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.11, green: 0.12, blue: 0.16, opacity: 0.96),
                            Color(red: 0.06, green: 0.07, blue: 0.10, opacity: 0.97)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                shape.strokeBorder(
                    LinearGradient(
                        colors: [highlight.opacity(0.42), Color.white.opacity(0.12), accent.opacity(0.24)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            }
        )
    }

    private func resolvedSubject() -> String {
        let trimmed = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return "[\(category.title)] \(trimmed)"
        }
        return "[\(category.title)] \(L10n.feedbackDefaultSubjectSuffix)"
    }

    private func formattedBody() -> String {
        var lines: [String] = []
        let trimmedBody = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        lines.append(L10n.feedbackTemplateCategoryHeading)
        lines.append(category.title)
        lines.append("")
        lines.append(L10n.feedbackTemplateDetailsHeading)
        lines.append(trimmedBody.isEmpty ? L10n.feedbackTemplateNotProvided : trimmedBody)

        let trimmedContact = contactText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedContact.isEmpty {
            lines.append("")
            lines.append(L10n.feedbackTemplateContactHeading)
            lines.append(trimmedContact)
        }

        if includeDiagnostics {
            let osVer = ProcessInfo.processInfo.operatingSystemVersionString
            let snapStatus = hub.snapshot.valid ? "valid (\(hub.snapshot.parseSchema), \(hub.snapshot.groups.count) groups)" : "empty"
            lines.append("")
            lines.append(L10n.feedbackTemplateDiagnosticsHeading)
            lines.append(L10n.feedbackDiagAppVersion(FeedbackConfig.appVersion, flavor: AppEditionFlavor.current.rawValue))
            lines.append(L10n.feedbackDiagOSVersion(osVer))
            lines.append(L10n.feedbackDiagPlatform(hub.effectivePlatform.displayTitle))
            lines.append(L10n.feedbackDiagPeaks(hub.config.widgets.count))
            lines.append(L10n.feedbackDiagSnapshot(snapStatus))
        }
        return lines.joined(separator: "\n")
    }

    private enum IssueSubmitOutcome: Sendable {
        case created(Int?)
        case notConfigured
        case failed
    }

    private func submitDirect() {
        let trimmedBody = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTitle = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedBody.isEmpty && trimmedTitle.isEmpty {
            isErrorBanner = true
            statusBanner = L10n.feedbackEmptyBodyWarning
            return
        }

        isSending = true
        isErrorBanner = false
        statusBanner = L10n.feedbackSendingBanner

        let subject = resolvedSubject()
        let fullBody = formattedBody()
        let label = category.githubLabel
        let categoryRaw = category.rawValue
        let repoSlug = FeedbackConfig.repoSlug
        let relayURL = FeedbackConfig.endpointURL

        Task { @MainActor in
            let outcome: IssueSubmitOutcome
            if let url = relayURL {
                outcome = await Self.submitViaRelay(
                    url: url,
                    title: subject,
                    body: fullBody,
                    label: label,
                    category: categoryRaw
                )
            } else {
                outcome = await Task.detached(priority: .userInitiated) {
                    Self.submitViaLocalGH(
                        repo: repoSlug,
                        title: subject,
                        body: fullBody,
                        label: label
                    )
                }.value
            }

            isSending = false
            switch outcome {
            case .created(let issueNumber):
                isSubmitted = true
                isErrorBanner = false
                statusBanner = L10n.feedbackIssueCreatedBanner(issueNumber)
                bodyText = ""
                titleText = ""
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                onClose()
            case .notConfigured:
                isErrorBanner = true
                statusBanner = L10n.feedbackEndpointNotConfiguredBanner
            case .failed:
                isErrorBanner = true
                statusBanner = L10n.feedbackSendFailedBanner
            }
        }
    }

    private static func submitViaRelay(
        url: URL,
        title: String,
        body: String,
        label: String,
        category: String
    ) async -> IssueSubmitOutcome {
        let payload: [String: Any] = [
            "title": title,
            "body": body,
            "labels": [label],
            "category": category
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
            return .failed
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = data
        req.timeoutInterval = 15

        guard let (respData, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            return .failed
        }

        if let obj = try? JSONSerialization.jsonObject(with: respData) as? [String: Any] {
            if let ok = obj["ok"] as? Bool, !ok {
                return .failed
            }
            let num = (obj["issue_number"] as? Int) ?? (obj["number"] as? Int)
            return .created(num)
        }
        return .created(nil)
    }

    nonisolated private static func submitViaLocalGH(
        repo: String,
        title: String,
        body: String,
        label: String
    ) -> IssueSubmitOutcome {
        let fm = FileManager.default
        let candidates = [
            "/opt/homebrew/bin/gh",
            "/usr/local/bin/gh",
            "/usr/bin/gh"
        ]
        guard let ghPath = candidates.first(where: { fm.isExecutableFile(atPath: $0) }) else {
            return .notConfigured
        }

        var env = ProcessInfo.processInfo.environment
        let extraPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        env["PATH"] = env["PATH"].map { "\(extraPath):\($0)" } ?? extraPath
        if env["HTTPS_PROXY"] == nil && env["https_proxy"] == nil && env["ALL_PROXY"] == nil && env["all_proxy"] == nil {
            if let proxyURL = detectMacSystemProxyURL() {
                env["HTTPS_PROXY"] = proxyURL
                env["HTTP_PROXY"] = proxyURL
                env["https_proxy"] = proxyURL
                env["http_proxy"] = proxyURL
            }
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: ghPath)
        proc.arguments = [
            "issue", "create",
            "-R", repo,
            "--title", title,
            "--body", body,
            "--label", label
        ]
        proc.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            return .notConfigured
        }

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()

        if proc.terminationStatus == 0 {
            let stdout = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let num = extractIssueNumber(from: stdout)
            return .created(num)
        }

        let stderr = (String(data: errData, encoding: .utf8) ?? "").lowercased()
        if stderr.contains("not logged") || stderr.contains("auth login") || stderr.contains("gh_token") {
            return .notConfigured
        }
        return .failed
    }

    nonisolated private static func extractIssueNumber(from text: String) -> Int? {
        for line in text.split(whereSeparator: \.isNewline).reversed() {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if let url = URL(string: trimmed),
               let last = url.pathComponents.last,
               let num = Int(last) {
                return num
            }
        }
        return nil
    }

    nonisolated private static func detectMacSystemProxyURL() -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/scutil")
        proc.arguments = ["--proxy"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
        } catch {
            return nil
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0,
              let text = String(data: data, encoding: .utf8) else {
            return nil
        }

        var kv: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            if parts.count == 2 {
                let k = parts[0].trimmingCharacters(in: .whitespaces)
                let v = parts[1].trimmingCharacters(in: .whitespaces)
                kv[k] = v
            }
        }
        if kv["HTTPSEnable"] == "1", let host = kv["HTTPSProxy"], let port = kv["HTTPSPort"], !host.isEmpty, !port.isEmpty {
            return "http://\(host):\(port)"
        }
        if kv["HTTPEnable"] == "1", let host = kv["HTTPProxy"], let port = kv["HTTPPort"], !host.isEmpty, !port.isEmpty {
            return "http://\(host):\(port)"
        }
        if kv["SOCKSEnable"] == "1", let host = kv["SOCKSProxy"], let port = kv["SOCKSPort"], !host.isEmpty, !port.isEmpty {
            return "socks5://\(host):\(port)"
        }
        return nil
    }
}
