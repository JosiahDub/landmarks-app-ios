import SwiftUI

struct LandmarksMapScreen: View {
    @Environment(LandmarksStore.self) private var store
    @State private var showLegend = false
    @State private var showLocationAlert = false
    @State private var tappedHistoricalPhoto: YesterdaysPhoto?

    var body: some View {
        let displayedLandmarks = store.mapDisplayedLandmarks
        let displayedObjects = store.mapDisplayedObjects
        let missionInnCount = store.matchingMissionInnObjectsForMap.count
        let visibleResultCount: Int = {
            switch store.mapContentFilter {
            case .landmarksOnly:
                return displayedLandmarks.count
            case .objectsOnly:
                return displayedObjects.count + (store.showMissionInnObjectsGroupPinOnMap ? missionInnCount : 0)
            case .both:
                return displayedLandmarks.count + displayedObjects.count
            }
        }()

        ZStack {
            HybridMapView(
                landmarks: displayedLandmarks,
                selectedLandmark: store.selectedLandmark,
                landmarkObjects: displayedObjects,
                selectedObject: store.selectedObject,
                showMissionInnObjectsGroup: store.showMissionInnObjectsGroupPinOnMap,
                missionInnCoordinate: store.missionInnCoordinate,
                missionInnObjectsCount: missionInnCount,
                mapLayer: store.mapLayer,
                userCoordinate: store.locationManager.userCoordinate,
                isSimulatedLocation: store.locationManager.isSimulatedLocation,
                yesterdaysPhotos: store.visibleYesterdaysPhotos,
                yesterdaysAerials: store.yesterdaysAerials,
                showHistoricalPhotos: store.showHistoricalPhotosOnMap,
                focusedPhotoId: store.focusedPhotoId,
                nearMeTrigger: store.nearMeCameraTrigger,
                fitFilteredTrigger: store.fitFilteredTrigger,
                focusTrigger: store.focusCoordinateTrigger,
                onSelectLandmark: { landmark in
                    dismissKeyboard()
                    tappedHistoricalPhoto = nil
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        store.selectLandmark(landmark, openDetail: false)
                    }
                },
                onSelectObject: { object in
                    dismissKeyboard()
                    tappedHistoricalPhoto = nil
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        store.selectObject(object, openDetail: false)
                    }
                },
                onSelectMissionInnCollection: {
                    dismissKeyboard()
                    tappedHistoricalPhoto = nil
                    store.showingMissionInnCollectionSheet = true
                },
                onSelectHistoricalPhoto: { photo in
                    dismissKeyboard()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        store.focusedPhotoId = photo.id
                        tappedHistoricalPhoto = photo
                    }
                }
            )
            .ignoresSafeArea(edges: .top)
            .ignoresSafeArea(.keyboard)

            // Top Search, Category Switcher & Active Filters Overlay
            VStack(spacing: 8) {
                MapSearchBar(
                    resultCount: visibleResultCount,
                    totalCount: store.allLandmarks.count + store.allLandmarkObjects.count,
                    isLoading: store.isLoadingData
                )
                mapContentCategoryBar
                ActiveFiltersBar()

                if let photosLm = store.photosLandmark,
                   store.loadingYesterdaysPhotos || !store.visibleYesterdaysPhotos.isEmpty || !store.yesterdaysAerials.isEmpty {
                    historicalPhotosBanner(for: photosLm)
                        .padding(.horizontal, 16)
                }

                Spacer()
            }
            .padding(.top, 8)

            // Right-Side Floating Map Controls
            VStack {
                Spacer()
                HStack {
                    if store.mapLayer == .osm {
                        Text("© OpenStreetMap contributors")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.leading, 12)
                    }
                    Spacer()
                    floatingMapControls
                        .padding(.trailing, 12)
                }
                .padding(.bottom, bottomControlsPadding)
            }
            .ignoresSafeArea(.keyboard)

            // Bottom Floating Preview Card (Selected Landmark, Object, or Historical Photo)
            VStack {
                Spacer()
                if let photo = tappedHistoricalPhoto {
                    historicalPhotoPreviewCard(photo)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let selectedObj = store.selectedObject {
                    objectPreviewCard(selectedObj)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let selected = store.selectedLandmark {
                    landmarkPreviewCard(selected)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .ignoresSafeArea(.keyboard)
        }
        .onChange(of: store.filters) { _, _ in
            tappedHistoricalPhoto = nil
        }
        .onChange(of: store.locationManager.lastErrorMessage) { _, newValue in
            if newValue != nil {
                showLocationAlert = true
            }
        }
        .onChange(of: store.locationManager.userCoordinate?.latitude) { _, newValue in
            if newValue != nil {
                store.sortOption = .distance
                store.nearMeCameraTrigger = UUID()
            }
        }
        .alert("Location Access", isPresented: $showLocationAlert) {
            Button("Simulate Downtown Riverside") {
                store.simulateDowntownRiversideAndZoom()
            }
            Button("Cancel", role: .cancel) {
                store.locationManager.lastErrorMessage = nil
            }
        } message: {
            Text(store.locationManager.lastErrorMessage ?? "Enable location services or simulate Downtown Riverside to test Near Me proximity features.")
        }
    }

    private var bottomControlsPadding: CGFloat {
        if tappedHistoricalPhoto != nil || store.selectedLandmark != nil || store.selectedObject != nil {
            return 170
        }
        return 18
    }

    private var mapContentCategoryBar: some View {
        HStack(spacing: 6) {
            ForEach(MapContentFilter.allCases) { mode in
                let isSelected = store.mapContentFilter == mode
                let activeTint: Color = (mode == .objectsOnly) ? HeritageTheme.objectTeal : HeritageTheme.orfOrange

                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        store.mapContentFilter = mode
                    }
                    if mode == .objectsOnly {
                        store.scheduleFitFilteredResults(delayMilliseconds: 150)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: mode.systemImage)
                            .font(.caption2.weight(.semibold))
                        Text(mode.shortLabel)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(isSelected ? .white : .primary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        isSelected ? AnyShapeStyle(activeTint) : AnyShapeStyle(.regularMaterial),
                        in: Capsule()
                    )
                    .shadow(color: .black.opacity(0.10), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    // MARK: - Floating Right-Side Controls

    private var floatingMapControls: some View {
        VStack(spacing: 10) {
            // Map Layer Switcher
            Menu {
                ForEach(MapLayerStyle.allCases) { layer in
                    Button {
                        store.mapLayer = layer
                    } label: {
                        Label(layer.rawValue, systemImage: store.mapLayer == layer ? "checkmark" : layer.systemImage)
                    }
                }
            } label: {
                Image(systemName: "square.2.layers.3d.top.filled")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 42, height: 42)
                    .background(.regularMaterial, in: Circle())
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
            }
            .accessibilityLabel("Change Map Style")

            // Near Me Location Button
            Button {
                store.locateNearMe()
            } label: {
                Group {
                    if store.locationManager.isLocating {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: store.locationManager.userCoordinate != nil ? "location.fill" : "location")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(store.locationManager.userCoordinate != nil ? .blue : .primary)
                    }
                }
                .frame(width: 42, height: 42)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Near Me")

            // Pin Color Legend
            Button {
                showLegend.toggle()
            } label: {
                Image(systemName: "info.circle")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 42, height: 42)
                    .background(.regularMaterial, in: Circle())
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showLegend) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pin Legend")
                        .font(.headline)
                    legendRow(color: HeritageTheme.orfOrange, title: "Riverside Landmark")
                    legendRow(color: HeritageTheme.objectTeal, title: "Landmark Object (CLO)")
                    legendRow(color: HeritageTheme.objectDelistedGray, title: "Former Site (Delisted)")
                    legendRow(color: HeritageTheme.orfInk, title: "Selected Pin")
                    legendRow(color: HeritageTheme.goldHighlight, title: "Yesterdays Historical Camera")
                }
                .padding()
                .presentationCompactAdaptation(.popover)
            }
        }
    }

    private func legendRow(color: Color, title: String) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 14, height: 14)
                .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
            Text(title)
                .font(.subheadline)
        }
    }

    // MARK: - Yesterdays Historical Photos Banner

    private func historicalPhotosBanner(for landmark: Landmark) -> some View {
        HStack(spacing: 8) {
            if store.loadingYesterdaysPhotos {
                ProgressView()
                    .controlSize(.mini)
                Text("Loading Yesterdays photos...")
                    .font(.caption.weight(.medium))
            } else {
                let visibleCount = store.visibleYesterdaysPhotos.count
                Image(systemName: "camera.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                if let total = store.yesterdaysTotalAvailable, total > visibleCount {
                    Text("\(visibleCount) of \(total) views")
                        .font(.caption.weight(.semibold))
                } else {
                    Text("\(visibleCount) historical view\(visibleCount == 1 ? "" : "s")")
                        .font(.caption.weight(.semibold))
                }
                Text("• \(landmark.name)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if !store.loadingYesterdaysPhotos {
                if store.hasMoreYesterdaysPhotos {
                    Button {
                        store.loadMoreYesterdaysPhotos()
                    } label: {
                        if store.loadingMoreYesterdaysPhotos {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            Text("More")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(HeritageTheme.amberDark, in: Capsule())
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(store.loadingMoreYesterdaysPhotos)
                }

                Button {
                    store.showHistoricalPhotosOnMap.toggle()
                } label: {
                    Image(systemName: store.showHistoricalPhotosOnMap ? "eye.fill" : "eye.slash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HeritageTheme.amberDark)
                }
                .buttonStyle(.plain)

                Button {
                    tappedHistoricalPhoto = nil
                    store.clearHistoricalPhotos()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.orange.opacity(0.4), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
    }

    // MARK: - Bottom Landmark Preview Card

    private func landmarkPreviewCard(_ landmark: Landmark) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                CachedRemoteImage(url: landmark.primaryThumbnailURL) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(.tertiarySystemFill))
                        .overlay {
                            Image(systemName: landmark.isNatureLandmark ? "leaf.fill" : "building.columns")
                                .foregroundStyle(.secondary)
                        }
                }
                .frame(width: 82, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        BadgePill(text: "#\(landmark.displayRef)")

                        if let year = landmark.year {
                            Text("Built \(String(year))")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }

                        if let dist = store.formattedDistance(for: landmark) {
                            BadgePill(
                                text: dist,
                                systemImage: "location.fill",
                                foreground: .blue,
                                background: Color.blue.opacity(0.12)
                            )
                        }

                        Spacer()

                        Button {
                            withAnimation(.snappy) {
                                store.selectedLandmark = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(landmark.name)
                        .font(.headline.weight(.bold))
                        .lineLimit(2)

                    if let address = landmark.address, !address.isEmpty {
                        Text(address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 6) {
                        if landmark.isNationalHistoricLandmark {
                            BadgePill(text: "NHL", systemImage: "star.fill")
                        }
                        if landmark.hasPlaque {
                            BadgePill(
                                text: "Plaque",
                                systemImage: "scroll.fill",
                                foreground: HeritageTheme.forest,
                                background: HeritageTheme.forest.opacity(0.12)
                            )
                        }
                        if let firstArch = landmark.architects.first {
                            Text(store.creatorsDirectory.info(for: firstArch).displayName)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(HeritageTheme.architectPurple)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(12)

            LandmarkActionBar(landmark: landmark)

            Button {
                store.openDetail(for: landmark)
            } label: {
                HStack {
                    Text("View Landmark Details")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(HeritageTheme.orfOrange)
            }
            .buttonStyle(.plain)
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }

    // MARK: - Bottom Landmark Object Preview Card

    private func objectPreviewCard(_ object: LandmarkObject) -> some View {
        let badgeColor = HeritageTheme.objectBadgeColor(for: object)

        return VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                if let urlStr = object.imageUrl, let url = URL(string: urlStr) {
                    CachedRemoteImage(url: url) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(badgeColor.opacity(0.14))
                            .overlay {
                                Image(systemName: object.sfSymbol)
                                    .font(.title2)
                                    .foregroundStyle(badgeColor)
                            }
                    }
                    .frame(width: 78, height: 78)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(badgeColor.opacity(0.14))
                        .overlay {
                            Image(systemName: object.sfSymbol)
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(badgeColor)
                        }
                        .frame(width: 78, height: 78)
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        BadgePill(
                            text: object.displayBadge,
                            foreground: .white,
                            background: badgeColor
                        )

                        if object.status == .delisted {
                            BadgePill(
                                text: "Former Site • Delisted",
                                foreground: HeritageTheme.objectDelistedGray,
                                background: HeritageTheme.objectDelistedGray.opacity(0.14)
                            )
                        } else if object.status == .missing {
                            BadgePill(
                                text: "Location Unknown",
                                foreground: HeritageTheme.objectMissingAmber,
                                background: HeritageTheme.objectMissingAmber.opacity(0.14)
                            )
                        } else if let year = object.year, !year.isEmpty {
                            Text(year)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }

                        if let dist = store.formattedDistance(for: object), object.status == .active {
                            BadgePill(
                                text: dist,
                                systemImage: "location.fill",
                                foreground: .blue,
                                background: Color.blue.opacity(0.12)
                            )
                        }

                        Spacer()

                        Button {
                            withAnimation(.snappy) {
                                store.selectedObject = nil
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(object.displayTitle)
                        .font(.headline.weight(.bold))
                        .lineLimit(2)

                    Text(object.locationSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .padding(12)

            Button {
                store.openDetail(for: object)
            } label: {
                HStack {
                    Text("View Object Details")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(badgeColor)
            }
            .buttonStyle(.plain)
        }
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }

    // MARK: - Bottom Historical Photo Preview Card

    private func historicalPhotoPreviewCard(_ photo: YesterdaysPhoto) -> some View {
        HStack(spacing: 12) {
            CachedRemoteImage(url: photo.thumbnailURL) {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(.tertiarySystemFill))
                    .overlay { Image(systemName: "photo").foregroundStyle(.secondary) }
            }
            .frame(width: 78, height: 78)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    BadgePill(
                        text: photo.dateDisplay ?? "Historical View",
                        systemImage: "camera.fill",
                        foreground: HeritageTheme.amberDark,
                        background: HeritageTheme.amberTint
                    )
                    if !photo.compassLabel.isEmpty {
                        BadgePill(
                            text: photo.compassLabel,
                            systemImage: "safari",
                            foreground: .secondary,
                            background: Color(.tertiarySystemFill)
                        )
                    }
                    Spacer()
                    Button {
                        withAnimation(.snappy) {
                            tappedHistoricalPhoto = nil
                            store.focusedPhotoId = nil
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Text(photo.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                if let url = photo.webURL {
                    Link(destination: url) {
                        Label("View on Yesterdays.today", systemImage: "arrow.up.right.square")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(HeritageTheme.terracotta)
                    }
                }
            }
        }
        .padding(12)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.orange.opacity(0.45), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }
}

/// Isolated search bar with local input state and short debounce so typing never triggers
/// synchronous MapKit annotation diffs on every single keystroke.
private struct MapSearchBar: View {
    @Environment(LandmarksStore.self) private var store
    let resultCount: Int
    let totalCount: Int
    let isLoading: Bool

    @State private var searchInput: String = ""

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("Search Riverside landmarks...", text: $searchInput)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit {
                        store.filters.searchQuery = searchInput
                        store.scheduleFitFilteredResults(delayMilliseconds: 100)
                    }

                if !searchInput.isEmpty {
                    Button {
                        searchInput = ""
                        store.filters.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                if isLoading && totalCount == 0 {
                    ProgressView()
                        .controlSize(.mini)
                } else {
                    Text("\(resultCount)")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(HeritageTheme.amberDark)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(HeritageTheme.amberTint, in: Capsule())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)

            Button {
                store.showingFilterSheet = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "line.3.horizontal.decrease.circle.fill")
                        .font(.title2)
                        .foregroundStyle(store.filters.activeFilterCount > 0 ? HeritageTheme.terracotta : .primary)
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)

                    if store.filters.activeFilterCount > 0 {
                        Text("\(store.filters.activeFilterCount)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(HeritageTheme.terracotta, in: Capsule())
                            .offset(x: 4, y: -4)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Filters and Timeline")
        }
        .padding(.horizontal, 16)
        .onAppear {
            if searchInput != store.filters.searchQuery {
                searchInput = store.filters.searchQuery
            }
        }
        .onChange(of: store.filters.searchQuery) { _, newValue in
            if searchInput != newValue {
                searchInput = newValue
            }
        }
        .task(id: searchInput) {
            if searchInput.isEmpty {
                store.filters.searchQuery = ""
                return
            }
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled else { return }
            if store.filters.searchQuery != searchInput {
                store.filters.searchQuery = searchInput
            }
        }
    }
}
