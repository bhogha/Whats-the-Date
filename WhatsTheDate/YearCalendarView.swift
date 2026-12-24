import Foundation
import SwiftUI

/// Displays all 365/366 days of a year split cleanly into 12 months (3×4 grid).
struct YearCalendarView: View {
    let year: Int
    let dateMonitor: DateMonitor
    let calendarStore: CalendarStore
    let onSelectMonth: (Date) -> Void
    let onSelectDay: (Date) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 3)

    private var calendar: Calendar {
        dateMonitor.calendar
    }

    private var weekdayInitials: [String] {
        dateMonitor.weekdaySymbols(veryShort: true)
    }

    private var yearSummaryText: String {
        let now = dateMonitor.currentDate
        let currentYear = calendar.component(.year, from: now)
        if year == currentYear {
            let info = dateMonitor.dayOfYearInfo(for: now)
            let pct = Int((Double(info.dayOfYear) / Double(info.totalDays) * 100.0).rounded())
            return String(
                format: String(localized: "Day %lld of %lld (%lld%%)"),
                info.dayOfYear,
                info.totalDays,
                pct
            )
        }
        let sample = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? now
        let totalDays = calendar.range(of: .day, in: .year, for: sample)?.count ?? 365
        return String(format: String(localized: "%lld days"), totalDays)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(yearSummaryText)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
            }
            .padding(.horizontal, 4)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                ForEach(1...12, id: \.self) { month in
                    MiniMonthView(
                        year: year,
                        month: month,
                        today: dateMonitor.currentDate,
                        calendar: calendar,
                        locale: dateMonitor.currentLocale,
                        weekdayInitials: weekdayInitials,
                        dateMonitor: dateMonitor,
                        calendarStore: calendarStore,
                        onSelectMonth: onSelectMonth,
                        onSelectDay: onSelectDay
                    )
                }
            }
        }
    }
}

private struct MiniMonthView: View {
    let year: Int
    let month: Int
    let today: Date
    let calendar: Calendar
    let locale: Locale
    let weekdayInitials: [String]
    let dateMonitor: DateMonitor
    let calendarStore: CalendarStore
    let onSelectMonth: (Date) -> Void
    let onSelectDay: (Date) -> Void

    @State private var isHeaderHovered = false

    private var monthStart: Date {
        calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? today
    }

    private var monthName: String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.setLocalizedDateFormatFromTemplate("MMMM")
        return formatter.string(from: monthStart).capitalized(with: locale)
    }

    private var isCurrentMonth: Bool {
        calendar.isDate(monthStart, equalTo: today, toGranularity: .month)
    }

    /// Returns 42 optional slots (nil for padding outside this month) so every month aligns cleanly.
    private var daySlots: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        let weekday = calendar.component(.weekday, from: monthStart)
        let leadingEmpty = (weekday + 5) % 7 // Monday = 0, Sunday = 6

        var slots: [Date?] = Array(repeating: nil, count: leadingEmpty)
        for day in range {
            if let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) {
                slots.append(date)
            }
        }
        while slots.count < 42 {
            slots.append(nil)
        }
        return slots
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                onSelectMonth(monthStart)
            } label: {
                Text(monthName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(isCurrentMonth ? Color.accentColor : Color.primary)
                    .padding(.horizontal, 3)
                    .padding(.vertical, 1)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(isHeaderHovered ? Color.primary.opacity(0.08) : Color.clear)
                    )
            }
            .buttonStyle(.plain)
            .onHover { isHeaderHovered = $0 }
            .help("Open Month View")

            // Weekday initials
            HStack(spacing: 2) {
                ForEach(Array(weekdayInitials.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol.uppercased(with: locale))
                        .font(.system(size: 7.5, weight: .semibold))
                        .foregroundStyle(.secondary.opacity(0.75))
                        .frame(maxWidth: .infinity)
                }
            }

            // Days (6 rows × 7 cols)
            let slots = daySlots
            VStack(spacing: 1.5) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 2) {
                        ForEach(0..<7, id: \.self) { col in
                            let index = row * 7 + col
                            if let date = slots[index] {
                                miniDayCell(for: date)
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 15)
                            }
                        }
                    }
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isCurrentMonth ? Color.accentColor.opacity(0.06) : Color.primary.opacity(0.03))
        )
    }

    private func miniDayCell(for date: Date) -> some View {
        let dayNum = calendar.component(.day, from: date)
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let hasEvent = calendarStore.hasEvents(on: date, calendar: calendar)
        let info = dateMonitor.dayOfYearInfo(for: date)
        let tooltip = "\(date.formatted(date: .abbreviated, time: .omitted)) · \(info.dayOfYear)/\(info.totalDays)"

        return Button {
            onSelectDay(date)
        } label: {
            ZStack {
                if isToday {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 15, height: 15)
                }

                Text("\(dayNum)")
                    .font(.system(size: 8.5, weight: isToday ? .bold : .regular))
                    .foregroundStyle(isToday ? Color.white : Color.primary)
                    .monospacedDigit()

                if hasEvent && !isToday {
                    Circle()
                        .fill(Color.accentColor.opacity(0.85))
                        .frame(width: 2.5, height: 2.5)
                        .offset(y: 6.5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 15)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(tooltip)
    }
}
