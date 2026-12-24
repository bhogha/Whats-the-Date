import Foundation
import SwiftUI

struct MonthCalendarView: View {
    let referenceDate: Date
    let today: Date
    let calendar: Calendar
    let locale: Locale
    let weekdaySymbols: [String]
    let calendarStore: CalendarStore
    @Binding var selectedDate: Date?

    @State private var hoveredDate: Date?

    private var gridDays: [Date] {
        let components = calendar.dateComponents([.year, .month], from: referenceDate)
        guard let startOfMonth = calendar.date(from: components) else { return [] }
        let weekday = calendar.component(.weekday, from: startOfMonth)
        let daysFromPrevMonth = (weekday + 5) % 7
        guard let startOfGrid = calendar.date(byAdding: .day, value: -daysFromPrevMonth, to: startOfMonth) else {
            return []
        }
        return (0..<42).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: startOfGrid)
        }
    }

    private var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }

    private var selectedDateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }

    var body: some View {
        VStack(spacing: 8) {
            // Weekday headers
            HStack(spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol.uppercased(with: locale))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // 6×7 Day grid
            let days = gridDays
            VStack(spacing: 4) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { col in
                            let index = row * 7 + col
                            if index < days.count {
                                dayCell(for: days[index])
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 30)
                            }
                        }
                    }
                }
            }

            // Selected day schedule drawer
            if let selected = selectedDate {
                Divider()
                    .padding(.top, 2)

                selectedDayEventsView(for: selected)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func dayCell(for date: Date) -> some View {
        let dayNum = calendar.component(.day, from: date)
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let isSelected = selectedDate.map { calendar.isDate(date, inSameDayAs: $0) } ?? false
        let isCurrentMonth = calendar.isDate(date, equalTo: referenceDate, toGranularity: .month)
        let isHovered = hoveredDate.map { calendar.isDate(date, inSameDayAs: $0) } ?? false
        let hasEvent = calendarStore.hasEvents(on: date, calendar: calendar)

        return Button {
            withAnimation(.snappy(duration: 0.16)) {
                if isSelected {
                    selectedDate = nil
                } else {
                    selectedDate = date
                }
            }
        } label: {
            ZStack {
                if isToday {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 26, height: 26)
                } else if isSelected {
                    Circle()
                        .fill(Color.accentColor.opacity(0.2))
                        .frame(width: 26, height: 26)
                } else if isHovered {
                    Circle()
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 26, height: 26)
                }

                Text("\(dayNum)")
                    .font(.system(size: 12.5, weight: isToday || isSelected ? .semibold : .regular))
                    .foregroundStyle(
                        isToday ? Color.white : (isCurrentMonth ? Color.primary : Color.secondary.opacity(0.45))
                    )
                    .monospacedDigit()

                if hasEvent {
                    Circle()
                        .fill(isToday ? Color.white.opacity(0.9) : Color.accentColor)
                        .frame(width: 3.5, height: 3.5)
                        .offset(y: 10.5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredDate = hovering ? date : (hoveredDate == date ? nil : hoveredDate)
        }
    }

    @ViewBuilder
    private func selectedDayEventsView(for date: Date) -> some View {
        let events = calendarStore.events(on: date, calendar: calendar)

        VStack(alignment: .leading, spacing: 6) {
            Text(selectedDateFormatter.string(from: date))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            if calendarStore.accessState == .denied {
                HStack {
                    Text("Calendar access is turned off.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Settings") {
                        calendarStore.openSystemCalendarSettings()
                    }
                    .font(.system(size: 11))
                    .buttonStyle(.link)
                }
            } else if events.isEmpty {
                Text("No events")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(events) { event in
                            Button {
                                calendarStore.openCalendarApp(at: event.startDate)
                            } label: {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(event.color)
                                        .frame(width: 6, height: 6)

                                    Text(event.title)
                                        .font(.system(size: 11.5))
                                        .lineLimit(1)
                                        .truncationMode(.tail)

                                    Spacer(minLength: 4)

                                    if event.isAllDay {
                                        Text("All day")
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                    } else {
                                        Text(timeFormatter.string(from: event.startDate))
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                    }
                                }
                                .padding(.vertical, 2)
                                .padding(.horizontal, 4)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 88)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
    }
}
