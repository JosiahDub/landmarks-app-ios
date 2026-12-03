import Foundation

struct HistoricDistrictInfo: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let description: String
    let wikidataId: String?
    let wikidataUrl: String?

    var wikidataURL: URL? {
        guard let wikidataUrl, !wikidataUrl.isEmpty else { return nil }
        return URL(string: wikidataUrl)
    }
}

enum HistoricDistrictsCatalog {
    static let districts: [String: HistoricDistrictInfo] = [
        "Mission Inn Historic District": HistoricDistrictInfo(
            name: "Mission Inn Historic District",
            description: "Historic downtown district centered around the Mission Inn and surrounding civic landmarks.",
            wikidataId: "Q141335457",
            wikidataUrl: "https://www.wikidata.org/wiki/Q141335457"
        ),
        "Seventh Street Historic District": HistoricDistrictInfo(
            name: "Seventh Street Historic District",
            description: "Historic corridor along Mission Inn Avenue (formerly Seventh Street) preserving early Riverside architecture.",
            wikidataId: "Q141335553",
            wikidataUrl: "https://www.wikidata.org/wiki/Q141335553"
        ),
    ]

    static func info(for name: String) -> HistoricDistrictInfo {
        districts[name] ?? HistoricDistrictInfo(
            name: name,
            description: "Designated historic district in the City of Riverside.",
            wikidataId: nil,
            wikidataUrl: nil
        )
    }
}
