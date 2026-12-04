import SwiftUI

@main
struct MyFiltersApp: App {
    // State shared across views
    @State private var lutManager = LUTManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(lutManager)
        }
    }
}