import SwiftUI

@main
struct RiversideLandmarksApp: App {
    @State private var store = LandmarksStore(deferredLoad: true)

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .task {
                    await store.loadDataIfNeeded()
                }
        }
    }
}
