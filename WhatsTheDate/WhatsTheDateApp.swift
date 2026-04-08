import SwiftUI

@main
struct WhatsTheDateApp: App {
    var body: some Scene {
        MenuBarExtra {
            ContentView()
        } label: {
            // Explicitly providing the Image and Text ensures both are displayed
            Image(systemName: "calendar")
            Text(getMenuBarTitleDateString())
        }
        .menuBarExtraStyle(.window)
    }
}

// Helper for formatted menu bar date title
fileprivate func getMenuBarTitleDateString() -> String {
    let date = Date()
    let formatter = DateFormatter()
    formatter.locale = Locale.current
    
    // Format breakdown:
    // "d"    -> Day of month (e.g., 5)
    // "MMMM" -> Full month name (e.g., March)
    // "EEEE" -> Full weekday name (e.g., Thursday)
    formatter.dateFormat = "d MMMM EEEE"
    
    return formatter.string(from: date)
}

