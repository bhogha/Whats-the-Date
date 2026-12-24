import AppKit
import SwiftUI

@MainActor
final class StatusBarController: NSObject, NSWindowDelegate {
    private let statusItem: NSStatusItem
    private let panel: NSPanel
    private let dateMonitor: DateMonitor
    private let calendarStore: CalendarStore
    private var currentSize = NSSize(width: 316, height: 352)
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?

    override init() {
        let dateMonitor = DateMonitor()
        let calendarStore = CalendarStore()
        self.dateMonitor = dateMonitor
        self.calendarStore = calendarStore

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = statusItem

        let panel = FloatingCalendarPanel(
            contentRect: NSRect(origin: .zero, size: currentSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isMovableByWindowBackground = false
        self.panel = panel

        super.init()
        panel.delegate = self

        let rootView = ContentView(
            dateMonitor: dateMonitor,
            calendarStore: calendarStore,
            onPreferredSizeChange: { [weak self] size in
                self?.updatePanelSize(size)
            }
        )
        .background(PanelSurfaceBackground())
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        )

        let hostingController = NSHostingController(rootView: rootView)
        hostingController.sizingOptions = []
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentViewController = hostingController

        if let button = statusItem.button {
            let symbol = NSImage(
                systemSymbolName: "calendar",
                accessibilityDescription: String(localized: "Whats the Date")
            )
            symbol?.isTemplate = true
            button.image = symbol
            button.imagePosition = .imageLeading
            button.action = #selector(togglePanel(_:))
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

    deinit {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
        }
    }

    private func updateStatusItemTitle() {
        guard let button = statusItem.button else { return }
        button.title = " " + dateMonitor.menuBarTitle
    }

    /// Computes the panel frame with its top-right corner anchored to the status bar button's right edge.
    private func anchoredFrame(for size: NSSize) -> NSRect {
        let gap: CGFloat = 6
        var topRight = NSPoint(x: 0, y: 0)
        var screen = NSScreen.main

        if let button = statusItem.button, let buttonWindow = button.window {
            let buttonRectInWindow = button.convert(button.bounds, to: nil)
            let buttonRectOnScreen = buttonWindow.convertToScreen(buttonRectInWindow)
            topRight = NSPoint(x: buttonRectOnScreen.maxX, y: buttonRectOnScreen.minY - gap)
            screen = buttonWindow.screen ?? NSScreen.main
        }

        var origin = NSPoint(
            x: topRight.x - size.width,
            y: topRight.y - size.height
        )

        if let visibleFrame = screen?.visibleFrame {
            origin.x = max(visibleFrame.minX + 8, min(origin.x, visibleFrame.maxX - size.width - 8))
            origin.y = max(visibleFrame.minY + 8, origin.y)
        }

        return NSRect(origin: origin, size: size)
    }

    private func updatePanelSize(_ size: NSSize) {
        guard currentSize != size else { return }
        currentSize = size

        let targetFrame = anchoredFrame(for: size)
        panel.setFrame(targetFrame, display: true, animate: false)
    }

    @objc private func togglePanel(_ sender: Any?) {
        dateMonitor.refreshNow()

        if panel.isVisible {
            closePanel()
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        let frame = anchoredFrame(for: currentSize)
        panel.setFrame(frame, display: true)
        panel.alphaValue = 1
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        startMonitors()
    }

    private func closePanel() {
        stopMonitors()
        panel.orderOut(nil)
    }

    private func startMonitors() {
        stopMonitors()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.panel.isVisible else { return }
                let mouseLocation = NSEvent.mouseLocation
                if let button = self.statusItem.button, let buttonWindow = button.window {
                    let buttonScreenRect = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
                    if buttonScreenRect.contains(mouseLocation) {
                        return
                    }
                }
                if !self.panel.frame.contains(mouseLocation) {
                    self.closePanel()
                }
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                Task { @MainActor [weak self] in
                    self?.closePanel()
                }
                return nil
            }
            return event
        }
    }

    private func stopMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        if panel.isVisible {
            closePanel()
        }
    }
}

private final class FloatingCalendarPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private struct PanelSurfaceBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
