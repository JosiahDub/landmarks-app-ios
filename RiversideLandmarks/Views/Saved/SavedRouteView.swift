import SwiftUI
import MapKit

struct SavedRouteView: View {
    enum RoutesTab: String, CaseIterable, Identifiable {
        case recommended = "Recommended"
        case myRoutes = "My Routes"
        case favorites = "Favorites"
        case visited = "Visited"
        var id: String { rawValue }
    }

    @Environment(LandmarksStore.self) private var store
    @State private var selectedSegment: RoutesTab = .recommended
    @State private var showingNewRouteAlert = false
    @State private var newRouteName = ""
    @State private var renamingRoute: CustomRoute?
    @State private var renameText = ""

    var body: some View {
        let activeRoute = store.activeCustomRoute
        let activeStops = store.landmarks(inRoute: activeRoute)

        NavigationStack {
            VStack(spacing: 0) {
                Picker("Collection", selection: $selectedSegment) {
                    ForEach(RoutesTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                switch selectedSegment {
                case .recommended:
                    recommendedList
                case .myRoutes:
                    myRoutesList(activeRoute: activeRoute, stops: activeStops)
                case .favorites:
                    favoritesList
                case .visited:
                    visitedList
                }
            }
            .navigationTitle("Routes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if selectedSegment == .myRoutes && !activeStops.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        EditButton()
                    }
                }
            }
            .alert("New Custom Route", isPresented: $showingNewRouteAlert) {
                TextField("Route name", text: $newRouteName)
                Button("Create") {
                    withAnimation(.snappy) {
                        _ = store.createCustomRoute(name: newRouteName)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enter a name for your custom route.")
            }
            .alert("Rename Route", isPresented: Binding(
                get: { renamingRoute != nil },
                set: { if !$0 { renamingRoute = nil } }
            )) {
                TextField("Route name", text: $renameText)
                Button("Save") {
                    if let route = renamingRoute {
                        store.renameCustomRoute(id: route.id, to: renameText)
                    }
                    renamingRoute = nil
                }
                Button("Cancel", role: .cancel) {
                    renamingRoute = nil
                }
            }
        }
    }

    // MARK: - Recommended (ORF Curated Tours — Placeholder)

    private var recommendedList: some View {
        ContentUnavailableView {
            Label("Recommended Tours", systemImage: "map")
        } description: {
            Text("Placeholder — curated Old Riverside Foundation routes coming soon.")
        } actions: {
            Button("Explore Map") {
                store.selectedTab = .map
            }
            .buttonStyle(.borderedProminent)
            .tint(HeritageTheme.orfOrange)
        }
    }

    // MARK: - Custom Routes

    @ViewBuilder
    private func myRoutesList(activeRoute: CustomRoute, stops: [Landmark]) -> some View {
        VStack(spacing: 0) {
            // Custom route selector bar + New Route button
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.customRoutes) { route in
                        let isSelected = route.id == activeRoute.id
                        Button {
                            withAnimation(.snappy) {
                                store.selectedCustomRouteId = route.id
                            }
                        } label: {
                            Text(route.name)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    isSelected ? HeritageTheme.orfOrange : Color(.secondarySystemBackground),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                renameText = route.name
                                renamingRoute = route
                            } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            if store.customRoutes.count > 1 {
                                Button(role: .destructive) {
                                    store.deleteCustomRoute(id: route.id)
                                } label: {
                                    Label("Delete Route", systemImage: "trash")
                                }
                            }
                        }
                    }

                    Button {
                        newRouteName = ""
                        showingNewRouteAlert = true
                    } label: {
                        Label("New Route", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HeritageTheme.orfOrange)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(HeritageTheme.orfParchment, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }

            Divider()

            if stops.isEmpty {
                ContentUnavailableView {
                    Label("No Landmarks in \"\(activeRoute.name)\"", systemImage: "signpost.right")
                } description: {
                    Text("Tap \"Add to Route\" on any landmark to build a custom walking or driving tour through Riverside.")
                } actions: {
                    HStack(spacing: 12) {
                        Button("Explore Landmarks") {
                            store.selectedTab = .map
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HeritageTheme.orfOrange)

                        if store.customRoutes.count > 1 {
                            Button("Delete Route", role: .destructive) {
                                store.deleteCustomRoute(id: activeRoute.id)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        openRouteInAppleMaps(stops)
                    } label: {
                        Label("Get Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(HeritageTheme.orfOrange)

                    Menu {
                        Button {
                            renameText = activeRoute.name
                            renamingRoute = activeRoute
                        } label: {
                            Label("Rename Route", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            withAnimation {
                                store.clearRoute(routeId: activeRoute.id)
                            }
                        } label: {
                            Label("Clear Stops", systemImage: "xmark.circle")
                        }
                        if store.customRoutes.count > 1 {
                            Button(role: .destructive) {
                                store.deleteCustomRoute(id: activeRoute.id)
                            } label: {
                                Label("Delete Route", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title3)
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(HeritageTheme.orfParchment)

                List {
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, landmark in
                        Button {
                            store.openDetail(for: landmark)
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(HeritageTheme.orfOrange, in: Circle())

                                savedRowContent(landmark)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        store.removeFromRoute(routeId: activeRoute.id, at: offsets)
                    }
                    .onMove { source, destination in
                        store.moveRouteLandmarks(routeId: activeRoute.id, from: source, to: destination)
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private func openRouteInAppleMaps(_ stops: [Landmark]) {
        let items: [MKMapItem] = stops.map { lm in
            let item = MKMapItem(placemark: MKPlacemark(coordinate: lm.coordinate))
            item.name = lm.name
            return item
        }
        guard !items.isEmpty else { return }
        MKMapItem.openMaps(with: items, launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    // MARK: - Favorites

    @ViewBuilder
    private var favoritesList: some View {
        let items = store.favoriteLandmarks
        if items.isEmpty {
            ContentUnavailableView {
                Label("No Favorites Yet", systemImage: "heart")
            } description: {
                Text("Tap the heart icon on any landmark to save it here.")
            }
        } else {
            List {
                ForEach(items) { landmark in
                    Button {
                        store.openDetail(for: landmark)
                    } label: {
                        savedRowContent(landmark)
                    }
                    .buttonStyle(.plain)
                    .swipeActions {
                        Button(role: .destructive) {
                            store.toggleFavorite(landmark)
                        } label: {
                            Label("Unfavorite", systemImage: "heart.slash")
                        }
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    // MARK: - Visited

    @ViewBuilder
    private var visitedList: some View {
        let items = store.visitedLandmarks
        let total = max(1, store.allLandmarks.count)

        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(items.count) of \(store.allLandmarks.count) Landmarks Visited")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(Int((Double(items.count) / Double(total) * 100).rounded()))%")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
                ProgressView(value: Double(items.count), total: Double(total))
                    .tint(HeritageTheme.orfOrange)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(HeritageTheme.orfParchment)

            if items.isEmpty {
                ContentUnavailableView {
                    Label("No Visited Landmarks Yet", systemImage: "checkmark.circle")
                } description: {
                    Text("Mark landmarks as Visited as you explore historic Riverside.")
                }
            } else {
                List {
                    ForEach(items) { landmark in
                        Button {
                            store.openDetail(for: landmark)
                        } label: {
                            savedRowContent(landmark)
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button(role: .destructive) {
                                store.toggleVisited(landmark)
                            } label: {
                                Label("Unmark", systemImage: "xmark.circle")
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private func savedRowContent(_ landmark: Landmark) -> some View {
        HStack(spacing: 12) {
            CachedRemoteImage(url: landmark.primaryThumbnailURL) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.secondarySystemBackground))
                    .overlay {
                        Image(systemName: "building.columns")
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("#\(landmark.displayRef)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(HeritageTheme.orfOrange, in: RoundedRectangle(cornerRadius: 4))

                    if let yearText = landmark.displayYearText {
                        Text(yearText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if store.isVisited(landmark) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.primary)
                    }
                }

                Text(landmark.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if let address = landmark.address, !address.isEmpty {
                    Text(address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}
