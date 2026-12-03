import Foundation
import CoreLocation
import Observation

enum AppTab: String, Hashable, CaseIterable {
    case map
    case list
    case explore
}

struct CreatorSummary: Identifiable, Hashable {
    var id: String { info.displayName }
    let info: ArchitectInfo
    let count: Int
    let roles: [String]
}

struct StyleSummary: Identifiable, Hashable {
    var id: String { info.key }
    let info: ArchitectureStyleInfo
    let count: Int
}

struct DistrictSummary: Identifiable, Hashable {
    var id: String { info.name }
    let info: HistoricDistrictInfo
    let count: Int
}

struct EraSummary: Identifiable, Hashable {
    var id: String { era.id }
    let era: HistoricalEra
    let count: Int
}

@MainActor
@Observable
final class LandmarksStore {
    let allLandmarks: [Landmark]
    let creatorsDirectory: CreatorsDirectory
    let locationManager: LocationManager

    var selectedTab: AppTab = .map
    var mapLayer: MapLayerStyle = .standard
    var filters = FilterState()
    var sortOption: LandmarkSortOption = .number

    // Selection & Presentation State
    var selectedLandmark: Landmark?
    var detailLandmark: Landmark?
    var selectedCreatorName: String?
    var selectedStyleKey: String?
    var showingFilterSheet: Bool = false

    // Map camera triggers
    var nearMeCameraTrigger: UUID?
    var focusCoordinateTrigger: (id: UUID, coordinate: CLLocationCoordinate2D, spanDelta: Double)?

    // Yesterdays.today georeferenced historical photos state
    var photosLandmark: Landmark?
    var yesterdaysPhotos: [YesterdaysPhoto] = []
    var yesterdaysAerials: [YesterdaysAerialPolygon] = []
    var loadingYesterdaysPhotos: Bool = false
    var showHistoricalPhotosOnMap: Bool = true
    var focusedPhotoId: Int?

    private var photosTask: Task<Void, Never>?

    init(
        landmarks: [Landmark] = DataLoader.loadLandmarks(),
        creatorsDirectory: CreatorsDirectory = .shared,
        locationManager: LocationManager? = nil
    ) {
        self.allLandmarks = landmarks
        self.creatorsDirectory = creatorsDirectory
        self.locationManager = locationManager ?? LocationManager()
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

        let matched = allLandmarks.filter { landmark in
            if !query.isEmpty {
                let matchesName =
                    landmark.name.lowercased().contains(query) ||
                    (landmark.historicName?.lowercased().contains(query) ?? false) ||
                    (landmark.allTags["name"]?.lowercased().contains(query) ?? false)

                let matchesRef = landmark.displayRef.lowercased() == query || landmark.displayRef.lowercased().contains(query)

                let matchesCreator = landmark.allCreators.contains { raw in
                    if raw.lowercased().contains(query) { return true }
                    let info = creatorsDirectory.info(for: raw)
                    return info.displayName.lowercased().contains(query)
                        || (info.wikidataName?.lowercased().contains(query) ?? false)
                        || (info.firm?.lowercased().contains(query) ?? false)
                }

                let matchesStyle = landmark.architectureStyles.contains { s in
                    s.lowercased().contains(query)
                        || ArchitecturalStylesCatalog.info(for: s).name.lowercased().contains(query)
                }

                let matchesDistrict = landmark.historicDistricts.contains { $0.lowercased().contains(query) }
                let matchesAddress = landmark.address?.lowercased().contains(query) ?? false
                let matchesWebsite = landmark.website?.lowercased().contains(query) ?? false
                let matchesDesc =
                    landmark.description.lowercased().contains(query) ||
                    (landmark.wikidataDescription?.lowercased().contains(query) ?? false)

                if !(matchesName || matchesRef || matchesCreator || matchesStyle || matchesDistrict || matchesAddress || matchesWebsite || matchesDesc) {
                    return false
                }
            }

            if !filters.selectedArchitects.isEmpty {
                let landmarkCreators = landmark.allCreators
                let hasMatch = filters.selectedArchitects.contains { targetCreator in
                    let targetInfo = creatorsDirectory.info(for: targetCreator)
                    var targetAliases = targetInfo.aliases
                    targetAliases.insert(targetCreator.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())

                    return landmarkCreators.contains { raw in
                        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if targetAliases.contains(lower) { return true }
                        let cAliases = creatorsDirectory.info(for: raw).aliases
                        return !targetAliases.isDisjoint(with: cAliases)
                    }
                }
                if !hasMatch { return false }
            }

            if !filters.selectedStyles.isEmpty {
                let hasStyle = filters.selectedStyles.contains { targetStyle in
                    landmark.architectureStyles.contains { $0.caseInsensitiveCompare(targetStyle) == .orderedSame }
                }
                if !hasStyle { return false }
            }

            if !filters.selectedDistricts.isEmpty {
                let hasDistrict = filters.selectedDistricts.contains { targetDistrict in
                    landmark.historicDistricts.contains { $0.caseInsensitiveCompare(targetDistrict) == .orderedSame }
                }
                if !hasDistrict { return false }
            }

            if let minY = filters.yearMin {
                guard let year = landmark.year, year >= minY else { return false }
            }
            if let maxY = filters.yearMax {
                guard let year = landmark.year, year <= maxY else { return false }
            }

            if filters.hasImageOnly && landmark.primaryThumbnailURL == nil {
                return false
            }

            if filters.openToPublicOnly && landmark.openToPublic != true {
                return false
            }

            return true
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

    // MARK: - Explorer Aggregations

    var creatorSummaries: [CreatorSummary] {
        var map: [String: (ids: Set<String>, roles: Set<String>)] = [:]

        func record(_ rawName: String, role: String, landmarkId: String) {
            let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let info = creatorsDirectory.info(for: trimmed)
            let canonical = info.displayName
            var entry = map[canonical] ?? (ids: [], roles: [])
            entry.ids.insert(landmarkId)
            entry.roles.insert(role)
            map[canonical] = entry
        }

        for lm in allLandmarks {
            for a in lm.architects { record(a, role: "Architect", landmarkId: lm.id) }
            for p in lm.planners { record(p, role: "Urban Planner", landmarkId: lm.id) }
            for e in lm.structuralEngineers { record(e, role: "Structural Engineer", landmarkId: lm.id) }
            for d in lm.designers { record(d, role: "Designer", landmarkId: lm.id) }
            for b in lm.builders { record(b, role: "Builder", landmarkId: lm.id) }
        }

        return map.map { canonical, data in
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
    }

    var styleSummaries: [StyleSummary] {
        var counts: [String: Int] = [:]
        for lm in allLandmarks {
            for style in lm.architectureStyles {
                counts[style, default: 0] += 1
            }
        }
        return counts.map { key, count in
            StyleSummary(info: ArchitecturalStylesCatalog.info(for: key), count: count)
        }
        .sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.info.name.localizedCaseInsensitiveCompare($1.info.name) == .orderedAscending
        }
    }

    var districtSummaries: [DistrictSummary] {
        var counts: [String: Int] = [:]
        for lm in allLandmarks {
            for d in lm.historicDistricts {
                counts[d, default: 0] += 1
            }
        }
        return counts.map { name, count in
            DistrictSummary(info: HistoricDistrictsCatalog.info(for: name), count: count)
        }
        .sorted {
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.info.name.localizedCaseInsensitiveCompare($1.info.name) == .orderedAscending
        }
    }

    var eraSummaries: [EraSummary] {
        HistoricalEra.all.map { era in
            let count = allLandmarks.filter { lm in
                guard let y = lm.year else { return false }
                return y >= era.minYear && y <= era.maxYear
            }.count
            return EraSummary(era: era, count: count)
        }
    }

    var natureLandmarks: [Landmark] {
        allLandmarks
            .filter(\.isNatureLandmark)
            .sorted { $0.refNumber < $1.refNumber }
    }

    // MARK: - Queries for Detail Modals

    func landmarks(forCreator creatorName: String) -> [Landmark] {
        let targetInfo = creatorsDirectory.info(for: creatorName)
        var targetAliases = targetInfo.aliases
        targetAliases.insert(creatorName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())

        return allLandmarks
            .filter { lm in
                lm.allCreators.contains { raw in
                    let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if targetAliases.contains(lower) { return true }
                    return !targetAliases.isDisjoint(with: creatorsDirectory.info(for: raw).aliases)
                }
            }
            .sorted { $0.refNumber < $1.refNumber }
    }

    func landmarks(forStyle styleKey: String) -> [Landmark] {
        allLandmarks
            .filter { lm in
                lm.architectureStyles.contains { $0.caseInsensitiveCompare(styleKey) == .orderedSame }
            }
            .sorted { $0.refNumber < $1.refNumber }
    }

    // MARK: - User Actions

    func selectLandmark(_ landmark: Landmark?, openDetail: Bool = false) {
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
        photosLandmark = nil
        yesterdaysPhotos = []
        yesterdaysAerials = []
        focusedPhotoId = nil
        loadingYesterdaysPhotos = false
    }

    private func loadYesterdaysPhotos(for landmark: Landmark) {
        guard photosLandmark?.id != landmark.id else { return }
        photosTask?.cancel()
        photosLandmark = landmark
        focusedPhotoId = nil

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
            self.loadingYesterdaysPhotos = false
        }
    }

    func filterByCreator(_ creator: String, jumpToMap: Bool = true) {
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
        if !filters.selectedDistricts.contains(where: { $0.caseInsensitiveCompare(district) == .orderedSame }) {
            filters.selectedDistricts.append(district)
        }
        detailLandmark = nil
        if jumpToMap {
            selectedTab = .map
        }
    }

    func filterByEra(_ era: HistoricalEra, jumpToMap: Bool = true) {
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
