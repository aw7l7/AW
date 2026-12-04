import SwiftUI

@main
struct MyFiltersApp: App {
    // State shared across views
    @StateObject private var filterManager = FilterManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(filterManager)
        }
    }
}
