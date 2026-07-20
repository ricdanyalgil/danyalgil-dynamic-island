import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController!
    private var statusItem: NSStatusItem!
    private let viewModel = NotchViewModel.shared
    private let updateChecker = UpdateChecker()
    private var downloadUpdateItem: NSMenuItem?
    private var silentModeItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        windowController = NotchWindowController(viewModel: viewModel)
        windowController.show()

        viewModel.onLayoutChange = { [weak self] size in
            self?.windowController.resize(to: size)
        }
        viewModel.start()

        setupStatusItem()
        setupUpdateChecker()

        // Reposiciona quando telas mudam (conectar/desconectar monitor).
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.viewModel.refreshScreenMetrics()
                self.windowController.repositionOnScreen()
                self.windowController.resize(to: self.viewModel.desiredWindowSize())
            }
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "sparkles.rectangle.stack",
                accessibilityDescription: "Danyalgil Dynamic Island"
            )
        }
        let menu = NSMenu()

        let toggleItem = NSMenuItem(
            title: "Expandir / Recolher ilha",
            action: #selector(toggleNotch), keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let testItem = NSMenuItem(
            title: "Testar notificação",
            action: #selector(testNotification), keyEquivalent: ""
        )
        testItem.target = self
        menu.addItem(testItem)

        let addAppItem = NSMenuItem(
            title: "Adicionar app à ilha…",
            action: #selector(addLauncherApp), keyEquivalent: ""
        )
        addAppItem.target = self
        menu.addItem(addAppItem)

        let silentItem = NSMenuItem(
            title: "Modo silencioso (reunião)",
            action: #selector(toggleSilent), keyEquivalent: "s"
        )
        silentItem.target = self
        silentItem.state = viewModel.silentMode ? .on : .off
        menu.addItem(silentItem)
        silentModeItem = silentItem

        menu.addItem(.separator())

        let updateItem = NSMenuItem(
            title: "Verificar atualizações…",
            action: #selector(checkUpdates), keyEquivalent: ""
        )
        updateItem.target = self
        menu.addItem(updateItem)

        let downloadItem = NSMenuItem(
            title: "Baixar nova versão…",
            action: #selector(downloadUpdate), keyEquivalent: ""
        )
        downloadItem.target = self
        downloadItem.isHidden = true
        menu.addItem(downloadItem)
        downloadUpdateItem = downloadItem

        menu.addItem(.separator())

        let fdaItem = NSMenuItem(
            title: "Permissão: Acesso Total ao Disco…",
            action: #selector(openFullDiskAccess), keyEquivalent: ""
        )
        fdaItem.target = self
        menu.addItem(fdaItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Sair do Danyalgil Dynamic Island", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func setupUpdateChecker() {
        updateChecker.onUpdateAvailable = { [weak self] version, _ in
            Task { @MainActor in
                guard let self else { return }
                self.downloadUpdateItem?.isHidden = false
                self.downloadUpdateItem?.title = "Baixar versão \(version)…"
                self.viewModel.push(AppNotification(
                    appName: "Danyalgil Island",
                    title: "Atualização disponível!",
                    body: "Versão \(version) — baixe pelo menu ✨",
                    symbol: "arrow.down.circle.fill",
                    tint: .cyan
                ))
            }
        }
        updateChecker.onUpToDate = { [weak self] in
            Task { @MainActor in
                self?.viewModel.push(AppNotification(
                    appName: "Danyalgil Island",
                    title: "Você está atualizado",
                    body: "Versão \(UpdateChecker.currentVersion) é a mais recente.",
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

    @objc private func toggleSilent() {
        viewModel.toggleSilentMode()
        silentModeItem?.state = viewModel.silentMode ? .on : .off
    }

    @objc private func toggleNotch() {
        viewModel.toggleExpanded()
    }

    @objc private func testNotification() {
        viewModel.push(AppNotification(
            appName: "Danyalgil Island",
            title: "Tudo funcionando",
            body: "Esta é uma notificação de teste.",
            symbol: "checkmark.circle.fill",
            tint: .green
        ))
    }

    @objc private func addLauncherApp() {
        let panel = NSOpenPanel()
        panel.title = "Escolha um app para a ilha"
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
