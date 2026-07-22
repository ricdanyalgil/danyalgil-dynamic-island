import Foundation
import Network
import SwiftUI

/// Tiny local HTTP server (127.0.0.1:9876) for terminal integrations.
///
/// `/notify` remains fire-and-forget. `/prompt` keeps the HTTP request open
/// and writes the option/text selected in the island back to the terminal.
final class EventServer {
    typealias PromptCompletion = (String?) -> Void

    private var listener: NWListener?
    private let notificationHandler: (AppNotification) -> Void
    private let promptHandler: (TerminalPrompt, @escaping PromptCompletion) -> Void
    private let terminalHandler: (TerminalExecutionEvent) -> Void
    private let port: UInt16

    init(
        port: UInt16 = 9876,
        notificationHandler: @escaping (AppNotification) -> Void,
        promptHandler: @escaping (TerminalPrompt, @escaping PromptCompletion) -> Void,
        terminalHandler: @escaping (TerminalExecutionEvent) -> Void
    ) {
        self.port = port
        self.notificationHandler = notificationHandler
        self.promptHandler = promptHandler
        self.terminalHandler = terminalHandler
    }

    func start() {
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host("127.0.0.1"),
            port: NWEndpoint.Port(rawValue: port)!
        )
        do {
            listener = try NWListener(using: params)
        } catch {
            NSLog("Danyalgil Dynamic Island: could not open port \(port): \(error)")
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
            guard let data, let request = String(data: data, encoding: .utf8) else {
                self.sendResponse(status: "400 Bad Request", body: "invalid request", on: connection)
                return
            }
            self.process(request, connection: connection)
        }
    }

    private func process(_ request: String, connection: NWConnection) {
        guard let firstLine = request.components(separatedBy: "\r\n").first else {
            sendResponse(status: "400 Bad Request", body: "invalid request", on: connection)
            return
        }
        let parts = firstLine.components(separatedBy: " ")
        guard parts.count >= 2 else {
            sendResponse(status: "400 Bad Request", body: "invalid request", on: connection)
            return
        }

        let target = parts[1]
        let path = target.components(separatedBy: "?").first ?? target
        let params = queryParameters(from: target)

        switch path {
        case "/notify":
            let notif = AppNotification(
                appName: params["app"] ?? "Terminal",
                title: params["title"] ?? L10n.text("Task completed"),
                body: params["body"] ?? "",
                symbol: params["icon"] ?? "terminal.fill",
                tint: tint(named: params["color"])
            )
            DispatchQueue.main.async { [weak self] in
                self?.notificationHandler(notif)
            }
            sendResponse(status: "200 OK", body: "ok", on: connection)

        case "/prompt":
            guard let title = params["title"], !title.isEmpty else {
                sendResponse(status: "400 Bad Request", body: "title is required", on: connection)
                return
            }
            let options = decodedOptions(params["options"])
            let explicitlyAllowsText = ["1", "true", "yes"].contains(params["input"]?.lowercased() ?? "")
            let prompt = TerminalPrompt(
                appName: params["app"] ?? "VS Code Terminal",
                title: title,
                body: params["body"] ?? "",
                options: options,
                allowsTextEntry: explicitlyAllowsText || options.isEmpty,
                placeholder: params["placeholder"] ?? L10n.text("Type a response")
            )
            DispatchQueue.main.async { [weak self] in
                self?.promptHandler(prompt) { [weak self] answer in
                    guard let self else {
                        connection.cancel()
                        return
                    }
                    if let answer {
                        self.sendResponse(status: "200 OK", body: answer, on: connection)
                    } else {
                        self.sendResponse(status: "204 No Content", body: "", on: connection)
                    }
                }
            }

        case "/terminal/start":
            guard let id = params["id"], !id.isEmpty else {
                sendResponse(status: "400 Bad Request", body: "id is required", on: connection)
                return
            }
            let execution = TerminalExecutionInfo(
                id: id,
                terminalName: params["terminal"] ?? "VS Code",
                command: String((params["command"] ?? L10n.text("Terminal command")).prefix(180))
            )
            DispatchQueue.main.async { [weak self] in
                self?.terminalHandler(.started(execution))
            }
            sendResponse(status: "200 OK", body: "ok", on: connection)

        case "/terminal/end":
            guard let id = params["id"], !id.isEmpty else {
                sendResponse(status: "400 Bad Request", body: "id is required", on: connection)
                return
            }
            let exitCode = params["exitCode"].flatMap(Int.init)
            let shouldNotify = !["0", "false", "no"].contains(params["notify"]?.lowercased() ?? "")
            DispatchQueue.main.async { [weak self] in
                self?.terminalHandler(.ended(id: id, exitCode: exitCode, shouldNotify: shouldNotify))
            }
            sendResponse(status: "200 OK", body: "ok", on: connection)

        default:
            sendResponse(status: "404 Not Found", body: "not found", on: connection)
        }
    }

    private func queryParameters(from target: String) -> [String: String] {
        // URLSearchParams uses application/x-www-form-urlencoded semantics,
        // where `+` means a space. URLComponents deliberately leaves `+`
        // untouched, so normalize it without affecting a literal `%2B`.
        let formEncodedTarget = target.replacingOccurrences(of: "+", with: "%20")
        guard let components = URLComponents(string: "http://127.0.0.1\(formEncodedTarget)") else { return [:] }
        return Dictionary(
            components.queryItems?.compactMap { item in
                item.value.map { (item.name, $0) }
            } ?? [],
            uniquingKeysWith: { _, newest in newest }
        )
    }

    private func decodedOptions(_ encoded: String?) -> [String] {
        guard let encoded, let data = encoded.data(using: .utf8),
              let options = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return options.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func tint(named name: String?) -> Color {
        switch name?.lowercased() {
        case "green": return .green
        case "red": return .red
        case "blue": return .blue
        case "purple": return .purple
        case "yellow": return .yellow
        case "pink": return .pink
        default: return .orange
        }
    }

    private func sendResponse(status: String, body: String, on connection: NWConnection) {
        let bodyData = body.data(using: .utf8) ?? Data()
        let header = "HTTP/1.1 \(status)\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(bodyData.count)\r\nConnection: close\r\n\r\n"
        var response = header.data(using: .utf8) ?? Data()
        response.append(bodyData)
        connection.send(content: response, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
