import Foundation
import CoreLocation

struct YesterdaysPhoto: Identifiable, Hashable, Codable, Sendable {
    let id: Int
    let imageId: Int
    let title: String
    let thumbnail: String
    let direction: Double?
    let confidence: String
    let georeferencedBy: String?
    let georeferencedAt: String?
    let lat: Double
    let lon: Double
    let detailUrl: String
    let yesterdaysUrl: String
    let originalDate: String?
    let dateDisplay: String?
    let collectionName: String?
    let sourceName: String?
    let fromAbove: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var thumbnailURL: URL? { URL(string: thumbnail) }
    var webURL: URL? { URL(string: yesterdaysUrl) }

    var compassLabel: String {
        Self.compassDirection(for: direction)
    }

    static func compassDirection(for degrees: Double?) -> String {
        guard let degrees, !degrees.isNaN else { return "" }
        let cardinals = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let normalized = (degrees.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        let index = Int((normalized / 22.5).rounded()) % 16
        return "\(Int(normalized.rounded()))° \(cardinals[index])"
    }

    static func extractWikidataId(from subject: String) -> String? {
        let trimmed = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let range = trimmed.range(of: #"Q\d+"#, options: [.regularExpression, .caseInsensitive]) {
            return String(trimmed[range]).uppercased()
        }
        return trimmed
    }
}

struct YesterdaysAerialPolygon: Identifiable, Hashable, Codable, Sendable {
    let id: Int
    let imageId: Int
    let title: String
    let thumbnail: String
    let confidence: String
    /// Outer ring coordinates as [ [lon, lat], ... ]
    let rings: [[[Double]]]
    let yesterdaysUrl: String
    let detailUrl: String

    var webURL: URL? { URL(string: yesterdaysUrl) }
    var thumbnailURL: URL? { URL(string: thumbnail) }

    var outerRingCoordinates: [CLLocationCoordinate2D] {
        guard let ring = rings.first else { return [] }
        return ring.compactMap { pair in
            guard pair.count >= 2 else { return nil }
            return CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
        }
    }
}

struct LandmarkPhotosResult: Codable, Sendable {
    let subject: String
    let wikidataId: String
    let photos: [YesterdaysPhoto]
    let aerials: [YesterdaysAerialPolygon]
    let totalAvailablePhotos: Int?
    let nextGeoPageUrl: String?
    let fetchedAt: Date

    var totalCount: Int { photos.count + aerials.count }

    static let empty = LandmarkPhotosResult(
        subject: "",
        wikidataId: "",
        photos: [],
        aerials: [],
        totalAvailablePhotos: 0,
        nextGeoPageUrl: nil,
        fetchedAt: .distantPast
    )
}
