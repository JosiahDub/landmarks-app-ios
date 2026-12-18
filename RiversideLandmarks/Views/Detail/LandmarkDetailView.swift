import SwiftUI
import MapKit

struct LandmarkDetailView: View {
    let landmark: Landmark
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var currentLandmark: Landmark
    @State private var wikiSummary: String?
    @State private var loadingWiki = false
    @State private var showMoreInfo = false
    @State private var showAllTags = false
    @State private var lightboxStartIndex: Int?
    @State private var activeCreatorName: String?
    @State private var activeStyleKey: String?
    @State private var activeDistrictName: String?
    @State private var activeObject: LandmarkObject?
    @State private var showAllRelatedObjects = false

    init(landmark: Landmark) {
        self.landmark = landmark
        self._currentLandmark = State(initialValue: landmark)
    }

    private var galleryItems: [GalleryItem] {
        var items: [GalleryItem] = []

        if let url = currentLandmark.imageUrl, !url.isEmpty {
            items.append(GalleryItem(
                id: "modern-\(url)",
                urlString: url,
                title: currentLandmark.name,
                subtitle: "Modern View (OpenStreetMap / Wikimedia Commons)",
                kind: .building,
                commonsImage: currentLandmark.commonsImage,
                externalURLString: currentLandmark.osmUrl,
                pointInTime: nil
            ))
        }

        for (idx, plaque) in currentLandmark.plaques.enumerated() {
            if let url = plaque.imageUrl, !url.isEmpty {
                items.append(GalleryItem(
                    id: "plaque-\(plaque.id)",
                    urlString: url,
                    title: plaque.name ?? "Historical Plaque \(idx + 1)",
                    subtitle: "On-Site Historical Plaque",
                    kind: .plaque,
                    commonsImage: plaque.commonsImage,
                    externalURLString: plaque.osmUrl,
                    pointInTime: nil
                ))
            }
        }

        if store.photosLandmark?.id == currentLandmark.id {
            for photo in store.visibleYesterdaysPhotos where !photo.thumbnail.isEmpty {
                items.append(GalleryItem(
                    id: "yesterdays-\(photo.id)",
                    urlString: photo.thumbnail,
                    title: photo.title,
                    subtitle: [photo.collectionName, photo.sourceName].compactMap { $0 }.joined(separator: " • "),
                    kind: .yesterdays,
                    commonsImage: nil,
                    externalURLString: photo.yesterdaysUrl,
                    pointInTime: photo.dateDisplay
                ))
            }
        }

        return items
    }

    private var resolvedSummary: String? {
        let custom = currentLandmark.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        if let wiki = wikiSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !wiki.isEmpty {
            return wiki
        }
        if !loadingWiki, let wd = currentLandmark.wikidataDescription?.trimmingCharacters(in: .whitespacesAndNewlines), !wd.isEmpty {
            return wd
        }
        return nil
    }

    private var subtitleInParentheses: String? {
        guard let hn = currentLandmark.historicName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !hn.isEmpty,
              hn.caseInsensitiveCompare(currentLandmark.name) != .orderedSame else {
            return nil
        }
        return "(\(hn))"
    }

    private var nrhpNumber: String? {
        currentLandmark.allTags["ref:nrhp"]?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("top")

                        // 1. Edge-to-edge hero photo
                        heroPhotoSection

                        // 2. Editorial Title, Metadata, Orange Clickable Links & Description
                        VStack(alignment: .leading, spacing: 14) {
                            titleAndMetadataBlock
                            summaryBlock
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)

                        // 3. Full-width warm parchment Visited | Add to Route | Favorite bar
                        LandmarkActionBar(landmark: currentLandmark)

                        // 4. Embedded interactive mini-map with nearby orange pins
                        LandmarkMiniMapView(
                            landmark: currentLandmark,
                            nearbyLandmarks: store.nearbyLandmarks(to: currentLandmark, limit: 8),
                            onTapLandmark: { tapped in
                                if tapped.id == currentLandmark.id {
                                    dismiss()
                                    store.selectedTab = .map
                                    store.selectLandmark(currentLandmark, openDetail: false)
                                } else {
                                    switchToLandmark(tapped, proxy: proxy)
                                }
                            }
                        )
                        .frame(height: 190)

                        // 5. Full-width warm parchment Directions bar
                        Button {
                            openDirectionsInAppleMaps()
                        } label: {
                            Text("Directions")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(HeritageTheme.orfParchment)
                        }
                        .buttonStyle(.plain)

                        // 6. Bulleted Visitor Info + Centered Blue Website Link
                        visitorInfoAndWebsiteSection

                        // 6b. Associated City Landmark Objects (e.g., Mission Inn's 21 objects, Fairmount Park's former carousel)
                        associatedObjectsSection

                        // 7. Historical Photos (Yesterdays.today) — 15 initially + Load More
                        yesterdaysPhotosSection

                        // 8. On-Site Plaques & Notable Residents & Open Data / OSM Tags
                        extraDetailsSection

                        // 9. Previous | Share | Next Navigation Bar
                        LandmarkPrevShareNextBar(
                            previousLandmark: store.previousLandmark(before: currentLandmark),
                            nextLandmark: store.nextLandmark(after: currentLandmark),
                            shareText: "Riverside City Landmark #\(currentLandmark.displayRef): \(currentLandmark.name)",
                            shareURL: currentLandmark.wikipediaUrl.flatMap(URL.init) ?? URL(string: currentLandmark.osmUrl),
                            onSelect: { next in
                                switchToLandmark(next, proxy: proxy)
                            }
                        )

                        // 10. Old Riverside Foundation 1979 Footer
                        ORFFooterView()
                    }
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
            .fullScreenCover(isPresented: Binding(
                get: { lightboxStartIndex != nil },
                set: { if !$0 { lightboxStartIndex = nil } }
            )) {
                if let index = lightboxStartIndex, !galleryItems.isEmpty {
                    PhotoLightboxView(items: galleryItems, currentIndex: index)
                }
            }
            .sheet(isPresented: Binding(
                get: { activeCreatorName != nil },
                set: { if !$0 { activeCreatorName = nil } }
            )) {
                if let name = activeCreatorName {
                    CreatorDetailView(creatorName: name)
                        .environment(store)
                }
            }
            .sheet(isPresented: Binding(
                get: { activeStyleKey != nil },
                set: { if !$0 { activeStyleKey = nil } }
            )) {
                if let key = activeStyleKey {
                    StyleDetailView(styleKey: key)
                        .environment(store)
                }
            }
            .sheet(isPresented: Binding(
                get: { activeDistrictName != nil },
                set: { if !$0 { activeDistrictName = nil } }
            )) {
                if let district = activeDistrictName {
                    DistrictDetailView(districtName: district)
                        .environment(store)
                }
            }
            .sheet(item: $activeObject) { object in
                LandmarkObjectDetailView(object: object)
                    .environment(store)
            }
            .onChange(of: landmark.id) { _, _ in
                currentLandmark = landmark
                showAllRelatedObjects = false
            }
            .task(id: currentLandmark.id) {
                wikiSummary = nil
                guard currentLandmark.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      let wikiTitle = currentLandmark.wikipedia, !wikiTitle.isEmpty else {
                    loadingWiki = false
                    return
                }
                loadingWiki = true
                let summary = await WikipediaService.shared.fetchSummary(for: wikiTitle)
                if !Task.isCancelled {
                    wikiSummary = summary
                    loadingWiki = false
                }
            }
        }
    }

    private func switchToLandmark(_ next: Landmark, proxy: ScrollViewProxy) {
        currentLandmark = next
        showAllRelatedObjects = false
        store.selectLandmark(next, openDetail: false)
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo("top", anchor: .top)
        }
    }

    // MARK: - 1. Hero Photo

    @ViewBuilder
    private var heroPhotoSection: some View {
        let heroItem = galleryItems.first { $0.kind == .building } ?? galleryItems.first { $0.kind == .plaque }

        if let heroItem {
            Button {
                if let idx = galleryItems.firstIndex(of: heroItem) {
                    lightboxStartIndex = idx
                }
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Color(.secondarySystemBackground)
                        .frame(maxWidth: .infinity)
                        .frame(height: 255)
                        .overlay {
                            CachedRemoteImage(url: heroItem.imageURL) {
                                Image(systemName: "building.columns")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .clipped()

                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(8)
                        .background(.black.opacity(0.45), in: Circle())
                        .padding(12)
                }
            }
            .buttonStyle(.plain)
        } else {
            Rectangle()
                .fill(HeritageTheme.orfParchment.opacity(0.65))
                .frame(height: 140)
                .overlay {
                    VStack(spacing: 6) {
                        Image(systemName: currentLandmark.isNatureLandmark ? "leaf.fill" : "building.columns")
                            .font(.title2)
                            .foregroundStyle(HeritageTheme.orfOrange)
                        Text("No current photo linked")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
        }
    }

    // MARK: - 2. Title & Metadata Block (Figma Exact Hierarchy)

    private var titleAndMetadataBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(currentLandmark.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.primary)

                if let subtitle = subtitleInParentheses {
                    Text(subtitle)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.primary)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Riverside City Landmark \(currentLandmark.displayRef)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)

                if let nrhp = nrhpNumber, !nrhp.isEmpty {
                    Text("National Register of Historic Places \(nrhp)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                } else if currentLandmark.isNationalHistoricLandmark {
                    let suffix = currentLandmark.nationalHistoricLandmarkDate.map { " (\($0))" } ?? ""
                    Text("National Historic Landmark\(suffix)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                }

                if let address = currentLandmark.address, !address.isEmpty {
                    Text(address)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(.primary)
                }

                // Historic Districts in Figma Orange
                ForEach(currentLandmark.historicDistricts, id: \.self) { district in
                    Button {
                        activeDistrictName = district
                    } label: {
                        Text(district)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(HeritageTheme.orfOrange)
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.plain)
                }

                // Year • Creators • Styles inline row in Figma Orange
                inlineOrangeLinksRow
            }
        }
    }

    @ViewBuilder
    private var inlineOrangeLinksRow: some View {
        let creators = uniqueCreatorDisplayNames
        let styles = currentLandmark.architectureStyles
        let yearText: String? = currentLandmark.year.map(String.init) ?? currentLandmark.startDate

        if yearText != nil || !creators.isEmpty || !styles.isEmpty {
            WrappingHStack(horizontalSpacing: 6, verticalSpacing: 4) {
                if let yearText, !yearText.isEmpty {
                    Text(yearText)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(HeritageTheme.orfOrange)
                }

                ForEach(creators, id: \.self) { creator in
                    HStack(spacing: 6) {
                        if yearText != nil || creator != creators.first {
                            Text("•")
                                .foregroundStyle(HeritageTheme.orfOrange)
                        }
                        Button {
                            activeCreatorName = creator
                        } label: {
                            Text(creator)
                                .font(.system(size: 16, weight: .regular))
                                .foregroundStyle(HeritageTheme.orfOrange)
                        }
                        .buttonStyle(.plain)
                    }
                }

                ForEach(styles, id: \.self) { styleKey in
                    let styleName = ArchitecturalStylesCatalog.info(for: styleKey).name
                    HStack(spacing: 6) {
                        if yearText != nil || !creators.isEmpty || styleKey != styles.first {
                            Text("•")
                                .foregroundStyle(HeritageTheme.orfOrange)
                        }
                        Button {
                            activeStyleKey = styleKey
                        } label: {
                            Text(styleName)
                                .font(.system(size: 16, weight: .regular))
                                .foregroundStyle(HeritageTheme.orfOrange)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 1)
        }
    }

    private var uniqueCreatorDisplayNames: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in currentLandmark.allCreators {
            let name = store.creatorsDirectory.info(for: raw).displayName
            if !name.isEmpty && !seen.contains(name) {
                seen.insert(name)
                result.append(name)
            }
        }
        return result
    }

    // MARK: - Description

    @ViewBuilder
    private var summaryBlock: some View {
        if loadingWiki {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Loading overview from Wikipedia...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } else if let text = resolvedSummary {
            Text(text)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(.primary)
                .lineSpacing(4)
                .padding(.top, 4)
        }
    }

    // MARK: - Directions

    private func openDirectionsInAppleMaps() {
        let placemark = MKPlacemark(coordinate: currentLandmark.coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = currentLandmark.name
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    // MARK: - 6. Bulleted Visitor Info & Website (Matches Figma Bottom Screen)

    @ViewBuilder
    private var visitorInfoAndWebsiteSection: some View {
        let bullets = visitorInfoBullets
        if !bullets.isEmpty || currentLandmark.resolvedWebsiteURL != nil {
            VStack(alignment: .leading, spacing: 18) {
                if !bullets.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(bullets, id: \.self) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("•")
                                    .font(.system(size: 16, weight: .bold))
                                Text(line)
                                    .font(.system(size: 16, weight: .medium))
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }

                if let url = currentLandmark.resolvedWebsiteURL {
                    let displayHost = (url.host ?? url.absoluteString)
                        .replacingOccurrences(of: "www.", with: "")
                    Link(destination: url) {
                        Text(displayHost)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Color.accentColor == HeritageTheme.orfOrange ? Color.blue : Color.accentColor)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
    }

    private var visitorInfoBullets: [String] {
        var lines: [String] = []
        if let isOpen = currentLandmark.openToPublic {
            lines.append(isOpen ? "Open to the public" : "Not open to the public")
            if isOpen {
                if let ada = currentLandmark.adaAccessible {
                    lines.append(ada ? "ADA accessible" : "Not ADA accessible")
                }
                if let tours = currentLandmark.offersTours {
                    lines.append(tours ? "Tours offered" : "Tours not offered")
                }
                if let restrooms = currentLandmark.hasRestrooms {
                    lines.append(restrooms ? "Restrooms available" : "Restrooms not available")
                }
            }
        }
        return lines
    }

    // MARK: - 6b. Associated City Landmark Objects

    @ViewBuilder
    private var associatedObjectsSection: some View {
        let relatedObjects = store.landmarkObjects(for: currentLandmark)
        if !relatedObjects.isEmpty {
            let previewLimit = 5
            let visibleObjects = showAllRelatedObjects ? relatedObjects : Array(relatedObjects.prefix(previewLimit))
            let missingCount = relatedObjects.filter { $0.status == .missing }.count

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(
                        relatedObjects.count == 1
                            ? "City Landmark Object"
                            : "City Landmark Objects (\(relatedObjects.count))",
                        systemImage: "sparkles"
                    )
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(HeritageTheme.objectTeal)

                    Spacer()

                    if missingCount > 0 {
                        Text("\(missingCount) missing")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(HeritageTheme.objectMissingAmber)
                    }
                }

                VStack(spacing: 8) {
                    ForEach(visibleObjects) { obj in
                        let badgeColor = HeritageTheme.objectBadgeColor(for: obj)
                        Button {
                            activeObject = obj
                        } label: {
                            HStack(spacing: 10) {
                                Text(obj.displayBadge)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(badgeColor, in: RoundedRectangle(cornerRadius: 5, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(obj.displayTitle)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    if obj.status == .missing {
                                        Text("Location Unknown")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(HeritageTheme.objectMissingAmber)
                                    } else if obj.status == .delisted {
                                        Text("Former Site • Delisted \(obj.formattedDelistedDate ?? "1983")")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(HeritageTheme.objectDelistedGray)
                                    } else if let type = obj.objectType, !type.isEmpty {
                                        Text(type)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer(minLength: 6)

                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if relatedObjects.count > previewLimit {
                    Button {
                        withAnimation(.snappy(duration: 0.25)) {
                            showAllRelatedObjects.toggle()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(showAllRelatedObjects ? "Show Fewer Objects" : "Show All \(relatedObjects.count) Objects")
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: showAllRelatedObjects ? "chevron.up" : "chevron.down")
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(HeritageTheme.objectTeal)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(HeritageTheme.objectTeal.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
    }

    // MARK: - 7. Historical Photos (Yesterdays.today)

    @ViewBuilder
    private var yesterdaysPhotosSection: some View {
        let visiblePhotos = store.visibleYesterdaysPhotos
        if store.photosLandmark?.id == currentLandmark.id && (store.loadingYesterdaysPhotos || !visiblePhotos.isEmpty || !store.yesterdaysAerials.isEmpty) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Historical Photos", systemImage: "camera.viewfinder")
                        .font(.caption.weight(.bold))
                        .textCase(.uppercase)
                        .foregroundStyle(HeritageTheme.orfOrange)
                    Spacer()
                    if !store.loadingYesterdaysPhotos && !visiblePhotos.isEmpty {
                        let totalText: String = {
                            if let total = store.yesterdaysTotalAvailable, total > visiblePhotos.count {
                                return "\(visiblePhotos.count) of \(total) • Yesterdays.today"
                            }
                            return "\(visiblePhotos.count) • Yesterdays.today"
                        }()
                        Text(totalText)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Yesterdays.today")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }

                if store.loadingYesterdaysPhotos {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Searching georeferenced historical photographs...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                } else {
                    if !visiblePhotos.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(visiblePhotos) { photo in
                                    VStack(alignment: .leading, spacing: 6) {
                                        Button {
                                            if let idx = galleryItems.firstIndex(where: { $0.id == "yesterdays-\(photo.id)" }) {
                                                lightboxStartIndex = idx
                                            }
                                        } label: {
                                            CachedRemoteImage(url: photo.thumbnailURL) {
                                                Rectangle().fill(Color(.tertiarySystemFill))
                                            }
                                            .frame(width: 210, height: 135)
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        }
                                        .buttonStyle(.plain)

                                        HStack(spacing: 6) {
                                            if let date = photo.dateDisplay, !date.isEmpty {
                                                BadgePill(text: date)
                                            }
                                            if !photo.compassLabel.isEmpty {
                                                Text(photo.compassLabel)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }

                                        Text(photo.title)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(2)

                                        if let source = photo.collectionName ?? photo.sourceName {
                                            Text(source)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }

                                        HStack(spacing: 8) {
                                            Button {
                                                store.focusHistoricalPhotoOnMap(photo)
                                                dismiss()
                                            } label: {
                                                Label("Locate on Map", systemImage: "scope")
                                                    .font(.caption2.weight(.semibold))
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(HeritageTheme.orfOrange)
                                            .controlSize(.mini)

                                            if let url = photo.webURL {
                                                Link(destination: url) {
                                                    Image(systemName: "arrow.up.right.square")
                                                        .font(.caption)
                                                }
                                            }
                                        }
                                    }
                                    .frame(width: 210, alignment: .leading)
                                    .padding(10)
                                    .background(HeritageTheme.orfParchment.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                            }
                        }

                        if store.hasMoreYesterdaysPhotos {
                            Button {
                                store.loadMoreYesterdaysPhotos()
                            } label: {
                                HStack(spacing: 8) {
                                    if store.loadingMoreYesterdaysPhotos {
                                        ProgressView().controlSize(.small)
                                        Text("Loading more historical photos...")
                                    } else {
                                        Image(systemName: "plus.circle.fill")
                                        Text("Load More Historical Photos")
                                    }
                                }
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(HeritageTheme.orfOrange)
                            .disabled(store.loadingMoreYesterdaysPhotos)
                        }
                    }

                    if !store.yesterdaysAerials.isEmpty {
                        Text("\(store.yesterdaysAerials.count) aerial footprint\(store.yesterdaysAerials.count == 1 ? "" : "s") shown on the map.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }

    // MARK: - 8. Plaques, Notable Residents & Open Data Links

    private var extraDetailsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !currentLandmark.notableResidents.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("NOTABLE RESIDENTS")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(currentLandmark.notableResidents.joined(separator: " • "))
                        .font(.subheadline)
                }
            }

            if !currentLandmark.plaques.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ON-SITE PLAQUES (\(currentLandmark.plaques.count))")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(currentLandmark.plaques) { plaque in
                                VStack(alignment: .leading, spacing: 4) {
                                    if let thumb = plaque.thumbnail ?? plaque.imageUrl, let url = URL(string: thumb) {
                                        Button {
                                            if let idx = galleryItems.firstIndex(where: { $0.id == "plaque-\(plaque.id)" }) {
                                                lightboxStartIndex = idx
                                            }
                                        } label: {
                                            CachedRemoteImage(url: url) {
                                                Rectangle().fill(Color(.tertiarySystemFill))
                                            }
                                            .frame(width: 170, height: 110)
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    Text(plaque.name ?? "Historical Plaque")
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(2)
                                }
                                .frame(width: 170, alignment: .leading)
                            }
                        }
                    }
                }
            }

            DisclosureGroup("Open Data & References", isExpanded: $showMoreInfo) {
                VStack(alignment: .leading, spacing: 10) {
                    if let url = URL(string: currentLandmark.heritageWebsite) {
                        Link(destination: url) {
                            Label("City of Riverside Cultural Heritage Board", systemImage: "building.columns")
                                .font(.subheadline)
                        }
                    }
                    if let wiki = currentLandmark.wikipediaUrl, let url = URL(string: wiki) {
                        Link(destination: url) {
                            Label("Wikipedia Article", systemImage: "book.closed")
                                .font(.subheadline)
                        }
                    }
                    if let wd = currentLandmark.wikidataUrl, let url = URL(string: wd) {
                        Link(destination: url) {
                            Label("Wikidata (\(currentLandmark.wikidata ?? "Item"))", systemImage: "cylinder.split.1x2")
                                .font(.subheadline)
                        }
                    }
                    if let url = URL(string: currentLandmark.osmUrl), !currentLandmark.osmUrl.isEmpty {
                        Link(destination: url) {
                            Label("OpenStreetMap (\(currentLandmark.osmType)/\(currentLandmark.osmId))", systemImage: "map")
                                .font(.subheadline)
                        }
                    }

                    if !currentLandmark.allTags.isEmpty {
                        DisclosureGroup("All OpenStreetMap Tags (\(currentLandmark.allTags.count))", isExpanded: $showAllTags) {
                            VStack(alignment: .leading, spacing: 5) {
                                ForEach(currentLandmark.allTags.keys.sorted(), id: \.self) { key in
                                    HStack(alignment: .top) {
                                        Text(key)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                        Spacer(minLength: 10)
                                        Text(currentLandmark.allTags[key] ?? "")
                                            .font(.caption)
                                            .multilineTextAlignment(.trailing)
                                    }
                                }
                            }
                            .padding(.top, 6)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(HeritageTheme.orfOrange)
                .padding(.top, 8)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}
