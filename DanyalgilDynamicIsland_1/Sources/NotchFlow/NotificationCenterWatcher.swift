import Foundation
import SQLite3
import SwiftUI

/// Lê novas notificações de apps (Slack, WhatsApp, Telegram, FaceTime…)
/// direto do banco de dados da Central de Notificações do macOS.
///
/// IMPORTANTE: requer "Acesso Total ao Disco" (Full Disk Access) para o app
/// em Ajustes do Sistema → Privacidade e Segurança. Sem isso, este watcher
/// falha silenciosamente (flag `accessDenied`).
final class NotificationCenterWatcher {
    var onNotification: ((AppNotification) -> Void)?
    private(set) var accessDenied = false

    private var lastDeliveredDate: Double = Date().timeIntervalSinceReferenceDate
    private var timer: Timer?
    private var warnedOnce = false

    struct WatchStyle {
        let name: String
        let symbol: String
        let tint: Color
        /// Se definido, a notificação só passa se o texto contiver esta palavra
        /// (usado p/ filtrar notificações do navegador, ex.: só as do Gmail).
        var requiredKeyword: String? = nil
    }

    /// Regras de apps monitorados. O casamento é por "o identificador do
    /// app CONTÉM o texto" (minúsculas) — assim cobrimos variações de
    /// bundle id entre versões (ex.: Slack com ids diferentes).
    /// Para monitorar outro app, adicione uma regra aqui.
    private let rules: [(match: String, style: WatchStyle)] = [
        ("slack", .init(name: "Slack", symbol: "number", tint: .purple)),
        ("whatsapp", .init(name: "WhatsApp", symbol: "phone.bubble.left.fill", tint: .green)),
        ("telegram", .init(name: "Telegram", symbol: "paperplane.fill", tint: .blue)),
        ("facetime", .init(name: "Chamada", symbol: "phone.fill", tint: .green)),
        ("mobilesms", .init(name: "Mensagens", symbol: "message.fill", tint: .blue)),
        ("com.apple.mail", .init(name: "Mail", symbol: "envelope.fill", tint: .blue)),
        // Gmail via navegador (só passa notificações que mencionem o Gmail)
        ("com.google.chrome", .init(name: "Gmail", symbol: "envelope.fill", tint: .red, requiredKeyword: "gmail")),
        ("com.apple.safari", .init(name: "Gmail", symbol: "envelope.fill", tint: .red, requiredKeyword: "gmail")),
    ]

    private func style(for identifier: String) -> WatchStyle? {
        let idLower = identifier.lowercased()
        return rules.first { idLower.contains($0.match) }?.style
    }

    private var dbDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.com.apple.usernoted/db2")
    }

    private let pollQueue = DispatchQueue(label: "danyalgilnotch.ncwatcher")

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.pollQueue.async { self?.poll() }
        }
    }

    private func poll() {
        let fm = FileManager.default
        let source = dbDirectory.appendingPathComponent("db")
        guard fm.fileExists(atPath: source.path), fm.isReadableFile(atPath: source.path) else {
            markAccessDenied()
            return
        }

        // Copia o banco (e o WAL) para não brigar com o usernoted por locks.
        let tmpDir = fm.temporaryDirectory.appendingPathComponent("notchflow-nc-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tmpDir) }
        do {
            try fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)
            for suffix in ["db", "db-wal", "db-shm"] {
                let src = dbDirectory.appendingPathComponent(suffix)
                if fm.fileExists(atPath: src.path) {
                    try? fm.copyItem(at: src, to: tmpDir.appendingPathComponent(suffix))
                }
            }
        } catch {
            markAccessDenied()
            return
        }

        var db: OpaquePointer?
        let dbPath = tmpDir.appendingPathComponent("db").path
        guard sqlite3_open(dbPath, &db) == SQLITE_OK, let db else {
            sqlite3_close(db)
            return
        }
        defer { sqlite3_close(db) }

        // COALESCE: algumas notificações chegam sem delivered_date —
        // usamos as datas de request como reserva para não perdê-las.
        let sql = """
        SELECT a.identifier,
               COALESCE(r.delivered_date, r.request_last_date, r.request_date) AS ts,
               r.data
        FROM record r JOIN app a ON a.app_id = r.app_id
        WHERE ts > ?
        ORDER BY ts ASC
        LIMIT 20;
        """

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_double(stmt, 1, lastDeliveredDate)

        var newest = lastDeliveredDate
        var results: [AppNotification] = []

        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let idCStr = sqlite3_column_text(stmt, 0) else { continue }
            let identifier = String(cString: idCStr)
            let delivered = sqlite3_column_double(stmt, 1)
            newest = max(newest, delivered)

            guard let style = style(for: identifier) else { continue }

            var title = ""
            var body = ""
            if let blob = sqlite3_column_blob(stmt, 2) {
                let count = Int(sqlite3_column_bytes(stmt, 2))
                let data = Data(bytes: blob, count: count)
                if let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
                   let root = plist as? [String: Any],
                   let req = root["req"] as? [String: Any] {
                    title = req["titl"] as? String ?? ""
                    let subtitle = req["subt"] as? String ?? ""
                    body = req["body"] as? String ?? ""
                    if !subtitle.isEmpty {
                        body = body.isEmpty ? subtitle : "\(subtitle) — \(body)"
                    }
                }
            }

            // Filtro por palavra-chave (ex.: Gmail no navegador)
            if let keyword = style.requiredKeyword {
                let haystack = "\(title) \(body)".lowercased()
                guard haystack.contains(keyword.lowercased()) else { continue }
            }

            results.append(AppNotification(
                appName: style.name,
                title: title.isEmpty ? style.name : title,
                body: body,
                symbol: style.symbol,
                tint: style.tint
            ))
        }

        lastDeliveredDate = newest

        if !results.isEmpty {
            DispatchQueue.main.async { [weak self] in
                results.forEach { self?.onNotification?($0) }
            }
        }
    }

    private func markAccessDenied() {
        accessDenied = true
        guard !warnedOnce else { return }
        warnedOnce = true
        DispatchQueue.main.async { [weak self] in
            self?.onNotification?(AppNotification(
                appName: "NotchFlow",
                title: "Sem Acesso Total ao Disco",
                body: "Ative em Ajustes → Privacidade para ver Slack/WhatsApp/Telegram.",
                symbol: "lock.fill",
                tint: .orange
            ))
        }
    }
}
