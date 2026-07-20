import AppKit
import MediaRemoteAdapter

/// Lê e controla a mídia em reprodução — de QUALQUER app: navegador
/// (YouTube Music, YouTube…), Spotify, Apple Music, etc.
///
/// Usa o pacote MediaRemoteAdapter (ejbills/mediaremote-adapter), que
/// contorna a restrição do macOS 15.4+ ao framework MediaRemote invocando
/// um binário do sistema autorizado (/usr/bin/perl) que repassa as
/// informações em tempo real. Mantém um fallback via notificações
/// distribuídas do Spotify/Música + AppleScript caso o adaptador falhe.
final class MediaManager {
    var onChange: ((MediaInfo) -> Void)?

    private var current = MediaInfo() {
        didSet {
            if current != oldValue { onChange?(current) }
        }
    }

    private let controller = MediaController()
    private var adapterActive = false
    private var restartAttempts = 0

    func start() {
        controller.onTrackInfoReceived = { [weak self] track in
            DispatchQueue.main.async { self?.handleTrack(track) }
        }
        controller.onListenerTerminated = { [weak self] in
            DispatchQueue.main.async { self?.restartListener() }
        }
        controller.startListening()
        observeDistributedNotifications()
    }

    private func handleTrack(_ track: TrackInfo?) {
        guard let payload = track?.payload else {
            // Nenhum player ativo
            if adapterActive { current = MediaInfo() }
            return
        }
        adapterActive = true
        restartAttempts = 0

        let newTitle = payload.title ?? ""
        let newArtist = payload.artist ?? payload.applicationName ?? ""
        let isNewTrack = newTitle != current.title || newArtist != current.artist

        var updated = current
        updated.title = newTitle
        updated.artist = newArtist
        if let playing = payload.isPlaying { updated.isPlaying = playing }
        updated.duration = payload.durationMicros.map { $0 / 1_000_000 }
        updated.elapsed = payload.currentElapsedTime
        updated.elapsedAt = Date()

        if let image = payload.artwork {
            updated.artwork = image
        } else if let b64 = payload.artworkDataBase64,
                  let data = Data(base64Encoded: b64),
                  let image = NSImage(data: data) {
            updated.artwork = image
        } else if isNewTrack {
            // Faixa mudou e ainda não veio capa — não mostrar a capa antiga
            updated.artwork = nil
        }

        switch payload.bundleIdentifier {
        case "com.spotify.client": updated.sourceApp = .spotify
        case "com.apple.Music": updated.sourceApp = .music
        default: updated.sourceApp = .unknown
        }
        current = updated
    }

    private func restartListener() {
        guard restartAttempts < 5 else { return }
        restartAttempts += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.controller.startListening()
        }
    }

    // MARK: Fallback — Spotify / Música (caso o adaptador não funcione)

    private func observeDistributedNotifications() {
        let center = DistributedNotificationCenter.default()

        center.addObserver(
            forName: Notification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil, queue: .main
        ) { [weak self] note in
            self?.handleDistributed(note, source: .spotify)
        }

        center.addObserver(
            forName: Notification.Name("com.apple.Music.playerInfo"),
            object: nil, queue: .main
        ) { [weak self] note in
            self?.handleDistributed(note, source: .music)
        }
    }

    private func handleDistributed(_ note: Notification, source: MediaSourceApp) {
        guard !adapterActive else { return }
        let info = note.userInfo ?? [:]
        var updated = current
        updated.sourceApp = source

        if let name = info["Name"] as? String, !name.isEmpty {
            updated.title = name
            updated.artist = info["Artist"] as? String ?? ""
        }
        if let state = info["Player State"] as? String {
            updated.isPlaying = (state == "Playing")
        }
        current = updated
    }

    // MARK: Controles

    func togglePlayPause() {
        if adapterActive { controller.togglePlayPause() } else { fallbackScript("playpause") }
    }

    func next() {
        if adapterActive { controller.nextTrack() } else { fallbackScript("next track") }
    }

    func previous() {
        if adapterActive { controller.previousTrack() } else { fallbackScript("previous track") }
    }

    private func fallbackScript(_ verb: String) {
        let appName = current.sourceApp == .music ? "Music" : "Spotify"
        guard let script = NSAppleScript(source: "tell application \"\(appName)\" to \(verb)") else { return }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
    }
}
