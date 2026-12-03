import Foundation

struct CreatorRecord: Codable, Hashable, Sendable {
    let shortcode: String?
    let displayName: String
    let wikidataName: String?
    let firm: String?
    let years: String?
    let role: String?
    let bio: String?
}

struct CreatorExtraMetadata: Sendable {
    let wikidataId: String?
    let wikipediaTitle: String?
    let wikipediaUrl: String?
    let portraitUrl: String?
    let bio: String?
    let role: String?

    init(
        wikidataId: String? = nil,
        wikipediaTitle: String? = nil,
        wikipediaUrl: String? = nil,
        portraitUrl: String? = nil,
        bio: String? = nil,
        role: String? = nil
    ) {
        self.wikidataId = wikidataId
        self.wikipediaTitle = wikipediaTitle
        self.wikipediaUrl = wikipediaUrl
        self.portraitUrl = portraitUrl
        self.bio = bio
        self.role = role
    }
}

struct ArchitectInfo: Identifiable, Hashable, Sendable {
    var id: String { displayName }
    let name: String
    let displayName: String
    let wikidataName: String?
    let firm: String?
    let years: String?
    let role: String?
    let shortcode: String?
    let wikidataId: String?
    let wikipediaTitle: String?
    let wikipediaUrl: String?
    let portraitUrl: String?
    let bio: String?

    var wikidataURL: URL? {
        guard let wikidataId, !wikidataId.isEmpty else { return nil }
        return URL(string: "https://www.wikidata.org/wiki/\(wikidataId)")
    }

    var wikipediaURL: URL? {
        guard let wikipediaUrl, !wikipediaUrl.isEmpty else { return nil }
        return URL(string: wikipediaUrl)
    }

    var portraitURL: URL? {
        guard let portraitUrl, !portraitUrl.isEmpty else { return nil }
        return URL(string: portraitUrl)
    }

    var aliases: Set<String> {
        Set([name, displayName, wikidataName, firm]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty })
    }
}

final class CreatorsDirectory: Sendable {
    static let shared = CreatorsDirectory(records: DataLoader.loadCreators())

    private let lookup: [String: CreatorRecord]
    let allRecords: [CreatorRecord]

    init(records: [CreatorRecord]) {
        self.allRecords = records
        var dict: [String: CreatorRecord] = [:]
        for c in records {
            if let sc = c.shortcode, !sc.isEmpty {
                dict[sc.lowercased()] = c
            }
            if let wd = c.wikidataName, !wd.isEmpty {
                dict[Self.normalizeKey(wd)] = c
            }
            if !c.displayName.isEmpty {
                dict[Self.normalizeKey(c.displayName)] = c
            }
            if let firm = c.firm, !firm.isEmpty {
                dict[Self.normalizeKey(firm)] = c
            }
        }
        self.lookup = dict
    }

    static func normalizeKey(_ str: String) -> String {
        let lower = str.lowercased()
        let cleaned = lower.replacingOccurrences(
            of: #"[.,/#!$%^&*;:{}=\-_`~()]"#,
            with: "",
            options: .regularExpression
        )
        let withoutAnd = cleaned.replacingOccurrences(
            of: #"\band\b"#,
            with: "",
            options: .regularExpression
        )
        let collapsed = withoutAnd.replacingOccurrences(
            of: #"\s+"#,
            with: " ",
            options: .regularExpression
        )
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func info(for queryName: String) -> ArchitectInfo {
        let trimmed = queryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ArchitectInfo(
                name: "", displayName: "", wikidataName: nil, firm: nil, years: nil,
                role: nil, shortcode: nil, wikidataId: nil, wikipediaTitle: nil,
                wikipediaUrl: nil, portraitUrl: nil, bio: nil
            )
        }

        let norm = Self.normalizeKey(trimmed)
        var creator = lookup[trimmed.lowercased()] ?? lookup[norm]
        if creator == nil, let aliasCode = Self.knownAliases[norm] {
            creator = lookup[aliasCode]
        }

        if let creator {
            let extra =
                Self.metadataExtras[creator.displayName] ??
                creator.wikidataName.flatMap { Self.metadataExtras[$0] } ??
                creator.firm.flatMap { Self.metadataExtras[$0] } ??
                Self.metadataExtras[trimmed]

            let displayName = !creator.displayName.isEmpty
                ? creator.displayName
                : (creator.firm ?? creator.wikidataName ?? trimmed)

            let defaultWiki: String? = creator.wikidataName.flatMap { wdName in
                let encoded = wdName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? wdName
                return "https://en.wikipedia.org/wiki/\(encoded)"
            }

            return ArchitectInfo(
                name: displayName,
                displayName: displayName,
                wikidataName: creator.wikidataName,
                firm: creator.firm,
                years: creator.years,
                role: creator.role ?? extra?.role ?? "Architect",
                shortcode: creator.shortcode,
                wikidataId: extra?.wikidataId,
                wikipediaTitle: extra?.wikipediaTitle,
                wikipediaUrl: extra?.wikipediaUrl ?? defaultWiki,
                portraitUrl: extra?.portraitUrl,
                bio: creator.bio ?? extra?.bio ?? "Architect credited with historic structures in the City of Riverside."
            )
        }

        if let extra = Self.metadataExtras[trimmed] {
            return ArchitectInfo(
                name: trimmed,
                displayName: trimmed,
                wikidataName: nil,
                firm: nil,
                years: nil,
                role: extra.role ?? "Architect",
                shortcode: nil,
                wikidataId: extra.wikidataId,
                wikipediaTitle: extra.wikipediaTitle,
                wikipediaUrl: extra.wikipediaUrl,
                portraitUrl: extra.portraitUrl,
                bio: extra.bio ?? "Architect credited with historic structures in the City of Riverside."
            )
        }

        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        return ArchitectInfo(
            name: trimmed,
            displayName: trimmed,
            wikidataName: nil,
            firm: nil,
            years: nil,
            role: "Architect",
            shortcode: nil,
            wikidataId: nil,
            wikipediaTitle: nil,
            wikipediaUrl: "https://en.wikipedia.org/w/index.php?search=\(encoded)",
            portraitUrl: nil,
            bio: "Architect credited with historic structures in the City of Riverside."
        )
    }

    private static let knownAliases: [String: String] = [
        "adam c willard": "acw",
        "adam clark willard": "acw",
        "a c willard": "acw",
        "franklin pierce burnham": "bb",
        "burnham and bliesner": "bb",
        "burnham & bliesner": "bb",
        "garrett van pelt": "gbvp",
        "herbert lyman gilman": "hlg",
        "james m wood": "jmw",
        "lois gottlieb": "ldg",
        "martin williamson": "mnw",
        "quartermaster corps": "usa",
        "us army quartermaster corps": "usa",
        "u s army quartermaster corps": "usa",
        "welmer parsons lamar": "wpl",
        "wilcox and rose": "wr",
        "wilcox & rose": "wr",
        "william henry mohr": "whm",
    ]

    private static let metadataExtras: [String: CreatorExtraMetadata] = [
        "Peter J. Weber": CreatorExtraMetadata(
            wikidataId: "Q16017899",
            wikipediaTitle: "Peter J. Weber",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Peter_J._Weber",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/e/e3/Peter_J_Weber.jpg/330px-Peter_J_Weber.jpg"
        ),
        "G. Stanley Wilson": CreatorExtraMetadata(
            wikidataId: "Q15443216",
            wikipediaTitle: "G. Stanley Wilson",
            wikipediaUrl: "https://en.wikipedia.org/wiki/G._Stanley_Wilson",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f2/G._Stanley_Wilson.jpg/330px-G._Stanley_Wilson.jpg"
        ),
        "Arthur B. Benton": CreatorExtraMetadata(
            wikidataId: "Q4797962",
            wikipediaTitle: "Arthur Burnett Benton",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Arthur_Burnett_Benton",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/8/88/Arthur_Burnett_Benton.png/330px-Arthur_Burnett_Benton.png"
        ),
        "Arthur Burnett Benton": CreatorExtraMetadata(
            wikidataId: "Q4797962",
            wikipediaTitle: "Arthur Burnett Benton",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Arthur_Burnett_Benton",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/8/88/Arthur_Burnett_Benton.png/330px-Arthur_Burnett_Benton.png"
        ),
        "Julia Morgan": CreatorExtraMetadata(
            wikidataId: "Q259368",
            wikipediaTitle: "Julia Morgan",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Julia_Morgan",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/f/fc/Julia_Morgan.jpg"
        ),
        "Franklin Pierce Burnham": CreatorExtraMetadata(
            wikidataId: "Q5491744",
            wikipediaTitle: "Franklin Pierce Burnham",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Franklin_Pierce_Burnham"
        ),
        "Henry L. A. Jekel": CreatorExtraMetadata(
            wikidataId: "Q106517006",
            wikipediaTitle: "Henry L. A. Jekel",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Henry_L._A._Jekel"
        ),
        "James Knox Taylor": CreatorExtraMetadata(
            wikidataId: "Q6137452",
            wikipediaTitle: "James Knox Taylor",
            wikipediaUrl: "https://en.wikipedia.org/wiki/James_Knox_Taylor",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f5/James_Knox_Taylor.jpg/330px-James_Knox_Taylor.jpg"
        ),
        "Herman O. Ruhnau": CreatorExtraMetadata(
            wikidataId: "Q112228189",
            wikipediaTitle: "Herman O. Ruhnau",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Herman_O._Ruhnau",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/d/df/Herman_Ruhnau%2C_Architect.jpeg/330px-Herman_Ruhnau%2C_Architect.jpeg"
        ),
        "Lois Davidson Gottlieb": CreatorExtraMetadata(
            wikidataId: "Q18686369",
            wikipediaTitle: "Lois Gottlieb",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Lois_Gottlieb"
        ),
        "Lois Gottlieb": CreatorExtraMetadata(
            wikidataId: "Q18686369",
            wikipediaTitle: "Lois Gottlieb",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Lois_Gottlieb"
        ),
        "Clifford A. Balch": CreatorExtraMetadata(wikidataId: "Q124968137"),
        "Clifford Balch": CreatorExtraMetadata(wikidataId: "Q124968137"),
        "Clinton Marr": CreatorExtraMetadata(wikidataId: "Q141239795"),
        "John A. Walls": CreatorExtraMetadata(wikidataId: "Q124968149"),
        "Myron Hunt": CreatorExtraMetadata(
            wikidataId: "Q6948452",
            wikipediaTitle: "Myron Hunt",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Myron_Hunt",
            portraitUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/c/cf/Myron_Hunt.jpg/330px-Myron_Hunt.jpg"
        ),
        "A. W. Boggs": CreatorExtraMetadata(wikidataId: "Q141193839"),
        "Augustus Washington Boggs": CreatorExtraMetadata(wikidataId: "Q141193839"),
        "Seehorn & Preston": CreatorExtraMetadata(wikidataId: "Q141193069"),
        "A. C. Willard": CreatorExtraMetadata(wikidataId: "Q140778690"),
        "Adam Clark Willard": CreatorExtraMetadata(wikidataId: "Q140778690"),
        "Adam C. Willard": CreatorExtraMetadata(wikidataId: "Q140778690"),
        "James Madison Wood": CreatorExtraMetadata(wikidataId: "Q140779110"),
        "Welmer P. Lamar": CreatorExtraMetadata(wikidataId: "Q141347258"),
        "Welmer Parsons Lamar": CreatorExtraMetadata(wikidataId: "Q141347258"),
        "John Crockett Goldsworthy": CreatorExtraMetadata(
            wikidataId: "Q141379792",
            bio: "John Crockett Goldsworthy was a civil engineer and surveyor who prepared the original 1870 town plat for the Southern California Colony Association, establishing the historic Mile Square grid that forms the core of downtown Riverside."
        ),
        "Matthew Gage": CreatorExtraMetadata(wikidataId: "Q141448955"),
        "Franz Philip Hosp": CreatorExtraMetadata(wikidataId: "Q112961231"),
        "Quartermaster Corps": CreatorExtraMetadata(
            wikidataId: "Q7269323",
            wikipediaTitle: "Quartermaster Corps (United States Army)",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Quartermaster_Corps_(United_States_Army)"
        ),
        "U.S. Army Quartermaster Corps": CreatorExtraMetadata(
            wikidataId: "Q7269323",
            wikipediaTitle: "Quartermaster Corps (United States Army)",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Quartermaster_Corps_(United_States_Army)"
        ),
        "Robert V. Leeson": CreatorExtraMetadata(wikidataId: "Q141006869"),
        "John C. Austin": CreatorExtraMetadata(wikidataId: "Q6224265"),
        "Oliver Perry Dennis": CreatorExtraMetadata(wikidataId: "Q99192959"),
        "Philip Esbensen": CreatorExtraMetadata(wikidataId: "Q141401151"),
        "H. L. Evans": CreatorExtraMetadata(wikidataId: "Q141194783"),
        "Knowlton Fernald Jr.": CreatorExtraMetadata(wikidataId: "Q141401257"),
        "Charles O. Matcham": CreatorExtraMetadata(wikidataId: "Q124959569"),
        "Charles Ormrod Matcham Sr": CreatorExtraMetadata(wikidataId: "Q124959569"),
        "Charles Ormrod Matcham Sr.": CreatorExtraMetadata(wikidataId: "Q124959569"),
        "Louis du Puget Millar": CreatorExtraMetadata(wikidataId: "Q141401465"),
        "Moise, Harbach and Hewlett": CreatorExtraMetadata(wikidataId: "Q141260363"),
        "John C. Pelton Jr.": CreatorExtraMetadata(wikidataId: "Q55508624"),
        "Seeley L. Pillar": CreatorExtraMetadata(wikidataId: "Q140737813"),
        "Walter C. See": CreatorExtraMetadata(wikidataId: "Q141401478"),
        "James C. Stanley": CreatorExtraMetadata(wikidataId: "Q141401532"),
        "E. Kurt Steinmann": CreatorExtraMetadata(wikidataId: "Q141401676"),
        "Eugen Kurt Steinmann": CreatorExtraMetadata(wikidataId: "Q141401676"),
        "Garrett Beekman Van Pelt Jr.": CreatorExtraMetadata(wikidataId: "Q57272798"),
    ]
}
