import Foundation
import Network
import SwiftUI

/// Tiny local HTTP server (127.0.0.1:9876) that receives events from
/// scripts and terminal tools — Claude Code, VSCode, Antigravity, etc.
///
/// Example:
///   curl "http://127.0.0.1:9876/notify?app=Claude&title=Terminou&body=Tarefa%20conclu%C3%ADda&color=orange&icon=terminal.fill"
final class EventServer {
    private var listener: NWListener?
    private let handler: (AppNotification) -> Void
    private let port: UInt16

    init(port: UInt16 = 9876, handler: @escaping (AppNotification) -> Void) {
        self.port = port
        self.handler = handler
    }

    func start() {
        let params = NWParameters.tcp
        // Only accept local connections
        params.requiredLocalEndpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host("127.0.0.1"),
            port: NWEndpoint.Port(rawValue: port)!
        )
        do {
            listener = try NWListener(using: params)
        } catch {
            NSLog("TDC Dynamic Island: could not open port \(port): \(error)")
            return
        }

        listener?.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }
        listener?.start(queue: .global(qos: .utility))
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .utility))
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] data, _, _, _ in
            guard let self else {
                connection.cancel()
                return
            }
            if let data, let request = String(data: data, encoding: .utf8) {
                self.process(request)
            }
            let response = "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
            connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private func process(_ request: String) {
        // First line: "GET /notify?title=...&body=... HTTP/1.1"
        guard let firstLine = request.components(separatedBy: "\r\n").first else { return }
        let parts = firstLine.components(separatedBy: " ")
        guard parts.count >= 2 else { return }
        let target = parts[1]
        guard target.hasPrefix("/notify") else { return }

        var params: [String: String] = [:]
        if let queryStart = target.firstIndex(of: "?") {
            let query = target[target.index(after: queryStart)...]
            for pair in query.components(separatedBy: "&") {
                let kv = pair.components(separatedBy: "=")
                guard kv.count == 2 else { continue }
                let value = kv[1]
                    .replacingOccurrences(of: "+", with: " ")
                    .removingPercentEncoding ?? kv[1]
                params[kv[0]] = value
            }
        }

        let tint: Color
        switch params["color"]?.lowercased() {
        case "green": tint = .green
        case "red": tint = .red
        case "blue": tint = .blue
        case "purple": tint = .purple
        case "yellow": tint = .yellow
        case "pink": tint = .pink
        default: tint = .orange
        }

        let notif = AppNotification(
            appName: params["app"] ?? "Terminal",
            title: params["title"] ?? L10n.text("Task completed"),
            body: params["body"] ?? "",
            symbol: params["icon"] ?? "terminal.fill",
            tint: tint
        )
        DispatchQueue.main.async { [weak self] in
            self?.handler(notif)
        }
    }
}
