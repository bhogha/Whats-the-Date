import AppKit
import SwiftUI

@MainActor
final class StatusBarController {
    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private let dateMonitor: DateMonitor
    private let calendarStore: CalendarStore

    init() {
        let dateMonitor = DateMonitor()
        let calendarStore = CalendarStore()
        self.dateMonitor = dateMonitor
        self.calendarStore = calendarStore

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = statusItem

        let popover = NSPopover()
        popover.contentSize = NSSize(width: 280, height: 390)
        popover.behavior = .transient
        popover.animates = true
        self.popover = popover

        let rootView = ContentView(
            dateMonitor: dateMonitor,
            calendarStore: calendarStore,
            onPreferredSizeChange: { [weak self] size in
                self?.updatePopoverSize(size)
            }
        )
        popover.contentViewController = NSHostingController(rootView: rootView)

        if let button = statusItem.button {
            let symbol = NSImage(systemSymbolName: "calendar", accessibilityDescription: String(localized: "Whats the Date"))
            symbol?.isTemplate = true
            button.image = symbol
            button.imagePosition = .imageLeading
            button.action = #selector(togglePopover(_:))
            button.target = self
        }

        dateMonitor.onDateTitleChange = { [weak self] in
            self?.updateStatusItemTitle()
        }

        dateMonitor.onDayChange = { [weak self] in
            guard let self else { return }
            self.updateStatusItemTitle()
            self.calendarStore.loadEvents(
                forMonthContaining: self.dateMonitor.currentDate,
                calendar: self.dateMonitor.calendar
            )
        }

        updateStatusItemTitle()
    }

    private func updateStatusItemTitle() {
        guard let button = statusItem.button else { return }
        button.title = " " + dateMonitor.menuBarTitle
    }

    private func updatePopoverSize(_ size: NSSize) {
        guard popover.contentSize != size else { return }
        popover.contentSize = size
    }

    @objc private func togglePopover(_ sender: Any?) {
        dateMonitor.refreshNow()

        if popover.isShown {
            popover.performClose(sender)
        } else if let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
