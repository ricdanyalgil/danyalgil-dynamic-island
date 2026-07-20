import AppKit
import MediaRemoteAdapter

/// Reads and controls the currently playing media — from ANY app: browser
/// (YouTube Music, YouTube…), Spotify, Apple Music, etc.
///
/// Uses the MediaRemoteAdapter package (ejbills/mediaremote-adapter), which
/// works around the macOS 15.4+ restriction on the MediaRemote framework by
/// invoking an entitled system binary (/usr/bin/perl) that relays the
/// information in real time. Keeps a fallback via Spotify/Music distributed
/// notifications + AppleScript in case the adapter fails.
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

    /// The adapter package resolves its resource bundle via `Bundle.module`,
    /// which calls `fatalError` (crashing the whole app!) when the bundle is
    /// missing. We replicate its lookup here first, and only start the
    /// adapter when the bundle is actually present — otherwise we degrade
    /// gracefully to the Spotify/Music fallback instead of crashing.
    private var adapterResourcesAvailable: Bool {
        let bundleName = "MediaRemoteAdapter_MediaRemoteAdapter.bundle"
        var candidates: [URL?] = [
            Bundle.main.resourceURL,
            Bundle(for: MediaController.self).resourceURL,
            Bundle.main.bundleURL,
        ]
        // Dev builds (`swift run`): bundle sits next to the executable
        candidates.append(Bundle.main.executableURL?.deletingLastPathComponent())
        for candidate in candidates {
            guard let url = candidate?.appendingPathComponent(bundleName) else { continue }
            if FileManager.default.fileExists(atPath: url.path) { return true }
        }
        return false
    }

    func start() {
        observeDistributedNotifications()

        guard adapterResourcesAvailable else {
            NSLog("DanyalgilIsland: MediaRemoteAdapter resource bundle missing — using fallback only")
            return
        }
        controller.onTrackInfoReceived = { [weak self] track in
            DispatchQueue.main.async { self?.handleTrack(track) }
        }
        controller.onListenerTerminated = { [weak self] in
            DispatchQueue.main.async { self?.restartListener() }
        }
        controller.startListening()
    }

    private func handleTrack(_ track: TrackInfo?) {
        guard let payload = track?.payload else {
            // No active player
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
            // Track changed and artwork hasn't arrived yet — don't show the old one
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

    // MARK: Fallback — Spotify / Music (in case the adapter doesn't work)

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

    // MARK: Controls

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
