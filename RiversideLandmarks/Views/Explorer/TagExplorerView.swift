import SwiftUI

struct TagExplorerView: View {
    @Environment(LandmarksStore.self) private var store
    @State private var searchText: String = ""

    private var category: ExplorerCategory {
        store.explorerCategory
    }

    private var normalizedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var body: some View {
        VStack(spacing: 0) {
            categoryBar
            Divider()

            switch category {
            case .creators:
                creatorsList
            case .styles:
                stylesList
            case .districts:
                districtsList
            case .eras:
                erasList
            case .nature:
                natureList
            }
        }
        .searchable(text: $searchText, prompt: "Filter \(category.rawValue.lowercased())...")
    }

    // MARK: - Category Selector Bar

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ExplorerCategory.allCases) { item in
                    let isSelected = category == item
                    Button {
                        withAnimation(.snappy) {
                            store.explorerCategory = item
                            searchText = ""
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: item.systemImage)
                                .font(.caption.weight(.semibold))
                            Text(categoryTitle(for: item))
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? tint(for: item) : Color(.secondarySystemBackground),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private func tint(for item: ExplorerCategory) -> Color {
        switch item {
        case .creators: return HeritageTheme.exploreArchitect
        case .styles: return HeritageTheme.exploreStyle
        case .districts: return HeritageTheme.orfOrange
        case .eras: return HeritageTheme.exploreEra
        case .nature: return HeritageTheme.forest
        }
    }

    private func categoryTitle(for item: ExplorerCategory) -> String {
        switch item {
        case .creators: return "Architects (\(store.creatorSummaries.count))"
        case .styles: return "Styles (\(store.styleSummaries.count))"
        case .districts: return "Districts (\(store.districtSummaries.count))"
        case .eras: return "Eras"
        case .nature: return "Nature (\(store.natureLandmarks.count))"
        }
    }

    // MARK: - Creators Tab

    private var filteredCreators: [CreatorSummary] {
        let all = store.creatorSummaries
        guard !normalizedSearch.isEmpty else { return all }
        return all.filter { item in
            item.info.displayName.lowercased().contains(normalizedSearch)
                || (item.info.bio?.lowercased().contains(normalizedSearch) ?? false)
                || item.roles.contains { $0.lowercased().contains(normalizedSearch) }
        }
    }

    private var creatorsList: some View {
        List(filteredCreators) { item in
            HStack(spacing: 12) {
                Group {
                    if let assetName = item.info.portraitAssetName {
                        Image(assetName)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Circle()
                            .fill(HeritageTheme.orfParchment)
                            .overlay {
                                Text(initials(for: item.info.displayName))
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(HeritageTheme.exploreStyle)
                            }
                    }
                }
                .frame(width: 48, height: 48)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.info.displayName)
                        .font(.subheadline.weight(.bold))

                    HStack(spacing: 6) {
                        Text(item.roles.joined(separator: " • "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let years = item.info.years, !years.isEmpty {
                            Text("(\(years))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                }

                Spacer()

                Text("\(item.count)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(HeritageTheme.exploreStyle)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(HeritageTheme.orfParchment, in: Capsule())

                Button {
                    store.filterByCreator(item.info.displayName, jumpToMap: true)
                } label: {
                    Image(systemName: "map.circle.fill")
                        .font(.title3)
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show \(item.info.displayName) on Map")
            }
            .contentShape(Rectangle())
            .onTapGesture {
                store.selectedCreatorName = item.info.displayName
            }
        }
        .listStyle(.plain)
    }

    // MARK: - Styles Tab

    private var filteredStyles: [StyleSummary] {
        let all = store.styleSummaries
        guard !normalizedSearch.isEmpty else { return all }
        return all.filter { item in
            item.info.name.lowercased().contains(normalizedSearch)
                || item.info.era.lowercased().contains(normalizedSearch)
                || item.info.characteristics.contains { $0.lowercased().contains(normalizedSearch) }
        }
    }

    private var stylesList: some View {
        List(filteredStyles) { item in
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(item.info.name)
                            .font(.subheadline.weight(.bold))
                        Text(item.info.era)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }

                    if !item.info.characteristics.isEmpty {
                        Text(item.info.characteristics.prefix(2).joined(separator: " • "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer()

                Text("\(item.count)")
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(HeritageTheme.exploreStyle)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(HeritageTheme.orfParchment, in: Capsule())

                Button {
                    store.filterByStyle(item.info.key, jumpToMap: true)
                } label: {
                    Image(systemName: "map.circle.fill")
                        .font(.title3)
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show \(item.info.name) on Map")
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
            .onTapGesture {
                store.selectedStyleKey = item.info.key
            }
        }
        .listStyle(.plain)
    }

    // MARK: - Districts Tab

    private var filteredDistricts: [DistrictSummary] {
        let all = store.districtSummaries
        guard !normalizedSearch.isEmpty else { return all }
        return all.filter {
            $0.info.name.lowercased().contains(normalizedSearch)
                || $0.info.description.lowercased().contains(normalizedSearch)
        }
    }

    private var districtsList: some View {
        List(filteredDistricts) { item in
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.info.name)
                        .font(.subheadline.weight(.bold))

                    if let summaryLine = item.info.summaryLine, !summaryLine.isEmpty {
                        Text(summaryLine)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Text(item.info.narrativeBody)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 8) {
                    Text("\(item.count)")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(HeritageTheme.exploreStyle)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(HeritageTheme.orfParchment, in: Capsule())

                    Button {
                        store.filterByDistrict(item.info.name, jumpToMap: true)
                    } label: {
                        Image(systemName: "map.circle.fill")
                            .font(.title3)
                            .foregroundStyle(HeritageTheme.orfOrange)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Show \(item.info.name) on Map")
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
            .onTapGesture {
                store.selectedDistrictName = item.info.name
            }
        }
        .listStyle(.plain)
    }

    // MARK: - Eras Tab

    private var erasList: some View {
        List(store.eraSummaries) { item in
            Button {
                store.filterByEra(item.era, jumpToMap: true)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(item.era.label)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                        Spacer()
                        BadgePill(text: "\(item.count)")
                    }
                    Text(item.era.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
        .listStyle(.plain)
    }

    // MARK: - Trees & Nature Tab

    private var filteredNature: [Landmark] {
        let all = store.natureLandmarks
        guard !normalizedSearch.isEmpty else { return all }
        return all.filter { lm in
            lm.name.lowercased().contains(normalizedSearch)
                || (lm.allTags["species"]?.lowercased().contains(normalizedSearch) ?? false)
        }
    }

    private var natureList: some View {
        List(filteredNature) { landmark in
            Button {
                store.openDetail(for: landmark)
            } label: {
                HStack(spacing: 12) {
                    CachedRemoteImage(url: landmark.primaryThumbnailURL) {
                        RoundedRectangle(cornerRadius: 10)
                            .fill(HeritageTheme.forest.opacity(0.14))
                            .overlay {
                                Image(systemName: "leaf.fill")
                                    .foregroundStyle(HeritageTheme.forest)
                            }
                    }
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            BadgePill(
                                text: "#\(landmark.displayRef)",
                                foreground: HeritageTheme.forest,
                                background: HeritageTheme.forest.opacity(0.14)
                            )
                            if let year = landmark.year {
                                Text(String(year))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Text(landmark.name)
                            .font(.subheadline.weight(.bold))

                        if let species = landmark.allTags["species"] ?? landmark.natural {
                            Text(species)
                                .font(.caption)
                                .italic()
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .buttonStyle(.plain)
        }
        .listStyle(.plain)
    }

    private func initials(for name: String) -> String {
        let parts = name.split(separator: " ")
        let first = parts.first?.first.map(String.init) ?? ""
        let last = parts.count > 1 ? (parts.last?.first.map(String.init) ?? "") : ""
        return (first + last).uppercased()
    }
}
