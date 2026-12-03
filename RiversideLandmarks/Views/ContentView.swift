import SwiftUI

struct ContentView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store

        TabView(selection: $bindableStore.selectedTab) {
            LandmarksMapScreen()
                .tabItem {
                    Label("Map", systemImage: "map.fill")
                }
                .tag(AppTab.map)

            LandmarkListView()
                .tabItem {
                    Label("Landmarks", systemImage: "list.bullet.rectangle.portrait")
                }
                .tag(AppTab.list)

            TagExplorerView()
                .tabItem {
                    Label("Explore", systemImage: "safari.fill")
                }
                .tag(AppTab.explore)
        }
        .tint(HeritageTheme.terracotta)
        .sheet(item: $bindableStore.detailLandmark) { landmark in
            LandmarkDetailView(landmark: landmark)
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.showingFilterSheet) {
            FilterSheetView()
                .environment(store)
        }
        .sheet(isPresented: Binding(
            get: { store.selectedCreatorName != nil && store.detailLandmark == nil },
            set: { if !$0 { store.selectedCreatorName = nil } }
        )) {
            if let name = store.selectedCreatorName {
                CreatorDetailView(creatorName: name)
                    .environment(store)
            }
        }
        .sheet(isPresented: Binding(
            get: { store.selectedStyleKey != nil && store.detailLandmark == nil },
            set: { if !$0 { store.selectedStyleKey = nil } }
        )) {
            if let key = store.selectedStyleKey {
                StyleDetailView(styleKey: key)
                    .environment(store)
            }
        }
    }
}
