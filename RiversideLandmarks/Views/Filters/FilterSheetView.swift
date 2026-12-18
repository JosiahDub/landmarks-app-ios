import SwiftUI

struct FilterSheetView: View {
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let minPossibleYear = 1870
    private let maxPossibleYear = 1985

    private let yearPresets: [(label: String, min: Int?, max: Int?)] = [
        ("All Years", nil, nil),
        ("1870–1900", 1870, 1900),
        ("1890–1920", 1890, 1920),
        ("1900–1930", 1900, 1930),
        ("1930–1985", 1930, 1985),
    ]

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            Form {
                // Map Category Section
                Section {
                    Picker("Show on Map", selection: $bindableStore.mapContentFilter) {
                        ForEach(MapContentFilter.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Label("Map Categories", systemImage: "square.stack.3d.up")
                } footer: {
                    Text("City Landmark Objects (CLO) appear in teal on the map. In Objects Only mode, Mission Inn's 21 objects group into a single collection pin.")
                }

                // Year Built Timeline Section
                Section {
                    WrappingHStack(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(yearPresets, id: \.label) { preset in
                            let isActive = store.filters.yearMin == preset.min && store.filters.yearMax == preset.max
                            Button {
                                store.filters.yearMin = preset.min
                                store.filters.yearMax = preset.max
                            } label: {
                                Text(preset.label)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(isActive ? .white : .primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        isActive ? HeritageTheme.terracotta : Color(.tertiarySystemFill),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("From Year")
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { store.filters.yearMin ?? minPossibleYear },
                                    set: { newValue in
                                        let upper = store.filters.yearMax ?? maxPossibleYear
                                        store.filters.yearMin = min(newValue, upper)
                                        if store.filters.yearMax == nil {
                                            store.filters.yearMax = maxPossibleYear
                                        }
                                    }
                                ),
                                in: minPossibleYear...maxPossibleYear
                            ) {
                                Text(store.filters.yearMin.map(String.init) ?? "\(minPossibleYear)")
                                    .font(.subheadline.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(HeritageTheme.amberDark)
                            }
                            .fixedSize()
                        }

                        HStack {
                            Text("To Year")
                            Spacer()
                            Stepper(
                                value: Binding(
                                    get: { store.filters.yearMax ?? maxPossibleYear },
                                    set: { newValue in
                                        let lower = store.filters.yearMin ?? minPossibleYear
                                        store.filters.yearMax = max(newValue, lower)
                                        if store.filters.yearMin == nil {
                                            store.filters.yearMin = minPossibleYear
                                        }
                                    }
                                ),
                                in: minPossibleYear...maxPossibleYear
                            ) {
                                Text(store.filters.yearMax.map(String.init) ?? "\(maxPossibleYear)")
                                    .font(.subheadline.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(HeritageTheme.amberDark)
                            }
                            .fixedSize()
                        }

                        if store.filters.yearMin != nil || store.filters.yearMax != nil {
                            Button("Clear Year Range", role: .destructive) {
                                store.clearYearFilter()
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }
                } header: {
                    Label("Year Built Timeline", systemImage: "calendar")
                } footer: {
                    Text("Showing \(store.filteredLandmarks.count) of \(store.allLandmarks.count) landmarks.")
                }

                // Quick Toggles
                Section("Quick Filters") {
                    Toggle(isOn: $bindableStore.filters.hasImageOnly) {
                        Label("Has Photo Only", systemImage: "photo")
                    }
                    .tint(HeritageTheme.terracotta)

                    Toggle(isOn: $bindableStore.filters.openToPublicOnly) {
                        Label("Open to the Public", systemImage: "door.left.hand.open")
                    }
                    .tint(HeritageTheme.forest)

                    Toggle(isOn: $bindableStore.filters.hideVisited) {
                        HStack(spacing: 6) {
                            Label("Hide Visited Landmarks", systemImage: "eye.slash")
                            if !store.visitedIds.isEmpty {
                                Text("(\(store.visitedIds.count))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(HeritageTheme.orfOrange)
                }

                // Active Tag Filters
                if !store.filters.selectedArchitects.isEmpty {
                    Section("Selected Creators") {
                        ForEach(store.filters.selectedArchitects, id: \.self) { creator in
                            HStack {
                                Label(creator, systemImage: "person.fill")
                                    .foregroundStyle(HeritageTheme.architectPurple)
                                Spacer()
                                Button {
                                    store.removeCreatorFilter(creator)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !store.filters.selectedStyles.isEmpty {
                    Section("Selected Architectural Styles") {
                        ForEach(store.filters.selectedStyles, id: \.self) { key in
                            HStack {
                                Label(ArchitecturalStylesCatalog.info(for: key).name, systemImage: "building.columns")
                                    .foregroundStyle(HeritageTheme.terracotta)
                                Spacer()
                                Button {
                                    store.removeStyleFilter(key)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !store.filters.selectedDistricts.isEmpty {
                    Section("Selected Historic Districts") {
                        ForEach(store.filters.selectedDistricts, id: \.self) { district in
                            HStack {
                                Label(district, systemImage: "map")
                                    .foregroundStyle(HeritageTheme.districtTeal)
                                Spacer()
                                Button {
                                    store.removeDistrictFilter(district)
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Jump to Explorer for adding Creators/Styles/Districts
                Section {
                    Button {
                        dismiss()
                        store.openExplore(category: .creators)
                    } label: {
                        Label("Browse All Creators, Styles & Districts", systemImage: "safari.fill")
                            .foregroundStyle(HeritageTheme.terracotta)
                    }
                }

                if store.filters.isFiltering {
                    Section {
                        Button("Reset All Filters", role: .destructive) {
                            store.filters.reset()
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            }
            .navigationTitle("Filters & Timeline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}
