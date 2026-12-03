import SwiftUI
import MapKit

struct LandmarkDetailView: View {
    let landmark: Landmark
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var wikiSummary: String?
    @State private var loadingWiki = false
    @State private var showAllTags = false
    @State private var lightboxStartIndex: Int?
    @State private var activeCreatorName: String?
    @State private var activeStyleKey: String?

    private var galleryItems: [GalleryItem] {
        var items: [GalleryItem] = []

        if let url = landmark.imageUrl, !url.isEmpty {
            items.append(GalleryItem(
                id: "modern-\(url)",
                urlString: url,
                title: landmark.name,
                subtitle: "Modern View (OpenStreetMap / Wikimedia Commons)",
                kind: .building,
                commonsImage: landmark.commonsImage,
                externalURLString: landmark.osmUrl,
                pointInTime: nil
            ))
        }

        for (idx, plaque) in landmark.plaques.enumerated() {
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

        if store.photosLandmark?.id == landmark.id {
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
        let custom = landmark.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        if let wiki = wikiSummary?.trimmingCharacters(in: .whitespacesAndNewlines), !wiki.isEmpty {
            return wiki
        }
        if !loadingWiki, let wd = landmark.wikidataDescription?.trimmingCharacters(in: .whitespacesAndNewlines), !wd.isEmpty {
            return wd
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerSection
                    mediaGallerySection
                    actionButtonsRow
                    quickFactsGrid
                    visitorInfoSection
                    summarySection
                    creatorsSection
                    stylesSection
                    districtsSection
                    notableResidentsSection
                    plaquesSection
                    yesterdaysPhotosSection
                    externalLinksSection
                    rawTagsSection
                }
                .padding(16)
            }
            .navigationTitle("Landmark #\(landmark.displayRef)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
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
            .task(id: landmark.id) {
                wikiSummary = nil
                guard landmark.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      let wikiTitle = landmark.wikipedia, !wikiTitle.isEmpty else {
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

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            WrappingHStack(horizontalSpacing: 6, verticalSpacing: 6) {
                BadgePill(
                    text: "Landmark #\(landmark.displayRef)",
                    foreground: HeritageTheme.amberDark,
                    background: HeritageTheme.amberTint
                )

                if let dist = store.formattedDistance(for: landmark) {
                    BadgePill(
                        text: "\(dist) away",
                        systemImage: "location.fill",
                        foreground: .blue,
                        background: Color.blue.opacity(0.12)
                    )
                }

                if landmark.isNationalHistoricLandmark {
                    let suffix = landmark.nationalHistoricLandmarkDate.map { " (\($0))" } ?? ""
                    BadgePill(
                        text: "National Historic Landmark\(suffix)",
                        systemImage: "star.fill",
                        foreground: HeritageTheme.amberDark,
                        background: Color.orange.opacity(0.18)
                    )
                }

                if landmark.hasPlaque {
                    let count = max(1, landmark.plaques.count)
                    BadgePill(
                        text: "\(count) Historical Plaque\(count == 1 ? "" : "s")",
                        systemImage: "scroll.fill",
                        foreground: HeritageTheme.forest,
                        background: HeritageTheme.forest.opacity(0.13)
                    )
                }
            }

            Text(landmark.name)
                .font(.title.weight(.bold))
                .fontDesign(.serif)

            if let address = landmark.address, !address.isEmpty {
                Label(address, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Primary Photo

    @ViewBuilder
    private var mediaGallerySection: some View {
        let heroItem = galleryItems.first { $0.kind == .building } ?? galleryItems.first { $0.kind == .plaque }

        if let heroItem {
            galleryCard(item: heroItem, width: nil, height: 230)
        } else {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(.secondarySystemBackground))
                .frame(height: 110)
                .overlay {
                    VStack(spacing: 6) {
                        Image(systemName: "photo")
                            .font(.title2)
                            .foregroundStyle(.tertiary)
                        Text("No photo currently linked in OSM / Wikidata")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
        }
    }

    private func galleryCard(item: GalleryItem, width: CGFloat?, height: CGFloat) -> some View {
        Button {
            if let idx = galleryItems.firstIndex(of: item) {
                lightboxStartIndex = idx
            }
        } label: {
            ZStack(alignment: .topLeading) {
                CachedRemoteImage(url: item.imageURL) {
                    Rectangle()
                        .fill(Color(.secondarySystemBackground))
                        .overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
                }
                .frame(width: width, height: height)
                .frame(maxWidth: width == nil ? .infinity : nil)
                .clipped()

                HStack {
                    Text(item.pointInTime.map { "\(item.kind.rawValue) • \($0)" } ?? item.kind.rawValue)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.68), in: Capsule())

                    Spacer()

                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(6)
                        .background(.black.opacity(0.55), in: Circle())
                }
                .padding(10)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color(.separator).opacity(0.4), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Primary Action Buttons

    private var actionButtonsRow: some View {
        HStack(spacing: 10) {
            Button {
                openDirectionsInAppleMaps()
            } label: {
                Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(HeritageTheme.terracotta)

            Button {
                dismiss()
                store.selectedTab = .map
                store.selectLandmark(landmark, openDetail: false)
            } label: {
                Label("Show on Map", systemImage: "map")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    private func openDirectionsInAppleMaps() {
        let placemark = MKPlacemark(coordinate: landmark.coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = landmark.name
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    // MARK: - Quick Facts Grid

    private var quickFactsGrid: some View {
        HStack(spacing: 10) {
            factTile(
                title: "Year Built",
                value: landmark.displayYear,
                icon: "calendar",
                tint: HeritageTheme.amberDark
            )

            factTile(
                title: "City Landmark",
                value: landmark.designationDate ?? "City of Riverside",
                icon: "rosette",
                tint: HeritageTheme.architectPurple
            )
        }
    }

    private func factTile(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(tint)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Public Access & Visitor Info

    @ViewBuilder
    private var visitorInfoSection: some View {
        if landmark.openToPublic != nil || landmark.resolvedWebsiteURL != nil {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Visitor Info", systemImage: "door.left.hand.open")
                        .font(.caption.weight(.bold))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let isOpen = landmark.openToPublic {
                        BadgePill(
                            text: isOpen ? "Open to Public" : "Not Open to Public",
                            systemImage: isOpen ? "checkmark.circle.fill" : "lock.fill",
                            foreground: isOpen ? HeritageTheme.forest : .secondary,
                            background: isOpen ? HeritageTheme.forest.opacity(0.14) : Color(.tertiarySystemFill)
                        )
                    }
                }

                if landmark.openToPublic == true {
                    HStack(spacing: 8) {
                        visitorMetric(
                            title: "Tours",
                            available: landmark.offersTours == true,
                            icon: "ticket.fill",
                            yesText: "Offered",
                            noText: "None"
                        )
                        visitorMetric(
                            title: "ADA",
                            available: landmark.adaAccessible == true,
                            icon: "figure.roll",
                            yesText: "Accessible",
                            noText: "Not Listed"
                        )
                        visitorMetric(
                            title: "Restrooms",
                            available: landmark.hasRestrooms == true,
                            icon: "figure.dress.line.vertical.figure",
                            yesText: "Available",
                            noText: "None"
                        )
                    }
                }

                if let url = landmark.resolvedWebsiteURL {
                    Link(destination: url) {
                        HStack {
                            Label("Official Website", systemImage: "globe")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                        }
                        .foregroundStyle(HeritageTheme.terracotta)
                    }
                }
            }
            .padding(14)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func visitorMetric(title: String, available: Bool, icon: String, yesText: String, noText: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundStyle(available ? HeritageTheme.forest : .secondary)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(available ? yesText : noText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(available ? .primary : .secondary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: - Historical Summary

    @ViewBuilder
    private var summarySection: some View {
        if loadingWiki || resolvedSummary != nil {
            VStack(alignment: .leading, spacing: 8) {
                Label("Historical Overview", systemImage: "book.pages.fill")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)

                if loadingWiki {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Fetching summary from Wikipedia...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else if let text = resolvedSummary {
                    Text(text)
                        .font(.body)
                        .lineSpacing(4)
                }
            }
        }
    }

    // MARK: - Creators

    @ViewBuilder
    private var creatorsSection: some View {
        let groups: [(label: String, icon: String, people: [String])] = [
            ("Architects", "pencil.and.ruler.fill", landmark.architects),
            ("Urban Planners", "map.fill", landmark.planners),
            ("Structural Engineers", "wrench.and.screwdriver.fill", landmark.structuralEngineers),
            ("Designers", "paintbrush.fill", landmark.designers),
            ("Builders", "hammer.fill", landmark.builders),
        ].filter { !$0.people.isEmpty }

        if !groups.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(groups, id: \.label) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(group.label, systemImage: group.icon)
                            .font(.caption.weight(.bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)

                        WrappingHStack(horizontalSpacing: 8, verticalSpacing: 8) {
                            ForEach(group.people, id: \.self) { rawName in
                                let info = store.creatorsDirectory.info(for: rawName)
                                Button {
                                    activeCreatorName = info.displayName
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "person.circle.fill")
                                            .font(.caption)
                                        Text(info.displayName)
                                            .font(.subheadline.weight(.medium))
                                    }
                                    .foregroundStyle(HeritageTheme.architectPurple)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(HeritageTheme.architectPurple.opacity(0.12), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Architectural Styles

    @ViewBuilder
    private var stylesSection: some View {
        if !landmark.architectureStyles.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("Architectural Style", systemImage: "building.columns.fill")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)

                WrappingHStack(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(landmark.architectureStyles, id: \.self) { key in
                        let style = ArchitecturalStylesCatalog.info(for: key)
                        Button {
                            activeStyleKey = key
                        } label: {
                            HStack(spacing: 5) {
                                Text(style.name)
                                    .font(.subheadline.weight(.medium))
                                Image(systemName: "info.circle")
                                    .font(.caption)
                            }
                            .foregroundStyle(HeritageTheme.terracotta)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(HeritageTheme.terracotta.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Historic Districts

    @ViewBuilder
    private var districtsSection: some View {
        if !landmark.historicDistricts.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("Historic Districts", systemImage: "map.fill")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)

                WrappingHStack(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(landmark.historicDistricts, id: \.self) { district in
                        Button {
                            store.filterByDistrict(district, jumpToMap: true)
                            dismiss()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "line.3.horizontal.decrease")
                                    .font(.caption2)
                                Text(district)
                                    .font(.subheadline.weight(.medium))
                            }
                            .foregroundStyle(HeritageTheme.districtTeal)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(HeritageTheme.districtTeal.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Notable Residents

    @ViewBuilder
    private var notableResidentsSection: some View {
        if !landmark.notableResidents.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("Notable Residents", systemImage: "person.3.fill")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)

                WrappingHStack(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(landmark.notableResidents, id: \.self) { resident in
                        Text(resident)
                            .font(.subheadline)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color(.secondarySystemBackground), in: Capsule())
                    }
                }
            }
        }
    }

    // MARK: - On-Site Historical Plaques

    @ViewBuilder
    private var plaquesSection: some View {
        if !landmark.plaques.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label("On-Site Historical Plaques (\(landmark.plaques.count))", systemImage: "scroll.fill")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(.secondary)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(landmark.plaques) { plaque in
                            VStack(alignment: .leading, spacing: 6) {
                                if let thumb = plaque.thumbnail ?? plaque.imageUrl, let url = URL(string: thumb) {
                                    Button {
                                        if let idx = galleryItems.firstIndex(where: { $0.id == "plaque-\(plaque.id)" }) {
                                            lightboxStartIndex = idx
                                        }
                                    } label: {
                                        CachedRemoteImage(url: url) {
                                            Rectangle().fill(Color(.tertiarySystemFill))
                                        }
                                        .frame(width: 190, height: 125)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }

                                Text(plaque.name ?? "Historical Plaque")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(2)

                                HStack(spacing: 6) {
                                    if let mat = plaque.material, !mat.isEmpty {
                                        Text(mat.capitalized)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    if let dir = plaque.direction, let deg = Double(dir) {
                                        Text("Facing \(YesterdaysPhoto.compassDirection(for: deg))")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .frame(width: 190, alignment: .leading)
                            .padding(10)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Historical Photos (Yesterdays.today)

    @ViewBuilder
    private var yesterdaysPhotosSection: some View {
        let visiblePhotos = store.visibleYesterdaysPhotos
        if store.photosLandmark?.id == landmark.id && (store.loadingYesterdaysPhotos || !visiblePhotos.isEmpty || !store.yesterdaysAerials.isEmpty) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Historical Photos", systemImage: "camera.viewfinder")
                        .font(.caption.weight(.bold))
                        .textCase(.uppercase)
                        .foregroundStyle(HeritageTheme.amberDark)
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
                                            .tint(HeritageTheme.amberDark)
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
                                    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(Color.orange.opacity(0.3), lineWidth: 1)
                                    )
                                }
                            }
                        }

                        if store.hasMoreYesterdaysPhotos {
                            Button {
                                store.loadMoreYesterdaysPhotos()
                            } label: {
                                HStack(spacing: 8) {
                                    if store.loadingMoreYesterdaysPhotos {
                                        ProgressView()
                                            .controlSize(.small)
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
                            .tint(HeritageTheme.amberDark)
                            .disabled(store.loadingMoreYesterdaysPhotos)
                        }
                    }

                    if !store.yesterdaysAerials.isEmpty {
                        Text("\(store.yesterdaysAerials.count) aerial footprint\(store.yesterdaysAerials.count == 1 ? "" : "s") shown as dashed amber polygons on the map.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    // MARK: - Open Data Links

    private var externalLinksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Open Data & References", systemImage: "link")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                if let url = URL(string: landmark.heritageWebsite) {
                    externalLinkRow(title: "Riverside Cultural Heritage Board", icon: "building.columns", url: url)
                    Divider()
                }
                if let wiki = landmark.wikipediaUrl, let url = URL(string: wiki) {
                    externalLinkRow(title: "Wikipedia Article", icon: "book.closed", url: url)
                    Divider()
                }
                if let wd = landmark.wikidataUrl, let url = URL(string: wd) {
                    externalLinkRow(title: "Wikidata (\(landmark.wikidata ?? "Item"))", icon: "cylinder.split.1x2", url: url)
                    Divider()
                }
                if let url = URL(string: landmark.osmUrl), !landmark.osmUrl.isEmpty {
                    externalLinkRow(title: "OpenStreetMap (\(landmark.osmType)/\(landmark.osmId))", icon: "map", url: url)
                }
            }
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func externalLinkRow(title: String, icon: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }

    // MARK: - Raw OSM Tags

    @ViewBuilder
    private var rawTagsSection: some View {
        if !landmark.allTags.isEmpty {
            DisclosureGroup("All OpenStreetMap Tags (\(landmark.allTags.count))", isExpanded: $showAllTags) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(landmark.allTags.keys.sorted(), id: \.self) { key in
                        HStack(alignment: .top) {
                            Text(key)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 12)
                            Text(landmark.allTags[key] ?? "")
                                .font(.caption)
                                .multilineTextAlignment(.trailing)
                        }
                        Divider()
                    }
                }
                .padding(.top, 8)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(12)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }
}
