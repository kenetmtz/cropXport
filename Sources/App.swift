import SwiftUI

@main
struct cropXportApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .commands {
            // Optional: Remove default "New Window" to keep it as a single-window utility.
            CommandGroup(replacing: .newItem) { }
        }
    }
}
