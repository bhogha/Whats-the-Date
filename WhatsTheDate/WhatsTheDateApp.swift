import SwiftUI

@main
struct WhatsTheDateApp: App {
    @State private var statusBarController = StatusBarController()

    var body: some Scene {
        Settings {
            EmptyView()
        }
        .commands {
            // All options live in the panel's menu, so don't offer an empty Settings window.
            CommandGroup(replacing: .appSettings) {}
        }
    }
}
