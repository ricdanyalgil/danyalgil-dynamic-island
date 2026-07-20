import AppKit
import SwiftUI
import Combine

enum NotchState {
    case closed
    case expanded
}

enum ExpandedTab {
    case media
    case tray
    case calendar
    case widgets
}

@MainActor
final class NotchViewModel: ObservableObject {
    static let shared = NotchViewModel()

    // MARK: Estado publicado

    @Published var state: NotchState = .closed
    @Published var activity: TransientActivity = .none
    @Published var expandedTab: ExpandedTab = .media

    @Published var media = MediaInfo()
    @Published var batteryLevel: Int = 100
    @Published var batteryCharging: Bool = false

    @Published var weather: WeatherInfo?
    @Published var todayEvents: [CalendarEventInfo] = []
    @Published var tomorrowEvents: [CalendarEventInfo] = []

    @Published var wifiOn: Bool = false
    @Published var wifiName: String?
    @Published var bluetoothOn: Bool = false

    /// Modo silencioso (reunião): a ilha não mostra mensagens nem popups.
    @Published var silentMode: Bool = UserDefaults.standard.bool(forKey: "silentMode") {
        didSet { UserDefaults.standard.set(silentMode, forKey: "silentMode") }
    }

    @Published var volume: Float = 0.5
    @Published var brightness: Float = 0.5

    @Published var trayFiles: [TrayFile] = []
    @Published var isDragTargeted: Bool = false

    @Published var launcherApps: [URL] = []

    @Published var notchSize: CGSize = CGSize(width: 200, height: 32)

    /// Tela tem notch físico? Sem notch, a ilha vira uma pílula flutuante.
    @Published var hasNotch: Bool = true
    /// Distância do topo da tela até a pílula flutuante (0 quando há notch).
    @Published var floatingTopGap: CGFloat = 0

    /// Chamado quando o tamanho da janela precisa mudar.
    var onLayoutChange: ((CGSize) -> Void)?

    // MARK: Gerenciadores

    let mediaManager = MediaManager()
    let batteryManager = BatteryManager()
    let audioManager = AudioManager()
    let brightnessManager = BrightnessManager()
    let notificationWatcher = NotificationCenterWatcher()
    let weatherManager = WeatherManager()
    let calendarManager = CalendarManager()
    let wifiManager = WifiManager()
    let bluetoothManager = BluetoothManager()
    var eventServer: EventServer?

    private var dismissTimer: Timer?
    private var collapseTimer: Timer?
    private var pendingNotifications: [AppNotification] = []
    private let launcherDefaultsKey = "launcherApps"

    private init() {
        refreshScreenMetrics()
        loadLauncherApps()
    }

    // MARK: Inicialização

    func start() {
        // Mídia (qualquer app: navegador, YouTube Music, Spotify…)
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

        // Bateria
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

        // Brilho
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

        // Notificações de apps (Slack, WhatsApp, Telegram, Mail, Gmail…)
        notificationWatcher.onNotification = { [weak self] notif in
            Task { @MainActor in
                self?.push(notif)
            }
        }
        notificationWatcher.start()

        // Clima
        weatherManager.onUpdate = { [weak self] info in
            Task { @MainActor in
                self?.weather = info
            }
        }
        weatherManager.start()

        // Agenda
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
                    appName: "Agenda",
                    title: event.title,
                    body: "Começa às \(formatter.string(from: event.start))",
                    symbol: "calendar",
                    tint: .red
                ))
            }
        }
        calendarManager.start()

        // Eventos de terminal (Claude Code, VSCode, Antigravity…)
        eventServer = EventServer { [weak self] notif in
            Task { @MainActor in
                self?.push(notif)
            }
        }
        eventServer?.start()

        refreshWifi()
        refreshBluetooth()
    }

    // MARK: Métricas do notch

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
        } else {
            // Sem notch: pílula flutuante abaixo da barra de menus
            notchSize = CGSize(width: 190, height: 36)
            hasNotch = false
            let menuBarHeight = screen.frame.maxY - screen.visibleFrame.maxY
            floatingTopGap = max(menuBarHeight, 24) + 6
        }
    }

    // MARK: Layout / tamanhos

    private var wingWidth: CGFloat {
        guard state == .closed else { return 0 }
        switch activity {
        case .none:
            // Modo silencioso esconde também as asinhas de música
            return (media.hasContent && media.isPlaying && !silentMode) ? 42 : 0
        case .hud:
            return 62
        case .battery:
            return 70
        case .audioDevice:
            return 85
        case .notification:
            return 130
        }
    }

    var shapeSize: CGSize {
        switch state {
        case .closed:
            return CGSize(width: notchSize.width + wingWidth * 2, height: notchSize.height)
        case .expanded:
            return CGSize(width: max(notchSize.width + 340, 560), height: 232)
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

    // MARK: Estado aberto/fechado

    func expand(tab: ExpandedTab? = nil) {
        collapseTimer?.invalidate()
        if let tab { expandedTab = tab }
        refreshWifi()
        refreshBluetooth()
        guard state != .expanded else { return }
        state = .expanded
        layout()
    }

    func collapse(after delay: TimeInterval = 0) {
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

    func toggleExpanded() {
        state == .expanded ? collapse() : expand()
    }

    // MARK: Atividades transitórias

    private func showActivity(_ new: TransientActivity, for duration: TimeInterval) {
        // Modo silencioso: só HUDs de volume/brilho (ações do próprio usuário)
        if silentMode {
            switch new {
            case .hud: break
            default: return
            }
        }
        // Notificações têm prioridade sobre HUDs
        if case .notification = activity, case .hud = new { return }
        guard state == .closed else {
            // Ilha expandida: não perde notificações — vão para a fila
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
        guard state == .closed, activity == .none, !pendingNotifications.isEmpty else { return }
        let next = pendingNotifications.removeFirst()
        showActivity(.notification(next), for: 4.0)
    }

    func push(_ notif: AppNotification) {
        guard !silentMode else { return }
        if case .notification = activity {
            pendingNotifications.append(notif)
        } else {
            showActivity(.notification(notif), for: 4.0)
        }
    }

    func toggleSilentMode() {
        silentMode.toggle()
        if silentMode {
            pendingNotifications.removeAll()
            if case .notification = activity {
                dismissTimer?.invalidate()
                activity = .none
                layout()
            }
        }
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

    // MARK: Agenda

    func openCalendarApp() {
        let url = URL(fileURLWithPath: "/System/Applications/Calendar.app")
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
        collapse()
    }

    // MARK: Volume / brilho (controles da aba de widgets)

    func setVolume(_ value: Float) {
        volume = value
        audioManager.setVolume(value)
    }

    func setBrightness(_ value: Float) {
        brightness = value
        brightnessManager.setBrightness(value)
    }

    // MARK: Atalhos de apps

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

    // MARK: Bandeja de arquivos / drag & drop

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

    // MARK: Controles de mídia

    func togglePlayPause() { mediaManager.togglePlayPause() }
    func nextTrack() { mediaManager.next() }
    func previousTrack() { mediaManager.previous() }
}
