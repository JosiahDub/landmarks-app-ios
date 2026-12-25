import SwiftUI

struct ContentView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store

        TabView(selection: $bindableStore.selectedTab) {
            GuidesHomeView()
                .tabItem {
                    Label("Home", systemImage: "house")
                }
                .tag(AppTab.home)

            LandmarksMapScreen()
                .tabItem {
                    Label("Map", systemImage: "map")
                }
                .tag(AppTab.map)

            LandmarkListView()
                .tabItem {
                    Label("List", systemImage: "list.bullet")
                }
                .tag(AppTab.landmarks)

            SavedRouteView()
                .tabItem {
                    Label("Routes", systemImage: "signpost.right")
                }
                .tag(AppTab.saved)
        }
        .tint(HeritageTheme.orfOrange)
        .sheet(item: $bindableStore.detailLandmark) { landmark in
            LandmarkDetailView(landmark: landmark)
                .environment(store)
        }
        .sheet(item: $bindableStore.detailObject) { object in
            LandmarkObjectDetailView(object: object)
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.showingMissionInnCollectionSheet) {
            MissionInnObjectsSheetView()
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.showingFilterSheet) {
            FilterSheetView()
                .environment(store)
        }
        .sheet(isPresented: $bindableStore.showingAboutSheet) {
            ORFAboutView()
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
        .sheet(isPresented: Binding(
            get: { store.selectedDistrictName != nil && store.detailLandmark == nil },
            set: { if !$0 { store.selectedDistrictName = nil } }
        )) {
            if let district = store.selectedDistrictName {
                DistrictDetailView(districtName: district)
                    .environment(store)
            }
        }
    }
}
