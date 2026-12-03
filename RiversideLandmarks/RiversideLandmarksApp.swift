import SwiftUI

@main
struct RiversideLandmarksApp: App {
    @State private var store = LandmarksStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
