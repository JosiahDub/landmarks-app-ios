import SwiftUI

struct LandmarkListView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            VStack(spacing: 0) {
                Picker("View", selection: $bindableStore.browseSubTab) {
                    ForEach(BrowseSubTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                switch store.browseSubTab {
                case .list:
                    allLandmarksContent
                case .objects:
                    LandmarkObjectsListView()
                case .explore:
                    TagExplorerView()
                }
            }
            .navigationTitle("Riverside Landmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if store.browseSubTab == .list {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            store.locateNearMe()
                        } label: {
                            Image(systemName: store.locationManager.userCoordinate != nil ? "location.fill" : "location")
                                .foregroundStyle(store.locationManager.userCoordinate != nil ? HeritageTheme.orfOrange : .primary)
                        }
                        .accessibilityLabel("Sort by Near Me")
                    }

                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Menu {
                            Picker("Sort By", selection: $bindableStore.sortOption) {
                                ForEach(LandmarkSortOption.allCases) { option in
                                    Text(option.rawValue).tag(option)
                                }
                            }
                        } label: {
                            Image(systemName: "arrow.up.arrow.down.circle")
                        }
                        .accessibilityLabel("Sort Landmarks")

                        Button {
                            store.showingFilterSheet = true
                        } label: {
                            Image(systemName: store.filters.activeFilterCount > 0
                                  ? "line.3.horizontal.decrease.circle.fill"
                                  : "line.3.horizontal.decrease.circle")
                                .foregroundStyle(store.filters.activeFilterCount > 0 ? HeritageTheme.orfOrange : .primary)
                        }
                        .accessibilityLabel("Filters")
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var allLandmarksContent: some View {
        @Bindable var bindableStore = store
        let displayedLandmarks = store.filteredLandmarks

        VStack(spacing: 0) {
            ActiveFiltersBar()

            if displayedLandmarks.isEmpty {
                ContentUnavailableView {
                    Label("No Matching Landmarks", systemImage: "building.columns")
                } description: {
                    Text("Try adjusting your search query or clearing active filters.")
                } actions: {
                    if store.filters.isFiltering {
                        Button("Reset Filters") {
                            store.filters.reset()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HeritageTheme.orfOrange)
                    }
                }
            } else {
                List(displayedLandmarks) { landmark in
                    Button {
                        store.openDetail(for: landmark)
                    } label: {
                        LandmarkRowView(
                            landmark: landmark,
                            distanceText: store.formattedDistance(for: landmark),
                            isVisited: store.isVisited(landmark),
                            isFavorite: store.isFavorite(landmark),
                            creatorsDirectory: store.creatorsDirectory
                        )
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
                .refreshable {
                    await store.refreshFromGoogleSheets(force: true)
                }
            }
        }
        .searchable(text: $bindableStore.filters.searchQuery, prompt: "Name, #, architect, style, address...")
    }
}

private struct LandmarkRowView: View {
    let landmark: Landmark
    let distanceText: String?
    let isVisited: Bool
    let isFavorite: Bool
    let creatorsDirectory: CreatorsDirectory

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CachedRemoteImage(url: landmark.primaryThumbnailURL) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
                    .overlay {
                        Image(systemName: landmark.isNatureLandmark ? "leaf.fill" : "building.columns")
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(landmark.displayRef)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(HeritageTheme.orfOrange, in: RoundedRectangle(cornerRadius: 4))

                    if let year = landmark.year {
                        Text(String(year))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if isVisited {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.primary)
                    }

                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundStyle(HeritageTheme.orfOrange)
                    }

                    Spacer()

                    if let distanceText {
                        Text(distanceText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(HeritageTheme.orfOrange)
                    }
                }

                Text(landmark.name)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if let address = landmark.address, !address.isEmpty {
                    Text(address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    if let firstCreator = landmark.allCreators.first {
                        let display = creatorsDirectory.info(for: firstCreator).displayName
                        Text(display)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(HeritageTheme.orfOrange)
                            .lineLimit(1)
                    }

                    if let firstStyle = landmark.architectureStyles.first {
                        Text("• \(ArchitecturalStylesCatalog.info(for: firstStyle).name)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
