import SwiftUI
import AppKit
import EventKit

struct ContentView: View {
    private let calendar = Calendar(identifier: .iso8601)
    
    // State to track the reference date for the displayed month
    @State private var referenceDate: Date = Date()
    
    // Track the currently selected date for showing details (Optional now)
    @State private var selectedDate: Date? = nil
    
    // EventKit State
    @State private var eventStore = EKEventStore()
    @State private var eventsByDate: [Date: [EKEvent]] = [:]
    @State private var isAuthorized = false
    
    @Environment(\.openURL) var openURL
    
    private var today: Date { Date() }
    private let softBlue = Color(red: 0.4, green: 0.6, blue: 0.9)
    
    // Capitalized weekday headers
    private var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        if symbols.count == 7 {
            var rotated = Array(symbols.dropFirst()) // Mon...Sat
            rotated.append(symbols.first!) // Sun
            return rotated.map { $0.capitalized }
        }
        return symbols.map { $0.capitalized }
    }
    
    private var calendarGridDays: [Date] {
        let components = calendar.dateComponents([.year, .month], from: referenceDate)
        guard let startOfMonth = calendar.date(from: components) else { return [] }
        
        let weekday = calendar.component(.weekday, from: startOfMonth)
        let daysFromPrevMonth = (weekday + 5) % 7
        
        guard let startOfGrid = calendar.date(byAdding: .day, value: -daysFromPrevMonth, to: startOfMonth) else { return [] }
        
        return (0..<42).compactMap { dayOffset in
            calendar.date(byAdding: .day, value: dayOffset, to: startOfGrid)
        }
    }
    
    // Helper to format event time
    private func formatEventTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Weekday headers
            HStack(spacing: 8) {
                ForEach(weekdaySymbols, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            
            // Days grid
            let days = calendarGridDays
            
            VStack(spacing: 4) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(0..<7, id: \.self) { col in
                            let index = row * 7 + col
                            if index < days.count {
                                let date = days[index]
                                let dayNum = calendar.component(.day, from: date)
                                let isToday = calendar.isDate(date, inSameDayAs: today)
                                // Check selection safely
                                let isSelected = selectedDate != nil && calendar.isDate(date, inSameDayAs: selectedDate!)
                                let isCurrentMonth = calendar.isDate(date, equalTo: referenceDate, toGranularity: .month)
                                
                                let dayStart = calendar.startOfDay(for: date)
                                let hasEvent = eventsByDate[dayStart]?.isEmpty == false
                                
                                Button(action: {
                                    // Toggle selection: if clicking same day, deselect it.
                                    if let current = selectedDate, calendar.isDate(current, inSameDayAs: date) {
                                        selectedDate = nil
                                    } else {
                                        selectedDate = date
                                    }
                                }) {
                                    ZStack {
                                        // Background for selection
                                        if isSelected {
                                            Circle()
                                                .fill(Color.blue.opacity(0.2))
                                                .frame(width: 26, height: 26)
                                        }
                                        
                                        // Day Number
                                        Text("\(dayNum)")
                                            .font(.system(size: 14, weight: isToday ? .heavy : .regular))
                                            .foregroundColor(
                                                isToday ? softBlue : (isCurrentMonth ? .primary : .gray.opacity(0.5))
                                            )
                                            .frame(width: 22, height: 22)
                                            // Today circle background
                                            .background(isToday ? Circle().stroke(softBlue, lineWidth: 2) : nil)
                                        
                                        // Event Dot
                                        if hasEvent {
                                            Circle()
                                                .fill(isToday ? softBlue : Color.primary.opacity(0.7))
                                                .frame(width: 3, height: 3)
                                                .offset(y: 10)
                                        }
                                    }
                                    .frame(width: 22, height: 26)
                                }
                                .buttonStyle(.plain)
                            } else {
                                Text("")
                                    .frame(width: 22, height: 26)
                            }
                        }
                    }
                }
            }
            
            // Selected Day Events List
            if let selected = selectedDate {
                let selectedDayStart = calendar.startOfDay(for: selected)
                if let events = eventsByDate[selectedDayStart], !events.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(selected.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.secondary)
                        
                        ForEach(events, id: \.eventIdentifier) { event in
                            Button(action: {
                                // Launch Calendar app
                                if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
                                    NSWorkspace.shared.open(appURL)
                                }
                            }) {
                                HStack {
                                    Circle()
                                        .fill(Color(nsColor: event.calendar.color))
                                        .frame(width: 6, height: 6)
                                    
                                    Text(event.title)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                        .font(.system(size: 11))
                                    
                                    Spacer()
                                    
                                    if !event.isAllDay {
                                        Text(formatEventTime(event.startDate))
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                } else {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(selected.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.secondary)
                        Text("No events")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                }
            }
            
            Divider()
            
            // Feature Toolbar
            HStack {
                Button(action: {
                    referenceDate = calendar.date(byAdding: .month, value: -1, to: referenceDate) ?? referenceDate
                    selectedDate = nil // Reset selection on month change
                }) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Image(systemName: "power")
                }
                .buttonStyle(.plain)
                .help("Quit App")
                
                Spacer()
                
                Button(action: {
                    referenceDate = Date()
                    selectedDate = nil // Reset selection on Today click
                }) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(Color.primary, lineWidth: 1.5)
                            .frame(width: 20, height: 20)
                        
                        Text("\(calendar.component(.day, from: today))")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.primary)
                    }
                }
                .buttonStyle(.plain)
                .help("Go to Today")
                
                Spacer()
                
                Button(action: {
                    if let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
                        NSWorkspace.shared.open(appURL)
                    }
                }) {
                    Image(systemName: "calendar")
                }
                .buttonStyle(.plain)
                .help("Open Calendar")
                
                Spacer()
                
                Button(action: {
                    referenceDate = calendar.date(byAdding: .month, value: 1, to: referenceDate) ?? referenceDate
                    selectedDate = nil // Reset selection on month change
                }) {
                    Image(systemName: "chevron.right")
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(12)
        .frame(width: 220)
        .onAppear {
            requestCalendarAccess()
        }
        .onChange(of: referenceDate) {
            fetchEvents()
        }
    }
    
    // MARK: - Calendar Access & Fetching
    
    private func requestCalendarAccess() {
        // Check current status first to avoid repeated prompts
        let status = EKEventStore.authorizationStatus(for: .event)
        
        switch status {
        case .authorized, .fullAccess:
            self.isAuthorized = true
            self.fetchEvents()
            
        case .notDetermined:
            // Only request if not determined
            if #available(macOS 14.0, *) {
                eventStore.requestFullAccessToEvents { granted, error in
                    DispatchQueue.main.async {
                        self.isAuthorized = granted
                        if granted {
                            self.fetchEvents()
                        }
                    }
                }
            } else {
                eventStore.requestAccess(to: .event) { granted, error in
                    DispatchQueue.main.async {
                        self.isAuthorized = granted
                        if granted {
                            self.fetchEvents()
                        }
                    }
                }
            }
            
        default:
            // Denied or restricted
            self.isAuthorized = false
        }
    }
    
    private func fetchEvents() {
        guard isAuthorized else { return }
        
        let days = calendarGridDays
        guard let start = days.first, let end = days.last else { return }
        
        let startOfDay = calendar.startOfDay(for: start)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)) else { return }
        
        DispatchQueue.global(qos: .userInitiated).async {
            let predicate = self.eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
            let events = self.eventStore.events(matching: predicate)
            
            var newEventsByDate: [Date: [EKEvent]] = [:]
            
            for event in events {
                let eventStart = self.calendar.startOfDay(for: event.startDate)
                let eventEnd = self.calendar.startOfDay(for: event.endDate)
                
                var current = eventStart
                while current <= eventEnd {
                    if current >= startOfDay && current < endOfDay {
                        newEventsByDate[current, default: []].append(event)
                    }
                    guard let next = self.calendar.date(byAdding: .day, value: 1, to: current) else { break }
                    current = next
                }
            }
            
            // Sort events by start date
            for (key, value) in newEventsByDate {
                newEventsByDate[key] = value.sorted { $0.startDate < $1.startDate }
            }
            
            DispatchQueue.main.async {
                self.eventsByDate = newEventsByDate
            }
        }
    }
}
