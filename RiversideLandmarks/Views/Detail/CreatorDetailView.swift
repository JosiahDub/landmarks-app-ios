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
                VStack(alignment: .leading, spacing: 0) {
                    // 1. Edge-to-edge portrait matching Figma's Architect Bio Page
                    if let portraitURL = info.portraitURL {
                        CachedRemoteImage(url: portraitURL) {
                            Rectangle()
                                .fill(HeritageTheme.orfParchment)
                                .overlay {
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 56))
                                        .foregroundStyle(HeritageTheme.orfOrange)
                                }
                        }
                        .frame(height: 310)
                        .frame(maxWidth: .infinity)
                        .clipped()
                    } else {
                        Rectangle()
                            .fill(HeritageTheme.orfParchment)
                            .frame(height: 150)
                            .overlay {
                                VStack(spacing: 8) {
                                    Image(systemName: "person.crop.circle.fill")
                                        .font(.system(size: 48))
                                        .foregroundStyle(HeritageTheme.orfOrange)
                                    if let role = info.role, !role.isEmpty {
                                        Text(role)
                                            .font(.caption.weight(.bold))
                                            .textCase(.uppercase)
                                            .foregroundStyle(HeritageTheme.exploreStyle)
                                    }
                                }
                            }
                    }

                    // 2. Editorial Name, Years & Biography
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(info.displayName)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)

                            if let years = info.years, !years.isEmpty {
                                Text(years)
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(.primary)
                            } else if let role = info.role, !role.isEmpty {
                                Text(role)
                                    .font(.system(size: 17, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if let bio = info.bio, !bio.isEmpty {
                            Text(bio)
                                .font(.system(size: 17, weight: .regular))
                                .foregroundStyle(.primary)
                                .lineSpacing(4)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 20)

                    // 3. Full-width warm parchment "View their Landmarks" bar from Figma
                    Button {
                        store.filterByCreator(info.displayName, jumpToMap: true)
                        dismiss()
                    } label: {
                        Text("View their Landmarks")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(HeritageTheme.orfParchment)
                    }
                    .buttonStyle(.plain)

                    // 4. Associated Landmarks List + Wikipedia / Wikidata Links
                    VStack(alignment: .leading, spacing: 12) {
                        if info.wikipediaURL != nil || info.wikidataURL != nil {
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
                            .padding(.bottom, 4)
                        }

                        Text("RIVERSIDE LANDMARKS (\(relatedLandmarks.count))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)

                        ForEach(relatedLandmarks) { landmark in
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
