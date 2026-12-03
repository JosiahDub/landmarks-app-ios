import SwiftUI

struct CreatorDetailView: View {
    let creatorName: String
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var info: ArchitectInfo {
        store.creatorsDirectory.info(for: creatorName)
    }

    private var relatedLandmarks: [Landmark] {
        store.landmarks(forCreator: creatorName)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Header Card
                    HStack(alignment: .center, spacing: 16) {
                        CachedRemoteImage(url: info.portraitURL) {
                            Circle()
                                .fill(HeritageTheme.architectPurple.opacity(0.15))
                                .overlay {
                                    Image(systemName: "person.fill")
                                        .font(.title)
                                        .foregroundStyle(HeritageTheme.architectPurple)
                                }
                        }
                        .frame(width: 76, height: 76)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(HeritageTheme.architectPurple.opacity(0.35), lineWidth: 2))

                        VStack(alignment: .leading, spacing: 4) {
                            if let role = info.role, !role.isEmpty {
                                BadgePill(
                                    text: role,
                                    foreground: HeritageTheme.architectPurple,
                                    background: HeritageTheme.architectPurple.opacity(0.12)
                                )
                            }

                            Text(info.displayName)
                                .font(.title2.weight(.bold))
                                .fontDesign(.serif)

                            if let years = info.years, !years.isEmpty {
                                Text(years)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Filter CTA + External Links
                    HStack(spacing: 10) {
                        Button {
                            store.filterByCreator(info.displayName, jumpToMap: true)
                            dismiss()
                        } label: {
                            Label("Show \(relatedLandmarks.count) on Map", systemImage: "map.fill")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(HeritageTheme.architectPurple)
                    }

                    if info.wikipediaURL != nil || info.wikidataURL != nil {
                        HStack(spacing: 12) {
                            if let wikiURL = info.wikipediaURL {
                                Link(destination: wikiURL) {
                                    Label("Wikipedia", systemImage: "book.closed")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                            }
                            if let wdURL = info.wikidataURL {
                                Link(destination: wdURL) {
                                    Label("Wikidata (\(info.wikidataId ?? ""))", systemImage: "link")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }

                    // Biography
                    if let bio = info.bio, !bio.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Biography")
                                .font(.caption.weight(.bold))
                                .textCase(.uppercase)
                                .foregroundStyle(.secondary)

                            Text(bio)
                                .font(.body)
                                .lineSpacing(4)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Associated Landmarks
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Riverside Landmarks (\(relatedLandmarks.count))")
                            .font(.caption.weight(.bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)

                        ForEach(relatedLandmarks) { landmark in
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
            .navigationTitle("Creator Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
