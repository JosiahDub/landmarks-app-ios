import Foundation

struct SheetLandmarkOverride: Codable, Hashable, Sendable {
    let refNumber: Int
    let historicName: String?
    let description: String?
    let openToPublic: Bool
    let offersTours: Bool
    let adaAccessible: Bool
    let hasRestrooms: Bool
    let website: String?
}

struct SheetsSyncSnapshot: Codable, Sendable {
    let landmarksByRef: [Int: SheetLandmarkOverride]
    let creators: [CreatorRecord]
    let historicDistrictDescriptions: [String: String]
    let fetchedAt: Date

    enum CodingKeys: String, CodingKey {
        case landmarksByRef, creators, historicDistrictDescriptions, fetchedAt
    }

    init(
        landmarksByRef: [Int: SheetLandmarkOverride],
        creators: [CreatorRecord],
        historicDistrictDescriptions: [String: String],
        fetchedAt: Date
    ) {
        self.landmarksByRef = landmarksByRef
        self.creators = creators
        self.historicDistrictDescriptions = historicDistrictDescriptions
        self.fetchedAt = fetchedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        landmarksByRef = try c.decodeIfPresent([Int: SheetLandmarkOverride].self, forKey: .landmarksByRef) ?? [:]
        creators = try c.decodeIfPresent([CreatorRecord].self, forKey: .creators) ?? []
        historicDistrictDescriptions = try c.decodeIfPresent([String: String].self, forKey: .historicDistrictDescriptions) ?? [:]
        fetchedAt = try c.decodeIfPresent(Date.self, forKey: .fetchedAt) ?? .distantPast
    }
}

/// Fetches live landmark descriptions, visitor fields, and creator biographies
/// from the public Old Riverside Foundation Google Sheet and caches them on disk
/// so edits appear in the iOS app automatically without requiring an App Store update.
actor GoogleSheetsSyncService {
    static let shared = GoogleSheetsSyncService()

    static let sheetId = "10H6Kh0QgUJSbCGKN2HfJm7O5rCqjemZuxA2OCK9k5HI"
    static let landmarksGid = "1114428680"

    /// Minimum interval between automatic background refreshes (pull-to-refresh bypasses this)
    private static let autoRefreshInterval: TimeInterval = 15 * 60

    private let session: URLSession
    private let cacheFileURL: URL?

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (compatible; RiversideLandmarks-iOS/1.0)"
        ]
        self.session = URLSession(configuration: config)

        if let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            let dir = cachesDir.appendingPathComponent("SheetsCache", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.cacheFileURL = dir.appendingPathComponent("sheets_snapshot.json")
        } else {
            self.cacheFileURL = nil
        }
    }

    func loadCachedSnapshot() -> SheetsSyncSnapshot? {
        guard let url = cacheFileURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return try? JSONDecoder().decode(SheetsSyncSnapshot.self, from: data)
    }

    /// Fetches the latest landmarks & creators CSVs from Google Sheets.
    /// When `force == false`, skips network fetch if a fresh snapshot was synced within 15 minutes.
    func sync(force: Bool = false) async -> SheetsSyncSnapshot? {
        let existing = loadCachedSnapshot()
        if !force, let existing, Date().timeIntervalSince(existing.fetchedAt) < Self.autoRefreshInterval {
            return existing
        }

        async let landmarksTask = fetchLandmarksOverrides()
        async let creatorsTask = fetchCreators()
        async let districtsTask = fetchHistoricDistrictDescriptions()
        let (landmarksByRef, creators, districtDescriptions) = await (landmarksTask, creatorsTask, districtsTask)

        // Require at least one valid table before overwriting disk cache
        guard !(landmarksByRef?.isEmpty ?? true)
            || !(creators?.isEmpty ?? true)
            || !(districtDescriptions?.isEmpty ?? true) else {
            return existing
        }

        let snapshot = SheetsSyncSnapshot(
            landmarksByRef: landmarksByRef ?? existing?.landmarksByRef ?? [:],
            creators: (creators?.isEmpty == false ? creators! : existing?.creators) ?? [],
            historicDistrictDescriptions: (districtDescriptions?.isEmpty == false ? districtDescriptions! : existing?.historicDistrictDescriptions) ?? [:],
            fetchedAt: Date()
        )
        saveToDisk(snapshot)
        return snapshot
    }

    private func saveToDisk(_ snapshot: SheetsSyncSnapshot) {
        guard let url = cacheFileURL,
              let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Landmarks Tab CSV

    private func fetchLandmarksOverrides() async -> [Int: SheetLandmarkOverride]? {
        let urls = [
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/export?format=csv&gid=\(Self.landmarksGid)",
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/gviz/tq?tqx=out:csv&gid=\(Self.landmarksGid)",
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/gviz/tq?tqx=out:csv&sheet=landmarks",
        ]
        guard let csvText = await fetchCSV(from: urls) else { return nil }
        let rows = Self.parseCSV(csvText)
        guard rows.count >= 2 else { return nil }

        let header = rows[0].map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

        var numberIdx = findColumn(in: header, pattern: #"^(city landmark number|number|ref|refnumber|id|landmark\s*#?|#)$"#)
        if numberIdx == -1, rows[1].indices.contains(0), Int(rows[1][0].trimmingCharacters(in: .whitespaces)) != nil {
            numberIdx = 0
        }

        var historicNameIdx = findColumn(in: header, pattern: #"historic(al)?\s*name"#)
        if historicNameIdx == -1 && header.count > 1 { historicNameIdx = 1 }

        var descIdx = findColumn(in: header, pattern: #"^(description|summary|desc|historical\s*summary)$"#)
        if descIdx == -1 && header.count > 9 { descIdx = 9 }
        else if descIdx == -1 && header.count > 2 { descIdx = 2 }

        var openIdx = findColumn(in: header, pattern: #"open\s*to\s*(the\s*)?public"#)
        if openIdx == -1 && header.count > 10 { openIdx = 10 }

        var toursIdx = findColumn(in: header, pattern: #"tour"#)
        if toursIdx == -1 && header.count > 11 { toursIdx = 11 }

        var adaIdx = findColumn(in: header, pattern: #"(ada|wheelchair|accessib)"#)
        if adaIdx == -1 && header.count > 12 { adaIdx = 12 }

        var restroomsIdx = findColumn(in: header, pattern: #"(restroom|bathroom|toilet)"#)
        if restroomsIdx == -1 && header.count > 13 { restroomsIdx = 13 }

        var websiteIdx = findColumn(in: header, pattern: #"(website|url|web)"#)
        if websiteIdx == -1 && header.count > 14 { websiteIdx = 14 }

        guard numberIdx != -1 && descIdx != -1 else { return nil }

        var result: [Int: SheetLandmarkOverride] = [:]
        for row in rows.dropFirst() {
            guard numberIdx < row.count,
                  let refNum = Int(row[numberIdx].trimmingCharacters(in: .whitespacesAndNewlines)) else {
                continue
            }

            func cell(_ idx: Int) -> String? {
                (idx >= 0 && idx < row.count) ? row[idx] : nil
            }

            let rawHistoricName = cell(historicNameIdx)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let rawWebsite = cell(websiteIdx)?.trimmingCharacters(in: .whitespacesAndNewlines)

            result[refNum] = SheetLandmarkOverride(
                refNumber: refNum,
                historicName: (rawHistoricName?.isEmpty == false) ? rawHistoricName : nil,
                description: cell(descIdx),
                openToPublic: parseBool(cell(openIdx)),
                offersTours: parseBool(cell(toursIdx)),
                adaAccessible: parseBool(cell(adaIdx)),
                hasRestrooms: parseBool(cell(restroomsIdx)),
                website: (rawWebsite?.isEmpty == false) ? rawWebsite : nil
            )
        }
        return result.isEmpty ? nil : result
    }

    // MARK: - Creators Tab CSV

    private func fetchCreators() async -> [CreatorRecord]? {
        let urls = [
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/gviz/tq?tqx=out:csv&sheet=creators",
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/export?format=csv&sheet=creators",
        ]
        guard let csvText = await fetchCSV(from: urls) else { return nil }
        let rows = Self.parseCSV(csvText)
        guard rows.count >= 2 else { return nil }

        let header = rows[0].map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let colShortcode = findColumn(in: header, pattern: #"shortcode"#)
        let colDisplay = findColumn(in: header, pattern: #"display\s*name"#)
        let colWikidata = findColumn(in: header, pattern: #"wikidata\s*name"#)
        let colFirm = findColumn(in: header, pattern: #"firm"#)
        let colYears = findColumn(in: header, pattern: #"year"#)
        let colRole = findColumn(in: header, pattern: #"role"#)
        let colBio = findColumn(in: header, pattern: #"(bio|description|summary)"#)

        var creators: [CreatorRecord] = []
        for row in rows.dropFirst() {
            func cell(_ idx: Int) -> String? {
                guard idx >= 0 && idx < row.count else { return nil }
                let trimmed = row[idx].trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty ? nil : trimmed
            }

            let rawDisplay = cell(colDisplay)
            let rawWikidata = cell(colWikidata)
            let rawFirm = cell(colFirm)
            guard let displayName = rawDisplay ?? rawFirm ?? rawWikidata else { continue }

            creators.append(CreatorRecord(
                shortcode: cell(colShortcode),
                displayName: displayName,
                wikidataName: rawWikidata,
                firm: rawFirm,
                years: cell(colYears),
                role: cell(colRole),
                bio: cell(colBio)
            ))
        }
        return creators.isEmpty ? nil : creators
    }

    // MARK: - Historic Districts Tab CSV

    private func fetchHistoricDistrictDescriptions() async -> [String: String]? {
        let urls = [
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/gviz/tq?tqx=out:csv&sheet=historic%20districts",
            "https://docs.google.com/spreadsheets/d/\(Self.sheetId)/export?format=csv&sheet=historic%20districts",
        ]
        guard let csvText = await fetchCSV(from: urls) else { return nil }
        let rows = Self.parseCSV(csvText)
        guard !rows.isEmpty else { return nil }

        // Detect whether row 0 is a header row or already data
        let firstCol0 = rows[0].indices.contains(0) ? rows[0][0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() : ""
        let firstCol1 = rows[0].indices.contains(1) ? rows[0][1].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() : ""
        let isHeader = ["name", "district", "historic district", "title"].contains(firstCol0)
            && ["description", "summary", "text", "bio"].contains(firstCol1)

        var descriptions: [String: String] = [:]
        for row in rows.dropFirst(isHeader ? 1 : 0) {
            guard row.count >= 2 else { continue }
            let name = row[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let desc = row[1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty && !desc.isEmpty {
                descriptions[name] = desc
            }
        }
        return descriptions.isEmpty ? nil : descriptions
    }

    // MARK: - Networking & CSV Helpers

    private func fetchCSV(from urlStrings: [String]) async -> String? {
        for urlString in urlStrings {
            guard let url = URL(string: urlString) else { continue }
            do {
                let (data, response) = try await session.data(from: url)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                      var text = String(data: data, encoding: .utf8) else {
                    continue
                }
                if text.hasPrefix("\u{FEFF}") {
                    text.removeFirst()
                }
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.hasPrefix("<!DOCTYPE html")
                    && !trimmed.hasPrefix("<html")
                    && !text.contains("accounts.google.com/ServiceLogin") {
                    return text
                }
            } catch {
                continue
            }
        }
        return nil
    }

    private func findColumn(in header: [String], pattern: String) -> Int {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return -1
        }
        for (idx, col) in header.enumerated() {
            let range = NSRange(col.startIndex..<col.endIndex, in: col)
            if regex.firstMatch(in: col, options: [], range: range) != nil {
                return idx
            }
        }
        return -1
    }

    private func parseBool(_ val: String?) -> Bool {
        guard let val else { return false }
        let s = val.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return s == "true" || s == "yes" || s == "y" || s == "1"
    }

    /// RFC 4180 compliant CSV parser handling quoted fields, embedded newlines, and escaped quotes.
    nonisolated static func parseCSV(_ text: String) -> [[String]] {
        let normalized = text
            .replacingOccurrences(of: "\r\r\n", with: "\n")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var rows: [[String]] = []
        var row: [String] = []
        var current = ""
        var inQuotes = false

        var idx = normalized.startIndex
        while idx < normalized.endIndex {
            let ch = normalized[idx]
            let nextIdx = normalized.index(after: idx)

            if ch == "\"" {
                if inQuotes && nextIdx < normalized.endIndex && normalized[nextIdx] == "\"" {
                    current.append("\"")
                    idx = normalized.index(after: nextIdx)
                    continue
                } else {
                    inQuotes.toggle()
                }
            } else if ch == "," && !inQuotes {
                row.append(current)
                current = ""
            } else if ch == "\n" && !inQuotes {
                row.append(current)
                current = ""
                if row.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                    rows.append(row)
                }
                row = []
            } else {
                current.append(ch)
            }
            idx = nextIdx
        }

        if !current.isEmpty || !row.isEmpty {
            row.append(current)
            if row.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                rows.append(row)
            }
        }

        return rows
    }
}
