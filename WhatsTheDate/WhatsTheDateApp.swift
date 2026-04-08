import SwiftUI
import Combine

@main
struct WhatsTheDateApp: App {
    // State variable to hold the current date string. 
    // Updating this triggers SwiftUI to refresh the menu bar label.
    @State private var menuBarTitle: String = getMenuBarTitleDateString()
    
    // A timer that fires every minute to ensure the date stays in sync
    // even if the system notification is delayed or missed.
    private let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some Scene {
        MenuBarExtra {
            ContentView()
        } label: {
            HStack {
                // Display the calendar icon and the dynamic date string
                Image(systemName: "calendar")
                Text(menuBarTitle)
            }
            // Listen for the system notification that the day has changed (midnight)
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                menuBarTitle = getMenuBarTitleDateString()
            }
            // Periodically check if the date string needs to be updated
            .onReceive(timer) { _ in
                let currentString = getMenuBarTitleDateString()
                if currentString != menuBarTitle {
                    menuBarTitle = currentString
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

// Helper for formatted menu bar date title
fileprivate func getMenuBarTitleDateString() -> String {
    let date = Date()
    let formatter = DateFormatter()
    formatter.locale = Locale.current
    
    // Format: "5 March Thursday"
    formatter.dateFormat = "d MMMM EEEE"
    
    return formatter.string(from: date)
}

