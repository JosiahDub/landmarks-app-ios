import Foundation

actor YesterdaysService {
    static let shared = YesterdaysService()
    static let pageSize = 15

    /// 7-day disk cache TTL
    private static let cacheTTL: TimeInterval = 7 * 24 * 60 * 60

    private var memoryCache: [String: LandmarkPhotosResult] = [:]
    private var imageMetaCache: [String: [Int: ImageMetadata]] = [:]
    private let session: URLSession
    private let cacheDirectoryURL: URL?

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.httpAdditionalHeaders = [
            "User-Agent": "RiversideLandmarks-iOS/1.0",
            "Accept": "application/json",
        ]
        self.session = URLSession(configuration: config)

        if let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let dir = cachesDir.appendingPathComponent("YesterdaysCache", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.cacheDirectoryURL = dir
        } else {
            self.cacheDirectoryURL = nil
        }
    }

    func fetchPhotos(for subjectOrWikidata: String) async -> LandmarkPhotosResult {
        guard let qId = YesterdaysPhoto.extractWikidataId(from: subjectOrWikidata) else {
            return .empty
        }

        // 1. Check in-memory cache
        if let cached = memoryCache[qId], !isExpired(cached) {
            return cached
        }

        // 2. Check persistent disk cache
        if let diskCached = loadFromDisk(qId: qId), !isExpired(diskCached) {
            memoryCache[qId] = diskCached
            return diskCached
        }

        // 3. Fetch first page (limited to 15 georeferences) + image metadata + aerials
        guard let encoded = qId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let geoURL = URL(string: "https://yesterdays.today/api/v2/georeferences/?subject=\(encoded)&page=1&page_size=\(Self.pageSize)"),
              let imgURL = URL(string: "https://yesterdays.today/api/v2/images/?subject=\(encoded)&georeferenced=true&page_size=100"),
              let aerialURL = URL(string: "https://yesterdays.today/api/v2/from-above-georeferences/?subject=\(encoded)&page_size=50")
        else {
            return .empty
        }

        async let geoDataTask: GeoResponse? = fetchJSON(url: geoURL)
        async let imgDataTask: ImagesResponse? = fetchJSON(url: imgURL)
        async let aerialDataTask: AerialResponse? = fetchJSON(url: aerialURL)

        let (geoData, imgData, aerialData) = await (geoDataTask, imgDataTask, aerialDataTask)

        var metaByImageId: [Int: ImageMetadata] = [:]
        for img in imgData?.results ?? [] {
            metaByImageId[img.id] = ImageMetadata(
                dateDisplay: img.date_display,
                originalDate: img.original_date,
                collectionName: img.collection?.name,
                sourceName: img.collection?.source_name,
                fromAbove: img.from_above ?? false
            )
        }
        imageMetaCache[qId] = metaByImageId

        let photos = mapGeoFeatures(geoData?.features ?? [], metaByImageId: metaByImageId)
        let aerials = mapAerialFeatures(aerialData?.features ?? [])

        let result = LandmarkPhotosResult(
            subject: subjectOrWikidata,
            wikidataId: qId,
            photos: photos,
            aerials: aerials,
            totalAvailablePhotos: geoData?.count ?? photos.count,
            nextGeoPageUrl: geoData?.next,
            fetchedAt: Date()
        )

        // Only persist successful/valid responses (or empty responses when the API responded cleanly)
        if geoData != nil || aerialData != nil {
            memoryCache[qId] = result
            saveToDisk(result, qId: qId)
        }
        return result
    }

    /// Fetches the next server page (15 more georeferenced photos) when `nextGeoPageUrl` exists
    /// and merges it into both the in-memory and persistent disk caches.
    func fetchMorePhotos(for subjectOrWikidata: String) async -> LandmarkPhotosResult {
        guard let qId = YesterdaysPhoto.extractWikidataId(from: subjectOrWikidata) else {
            return .empty
        }

        let current = memoryCache[qId] ?? loadFromDisk(qId: qId)
        guard let current, let nextUrlString = current.nextGeoPageUrl, let nextURL = URL(string: nextUrlString) else {
            return current ?? .empty
        }

        // Ensure image metadata is available if we restored from disk after an app restart
        var metaByImageId = imageMetaCache[qId] ?? [:]
        if metaByImageId.isEmpty,
           let encoded = qId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let imgURL = URL(string: "https://yesterdays.today/api/v2/images/?subject=\(encoded)&georeferenced=true&page_size=100"),
           let imgData: ImagesResponse = await fetchJSON(url: imgURL) {
            for img in imgData.results ?? [] {
                metaByImageId[img.id] = ImageMetadata(
                    dateDisplay: img.date_display,
                    originalDate: img.original_date,
                    collectionName: img.collection?.name,
                    sourceName: img.collection?.source_name,
                    fromAbove: img.from_above ?? false
                )
            }
            imageMetaCache[qId] = metaByImageId
        }

        guard let geoData: GeoResponse = await fetchJSON(url: nextURL) else {
            return current
        }

        let newPhotos = mapGeoFeatures(geoData.features ?? [], metaByImageId: metaByImageId)
        var existingIds = Set(current.photos.map(\.id))
        var mergedPhotos = current.photos
        for photo in newPhotos where !existingIds.contains(photo.id) {
            existingIds.insert(photo.id)
            mergedPhotos.append(photo)
        }

        let updated = LandmarkPhotosResult(
            subject: current.subject,
            wikidataId: qId,
            photos: mergedPhotos,
            aerials: current.aerials,
            totalAvailablePhotos: geoData.count ?? max(current.totalAvailablePhotos ?? 0, mergedPhotos.count),
            nextGeoPageUrl: geoData.next,
            fetchedAt: Date()
        )
        memoryCache[qId] = updated
        saveToDisk(updated, qId: qId)
        return updated
    }

    // MARK: - Disk Cache Helpers

    private func isExpired(_ result: LandmarkPhotosResult) -> Bool {
        Date().timeIntervalSince(result.fetchedAt) > Self.cacheTTL
    }

    private func diskFileURL(for qId: String) -> URL? {
        cacheDirectoryURL?.appendingPathComponent("\(qId).json")
    }

    private func loadFromDisk(qId: String) -> LandmarkPhotosResult? {
        guard let url = diskFileURL(for: qId),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(LandmarkPhotosResult.self, from: data)
    }

    private func saveToDisk(_ result: LandmarkPhotosResult, qId: String) {
        guard let url = diskFileURL(for: qId),
              let data = try? JSONEncoder().encode(result) else {
            return
        }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Mapping & Networking

    private func mapGeoFeatures(_ features: [GeoFeature], metaByImageId: [Int: ImageMetadata]) -> [YesterdaysPhoto] {
        features.compactMap { feat in
            guard let props = feat.properties,
                  let imageId = props.image_id,
                  let coords = feat.geometry?.coordinates,
                  coords.count >= 2
            else { return nil }

            let meta = metaByImageId[imageId]
            return YesterdaysPhoto(
                id: feat.id,
                imageId: imageId,
                title: props.image_title ?? "Historical Photograph",
                thumbnail: props.image_thumbnail ?? "",
                direction: props.direction,
                confidence: props.confidence ?? "medium",
                georeferencedBy: props.georeferenced_by,
                georeferencedAt: props.georeferenced_at,
                lat: coords[1],
                lon: coords[0],
                detailUrl: "https://yesterdays.today/api/v2/images/\(imageId)/",
                yesterdaysUrl: "https://yesterdays.today/\(imageId)/",
                originalDate: meta?.originalDate,
                dateDisplay: meta?.dateDisplay,
                collectionName: meta?.collectionName,
                sourceName: meta?.sourceName,
                fromAbove: meta?.fromAbove ?? false
            )
        }
    }

    private func mapAerialFeatures(_ features: [AerialFeature]) -> [YesterdaysAerialPolygon] {
        features.compactMap { feat in
            guard let props = feat.properties,
                  let imageId = props.image_id,
                  let rings = feat.geometry?.coordinates
            else { return nil }

            return YesterdaysAerialPolygon(
                id: feat.id,
                imageId: imageId,
                title: props.image_title ?? "Aerial Historical Photograph",
                thumbnail: props.image_thumbnail ?? "",
                confidence: props.confidence ?? "medium",
                rings: rings,
                yesterdaysUrl: "https://yesterdays.today/\(imageId)/",
                detailUrl: "https://yesterdays.today/api/v2/images/\(imageId)/"
            )
        }
    }

    private func fetchJSON<T: Decodable>(url: URL) async -> T? {
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    // MARK: - API Response DTOs

    private struct ImageMetadata: Sendable {
        let dateDisplay: String?
        let originalDate: String?
        let collectionName: String?
        let sourceName: String?
        let fromAbove: Bool
    }

    private struct GeoResponse: Decodable {
        let count: Int?
        let next: String?
        let features: [GeoFeature]?
    }

    private struct GeoFeature: Decodable {
        let id: Int
        let geometry: PointGeometry?
        let properties: GeoProperties?
    }

    private struct PointGeometry: Decodable {
        let coordinates: [Double]?
    }

    private struct GeoProperties: Decodable {
        let image_id: Int?
        let image_title: String?
        let image_thumbnail: String?
        let direction: Double?
        let confidence: String?
        let georeferenced_by: String?
        let georeferenced_at: String?
    }

    private struct ImagesResponse: Decodable {
        let results: [ImageResult]?
    }

    private struct ImageResult: Decodable {
        let id: Int
        let date_display: String?
        let original_date: String?
        let from_above: Bool?
        let collection: ImageCollection?
    }

    private struct ImageCollection: Decodable {
        let name: String?
        let source_name: String?
    }

    private struct AerialResponse: Decodable {
        let features: [AerialFeature]?
    }

    private struct AerialFeature: Decodable {
        let id: Int
        let geometry: PolygonGeometry?
        let properties: AerialProperties?
    }

    private struct PolygonGeometry: Decodable {
        let coordinates: [[[Double]]]?
    }

    private struct AerialProperties: Decodable {
        let image_id: Int?
        let image_title: String?
        let image_thumbnail: String?
        let confidence: String?
    }
}
