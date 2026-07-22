import AppKit
import SwiftUI
import Combine

enum NotchState {
    case closed
    case expanded
}

enum ExpandedTab {
    case media
    case terminal
    case tray
    case calendar
    case widgets
    case productivity
}

@MainActor
final class NotchViewModel: ObservableObject {
    static let shared = NotchViewModel()

    // MARK: Published state

    @Published var state: NotchState = .closed
    @Published var activity: TransientActivity = .none
    @Published var terminalPrompt: TerminalPrompt?
    @Published var terminalExecutions: [TerminalExecutionInfo] = []
    @Published var expandedTab: ExpandedTab = .media
    @Published var appLanguage: AppLanguage = L10n.selectedLanguage
    @Published var appAppearance: AppAppearance = {
        let stored = UserDefaults.standard.string(forKey: "appAppearance") ?? "automatic"
        return AppAppearance(rawValue: stored) ?? .automatic
    }() {
        didSet {
            UserDefaults.standard.set(appAppearance.rawValue, forKey: "appAppearance")
            layout()
        }
    }

    #if DEBUG
    var documentationMode = false
    #endif

    @Published var media = MediaInfo()
    @Published var batteryLevel: Int = 100
    @Published var batteryCharging: Bool = false

    @Published var weather: WeatherInfo?
    @Published var todayEvents: [CalendarEventInfo] = []
    @Published var tomorrowEvents: [CalendarEventInfo] = []
    @Published var joinableMeeting: CalendarEventInfo?

    @Published var productivityEnabled: Bool = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "productivityEnabled") != nil else { return true }
        return defaults.bool(forKey: "productivityEnabled")
    }() {
        didSet {
            UserDefaults.standard.set(productivityEnabled, forKey: "productivityEnabled")
            if !productivityEnabled {
                pauseProductivityTimers()
                if expandedTab == .productivity { expandedTab = .media }
            }
            layout()
        }
    }
    @Published var productivityTasks: [ProductivityTask] = []
    @Published var pomodoroRemaining = 25 * 60
    @Published var pomodoroRunning = false
    @Published var pomodoroIsBreak = false
    @Published var stopwatchElapsed: TimeInterval = 0
    @Published var stopwatchRunning = false

    @Published var cameraInUse = false
    @Published var microphoneInUse = false

    @Published var whatsappNotificationsEnabled: Bool = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "whatsappNotificationsEnabled") != nil else { return true }
        return defaults.bool(forKey: "whatsappNotificationsEnabled")
    }() {
        didSet {
            UserDefaults.standard.set(whatsappNotificationsEnabled, forKey: "whatsappNotificationsEnabled")
            notificationWatcher.whatsappNotificationsEnabled = whatsappNotificationsEnabled
        }
    }

    @Published var slackNotificationsEnabled: Bool = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "slackNotificationsEnabled") != nil else { return true }
        return defaults.bool(forKey: "slackNotificationsEnabled")
    }() {
        didSet {
            UserDefaults.standard.set(slackNotificationsEnabled, forKey: "slackNotificationsEnabled")
            notificationWatcher.slackNotificationsEnabled = slackNotificationsEnabled
        }
    }

    @Published var telegramNotificationsEnabled: Bool = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "telegramNotificationsEnabled") != nil else { return true }
        return defaults.bool(forKey: "telegramNotificationsEnabled")
    }() {
        didSet {
            UserDefaults.standard.set(telegramNotificationsEnabled, forKey: "telegramNotificationsEnabled")
            notificationWatcher.telegramNotificationsEnabled = telegramNotificationsEnabled
        }
    }

    /// Shows privacy indicators without capturing camera or microphone data.
    @Published var privacyIndicatorsEnabled: Bool = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "privacyIndicatorsEnabled") != nil else { return true }
        return defaults.bool(forKey: "privacyIndicatorsEnabled")
    }() {
        didSet {
            UserDefaults.standard.set(privacyIndicatorsEnabled, forKey: "privacyIndicatorsEnabled")
            if privacyIndicatorsEnabled {
                privacyActivityManager.start()
            } else {
                privacyActivityManager.stop()
            }
            layout()
        }
    }

    /// Enables the 5-minute reminder and the join action shown at T-2.
    @Published var meetingAlertsEnabled: Bool = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "meetingAlertsEnabled") != nil else { return true }
        return defaults.bool(forKey: "meetingAlertsEnabled")
    }() {
        didSet {
            UserDefaults.standard.set(meetingAlertsEnabled, forKey: "meetingAlertsEnabled")
            calendarManager.setMeetingAlertsEnabled(meetingAlertsEnabled)
            if !meetingAlertsEnabled { joinableMeeting = nil }
        }
    }

    @Published var wifiOn: Bool = false
    @Published var wifiName: String?
    @Published var bluetoothOn: Bool = false

    /// Silent mode (meeting): the island shows no messages or popups.
    @Published var silentMode: Bool = UserDefaults.standard.bool(forKey: "silentMode") {
        didSet { UserDefaults.standard.set(silentMode, forKey: "silentMode") }
    }

    @Published var notificationSnoozedUntil: Date? = UserDefaults.standard.object(forKey: "notificationSnoozedUntil") as? Date {
        didSet {
            UserDefaults.standard.set(notificationSnoozedUntil, forKey: "notificationSnoozedUntil")
        }
    }

    var notificationsAreSnoozed: Bool {
        guard let until = notificationSnoozedUntil else { return false }
        return until > Date()
    }

    @Published var volume: Float = 0.5
    @Published var brightness: Float = 0.5

    @Published var trayFiles: [TrayFile] = []
    @Published var isDragTargeted: Bool = false

    @Published var launcherApps: [URL] = []

    @Published var notchSize: CGSize = CGSize(width: 200, height: 32)

    @Published var hoverExpansionDelay: TimeInterval = {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: "hoverExpansionDelay") != nil else { return 0 }
        return defaults.double(forKey: "hoverExpansionDelay")
    }() {
        didSet { UserDefaults.standard.set(hoverExpansionDelay, forKey: "hoverExpansionDelay") }
    }

    /// Does the screen have a physical notch? Without one, the island becomes a floating pill.
    @Published var hasNotch: Bool = true
    /// Distance from the top of the screen to the floating pill (0 when there is a notch).
    @Published var floatingTopGap: CGFloat = 0

    /// Called when the window size needs to change.
    var onLayoutChange: ((CGSize) -> Void)?

    // MARK: Managers

    let mediaManager = MediaManager()
    let batteryManager = BatteryManager()
    let audioManager = AudioManager()
    let brightnessManager = BrightnessManager()
    let notificationWatcher = NotificationCenterWatcher()
    let weatherManager = WeatherManager()
    let calendarManager = CalendarManager()
    let privacyActivityManager = PrivacyActivityManager()
    let wifiManager = WifiManager()
    let bluetoothManager = BluetoothManager()
    var eventServer: EventServer?

    private var dismissTimer: Timer?
    private var collapseTimer: Timer?
    private var hoverExpansionTimer: Timer?
    private var pendingNotifications: [AppNotification] = []
    private var activePromptCompletion: EventServer.PromptCompletion?
    private var pendingTerminalPrompts: [(TerminalPrompt, EventServer.PromptCompletion)] = []
    private var productivityTimer: Timer?
    private var pomodoroEndDate: Date?
    private var stopwatchStartedAt: Date?
    private var stopwatchAccumulated: TimeInterval = 0
    private let launcherDefaultsKey = "launcherApps"

    private init() {
        refreshScreenMetrics()
        loadLauncherApps()
        loadProductivityState()
    }

    // MARK: Initialization

    func start() {
        startProductivityClock()
        // Camera/microphone privacy state. No audio or video is captured.
        privacyActivityManager.onUpdate = { [weak self] camera, microphone in
            Task { @MainActor in
                guard let self else { return }
                let changed = self.cameraInUse != camera || self.microphoneInUse != microphone
                self.cameraInUse = camera
                self.microphoneInUse = microphone
                if changed { self.layout() }
            }
        }
        if privacyIndicatorsEnabled {
            privacyActivityManager.start()
        }

        // Media (any app: browser, YouTube Music, Spotify…)
        mediaManager.onChange = { [weak self] info in
            Task { @MainActor in
                guard let self else { return }
                let wasContent = self.media.hasContent && self.media.isPlaying
                self.media = info
                let isContent = info.hasContent && info.isPlaying
                if wasContent != isContent { self.layout() }
            }
        }
        mediaManager.start()

        // Battery
        batteryManager.onUpdate = { [weak self] level, charging in
            Task { @MainActor in
                self?.batteryLevel = level
                self?.batteryCharging = charging
            }
        }
        batteryManager.onPowerSourceChange = { [weak self] pluggedIn in
            Task { @MainActor in
                self?.showActivity(.battery(pluggedIn: pluggedIn), for: 3.0)
            }
        }
        batteryManager.startWatching()

        // Volume
        audioManager.onVolumeChange = { [weak self] value in
            Task { @MainActor in
                guard let self else { return }
                self.volume = value
                if self.state == .closed {
                    self.showActivity(.hud(.volume, value), for: 1.6)
                }
            }
        }
        audioManager.onDeviceChange = { [weak self] name in
            Task { @MainActor in
                self?.showActivity(.audioDevice(name), for: 3.0)
            }
        }
        audioManager.start()
        volume = audioManager.volume() ?? 0.5

        // Brightness
        brightnessManager.onChange = { [weak self] value in
            Task { @MainActor in
                guard let self else { return }
                self.brightness = value
                if self.state == .closed {
                    self.showActivity(.hud(.brightness, value), for: 1.6)
                }
            }
        }
        brightnessManager.start()
        brightness = brightnessManager.brightness() ?? 0.5

        // App notifications (Slack, WhatsApp, Telegram, Mail, Gmail…)
        notificationWatcher.onNotification = { [weak self] notif in
            Task { @MainActor in
                self?.push(notif)
            }
        }
        notificationWatcher.whatsappNotificationsEnabled = whatsappNotificationsEnabled
        notificationWatcher.slackNotificationsEnabled = slackNotificationsEnabled
        notificationWatcher.telegramNotificationsEnabled = telegramNotificationsEnabled
        notificationWatcher.start()

        // Weather
        weatherManager.onUpdate = { [weak self] info in
            Task { @MainActor in
                self?.weather = info
            }
        }
        weatherManager.start()

        // Calendar
        calendarManager.onUpdate = { [weak self] today, tomorrow in
            Task { @MainActor in
                self?.todayEvents = today
                self?.tomorrowEvents = tomorrow
            }
        }
        calendarManager.onEventStartingSoon = { [weak self] event in
            Task { @MainActor in
                let formatter = DateFormatter()
                formatter.dateFormat = "HH:mm"
                self?.push(AppNotification(
                    appName: L10n.text("Calendar"),
                    title: event.title,
                    body: L10n.format("Starts at %@", formatter.string(from: event.start)),
                    symbol: "calendar",
                    tint: .red
                ))
            }
        }
        calendarManager.onMeetingReady = { [weak self] event in
            Task { @MainActor in
                let formatter = DateFormatter()
                formatter.dateFormat = "HH:mm"
                self?.push(AppNotification(
                    appName: L10n.text("Meeting"),
                    title: L10n.format("Join %@", event.title),
                    body: L10n.format("Starts at %@ • link ready", formatter.string(from: event.start)),
                    symbol: "video.fill",
                    tint: .green,
                    actionURL: event.meetingURL,
                    actionTitle: L10n.text("Join")
                ))
            }
        }
        calendarManager.onJoinableMeetingChanged = { [weak self] event in
            Task { @MainActor in
                self?.joinableMeeting = event
            }
        }
        calendarManager.setMeetingAlertsEnabled(meetingAlertsEnabled)
        calendarManager.start()

        // Terminal events (Claude Code, VSCode, Antigravity…)
        eventServer = EventServer(
            notificationHandler: { [weak self] notif in
                Task { @MainActor in self?.push(notif) }
            },
            promptHandler: { [weak self] prompt, completion in
                Task { @MainActor in
                    self?.receiveTerminalPrompt(prompt, completion: completion)
                }
            },
            terminalHandler: { [weak self] event in
                Task { @MainActor in self?.handleTerminalExecution(event) }
            }
        )
        eventServer?.start()

        // Wi-Fi/Bluetooth state is refreshed lazily on expand() instead of at
        // launch — Bluetooth triggers a TCC privacy prompt, so we only touch
        // it when the user actually opens the island.
    }

    // MARK: Notch metrics

    func refreshScreenMetrics() {
        guard let screen = NotchWindowController.targetScreen() else { return }
        let inset = screen.safeAreaInsets.top
        if inset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = screen.frame.width - left.width - right.width
            notchSize = CGSize(width: max(width, 160), height: inset)
            hasNotch = true
            floatingTopGap = 0
        } else if let number = screen.deviceDescription[
            NSDeviceDescriptionKey("NSScreenNumber")
        ] as? NSNumber, CGDisplayIsBuiltin(CGDirectDisplayID(number.uint32Value)) != 0 {
            // Some scaled resolutions report no safe area even on a built-in
            // notched panel. Anchor to the screen edge and use the menu-bar
            // height as the best available notch height instead of floating
            // the island below it.
            let menuBarHeight = screen.frame.maxY - screen.visibleFrame.maxY
            notchSize = CGSize(width: 200, height: max(menuBarHeight, 30))
            hasNotch = true
            floatingTopGap = 0
        } else {
            // External display: keep the floating island top-centered.
            notchSize = CGSize(width: 190, height: 36)
            hasNotch = false
            floatingTopGap = 0
        }
    }

    // MARK: Layout / sizes

    private var wingWidth: CGFloat {
        guard state == .closed else { return 0 }
        switch activity {
        case .none:
            if !terminalExecutions.isEmpty { return 108 }
            if productivityEnabled, pomodoroRunning || stopwatchRunning {
                return 86
            }
            if privacyIndicatorsEnabled, cameraInUse || microphoneInUse {
                return 88
            }
            // Silent mode also hides the music wings
            return (media.hasContent && media.isPlaying && !silentMode) ? 42 : 0
        case .hud:
            return 62
        case .battery:
            return 70
        case .audioDevice:
            return 85
        case .notification:
            return 0
        }
    }

    var isShowingNotification: Bool {
        if case .notification = activity { return true }
        return false
    }

    var isShowingOverlay: Bool {
        terminalPrompt != nil || isShowingNotification
    }

    var shapeSize: CGSize {
        switch state {
        case .closed:
            if let prompt = terminalPrompt {
                let height: CGFloat = prompt.allowsTextEntry ? 208 : 164
                return CGSize(width: max(notchSize.width + 400, 600), height: height)
            }
            if isShowingNotification {
                return CGSize(
                    width: max(notchSize.width + 330, 500),
                    height: max(notchSize.height + 80, 112)
                )
            }
            return CGSize(width: notchSize.width + wingWidth * 2, height: notchSize.height)
        case .expanded:
            return CGSize(width: max(notchSize.width + 440, 660), height: 310)
        }
    }

    var windowPadding: CGFloat { state == .expanded ? 28 : 0 }

    func desiredWindowSize() -> CGSize {
        let s = shapeSize
        return CGSize(width: s.width + windowPadding * 2, height: s.height + windowPadding)
    }

    private func layout() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            objectWillChange.send()
        }
        onLayoutChange?(desiredWindowSize())
    }

    func setAppearance(_ appearance: AppAppearance) {
        appAppearance = appearance
    }

    // MARK: Open/closed state

    func expand(tab: ExpandedTab? = nil) {
        collapseTimer?.invalidate()
        guard terminalPrompt == nil else { return }
        if let tab { expandedTab = tab }
        refreshWifi()
        refreshBluetooth()
        guard state != .expanded else { return }
        state = .expanded
        layout()
    }

    func collapse(after delay: TimeInterval = 0) {
        #if DEBUG
        if documentationMode { return }
        #endif
        collapseTimer?.invalidate()
        guard state == .expanded else { return }
        if delay <= 0 {
            state = .closed
            layout()
            drainQueueIfIdle()
        } else {
            collapseTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.state == .expanded, !self.isDragTargeted else { return }
                    self.state = .closed
                    self.layout()
                    self.drainQueueIfIdle()
                }
            }
        }
    }

    func cancelCollapse() {
        collapseTimer?.invalidate()
    }

    func beginHoverExpansion() {
        hoverExpansionTimer?.invalidate()
        guard state != .expanded else { return }
        if hoverExpansionDelay <= 0 {
            expand()
        } else {
            hoverExpansionTimer = Timer.scheduledTimer(withTimeInterval: hoverExpansionDelay, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.expand() }
            }
        }
    }

    func cancelHoverExpansion() {
        hoverExpansionTimer?.invalidate()
        hoverExpansionTimer = nil
    }

    func setHoverExpansionDelay(_ delay: TimeInterval) {
        hoverExpansionDelay = delay
        cancelHoverExpansion()
    }

    func toggleExpanded() {
        state == .expanded ? collapse() : expand()
    }

    // MARK: Transient activities

    private func showActivity(_ new: TransientActivity, for duration: TimeInterval) {
        // Silent mode: only volume/brightness HUDs (the user's own actions)
        // and the battery/charging indicator stay visible.
        if silentMode {
            switch new {
            case .hud, .battery: break
            default: return
            }
        }
        // An interactive terminal question remains visible until answered.
        if terminalPrompt != nil {
            if case .notification(let notification) = new {
                pendingNotifications.append(notification)
            }
            return
        }
        // Notifications take priority over HUDs
        if case .notification = activity, case .hud = new { return }
        guard state == .closed else {
            // Island expanded: don't lose notifications — they go to the queue
            if case .notification(let n) = new { pendingNotifications.append(n) }
            return
        }

        dismissTimer?.invalidate()
        activity = new
        layout()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.clearActivity()
            }
        }
    }

    private func clearActivity() {
        activity = .none
        layout()
        drainQueueIfIdle()
    }

    private func drainQueueIfIdle() {
        guard terminalPrompt == nil,
              state == .closed,
              activity == .none,
              !pendingNotifications.isEmpty
        else { return }
        let next = pendingNotifications.removeFirst()
        showActivity(.notification(next), for: next.actionURL == nil ? 4.0 : 10.0)
    }

    private func notificationDuration(_ notification: AppNotification) -> TimeInterval {
        #if DEBUG
        if documentationMode { return 3600 }
        #endif
        return notification.actionURL == nil ? 4.0 : 10.0
    }

    /// `bypassSilent` lets the "Test notification" menu item work even
    /// while silent mode is on.
    func push(_ notif: AppNotification, bypassSilent: Bool = false) {
        guard bypassSilent || (!silentMode && !notificationsAreSnoozed) else { return }
        if terminalPrompt != nil {
            pendingNotifications.append(notif)
            return
        }
        if bypassSilent, silentMode {
            // Show directly, skipping the silent-mode filter in showActivity
            dismissTimer?.invalidate()
            activity = .notification(notif)
            layout()
            let duration = notificationDuration(notif)
            dismissTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
                Task { @MainActor in self?.clearActivity() }
            }
            return
        }
        if case .notification = activity {
            pendingNotifications.append(notif)
        } else {
            showActivity(.notification(notif), for: notificationDuration(notif))
        }
    }

    func openNotificationAction(_ notification: AppNotification) {
        guard let url = notification.actionURL else { return }
        NSWorkspace.shared.open(url)
        dismissTimer?.invalidate()
        clearActivity()
    }

    // MARK: Terminal prompts

    func receiveTerminalPrompt(
        _ prompt: TerminalPrompt,
        completion: @escaping EventServer.PromptCompletion
    ) {
        guard terminalPrompt == nil else {
            pendingTerminalPrompts.append((prompt, completion))
            return
        }
        presentTerminalPrompt(prompt, completion: completion)
    }

    func answerTerminalPrompt(_ answer: String) {
        guard let prompt = terminalPrompt else { return }
        let cleanAnswer = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanAnswer.isEmpty else { return }
        finishTerminalPrompt(id: prompt.id, answer: cleanAnswer)
    }

    func cancelTerminalPrompt() {
        guard let prompt = terminalPrompt else { return }
        finishTerminalPrompt(id: prompt.id, answer: nil)
    }

    var currentTerminalExecution: TerminalExecutionInfo? {
        terminalExecutions.last
    }

    private func handleTerminalExecution(_ event: TerminalExecutionEvent) {
        switch event {
        case .started(let execution):
            terminalExecutions.removeAll { $0.id == execution.id }
            terminalExecutions.append(execution)
            layout()
        case .ended(let id, let exitCode, let shouldNotify):
            guard let execution = terminalExecutions.first(where: { $0.id == id }) else { return }
            terminalExecutions.removeAll { $0.id == id }
            layout()
            guard shouldNotify else { return }
            let succeeded = exitCode.map { $0 == 0 } ?? true
            push(AppNotification(
                appName: execution.terminalName,
                title: succeeded ? L10n.text("Command completed") : L10n.text("Command finished with an error"),
                body: execution.command,
                symbol: succeeded ? "checkmark.circle.fill" : "xmark.octagon.fill",
                tint: succeeded ? .green : .red
            ))
        }
    }

    private func presentTerminalPrompt(
        _ prompt: TerminalPrompt,
        completion: @escaping EventServer.PromptCompletion
    ) {
        collapseTimer?.invalidate()
        dismissTimer?.invalidate()
        if case .notification(let notification) = activity {
            pendingNotifications.insert(notification, at: 0)
        }
        activity = .none
        state = .closed
        terminalPrompt = prompt
        activePromptCompletion = completion
        layout()
    }

    private func finishTerminalPrompt(id: UUID, answer: String?) {
        guard terminalPrompt?.id == id else { return }
        let completion = activePromptCompletion
        activePromptCompletion = nil

        if pendingTerminalPrompts.isEmpty {
            terminalPrompt = nil
        } else {
            let next = pendingTerminalPrompts.removeFirst()
            terminalPrompt = next.0
            activePromptCompletion = next.1
        }
        layout()
        completion?(answer)
        if terminalPrompt == nil { drainQueueIfIdle() }
    }

    func toggleSilentMode() {
        silentMode.toggle()
        if silentMode {
            pendingNotifications.removeAll()
            if case .notification = activity {
                dismissTimer?.invalidate()
                activity = .none
            }
        }
        // Always re-layout: the music wings appear/disappear with silent
        // mode, and the window must resize to stay centered on the notch.
        layout()
    }

    func snoozeNotifications(for interval: TimeInterval) {
        notificationSnoozedUntil = Date().addingTimeInterval(interval)
        pendingNotifications.removeAll()
        if case .notification = activity {
            dismissTimer?.invalidate()
            activity = .none
        }
        layout()
    }

    func resumeNotifications() {
        notificationSnoozedUntil = nil
    }

    // MARK: Wi-Fi

    func refreshWifi() {
        let status = wifiManager.status()
        wifiOn = status.powerOn
        wifiName = status.ssid
    }

    func toggleWifi() {
        wifiManager.setPower(!wifiOn)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            Task { @MainActor in self?.refreshWifi() }
        }
    }

    // MARK: Bluetooth

    func refreshBluetooth() {
        bluetoothOn = bluetoothManager.isOn()
    }

    func toggleBluetooth() {
        bluetoothManager.setOn(!bluetoothOn)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            Task { @MainActor in self?.refreshBluetooth() }
        }
    }

    // MARK: Calendar

    func openCalendarApp() {
        let url = URL(fileURLWithPath: "/System/Applications/Calendar.app")
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
        collapse()
    }

    func toggleMeetingAlerts() {
        meetingAlertsEnabled.toggle()
    }

    func setLanguage(_ language: AppLanguage) {
        L10n.setLanguage(language)
        appLanguage = language
        layout()
    }

    func togglePrivacyIndicators() {
        privacyIndicatorsEnabled.toggle()
    }

    func toggleWhatsAppNotifications() {
        whatsappNotificationsEnabled.toggle()
    }

    func toggleSlackNotifications() {
        slackNotificationsEnabled.toggle()
    }

    func toggleTelegramNotifications() {
        telegramNotificationsEnabled.toggle()
    }

    // MARK: Productivity

    func toggleProductivity() {
        productivityEnabled.toggle()
    }

    func addProductivityTask(_ title: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return }
        productivityTasks.append(ProductivityTask(title: cleanTitle))
        saveTasks()
    }

    func toggleProductivityTask(_ task: ProductivityTask) {
        guard let index = productivityTasks.firstIndex(where: { $0.id == task.id }) else { return }
        productivityTasks[index].isCompleted.toggle()
        saveTasks()
    }

    func removeProductivityTask(_ task: ProductivityTask) {
        productivityTasks.removeAll { $0.id == task.id }
        saveTasks()
    }

    func togglePomodoro() {
        guard productivityEnabled else { return }
        if pomodoroRunning {
            updateProductivityClock()
            pomodoroRunning = false
            pomodoroEndDate = nil
        } else {
            pauseStopwatch()
            pomodoroRunning = true
            pomodoroEndDate = Date().addingTimeInterval(TimeInterval(pomodoroRemaining))
        }
        saveTimerState()
        layout()
    }

    func resetPomodoro() {
        pomodoroRunning = false
        pomodoroEndDate = nil
        pomodoroRemaining = pomodoroIsBreak ? 5 * 60 : 25 * 60
        saveTimerState()
        layout()
    }

    func setPomodoroBreak(_ isBreak: Bool) {
        pomodoroIsBreak = isBreak
        resetPomodoro()
    }

    func toggleStopwatch() {
        guard productivityEnabled else { return }
        if stopwatchRunning {
            pauseStopwatch()
        } else {
            if pomodoroRunning { togglePomodoro() }
            stopwatchRunning = true
            stopwatchStartedAt = Date()
        }
        saveTimerState()
        layout()
    }

    func resetStopwatch() {
        stopwatchRunning = false
        stopwatchStartedAt = nil
        stopwatchAccumulated = 0
        stopwatchElapsed = 0
        saveTimerState()
        layout()
    }

    private func pauseStopwatch() {
        guard stopwatchRunning else { return }
        updateProductivityClock()
        stopwatchAccumulated = stopwatchElapsed
        stopwatchRunning = false
        stopwatchStartedAt = nil
    }

    private func pauseProductivityTimers() {
        if pomodoroRunning {
            updateProductivityClock()
            pomodoroRunning = false
            pomodoroEndDate = nil
        }
        pauseStopwatch()
        saveTimerState()
    }

    private func startProductivityClock() {
        updateProductivityClock()
        productivityTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateProductivityClock() }
        }
    }

    private func updateProductivityClock() {
        if pomodoroRunning, let end = pomodoroEndDate {
            let remaining = max(Int(ceil(end.timeIntervalSinceNow)), 0)
            pomodoroRemaining = remaining
            if remaining == 0 {
                pomodoroRunning = false
                pomodoroEndDate = nil
                let completedBreak = pomodoroIsBreak
                push(AppNotification(
                    appName: L10n.text("Productivity"),
                    title: L10n.text(completedBreak ? "Break complete" : "Focus session complete"),
                    body: L10n.text(completedBreak ? "Ready for another focus session?" : "Time to take a short break."),
                    symbol: completedBreak ? "brain.head.profile" : "cup.and.saucer.fill",
                    tint: completedBreak ? .purple : .orange
                ), bypassSilent: true)
                saveTimerState()
                layout()
            }
        }

        if stopwatchRunning, let started = stopwatchStartedAt {
            stopwatchElapsed = stopwatchAccumulated + Date().timeIntervalSince(started)
        }
    }

    private func loadProductivityState() {
        if let data = UserDefaults.standard.data(forKey: "productivityTasks"),
           let tasks = try? JSONDecoder().decode([ProductivityTask].self, from: data) {
            productivityTasks = tasks
        }
        let defaults = UserDefaults.standard
        pomodoroIsBreak = defaults.bool(forKey: "pomodoroIsBreak")
        let storedRemaining = defaults.integer(forKey: "pomodoroRemaining")
        pomodoroRemaining = storedRemaining > 0 ? storedRemaining : (pomodoroIsBreak ? 5 * 60 : 25 * 60)
        stopwatchAccumulated = defaults.double(forKey: "stopwatchElapsed")
        stopwatchElapsed = stopwatchAccumulated
    }

    private func saveTasks() {
        if let data = try? JSONEncoder().encode(productivityTasks) {
            UserDefaults.standard.set(data, forKey: "productivityTasks")
        }
    }

    private func saveTimerState() {
        let defaults = UserDefaults.standard
        defaults.set(pomodoroIsBreak, forKey: "pomodoroIsBreak")
        defaults.set(pomodoroRemaining, forKey: "pomodoroRemaining")
        defaults.set(stopwatchElapsed, forKey: "stopwatchElapsed")
    }

    static func productivityTimeString(_ seconds: TimeInterval, includesHours: Bool = false) -> String {
        let total = max(Int(seconds), 0)
        if includesHours || total >= 3600 {
            return String(format: "%02d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
        }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    func isMeetingReady(_ event: CalendarEventInfo) -> Bool {
        guard meetingAlertsEnabled, event.meetingURL != nil, event.end > Date() else { return false }
        return event.start.timeIntervalSinceNow <= 120
    }

    func openMeeting(_ event: CalendarEventInfo) {
        guard isMeetingReady(event), let url = event.meetingURL else { return }
        NSWorkspace.shared.open(url)
        collapse()
    }

    func openJoinableMeeting() {
        guard let event = joinableMeeting else { return }
        openMeeting(event)
    }

    // MARK: Volume / brightness (widgets tab controls)

    func setVolume(_ value: Float) {
        volume = value
        audioManager.setVolume(value)
    }

    func setBrightness(_ value: Float) {
        brightness = value
        brightnessManager.setBrightness(value)
    }

    // MARK: App shortcuts

    private func loadLauncherApps() {
        let paths = UserDefaults.standard.stringArray(forKey: launcherDefaultsKey) ?? []
        launcherApps = paths.map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func saveLauncherApps() {
        UserDefaults.standard.set(launcherApps.map(\.path), forKey: launcherDefaultsKey)
    }

    func addLauncherApp(_ url: URL) {
        guard !launcherApps.contains(url) else { return }
        launcherApps.append(url)
        saveLauncherApps()
    }

    func removeLauncherApp(_ url: URL) {
        launcherApps.removeAll { $0 == url }
        saveLauncherApps()
    }

    func openLauncherApp(_ url: URL) {
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
        collapse()
    }

    // MARK: File tray / drag & drop

    func setDragTargeted(_ targeted: Bool) {
        isDragTargeted = targeted
        if targeted {
            expand(tab: .tray)
        }
    }

    func addFiles(_ urls: [URL]) {
        for url in urls where !trayFiles.contains(where: { $0.url == url }) {
            trayFiles.append(TrayFile(url: url))
        }
        expandedTab = .tray
    }

    func removeFile(_ file: TrayFile) {
        trayFiles.removeAll { $0.id == file.id }
    }

    func airdrop(_ files: [TrayFile]) {
        guard !files.isEmpty,
              let service = NSSharingService(named: .sendViaAirDrop) else { return }
        let urls = files.map(\.url)
        if service.canPerform(withItems: urls) {
            service.perform(withItems: urls)
        }
    }

    // MARK: Media controls

    func togglePlayPause() { mediaManager.togglePlayPause() }
    func nextTrack() { mediaManager.next() }
    func previousTrack() { mediaManager.previous() }
}
