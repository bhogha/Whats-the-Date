import SwiftUI

@main
struct WhatsTheDateApp: App {
    @State private var statusBarController = StatusBarController()

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
