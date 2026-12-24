import AppKit
import Foundation
import ServiceManagement
import SwiftUI

enum CalendarViewMode: String, CaseIterable, Identifiable {
    case month
    case year

    var id: String { rawValue }
}

struct ContentView: View {
    let dateMonitor: DateMonitor
    let calendarStore: CalendarStore
    let onPreferredSizeChange: (NSSize) -> Void

    @State private var viewMode: CalendarViewMode = .month
    @State private var referenceDate: Date = Date()
    @State private var selectedDate: Date? = nil
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled

    private var calendar: Calendar {
        dateMonitor.calendar
    }

    private var currentYear: Int {
        calendar.component(.year, from: referenceDate)
    }

    private var headerTitle: String {
        switch viewMode {
        case .month:
            let formatter = DateFormatter()
            formatter.locale = dateMonitor.currentLocale
            formatter.calendar = calendar
            formatter.setLocalizedDateFormatFromTemplate("MMMM y")
            return formatter.string(from: referenceDate).capitalized(with: dateMonitor.currentLocale)
        case .year:
            return String(currentYear)
        }
    }

    private var preferredPopoverSize: NSSize {
        switch viewMode {
        case .month:
            let hasSelection = selectedDate != nil
            return NSSize(width: 280, height: hasSelection ? 470 : 352)
        case .year:
            return NSSize(width: 684, height: 590)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            topBar

            switch viewMode {
            case .month:
                MonthCalendarView(
                    referenceDate: referenceDate,
                    today: dateMonitor.currentDate,
                    calendar: calendar,
                    locale: dateMonitor.currentLocale,
                    weekdaySymbols: dateMonitor.weekdaySymbols(veryShort: false),
                    calendarStore: calendarStore,
                    selectedDate: $selectedDate
                )
                .transition(.opacity.combined(with: .scale(scale: 0.98)))

            case .year:
                YearCalendarView(
                    year: currentYear,
                    dateMonitor: dateMonitor,
                    calendarStore: calendarStore,
                    onSelectMonth: { monthDate in
                        referenceDate = monthDate
                        selectedDate = nil
                        withAnimation(.snappy(duration: 0.22)) {
                            viewMode = .month
                        }
                    },
                    onSelectDay: { dayDate in
                        referenceDate = dayDate
                        selectedDate = dayDate
                        withAnimation(.snappy(duration: 0.22)) {
                            viewMode = .month
                        }
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }

            bottomToolbar
        }
        .padding(14)
        .frame(width: preferredPopoverSize.width)
        .onAppear {
            dateMonitor.refreshNow()
            calendarStore.requestAccessIfNeeded {
                reloadEvents()
            }
            onPreferredSizeChange(preferredPopoverSize)
        }
        .onChange(of: viewMode) {
            reloadEvents()
            onPreferredSizeChange(preferredPopoverSize)
        }
        .onChange(of: referenceDate) {
            reloadEvents()
        }
        .onChange(of: selectedDate) {
            onPreferredSizeChange(preferredPopoverSize)
        }
        .onChange(of: dateMonitor.todayStart) {
            reloadEvents()
        }
    }

    // MARK: - Top Navigation (Liquid Glass)

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    viewMode = (viewMode == .month) ? .year : .month
                }
            } label: {
                HStack(spacing: 4) {
                    Text(headerTitle)
                        .font(.system(size: viewMode == .year ? 18 : 15, weight: .semibold))
                        .contentTransition(.numericText())
                    Image(systemName: viewMode == .month ? "chevron.down" : "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(viewMode == .month ? "Show Year View" : "Show Month View")

            Spacer()

            AdaptiveGlassContainer(spacing: 4) {
                HStack(spacing: 2) {
                    modeButton(title: "Month", mode: .month)
                    modeButton(title: "Year", mode: .year)
                }
                .padding(2)
                .adaptiveGlassCapsule()
            }
        }
    }

    private func modeButton(title: LocalizedStringKey, mode: CalendarViewMode) -> some View {
        let isActive = viewMode == mode
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                viewMode = mode
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                .foregroundStyle(isActive ? .primary : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background {
                    if isActive {
                        Capsule()
                            .fill(Color.accentColor.opacity(0.22))
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Action Bar (Liquid Glass)

    private var bottomToolbar: some View {
        AdaptiveGlassContainer(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    Button {
                        stepPeriod(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 26, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help(viewMode == .month ? "Previous Month" : "Previous Year")

                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            referenceDate = dateMonitor.currentDate
                            selectedDate = nil
                        }
                    } label: {
                        Text("Today")
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                    }
                    .buttonStyle(.plain)
                    .help("Go to Today")

                    Button {
                        stepPeriod(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 26, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help(viewMode == .month ? "Next Month" : "Next Year")
                }
                .padding(.horizontal, 4)
                .adaptiveGlassCapsule()

                Spacer()

                HStack(spacing: 4) {
                    Button {
                        calendarStore.openCalendarApp(at: selectedDate ?? dateMonitor.currentDate)
                    } label: {
                        Image(systemName: "calendar")
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 26, height: 24)
                    }
                    .buttonStyle(.plain)
                    .help("Open Calendar")

                    Menu {
                        Toggle("Launch at Login", isOn: Binding(
                            get: { launchAtLogin },
                            set: { newValue in
                                setLaunchAtLogin(newValue)
                            }
                        ))

                        if calendarStore.accessState == .denied {
                            Button("Calendar Privacy Settings…") {
                                calendarStore.openSystemCalendarSettings()
                            }
                        }

                        Divider()

                        Button("Quit Whats the Date") {
                            NSApplication.shared.terminate(nil)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 26, height: 24)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 26, height: 24)
                    .help("More Options")
                }
                .padding(.horizontal, 4)
                .adaptiveGlassCapsule()
            }
        }
    }

    // MARK: - Helpers

    private func stepPeriod(by delta: Int) {
        let component: Calendar.Component = (viewMode == .month) ? .month : .year
        withAnimation(.snappy(duration: 0.2)) {
            if let next = calendar.date(byAdding: component, value: delta, to: referenceDate) {
                referenceDate = next
                selectedDate = nil
            }
        }
    }

    private func reloadEvents() {
        switch viewMode {
        case .month:
            calendarStore.loadEvents(forMonthContaining: referenceDate, calendar: calendar)
        case .year:
            calendarStore.loadEvents(forYear: currentYear, calendar: calendar)
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
