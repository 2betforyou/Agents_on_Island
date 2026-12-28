import AppKit
import Observation
import SwiftUI

@MainActor @Observable
final class AppModel {
    var phase: IslandPhase = .closed
    var showsInlineSettings = false
    var sessions: [TerminalSession] = []
    var selectedID: UUID?
    var lastError: String?
    var compactWidth: CGFloat = 200
    var notchHeight: CGFloat = IslandMetrics.compactHeight
    var panelWidth: CGFloat = 900
    var panelHeight: CGFloat = 570
    var hasPhysicalNotch = true
    /// Display hardware metadata; the floating surface no longer reserves this width.
    var physicalNotchWidth: CGFloat = 0
    var displayName = ""
    var workspaces: [SavedWorkspace] = []
    var workspacePath: String
    var hoverEnabled: Bool { didSet { defaults.set(hoverEnabled, forKey: "hoverEnabled") } }
    var hoverSpeed: HoverSpeed { didSet { defaults.set(hoverSpeed.rawValue, forKey: "hoverSpeed") } }
    var fontSize: Double { didSet { defaults.set(fontSize, forKey: "fontSize") } }
    var language: AppLanguage {
        didSet { AppLanguage.current = language; defaults.set(language.rawValue, forKey: "language"); languageChanged?() }
    }
    /// Rebuilds AppKit menus and window titles, which SwiftUI does not re-render.
    @ObservationIgnored var languageChanged: (() -> Void)?
    var accent: Accent { didSet { Accent.current = accent; defaults.set(accent.rawValue, forKey: "accent") } }
    var terminalTheme: TerminalTheme { didSet { defaults.set(terminalTheme.rawValue, forKey: "terminalTheme") } }
    var terminalFont: String { didSet { defaults.set(terminalFont, forKey: "terminalFont") } }
    var appearance: TerminalAppearance { TerminalAppearance(theme: terminalTheme, font: terminalFont, size: fontSize, accent: accent) }
    var preferredDisplay: String { didSet { defaults.set(preferredDisplay, forKey: "display") } }
    var terminalSize: TerminalSize { didSet { defaults.set(terminalSize.rawValue, forKey: "terminalSize"); layoutChanged?() } }
    var collapseOnDeactivate: Bool { didSet { defaults.set(collapseOnDeactivate, forKey: "collapseOnDeactivate") } }
    /// While every open session is quiet, the closed notch shows remaining usage instead of session icons.
    var quietNotchShowsUsage: Bool { didSet { defaults.set(quietNotchShowsUsage, forKey: "quietNotchShowsUsage") } }
    var notchShowsWorking: Bool { didSet { defaults.set(notchShowsWorking, forKey: "notchShowsWorking") } }
    var notchShowsWorkCount: Bool { didSet { defaults.set(notchShowsWorkCount, forKey: "notchShowsWorkCount") } }
    var notchShowsCompletion: Bool { didSet { defaults.set(notchShowsCompletion, forKey: "notchShowsCompletion"); banner = nil } }
    var notchShowsNeedsInput: Bool { didSet { defaults.set(notchShowsNeedsInput, forKey: "notchShowsNeedsInput"); banner = nil } }
    @ObservationIgnored var layoutChanged: (() -> Void)?
    var hotkey: Hotkey {
        didSet { if let data = try? JSONEncoder().encode(hotkey) { defaults.set(data, forKey: "hotkey") } }
    }
    /// Registers a new global shortcut; false when another app already owns it.
    @ObservationIgnored var applyHotkey: ((Hotkey) -> Bool)?
    /// Lets the shortcut recorder capture the current combination.
    @ObservationIgnored var suspendHotkey: ((Bool) -> Void)?
    /// The preview's quick prompt has keyboard focus; the preview stays open meanwhile.
    var quickPromptActive = false
    var quickChatIsTemporary = false
    var showsTemporaryChats = false
    var quickAgent: AgentKind { didSet { defaults.set(quickAgent.rawValue, forKey: "quickAgent") } }
    @ObservationIgnored var beginQuickPrompt: (() -> Void)?
    /// The Terminal/Codex/Claude/Gemini buttons beside the tabs can be folded behind one button.
    var showsNewSessionButtons: Bool { didSet { defaults.set(showsNewSessionButtons, forKey: "showsNewSessionButtons") } }
    var notifyEnabled: Bool { didSet { defaults.set(notifyEnabled, forKey: "notifyEnabled") } }
    var systemNotificationsEnabled: Bool {
        didSet { defaults.set(systemNotificationsEnabled, forKey: "systemNotificationsEnabled"); notificationSettingsChanged?(systemNotificationsEnabled) }
    }
    var activitySoundEnabled: Bool { didSet { defaults.set(activitySoundEnabled, forKey: "activitySoundEnabled") } }
    var showNotificationDetails: Bool { didSet { defaults.set(showNotificationDetails, forKey: "showNotificationDetails") } }
    var notifyForCompletion: Bool { didSet { defaults.set(notifyForCompletion, forKey: "notifyForCompletion") } }
    var notifyForNeedsInput: Bool { didSet { defaults.set(notifyForNeedsInput, forKey: "notifyForNeedsInput") } }
    var notifyForSessionEnd: Bool { didSet { defaults.set(notifyForSessionEnd, forKey: "notifyForSessionEnd") } }
    var notificationRoutes: [String: Bool] {
        didSet { defaults.set(notificationRoutes, forKey: "notificationRoutesV1"); banner = nil }
    }
    var keepRecentActivities: Bool {
        didSet {
            defaults.set(keepRecentActivities, forKey: "keepRecentActivities")
            saveRecentActivities()
        }
    }
    var projectActivityEnabled: Bool {
        didSet {
            defaults.set(projectActivityEnabled, forKey: "projectActivityEnabled")
            if !projectActivityEnabled {
                projectActivity = ProjectActivity()
                defaults.removeObject(forKey: "projectActivityV1")
                defaults.removeObject(forKey: "projectActivityImportedV1")
                projectImportMessage = nil
            }
        }
    }
    private(set) var projectActivity: ProjectActivity
    private(set) var projectImportRunning = false
    private(set) var projectImportMessage: String?
    var notificationPermissionMessage: String?
    @ObservationIgnored var notificationSettingsChanged: ((Bool) -> Void)?
    @ObservationIgnored var activityOccurred: ((RecentActivity) -> Void)?
    private(set) var recentActivities: [RecentActivity] = []
    static let activityLimit = 50
    static let activityRetention: TimeInterval = 24 * 60 * 60
    var unreadActivityCount: Int { recentActivities.filter { !$0.isRead }.count }
    var restoreSessions: Bool {
        didSet { defaults.set(restoreSessions, forKey: "restoreSessions"); saveSessions() }
    }
    /// Restored tabs start at launch (agents resume their conversations), so islands and tabs
    /// look the same after a relaunch. Off: each tab starts when it is first opened.
    var startRestoredSessions: Bool { didSet { defaults.set(startRestoredSessions, forKey: "startRestoredSessions") } }
    /// Dynamic-Island style notice under the closed notch.
    var banner: NotchBanner?
    let usage: UsageService
    let claudeUsage = ClaudeUsageService()
    let repositoryStatus: RepositoryStatusService
    @ObservationIgnored var showTerminal: (() -> Void)?
    @ObservationIgnored var collapse: (() -> Void)?
    @ObservationIgnored var showSettings: (() -> Void)?
    /// Runs a modal alert where the user can see it (the island sits above modal windows).
    @ObservationIgnored var runAlert: ((NSAlert) -> NSApplication.ModalResponse)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, usage: UsageService? = nil, repositoryStatus: RepositoryStatusService? = nil) {
        self.defaults = defaults
        self.usage = usage ?? UsageService()
        self.repositoryStatus = repositoryStatus ?? RepositoryStatusService(defaults: defaults)
        let d = defaults
        workspacePath = d.string(forKey: "workspace") ?? FileManager.default.homeDirectoryForCurrentUser.path
        hoverEnabled = d.object(forKey: "hoverEnabled") as? Bool ?? true
        hoverSpeed = d.string(forKey: "hoverSpeed").flatMap(HoverSpeed.init(rawValue:)) ?? .default
        fontSize = max(11, min(20, d.object(forKey: "fontSize") as? Double ?? 13))
        language = d.string(forKey: "language").flatMap(AppLanguage.init(rawValue:)) ?? .system
        accent = d.string(forKey: "accent").flatMap(Accent.init(rawValue:)) ?? .mint
        terminalTheme = d.string(forKey: "terminalTheme").flatMap(TerminalTheme.init(rawValue:)) ?? .standard
        terminalFont = d.string(forKey: "terminalFont") ?? TerminalFont.system
        preferredDisplay = d.string(forKey: "display") ?? "builtin"
        terminalSize = d.string(forKey: "terminalSize").flatMap(TerminalSize.init(rawValue:)) ?? .standard
        collapseOnDeactivate = d.bool(forKey: "collapseOnDeactivate")
        quietNotchShowsUsage = d.object(forKey: "quietNotchShowsUsage") as? Bool ?? true
        notchShowsWorking = d.object(forKey: "notchShowsWorking") as? Bool ?? true
        notchShowsWorkCount = d.object(forKey: "notchShowsWorkCount") as? Bool ?? false
        notchShowsCompletion = d.object(forKey: "notchShowsCompletion") as? Bool ?? true
        notchShowsNeedsInput = d.object(forKey: "notchShowsNeedsInput") as? Bool ?? true
        notifyEnabled = d.object(forKey: "notifyEnabled") as? Bool ?? true
        systemNotificationsEnabled = d.bool(forKey: "systemNotificationsEnabled")
        activitySoundEnabled = d.bool(forKey: "activitySoundEnabled")
        showNotificationDetails = d.bool(forKey: "showNotificationDetails")
        notifyForCompletion = d.object(forKey: "notifyForCompletion") as? Bool ?? true
        notifyForNeedsInput = d.object(forKey: "notifyForNeedsInput") as? Bool ?? true
        notifyForSessionEnd = d.object(forKey: "notifyForSessionEnd") as? Bool ?? true
        notificationRoutes = d.dictionary(forKey: "notificationRoutesV1") as? [String: Bool] ?? [:]
        keepRecentActivities = d.object(forKey: "keepRecentActivities") as? Bool ?? true
        let recordsProjectActivity = d.object(forKey: "projectActivityEnabled") as? Bool ?? true
        projectActivityEnabled = recordsProjectActivity
        projectActivity = ProjectActivity(data: recordsProjectActivity ? d.data(forKey: "projectActivityV1") : nil,
                                          importedData: recordsProjectActivity ? d.data(forKey: "projectActivityImportedV1") : nil)
        showsNewSessionButtons = d.object(forKey: "showsNewSessionButtons") as? Bool ?? true
        quickAgent = d.string(forKey: "quickAgent").flatMap(AgentKind.init(rawValue:)).flatMap { $0 == .shell ? nil : $0 } ?? .claude
        hotkey = d.data(forKey: "hotkey").flatMap { try? JSONDecoder().decode(Hotkey.self, from: $0) } ?? .default
        restoreSessions = d.object(forKey: "restoreSessions") as? Bool ?? true
        startRestoredSessions = d.object(forKey: "startRestoredSessions") as? Bool ?? true
        let decode = { (key: String) in d.data(forKey: key).flatMap { try? JSONDecoder().decode([SavedWorkspace].self, from: $0) } }
        workspacePath = Workspaces.normalize(workspacePath)
        workspaces = Workspaces.migrate(saved: decode("workspaces"), recent: decode("recentWorkspaces") ?? [], active: workspacePath)
        if keepRecentActivities, let data = d.data(forKey: "recentActivities") {
            if let saved = try? JSONDecoder().decode([RecentActivity].self, from: data) {
                let cutoff = Date().addingTimeInterval(-Self.activityRetention)
                recentActivities = Array(saved.filter { $0.date >= cutoff }.prefix(Self.activityLimit))
                saveRecentActivities()
            } else { d.removeObject(forKey: "recentActivities") }
        }
        Accent.current = accent
        AppLanguage.current = language
    }
    /// Measured by the view; the island and its hover area use the same height.
    var previewContentHeight: CGFloat = 0 { didSet { layoutChanged?() } }
    var agentPreviewHeights: [AgentKind: CGFloat] = [:]
    var previewHeight: CGFloat {
        if let agent = agentPreviewKind { return agentPreviewHeights[agent] ?? 250 }
        return previewContentHeight > 0 ? previewContentHeight : 440 + notchHeight
    }
    var hostHeight: CGFloat { max(panelHeight, previewHeight) }
    var compactTopInset: CGFloat = 0
    var attentionCount: Int { sessions.filter { $0.attention != nil }.count }
    var prioritySession: TerminalSession? {
        sessions.filter { $0.attention != nil }.max { left, right in
            let leftPriority = left.attention?.priority ?? 0
            let rightPriority = right.attention?.priority ?? 0
            if leftPriority != rightPriority { return leftPriority < rightPriority }
            let leftDate = recentActivities.first { $0.sessionID == left.id }?.date ?? .distantPast
            let rightDate = recentActivities.first { $0.sessionID == right.id }?.date ?? .distantPast
            return leftDate < rightDate
        }
    }
    @discardableResult func openPrioritySession() -> Bool {
        guard let session = prioritySession else { return false }
        banner = nil
        openSession(id: session.id)
        return true
    }
    func openPriorityOrTerminal() {
        // Opened from the center (notch, capsule, shortcut, menu): grow from the center, not from
        // whichever agent island was hovered last.
        if phase == .closed { previewAgent = nil }
        if showsInlineSettings, let showSettings { showSettings(); return }
        if !openPrioritySession() { showTerminal?() }
    }
    /// The most important unseen event among a folder's sessions.
    func attention(in path: String) -> AttentionReason? {
        sessions.filter { Workspaces.normalize($0.initialDirectory.path) == path }
            .compactMap(\.attention).max { $0.priority < $1.priority }
    }
    /// What the closed notch shows on the right: attention, elapsed work, a low quota, or the count.
    var notchStatus: NotchStatus {
        var quotas: [(agent: AgentKind, remaining: Double)] = []
        if usage.enabled, let snapshot = usage.snapshot { quotas += snapshot.windows.map { (.codex, $0.remaining) } }
        if claudeUsage.enabled, let snapshot = claudeUsage.snapshot { quotas += snapshot.windows.map { (.claude, $0.remaining) } }
        return NotchStatus.resolve(attention: sessions.compactMap(\.attention),
                                   workingSince: sessions.compactMap(\.workingSince),
                                   quotas: quotas, running: runningCount)
    }
    /// Preview text for the *current* folder, so switching folders updates it.
    var previewHeadline: String {
        if showsTemporaryChats { return L("프로젝트 밖에서, 가볍게.", "A little room for a quick thought.") }
        let here = runningCount(in: workspacePath)
        return here == 0 ? L("작업은 가까이. 화면은 여유롭게.", "Work close by. Screen kept clear.")
                         : L("\(here)개의 세션이 열려 있어요.", "\(sessionCount(here)) open.")
    }
    var previewSubtitle: String {
        if showsTemporaryChats { return L("임시 채팅 · 앱 종료 후 복원되지 않아요", "Temporary chats · not restored after quitting") }
        if let session = selected, visibleSessions.contains(where: { $0.id == session.id }) {
            return session.kind.name + " · " + session.initialDirectory.lastPathComponent
        }
        let elsewhere = runningCount - runningCount(in: workspacePath)
        return elsewhere > 0 ? L("다른 폴더에서 \(elsewhere)개 실행 중", "\(elsewhere) running in other folders")
                             : L("터미널과 에이전트를 노치에서 바로.", "Terminal and agents, right from the notch.")
    }
    /// Sessions the closed notch shows, in tab order: running ones and ended ones not yet seen.
    var notchSessions: [TerminalSession] { sessions.filter { $0.isRunning || $0.attention != nil } }
    var workingNotchSessions: [TerminalSession] { sessions.filter { $0.isRunning && $0.isWorking } }
    /// Only ongoing work occupies the wings. Unseen results never displace usage indefinitely.
    var closedLayout: ClosedNotchLayout {
        if notchShowsWorking, let first = workingNotchSessions.first { return .single(first.id) }
        if quietNotchShowsUsage, !idleUsages.isEmpty { return .usage(idleUsages) }
        return .idle
    }
    var closedWorkStatus: NotchStatus {
        guard notchShowsWorking, let since = workingNotchSessions.compactMap(\.workingSince).min() else { return .empty }
        return .working(since: since)
    }
    func shouldShowNotchBanner(_ reason: AttentionReason) -> Bool {
        self[delivery: reason, channel: .notch]
    }
    subscript(delivery reason: AttentionReason, channel channel: ActivityChannel) -> Bool {
        get {
            if let value = notificationRoutes[ActivityChannel.key(reason, channel)] { return value }
            switch channel {
            case .notch: return notifyEnabled && (reason == .bell ? notchShowsNeedsInput : notchShowsCompletion)
            case .system: return systemNotificationsEnabled && shouldDeliverActivity(reason)
            case .sound: return activitySoundEnabled && shouldDeliverActivity(reason)
            }
        }
        set {
            // Freeze effective legacy choices before enabling permission for one route.
            var routes = notificationRoutes
            for event in [AttentionReason.finished, .bell, .exited] {
                for destination in ActivityChannel.allCases {
                    routes[ActivityChannel.key(event, destination)] = self[delivery: event, channel: destination]
                }
            }
            routes[ActivityChannel.key(reason, channel)] = newValue
            notificationRoutes = routes
            if channel == .system && newValue {
                if systemNotificationsEnabled { notificationSettingsChanged?(true) }
                else { systemNotificationsEnabled = true }
            }
        }
    }
    /// Claude then Codex, matching the preview and workspace usage displays.
    var idleUsages: [IdleUsage] {
        [claudeUsage.enabled ? IdleUsage(agent: .claude, snapshot: claudeUsage.snapshot) : nil,
         usage.enabled ? IdleUsage(agent: .codex, snapshot: usage.snapshot) : nil].compactMap { $0 }
    }
    /// Keep the real camera clear; displays without a notch use only a small inter-island gap.
    var previewAgent: AgentKind?
    /// The agent whose own preview is open. The Terminal island opens the full dashboard
    /// instead (expanding from its own position), so it has no agent preview.
    var agentPreviewKind: AgentKind? { previewAgent == .shell ? nil : previewAgent }
    var optionConcealed = false
    var tokenHistory = AgentTokenHistoryService()
    var agentPreviewWidth: CGFloat {
        guard let kind = agentPreviewKind else { return 570 }
        let titles = sessions.filter { !$0.ended && $0.kind == kind }.map(\.displayTitle)
        let font = NSFont.systemFont(ofSize: 13, weight: .medium)
        let titleWidth = ([kind.name] + titles).map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        // Two quota windows need 280pt plus the footer and panel insets.
        return min(380, max(330, ceil(titleWidth) + 76))
    }
    var islandOffsetX: CGFloat {
        phase == .preview ? expansionOriginX : 0
    }
    var expansionOriginX: CGFloat {
        guard let kind = previewAgent else { return 0 }
        let bounds = CGRect(x: -closedWidth / 2, y: 0, width: closedWidth, height: closedHeight)
        if let origin = agentIslandFrames(in: bounds).first(where: { $0.kind == kind }) { return origin.frame.midX }
        // A working-only island may finish while its preview is open; keep it on its own side.
        let center = notchGapWidth / 2 + agentIslandSize(kind).width / 2
        return kind == .claude || kind == .gemini ? -center : center
    }
    var notchGapWidth: CGFloat { hasPhysicalNotch ? max(0, physicalNotchWidth) + 16 : IslandMetrics.mockCameraWidth + IslandMetrics.compactGap * 2 }
    func mockCameraFrame(in rect: CGRect) -> CGRect {
        CGRect(x: rect.midX - IslandMetrics.mockCameraWidth / 2, y: rect.maxY - notchHeight,
               width: IslandMetrics.mockCameraWidth, height: notchHeight)
    }
    /// The center island: the camera notch itself on a notched display, the mock capsule elsewhere.
    /// Hovering it opens the full dashboard; clicking it opens the workspace.
    func centerIslandFrame(in rect: CGRect) -> CGRect {
        CGRect(x: rect.midX - centerIslandWidth / 2, y: rect.maxY - notchHeight, width: centerIslandWidth, height: notchHeight)
    }
    func isOverCenterIsland(_ point: CGPoint, in rect: CGRect) -> Bool {
        let center = centerIslandFrame(in: rect)
        return hasPhysicalNotch ? center.contains(point) : Capsule().path(in: center).contains(point)
    }
    func collapsedHoverTarget(at point: CGPoint, in rect: CGRect) -> (inside: Bool, agent: AgentKind?) {
        if isOverCenterIsland(point, in: rect) { return (true, nil) }
        let agent = agentIslandFrames(in: rect).first {
            IslandShape(radius: min(18, $0.frame.height / 2)).path(in: $0.frame).contains(point)
        }?.kind
        return (agent != nil, agent)
    }
    var centerIslandWidth: CGFloat { hasPhysicalNotch && physicalNotchWidth > 0 ? physicalNotchWidth : IslandMetrics.mockCameraWidth }
    var centeredAgentKind: AgentKind? {
        let kinds = closedIslandKinds
        return !hasPhysicalNotch && kinds.count == 1 ? kinds.first : nil
    }
    private func centeredIslandWidth(_ kind: AgentKind) -> CGFloat {
        let width = agentIslandSize(kind).width
        return banner?.kind == kind ? max(centerIslandWidth, width) : centerIslandWidth + width + 8
    }
    var closedIslandKinds: [AgentKind] {
        let usageKinds: [AgentKind] = [
            claudeUsage.enabled && claudeUsage.snapshot?.windows.isEmpty == false ? .claude : nil,
            usage.enabled && usage.snapshot?.windows.isEmpty == false ? .codex : nil
        ].compactMap { $0 }
        let kinds = [AgentKind.claude, .codex, .gemini, .shell].filter { kind in
            (quietNotchShowsUsage && usageKinds.contains(kind))
                || (notchShowsWorking && workingNotchSessions.contains { $0.kind == kind })
                || banner?.kind == kind
        }
        return kinds.isEmpty ? [.shell] : kinds
    }
    func islandKinds(onLeft: Bool) -> [AgentKind] {
        closedIslandKinds.filter { ($0 == .claude || $0 == .gemini) == onLeft }
    }
    func agentIslandSize(_ kind: AgentKind) -> CGSize {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        func textWidth(_ text: String) -> CGFloat { ceil((text as NSString).size(withAttributes: [.font: font]).width) }
        if let banner, banner.kind == kind {
            return CGSize(width: min(240, max(110, max(textWidth(banner.folder), textWidth(banner.reason.title)) + 24)), height: 64)
        }
        let working = notchShowsWorking ? workingNotchSessions.filter { $0.kind == kind } : []
        if !working.isEmpty {
            let elapsed = working.compactMap(\.workingSince).min().map { NotchStatus.elapsed(since: $0, now: Date()) } ?? ""
            let count = notchShowsWorkCount && working.count > 1 ? textWidth("\(working.count)") + 6 : 0
            return CGSize(width: 14 + 6 + max(18, textWidth(elapsed)) + count + 16, height: notchHeight)
        }
        if quietNotchShowsUsage, let quota = idleUsages.first(where: { $0.agent == kind }) {
            return CGSize(width: 16 + 6 + textWidth("\(Int(quota.session.remaining))%") + 16, height: notchHeight)
        }
        return CGSize(width: 32, height: notchHeight)
    }
    var islandSideWidth: CGFloat {
        [true, false].map { left in
            let kinds = islandKinds(onLeft: left)
            return kinds.reduce(CGFloat.zero) { $0 + agentIslandSize($1).width } + CGFloat(max(0, kinds.count - 1)) * 8
        }.max() ?? 0
    }
    func agentIslandFrames(in rect: CGRect) -> [(kind: AgentKind, frame: CGRect)] {
        if let kind = centeredAgentKind {
            let size = agentIslandSize(kind)
            let width = centeredIslandWidth(kind)
            return [(kind, CGRect(x: rect.midX - width / 2, y: rect.maxY - size.height,
                                  width: width, height: size.height))]
        }
        var result: [(AgentKind, CGRect)] = []
        for left in [true, false] {
            let kinds = islandKinds(onLeft: left)
            let total = kinds.reduce(CGFloat.zero) { $0 + agentIslandSize($1).width } + CGFloat(max(0, kinds.count - 1)) * 8
            var x = left ? rect.midX - notchGapWidth / 2 - total : rect.midX + notchGapWidth / 2
            for kind in kinds {
                let size = agentIslandSize(kind)
                result.append((kind, CGRect(x: x, y: rect.maxY - size.height, width: size.width, height: size.height)))
                x += size.width + 8
            }
        }
        return result
    }
    /// Neighbors keep their identities and move only far enough to clear the expanded surface.
    /// The camera (real or mock) never participates in collision displacement.
    func presentedAgentIslandFrames(in rect: CGRect) -> [(kind: AgentKind, frame: CGRect)] {
        let frames = agentIslandFrames(in: rect)
        guard phase == .preview, centeredAgentKind == nil else { return frames }
        let center = rect.midX + islandOffsetX
        var leftEdge = center - islandWidth / 2 - 8
        var rightEdge = center + islandWidth / 2 + 8
        var positions: [AgentKind: CGRect] = [:]
        let neighbors = frames.filter { $0.kind != previewAgent }
        for item in neighbors.filter({ $0.frame.midX < center }).sorted(by: { $0.frame.midX > $1.frame.midX }) {
            var frame = item.frame
            frame.origin.x = min(frame.maxX, leftEdge) - frame.width
            positions[item.kind] = frame
            leftEdge = frame.minX - 8
        }
        for item in neighbors.filter({ $0.frame.midX >= center }).sorted(by: { $0.frame.midX < $1.frame.midX }) {
            var frame = item.frame
            frame.origin.x = max(frame.minX, rightEdge)
            positions[item.kind] = frame
            rightEdge = frame.maxX + 8
        }
        return frames.map { ($0.kind, positions[$0.kind] ?? $0.frame) }
    }
    func openAgentIsland(_ kind: AgentKind) {
        previewAgent = kind
        if banner?.kind == kind { openBanner(); return }
        let matching = sessions.filter { !$0.ended && $0.kind == kind }
        if let session = matching.first(where: { $0.attention != nil }) ?? matching.first(where: \.isWorking) ?? matching.last {
            openSession(id: session.id)
        } else {
            if kind != .shell { quickAgent = kind }
            selectHome(); showTerminal?()
        }
    }
    /// Compact content stays centered independently of the display's camera width.
    /// Elapsed time plus a working-session count needs more room than the status alone.
    var closedWingWidth: CGFloat {
        let wing = closedLayout.wingWidth
        if case .single = closedLayout, notchShowsWorkCount, workingNotchSessions.count > 1 { return max(wing, 64) }
        return wing == 0 && lastError != nil ? 32 : wing
    }
    var closedWidth: CGFloat {
        if let kind = centeredAgentKind { return centeredIslandWidth(kind) }
        return notchGapWidth + islandSideWidth * 2
    }
    var closedHeight: CGFloat { closedIslandKinds.map { agentIslandSize($0).height }.max() ?? notchHeight }
    var islandWidth: CGFloat {
        switch phase {
        case .closed: closedWidth
        case .preview: min(agentPreviewKind == nil ? 570 : agentPreviewWidth, panelWidth)
        case .terminal: panelWidth
        }
    }
    var islandHeight: CGFloat {
        switch phase {
        case .closed: closedHeight
        case .preview: previewHeight
        case .terminal: panelHeight
        }
    }
    var islandCornerRadius: CGFloat { phase == .closed && banner == nil ? notchHeight / 2 : IslandMetrics.expandedRadius }
    static let bannerDuration: TimeInterval = 6
    /// Called once a second: updates working state and raises notices for unseen sessions.
    func tickActivity(now: Date = Date(), terminalIsVisible: Bool = true) {
        let cutoff = Date().addingTimeInterval(-Self.activityRetention)
        if recentActivities.contains(where: { $0.date < cutoff }) {
            recentActivities.removeAll { $0.date < cutoff }
            saveRecentActivities()
        }
        for session in sessions {
            let visible = terminalIsVisible && phase == .terminal && !showsInlineSettings && session.id == selectedID
            if visible { markActivitiesRead(for: session.id) }
            let previousCompletions = session.completedTurnCount
            let reason = session.tick(now: now, visible: visible)
            if session.completedTurnCount > previousCompletions, session.kind != .shell, !session.isTemporary, projectActivityEnabled {
                projectActivity.record(in: Workspaces.normalize(session.initialDirectory.path), at: now)
                defaults.set(projectActivity.data(), forKey: "projectActivityV1")
            }
            guard let reason else { continue }
            recordActivity(reason, for: session, now: now)
            if shouldShowNotchBanner(reason), phase == .closed {
                banner = NotchBanner(sessionID: session.id, kind: session.kind, reason: reason,
                                     folder: session.initialDirectory.lastPathComponent, shownAt: now)
            }
        }
        if let banner, phase != .closed || now.timeIntervalSince(banner.shownAt) > Self.bannerDuration { self.banner = nil }
    }
    func importPastActivity() {
        guard projectActivityEnabled, !projectImportRunning else { return }
        let path = workspacePath
        projectImportRunning = true
        projectImportMessage = nil
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                ProjectHistoryImporter.scan(projectPath: path)
            }.value
            guard projectActivityEnabled else { projectImportRunning = false; return }
            projectActivity.mergeHistoricalCounts(result.dailyCounts, in: path)
            defaults.set(projectActivity.importedData(), forKey: "projectActivityImportedV1")
            let folder = URL(fileURLWithPath: path).lastPathComponent
            projectImportMessage = result.replies == 0
                ? L("\(folder)에서 가져올 로컬 대화를 찾지 못했습니다.", "No local replies found for \(folder).")
                : L("\(folder)에서 과거 응답 \(result.replies)회를 가져왔습니다.", "Imported \(result.replies) past replies for \(folder).")
            projectImportRunning = false
        }
    }
    func openBanner() {
        guard let banner, let session = sessions.first(where: { $0.id == banner.sessionID }) else { self.banner = nil; return }
        self.banner = nil
        openSession(id: session.id)
    }
    func recordActivity(_ reason: AttentionReason, for session: TerminalSession, now: Date) {
        var activity = RecentActivity(sessionID: session.id, kind: session.kind, title: session.displayTitle,
                                      folder: session.isTemporary ? L("임시 채팅", "Temporary chat") : session.initialDirectory.lastPathComponent, reason: reason, date: now,
                                      projectPath: session.isTemporary ? nil : session.initialDirectory.path,
                                      conversationID: session.isTemporary ? nil : session.conversationID)
        activity.isTemporary = session.isTemporary
        recentActivities.insert(activity, at: 0)
        if recentActivities.count > Self.activityLimit { recentActivities.removeLast(recentActivities.count - Self.activityLimit) }
        saveRecentActivities()
        activityOccurred?(activity)
    }
    func canResumeActivity(_ activity: RecentActivity) -> Bool {
        (activity.kind == .codex || activity.kind == .claude)
            && activity.projectPath != nil && activity.conversationID?.isEmpty == false
    }
    func openActivity(id: UUID) {
        guard let activity = recentActivities.first(where: { $0.id == id }) else {
            lastError = L("이 활동 기록은 만료됐거나 삭제됐습니다.", "This activity has expired or was deleted.")
            showTerminal?(); return
        }
        if let existing = sessions.first(where: {
            !$0.ended && ($0.id == activity.sessionID || (canResumeActivity(activity)
                && $0.kind == activity.kind && $0.conversationID == activity.conversationID
                && $0.initialDirectory.path == activity.projectPath))
        }) {
            openSession(id: existing.id); markActivityRead(id: id); return
        }
        guard canResumeActivity(activity), let path = activity.projectPath else {
            lastError = L("이 기록에는 대화 복원 정보가 없습니다. 프로젝트에서 CLI의 대화 목록을 확인하세요.", "This event has no conversation restore details. Open the CLI's conversation list in your project.")
            showTerminal?(); return
        }
        guard SavedWorkspace(path: path).exists else {
            lastError = L("프로젝트 폴더를 찾을 수 없습니다: \(path)", "Project folder not found: \(path)")
            showTerminal?(); return
        }
        guard sessions.count < 8, let executable = executable(for: activity.kind) else {
            lastError = sessions.count >= 8
                ? L("최대 8개 세션을 열 수 있습니다. 탭을 닫고 다시 시도하세요.", "Up to 8 sessions can be open. Close a tab and try again.")
                : L("CLI를 찾을 수 없습니다. 설정 → 에이전트에서 경로를 확인하세요.", "CLI not found. Check its path in Settings → Agents.")
            showTerminal?(); return
        }
        let session = makeSession(kind: activity.kind, executable: executable, directory: URL(fileURLWithPath: path),
                                  resume: true, conversation: activity.conversationID, title: activity.title)
        sessions.append(session)
        openSession(id: session.id)
        markActivityRead(id: id)
        lastError = nil
        saveSessions()
    }
    func markActivitiesRead(for sessionID: UUID) {
        var changed = false
        for index in recentActivities.indices where recentActivities[index].sessionID == sessionID && !recentActivities[index].isRead {
            recentActivities[index].isRead = true
            changed = true
        }
        if changed { saveRecentActivities() }
    }
    func markActivityRead(id: UUID) {
        guard let index = recentActivities.firstIndex(where: { $0.id == id }), !recentActivities[index].isRead else { return }
        recentActivities[index].isRead = true
        saveRecentActivities()
    }
    func clearRecentActivities() {
        recentActivities.removeAll()
        defaults.removeObject(forKey: "recentActivities")
    }
    private func saveRecentActivities() {
        guard keepRecentActivities else { defaults.removeObject(forKey: "recentActivities"); return }
        let cutoff = Date().addingTimeInterval(-Self.activityRetention)
        let retained = recentActivities.filter { $0.date >= cutoff && $0.isTemporary != true }
        if retained.isEmpty { defaults.removeObject(forKey: "recentActivities") }
        else if let data = try? JSONEncoder().encode(retained) { defaults.set(data, forKey: "recentActivities") }
    }
    func shouldDeliverActivity(_ reason: AttentionReason) -> Bool {
        switch reason {
        case .finished: notifyForCompletion
        case .bell: notifyForNeedsInput
        case .exited, .failed: notifyForSessionEnd
        }
    }
    func openSession(id: UUID) {
        guard let session = sessions.first(where: { $0.id == id }) else {
            lastError = L("이 알림의 세션은 이미 닫혔습니다.", "The session for this notification has already been closed.")
            showTerminal?()
            return
        }
        if session.isTemporary { showsTemporaryChats = true }
        else { activateWorkspace(Workspaces.normalize(session.initialDirectory.path)) }
        select(session)
    }
    var selected: TerminalSession? { sessions.first { $0.id == selectedID } }
    var runningCount: Int { sessions.filter(\.isRunning).count }
    var workspaceName: String { showsTemporaryChats ? L("임시 채팅", "Temporary chats") : URL(fileURLWithPath: workspacePath).lastPathComponent }
    func executable(for kind: AgentKind) -> String? {
        ShellSafety.executable(kind.rawValue, override: defaults.string(forKey: kind.rawValue + "Path") ?? "")
    }
    /// Sessions of the active work folder; the others keep running in the background.
    var visibleSessions: [TerminalSession] {
        sessions.filter { showsTemporaryChats ? $0.isTemporary : !$0.isTemporary && Workspaces.normalize($0.initialDirectory.path) == workspacePath }
    }
    func selectTemporaryChats() {
        if !showsTemporaryChats, let selectedID { lastSelection[workspacePath] = selectedID }
        showsTemporaryChats = true
        selectedID = sessions.last(where: { $0.isTemporary })?.id
    }
    func runningCount(in path: String) -> Int {
        sessions.filter { $0.isRunning && Workspaces.normalize($0.initialDirectory.path) == path }.count
    }
    @ObservationIgnored private var lastSelection: [String: UUID] = [:]
    @ObservationIgnored private var homeSelection: Set<String> = []
    func selectHome() {
        selectedID = nil
        if !showsTemporaryChats { homeSelection.insert(workspacePath) }
    }
    @discardableResult func addDroppedFolders(_ urls: [URL]) -> Bool {
        let folders = urls.filter { url in
            guard url.isFileURL else { return false }
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
        guard let last = folders.last else { return false }
        for url in folders {
            let path = Workspaces.normalize(url.path)
            if !workspaces.contains(where: { $0.path == path }) { workspaces.append(SavedWorkspace(path: path)) }
        }
        saveWorkspaces()
        activateWorkspace(Workspaces.normalize(last.path))
        lastError = nil
        showTerminal?()
        return true
    }
    func addWorkspace() {
        // The always-on-top island must not cover the system file picker.
        collapse?()
        defer { showTerminal?() }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = L("작업 폴더 추가", "Add Folder")
        panel.message = L("Agents on Island에서 관리할 작업 폴더를 선택하세요. 여러 개를 한 번에 추가할 수 있습니다.", "Choose work folders for Agents on Island. You can add several at once.")
        panel.directoryURL = URL(fileURLWithPath: workspacePath)
        NSApp.activate()
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            let path = Workspaces.normalize(url.path)
            if !workspaces.contains(where: { $0.path == path }) { workspaces.append(SavedWorkspace(path: path)) }
        }
        saveWorkspaces()
        if let last = panel.urls.last { activateWorkspace(Workspaces.normalize(last.path)) }
    }
    func activateWorkspace(_ path: String) {
        if !showsTemporaryChats {
            if let current = selectedID { lastSelection[workspacePath] = current }
            else { homeSelection.insert(workspacePath) }
        }
        showsTemporaryChats = false
        workspacePath = path; defaults.set(path, forKey: "workspace")
        let visible = visibleSessions
        selectedID = homeSelection.contains(path) ? nil
            : (lastSelection[path].flatMap { id in visible.first { $0.id == id }?.id } ?? visible.last?.id)
    }
    func removeWorkspace(_ path: String) {
        let running = sessions.filter { $0.isRunning && Workspaces.normalize($0.initialDirectory.path) == path }.count
        if running > 0 {
            let alert = NSAlert()
            alert.messageText = L("이 작업 폴더를 목록에서 제거할까요?", "Remove this folder from the list?")
            alert.informativeText = L("이 폴더에서 실행 중인 \(running)개의 세션이 종료됩니다. 폴더와 파일은 삭제되지 않습니다.", "\(sessionCount(running, "running")) in this folder will end. The folder and its files are not deleted.")
            alert.addButton(withTitle: L("취소", "Cancel")); alert.addButton(withTitle: L("세션 종료 후 제거", "End Sessions and Remove"))
            guard (runAlert?(alert) ?? alert.runModal()) == .alertSecondButtonReturn else { return }
        }
        forgetWorkspace(path)
    }
    /// Drops a folder from the list and ends its sessions, without asking.
    private func forgetWorkspace(_ path: String) {
        let affected = sessions.filter { Workspaces.normalize($0.initialDirectory.path) == path }
        TerminalSession.stopAll(affected)
        sessions.removeAll { session in affected.contains { $0.id == session.id } }
        saveSessions()
        let index = workspaces.firstIndex { $0.path == path } ?? 0
        workspaces.removeAll { $0.path == path }
        if workspaces.isEmpty { workspaces = [SavedWorkspace(path: Workspaces.normalize(FileManager.default.homeDirectoryForCurrentUser.path))] }
        saveWorkspaces()
        if workspacePath == path { activateWorkspace(workspaces[min(index, workspaces.count - 1)].path) }
    }
    /// Asks for a branch, creates `<repo>.worktrees/<branch>` beside the repository, and switches to it.
    func createWorktree(from repository: String) {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = L("feature/새-작업", "feature/new-task")
        let alert = NSAlert()
        alert.messageText = L("새 worktree 만들기", "New Worktree")
        let repoName = URL(fileURLWithPath: repository).lastPathComponent
        alert.informativeText = L("\(repoName) 저장소 옆에 이 브랜치의 작업 폴더를 만듭니다. 에이전트마다 서로 다른 브랜치에서 동시에 작업할 때 쓰세요. 이미 있는 브랜치면 그대로 체크아웃합니다.",
                                  "Creates a folder for this branch next to the \(repoName) repository, so agents can work on different branches at the same time. An existing branch is checked out as is.")
        alert.accessoryView = field
        alert.addButton(withTitle: L("만들기", "Create")); alert.addButton(withTitle: L("취소", "Cancel"))
        alert.window.initialFirstResponder = field
        guard (runAlert?(alert) ?? alert.runModal()) == .alertFirstButtonReturn else { return }
        let branch = field.stringValue
        Task.detached {
            let result = Result { try Worktree.create(repository: repository, branch: branch) }
            await MainActor.run { self.finishCreatingWorktree(result, after: repository) }
        }
    }
    func finishCreatingWorktree(_ result: Result<String, Error>, after repository: String) {
        switch result {
        case .success(let created):
            let path = Workspaces.normalize(created)
            if !workspaces.contains(where: { $0.path == path }) {
                let index = (workspaces.firstIndex { $0.path == repository } ?? workspaces.count - 1) + 1
                workspaces.insert(SavedWorkspace(path: path), at: min(index, workspaces.count))
                saveWorkspaces()
            }
            activateWorkspace(path)
            lastError = nil
        case .failure(let error):
            Log.app.notice("worktree creation failed")
            lastError = error.localizedDescription
        }
    }
    /// Removes the worktree first; failed removal must leave its sessions running.
    func removeWorktree(_ path: String) {
        let running = sessions.filter { $0.isRunning && Workspaces.normalize($0.initialDirectory.path) == path }.count
        let alert = NSAlert()
        alert.messageText = L("이 worktree를 제거할까요?", "Remove this worktree?")
        alert.informativeText = L("\(URL(fileURLWithPath: path).lastPathComponent) 작업 폴더를 지웁니다. 브랜치와 커밋은 저장소에 남고, 커밋하지 않은 변경이 있으면 제거하지 않습니다.", "Deletes the \(URL(fileURLWithPath: path).lastPathComponent) folder. The branch and its commits stay in the repository, and nothing is removed if there are uncommitted changes.")
            + (running > 0 ? L(" 실행 중인 \(running)개의 세션이 종료됩니다.", " \(sessionCount(running, "running")) will end.") : "")
        alert.addButton(withTitle: L("취소", "Cancel")); alert.addButton(withTitle: L("worktree 제거", "Remove Worktree"))
        guard (runAlert?(alert) ?? alert.runModal()) == .alertSecondButtonReturn else { return }
        Task { await finishRemovingWorktree(path) }
    }
    func finishRemovingWorktree(_ path: String) async {
        let failure = await Task.detached { () -> String? in
            do { try Worktree.remove(path); return nil }
            catch { return error.localizedDescription }
        }.value
        if let failure {
            lastError = failure
        } else {
            forgetWorkspace(path)
            lastError = nil
        }
    }
    func moveWorkspace(_ path: String, onto target: String) {
        Reorder.move(&workspaces, id: path, onto: target, key: \.path)
        saveWorkspaces()
    }
    /// Reorders tabs; sessions of other folders keep their relative places.
    func moveSession(_ id: UUID, onto target: UUID) {
        Reorder.move(&sessions, id: id, onto: target, key: \.id)
        saveSessions()
    }
    private func saveWorkspaces() {
        if let data = try? JSONEncoder().encode(workspaces) { defaults.set(data, forKey: "workspaces") }
    }
    @discardableResult func submitQuickPrompt(_ prompt: String) -> Bool {
        guard launch(quickAgent, prompt: prompt, temporary: quickChatIsTemporary) else { return false }
        quickPromptActive = false
        return true
    }
    func cancelQuickPrompt() {
        quickPromptActive = false
        collapse?()
    }
    @discardableResult func launch(_ kind: AgentKind, prompt: String? = nil, temporary: Bool? = nil) -> Bool {
        guard sessions.count < 8 else { lastError = L("최대 8개 세션을 열 수 있습니다. 사용하지 않는 세션을 닫아주세요.", "Up to 8 sessions can be open. Close one you no longer need."); return false }
        guard let executable = executable(for: kind) else {
            lastError = L("\(kind.name) 실행 파일을 찾을 수 없습니다. 설정에서 경로를 지정하세요.", "\(kind.name) was not found. Set its path in Settings.")
            return false
        }
        let isTemporary = temporary ?? showsTemporaryChats
        let directory: URL
        if isTemporary {
            do { directory = try TemporaryChat.createDirectory() }
            catch { lastError = L("임시 채팅 폴더를 만들지 못했습니다.", "Could not create a temporary chat folder."); return false }
        } else { directory = URL(fileURLWithPath: workspacePath) }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            lastError = L("작업 폴더가 없습니다. 다른 폴더를 선택하세요.", "The work folder no longer exists. Choose another folder."); return false
        }
        let session = makeSession(kind: kind, executable: executable, directory: directory, resume: false,
                                  isTemporary: isTemporary,
                                  extra: prompt.map { SessionRestore.initialPromptArguments(for: kind, prompt: $0) } ?? [])
        showsTemporaryChats = isTemporary
        sessions.append(session); selectedID = session.id
        if !isTemporary { homeSelection.remove(workspacePath) }
        lastError = nil
        saveSessions()
        showTerminal?()
        return true
    }
    private func makeSession(kind: AgentKind, executable: String, directory: URL, resume: Bool,
                             conversation: String? = nil, title: String? = nil, customTitle: String? = nil,
                             isTemporary: Bool = false,
                             extra: [String] = []) -> TerminalSession {
        // Codex's alternate-screen redraw leaves inverse-color CJK cells behind
        // in SwiftTerm. Inline mode uses normal scrollback and avoids that path.
        var arguments: [String] = kind == .codex ? ["--no-alt-screen"] : []
        var environment: [String: String] = [:]
        if let helper = Bundle.main.executablePath {
            switch kind {
            case .claude:
                // Hooks give exact "working / finished / needs you" and the conversation id.
                arguments = ["--settings", ClaudeStatusLine.settingsJSON(executable: helper, statusLine: claudeUsage.enabled, hooks: true)]
                if claudeUsage.enabled {
                    environment[ClaudeStatusLine.chainVariable] = ClaudeStatusLine.userCommand(workspace: directory) ?? ""
                }
            case .codex:
                let config = (try? String(contentsOf: FileManager.default.homeDirectoryForCurrentUser
                    .appendingPathComponent(".codex/config.toml"), encoding: .utf8)) ?? ""
                switch AgentEvents.userCodexNotify(configText: config) {
                case .absent:
                    arguments += ["-c", AgentEvents.codexNotifyOverride(executable: helper)]
                case .command(let own):
                    arguments += ["-c", AgentEvents.codexNotifyOverride(executable: helper)]
                    if let data = try? JSONSerialization.data(withJSONObject: own) {
                        environment[AgentEvents.codexChainVariable] = String(decoding: data, as: UTF8.self)
                    }
                case .unsupported:
                    // Preserve the user's notify program if its config cannot be chained safely.
                    break
                }
            case .shell, .gemini: break
            }
        }
        if resume { arguments += SessionRestore.resumeArguments(for: kind, conversation: conversation) }
        arguments += extra
        let session = TerminalSession(kind: kind, directory: directory, executable: executable, fontSize: fontSize,
                                      arguments: arguments, environment: environment,
                                      title: title ?? (isTemporary ? L("임시 채팅", "Temporary chat") : nil), customTitle: customTitle, isTemporary: isTemporary)
        session.conversationID = conversation
        session.terminal.onDropError = { [weak self] message in self?.lastError = message }
        session.apply(appearance)
        return session
    }
    /// Remembers open sessions (not ones the user already ended) for the next launch.
    func saveSessions() {
        guard restoreSessions else { defaults.removeObject(forKey: "savedSessions"); return }
        let open = sessions.filter { !$0.ended && !$0.isTemporary }.map {
            SavedSession(kind: $0.kind, path: $0.initialDirectory.path, conversation: $0.conversationID,
                         title: $0.title, customTitle: $0.customTitle)
        }
        if let data = try? JSONEncoder().encode(open) { defaults.set(data, forKey: "savedSessions") }
    }
    /// Recreates last time's tabs, started right away unless `startRestoredSessions` is off;
    /// the first Claude/Codex tab of a folder continues that folder's latest conversation.
    func restoreSavedSessions() {
        guard restoreSessions, let data = defaults.data(forKey: "savedSessions"),
              let saved = try? JSONDecoder().decode([SavedSession].self, from: data) else { return }
        var restored: [TerminalSession] = []
        for plan in SessionRestore.plan(saved) where sessions.count < 8 {
            guard SavedWorkspace(path: plan.session.path).exists, let executable = executable(for: plan.session.kind) else { continue }
            // A Claude id without a transcript (closed before anyone spoke) can't be resumed:
            // start that tab fresh rather than failing, or continuing some other conversation.
            let missing = plan.session.kind == .claude && plan.session.conversation.map { !SessionRestore.claudeConversationExists($0) } == true
            let session = makeSession(kind: plan.session.kind, executable: executable,
                                      directory: URL(fileURLWithPath: plan.session.path), resume: plan.resume && !missing,
                                      conversation: missing ? nil : plan.session.conversation, title: plan.session.title, customTitle: plan.session.customTitle)
            sessions.append(session)
            restored.append(session)
        }
        selectedID = visibleSessions.last?.id
        // The terminal resizes the CLI when its tab first appears, like any background tab.
        if startRestoredSessions { restored.forEach { $0.start() } }
    }
    /// A hook or notify event from a CLI running in one of our sessions.
    func handleAgentEvent(session id: String, event: String, conversation: String, now: Date = Date()) {
        guard let session = sessions.first(where: { $0.id.uuidString == id }) else { return }
        let before = session.conversationID
        session.receive(AgentEvent(rawValue: event), conversation: conversation.isEmpty ? nil : conversation, now: now)
        if session.conversationID != before { saveSessions() }
    }
    /// ⌘1 picks Home, ⌘2–⌘9 pick sessions; ⇧⌘] / ⇧⌘[ cycle all tabs.
    /// Returns false for keys it does not handle, so they reach the terminal.
    func handleTabShortcut(key: String, shift: Bool) -> Bool {
        if shift, key == "a" { return openPrioritySession() }
        let tabs = visibleSessions
        if !shift, let number = Int(key), (1...9).contains(number) {
            if number == 1 { selectHome(); return true }
            guard number - 1 <= tabs.count else { return true }
            select(tabs[number - 2]); return true
        }
        if shift, key == "]" || key == "[" || key == "}" || key == "{" {
            let current = tabs.firstIndex { $0.id == selectedID }.map { $0 + 1 } ?? 0
            let step = key == "]" || key == "}" ? 1 : -1
            let next = (current + step + tabs.count + 1) % (tabs.count + 1)
            if next == 0 { selectHome() } else { select(tabs[next - 1]) }
            return true
        }
        if !shift, key == "t" {
            launch(selected?.kind ?? .shell); return true
        }
        return false
    }
    func select(_ session: TerminalSession) {
        showsTemporaryChats = session.isTemporary
        selectedID = session.id
        if !session.isTemporary { homeSelection.remove(workspacePath) }
        session.clearAttention()
        markActivitiesRead(for: session.id)
        showTerminal?()
    }
    func setSessionName(_ session: TerminalSession, name: String?) {
        session.customTitle = SessionName.clean(name)
        saveSessions()
    }
    func renameSession(_ session: TerminalSession) {
        let alert = NSAlert()
        alert.messageText = L("탭 이름 변경", "Rename Tab")
        alert.informativeText = L("비워두면 터미널이 알려 주는 작업 제목을 사용합니다.", "Leave empty to use the task title reported by the terminal.")
        let field = NSTextField(string: session.customTitle ?? session.displayTitle)
        field.frame = NSRect(x: 0, y: 0, width: 320, height: 24)
        field.placeholderString = session.title
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: L("저장", "Save")); alert.addButton(withTitle: L("취소", "Cancel"))
        guard (runAlert?(alert) ?? alert.runModal()) == .alertFirstButtonReturn else { return }
        setSessionName(session, name: field.stringValue)
    }
    func closeSession(_ session: TerminalSession) {
        if session.isBusy {
            let alert = NSAlert()
            alert.messageText = L("실행 중인 세션을 종료할까요?", "End this running session?")
            alert.informativeText = L("입력 중인 내용과 진행 중인 작업이 중단될 수 있습니다. 노치만 접으려면 \(hotkey.label)를 누르세요.", "Unsubmitted input and work in progress may be lost. To just close the notch, press \(hotkey.label).")
            alert.addButton(withTitle: L("취소", "Cancel")); alert.addButton(withTitle: L("세션 종료", "End Session"))
            let response = runAlert?(alert) ?? alert.runModal()
            guard response == .alertSecondButtonReturn else { return }
        }
        session.stop()
        sessions.removeAll { $0.id == session.id }
        if selectedID == session.id { selectedID = visibleSessions.last?.id }
        saveSessions()
    }
}
