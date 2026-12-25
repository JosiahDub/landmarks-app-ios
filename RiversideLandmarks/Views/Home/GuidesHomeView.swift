import SwiftUI

struct GuidesHomeView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    if let featured = store.landmarkOfTheDay {
                        landmarkOfTheDaySection(featured)
                    } else if store.isLoadingData {
                        ProgressView("Loading Riverside Landmarks...")
                            .frame(maxWidth: .infinity)
                            .frame(height: 260)
                    }

                    discoverRiversideBand
                    exploreBySection
                    didYouKnowSection
                    ORFEventsCalendarSection()
                    ORFFooterView()
                }
            }
            .refreshable {
                await store.refreshFromGoogleSheets(force: true)
            }
            .background(Color(.systemBackground))
            .navigationTitle("Riverside Landmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.openSearchOnMap()
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel("Search Landmarks")
                }
            }
        }
    }

    // MARK: - Landmark of the Day Hero

    private func landmarkOfTheDaySection(_ landmark: Landmark) -> some View {
        VStack(spacing: 0) {
            Button {
                store.openDetail(for: landmark)
            } label: {
                ZStack(alignment: .bottomLeading) {
                    Color(.secondarySystemBackground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 265)
                        .overlay {
                            CachedRemoteImage(url: landmark.imageUrl.flatMap(URL.init) ?? landmark.primaryThumbnailURL) {
                                Image(systemName: "building.columns")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .clipped()

                    LinearGradient(
                        colors: [.clear, .black.opacity(0.25), .black.opacity(0.72)],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    VStack(alignment: .leading, spacing: 4) {
                        Text("LANDMARK OF THE DAY")
                            .font(.caption.weight(.heavy))
                            .tracking(0.8)
                            .foregroundStyle(HeritageTheme.goldHighlight)

                        Text(landmark.name)
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .lineLimit(3)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 16)
                }
            }
            .buttonStyle(.plain)

            // Warm parchment teaser + Visit / Add to Route / Favorite bar
            VStack(alignment: .leading, spacing: 0) {
                let teaser = teaserText(for: landmark)
                if !teaser.isEmpty {
                    Button {
                        store.openDetail(for: landmark)
                    } label: {
                        Text(teaser)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineSpacing(3)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 18)
                            .padding(.top, 14)
                            .padding(.bottom, 6)
                    }
                    .buttonStyle(.plain)
                }

                LandmarkActionBar(landmark: landmark, useVisitPrompt: true)
            }
            .background(HeritageTheme.orfParchment)
        }
    }

    private func teaserText(for landmark: Landmark) -> String {
        let desc = landmark.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !desc.isEmpty {
            // Take the first sentence if reasonably short, otherwise truncate gracefully
            if let dotIdx = desc.firstIndex(of: "."), desc.distance(from: desc.startIndex, to: dotIdx) <= 180 {
                return String(desc[...dotIdx])
            }
            return desc
        }
        if let wd = landmark.wikidataDescription, !wd.isEmpty {
            return wd.prefix(1).uppercased() + wd.dropFirst()
        }
        return landmark.address ?? ""
    }

    // MARK: - Discover Riverside Orange Band

    private var discoverRiversideBand: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text("DISCOVER RIVERSIDE")
                    .font(.caption.weight(.heavy))
                    .tracking(1.0)
                    .foregroundStyle(HeritageTheme.goldHighlight)

                Text("Over 150 years of history.\nOver 150 landmarks.")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
            }

            HStack(spacing: 28) {
                Button {
                    store.selectedTab = .map
                    store.locateNearMe()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "location.circle")
                            .font(.title3.weight(.semibold))
                        Text("Nearby")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 8)
                }
                .buttonStyle(.plain)

                Button {
                    if let random = store.surpriseMeLandmark() {
                        store.openDetail(for: random)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "shuffle.circle")
                            .font(.title3.weight(.semibold))
                        Text("Surprise me")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(HeritageTheme.orfOrange)
    }

    // MARK: - Explore By Color Tiles

    private var exploreBySection: some View {
        VStack(spacing: 0) {
            Text("EXPLORE BY")
                .font(.caption.weight(.heavy))
                .tracking(1.0)
                .foregroundStyle(HeritageTheme.goldHighlight)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(HeritageTheme.exploreHeaderBrown)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    exploreTile(title: "Architect", background: HeritageTheme.exploreArchitect) {
                        store.openExplore(category: .creators)
                    }
                    exploreTile(title: "Style", background: HeritageTheme.exploreStyle) {
                        store.openExplore(category: .styles)
                    }
                }
                HStack(spacing: 0) {
                    exploreTile(title: "Era", background: HeritageTheme.exploreEra) {
                        store.openExplore(category: .eras)
                    }
                    exploreTile(title: "Objects", background: HeritageTheme.objectTeal) {
                        store.openObjectsTab(filter: .all)
                    }
                }
            }
        }
    }

    private func exploreTile(title: String, background: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(background)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Did You Know? Card

    private var didYouKnowSection: some View {
        let fact = store.didYouKnowFact
        return VStack(alignment: .leading, spacing: 8) {
            Text("DID YOU KNOW?")
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)

            Text(fact.text)
                .font(.body)
                .foregroundStyle(.primary)
                .lineSpacing(3)

            Button {
                if let lm = store.landmark(withRefNumber: fact.landmarkRef) {
                    store.openDetail(for: lm)
                } else {
                    store.selectedTab = .landmarks
                }
            } label: {
                Text("LEARN MORE")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(HeritageTheme.orfOrange)
                    .padding(.top, 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HeritageTheme.orfParchment)
    }
}
