import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var windowController: NotchWindowController!
    private var statusItem: NSStatusItem!
    private let viewModel = NotchViewModel.shared
    private let updateChecker = UpdateChecker()
    private var downloadUpdateItem: NSMenuItem?
    private var silentModeItem: NSMenuItem?
    private var meetingAlertsItem: NSMenuItem?
    private var joinMeetingItem: NSMenuItem?
    private var privacyIndicatorsItem: NSMenuItem?
    private var productivityItem: NSMenuItem?
    private var launchAtLoginItem: NSMenuItem?
    private var whatsappNotificationsItem: NSMenuItem?
    private var slackNotificationsItem: NSMenuItem?
    private var telegramNotificationsItem: NSMenuItem?
    private var notificationStatusItem: NSMenuItem?
    private var resumeNotificationsItem: NSMenuItem?
    private var hoverDelayItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        windowController = NotchWindowController(viewModel: viewModel)
        windowController.show()

        viewModel.onLayoutChange = { [weak self] size in
            self?.windowController.resize(to: size)
        }
        viewModel.start()

        configureLaunchAtLogin()
        setupStatusItem()
        setupUpdateChecker()

        #if DEBUG
        configureScreenshotModeIfNeeded()
        #endif

        // Reposition when screens change (monitor connected/disconnected).
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.viewModel.refreshScreenMetrics()
                // Display changes must snap to the primary display's current
                // top/center. Animating from coordinates belonging to a
                // disconnected/lower-resolution display causes a visible jump.
                self.windowController.resize(
                    to: self.viewModel.desiredWindowSize(),
                    animated: false
                )
            }
        }
    }

    #if DEBUG
    /// Creates deterministic, real app states for documentation screenshots.
    /// This code is excluded from release builds.
    private func configureScreenshotModeIfNeeded() {
        guard let mode = ProcessInfo.processInfo.environment["DANYALGIL_SCREENSHOT_MODE"] else { return }
        viewModel.documentationMode = true
        if let requestedAppearance = ProcessInfo.processInfo.environment["DANYALGIL_SCREENSHOT_APPEARANCE"],
           let appearance = AppAppearance(rawValue: requestedAppearance) {
            viewModel.appAppearance = appearance
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self else { return }
            switch mode {
            case "terminal":
                self.viewModel.receiveTerminalPrompt(TerminalPrompt(
                    appName: "VS Code · cyberShot",
                    title: L10n.text("Allow terminal action?"),
                    body: "npm run deploy",
                    options: ["Yes", "Yes, always", "No", "Other…"],
                    allowsTextEntry: true,
                    placeholder: L10n.text("Type a response")
                )) { _ in }
            case "notification":
                self.viewModel.state = .closed
                self.viewModel.activity = .none
                self.viewModel.push(AppNotification(
                    appName: L10n.text("Meeting"),
                    title: L10n.format("Join %@", "Design Review"),
                    body: L10n.format("Starts at %@ • link ready", "10:30"),
                    symbol: "video.fill",
                    tint: .green,
                    actionURL: URL(string: "https://meet.google.com"),
                    actionTitle: L10n.text("Join")
                ), bypassSilent: true)
            case "expanded", "productivity":
                self.viewModel.pomodoroRemaining = 18 * 60 + 42
                self.viewModel.expandedTab = .productivity
                self.viewModel.expand(tab: .productivity)
            case "widgets":
                self.viewModel.expandedTab = .widgets
                self.viewModel.expand(tab: .widgets)
            case "menu":
                self.statusItem.button?.performClick(nil)
            default:
                break
            }
        }
    }
    #endif

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "sparkles.rectangle.stack",
                accessibilityDescription: "Danyalgil Dynamic Island"
            )
        }
        rebuildStatusMenu()
    }

    private func rebuildStatusMenu() {
        let menu = NSMenu()

        menu.addItem(.sectionHeader(title: "DANYALGIL DYNAMIC ISLAND"))

        let toggleItem = NSMenuItem(
            title: L10n.text("Expand / Collapse Island"),
            action: #selector(toggleNotch), keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let addAppItem = NSMenuItem(
            title: L10n.text("Add App to Island…"),
            action: #selector(addLauncherApp), keyEquivalent: ""
        )
        addAppItem.target = self
        menu.addItem(addAppItem)

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: L10n.text("FEATURES")))

        let silentItem = NSMenuItem(
            title: L10n.text("Silent Mode"),
            action: #selector(toggleSilent), keyEquivalent: "s"
        )
        silentItem.target = self
        silentItem.state = viewModel.silentMode ? .on : .off
        menu.addItem(silentItem)
        silentModeItem = silentItem

        let meetingItem = NSMenuItem(
            title: L10n.text("Meeting Alerts (5 min) + Join Button (2 min)"),
            action: #selector(toggleMeetingAlerts), keyEquivalent: ""
        )
        meetingItem.target = self
        meetingItem.state = viewModel.meetingAlertsEnabled ? .on : .off
        menu.addItem(meetingItem)
        meetingAlertsItem = meetingItem

        let privacyItem = NSMenuItem(
            title: L10n.text("Camera & Microphone Indicators"),
            action: #selector(togglePrivacyIndicators), keyEquivalent: ""
        )
        privacyItem.target = self
        privacyItem.state = viewModel.privacyIndicatorsEnabled ? .on : .off
        menu.addItem(privacyItem)
        privacyIndicatorsItem = privacyItem

        let loginItem = NSMenuItem(
            title: L10n.text("Open at Login"),
            action: #selector(toggleLaunchAtLogin), keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = launchAtLoginEnabled ? .on : .off
        menu.addItem(loginItem)
        launchAtLoginItem = loginItem

        let messagingItem = NSMenuItem(title: L10n.text("Messaging Apps"), action: nil, keyEquivalent: "")
        let messagingMenu = NSMenu(title: L10n.text("Messaging Apps"))
        let whatsappEntry = makeMessagingAppItem(
            name: "WhatsApp",
            enabled: viewModel.whatsappNotificationsEnabled,
            toggleAction: #selector(toggleWhatsAppNotifications),
            connectAction: #selector(connectWhatsApp)
        )
        whatsappNotificationsItem = whatsappEntry.toggle
        messagingMenu.addItem(whatsappEntry.parent)
        let slackEntry = makeMessagingAppItem(
            name: "Slack",
            enabled: viewModel.slackNotificationsEnabled,
            toggleAction: #selector(toggleSlackNotifications),
            connectAction: #selector(connectSlack)
        )
        slackNotificationsItem = slackEntry.toggle
        messagingMenu.addItem(slackEntry.parent)
        let telegramEntry = makeMessagingAppItem(
            name: "Telegram",
            enabled: viewModel.telegramNotificationsEnabled,
            toggleAction: #selector(toggleTelegramNotifications),
            connectAction: #selector(connectTelegram)
        )
        telegramNotificationsItem = telegramEntry.toggle
        messagingMenu.addItem(telegramEntry.parent)
        menu.setSubmenu(messagingMenu, for: messagingItem)
        menu.addItem(messagingItem)

        let productivityMenuItem = NSMenuItem(title: L10n.text("Productivity"), action: nil, keyEquivalent: "")
        let productivityMenu = NSMenu(title: L10n.text("Productivity"))
        let productivityToggle = NSMenuItem(
            title: L10n.text("Productivity Tools"),
            action: #selector(toggleProductivity), keyEquivalent: ""
        )
        productivityToggle.target = self
        productivityToggle.state = viewModel.productivityEnabled ? .on : .off
        productivityMenu.addItem(productivityToggle)
        productivityItem = productivityToggle

        let openProductivityItem = NSMenuItem(
            title: L10n.text("Open Productivity"),
            action: #selector(openProductivity), keyEquivalent: "p"
        )
        openProductivityItem.target = self
        openProductivityItem.isHidden = !viewModel.productivityEnabled
        productivityMenu.addItem(openProductivityItem)
        menu.setSubmenu(productivityMenu, for: productivityMenuItem)
        menu.addItem(productivityMenuItem)

        let joinItem = NSMenuItem(
            title: L10n.text("Join Upcoming Meeting"),
            action: #selector(openJoinableMeeting), keyEquivalent: ""
        )
        joinItem.target = self
        joinItem.isHidden = true
        menu.addItem(joinItem)
        joinMeetingItem = joinItem

        let languageItem = NSMenuItem(title: L10n.text("Language"), action: nil, keyEquivalent: "")
        let languageMenu = NSMenu(title: L10n.text("Language"))
        for (index, language) in AppLanguage.allCases.enumerated() {
            let title: String
            switch language {
            case .automatic: title = L10n.text("Automatic (macOS)")
            case .english: title = "English"
            case .portuguese: title = "Português"
            }
            let item = NSMenuItem(title: title, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = viewModel.appLanguage == language ? .on : .off
            languageMenu.addItem(item)
        }
        menu.setSubmenu(languageMenu, for: languageItem)
        menu.addItem(languageItem)

        let appearanceItem = NSMenuItem(title: L10n.text("Appearance"), action: nil, keyEquivalent: "")
        let appearanceMenu = NSMenu(title: L10n.text("Appearance"))
        for (index, appearance) in AppAppearance.allCases.enumerated() {
            let title: String
            switch appearance {
            case .automatic: title = L10n.text("Automatic (macOS)")
            case .light: title = L10n.text("Light")
            case .dark: title = L10n.text("Dark")
            }
            let item = NSMenuItem(title: title, action: #selector(selectAppearance(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.state = viewModel.appAppearance == appearance ? .on : .off
            appearanceMenu.addItem(item)
        }
        menu.setSubmenu(appearanceMenu, for: appearanceItem)
        menu.addItem(appearanceItem)

        let hoverItem = NSMenuItem(title: L10n.text("Hover to Open"), action: nil, keyEquivalent: "")
        let hoverMenu = NSMenu(title: L10n.text("Hover to Open"))
        hoverDelayItems = []
        for (title, milliseconds) in [
            (L10n.text("Instant"), 0),
            (L10n.text("1 second"), 1_000),
            (L10n.text("3 seconds"), 3_000)
        ] {
            let item = NSMenuItem(title: title, action: #selector(selectHoverDelay(_:)), keyEquivalent: "")
            item.target = self
            item.tag = milliseconds
            let delay = TimeInterval(milliseconds) / 1_000
            item.state = abs(viewModel.hoverExpansionDelay - delay) < 0.01 ? .on : .off
            hoverMenu.addItem(item)
            hoverDelayItems.append(item)
        }
        menu.setSubmenu(hoverMenu, for: hoverItem)
        menu.addItem(hoverItem)

        let notificationsItem = NSMenuItem(title: L10n.text("Notifications"), action: nil, keyEquivalent: "")
        let notificationsMenu = NSMenu(title: L10n.text("Notifications"))
        let status = NSMenuItem(title: notificationStatusTitle(), action: nil, keyEquivalent: "")
        status.isEnabled = false
        notificationsMenu.addItem(status)
        notificationStatusItem = status
        notificationsMenu.addItem(.separator())
        for (title, seconds) in [
            (L10n.text("Pause for 15 minutes"), 15 * 60),
            (L10n.text("Pause for 1 hour"), 60 * 60),
            (L10n.text("Pause for 12 hours"), 12 * 60 * 60)
        ] {
            let item = NSMenuItem(title: title, action: #selector(snoozeNotifications(_:)), keyEquivalent: "")
            item.target = self
            item.tag = seconds
            notificationsMenu.addItem(item)
        }
        notificationsMenu.addItem(.separator())
        let resumeItem = NSMenuItem(
            title: L10n.text("Resume Notifications"),
            action: #selector(resumeNotifications), keyEquivalent: ""
        )
        resumeItem.target = self
        resumeItem.isEnabled = viewModel.notificationsAreSnoozed
        notificationsMenu.addItem(resumeItem)
        resumeNotificationsItem = resumeItem
        menu.setSubmenu(notificationsMenu, for: notificationsItem)
        menu.addItem(notificationsItem)

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: L10n.text("TOOLS")))

        let testItem = NSMenuItem(
            title: L10n.text("Test Notification"),
            action: #selector(testNotification), keyEquivalent: ""
        )
        testItem.target = self
        menu.addItem(testItem)

        let updateItem = NSMenuItem(
            title: L10n.text("Check for Updates…"),
            action: #selector(checkUpdates), keyEquivalent: ""
        )
        updateItem.target = self
        menu.addItem(updateItem)

        let downloadItem = NSMenuItem(
            title: L10n.text("Download New Version…"),
            action: #selector(downloadUpdate), keyEquivalent: ""
        )
        downloadItem.target = self
        downloadItem.isHidden = true
        menu.addItem(downloadItem)
        downloadUpdateItem = downloadItem

        menu.addItem(.separator())

        let fdaItem = NSMenuItem(
            title: L10n.text("Permission: Full Disk Access…"),
            action: #selector(openFullDiskAccess), keyEquivalent: ""
        )
        fdaItem.target = self
        menu.addItem(fdaItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.text("Quit Danyalgil Dynamic Island"), action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.delegate = self
        statusItem.menu = menu
    }

    private func makeMessagingAppItem(
        name: String,
        enabled: Bool,
        toggleAction: Selector,
        connectAction: Selector
    ) -> (parent: NSMenuItem, toggle: NSMenuItem) {
        let parent = NSMenuItem(title: name, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: name)
        let toggle = NSMenuItem(
            title: L10n.format("Show %@ Notifications", name),
            action: toggleAction,
            keyEquivalent: ""
        )
        toggle.target = self
        toggle.state = enabled ? .on : .off
        submenu.addItem(toggle)
        let connect = NSMenuItem(
            title: L10n.format("Connect %@…", name),
            action: connectAction,
            keyEquivalent: ""
        )
        connect.target = self
        submenu.addItem(connect)
        parent.submenu = submenu
        return (parent, toggle)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        meetingAlertsItem?.state = viewModel.meetingAlertsEnabled ? .on : .off
        privacyIndicatorsItem?.state = viewModel.privacyIndicatorsEnabled ? .on : .off
        productivityItem?.state = viewModel.productivityEnabled ? .on : .off
        launchAtLoginItem?.state = launchAtLoginEnabled ? .on : .off
        whatsappNotificationsItem?.state = viewModel.whatsappNotificationsEnabled ? .on : .off
        slackNotificationsItem?.state = viewModel.slackNotificationsEnabled ? .on : .off
        telegramNotificationsItem?.state = viewModel.telegramNotificationsEnabled ? .on : .off
        notificationStatusItem?.title = notificationStatusTitle()
        resumeNotificationsItem?.isEnabled = viewModel.notificationsAreSnoozed
        if let meeting = viewModel.joinableMeeting {
            joinMeetingItem?.title = L10n.format("Join %@", meeting.title)
            joinMeetingItem?.isHidden = false
        } else {
            joinMeetingItem?.isHidden = true
        }
    }

    private func setupUpdateChecker() {
        updateChecker.onUpdateAvailable = { [weak self] version, _ in
            Task { @MainActor in
                guard let self else { return }
                self.downloadUpdateItem?.isHidden = false
                self.downloadUpdateItem?.title = L10n.format("Download Version %@…", version)
            }
        }
        updateChecker.onInstallStarted = { [weak self] version in
            Task { @MainActor in
                guard let self else { return }
                self.viewModel.push(AppNotification(
                    appName: "Danyalgil Island",
                    title: L10n.text("Updating automatically…"),
                    body: L10n.format("Downloading and installing version %@.", version),
                    symbol: "arrow.down.circle.fill",
                    tint: .cyan
                ))
            }
        }
        updateChecker.onInstallFailed = { [weak self] version, message in
            Task { @MainActor in
                guard let self else { return }
                self.downloadUpdateItem?.isHidden = false
                self.viewModel.push(AppNotification(
                    appName: "Danyalgil Island",
                    title: L10n.text("Automatic update failed"),
                    body: L10n.format("Version %@: %@", version, message),
                    symbol: "exclamationmark.triangle.fill",
                    tint: .orange
                ), bypassSilent: true)
            }
        }
        updateChecker.onInstallReady = { [weak self] _, applicationURL in
            Task { @MainActor in
                self?.relaunch(afterUpdating: applicationURL)
            }
        }
        updateChecker.onUpToDate = { [weak self] in
            Task { @MainActor in
                self?.viewModel.push(AppNotification(
                    appName: "Danyalgil Island",
                    title: L10n.text("You're up to date"),
                    body: L10n.format("Version %@ is the latest release.", UpdateChecker.currentVersion),
                    symbol: "checkmark.seal.fill",
                    tint: .green
                ))
            }
        }
        updateChecker.start()
    }

    @objc private func checkUpdates() {
        updateChecker.check(silent: false)
    }

    @objc private func downloadUpdate() {
        updateChecker.openDownloadPage()
    }

    private func relaunch(afterUpdating applicationURL: URL) {
        let relauncher = Process()
        relauncher.executableURL = URL(fileURLWithPath: "/bin/sh")
        relauncher.arguments = [
            "-c",
            "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open \"$2\"",
            "danyalgil-relauncher",
            String(ProcessInfo.processInfo.processIdentifier),
            applicationURL.path
        ]
        do {
            try relauncher.run()
            NSApp.terminate(nil)
        } catch {
            viewModel.push(AppNotification(
                appName: "Danyalgil Island",
                title: L10n.text("Update installed"),
                body: L10n.text("Quit and reopen the app to finish the update."),
                symbol: "checkmark.circle.fill",
                tint: .green
            ), bypassSilent: true)
        }
    }

    @objc private func toggleSilent() {
        viewModel.toggleSilentMode()
        silentModeItem?.state = viewModel.silentMode ? .on : .off
    }

    @objc private func toggleMeetingAlerts() {
        viewModel.toggleMeetingAlerts()
        meetingAlertsItem?.state = viewModel.meetingAlertsEnabled ? .on : .off
    }

    @objc private func openJoinableMeeting() {
        viewModel.openJoinableMeeting()
    }

    @objc private func togglePrivacyIndicators() {
        viewModel.togglePrivacyIndicators()
        privacyIndicatorsItem?.state = viewModel.privacyIndicatorsEnabled ? .on : .off
    }

    private var launchAtLoginEnabled: Bool {
        UserDefaults.standard.object(forKey: "launchAtLoginEnabled") as? Bool ?? true
    }

    private func configureLaunchAtLogin() {
        guard launchAtLoginEnabled else { return }
        let service = SMAppService.mainApp
        guard service.status == .notRegistered else { return }
        try? service.register()
    }

    @objc private func toggleLaunchAtLogin() {
        let shouldEnable = !launchAtLoginEnabled
        UserDefaults.standard.set(shouldEnable, forKey: "launchAtLoginEnabled")

        let service = SMAppService.mainApp
        do {
            if shouldEnable {
                if service.status == .notRegistered { try service.register() }
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            if shouldEnable { SMAppService.openSystemSettingsLoginItems() }
        }
        launchAtLoginItem?.state = shouldEnable ? .on : .off
    }

    @objc private func toggleProductivity() {
        viewModel.toggleProductivity()
        rebuildStatusMenu()
    }

    @objc private func toggleWhatsAppNotifications() {
        viewModel.toggleWhatsAppNotifications()
        whatsappNotificationsItem?.state = viewModel.whatsappNotificationsEnabled ? .on : .off
    }

    @objc private func toggleSlackNotifications() {
        viewModel.toggleSlackNotifications()
        slackNotificationsItem?.state = viewModel.slackNotificationsEnabled ? .on : .off
    }

    @objc private func toggleTelegramNotifications() {
        viewModel.toggleTelegramNotifications()
        telegramNotificationsItem?.state = viewModel.telegramNotificationsEnabled ? .on : .off
    }

    @objc private func connectWhatsApp() {
        viewModel.whatsappNotificationsEnabled = true
        connectMessagingApp(
            name: "WhatsApp",
            bundleIdentifiers: ["net.whatsapp.WhatsApp"],
            appNames: ["WhatsApp"],
            downloadURL: "https://www.whatsapp.com/download",
            symbol: "phone.bubble.left.fill",
            tint: .green
        )
    }

    @objc private func connectSlack() {
        viewModel.slackNotificationsEnabled = true
        connectMessagingApp(
            name: "Slack",
            bundleIdentifiers: ["com.tinyspeck.slackmacgap"],
            appNames: ["Slack"],
            downloadURL: "https://slack.com/downloads/mac",
            symbol: "number",
            tint: .purple
        )
    }

    @objc private func connectTelegram() {
        viewModel.telegramNotificationsEnabled = true
        connectMessagingApp(
            name: "Telegram",
            bundleIdentifiers: ["ru.keepcoder.Telegram", "org.telegram.desktop"],
            appNames: ["Telegram", "Telegram Desktop"],
            downloadURL: "https://desktop.telegram.org/",
            symbol: "paperplane.fill",
            tint: .blue
        )
    }

    private func connectMessagingApp(
        name: String,
        bundleIdentifiers: [String],
        appNames: [String],
        downloadURL: String,
        symbol: String,
        tint: Color
    ) {
        let workspace = NSWorkspace.shared
        var appURL: URL?
        for identifier in bundleIdentifiers where appURL == nil {
            appURL = workspace.urlForApplication(withBundleIdentifier: identifier)
        }
        if appURL == nil {
            appURL = appNames
                .flatMap { name in
                    ["/Applications/\(name).app", "\(NSHomeDirectory())/Applications/\(name).app"]
                }
                .map(URL.init(fileURLWithPath:))
                .first(where: { FileManager.default.fileExists(atPath: $0.path) })
        }
        let alert = NSAlert()
        alert.messageText = L10n.format("Connect %@ Notifications", name)
        alert.informativeText = L10n.format("Keep %@ signed in and allow its notifications in macOS. Full Disk Access lets the island mirror notification titles and previews. Your messages and credentials are never accessed.", name)
        alert.alertStyle = .informational
        alert.addButton(withTitle: L10n.format(appURL == nil ? "Download %@" : "Open %@", name))
        alert.addButton(withTitle: L10n.text("Open Full Disk Access"))
        alert.addButton(withTitle: L10n.text("Cancel"))
        if let appURL { alert.icon = workspace.icon(forFile: appURL.path) }

        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            if let appURL {
                workspace.openApplication(at: appURL, configuration: .init())
            } else if let url = URL(string: downloadURL) {
                workspace.open(url)
            }
        case .alertSecondButtonReturn:
            openFullDiskAccess()
        default:
            break
        }

        viewModel.push(AppNotification(
            appName: name,
            title: L10n.format("%@ monitoring enabled", name),
            body: L10n.format("New %@ notifications can now appear on the island.", name),
            symbol: symbol,
            tint: tint
        ), bypassSilent: true)
        rebuildStatusMenu()
    }

    @objc private func openProductivity() {
        viewModel.expand(tab: .productivity)
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard AppLanguage.allCases.indices.contains(sender.tag) else { return }
        viewModel.setLanguage(AppLanguage.allCases[sender.tag])
        rebuildStatusMenu()
    }

    @objc private func selectAppearance(_ sender: NSMenuItem) {
        guard AppAppearance.allCases.indices.contains(sender.tag) else { return }
        viewModel.setAppearance(AppAppearance.allCases[sender.tag])
        rebuildStatusMenu()
    }

    @objc private func snoozeNotifications(_ sender: NSMenuItem) {
        viewModel.snoozeNotifications(for: TimeInterval(sender.tag))
        rebuildStatusMenu()
    }

    @objc private func resumeNotifications() {
        viewModel.resumeNotifications()
        rebuildStatusMenu()
    }

    @objc private func selectHoverDelay(_ sender: NSMenuItem) {
        viewModel.setHoverExpansionDelay(TimeInterval(sender.tag) / 1_000)
        rebuildStatusMenu()
    }

    private func notificationStatusTitle() -> String {
        guard viewModel.notificationsAreSnoozed, let until = viewModel.notificationSnoozedUntil else {
            return L10n.text("Notifications active")
        }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return L10n.format("Paused until %@", formatter.string(from: until))
    }

    @objc private func toggleNotch() {
        viewModel.toggleExpanded()
    }

    @objc private func testNotification() {
        viewModel.push(AppNotification(
            appName: "Danyalgil Island",
            title: L10n.text("Everything is working"),
            body: L10n.text("This is a test notification."),
            symbol: "checkmark.circle.fill",
            tint: .green
        ), bypassSilent: true)
    }

    @objc private func addLauncherApp() {
        let panel = NSOpenPanel()
        panel.title = L10n.text("Choose an app for the island")
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK {
            for url in panel.urls {
                viewModel.addLauncherApp(url)
            }
            viewModel.expand(tab: .widgets)
        }
    }

    @objc private func openFullDiskAccess() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
