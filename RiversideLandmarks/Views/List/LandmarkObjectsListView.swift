import SwiftUI

struct LandmarkObjectsListView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        @Bindable var bindableStore = store
        let displayedObjects = store.filteredLandmarkObjects

        VStack(spacing: 0) {
            filterChipBar

            if displayedObjects.isEmpty {
                ContentUnavailableView {
                    Label("No Matching Landmark Objects", systemImage: "sparkles")
                } description: {
                    Text("Try adjusting your search or selecting a different object filter.")
                } actions: {
                    if store.objectFilter != .all || !store.objectSearchQuery.isEmpty {
                        Button("Show All Objects") {
                            store.objectFilter = .all
                            store.objectSearchQuery = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HeritageTheme.objectTeal)
                    }
                }
            } else {
                List {
                    if let banner = sectionBannerText {
                        Section {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: sectionBannerIcon)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(sectionBannerColor)
                                    .padding(.top, 1)
                                Text(banner)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    Section {
                        ForEach(displayedObjects) { object in
                            Button {
                                store.openDetail(for: object)
                            } label: {
                                LandmarkObjectRowView(
                                    object: object,
                                    distanceText: store.formattedDistance(for: object)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("\(displayedObjects.count) City Landmark Object\(displayedObjects.count == 1 ? "" : "s")")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .listStyle(.plain)
                .refreshable {
                    await store.refreshFromGoogleSheets(force: true)
                }
            }
        }
        .searchable(text: $bindableStore.objectSearchQuery, prompt: "Name, CLO #, type, creator, location...")
    }

    private var filterChipBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LandmarkObjectFilter.allCases) { filter in
                    let isSelected = store.objectFilter == filter
                    let count = store.count(for: filter)
                    let activeColor = chipColor(for: filter)

                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            store.objectFilter = filter
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Text(filter.rawValue)
                                .font(.caption.weight(.semibold))
                            Text("\(count)")
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(
                                    isSelected ? Color.white.opacity(0.24) : Color(.tertiarySystemFill),
                                    in: Capsule()
                                )
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            isSelected ? activeColor : Color(.secondarySystemBackground),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color(.systemBackground))
    }

    private func chipColor(for filter: LandmarkObjectFilter) -> Color {
        switch filter {
        case .all, .outdoor, .missionInn:
            return HeritageTheme.objectTeal
        case .missing:
            return HeritageTheme.objectMissingAmber
        case .delisted:
            return HeritageTheme.objectDelistedGray
        }
    }

    private var sectionBannerText: String? {
        switch store.objectFilter {
        case .all:
            return nil
        case .outdoor:
            return "Streetscape, park, and civic landmark objects located across Riverside."
        case .missionInn:
            return "21 designated City Landmark Objects associated with the Mission Inn collection, including 3 whose current whereabouts are unknown."
        case .missing:
            return "These designated Mission Inn landmark objects are currently unaccounted for (location unknown)."
        case .delisted:
            return "Former City Landmark Object delisted in 1983. Its former Riverside site at Fairmount Park is shown for historical reference."
        }
    }

    private var sectionBannerIcon: String {
        switch store.objectFilter {
        case .missing: return "exclamationmark.triangle.fill"
        case .delisted: return "clock.arrow.circlepath"
        case .missionInn: return "building.columns.fill"
        default: return "map.fill"
        }
    }

    private var sectionBannerColor: Color {
        switch store.objectFilter {
        case .missing: return HeritageTheme.objectMissingAmber
        case .delisted: return HeritageTheme.objectDelistedGray
        default: return HeritageTheme.objectTeal
        }
    }
}

struct LandmarkObjectRowView: View {
    let object: LandmarkObject
    let distanceText: String?

    var body: some View {
        let badgeColor = HeritageTheme.objectBadgeColor(for: object)

        HStack(alignment: .top, spacing: 12) {
            thumbnailView(badgeColor: badgeColor)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(object.displayBadge)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(badgeColor, in: RoundedRectangle(cornerRadius: 4, style: .continuous))

                    if let year = object.year, !year.isEmpty {
                        Text(year)
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if object.status == .missing {
                        BadgePill(
                            text: "Unknown Location",
                            systemImage: "questionmark.circle.fill",
                            foreground: HeritageTheme.objectMissingAmber,
                            background: HeritageTheme.objectMissingAmber.opacity(0.14)
                        )
                    } else if object.status == .delisted {
                        BadgePill(
                            text: "Delisted",
                            systemImage: "clock.arrow.circlepath",
                            foreground: HeritageTheme.objectDelistedGray,
                            background: HeritageTheme.objectDelistedGray.opacity(0.14)
                        )
                    } else if object.isMissionInnCollection {
                        BadgePill(
                            text: "Mission Inn",
                            foreground: HeritageTheme.amberDark,
                            background: HeritageTheme.orfParchment
                        )
                    } else if object.isMultiLocation {
                        BadgePill(
                            text: object.coordinates.count > 1 ? "\(object.coordinates.count) Sites" : "Streetscape",
                            foreground: HeritageTheme.objectTeal,
                            background: HeritageTheme.objectTeal.opacity(0.12)
                        )
                    }

                    Spacer()

                    if let distanceText, object.status == .active {
                        Text(distanceText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(HeritageTheme.objectTeal)
                    }
                }

                Text(object.displayTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if let alt = object.alternateSubtitleName {
                    Text(alt)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    Image(systemName: locationIcon)
                        .font(.caption2)
                        .foregroundStyle(object.status == .active ? HeritageTheme.objectTeal : badgeColor)
                    Text(object.locationSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                if let objectType = object.objectType, !objectType.isEmpty {
                    HStack(spacing: 5) {
                        Text(objectType)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(HeritageTheme.objectTeal)
                        if let creator = object.creator, !creator.isEmpty {
                            Text("• \(creator)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func thumbnailView(badgeColor: Color) -> some View {
        if let urlStr = object.imageUrl, let url = URL(string: urlStr) {
            CachedRemoteImage(url: url) {
                iconPlaceholder(badgeColor: badgeColor)
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            iconPlaceholder(badgeColor: badgeColor)
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func iconPlaceholder(badgeColor: Color) -> some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(badgeColor.opacity(0.12))
            .overlay {
                Image(systemName: object.sfSymbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(badgeColor)
            }
    }

    private var locationIcon: String {
        switch object.status {
        case .missing: return "exclamationmark.triangle.fill"
        case .delisted: return "clock.arrow.circlepath"
        case .active: return object.isMissionInnCollection ? "building.columns.fill" : "mappin.and.ellipse"
        }
    }
}
