import AppKit
import Foundation
import Observation

/// Tracks the current calendar day reliably across midnight, system sleep/wake,
/// clock adjustments, timezone changes, and locale updates.
@MainActor
@Observable
final class DateMonitor {
    private(set) var currentDate: Date
    private(set) var currentLocale: Locale
    private(set) var calendar: Calendar

    /// Optional callback fired whenever the visible menu bar title should update.
    @ObservationIgnored
    var onDateTitleChange: (() -> Void)?

    /// Optional callback fired when the calendar day rolls over.
    @ObservationIgnored
    var onDayChange: (() -> Void)?

    @ObservationIgnored
    private var midnightTimer: Timer?
    @ObservationIgnored
    private var notificationTokens: [NSObjectProtocol] = []
    @ObservationIgnored
    private var workspaceNotificationTokens: [NSObjectProtocol] = []
    @ObservationIgnored
    private let titleFormatter = DateFormatter()

    init() {
        let now = Date()
        let locale = Locale.current
        self.currentDate = now
        self.currentLocale = locale
        self.calendar = Self.makeCalendar(locale: locale)
        configureFormatter(locale: locale)
        registerNotifications()
        scheduleMidnightTimer()
    }

    deinit {
        midnightTimer?.invalidate()
        for token in notificationTokens {
            NotificationCenter.default.removeObserver(token)
        }
        for token in workspaceNotificationTokens {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
    }

    var todayStart: Date {
        calendar.startOfDay(for: currentDate)
    }

    var menuBarTitle: String {
        titleFormatter.string(from: currentDate)
    }

    /// Forces an immediate check against the wall clock and reschedules the midnight timer.
    func refreshNow() {
        let now = Date()
        let previousDay = calendar.startOfDay(for: currentDate)
        let newLocale = Locale.current

        let localeChanged = newLocale.identifier != currentLocale.identifier
        if localeChanged {
            currentLocale = newLocale
            calendar = Self.makeCalendar(locale: newLocale)
            configureFormatter(locale: newLocale)
        }

        currentDate = now
        let newDay = calendar.startOfDay(for: now)

        onDateTitleChange?()
        if newDay != previousDay || localeChanged {
            onDayChange?()
        }

        scheduleMidnightTimer()
    }

    /// Returns day-of-year (1...366) and total days in that year (365 or 366).
    func dayOfYearInfo(for date: Date) -> (dayOfYear: Int, totalDays: Int) {
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        let totalDays = calendar.range(of: .day, in: .year, for: date)?.count ?? 365
        return (dayOfYear, totalDays)
    }

    /// Returns localized weekday headers starting on Monday (ISO-8601).
    func weekdaySymbols(veryShort: Bool = false) -> [String] {
        let raw = veryShort
            ? calendar.veryShortStandaloneWeekdaySymbols
            : calendar.shortStandaloneWeekdaySymbols
        guard raw.count == 7 else { return raw }
        var rotated = Array(raw.dropFirst())
        rotated.append(raw[0])
        return rotated
    }

    private static func makeCalendar(locale: Locale) -> Calendar {
        var cal = Calendar(identifier: .iso8601)
        cal.locale = locale
        cal.timeZone = .autoupdatingCurrent
        cal.firstWeekday = 2 // Monday
        return cal
    }

    private func configureFormatter(locale: Locale) {
        titleFormatter.locale = locale
        titleFormatter.timeZone = .autoupdatingCurrent
        titleFormatter.calendar = calendar
        titleFormatter.setLocalizedDateFormatFromTemplate("dMMMMEEEE")
    }

    private func registerNotifications() {
        let center = NotificationCenter.default
        let systemNames: [Notification.Name] = [
            .NSCalendarDayChanged,
            .NSSystemClockDidChange,
            .NSSystemTimeZoneDidChange,
            NSLocale.currentLocaleDidChangeNotification
        ]

        for name in systemNames {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshNow()
                }
            }
            notificationTokens.append(token)
        }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let wakeToken = workspaceCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNow()
            }
        }
        workspaceNotificationTokens.append(wakeToken)
    }

    private func scheduleMidnightTimer() {
        midnightTimer?.invalidate()
        midnightTimer = nil

        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        guard let nextMidnight = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return
        }

        // Fire 0.5s after midnight to guarantee the system clock has crossed into the new day.
        let fireDate = nextMidnight.addingTimeInterval(0.5)
        let interval = max(1.0, fireDate.timeIntervalSince(now))

        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshNow()
            }
        }
        timer.tolerance = 1.0
        RunLoop.main.add(timer, forMode: .common)
        midnightTimer = timer
    }
}
