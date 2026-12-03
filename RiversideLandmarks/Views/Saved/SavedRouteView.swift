import SwiftUI
import MapKit

struct SavedRouteView: View {
    enum SavedTab: String, CaseIterable, Identifiable {
        case route = "Route"
        case favorites = "Favorites"
        case visited = "Visited"
        var id: String { rawValue }
    }

    @Environment(LandmarksStore.self) private var store
    @State private var selectedSegment: SavedTab = .route

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Collection", selection: $selectedSegment) {
                    Text("Route (\(store.routeLandmarks.count))").tag(SavedTab.route)
                    Text("Favorites (\(store.favoriteLandmarks.count))").tag(SavedTab.favorites)
                    Text("Visited (\(store.visitedLandmarks.count))").tag(SavedTab.visited)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                switch selectedSegment {
                case .route:
                    routeList
                case .favorites:
                    favoritesList
                case .visited:
                    visitedList
                }
            }
            .navigationTitle("Saved & Route")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if selectedSegment == .route && !store.routeLandmarks.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        EditButton()
                    }
                }
            }
        }
    }

    // MARK: - Custom Route

    @ViewBuilder
    private var routeList: some View {
        let stops = store.routeLandmarks
        if stops.isEmpty {
            ContentUnavailableView {
                Label("No Landmarks in Your Route", systemImage: "signpost.right")
            } description: {
                Text("Tap \"Add to Route\" on any landmark to build a custom walking or driving tour through Riverside.")
            } actions: {
                Button("Explore Landmarks") {
                    store.selectedTab = .map
                }
                .buttonStyle(.borderedProminent)
                .tint(HeritageTheme.orfOrange)
            }
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button {
                        openRouteInAppleMaps(stops)
                    } label: {
                        Label("Start Route in Maps", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(HeritageTheme.orfOrange)

                    Button("Clear", role: .destructive) {
                        withAnimation {
                            store.clearRoute()
                        }
                    }
                    .buttonStyle(.bordered)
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
                        store.removeFromRoute(at: offsets)
                    }
                    .onMove { source, destination in
                        store.moveRouteLandmarks(from: source, to: destination)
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

                    if let year = landmark.year {
                        Text(String(year))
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
