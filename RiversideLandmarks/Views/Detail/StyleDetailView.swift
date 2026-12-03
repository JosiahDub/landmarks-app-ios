import SwiftUI

struct StyleDetailView: View {
    let styleKey: String
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var info: ArchitectureStyleInfo {
        ArchitecturalStylesCatalog.info(for: styleKey)
    }

    private var matchingLandmarks: [Landmark] {
        store.landmarks(forStyle: styleKey)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            BadgePill(
                                text: info.era,
                                systemImage: "calendar",
                                foreground: HeritageTheme.amberDark,
                                background: HeritageTheme.amberTint
                            )
                            BadgePill(
                                text: "\(matchingLandmarks.count) in Riverside",
                                foreground: HeritageTheme.terracotta,
                                background: HeritageTheme.terracotta.opacity(0.12)
                            )
                        }

                        Text(info.name)
                            .font(.title2.weight(.bold))
                            .fontDesign(.serif)

                        Text(info.description)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        store.filterByStyle(info.key, jumpToMap: true)
                        dismiss()
                    } label: {
                        Label("Show \(matchingLandmarks.count) on Map", systemImage: "map.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(HeritageTheme.terracotta)

                    if !info.characteristics.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Key Architectural Characteristics")
                                .font(.caption.weight(.bold))
                                .textCase(.uppercase)
                                .foregroundStyle(.secondary)

                            ForEach(info.characteristics, id: \.self) { trait in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(HeritageTheme.terracotta)
                                        .padding(.top, 2)
                                    Text(trait)
                                        .font(.subheadline)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    HStack(spacing: 12) {
                        if let wikiURL = info.wikipediaURL {
                            Link(destination: wikiURL) {
                                Label("Read on Wikipedia", systemImage: "book.closed")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                        if let wdURL = info.wikidataURL {
                            Link(destination: wdURL) {
                                Label("Wikidata", systemImage: "link")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Landmarks in this Style (\(matchingLandmarks.count))")
                            .font(.caption.weight(.bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)

                        ForEach(matchingLandmarks) { landmark in
                            Button {
                                dismiss()
                                store.openDetail(for: landmark)
                            } label: {
                                HStack(spacing: 12) {
                                    CachedRemoteImage(url: landmark.primaryThumbnailURL) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color(.tertiarySystemFill))
                                            .overlay {
                                                Image(systemName: "building.columns")
                                                    .foregroundStyle(.secondary)
                                            }
                                    }
                                    .frame(width: 54, height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text("#\(landmark.displayRef)")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(HeritageTheme.amberDark)
                                            if let year = landmark.year {
                                                Text(String(year))
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Text(landmark.name)
                                            .font(.subheadline.weight(.semibold))
                                            .fontDesign(.serif)
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(10)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
            .navigationTitle("Architectural Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
