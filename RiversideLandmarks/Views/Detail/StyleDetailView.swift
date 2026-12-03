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
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(info.name)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("\(info.era) • \(matchingLandmarks.count) landmark\(matchingLandmarks.count == 1 ? "" : "s") in Riverside")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(HeritageTheme.orfOrange)
                        }

                        Text(info.description)
                            .font(.system(size: 17))
                            .lineSpacing(4)

                        if !info.characteristics.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("KEY CHARACTERISTICS")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 4)

                                ForEach(info.characteristics, id: \.self) { trait in
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text("•")
                                            .fontWeight(.bold)
                                            .foregroundStyle(HeritageTheme.orfOrange)
                                        Text(trait)
                                            .font(.subheadline)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 20)

                    Button {
                        store.filterByStyle(info.key, jumpToMap: true)
                        dismiss()
                    } label: {
                        Text("View Landmarks in this Style")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(HeritageTheme.orfParchment)
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 14) {
                            if let wikiURL = info.wikipediaURL {
                                Link(destination: wikiURL) {
                                    Label("Wikipedia", systemImage: "book.closed")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(HeritageTheme.orfOrange)
                                }
                            }
                            if let wdURL = info.wikidataURL {
                                Link(destination: wdURL) {
                                    Label("Wikidata", systemImage: "link")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(HeritageTheme.orfOrange)
                                }
                            }
                        }

                        Text("LANDMARKS (\(matchingLandmarks.count))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)

                        ForEach(matchingLandmarks) { landmark in
                            Button {
                                dismiss()
                                store.openDetail(for: landmark)
                            } label: {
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
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Text(landmark.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)

                    ORFFooterView()
                }
            }
            .background(Color(.systemBackground))
            .navigationTitle("Riverside Landmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
            }
        }
    }
}
