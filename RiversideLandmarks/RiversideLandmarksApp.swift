import SwiftUI
import UIKit

@main
struct RiversideLandmarksApp: App {
    @State private var store = LandmarksStore(deferredLoad: true)

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .task {
                    await store.loadDataIfNeeded()
                    // Silently pre-warm UIKit's text input mode controller after launch
                    // so the first keyboard tap doesn't stall initializing input modes.
                    try? await Task.sleep(for: .milliseconds(400))
                    _ = UITextInputMode.activeInputModes
                }
        }
    }
}
