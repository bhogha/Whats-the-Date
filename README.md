# Whats the Date

A lightweight, native macOS menu bar calendar app designed with **SwiftUI** and **Liquid Glass** (macOS 26 Tahoe).

## Features

- **Always-accurate menu bar date:** Automatically refreshes at midnight, after sleep/wake, and on system clock, time zone, or locale changes.
- **Month view:** Clean ISO-8601 (Monday–Sunday) monthly calendar with today highlight, Calendar event indicators, and a quick schedule drawer for the selected day.
- **Year view (365/366 days):** All 12 months at a glance in a 3×4 grid with day-of-year progress, event indicators, hover tooltips, and click-to-jump into any month or day.
- **Native Liquid Glass UI (macOS 26+) with macOS 15 support:** Uses `GlassEffectContainer` and `.glassEffect()` on macOS 26 Tahoe, with an adaptive `.ultraThinMaterial` fallback on macOS 15 Sequoia.
- **EventKit integration:** Optionally reads macOS Calendar events locally (never leaves your device) and updates live when events change.
- **Launch at Login:** Optional toggle built on `SMAppService`.
- **Localized:** English and Turkish (`Localizable.xcstrings`), with locale-aware dates and weekday names.
- **App Sandbox & Privacy Manifest:** Ready for Mac App Store submission with zero tracking and zero data collection.

## Requirements

- macOS 15.0 or later (Sequoia / Tahoe)
- Xcode 26 or later

## Build & Run

1. Open `WhatsTheDate.xcodeproj` in Xcode.
2. Select the **WhatsTheDate** target → **Signing & Capabilities**.
3. Choose your Apple Developer Team (and adjust the Bundle Identifier if needed).
4. Press **⌘R** to build and run.

## Project Structure

- `WhatsTheDate/WhatsTheDateApp.swift` — Menu bar app entry point
- `WhatsTheDate/StatusBarController.swift` — `NSStatusItem`, `NSPopover`, and dynamic sizing
- `WhatsTheDate/DateMonitor.swift` — Midnight timer and system wake/clock/timezone/locale observers
- `WhatsTheDate/CalendarStore.swift` — Swift 6-safe `EventKit` reader for month and year views
- `WhatsTheDate/ContentView.swift` — Liquid Glass top/bottom controls and Month/Year mode switcher
- `WhatsTheDate/MonthCalendarView.swift` — Monthly calendar grid and selected day schedule
- `WhatsTheDate/YearCalendarView.swift` — 12-month yearly calendar grid (365/366 days)
- `WhatsTheDate/PrivacyInfo.xcprivacy` — Apple Privacy Manifest
- `WhatsTheDate/Localizable.xcstrings` — English & Turkish localization catalog

## Privacy

Whats the Date does not collect, store, or transmit any personal data. Calendar events are read strictly on-device via Apple's EventKit framework solely to display indicators and daily schedules inside the popover.

## License

MIT License — see [LICENSE](LICENSE).
