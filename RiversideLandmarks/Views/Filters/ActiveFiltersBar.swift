import SwiftUI

struct ActiveFiltersBar: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        if store.filters.activeFilterCount > 0 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.snappy) {
                            store.filters.reset()
                        }
                    } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(.label), in: Capsule())
                    }

                    if store.filters.yearMin != nil || store.filters.yearMax != nil {
                        let minText = store.filters.yearMin.map(String.init) ?? "1870"
                        let maxText = store.filters.yearMax.map(String.init) ?? "Present"
                        FilterChip(
                            label: "\(minText)–\(maxText)",
                            systemImage: "calendar",
                            tint: HeritageTheme.amberDark
                        ) {
                            store.clearYearFilter()
                        }
                    }

                    ForEach(store.filters.selectedArchitects, id: \.self) { creator in
                        FilterChip(
                            label: creator,
                            systemImage: "person.fill",
                            tint: HeritageTheme.architectPurple
                        ) {
                            store.removeCreatorFilter(creator)
                        }
                    }

                    ForEach(store.filters.selectedStyles, id: \.self) { styleKey in
                        let name = ArchitecturalStylesCatalog.info(for: styleKey).name
                        FilterChip(
                            label: name,
                            systemImage: "building.columns.fill",
                            tint: HeritageTheme.terracotta
                        ) {
                            store.removeStyleFilter(styleKey)
                        }
                    }

                    ForEach(store.filters.selectedDistricts, id: \.self) { district in
                        FilterChip(
                            label: district,
                            systemImage: "map.fill",
                            tint: HeritageTheme.districtTeal
                        ) {
                            store.removeDistrictFilter(district)
                        }
                    }

                    if store.filters.hasImageOnly {
                        FilterChip(
                            label: "Has Photo",
                            systemImage: "photo.fill",
                            tint: .blue
                        ) {
                            store.filters.hasImageOnly = false
                        }
                    }

                    if store.filters.openToPublicOnly {
                        FilterChip(
                            label: "Open to Public",
                            systemImage: "door.left.hand.open",
                            tint: HeritageTheme.forest
                        ) {
                            store.filters.openToPublicOnly = false
                        }
                    }

                    if store.filters.natureOnly {
                        FilterChip(
                            label: "Nature",
                            systemImage: "leaf.fill",
                            tint: HeritageTheme.forest
                        ) {
                            store.filters.natureOnly = false
                        }
                    }

                    if store.filters.hideVisited {
                        FilterChip(
                            label: "Hide Visited",
                            systemImage: "eye.slash.fill",
                            tint: HeritageTheme.orfOrange
                        ) {
                            store.filters.hideVisited = false
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
        }
    }
}

private struct FilterChip: View {
    let label: String
    let systemImage: String
    let tint: Color
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
                Text(label)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .opacity(0.75)
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(tint.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
