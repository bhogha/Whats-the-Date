import SwiftUI

@main
struct WhatsTheDateApp: App {
    // This maintains the reference to your controller so it doesn't get deleted from memory.
    // Using @State ensures SwiftUI manages the lifecycle of this object.
    @State private var statusBarController: StatusBarController?

    init() {
        // Since @State properties cannot be assigned directly in init() without the underscore,
        // we use the State(wrappedValue:) initializer to set up the controller.
        _statusBarController = State(wrappedValue: StatusBarController())
    }

    var body: some Scene {
        // Settings scene is a hidden scene that doesn't create a dock icon or main window,
        // which is ideal for apps that live primarily in the menu bar.
        Settings {
            EmptyView()
        }
    }
}

