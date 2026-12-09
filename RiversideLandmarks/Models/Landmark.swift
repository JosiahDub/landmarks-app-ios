import Foundation
import CoreLocation

struct Landmark: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let osmType: String
    let osmId: Int
    let ref: String
    let refNumber: Int
    var name: String
    var historicName: String?
    let lat: Double
    let lon: Double
    var description: String
    let wikidataDescription: String?
    let startDate: String?
    let year: Int?
    let architects: [String]
    let planners: [String]
    let structuralEngineers: [String]
    let builders: [String]
    let designers: [String]
    let architectureStyles: [String]
    let address: String?
    let wikidata: String?
    let wikidataUrl: String?
    let wikipedia: String?
    let wikipediaUrl: String?
    let commonsImage: String?
    let imageUrl: String?
    let thumbnail: String?
    let historicalImages: [HistoricalImage]
    let heritageWebsite: String
    let osmUrl: String
    let natural: String?
    let building: String?
    let historic: String?
    let amenity: String?
    let historicDistricts: [String]
    let notableResidents: [String]
    let designationDate: String?
    let designationYear: Int?
    let isNationalHistoricLandmark: Bool
    let nationalHistoricLandmarkDate: String?
    let nationalHistoricLandmarkYear: Int?
    let plaques: [Plaque]
    let hasPlaque: Bool
    var openToPublic: Bool?
    var offersTours: Bool?
    var adaAccessible: Bool?
    var hasRestrooms: Bool?
    var website: String?
    let allTags: [String: String]

    func applying(_ sheetOverride: SheetLandmarkOverride) -> Landmark {
        var copy = self
        if let historicName = sheetOverride.historicName, !historicName.isEmpty {
            copy.name = historicName
            copy.historicName = historicName
        }
        if let description = sheetOverride.description {
            copy.description = description
        }
        copy.openToPublic = sheetOverride.openToPublic
        copy.offersTours = sheetOverride.offersTours
        copy.adaAccessible = sheetOverride.adaAccessible
        copy.hasRestrooms = sheetOverride.hasRestrooms
        copy.website = sheetOverride.website
        return copy
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var isNatureLandmark: Bool {
        natural != nil || allTags["species"] != nil || allTags["genus"] != nil
    }

    var hasArchitect: Bool {
        !architects.isEmpty
    }

    var allCreators: [String] {
        architects + planners + structuralEngineers + designers + builders
    }

    var displayRef: String {
        ref.isEmpty ? "\(refNumber)" : ref
    }

    var displayYear: String {
        if let year {
            return String(year)
        }
        if let startDate, !startDate.isEmpty {
            return startDate
        }
        return "Date Unlisted"
    }

    var resolvedWebsiteURL: URL? {
        guard let raw = website?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if raw.lowercased().hasPrefix("http://") || raw.lowercased().hasPrefix("https://") {
            return URL(string: raw)
        }
        return URL(string: "https://\(raw)")
    }

    var commonsPageURL: URL? {
        guard let commonsImage, !commonsImage.isEmpty else { return nil }
        let encoded = commonsImage.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? commonsImage
        return URL(string: "https://commons.wikimedia.org/wiki/\(encoded)")
    }

    var primaryThumbnailURL: URL? {
        if let thumbnail, let url = URL(string: thumbnail) {
            return url
        }
        if let imageUrl, let url = URL(string: imageUrl) {
            return url
        }
        if let plaqueThumb = plaques.compactMap(\.thumbnail).first, let url = URL(string: plaqueThumb) {
            return url
        }
        return nil
    }

    enum CodingKeys: String, CodingKey {
        case id, osmType, osmId, ref, refNumber, name, historicName, lat, lon
        case description, wikidataDescription, startDate, year
        case architects, planners, planner, structuralEngineers, structuralEngineer
        case builders, builder, designers, designer, architectureStyles
        case address, wikidata, wikidataUrl, wikipedia, wikipediaUrl
        case commonsImage, imageUrl, thumbnail, historicalImages
        case heritageWebsite, osmUrl, natural, building, historic, amenity
        case historicDistricts, historicDistrict, notableResidents
        case designationDate, designationYear
        case isNationalHistoricLandmark, nationalHistoricLandmarkDate, nationalHistoricLandmarkYear
        case plaques, hasPlaque, openToPublic, offersTours, adaAccessible, hasRestrooms
        case website, allTags
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        osmType = try c.decodeIfPresent(String.self, forKey: .osmType) ?? "node"
        osmId = try c.decodeIfPresent(Int.self, forKey: .osmId) ?? 0
        ref = try c.decodeIfPresent(String.self, forKey: .ref) ?? ""
        refNumber = try c.decodeIfPresent(Int.self, forKey: .refNumber) ?? Int(ref) ?? 0
        name = try c.decode(String.self, forKey: .name)
        historicName = try c.decodeIfPresent(String.self, forKey: .historicName)
        lat = try c.decode(Double.self, forKey: .lat)
        lon = try c.decode(Double.self, forKey: .lon)
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        wikidataDescription = try c.decodeIfPresent(String.self, forKey: .wikidataDescription)
        startDate = try c.decodeIfPresent(String.self, forKey: .startDate)
        year = try c.decodeIfPresent(Int.self, forKey: .year)
        architects = try c.decodeIfPresent([String].self, forKey: .architects) ?? []
        planners = try c.decodeIfPresent([String].self, forKey: .planners)
            ?? (try c.decodeIfPresent([String].self, forKey: .planner)) ?? []
        structuralEngineers = try c.decodeIfPresent([String].self, forKey: .structuralEngineers)
            ?? (try c.decodeIfPresent([String].self, forKey: .structuralEngineer)) ?? []
        builders = try c.decodeIfPresent([String].self, forKey: .builders)
            ?? (try c.decodeIfPresent([String].self, forKey: .builder)) ?? []
        designers = try c.decodeIfPresent([String].self, forKey: .designers)
            ?? (try c.decodeIfPresent([String].self, forKey: .designer)) ?? []
        architectureStyles = try c.decodeIfPresent([String].self, forKey: .architectureStyles) ?? []
        address = try c.decodeIfPresent(String.self, forKey: .address)
        wikidata = try c.decodeIfPresent(String.self, forKey: .wikidata)
        wikidataUrl = try c.decodeIfPresent(String.self, forKey: .wikidataUrl)
        wikipedia = try c.decodeIfPresent(String.self, forKey: .wikipedia)
        wikipediaUrl = try c.decodeIfPresent(String.self, forKey: .wikipediaUrl)
        commonsImage = try c.decodeIfPresent(String.self, forKey: .commonsImage)
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl)
        thumbnail = try c.decodeIfPresent(String.self, forKey: .thumbnail)
        historicalImages = try c.decodeIfPresent([HistoricalImage].self, forKey: .historicalImages) ?? []
        heritageWebsite = try c.decodeIfPresent(String.self, forKey: .heritageWebsite)
            ?? "https://riversideca.gov/cityclerk/boards-commissions/cultural-heritage-board"
        osmUrl = try c.decodeIfPresent(String.self, forKey: .osmUrl) ?? ""
        natural = try c.decodeIfPresent(String.self, forKey: .natural)
        building = try c.decodeIfPresent(String.self, forKey: .building)
        historic = try c.decodeIfPresent(String.self, forKey: .historic)
        amenity = try c.decodeIfPresent(String.self, forKey: .amenity)
        historicDistricts = try c.decodeIfPresent([String].self, forKey: .historicDistricts)
            ?? (try c.decodeIfPresent([String].self, forKey: .historicDistrict)) ?? []
        notableResidents = try c.decodeIfPresent([String].self, forKey: .notableResidents) ?? []
        designationDate = try c.decodeIfPresent(String.self, forKey: .designationDate)
        designationYear = try c.decodeIfPresent(Int.self, forKey: .designationYear)
        isNationalHistoricLandmark = try c.decodeIfPresent(Bool.self, forKey: .isNationalHistoricLandmark) ?? false
        nationalHistoricLandmarkDate = try c.decodeIfPresent(String.self, forKey: .nationalHistoricLandmarkDate)
        nationalHistoricLandmarkYear = try c.decodeIfPresent(Int.self, forKey: .nationalHistoricLandmarkYear)
        plaques = try c.decodeIfPresent([Plaque].self, forKey: .plaques) ?? []
        hasPlaque = try c.decodeIfPresent(Bool.self, forKey: .hasPlaque) ?? !plaques.isEmpty
        openToPublic = try c.decodeIfPresent(Bool.self, forKey: .openToPublic)
        offersTours = try c.decodeIfPresent(Bool.self, forKey: .offersTours)
        adaAccessible = try c.decodeIfPresent(Bool.self, forKey: .adaAccessible)
        hasRestrooms = try c.decodeIfPresent(Bool.self, forKey: .hasRestrooms)
        website = try c.decodeIfPresent(String.self, forKey: .website)
        let rawTags = try c.decodeIfPresent([String: String?].self, forKey: .allTags) ?? [:]
        allTags = rawTags.compactMapValues { $0 }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(osmType, forKey: .osmType)
        try c.encode(osmId, forKey: .osmId)
        try c.encode(ref, forKey: .ref)
        try c.encode(refNumber, forKey: .refNumber)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(historicName, forKey: .historicName)
        try c.encode(lat, forKey: .lat)
        try c.encode(lon, forKey: .lon)
        try c.encode(description, forKey: .description)
        try c.encodeIfPresent(wikidataDescription, forKey: .wikidataDescription)
        try c.encodeIfPresent(startDate, forKey: .startDate)
        try c.encodeIfPresent(year, forKey: .year)
        try c.encode(architects, forKey: .architects)
        try c.encode(planners, forKey: .planners)
        try c.encode(structuralEngineers, forKey: .structuralEngineers)
        try c.encode(builders, forKey: .builders)
        try c.encode(designers, forKey: .designers)
        try c.encode(architectureStyles, forKey: .architectureStyles)
        try c.encodeIfPresent(address, forKey: .address)
        try c.encodeIfPresent(wikidata, forKey: .wikidata)
        try c.encodeIfPresent(wikidataUrl, forKey: .wikidataUrl)
        try c.encodeIfPresent(wikipedia, forKey: .wikipedia)
        try c.encodeIfPresent(wikipediaUrl, forKey: .wikipediaUrl)
        try c.encodeIfPresent(commonsImage, forKey: .commonsImage)
        try c.encodeIfPresent(imageUrl, forKey: .imageUrl)
        try c.encodeIfPresent(thumbnail, forKey: .thumbnail)
        try c.encode(historicalImages, forKey: .historicalImages)
        try c.encode(heritageWebsite, forKey: .heritageWebsite)
        try c.encode(osmUrl, forKey: .osmUrl)
        try c.encodeIfPresent(natural, forKey: .natural)
        try c.encodeIfPresent(building, forKey: .building)
        try c.encodeIfPresent(historic, forKey: .historic)
        try c.encodeIfPresent(amenity, forKey: .amenity)
        try c.encode(historicDistricts, forKey: .historicDistricts)
        try c.encode(notableResidents, forKey: .notableResidents)
        try c.encodeIfPresent(designationDate, forKey: .designationDate)
        try c.encodeIfPresent(designationYear, forKey: .designationYear)
        try c.encode(isNationalHistoricLandmark, forKey: .isNationalHistoricLandmark)
        try c.encodeIfPresent(nationalHistoricLandmarkDate, forKey: .nationalHistoricLandmarkDate)
        try c.encodeIfPresent(nationalHistoricLandmarkYear, forKey: .nationalHistoricLandmarkYear)
        try c.encode(plaques, forKey: .plaques)
        try c.encode(hasPlaque, forKey: .hasPlaque)
        try c.encodeIfPresent(openToPublic, forKey: .openToPublic)
        try c.encodeIfPresent(offersTours, forKey: .offersTours)
        try c.encodeIfPresent(adaAccessible, forKey: .adaAccessible)
        try c.encodeIfPresent(hasRestrooms, forKey: .hasRestrooms)
        try c.encodeIfPresent(website, forKey: .website)
        try c.encode(allTags, forKey: .allTags)
    }
}

struct Plaque: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let osmId: Int
    let osmType: String
    let name: String?
    let lat: Double
    let lon: Double
    let subjectWikidata: String?
    let commonsImage: String?
    let imageUrl: String?
    let thumbnail: String?
    let direction: String?
    let material: String?
    let osmUrl: String
}

struct HistoricalImage: Identifiable, Hashable, Codable, Sendable {
    var id: String { commonsImage.isEmpty ? imageUrl : commonsImage }
    let commonsImage: String
    let imageUrl: String
    let thumbnail: String
    let pointInTime: String
    let year: Int?
    let description: String?

    var commonsPageURL: URL? {
        guard !commonsImage.isEmpty else { return nil }
        let encoded = commonsImage.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? commonsImage
        return URL(string: "https://commons.wikimedia.org/wiki/\(encoded)")
    }
}

enum MapLayerStyle: String, CaseIterable, Identifiable {
    case standard = "Apple Standard"
    case hybrid = "Hybrid"
    case satellite = "Satellite"
    case osm = "OpenStreetMap"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .standard: return "map"
        case .hybrid: return "square.stack.3d.up"
        case .satellite: return "globe.americas"
        case .osm: return "network"
        }
    }
}

enum LandmarkSortOption: String, CaseIterable, Identifiable {
    case number = "Landmark #"
    case name = "Name (A–Z)"
    case yearOldest = "Oldest First"
    case yearNewest = "Newest First"
    case distance = "Nearest"

    var id: String { rawValue }
}

struct FilterState: Equatable {
    var searchQuery: String = ""
    var selectedArchitects: [String] = []
    var selectedStyles: [String] = []
    var selectedDistricts: [String] = []
    var yearMin: Int? = nil
    var yearMax: Int? = nil
    var hasImageOnly: Bool = false
    var openToPublicOnly: Bool = false
    var hideVisited: Bool = false

    var activeFilterCount: Int {
        var count = 0
        count += selectedArchitects.count
        count += selectedStyles.count
        count += selectedDistricts.count
        if yearMin != nil || yearMax != nil { count += 1 }
        if hasImageOnly { count += 1 }
        if openToPublicOnly { count += 1 }
        if hideVisited { count += 1 }
        return count
    }

    var isFiltering: Bool {
        activeFilterCount > 0 || !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    mutating func reset() {
        searchQuery = ""
        selectedArchitects = []
        selectedStyles = []
        selectedDistricts = []
        yearMin = nil
        yearMax = nil
        hasImageOnly = false
        openToPublicOnly = false
        hideVisited = false
    }
}

struct HistoricalEra: Identifiable, Hashable {
    let id: String
    let label: String
    let minYear: Int
    let maxYear: Int
    let summary: String

    static let all: [HistoricalEra] = [
        HistoricalEra(
            id: "victorian",
            label: "Victorian & Pioneer Era (1870–1899)",
            minYear: 1870,
            maxYear: 1899,
            summary: "Early citrus settlement, Queen Anne mansions, Washington Navel Orange tree."
        ),
        HistoricalEra(
            id: "beaux_arts",
            label: "Beaux-Arts & Citrus Boom (1900–1915)",
            minYear: 1900,
            maxYear: 1915,
            summary: "Monumental Courthouse, early Mission Inn expansion, grand classicism."
        ),
        HistoricalEra(
            id: "mission_revival",
            label: "Mission & Spanish Revival Golden Age (1916–1935)",
            minYear: 1916,
            maxYear: 1935,
            summary: "Municipal Auditorium, Mission Inn Rotunda, Peter J. Weber & G. Stanley Wilson masterworks."
        ),
        HistoricalEra(
            id: "pre_war",
            label: "Pre-War & Art Deco (1936–1949)",
            minYear: 1936,
            maxYear: 1949,
            summary: "Late historic revival residences and public infrastructure."
        ),
        HistoricalEra(
            id: "midcentury",
            label: "Mid-Century Modern & Contemporary (1950–Present)",
            minYear: 1950,
            maxYear: 2026,
            summary: "Riverside City Hall, modernist residences by Herman Ruhnau and Lois Gottlieb."
        ),
    ]
}

struct GalleryItem: Identifiable, Hashable {
    enum Kind: String, Hashable {
        case building = "Current View"
        case plaque = "Historical Plaque"
        case yesterdays = "Yesterdays Archive"
    }

    let id: String
    let urlString: String
    let title: String
    let subtitle: String?
    let kind: Kind
    let commonsImage: String?
    let externalURLString: String?
    let pointInTime: String?

    var imageURL: URL? { URL(string: urlString) }

    var commonsURL: URL? {
        guard let commonsImage, !commonsImage.isEmpty else { return nil }
        let encoded = commonsImage.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? commonsImage
        return URL(string: "https://commons.wikimedia.org/wiki/\(encoded)")
    }

    var externalURL: URL? {
        guard let externalURLString else { return nil }
        return URL(string: externalURLString)
    }
}
