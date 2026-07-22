import AppKit
import SwiftUI

// MARK: - Appearance

enum AppAppearance: String, CaseIterable {
    case automatic
    case light
    case dark

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - Media

struct MediaInfo: Equatable {
    var title: String = ""
    var artist: String = ""
    var artwork: NSImage?
    var isPlaying: Bool = false
    var sourceApp: MediaSourceApp = .unknown

    /// Total duration (s) and position at the time of the last update.
    var duration: Double?
    var elapsed: Double?
    var elapsedAt: Date?

    var hasContent: Bool { !title.isEmpty }

    /// Estimated current position (advances on its own while playing).
    func currentElapsed(at now: Date) -> Double? {
        guard let elapsed else { return nil }
        guard isPlaying, let elapsedAt else { return elapsed }
        let value = elapsed + now.timeIntervalSince(elapsedAt)
        if let duration { return min(value, duration) }
        return value
    }

    static func == (lhs: MediaInfo, rhs: MediaInfo) -> Bool {
        lhs.title == rhs.title
            && lhs.artist == rhs.artist
            && lhs.isPlaying == rhs.isPlaying
            && lhs.sourceApp == rhs.sourceApp
            && lhs.duration == rhs.duration
            && lhs.elapsed == rhs.elapsed
            && (lhs.artwork === rhs.artwork)
    }
}

enum MediaSourceApp: String {
    case spotify = "Spotify"
    case music = "Music"
    case unknown = ""
}

// MARK: - Notifications

struct AppNotification: Identifiable, Equatable {
    let id = UUID()
    var appName: String
    var title: String
    var body: String
    var symbol: String = "bell.fill"
    var tint: Color = .blue
    /// Optional action associated with the notification (for example, joining
    /// a video meeting). The persistent meeting button is handled separately.
    var actionURL: URL? = nil
    var actionTitle: String? = nil
}

/// A question sent by a terminal integration. The HTTP request stays open
/// until the user chooses an option, enters a value, or cancels it.
struct TerminalPrompt: Identifiable, Equatable {
    let id = UUID()
    var appName: String
    var title: String
    var body: String
    var options: [String]
    var allowsTextEntry: Bool
    var placeholder: String
}

struct TerminalExecutionInfo: Identifiable, Equatable {
    var id: String
    var terminalName: String
    var command: String
    var startedAt: Date = Date()
}

enum TerminalExecutionEvent {
    case started(TerminalExecutionInfo)
    case ended(id: String, exitCode: Int?, shouldNotify: Bool)
}

// MARK: - HUD

enum HUDKind: Equatable {
    case volume
    case brightness

    var symbolBase: String {
        switch self {
        case .volume: return "speaker.wave.2.fill"
        case .brightness: return "sun.max.fill"
        }
    }
}

// MARK: - Transient activity (what the island is showing for a few seconds)

enum TransientActivity: Equatable {
    case none
    case hud(HUDKind, Float)          // volume/brightness, value 0...1
    case battery(pluggedIn: Bool)     // charger connected/disconnected
    case notification(AppNotification)
    case audioDevice(String)          // e.g. AirPods connected
}

// MARK: - Weather

struct WeatherInfo: Equatable {
    var temperatureC: Double
    var symbol: String
    var city: String

    var display: String { "\(Int(temperatureC.rounded())) °C" }
}

// MARK: - Calendar

struct CalendarEventInfo: Identifiable, Equatable {
    let id: String
    var title: String
    var start: Date
    var end: Date
    var calendarColor: Color
    var isAllDay: Bool = false
    var meetingURL: URL? = nil
}

// MARK: - Productivity

struct ProductivityTask: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var isCompleted = false
}

// MARK: - Files in the tray

struct TrayFile: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    var name: String { url.lastPathComponent }
}
