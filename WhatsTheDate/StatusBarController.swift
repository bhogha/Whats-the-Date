import Cocoa
import SwiftUI

final class StatusBarController {
    private var statusItem: NSStatusItem
    private var popover: NSPopover
    private var eventMonitor: EventMonitor?

    init() {
        // Create the SwiftUI view that provides the contents
        let contentView = ContentView()

        // Create the popover and set the SwiftUI view as its content
        popover = NSPopover()
        popover.contentSize = NSSize(width: 300, height: 200)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: contentView)

        // Create the status item with variable length to show icon + title
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        setupStatusItem()
        setupEventMonitor()
    }

    private func setupStatusItem() {
        guard let button = statusItem.button else { return }

        // Set the calendar system image and title
        if #available(macOS 11.0, *) {
            let calendarImage = NSImage(systemSymbolName: "calendar", accessibilityDescription: "Calendar")
            button.image = calendarImage
        } else {
            // Fallback: use a basic calendar image if available or no image
            button.image = NSImage(named: NSImage.Name("NSCalendar"))
        }
        button.imagePosition = .imageLeft
        button.title = getMenuBarTitleDateString()
        button.font = NSFont.systemFont(ofSize: NSFont.systemFontSize)

        // Assign action and target for left click
        button.target = self
        button.action = #selector(statusItemLeftClicked)

        // Add right-click menu event handling via tracking area and monitoring
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func getMenuBarTitleDateString() -> String {
        let date = Date()
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = "d MMMM EEEE"
        return formatter.string(from: date)
    }

    private func setupEventMonitor() {
        eventMonitor = EventMonitor(mask: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self else { return }
            if let button = self.statusItem.button, let window = button.window {
                _ = window.convertPoint(toScreen: button.convert(event.locationInWindow, to: nil))
                let buttonFrame = button.frame
                let mouseInButton = buttonFrame.contains(button.convert(event.locationInWindow, from: nil))

                if mouseInButton {
                    switch event.type {
                    case .rightMouseDown:
                        self.showMenu()
                        self.popover.close()
                    case .leftMouseDown:
                        self.togglePopover(sender: button)
                    default:
                        break
                    }
                }
            }
        }
        eventMonitor?.start()
    }

    @objc private func statusItemLeftClicked() {
        // This method will be called on left click because of button.action
        togglePopover(sender: statusItem.button)
    }

    private func togglePopover(sender: NSStatusBarButton?) {
        guard let button = sender else { return }
        if popover.isShown {
            popover.close()
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.becomeKey()
        }
    }

    private func showMenu() {
        let menu = NSMenu()

        let quitItem = NSMenuItem(title: "Çıkış", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - EventMonitor class for event tracking

final class EventMonitor {
    private var monitor: Any?
    private let mask: NSEvent.EventTypeMask
    private let handler: (NSEvent) -> Void

    init(mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> Void) {
        self.mask = mask
        self.handler = handler
    }

    deinit {
        stop()
    }

    func start() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler)
    }

    func stop() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
