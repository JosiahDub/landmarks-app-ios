import SwiftUI

struct GuidesHomeView: View {
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    // 1. Intro orange nav panel (no "Discover Riverside" text, links to Objects)
                    introOrangeNavPanel
                    exploreBySection

                    // 2. Feature (Landmark of the Day — no description)
                    if let featured = store.landmarkOfTheDay {
                        landmarkOfTheDaySection(featured)
                    } else if store.isLoadingData {
                        ProgressView("Loading Riverside Landmarks...")
                            .frame(maxWidth: .infinity)
                            .frame(height: 220)
                    }

                    // 3. Did You Know?
                    didYouKnowSection

                    // Opt-in Events Calendar Subscription
                    ORFEventsCalendarSection()

                    // 4. Footer
                    ORFFooterView()

                    // 5. About This App
                    aboutThisAppSection
                }
            }
            .refreshable {
                await store.refreshFromGoogleSheets(force: true)
            }
            .background(Color(.systemBackground))
            .navigationTitle("Riverside Landmarks")
            .navigationBarTitleDisplayMode(.inline)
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

            LandmarkActionBar(landmark: landmark)
        }
    }

    // MARK: - 1. Intro Orange Nav Panel

    private var introOrangeNavPanel: some View {
        VStack(spacing: 16) {
            Text("Over 150 years of history.\nOver 150 landmarks.")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineSpacing(2)

            HStack(spacing: 18) {
                Button {
                    store.selectedTab = .map
                    store.locateNearMe()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "location.circle")
                            .font(.title3.weight(.semibold))
                        Text("Nearby")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 6)
                }
                .buttonStyle(.plain)

                Button {
                    if let random = store.surpriseMeLandmark() {
                        store.openDetail(for: random)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "shuffle.circle")
                            .font(.title3.weight(.semibold))
                        Text("Surprise me")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 6)
                }
                .buttonStyle(.plain)

                Button {
                    store.openObjectsTab(filter: .all)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.circle")
                            .font(.title3.weight(.semibold))
                        Text("Objects")
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .background(HeritageTheme.orfOrange)
    }

    // MARK: - 5. About This App Link

    private var aboutThisAppSection: some View {
        Button {
            store.showingAboutSheet = true
        } label: {
            HStack {
                Text("About This App")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(Color(.systemBackground))
        }
        .buttonStyle(.plain)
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
                    exploreTile(title: "District", background: HeritageTheme.districtTeal) {
                        store.openExplore(category: .districts)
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
