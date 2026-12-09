import Foundation

struct HistoricDistrictInfo: Identifiable, Hashable, Codable, Sendable {
    var id: String { name }
    let name: String
    let description: String
    let wikidataId: String?
    let wikidataUrl: String?

    var wikidataURL: URL? {
        guard let wikidataUrl, !wikidataUrl.isEmpty else { return nil }
        return URL(string: wikidataUrl)
    }

    /// Splits a description whose first line is a "Built ...; bounded by ..." summary
    /// from the main narrative paragraphs.
    var summaryLine: String? {
        let lines = description
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard lines.count >= 2 else { return nil }
        return lines[0]
    }

    var narrativeBody: String {
        let lines = description
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard lines.count >= 2 else {
            return description.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return lines.dropFirst().joined(separator: "\n\n")
    }
}

final class DistrictsDirectory: Sendable {
    static let shared = DistrictsDirectory(records: DataLoader.loadHistoricDistricts())

    private let lookup: [String: HistoricDistrictInfo]
    let allRecords: [HistoricDistrictInfo]

    init(records: [HistoricDistrictInfo]) {
        self.allRecords = records
        var dict: [String: HistoricDistrictInfo] = [:]
        for record in records {
            let key = Self.normalizeKey(record.name)
            if !key.isEmpty {
                dict[key] = record
            }
        }
        self.lookup = dict
    }

    static func normalizeKey(_ str: String) -> String {
        str.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    func info(for name: String) -> HistoricDistrictInfo {
        let key = Self.normalizeKey(name)
        if let found = lookup[key] {
            return found
        }
        return HistoricDistrictInfo(
            name: name,
            description: "Designated historic district in the City of Riverside.",
            wikidataId: nil,
            wikidataUrl: nil
        )
    }

    func applying(sheetDescriptions: [String: String]) -> DistrictsDirectory {
        guard !sheetDescriptions.isEmpty else { return self }
        var merged = lookup
        for (rawName, rawDesc) in sheetDescriptions {
            let trimmedName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedDesc = rawDesc.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty, !trimmedDesc.isEmpty else { continue }
            let key = Self.normalizeKey(trimmedName)
            let existing = merged[key]
            merged[key] = HistoricDistrictInfo(
                name: existing?.name ?? trimmedName,
                description: trimmedDesc,
                wikidataId: existing?.wikidataId,
                wikidataUrl: existing?.wikidataUrl
            )
        }
        return DistrictsDirectory(records: Array(merged.values))
    }
}
