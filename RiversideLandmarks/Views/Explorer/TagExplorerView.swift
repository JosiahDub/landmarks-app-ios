import SwiftUI

struct TagExplorerView: View {
    enum ExplorerCategory: String, CaseIterable, Identifiable {
        case creators = "Creators"
        case styles = "Styles"
        case districts = "Districts"
        case eras = "Eras"
        case nature = "Trees & Nature"

        var id: String { rawValue }

        var systemImage: String {
            switch self {
            case .creators: return "person.2.fill"
            case .styles: return "building.columns.fill"
            case .districts: return "map.fill"
            case .eras: return "calendar"
            case .nature: return "leaf.fill"
            }
        }

        var tint: Color {
            switch self {
            case .creators: return HeritageTheme.architectPurple
            case .styles: return HeritageTheme.terracotta
            case .districts: return HeritageTheme.districtTeal
            case .eras: return HeritageTheme.amberDark
            case .nature: return HeritageTheme.forest
            }
        }
    }

    @Environment(LandmarksStore.self) private var store
    @State private var category: ExplorerCategory = .creators
    @State private var searchText: String = ""

    private var normalizedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    var body: some View {
        NavigationStack {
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
            .navigationTitle("Explore Riverside")
            .searchable(text: $searchText, prompt: "Filter \(category.rawValue.lowercased())...")
        }
    }

    // MARK: - Category Selector Bar

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ExplorerCategory.allCases) { item in
                    let isSelected = category == item
                    Button {
                        withAnimation(.snappy) {
                            category = item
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
                            isSelected ? item.tint : Color(.secondarySystemBackground),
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

    private func categoryTitle(for item: ExplorerCategory) -> String {
        switch item {
        case .creators: return "Creators (\(store.creatorSummaries.count))"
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
                CachedRemoteImage(url: item.info.portraitURL) {
                    Circle()
                        .fill(HeritageTheme.architectPurple.opacity(0.14))
                        .overlay {
                            Text(initials(for: item.info.displayName))
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(HeritageTheme.architectPurple)
                        }
                }
                .frame(width: 48, height: 48)
                .clipShape(Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.info.displayName)
                        .font(.subheadline.weight(.bold))
                        .fontDesign(.serif)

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
                    .foregroundStyle(HeritageTheme.architectPurple)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(HeritageTheme.architectPurple.opacity(0.12), in: Capsule())

                Button {
                    store.filterByCreator(item.info.displayName, jumpToMap: true)
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.title3)
                        .foregroundStyle(HeritageTheme.terracotta)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Filter map by \(item.info.displayName)")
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
                            .fontDesign(.serif)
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
                    .foregroundStyle(HeritageTheme.terracotta)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(HeritageTheme.terracotta.opacity(0.12), in: Capsule())

                Button {
                    store.filterByStyle(item.info.key, jumpToMap: true)
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.title3)
                        .foregroundStyle(HeritageTheme.terracotta)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Filter map by \(item.info.name)")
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
        return all.filter { $0.info.name.lowercased().contains(normalizedSearch) }
    }

    private var districtsList: some View {
        List(filteredDistricts) { item in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.info.name)
                        .font(.headline.weight(.bold))
                        .fontDesign(.serif)
                    Spacer()
                    BadgePill(
                        text: "\(item.count) landmark\(item.count == 1 ? "" : "s")",
                        foreground: HeritageTheme.districtTeal,
                        background: HeritageTheme.districtTeal.opacity(0.12)
                    )
                }

                Text(item.info.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Button {
                        store.filterByDistrict(item.info.name, jumpToMap: true)
                    } label: {
                        Label("Show on Map", systemImage: "map.fill")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(HeritageTheme.districtTeal)
                    .controlSize(.small)

                    if let wdURL = item.info.wikidataURL {
                        Link(destination: wdURL) {
                            Label("Wikidata", systemImage: "arrow.up.right.square")
                                .font(.caption.weight(.medium))
                        }
                    }
                }
            }
            .padding(.vertical, 4)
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
                            .fontDesign(.serif)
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
                            .fontDesign(.serif)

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
