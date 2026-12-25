import AppKit
import EventKit
import Foundation
import Observation
import SwiftUI

/// Lightweight Sendable snapshot of an EventKit event so UI updates stay Swift 6-safe.
struct CalendarEventItem: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    var color: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }
}

/// Manages EventKit authorization and loads events for both monthly and full-year views.
@MainActor
@Observable
final class CalendarStore {
    enum AccessState: Equatable {
        case unknown
        case granted
        case denied
    }

    private(set) var accessState: AccessState = .unknown
    private(set) var eventsByDay: [Date: [CalendarEventItem]] = [:]

    @ObservationIgnored
    private let eventStore = EKEventStore()
    @ObservationIgnored
    private var changeToken: NSObjectProtocol?
    @ObservationIgnored
    private var lastLoadedRange: (start: Date, end: Date, calendar: Calendar)?
    @ObservationIgnored
    private var activeRequestID = 0

    init() {
        changeToken = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let range = self.lastLoadedRange else { return }
                self.loadEvents(from: range.start, to: range.end, calendar: range.calendar)
            }
        }
        syncAuthorizationStatus()
    }

    deinit {
        if let changeToken {
            NotificationCenter.default.removeObserver(changeToken)
        }
    }

    func syncAuthorizationStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            accessState = .granted
        case .denied, .restricted, .writeOnly:
            accessState = .denied
        case .notDetermined:
            accessState = .unknown
        @unknown default:
            accessState = .denied
        }
    }

    func requestAccessIfNeeded(onGranted: (() -> Void)? = nil) {
        syncAuthorizationStatus()
        switch accessState {
        case .granted:
            onGranted?()
        case .denied:
            break
        case .unknown:
            eventStore.requestFullAccessToEvents { [weak self] granted, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.accessState = granted ? .granted : .denied
                    if granted {
                        onGranted?()
                    }
                }
            }
        }
    }

    func loadEvents(forMonthContaining date: Date, calendar: Calendar) {
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: date)),
              let gridStart = calendar.date(byAdding: .day, value: -7, to: monthStart),
              let gridEnd = calendar.date(byAdding: .day, value: 49, to: monthStart) else {
            return
        }
        loadEvents(from: gridStart, to: gridEnd, calendar: calendar)
    }

    func loadEvents(forYear year: Int, calendar: Calendar) {
        guard let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else {
            return
        }
        loadEvents(from: start, to: end, calendar: calendar)
    }

    func events(on day: Date, calendar: Calendar) -> [CalendarEventItem] {
        eventsByDay[calendar.startOfDay(for: day)] ?? []
    }

    func hasEvents(on day: Date, calendar: Calendar) -> Bool {
        !(eventsByDay[calendar.startOfDay(for: day)]?.isEmpty ?? true)
    }

    func openSystemCalendarSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    func openCalendarApp(at date: Date? = nil) {
        if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
        }
    }

    private func loadEvents(from start: Date, to end: Date, calendar: Calendar) {
        lastLoadedRange = (start, end, calendar)
        guard accessState == .granted else { return }

        let rangeStart = calendar.startOfDay(for: start)
        let rangeEnd = calendar.startOfDay(for: end)
        activeRequestID += 1
        let requestID = activeRequestID

        Task.detached(priority: .userInitiated) {
            let grouped = Self.fetchGroupedEvents(from: rangeStart, to: rangeEnd, calendar: calendar)
            await MainActor.run { [weak self] in
                guard let self, self.activeRequestID == requestID else { return }
                self.eventsByDay = grouped
            }
        }
    }

    nonisolated private static func fetchGroupedEvents(
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> [Date: [CalendarEventItem]] {
        let store = EKEventStore()
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = store.events(matching: predicate)

        var grouped: [Date: [CalendarEventItem]] = [:]

        for event in events {
            let nsColor = (event.calendar.color ?? .systemBlue).usingColorSpace(.sRGB) ?? .systemBlue
            let item = CalendarEventItem(
                id: "\(event.eventIdentifier ?? UUID().uuidString)-\(event.startDate.timeIntervalSinceReferenceDate)",
                title: event.title?.isEmpty == false ? event.title : String(localized: "Untitled Event"),
                startDate: event.startDate,
                endDate: event.endDate,
                isAllDay: event.isAllDay,
                red: Double(nsColor.redComponent),
                green: Double(nsColor.greenComponent),
                blue: Double(nsColor.blueComponent),
                alpha: Double(nsColor.alphaComponent)
            )

            let eventStart = calendar.startOfDay(for: event.startDate)
            // An event ending exactly at midnight belongs to the day before, not the new day.
            let lastMoment = max(event.startDate, event.endDate.addingTimeInterval(-1))
            let eventEnd = calendar.startOfDay(for: lastMoment)
            var cursor = max(eventStart, start)
            let lastDay = min(eventEnd, end)

            while cursor <= lastDay {
                if cursor < end {
                    grouped[cursor, default: []].append(item)
                }
                guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = next
            }
        }

        for (day, items) in grouped {
            grouped[day] = items.sorted {
                if $0.isAllDay != $1.isAllDay { return $0.isAllDay }
                return $0.startDate < $1.startDate
            }
        }
        return grouped
    }
}
