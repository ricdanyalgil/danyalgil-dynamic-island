import Foundation
import EventKit
import SwiftUI

/// Reads today's and tomorrow's schedule (EventKit) and warns when an event
/// is about to start. Requests calendar permission the first time.
final class CalendarManager {
    var onUpdate: ((_ today: [CalendarEventInfo], _ tomorrow: [CalendarEventInfo]) -> Void)?
    var onEventStartingSoon: ((CalendarEventInfo) -> Void)?
    var onMeetingReady: ((CalendarEventInfo) -> Void)?
    var onJoinableMeetingChanged: ((CalendarEventInfo?) -> Void)?

    private let store = EKEventStore()
    private var timer: Timer?
    private var alertedEventIDs = Set<String>()
    private var alertedMeetingIDs = Set<String>()
    private var meetingAlertsEnabled = true

    func setMeetingAlertsEnabled(_ enabled: Bool) {
        meetingAlertsEnabled = enabled
        if !enabled {
            onJoinableMeetingChanged?(nil)
        }
        refresh()
    }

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
                title: event.title ?? L10n.text("(untitled)"),
                start: event.startDate,
                end: event.endDate,
                calendarColor: color,
                isAllDay: event.isAllDay,
                meetingURL: Self.meetingURL(for: event)
            )
        }

        let allInfos = events.compactMap(info)

        let today = allInfos
            .filter { $0.start < startOfTomorrow && $0.end > now }
            .prefix(6)
        let tomorrow = allInfos
            .filter { $0.start >= startOfTomorrow }
            .prefix(6)

        let todayArr = Array(today)
        let tomorrowArr = Array(tomorrow)

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.onUpdate?(todayArr, tomorrowArr)

            guard self.meetingAlertsEnabled else {
                self.onJoinableMeetingChanged?(nil)
                return
            }

            // Keep the menu/header action available from T-2 until the event ends.
            let joinableMeeting = allInfos.first { info in
                guard !info.isAllDay, info.meetingURL != nil, info.end > now else { return false }
                return info.start.timeIntervalSince(now) <= 120
            }
            self.onJoinableMeetingChanged?(joinableMeeting)

            // Starting within 5 minutes: one alert per event.
            for info in allInfos where !info.isAllDay {
                let secondsToStart = info.start.timeIntervalSinceNow
                if secondsToStart > 0, secondsToStart <= 300, !self.alertedEventIDs.contains(info.id) {
                    self.alertedEventIDs.insert(info.id)
                    self.onEventStartingSoon?(info)
                }

                // At T-2, meetings with a detected link get a second, actionable alert.
                if secondsToStart > 0,
                   secondsToStart <= 120,
                   info.meetingURL != nil,
                   !self.alertedMeetingIDs.contains(info.id) {
                    self.alertedMeetingIDs.insert(info.id)
                    self.onMeetingReady?(info)
                }
            }


            // Prevent the de-duplication sets from growing forever.
            let relevantIDs = Set(allInfos.filter { $0.end > now }.map(\.id))
            self.alertedEventIDs.formIntersection(relevantIDs)
            self.alertedMeetingIDs.formIntersection(relevantIDs)
        }
    }

    /// Finds conference links added by Calendar, Google Calendar, Outlook,
    /// Zoom and similar providers. EventKit sometimes exposes the link in
    /// `url`, and sometimes only inside the location or notes text.
    private static func meetingURL(for event: EKEvent) -> URL? {
        var candidates: [URL] = []

        if let url = event.url {
            candidates.append(url)
        }

        for text in [event.location, event.structuredLocation?.title, event.notes].compactMap({ $0 }) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
                continue
            }
            detector.enumerateMatches(in: text, options: [], range: range) { result, _, _ in
                if let url = result?.url {
                    candidates.append(url)
                }
            }
        }

        let valid = candidates.filter { url in
            guard let scheme = url.scheme?.lowercased() else { return false }
            return ["http", "https", "zoommtg", "msteams", "skype", "facetime"].contains(scheme)
        }

        // Prefer a known conference provider when notes contain several links.
        let meetingHosts = [
            "meet.google.com", "zoom.us", "teams.microsoft.com", "teams.live.com",
            "webex.com", "whereby.com", "around.co", "meet.jit.si", "discord.gg",
            "skype.com", "facetime.apple.com"
        ]
        return valid.first { url in
            guard let host = url.host?.lowercased() else {
                return url.scheme?.lowercased() != "http" && url.scheme?.lowercased() != "https"
            }
            return meetingHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
        } ?? valid.first
    }
}
