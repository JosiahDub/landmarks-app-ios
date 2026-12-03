import Foundation
import CoreLocation
import Observation

enum AppTab: String, Hashable, CaseIterable {
    case map
    case list
    case explore
}

struct CreatorSummary: Identifiable, Hashable, Sendable {
    var id: String { info.displayName }
    let info: ArchitectInfo
    let count: Int
    let roles: [String]
}

struct StyleSummary: Identifiable, Hashable, Sendable {
    var id: String { info.key }
    let info: ArchitectureStyleInfo
    let count: Int
}

struct DistrictSummary: Identifiable, Hashable, Sendable {
    var id: String { info.name }
    let info: HistoricDistrictInfo
    let count: Int
}

struct EraSummary: Identifiable, Hashable, Sendable {
    var id: String { era.id }
    let era: HistoricalEra
    let count: Int
}

/// Precomputed lowercase index built once off the main thread for instant (< 0.1ms) search & filtering.
private struct LandmarkSearchIndex: Sendable {
    let landmark: Landmark
    let searchBlob: String
    let creatorAliases: Set<String>
    let lowerStyles: Set<String>
    let lowerDistricts: Set<String>
    let hasPhoto: Bool
}

private struct LoadedDataset: Sendable {
    let landmarks: [Landmark]
    let creatorsDirectory: CreatorsDirectory
    let searchIndex: [LandmarkSearchIndex]
    let creatorSummaries: [CreatorSummary]
    let styleSummaries: [StyleSummary]
    let districtSummaries: [DistrictSummary]
    let eraSummaries: [EraSummary]
    let natureLandmarks: [Landmark]
}

@MainActor
@Observable
final class LandmarksStore {
    private(set) var allLandmarks: [Landmark] = []
    private(set) var creatorsDirectory: CreatorsDirectory
    let locationManager: LocationManager

    private(set) var isLoadingData: Bool = false
    private(set) var creatorSummaries: [CreatorSummary] = []
    private(set) var styleSummaries: [StyleSummary] = []
    private(set) var districtSummaries: [DistrictSummary] = []
    private(set) var eraSummaries: [EraSummary] = []
    private(set) var natureLandmarks: [Landmark] = []

    @ObservationIgnored
    private var searchIndex: [LandmarkSearchIndex] = []
    @ObservationIgnored
    private var hasLoadedData: Bool = false

    var selectedTab: AppTab = .map
    var mapLayer: MapLayerStyle = .standard
    var filters = FilterState() {
        didSet {
            if filters != oldValue {
                selectedLandmark = nil
                clearHistoricalPhotos()
                let isTypingSearch = filters.searchQuery != oldValue.searchQuery
                if showingFilterSheet {
                    pendingFitAfterFilterSheet = true
                } else {
                    // ~1.0s total after user stops typing (140ms input debounce + 850ms here),
                    // or a quick 350ms settle for chip/Explore filter taps.
                    scheduleFitFilteredResults(delayMilliseconds: isTypingSearch ? 850 : 350)
                }
            }
        }
    }
    var sortOption: LandmarkSortOption = .number

    // Selection & Presentation State
    var selectedLandmark: Landmark?
    var detailLandmark: Landmark?
    var selectedCreatorName: String?
    var selectedStyleKey: String?
    var showingFilterSheet: Bool = false {
        didSet {
            if oldValue && !showingFilterSheet && pendingFitAfterFilterSheet {
                pendingFitAfterFilterSheet = false
                scheduleFitFilteredResults(delayMilliseconds: 250)
            }
        }
    }

    // Map camera triggers
    var nearMeCameraTrigger: UUID?
    var fitFilteredTrigger: UUID?
    var focusCoordinateTrigger: (id: UUID, coordinate: CLLocationCoordinate2D, spanDelta: Double)?

    // Yesterdays.today georeferenced historical photos state (paginated at 15 per batch)
    var photosLandmark: Landmark?
    var yesterdaysPhotos: [YesterdaysPhoto] = []
    var yesterdaysAerials: [YesterdaysAerialPolygon] = []
    var yesterdaysVisibleLimit: Int = YesterdaysService.pageSize
    var yesterdaysTotalAvailable: Int?
    var yesterdaysNextPageUrl: String?
    var loadingYesterdaysPhotos: Bool = false
    var loadingMoreYesterdaysPhotos: Bool = false
    var showHistoricalPhotosOnMap: Bool = true
    var focusedPhotoId: Int?

    var visibleYesterdaysPhotos: [YesterdaysPhoto] {
        Array(yesterdaysPhotos.prefix(yesterdaysVisibleLimit))
    }

    var hasMoreYesterdaysPhotos: Bool {
        yesterdaysPhotos.count > yesterdaysVisibleLimit || yesterdaysNextPageUrl != nil
    }

    @ObservationIgnored
    private var photosTask: Task<Void, Never>?
    @ObservationIgnored
    private var loadMorePhotosTask: Task<Void, Never>?
    @ObservationIgnored
    private var fitFilteredTask: Task<Void, Never>?
    @ObservationIgnored
    private var pendingFitAfterFilterSheet: Bool = false

    /// Synchronous init (used by previews and unit tests)
    init(
        landmarks: [Landmark] = DataLoader.loadLandmarks(),
        creatorsDirectory: CreatorsDirectory = .shared,
        locationManager: LocationManager? = nil
    ) {
        self.creatorsDirectory = creatorsDirectory
        self.locationManager = locationManager ?? LocationManager()
        let dataset = Self.buildDataset(landmarks: landmarks, creatorsDirectory: creatorsDirectory)
        self.apply(dataset)
        self.hasLoadedData = true
    }

    /// Lightweight init for instant app startup; call `loadDataIfNeeded()` in `.task`.
    init(deferredLoad: Bool, locationManager: LocationManager? = nil) {
        self.creatorsDirectory = CreatorsDirectory(records: [])
        self.locationManager = locationManager ?? LocationManager()
        self.isLoadingData = deferredLoad
        if !deferredLoad {
            let dir = CreatorsDirectory.shared
            let lms = DataLoader.loadLandmarks()
            let dataset = Self.buildDataset(landmarks: lms, creatorsDirectory: dir)
            self.apply(dataset)
            self.hasLoadedData = true
        }
    }

    func loadDataIfNeeded() async {
        guard !hasLoadedData else { return }
        isLoadingData = true
        let dataset = await Task.detached(priority: .userInitiated) {
            let creators = DataLoader.loadCreators()
            let directory = CreatorsDirectory(records: creators)
            let landmarks = DataLoader.loadLandmarks()
            return Self.buildDataset(landmarks: landmarks, creatorsDirectory: directory)
        }.value

        apply(dataset)
        hasLoadedData = true
        isLoadingData = false
    }

    private func apply(_ dataset: LoadedDataset) {
        self.creatorsDirectory = dataset.creatorsDirectory
        self.allLandmarks = dataset.landmarks
        self.searchIndex = dataset.searchIndex
        self.creatorSummaries = dataset.creatorSummaries
        self.styleSummaries = dataset.styleSummaries
        self.districtSummaries = dataset.districtSummaries
        self.eraSummaries = dataset.eraSummaries
        self.natureLandmarks = dataset.natureLandmarks
    }

    private nonisolated static func buildDataset(
        landmarks: [Landmark],
        creatorsDirectory: CreatorsDirectory
    ) -> LoadedDataset {
        var index: [LandmarkSearchIndex] = []
        index.reserveCapacity(landmarks.count)

        var creatorMap: [String: (ids: Set<String>, roles: Set<String>)] = [:]
        var styleCounts: [String: Int] = [:]
        var districtCounts: [String: Int] = [:]
        var natureList: [Landmark] = []

        func recordCreator(_ rawName: String, role: String, landmarkId: String) {
            let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let info = creatorsDirectory.info(for: trimmed)
            let canonical = info.displayName
            var entry = creatorMap[canonical] ?? (ids: [], roles: [])
            entry.ids.insert(landmarkId)
            entry.roles.insert(role)
            creatorMap[canonical] = entry
        }

        for lm in landmarks {
            var parts: [String] = [lm.name, lm.displayRef, lm.description]
            if let hn = lm.historicName { parts.append(hn) }
            if let tn = lm.allTags["name"] { parts.append(tn) }
            if let addr = lm.address { parts.append(addr) }
            if let web = lm.website { parts.append(web) }
            if let wd = lm.wikidataDescription { parts.append(wd) }

            var creatorAliasSet = Set<String>()
            for raw in lm.allCreators {
                let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !lower.isEmpty {
                    creatorAliasSet.insert(lower)
                    parts.append(raw)
                    let info = creatorsDirectory.info(for: raw)
                    creatorAliasSet.formUnion(info.aliases)
                    parts.append(info.displayName)
                    if let wn = info.wikidataName { parts.append(wn) }
                    if let firm = info.firm { parts.append(firm) }
                }
            }

            var styleSet = Set<String>()
            for s in lm.architectureStyles {
                styleSet.insert(s.lowercased())
                parts.append(s)
                parts.append(ArchitecturalStylesCatalog.info(for: s).name)
                styleCounts[s, default: 0] += 1
            }

            var districtSet = Set<String>()
            for d in lm.historicDistricts {
                districtSet.insert(d.lowercased())
                parts.append(d)
                districtCounts[d, default: 0] += 1
            }

            index.append(LandmarkSearchIndex(
                landmark: lm,
                searchBlob: parts.joined(separator: "\n").lowercased(),
                creatorAliases: creatorAliasSet,
                lowerStyles: styleSet,
                lowerDistricts: districtSet,
                hasPhoto: lm.primaryThumbnailURL != nil
            ))

            for a in lm.architects { recordCreator(a, role: "Architect", landmarkId: lm.id) }
            for p in lm.planners { recordCreator(p, role: "Urban Planner", landmarkId: lm.id) }
            for e in lm.structuralEngineers { recordCreator(e, role: "Structural Engineer", landmarkId: lm.id) }
            for d in lm.designers { recordCreator(d, role: "Designer", landmarkId: lm.id) }
            for b in lm.builders { recordCreator(b, role: "Builder", landmarkId: lm.id) }

            if lm.isNatureLandmark {
                natureList.append(lm)
            }
        }

        let creatorSummaries = creatorMap.map { canonical, data in
            CreatorSummary(
                info: creatorsDirectory.info(for: canonical),
                count: data.ids.count,
                roles: data.roles.sorted()
            )
        }
        .sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.info.displayName.localizedCaseInsensitiveCompare($1.info.displayName) == .orderedAscending
        }

        let styleSummaries = styleCounts.map { key, count in
            StyleSummary(info: ArchitecturalStylesCatalog.info(for: key), count: count)
        }
        .sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.info.name.localizedCaseInsensitiveCompare($1.info.name) == .orderedAscending
        }

        let districtSummaries = districtCounts.map { name, count in
            DistrictSummary(info: HistoricDistrictsCatalog.info(for: name), count: count)
        }
        .sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.info.name.localizedCaseInsensitiveCompare($1.info.name) == .orderedAscending
        }

        let eraSummaries = HistoricalEra.all.map { era in
            let count = landmarks.filter { lm in
                guard let y = lm.year else { return false }
                return y >= era.minYear && y <= era.maxYear
            }.count
            return EraSummary(era: era, count: count)
        }

        natureList.sort { $0.refNumber < $1.refNumber }

        return LoadedDataset(
            landmarks: landmarks,
            creatorsDirectory: creatorsDirectory,
            searchIndex: index,
            creatorSummaries: creatorSummaries,
            styleSummaries: styleSummaries,
            districtSummaries: districtSummaries,
            eraSummaries: eraSummaries,
            natureLandmarks: natureList
        )
    }

    // MARK: - Distance

    func distanceMiles(for landmark: Landmark) -> Double? {
        locationManager.distanceMiles(to: landmark)
    }

    func formattedDistance(for landmark: Landmark) -> String? {
        guard let miles = distanceMiles(for: landmark) else { return nil }
        if miles < 0.1 {
            let feet = Int((miles * 5280).rounded())
            return "\(feet) ft"
        }
        return String(format: "%.1f mi", miles)
    }

    // MARK: - Filtering & Sorting

    var filteredLandmarks: [Landmark] {
        let query = filters.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Fast path when no filters are active
        if !filters.isFiltering {
            return sortLandmarks(allLandmarks)
        }

        let targetCreatorAliases: [Set<String>] = filters.selectedArchitects.map { target in
            var aliases = creatorsDirectory.info(for: target).aliases
            aliases.insert(target.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
            return aliases
        }
        let targetStyles = Set(filters.selectedStyles.map { $0.lowercased() })
        let targetDistricts = Set(filters.selectedDistricts.map { $0.lowercased() })

        var matched: [Landmark] = []
        matched.reserveCapacity(searchIndex.count)

        for entry in searchIndex {
            let lm = entry.landmark

            if !query.isEmpty && !entry.searchBlob.contains(query) {
                continue
            }

            if !targetCreatorAliases.isEmpty {
                let hasCreator = targetCreatorAliases.contains { !entry.creatorAliases.isDisjoint(with: $0) }
                if !hasCreator { continue }
            }

            if !targetStyles.isEmpty && entry.lowerStyles.isDisjoint(with: targetStyles) {
                continue
            }

            if !targetDistricts.isEmpty && entry.lowerDistricts.isDisjoint(with: targetDistricts) {
                continue
            }

            if let minY = filters.yearMin {
                guard let year = lm.year, year >= minY else { continue }
            }
            if let maxY = filters.yearMax {
                guard let year = lm.year, year <= maxY else { continue }
            }

            if filters.hasImageOnly && !entry.hasPhoto {
                continue
            }

            if filters.openToPublicOnly && lm.openToPublic != true {
                continue
            }

            matched.append(lm)
        }

        return sortLandmarks(matched)
    }

    private func sortLandmarks(_ items: [Landmark]) -> [Landmark] {
        switch sortOption {
        case .number:
            return items.sorted { $0.refNumber < $1.refNumber }
        case .name:
            return items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .yearOldest:
            return items.sorted { ($0.year ?? Int.max) < ($1.year ?? Int.max) }
        case .yearNewest:
            return items.sorted { ($0.year ?? Int.min) > ($1.year ?? Int.min) }
        case .distance:
            guard let userCoord = locationManager.userCoordinate else {
                return items.sorted { $0.refNumber < $1.refNumber }
            }
            return items.sorted { a, b in
                LocationManager.distanceMiles(from: userCoord, to: a.coordinate)
                    < LocationManager.distanceMiles(from: userCoord, to: b.coordinate)
            }
        }
    }

    // MARK: - Queries for Detail Modals

    func landmarks(forCreator creatorName: String) -> [Landmark] {
        var targetAliases = creatorsDirectory.info(for: creatorName).aliases
        targetAliases.insert(creatorName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())

        return searchIndex
            .filter { !$0.creatorAliases.isDisjoint(with: targetAliases) }
            .map(\.landmark)
            .sorted { $0.refNumber < $1.refNumber }
    }

    func landmarks(forStyle styleKey: String) -> [Landmark] {
        let lower = styleKey.lowercased()
        return searchIndex
            .filter { $0.lowerStyles.contains(lower) }
            .map(\.landmark)
            .sorted { $0.refNumber < $1.refNumber }
    }

    // MARK: - User Actions

    func selectLandmark(_ landmark: Landmark?, openDetail: Bool = false) {
        fitFilteredTask?.cancel()
        selectedLandmark = landmark
        if let landmark {
            focusCoordinateTrigger = (UUID(), landmark.coordinate, 0.012)
            if openDetail {
                detailLandmark = landmark
            }
            if let qId = landmark.wikidata, !qId.isEmpty {
                loadYesterdaysPhotos(for: landmark)
            }
        }
    }

    func scheduleFitFilteredResults(delayMilliseconds: Int = 850) {
        fitFilteredTask?.cancel()
        fitFilteredTask = Task {
            if delayMilliseconds > 0 {
                try? await Task.sleep(for: .milliseconds(delayMilliseconds))
            }
            guard !Task.isCancelled else { return }
            self.fitFilteredTrigger = UUID()
        }
    }

    func openDetail(for landmark: Landmark) {
        selectLandmark(landmark, openDetail: true)
    }

    func focusHistoricalPhotoOnMap(_ photo: YesterdaysPhoto) {
        focusedPhotoId = photo.id
        showHistoricalPhotosOnMap = true
        detailLandmark = nil
        selectedTab = .map
        focusCoordinateTrigger = (UUID(), photo.coordinate, 0.004)
    }

    func clearHistoricalPhotos() {
        photosTask?.cancel()
        loadMorePhotosTask?.cancel()
        photosLandmark = nil
        yesterdaysPhotos = []
        yesterdaysAerials = []
        yesterdaysVisibleLimit = YesterdaysService.pageSize
        yesterdaysTotalAvailable = nil
        yesterdaysNextPageUrl = nil
        focusedPhotoId = nil
        loadingYesterdaysPhotos = false
        loadingMoreYesterdaysPhotos = false
    }

    private func loadYesterdaysPhotos(for landmark: Landmark) {
        guard photosLandmark?.id != landmark.id else { return }
        photosTask?.cancel()
        loadMorePhotosTask?.cancel()
        photosLandmark = landmark
        focusedPhotoId = nil
        yesterdaysVisibleLimit = YesterdaysService.pageSize
        yesterdaysTotalAvailable = nil
        yesterdaysNextPageUrl = nil
        loadingMoreYesterdaysPhotos = false

        guard let wikidata = landmark.wikidata, !wikidata.isEmpty else {
            yesterdaysPhotos = []
            yesterdaysAerials = []
            loadingYesterdaysPhotos = false
            return
        }

        loadingYesterdaysPhotos = true
        photosTask = Task {
            let result = await YesterdaysService.shared.fetchPhotos(for: wikidata)
            guard !Task.isCancelled else { return }
            self.yesterdaysPhotos = result.photos
            self.yesterdaysAerials = result.aerials
            self.yesterdaysTotalAvailable = result.totalAvailablePhotos
            self.yesterdaysNextPageUrl = result.nextGeoPageUrl
            self.loadingYesterdaysPhotos = false
        }
    }

    func loadMoreYesterdaysPhotos() {
        guard hasMoreYesterdaysPhotos, !loadingMoreYesterdaysPhotos else { return }
        let nextLimit = yesterdaysVisibleLimit + YesterdaysService.pageSize

        // If we already have enough cached items locally, reveal the next 15 immediately
        if yesterdaysPhotos.count >= nextLimit || yesterdaysNextPageUrl == nil {
            yesterdaysVisibleLimit = nextLimit
            return
        }

        guard let wikidata = photosLandmark?.wikidata, !wikidata.isEmpty else { return }
        loadingMoreYesterdaysPhotos = true
        loadMorePhotosTask?.cancel()
        loadMorePhotosTask = Task {
            let updated = await YesterdaysService.shared.fetchMorePhotos(for: wikidata)
            guard !Task.isCancelled else { return }
            self.yesterdaysPhotos = updated.photos
            self.yesterdaysAerials = updated.aerials
            self.yesterdaysTotalAvailable = updated.totalAvailablePhotos
            self.yesterdaysNextPageUrl = updated.nextGeoPageUrl
            self.yesterdaysVisibleLimit = nextLimit
            self.loadingMoreYesterdaysPhotos = false
        }
    }

    func filterByCreator(_ creator: String, jumpToMap: Bool = true) {
        selectedLandmark = nil
        clearHistoricalPhotos()
        let canonical = creatorsDirectory.info(for: creator).displayName
        if !filters.selectedArchitects.contains(canonical) {
            filters.selectedArchitects.append(canonical)
        }
        selectedCreatorName = nil
        detailLandmark = nil
        if jumpToMap {
            selectedTab = .map
        }
    }

    func filterByStyle(_ styleKey: String, jumpToMap: Bool = true) {
        selectedLandmark = nil
        clearHistoricalPhotos()
        if !filters.selectedStyles.contains(where: { $0.caseInsensitiveCompare(styleKey) == .orderedSame }) {
            filters.selectedStyles.append(styleKey)
        }
        selectedStyleKey = nil
        detailLandmark = nil
        if jumpToMap {
            selectedTab = .map
        }
    }

    func filterByDistrict(_ district: String, jumpToMap: Bool = true) {
        selectedLandmark = nil
        clearHistoricalPhotos()
        if !filters.selectedDistricts.contains(where: { $0.caseInsensitiveCompare(district) == .orderedSame }) {
            filters.selectedDistricts.append(district)
        }
        detailLandmark = nil
        if jumpToMap {
            selectedTab = .map
        }
    }

    func filterByEra(_ era: HistoricalEra, jumpToMap: Bool = true) {
        selectedLandmark = nil
        clearHistoricalPhotos()
        filters.yearMin = era.minYear
        filters.yearMax = era.maxYear
        if jumpToMap {
            selectedTab = .map
        }
    }

    func removeCreatorFilter(_ creator: String) {
        filters.selectedArchitects.removeAll { $0 == creator }
    }

    func removeStyleFilter(_ style: String) {
        filters.selectedStyles.removeAll { $0 == style }
    }

    func removeDistrictFilter(_ district: String) {
        filters.selectedDistricts.removeAll { $0 == district }
    }

    func clearYearFilter() {
        filters.yearMin = nil
        filters.yearMax = nil
    }

    func locateNearMe() {
        locationManager.requestLocation()
        if locationManager.userCoordinate != nil {
            sortOption = .distance
            nearMeCameraTrigger = UUID()
        }
    }

    func simulateDowntownRiversideAndZoom() {
        locationManager.simulateDowntownRiverside()
        sortOption = .distance
        nearMeCameraTrigger = UUID()
    }
}
