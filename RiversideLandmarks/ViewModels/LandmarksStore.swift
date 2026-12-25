import Foundation
import CoreLocation
import Observation

enum AppTab: String, Hashable, CaseIterable {
    case home
    case map
    case landmarks
    case saved
}

enum BrowseSubTab: String, CaseIterable, Identifiable {
    case list = "Landmarks"
    case objects = "Objects"
    case explore = "Explore"
    var id: String { rawValue }
}

enum ExplorerCategory: String, CaseIterable, Identifiable {
    case creators = "Creators"
    case styles = "Styles"
    case districts = "Districts"
    case eras = "Eras"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .creators: return "person.2.fill"
        case .styles: return "building.columns.fill"
        case .districts: return "map.fill"
        case .eras: return "clock.fill"
        }
    }
}

struct DidYouKnowFact: Identifiable, Hashable {
    let id: String
    let landmarkRef: Int
    let text: String

    static let curated: [DidYouKnowFact] = [
        DidYouKnowFact(
            id: "ridgecourt",
            landmarkRef: 91,
            text: "Riverside City Landmark #91, Ridgecourt, was built in 1913 for a piano dealer—and its patio was designed in the shape of a grand piano."
        ),
        DidYouKnowFact(
            id: "parent-orange",
            landmarkRef: 16,
            text: "Riverside City Landmark #16, the Parent Washington Navel Orange Tree, was planted by Eliza Tibbets in 1873 and launched Southern California's multi-billion-dollar citrus industry."
        ),
        DidYouKnowFact(
            id: "mission-inn",
            landmarkRef: 1,
            text: "Riverside City Landmark #1, the Mission Inn, grew over three decades through the combined visions of Arthur B. Benton, Myron Hunt, G. Stanley Wilson, and Peter J. Weber."
        ),
        DidYouKnowFact(
            id: "ywca",
            landmarkRef: 18,
            text: "Riverside City Landmark #18, the Former YWCA (now the Riverside Art Museum), was designed in 1929 by Julia Morgan—California's first licensed female architect."
        ),
        DidYouKnowFact(
            id: "evergreen",
            landmarkRef: 24,
            text: "Riverside City Landmark #24, Evergreen Memorial Historic Cemetery, is the resting place of many of Riverside's founders and early citrus pioneers."
        ),
    ]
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
    let landmarkObjects: [LandmarkObject]
    let creatorsDirectory: CreatorsDirectory
    let districtsDirectory: DistrictsDirectory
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
    private(set) var allLandmarkObjects: [LandmarkObject] = []
    private(set) var creatorsDirectory: CreatorsDirectory
    private(set) var districtsDirectory: DistrictsDirectory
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

    var selectedTab: AppTab = .home
    var browseSubTab: BrowseSubTab = .list
    var explorerCategory: ExplorerCategory = .creators
    var mapLayer: MapLayerStyle = .standard
    var mapContentFilter: MapContentFilter = .both {
        didSet {
            if mapContentFilter != oldValue {
                if mapContentFilter == .objectsOnly {
                    selectedLandmark = nil
                    clearHistoricalPhotos()
                } else if mapContentFilter == .landmarksOnly {
                    selectedObject = nil
                }
            }
        }
    }

    // Persisted user collections (Visited, Favorites, Custom Routes)
    private static let visitedDefaultsKey = "orf.visitedLandmarkIds"
    private static let favoritesDefaultsKey = "orf.favoriteLandmarkIds"
    private static let legacyRouteDefaultsKey = "orf.routeLandmarkIds"
    private static let customRoutesDefaultsKey = "orf.customRoutes"

    private static func loadInitialCustomRoutes() -> [CustomRoute] {
        if let data = UserDefaults.standard.data(forKey: customRoutesDefaultsKey),
           let decoded = try? JSONDecoder().decode([CustomRoute].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        let legacyIds = UserDefaults.standard.stringArray(forKey: legacyRouteDefaultsKey) ?? []
        return [CustomRoute(name: "My Route", landmarkIds: legacyIds)]
    }

    var visitedIds: Set<String> = Set(UserDefaults.standard.stringArray(forKey: LandmarksStore.visitedDefaultsKey) ?? []) {
        didSet {
            UserDefaults.standard.set(Array(visitedIds), forKey: Self.visitedDefaultsKey)
        }
    }

    var favoriteIds: Set<String> = Set(UserDefaults.standard.stringArray(forKey: LandmarksStore.favoritesDefaultsKey) ?? []) {
        didSet {
            UserDefaults.standard.set(Array(favoriteIds), forKey: Self.favoritesDefaultsKey)
        }
    }

    var customRoutes: [CustomRoute] = LandmarksStore.loadInitialCustomRoutes() {
        didSet {
            if let data = try? JSONEncoder().encode(customRoutes) {
                UserDefaults.standard.set(data, forKey: Self.customRoutesDefaultsKey)
            }
            if let primary = customRoutes.first {
                UserDefaults.standard.set(primary.landmarkIds, forKey: Self.legacyRouteDefaultsKey)
            }
        }
    }

    var selectedCustomRouteId: UUID? = nil

    var activeCustomRoute: CustomRoute {
        if let id = selectedCustomRouteId, let match = customRoutes.first(where: { $0.id == id }) {
            return match
        }
        return customRoutes.first ?? CustomRoute(name: "My Route")
    }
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
    var selectedObject: LandmarkObject?
    var detailObject: LandmarkObject?
    var showingMissionInnCollectionSheet: Bool = false
    var objectFilter: LandmarkObjectFilter = .all
    var objectSearchQuery: String = ""
    var selectedCreatorName: String?
    var selectedStyleKey: String?
    var selectedDistrictName: String?
    var showingAboutSheet: Bool = false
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
    @ObservationIgnored
    private var baseLandmarks: [Landmark] = []
    @ObservationIgnored
    private var baseLandmarkObjects: [LandmarkObject] = []
    @ObservationIgnored
    private var baseCreators: [CreatorRecord] = []
    @ObservationIgnored
    private var baseDistricts: [HistoricDistrictInfo] = []

    private(set) var isSyncingSheets: Bool = false
    private(set) var lastSheetsSyncDate: Date?

    /// Synchronous init (used by previews and unit tests)
    init(
        landmarks: [Landmark] = DataLoader.loadLandmarks(),
        landmarkObjects: [LandmarkObject] = DataLoader.loadLandmarkObjects(),
        creatorsDirectory: CreatorsDirectory = .shared,
        districtsDirectory: DistrictsDirectory = .shared,
        locationManager: LocationManager? = nil
    ) {
        self.creatorsDirectory = creatorsDirectory
        self.districtsDirectory = districtsDirectory
        self.locationManager = locationManager ?? LocationManager()
        self.baseLandmarks = landmarks
        self.baseLandmarkObjects = landmarkObjects
        self.baseCreators = creatorsDirectory.allRecords
        self.baseDistricts = districtsDirectory.allRecords
        let dataset = Self.buildDataset(
            landmarks: landmarks,
            landmarkObjects: landmarkObjects,
            creatorsDirectory: creatorsDirectory,
            districtsDirectory: districtsDirectory
        )
        self.apply(dataset)
        self.hasLoadedData = true
    }

    /// Lightweight init for instant app startup; call `loadDataIfNeeded()` in `.task`.
    init(deferredLoad: Bool, locationManager: LocationManager? = nil) {
        self.creatorsDirectory = CreatorsDirectory(records: [])
        self.districtsDirectory = DistrictsDirectory(records: [])
        self.locationManager = locationManager ?? LocationManager()
        self.isLoadingData = deferredLoad
        if !deferredLoad {
            let dir = CreatorsDirectory.shared
            let dDir = DistrictsDirectory.shared
            let lms = DataLoader.loadLandmarks()
            let objs = DataLoader.loadLandmarkObjects()
            self.baseLandmarks = lms
            self.baseLandmarkObjects = objs
            self.baseCreators = dir.allRecords
            self.baseDistricts = dDir.allRecords
            let dataset = Self.buildDataset(
                landmarks: lms,
                landmarkObjects: objs,
                creatorsDirectory: dir,
                districtsDirectory: dDir
            )
            self.apply(dataset)
            self.hasLoadedData = true
        }
    }

    func loadDataIfNeeded() async {
        guard !hasLoadedData else { return }
        isLoadingData = true

        async let cachedRemoteTask = RemoteDatasetSyncService.shared.loadCachedDataset()
        async let cachedSheetsTask = GoogleSheetsSyncService.shared.loadCachedSnapshot()
        let (cachedRemote, cachedSnapshot) = await (cachedRemoteTask, cachedSheetsTask)

        let (baseLms, baseObjs, baseCrs, baseDists, dataset) = await Task.detached(priority: .userInitiated) {
            let bundledCreators = DataLoader.loadCreators()
            let bundledDistricts = DataLoader.loadHistoricDistricts()
            let bundledLandmarks = DataLoader.loadLandmarks()
            let bundledObjects = DataLoader.loadLandmarkObjects()

            let landmarks = (cachedRemote?.landmarks.flatMap { $0.isEmpty ? nil : $0 }) ?? bundledLandmarks
            let objects = (cachedRemote?.landmarkObjects.flatMap { $0.isEmpty ? nil : $0 }) ?? bundledObjects
            let creators = (cachedRemote?.creators.flatMap { $0.isEmpty ? nil : $0 }) ?? bundledCreators
            let districts = cachedRemote?.historicDistricts ?? bundledDistricts

            let merged = Self.merge(
                landmarks: landmarks,
                landmarkObjects: objects,
                creators: creators,
                districts: districts,
                with: cachedSnapshot
            )
            return (landmarks, objects, creators, districts, merged)
        }.value

        self.baseLandmarks = baseLms
        self.baseLandmarkObjects = baseObjs
        self.baseCreators = baseCrs
        self.baseDistricts = baseDists
        self.lastSheetsSyncDate = cachedSnapshot?.fetchedAt ?? cachedRemote?.fetchedAt
        apply(dataset)
        hasLoadedData = true
        isLoadingData = false

        // Non-blocking background sync from GitHub Raw JSON + Google Sheets
        Task {
            await self.refreshFromGoogleSheets(force: false)
        }
    }

    func refreshFromGoogleSheets(force: Bool = true) async {
        guard hasLoadedData, !isSyncingSheets else { return }
        isSyncingSheets = true
        defer { isSyncingSheets = false }

        async let remoteTask = RemoteDatasetSyncService.shared.sync(force: force)
        async let sheetsTask = GoogleSheetsSyncService.shared.sync(force: force)
        let (remoteDataset, sheetsSnapshot) = await (remoteTask, sheetsTask)

        guard remoteDataset != nil || sheetsSnapshot != nil else {
            return
        }

        if let remoteLandmarks = remoteDataset?.landmarks, !remoteLandmarks.isEmpty {
            self.baseLandmarks = remoteLandmarks
        }
        if let remoteObjects = remoteDataset?.landmarkObjects, !remoteObjects.isEmpty {
            self.baseLandmarkObjects = remoteObjects
        }
        if let remoteCreators = remoteDataset?.creators, !remoteCreators.isEmpty {
            self.baseCreators = remoteCreators
        }
        if let remoteDistricts = remoteDataset?.historicDistricts {
            self.baseDistricts = remoteDistricts
        }

        let effectiveSheets: SheetsSyncSnapshot?
        if let sheetsSnapshot {
            effectiveSheets = sheetsSnapshot
        } else {
            effectiveSheets = await GoogleSheetsSyncService.shared.loadCachedSnapshot()
        }

        let baseLms = self.baseLandmarks
        let baseObjs = self.baseLandmarkObjects
        let baseCrs = self.baseCreators
        let baseDists = self.baseDistricts
        let dataset = await Task.detached(priority: .userInitiated) {
            Self.merge(
                landmarks: baseLms,
                landmarkObjects: baseObjs,
                creators: baseCrs,
                districts: baseDists,
                with: effectiveSheets
            )
        }.value

        apply(dataset)
        lastSheetsSyncDate = sheetsSnapshot?.fetchedAt ?? remoteDataset?.fetchedAt
    }

    private nonisolated static func merge(
        landmarks: [Landmark],
        landmarkObjects: [LandmarkObject],
        creators: [CreatorRecord],
        districts: [HistoricDistrictInfo],
        with snapshot: SheetsSyncSnapshot?
    ) -> LoadedDataset {
        let baseDistrictsDir = DistrictsDirectory(records: districts)
        guard let snapshot else {
            return buildDataset(
                landmarks: landmarks,
                landmarkObjects: landmarkObjects,
                creatorsDirectory: CreatorsDirectory(records: creators),
                districtsDirectory: baseDistrictsDir
            )
        }

        let mergedLandmarks: [Landmark] = landmarks.map { lm in
            if let override = snapshot.landmarksByRef[lm.refNumber] {
                return lm.applying(override)
            }
            return lm
        }
        let mergedObjects: [LandmarkObject] = landmarkObjects.map { obj in
            if let num = obj.objectNumber, let override = snapshot.objectsByNumber[num] {
                return obj.applying(sheetOverride: override)
            }
            return obj
        }
        let mergedCreators = snapshot.creators.isEmpty ? creators : snapshot.creators
        let mergedDistrictsDir = baseDistrictsDir.applying(sheetDescriptions: snapshot.historicDistrictDescriptions)
        return buildDataset(
            landmarks: mergedLandmarks,
            landmarkObjects: mergedObjects,
            creatorsDirectory: CreatorsDirectory(records: mergedCreators),
            districtsDirectory: mergedDistrictsDir
        )
    }

    private func apply(_ dataset: LoadedDataset) {
        self.creatorsDirectory = dataset.creatorsDirectory
        self.districtsDirectory = dataset.districtsDirectory
        self.allLandmarks = dataset.landmarks
        self.allLandmarkObjects = dataset.landmarkObjects
        self.searchIndex = dataset.searchIndex
        self.creatorSummaries = dataset.creatorSummaries
        self.styleSummaries = dataset.styleSummaries
        self.districtSummaries = dataset.districtSummaries
        self.eraSummaries = dataset.eraSummaries
        self.natureLandmarks = dataset.natureLandmarks

        // Keep any currently open landmark or object synchronized with updated text/fields
        if let selId = selectedLandmark?.id, let updated = dataset.landmarks.first(where: { $0.id == selId }) {
            selectedLandmark = updated
        }
        if let detId = detailLandmark?.id, let updated = dataset.landmarks.first(where: { $0.id == detId }) {
            detailLandmark = updated
        }
        if let selObjId = selectedObject?.id, let updated = dataset.landmarkObjects.first(where: { $0.id == selObjId }) {
            selectedObject = updated
        }
        if let detObjId = detailObject?.id, let updated = dataset.landmarkObjects.first(where: { $0.id == detObjId }) {
            detailObject = updated
        }
    }

    private nonisolated static func buildDataset(
        landmarks: [Landmark],
        landmarkObjects: [LandmarkObject],
        creatorsDirectory: CreatorsDirectory,
        districtsDirectory: DistrictsDirectory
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
            let cmp = $0.info.lastNameSortKey.localizedCaseInsensitiveCompare($1.info.lastNameSortKey)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return $0.info.displayName.localizedCaseInsensitiveCompare($1.info.displayName) == .orderedAscending
        }

        let styleSummaries = styleCounts.map { key, count in
            StyleSummary(info: ArchitecturalStylesCatalog.info(for: key), count: count)
        }
        .sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.info.name.localizedCaseInsensitiveCompare($1.info.name) == .orderedAscending
        }

        // Only show districts that have been assigned to at least one landmark
        let districtSummaries = districtCounts
            .filter { $0.value > 0 }
            .map { name, count in
                DistrictSummary(info: districtsDirectory.info(for: name), count: count)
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

        let sortedObjects = landmarkObjects.sorted { a, b in
            let na = a.objectNumber ?? Int.max
            let nb = b.objectNumber ?? Int.max
            if na != nb { return na < nb }
            return a.displayTitle.localizedCaseInsensitiveCompare(b.displayTitle) == .orderedAscending
        }

        return LoadedDataset(
            landmarks: landmarks,
            landmarkObjects: sortedObjects,
            creatorsDirectory: creatorsDirectory,
            districtsDirectory: districtsDirectory,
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

            if filters.natureOnly && !lm.isNatureLandmark {
                continue
            }

            if filters.hideVisited && visitedIds.contains(lm.id) {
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

    func landmarks(forDistrict districtName: String) -> [Landmark] {
        let lower = districtName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return searchIndex
            .filter { $0.lowerDistricts.contains(lower) }
            .map(\.landmark)
            .sorted { $0.refNumber < $1.refNumber }
    }

    // MARK: - User Actions

    func selectLandmark(_ landmark: Landmark?, openDetail: Bool = false) {
        fitFilteredTask?.cancel()
        if landmark != nil {
            selectedObject = nil
            showingMissionInnCollectionSheet = false
        }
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
        selectedDistrictName = nil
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

    // MARK: - Navigation & Home Helpers

    func openExplore(category: ExplorerCategory) {
        explorerCategory = category
        browseSubTab = .explore
        selectedTab = .landmarks
    }

    func openSearchOnMap() {
        selectedTab = .map
    }

    var landmarkOfTheDay: Landmark? {
        let rich = allLandmarks.filter { $0.imageUrl != nil && !$0.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let pool = rich.isEmpty ? allLandmarks : rich
        guard !pool.isEmpty else { return nil }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        return pool[dayOfYear % pool.count]
    }

    var didYouKnowFact: DidYouKnowFact {
        let facts = DidYouKnowFact.curated
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        return facts[dayOfYear % facts.count]
    }

    func landmark(withRefNumber refNumber: Int) -> Landmark? {
        allLandmarks.first { $0.refNumber == refNumber }
    }

    func surpriseMeLandmark() -> Landmark? {
        let pool = allLandmarks.filter { $0.imageUrl != nil }
        return (pool.isEmpty ? allLandmarks : pool).randomElement()
    }

    func previousLandmark(before landmark: Landmark) -> Landmark? {
        let sorted = allLandmarks.sorted { $0.refNumber < $1.refNumber }
        guard let idx = sorted.firstIndex(where: { $0.id == landmark.id }), idx > 0 else { return nil }
        return sorted[idx - 1]
    }

    func nextLandmark(after landmark: Landmark) -> Landmark? {
        let sorted = allLandmarks.sorted { $0.refNumber < $1.refNumber }
        guard let idx = sorted.firstIndex(where: { $0.id == landmark.id }), idx + 1 < sorted.count else { return nil }
        return sorted[idx + 1]
    }

    func nearbyLandmarks(to landmark: Landmark, limit: Int = 8) -> [Landmark] {
        allLandmarks
            .filter { $0.id != landmark.id }
            .sorted {
                LocationManager.distanceMiles(from: landmark.coordinate, to: $0.coordinate)
                    < LocationManager.distanceMiles(from: landmark.coordinate, to: $1.coordinate)
            }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: - User Collections (Visited, Favorite, Route)

    func isVisited(_ landmark: Landmark) -> Bool {
        visitedIds.contains(landmark.id)
    }

    func toggleVisited(_ landmark: Landmark) {
        if visitedIds.contains(landmark.id) {
            visitedIds.remove(landmark.id)
        } else {
            visitedIds.insert(landmark.id)
        }
    }

    func isFavorite(_ landmark: Landmark) -> Bool {
        favoriteIds.contains(landmark.id)
    }

    func toggleFavorite(_ landmark: Landmark) {
        if favoriteIds.contains(landmark.id) {
            favoriteIds.remove(landmark.id)
        } else {
            favoriteIds.insert(landmark.id)
        }
    }

    func isInRoute(_ landmark: Landmark) -> Bool {
        customRoutes.contains { $0.landmarkIds.contains(landmark.id) }
    }

    func isLandmark(_ landmark: Landmark, inRoute routeId: UUID) -> Bool {
        customRoutes.first(where: { $0.id == routeId })?.landmarkIds.contains(landmark.id) ?? false
    }

    func routesContaining(_ landmark: Landmark) -> [CustomRoute] {
        customRoutes.filter { $0.landmarkIds.contains(landmark.id) }
    }

    func toggleLandmark(_ landmark: Landmark, inRoute routeId: UUID) {
        ensureAtLeastOneRoute()
        guard let idx = customRoutes.firstIndex(where: { $0.id == routeId }) else { return }
        if let lmIdx = customRoutes[idx].landmarkIds.firstIndex(of: landmark.id) {
            customRoutes[idx].landmarkIds.remove(at: lmIdx)
        } else {
            customRoutes[idx].landmarkIds.append(landmark.id)
        }
    }

    @discardableResult
    func createCustomRoute(name: String, initialLandmark: Landmark? = nil) -> CustomRoute {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? "Route \(customRoutes.count + 1)" : trimmed
        let initialIds = initialLandmark.map { [$0.id] } ?? []
        let route = CustomRoute(name: finalName, landmarkIds: initialIds)
        customRoutes.append(route)
        selectedCustomRouteId = route.id
        return route
    }

    func renameCustomRoute(id: UUID, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = customRoutes.firstIndex(where: { $0.id == id }) else { return }
        customRoutes[idx].name = trimmed
    }

    func deleteCustomRoute(id: UUID) {
        customRoutes.removeAll { $0.id == id }
        ensureAtLeastOneRoute()
        if selectedCustomRouteId == id {
            selectedCustomRouteId = customRoutes.first?.id
        }
    }

    private func ensureAtLeastOneRoute() {
        if customRoutes.isEmpty {
            customRoutes = [CustomRoute(name: "My Route")]
        }
    }

    func toggleRoute(_ landmark: Landmark) {
        ensureAtLeastOneRoute()
        let targetId = activeCustomRoute.id
        toggleLandmark(landmark, inRoute: targetId)
    }

    func removeFromRoute(routeId: UUID, at offsets: IndexSet) {
        guard let idx = customRoutes.firstIndex(where: { $0.id == routeId }) else { return }
        for offset in offsets.sorted(by: >) where customRoutes[idx].landmarkIds.indices.contains(offset) {
            customRoutes[idx].landmarkIds.remove(at: offset)
        }
    }

    func moveRouteLandmarks(routeId: UUID, from source: IndexSet, to destination: Int) {
        guard let idx = customRoutes.firstIndex(where: { $0.id == routeId }) else { return }
        let ids = customRoutes[idx].landmarkIds
        let moving = source.sorted().compactMap { ids.indices.contains($0) ? ids[$0] : nil }
        var remaining = ids
        for offset in source.sorted(by: >) where remaining.indices.contains(offset) {
            remaining.remove(at: offset)
        }
        let adjustedDestination = max(0, min(destination - source.filter { $0 < destination }.count, remaining.count))
        remaining.insert(contentsOf: moving, at: adjustedDestination)
        customRoutes[idx].landmarkIds = remaining
    }

    func clearRoute(routeId: UUID) {
        guard let idx = customRoutes.firstIndex(where: { $0.id == routeId }) else { return }
        customRoutes[idx].landmarkIds.removeAll()
    }

    func landmarks(inRoute route: CustomRoute) -> [Landmark] {
        let lookup = Dictionary(uniqueKeysWithValues: allLandmarks.map { ($0.id, $0) })
        return route.landmarkIds.compactMap { lookup[$0] }
    }

    var routeLandmarks: [Landmark] {
        landmarks(inRoute: activeCustomRoute)
    }

    var favoriteLandmarks: [Landmark] {
        allLandmarks
            .filter { favoriteIds.contains($0.id) }
            .sorted { $0.refNumber < $1.refNumber }
    }

    var visitedLandmarks: [Landmark] {
        allLandmarks
            .filter { visitedIds.contains($0.id) }
            .sorted { $0.refNumber < $1.refNumber }
    }

    // MARK: - City of Riverside Objects (CoRO / CLO)

    var missionInnObjects: [LandmarkObject] {
        allLandmarkObjects.filter { $0.isMissionInnCollection }
    }

    var missionInnCoordinate: CLLocationCoordinate2D {
        allLandmarks.first { $0.refNumber == 1 }?.coordinate
            ?? CLLocationCoordinate2D(latitude: 33.9836, longitude: -117.3728)
    }

    func count(for filter: LandmarkObjectFilter) -> Int {
        allLandmarkObjects.filter { matchesObjectFilter($0, filter: filter) }.count
    }

    var filteredLandmarkObjects: [LandmarkObject] {
        let query = objectSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allLandmarkObjects.filter { obj in
            guard matchesObjectFilter(obj, filter: objectFilter) else { return false }
            guard !query.isEmpty else { return true }
            return matchesObjectSearch(obj, query: query)
        }
    }

    var mapDisplayedLandmarks: [Landmark] {
        guard mapContentFilter != .objectsOnly else { return [] }
        return filteredLandmarks
    }

    var mapDisplayedObjects: [LandmarkObject] {
        guard mapContentFilter != .landmarksOnly else { return [] }
        let query = filters.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allLandmarkObjects.filter { obj in
            guard !obj.coordinates.isEmpty else { return false }
            guard !query.isEmpty else { return true }
            return matchesObjectSearch(obj, query: query)
        }
    }

    var matchingMissionInnObjectsForMap: [LandmarkObject] {
        let query = filters.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return missionInnObjects }
        return missionInnObjects.filter { matchesObjectSearch($0, query: query) }
    }

    var showMissionInnObjectsGroupPinOnMap: Bool {
        mapContentFilter == .objectsOnly && !matchingMissionInnObjectsForMap.isEmpty
    }

    private func matchesObjectFilter(_ obj: LandmarkObject, filter: LandmarkObjectFilter) -> Bool {
        switch filter {
        case .all:
            return true
        case .outdoor:
            return !obj.isMissionInnCollection
        case .missionInn:
            return obj.isMissionInnCollection
        case .missing:
            return obj.status == .missing
        case .delisted:
            return obj.status == .delisted
        }
    }

    private func matchesObjectSearch(_ obj: LandmarkObject, query: String) -> Bool {
        let fields: [String?] = [
            obj.displayTitle,
            obj.historicName,
            obj.inventoryNumber,
            obj.objectNumber.map { "object \($0)" },
            obj.objectNumber.map { "clo\($0)" },
            obj.objectNumber.map { "clo \($0)" },
            obj.objectType,
            obj.creator,
            obj.year,
            obj.currentLocationName,
            obj.formerLocationName,
            obj.locationSummary,
            obj.description,
            obj.wikidataDescription,
            obj.status.displayLabel
        ]
        return fields.compactMap { $0?.lowercased() }.contains { $0.contains(query) }
    }

    func landmarkObjects(for landmark: Landmark) -> [LandmarkObject] {
        switch landmark.refNumber {
        case 1:
            return missionInnObjects
        case 11:
            return allLandmarkObjects.filter { $0.objectNumber == 2 }
        case 38:
            return allLandmarkObjects.filter { $0.objectNumber == 1 }
        case 40:
            return allLandmarkObjects.filter { $0.objectNumber == 9 || $0.objectNumber == 28 || $0.currentLocationWikidataId == landmark.wikidata }
        case 69:
            return allLandmarkObjects.filter { $0.objectNumber == 27 }
        case 135:
            return allLandmarkObjects.filter { $0.objectNumber == 29 }
        default:
            guard let wd = landmark.wikidata, !wd.isEmpty else { return [] }
            return allLandmarkObjects.filter { $0.currentLocationWikidataId == wd }
        }
    }

    func distanceMiles(for object: LandmarkObject) -> Double? {
        guard let userCoord = locationManager.userCoordinate else { return nil }
        let targetCoord: CLLocationCoordinate2D? = {
            if let coord = object.primaryCoordinate { return coord }
            if object.isMissionInnCollection && object.status == .active { return missionInnCoordinate }
            return nil
        }()
        guard let targetCoord else { return nil }
        return LocationManager.distanceMiles(from: userCoord, to: targetCoord)
    }

    func formattedDistance(for object: LandmarkObject) -> String? {
        guard let miles = distanceMiles(for: object) else { return nil }
        if miles < 0.1 {
            let feet = Int((miles * 5280).rounded())
            return "\(feet) ft"
        }
        return String(format: "%.1f mi", miles)
    }

    func selectObject(_ object: LandmarkObject?, openDetail: Bool = false) {
        fitFilteredTask?.cancel()
        if object != nil {
            selectedLandmark = nil
            clearHistoricalPhotos()
        }
        selectedObject = object
        if let object {
            if let coord = object.primaryCoordinate {
                focusCoordinateTrigger = (UUID(), coord, 0.010)
            } else if object.isMissionInnCollection {
                focusCoordinateTrigger = (UUID(), missionInnCoordinate, 0.010)
            }
            if openDetail {
                detailObject = object
            }
        }
    }

    func openDetail(for object: LandmarkObject) {
        selectObject(object, openDetail: true)
    }

    func openObjectsTab(filter: LandmarkObjectFilter = .all) {
        objectFilter = filter
        browseSubTab = .objects
        selectedTab = .landmarks
    }

    func focusOnMap(object: LandmarkObject) {
        detailObject = nil
        showingMissionInnCollectionSheet = false
        if mapContentFilter == .landmarksOnly {
            mapContentFilter = .both
        }
        selectedTab = .map
        if object.isMissionInnCollection && object.coordinates.isEmpty {
            if mapContentFilter != .objectsOnly {
                mapContentFilter = .objectsOnly
            }
            selectedObject = object
            focusCoordinateTrigger = (UUID(), missionInnCoordinate, 0.008)
        } else {
            selectObject(object, openDetail: false)
        }
    }

    func previousObject(before object: LandmarkObject) -> LandmarkObject? {
        guard let idx = allLandmarkObjects.firstIndex(where: { $0.id == object.id }), idx > 0 else { return nil }
        return allLandmarkObjects[idx - 1]
    }

    func nextObject(after object: LandmarkObject) -> LandmarkObject? {
        guard let idx = allLandmarkObjects.firstIndex(where: { $0.id == object.id }), idx + 1 < allLandmarkObjects.count else { return nil }
        return allLandmarkObjects[idx + 1]
    }
}
