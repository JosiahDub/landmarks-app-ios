import Foundation

struct SheetLandmarkOverride: Codable, Hashable, Sendable {
    let refNumber: Int
    let historicName: String?
    let year: String?
    let description: String?
    let openToPublic: Bool
    let offersTours: Bool
    let adaAccessible: Bool
    let hasRestrooms: Bool
    let website: String?

    enum CodingKeys: String, CodingKey {
        case refNumber, historicName, year, description, openToPublic, offersTours, adaAccessible, hasRestrooms, website
    }

    init(
        refNumber: Int,
        historicName: String?,
        year: String? = nil,
        description: String?,
        openToPublic: Bool,
        offersTours: Bool,
        adaAccessible: Bool,
        hasRestrooms: Bool,
        website: String?
    ) {
        self.refNumber = refNumber
        self.historicName = historicName
        self.year = year
        self.description = description
        self.openToPublic = openToPublic
        self.offersTours = offersTours
        self.adaAccessible = adaAccessible
        self.hasRestrooms = hasRestrooms
        self.website = website
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        refNumber = try c.decode(Int.self, forKey: .refNumber)
        historicName = try c.decodeIfPresent(String.self, forKey: .historicName)
        year = try c.decodeIfPresent(String.self, forKey: .year)
        description = try c.decodeIfPresent(String.self, forKey: .description)
        openToPublic = try c.decodeIfPresent(Bool.self, forKey: .openToPublic) ?? false
        offersTours = try c.decodeIfPresent(Bool.self, forKey: .offersTours) ?? false
        adaAccessible = try c.decodeIfPresent(Bool.self, forKey: .adaAccessible) ?? false
        hasRestrooms = try c.decodeIfPresent(Bool.self, forKey: .hasRestrooms) ?? false
        website = try c.decodeIfPresent(String.self, forKey: .website)
    }
}

struct SheetObjectOverride: Codable, Hashable, Sendable {
    let objectNumber: Int
    let historicName: String?
    let location: String?
    let year: String?
    let creator: String?
    let objectType: String?
    let description: String?
    let status: String?
}

struct SheetsSyncSnapshot: Codable, Sendable {
    let landmarksByRef: [Int: SheetLandmarkOverride]
    let objectsByNumber: [Int: SheetObjectOverride]
    let creators: [CreatorRecord]
    let historicDistrictDescriptions: [String: String]
    let fetchedAt: Date

    enum CodingKeys: String, CodingKey {
        case landmarksByRef, objectsByNumber, creators, historicDistrictDescriptions, fetchedAt
    }

    init(
        landmarksByRef: [Int: SheetLandmarkOverride],
        objectsByNumber: [Int: SheetObjectOverride] = [:],
        creators: [CreatorRecord],
        historicDistrictDescriptions: [String: String],
        fetchedAt: Date
    ) {
        self.landmarksByRef = landmarksByRef
        self.objectsByNumber = objectsByNumber
        self.creators = creators
        self.historicDistrictDescriptions = historicDistrictDescriptions
        self.fetchedAt = fetchedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        landmarksByRef = try c.decodeIfPresent([Int: SheetLandmarkOverride].self, forKey: .landmarksByRef) ?? [:]
        objectsByNumber = try c.decodeIfPresent([Int: SheetObjectOverride].self, forKey: .objectsByNumber) ?? [:]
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

        async let landmarksTask = fetchLandmarksAndObjectsOverrides()
        async let creatorsTask = fetchCreators()
        async let districtsTask = fetchHistoricDistrictDescriptions()
        let (sheetTables, creators, districtDescriptions) = await (landmarksTask, creatorsTask, districtsTask)
        let landmarksByRef = sheetTables?.landmarks
        let objectsByNumber = sheetTables?.objects

        // Require at least one valid table before overwriting disk cache
        guard !(landmarksByRef?.isEmpty ?? true)
            || !(objectsByNumber?.isEmpty ?? true)
            || !(creators?.isEmpty ?? true)
            || !(districtDescriptions?.isEmpty ?? true) else {
            return existing
        }

        let snapshot = SheetsSyncSnapshot(
            landmarksByRef: landmarksByRef ?? existing?.landmarksByRef ?? [:],
            objectsByNumber: objectsByNumber ?? existing?.objectsByNumber ?? [:],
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

    // MARK: - Landmarks & Objects Tab CSV

    private func fetchLandmarksAndObjectsOverrides() async -> (landmarks: [Int: SheetLandmarkOverride], objects: [Int: SheetObjectOverride])? {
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

        var locationIdx = findColumn(in: header, pattern: #"^location$"#)
        if locationIdx == -1 && header.count > 4 { locationIdx = 4 }

        var yearIdx = findColumn(in: header, pattern: #"^year$"#)
        if yearIdx == -1 && header.count > 6 { yearIdx = 6 }

        var creatorIdx = findColumn(in: header, pattern: #"^creator$"#)
        if creatorIdx == -1 && header.count > 7 { creatorIdx = 7 }

        var typeIdx = findColumn(in: header, pattern: #"^type$"#)
        if typeIdx == -1 && header.count > 9 { typeIdx = 9 }

        var descIdx = findColumn(in: header, pattern: #"^(description|summary|desc|historical\s*summary)$"#)
        if descIdx == -1 && header.count > 10 { descIdx = 10 }
        else if descIdx == -1 && header.count > 2 { descIdx = 2 }

        var openIdx = findColumn(in: header, pattern: #"open\s*to\s*(the\s*)?public"#)
        if openIdx == -1 && header.count > 11 { openIdx = 11 }

        var toursIdx = findColumn(in: header, pattern: #"tour"#)
        if toursIdx == -1 && header.count > 12 { toursIdx = 12 }

        var adaIdx = findColumn(in: header, pattern: #"(ada|wheelchair|accessib)"#)
        if adaIdx == -1 && header.count > 13 { adaIdx = 13 }

        var restroomsIdx = findColumn(in: header, pattern: #"(restroom|bathroom|toilet)"#)
        if restroomsIdx == -1 && header.count > 14 { restroomsIdx = 14 }

        var websiteIdx = findColumn(in: header, pattern: #"(website|url|web)"#)
        if websiteIdx == -1 && header.count > 15 { websiteIdx = 15 }

        var statusIdx = findColumn(in: header, pattern: #"^status$"#)
        if statusIdx == -1 && header.count > 16 { statusIdx = 16 }

        guard numberIdx != -1 && descIdx != -1 else { return nil }

        let objectPattern = try? NSRegularExpression(pattern: #"^object\s*#?\s*(\d+)$"#, options: [.caseInsensitive])

        var landmarksResult: [Int: SheetLandmarkOverride] = [:]
        var objectsResult: [Int: SheetObjectOverride] = [:]

        for row in rows.dropFirst() {
            guard numberIdx < row.count else { continue }
            let rawNum = row[numberIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawNum.isEmpty else { continue }

            func cell(_ idx: Int) -> String? {
                (idx >= 0 && idx < row.count) ? row[idx] : nil
            }

            func trimmedCell(_ idx: Int) -> String? {
                guard let v = cell(idx)?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else {
                    return nil
                }
                return v
            }

            // Check for "Object ##" rows (columns L-P do not apply to objects)
            if let regex = objectPattern,
               let match = regex.firstMatch(in: rawNum, range: NSRange(rawNum.startIndex..., in: rawNum)),
               let numRange = Range(match.range(at: 1), in: rawNum),
               let objNum = Int(rawNum[numRange]) {
                objectsResult[objNum] = SheetObjectOverride(
                    objectNumber: objNum,
                    historicName: trimmedCell(historicNameIdx),
                    location: trimmedCell(locationIdx),
                    year: trimmedCell(yearIdx),
                    creator: trimmedCell(creatorIdx),
                    objectType: trimmedCell(typeIdx),
                    description: trimmedCell(descIdx),
                    status: trimmedCell(statusIdx)
                )
                continue
            }

            guard let refNum = Int(rawNum) else { continue }

            landmarksResult[refNum] = SheetLandmarkOverride(
                refNumber: refNum,
                historicName: trimmedCell(historicNameIdx),
                year: trimmedCell(yearIdx),
                description: cell(descIdx),
                openToPublic: parseBool(cell(openIdx)),
                offersTours: parseBool(cell(toursIdx)),
                adaAccessible: parseBool(cell(adaIdx)),
                hasRestrooms: parseBool(cell(restroomsIdx)),
                website: trimmedCell(websiteIdx)
            )
        }
        return (landmarksResult.isEmpty && objectsResult.isEmpty) ? nil : (landmarksResult, objectsResult)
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
