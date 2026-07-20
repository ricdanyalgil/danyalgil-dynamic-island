import AppKit
import SwiftUI

// MARK: - Mídia

struct MediaInfo: Equatable {
    var title: String = ""
    var artist: String = ""
    var artwork: NSImage?
    var isPlaying: Bool = false
    var sourceApp: MediaSourceApp = .unknown

    /// Duração total (s) e posição no momento da última atualização.
    var duration: Double?
    var elapsed: Double?
    var elapsedAt: Date?

    var hasContent: Bool { !title.isEmpty }

    /// Posição atual estimada (avança sozinha enquanto toca).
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

// MARK: - Notificações

struct AppNotification: Identifiable, Equatable {
    let id = UUID()
    var appName: String
    var title: String
    var body: String
    var symbol: String = "bell.fill"
    var tint: Color = .blue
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

// MARK: - Atividade transitória (o que a ilha está mostrando por alguns segundos)

enum TransientActivity: Equatable {
    case none
    case hud(HUDKind, Float)          // volume/brilho, valor 0...1
    case battery(pluggedIn: Bool)     // conectou/desconectou carregador
    case notification(AppNotification)
    case audioDevice(String)          // ex.: AirPods conectados
}

// MARK: - Clima

struct WeatherInfo: Equatable {
    var temperatureC: Double
    var symbol: String
    var city: String

    var display: String { "\(Int(temperatureC.rounded())) °C" }
}

// MARK: - Agenda

struct CalendarEventInfo: Identifiable, Equatable {
    let id: String
    var title: String
    var start: Date
    var end: Date
    var calendarColor: Color
    var isAllDay: Bool = false
}

// MARK: - Arquivos na bandeja

struct TrayFile: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    var name: String { url.lastPathComponent }
}
