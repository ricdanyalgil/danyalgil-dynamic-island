import Foundation
import EventKit
import SwiftUI

/// Lê a agenda de hoje e de amanhã (EventKit) e avisa quando um evento
/// está prestes a começar. Pede a permissão de calendário na primeira vez.
final class CalendarManager {
    var onUpdate: ((_ today: [CalendarEventInfo], _ tomorrow: [CalendarEventInfo]) -> Void)?
    var onEventStartingSoon: ((CalendarEventInfo) -> Void)?

    private let store = EKEventStore()
    private var timer: Timer?
    private var alertedEventIDs = Set<String>()

    func start() {
        store.requestFullAccessToEvents { [weak self] granted, _ in
            guard granted else { return }
            DispatchQueue.main.async { self?.beginPolling() }
        }
    }

    private func beginPolling() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            self?.refresh()
        }
    }

    private func refresh() {
        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        guard let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday),
              let endOfTomorrow = calendar.date(byAdding: .day, value: 2, to: startOfToday)
        else { return }

        let predicate = store.predicateForEvents(withStart: startOfToday, end: endOfTomorrow, calendars: nil)
        let events = store.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }

        func info(_ event: EKEvent) -> CalendarEventInfo? {
            guard let id = event.eventIdentifier else { return nil }
            var color = Color.blue
            if let cg = event.calendar?.cgColor {
                color = Color(cgColor: cg)
            }
            return CalendarEventInfo(
                id: id,
                title: event.title ?? "(sem título)",
                start: event.startDate,
                end: event.endDate,
                calendarColor: color,
                isAllDay: event.isAllDay
            )
        }

        let today = events
            .filter { $0.startDate < startOfTomorrow && $0.endDate > now }
            .compactMap(info)
            .prefix(6)
        let tomorrow = events
            .filter { $0.startDate >= startOfTomorrow }
            .compactMap(info)
            .prefix(6)

        let todayArr = Array(today)
        let tomorrowArr = Array(tomorrow)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.onUpdate?(todayArr, tomorrowArr)

            // Alerta de "começando em até 5 minutos"
            for info in todayArr where !info.isAllDay {
                let secondsToStart = info.start.timeIntervalSinceNow
                if secondsToStart > 0, secondsToStart <= 300, !self.alertedEventIDs.contains(info.id) {
                    self.alertedEventIDs.insert(info.id)
                    self.onEventStartingSoon?(info)
                }
            }
        }
    }
}
