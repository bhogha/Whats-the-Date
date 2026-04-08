import AppKit
import SwiftUI

class StatusBarController {
    private var statusItem: NSStatusItem
    private var popover: NSPopover

    init() {
        // Create the status item in the menu bar
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        // Setup the popover that shows your calendar
        popover = NSPopover()
        popover.contentSize = NSSize(width: 220, height: 350)
        popover.behavior = .transient // Closes when you click away
        popover.contentViewController = NSHostingController(rootView: ContentView())

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Calendar")
            button.title = getMenuBarTitleDateString()
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        
        // Listen for midnight to update the menu bar title automatically
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateDateTitle),
            name: .NSCalendarDayChanged,
            object: nil
        )
    }

    @objc func updateDateTitle() {
        statusItem.button?.title = getMenuBarTitleDateString()
    }

    @objc func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else if let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            // Bring app to front so it doesn't appear behind other windows
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

// Helper for formatted menu bar date title
fileprivate func getMenuBarTitleDateString() -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale.current
    formatter.dateFormat = "d MMMM EEEE"
    return formatter.string(from: Date())
}
