import Foundation

actor YesterdaysService {
    static let shared = YesterdaysService()

    private var cache: [String: LandmarkPhotosResult] = [:]
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.httpAdditionalHeaders = [
            "User-Agent": "RiversideLandmarks-iOS/1.0",
            "Accept": "application/json",
        ]
        self.session = URLSession(configuration: config)
    }

    func fetchPhotos(for subjectOrWikidata: String) async -> LandmarkPhotosResult {
        guard let qId = YesterdaysPhoto.extractWikidataId(from: subjectOrWikidata) else {
            return .empty
        }

        if let cached = cache[qId] {
            return cached
        }

        guard let encoded = qId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let geoURL = URL(string: "https://yesterdays.today/api/v2/georeferences/?subject=\(encoded)&page_size=100"),
              let imgURL = URL(string: "https://yesterdays.today/api/v2/images/?subject=\(encoded)&georeferenced=true&page_size=100"),
              let aerialURL = URL(string: "https://yesterdays.today/api/v2/from-above-georeferences/?subject=\(encoded)&page_size=50")
        else {
            return .empty
        }

        async let geoDataTask: GeoResponse? = fetchJSON(url: geoURL)
        async let imgDataTask: ImagesResponse? = fetchJSON(url: imgURL)
        async let aerialDataTask: AerialResponse? = fetchJSON(url: aerialURL)

        let (geoData, imgData, aerialData) = await (geoDataTask, imgDataTask, aerialDataTask)

        var metaByImageId: [Int: ImageResult] = [:]
        for img in imgData?.results ?? [] {
            metaByImageId[img.id] = img
        }

        let photos: [YesterdaysPhoto] = (geoData?.features ?? []).compactMap { feat in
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
                originalDate: meta?.original_date,
                dateDisplay: meta?.date_display,
                collectionName: meta?.collection?.name,
                sourceName: meta?.collection?.source_name,
                fromAbove: meta?.from_above ?? false
            )
        }

        let aerials: [YesterdaysAerialPolygon] = (aerialData?.features ?? []).compactMap { feat in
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

        let result = LandmarkPhotosResult(
            subject: subjectOrWikidata,
            wikidataId: qId,
            photos: photos,
            aerials: aerials
        )
        cache[qId] = result
        return result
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

    private struct GeoResponse: Decodable {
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
