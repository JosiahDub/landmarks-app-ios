import SwiftUI

struct LandmarkListView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store
        let displayedLandmarks = store.filteredLandmarks

        NavigationStack {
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
                            .tint(HeritageTheme.terracotta)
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
                                creatorsDirectory: store.creatorsDirectory
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Landmarks (\(displayedLandmarks.count))")
            .searchable(text: $bindableStore.filters.searchQuery, prompt: "Name, #, architect, style, address...")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        store.locateNearMe()
                    } label: {
                        Image(systemName: store.locationManager.userCoordinate != nil ? "location.fill" : "location")
                            .foregroundStyle(store.locationManager.userCoordinate != nil ? .blue : .primary)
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
                            .foregroundStyle(store.filters.activeFilterCount > 0 ? HeritageTheme.terracotta : .primary)
                    }
                    .accessibilityLabel("Filters")
                }
            }
        }
    }
}

private struct LandmarkRowView: View {
    let landmark: Landmark
    let distanceText: String?
    let creatorsDirectory: CreatorsDirectory

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CachedRemoteImage(url: landmark.primaryThumbnailURL) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
                    .overlay {
                        Image(systemName: landmark.isNatureLandmark ? "leaf.fill" : "building.columns")
                            .foregroundStyle(.secondary)
                    }
            }
            .frame(width: 74, height: 74)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("#\(landmark.displayRef)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(HeritageTheme.pinColor(for: landmark), in: Capsule())

                    if let year = landmark.year {
                        Text(String(year))
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if landmark.isNationalHistoricLandmark {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .accessibilityLabel("National Historic Landmark")
                    }

                    if landmark.hasPlaque {
                        Image(systemName: "scroll.fill")
                            .font(.caption2)
                            .foregroundStyle(HeritageTheme.forest)
                            .accessibilityLabel("Historical Plaque")
                    }

                    Spacer()

                    if let distanceText {
                        Text(distanceText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.blue)
                    }
                }

                Text(landmark.name)
                    .font(.subheadline.weight(.bold))
                    .fontDesign(.serif)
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
                        Label(display, systemImage: "person.fill")
                            .font(.caption2)
                            .foregroundStyle(HeritageTheme.architectPurple)
                            .lineLimit(1)
                    }

                    if let firstStyle = landmark.architectureStyles.first {
                        Text("• \(ArchitecturalStylesCatalog.info(for: firstStyle).name)")
                            .font(.caption2)
                            .foregroundStyle(HeritageTheme.amberDark)
                            .lineLimit(1)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
