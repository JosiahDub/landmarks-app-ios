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
    let portraitAssetName: String?
    let bio: String?
    let role: String?

    init(
        wikidataId: String? = nil,
        wikipediaTitle: String? = nil,
        wikipediaUrl: String? = nil,
        portraitAssetName: String? = nil,
        bio: String? = nil,
        role: String? = nil
    ) {
        self.wikidataId = wikidataId
        self.wikipediaTitle = wikipediaTitle
        self.wikipediaUrl = wikipediaUrl
        self.portraitAssetName = portraitAssetName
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
    let portraitAssetName: String?
    let bio: String?

    var wikidataURL: URL? {
        guard let wikidataId, !wikidataId.isEmpty else { return nil }
        return URL(string: "https://www.wikidata.org/wiki/\(wikidataId)")
    }

    var wikipediaURL: URL? {
        guard let wikipediaUrl, !wikipediaUrl.isEmpty else { return nil }
        return URL(string: wikipediaUrl)
    }

    var aliases: Set<String> {
        Set([name, displayName, wikidataName, firm]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty })
    }

    /// Sort key for alphabetical ordering by last name for individuals,
    /// or by firm/organization name for partnerships and companies.
    var lastNameSortKey: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        let lower = trimmed.lowercased()
        let firmKeywords = ["&", " and ", ",", "brothers", "company", "corp", "corps", "partners", "associates", "inc.", "llc"]
        let isFirm = (firm != nil && !firm!.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            || firmKeywords.contains { lower.contains($0) }
        if isFirm {
            return lower
        }

        let suffixes: Set<String> = ["jr", "jr.", "sr", "sr.", "ii", "iii", "iv", "v"]
        var tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        while tokens.count > 1, let last = tokens.last, suffixes.contains(last.lowercased()) {
            tokens.removeLast()
        }
        guard let last = tokens.last else { return lower }

        let compoundPrefixes: Set<String> = ["van", "von", "de", "del", "della", "di", "la", "le", "st", "st.", "saint"]
        if tokens.count >= 2, compoundPrefixes.contains(tokens[tokens.count - 2].lowercased()) {
            return "\(tokens[tokens.count - 2]) \(last)".lowercased()
        }
        return last.lowercased()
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

    private static let punctuationToStrip = CharacterSet(charactersIn: ".,/#!$%^&*;:{}=-_`~()")

    static func normalizeKey(_ str: String) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.reserveCapacity(str.unicodeScalars.count)
        for scalar in str.lowercased().unicodeScalars {
            if !punctuationToStrip.contains(scalar) {
                scalars.append(scalar)
            }
        }
        let words = String(scalars)
            .split(whereSeparator: \.isWhitespace)
            .filter { $0 != "and" }
        return words.joined(separator: " ")
    }

    func info(for queryName: String) -> ArchitectInfo {
        let trimmed = queryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ArchitectInfo(
                name: "", displayName: "", wikidataName: nil, firm: nil, years: nil,
                role: nil, shortcode: nil, wikidataId: nil, wikipediaTitle: nil,
                wikipediaUrl: nil, portraitAssetName: nil, bio: nil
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

            let resolvedPortrait =
                extra?.portraitAssetName ??
                creator.shortcode.flatMap { Self.bundledPortraitsByShortcode[$0.lowercased()] }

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
                portraitAssetName: resolvedPortrait,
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
                portraitAssetName: extra.portraitAssetName,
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
            portraitAssetName: nil,
            bio: "Architect credited with historic structures in the City of Riverside."
        )
    }

    private static let bundledPortraitsByShortcode: [String: String] = [
        "abb": "creator_benton_ab",
        "acw": "creator_willard_ac",
        "bb": "creator_burnam_and_bliesner",
        "cmc": "creator_cresmer",
        "com": "creator_matcham_co",
        "eks": "creator_steinmann_ek",
        "fph": "creator_hosp_fp",
        "gsw": "creator_wilson_gs",
        "hlaj": "creator_jekel",
        "hor": "creator_ruhnau_ho",
        "jm": "creator_morgan_j",
        "ldg": "creator_gottlieb_ld",
        "mh": "creator_hunt_mh",
        "pjwa": "creator_weber_pj",
        "rhs": "creator_spurgeon_rh",
        "slp": "creator_pillar_sl",
        "usa": "creator_us_army_quartermaster_corps",
    ]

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
            portraitAssetName: "creator_weber_pj"
        ),
        "G. Stanley Wilson": CreatorExtraMetadata(
            wikidataId: "Q15443216",
            wikipediaTitle: "G. Stanley Wilson",
            wikipediaUrl: "https://en.wikipedia.org/wiki/G._Stanley_Wilson",
            portraitAssetName: "creator_wilson_gs"
        ),
        "Arthur B. Benton": CreatorExtraMetadata(
            wikidataId: "Q4797962",
            wikipediaTitle: "Arthur Burnett Benton",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Arthur_Burnett_Benton",
            portraitAssetName: "creator_benton_ab"
        ),
        "Arthur Burnett Benton": CreatorExtraMetadata(
            wikidataId: "Q4797962",
            wikipediaTitle: "Arthur Burnett Benton",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Arthur_Burnett_Benton",
            portraitAssetName: "creator_benton_ab"
        ),
        "Julia Morgan": CreatorExtraMetadata(
            wikidataId: "Q259368",
            wikipediaTitle: "Julia Morgan",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Julia_Morgan",
            portraitAssetName: "creator_morgan_j"
        ),
        "Burnham & Bliesner": CreatorExtraMetadata(
            wikidataId: "Q5491744",
            wikipediaTitle: "Franklin Pierce Burnham",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Franklin_Pierce_Burnham",
            portraitAssetName: "creator_burnam_and_bliesner"
        ),
        "Burnham and Bliesner": CreatorExtraMetadata(
            wikidataId: "Q5491744",
            wikipediaTitle: "Franklin Pierce Burnham",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Franklin_Pierce_Burnham",
            portraitAssetName: "creator_burnam_and_bliesner"
        ),
        "Franklin Pierce Burnham": CreatorExtraMetadata(
            wikidataId: "Q5491744",
            wikipediaTitle: "Franklin Pierce Burnham",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Franklin_Pierce_Burnham",
            portraitAssetName: "creator_burnam_and_bliesner"
        ),
        "Cresmer Manufacturing Company": CreatorExtraMetadata(
            portraitAssetName: "creator_cresmer",
            role: "Builder"
        ),
        "Henry L. A. Jekel": CreatorExtraMetadata(
            wikidataId: "Q106517006",
            wikipediaTitle: "Henry L. A. Jekel",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Henry_L._A._Jekel",
            portraitAssetName: "creator_jekel"
        ),
        "James Knox Taylor": CreatorExtraMetadata(
            wikidataId: "Q6137452",
            wikipediaTitle: "James Knox Taylor",
            wikipediaUrl: "https://en.wikipedia.org/wiki/James_Knox_Taylor"
        ),
        "Herman O. Ruhnau": CreatorExtraMetadata(
            wikidataId: "Q112228189",
            wikipediaTitle: "Herman O. Ruhnau",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Herman_O._Ruhnau",
            portraitAssetName: "creator_ruhnau_ho"
        ),
        "Lois Davidson Gottlieb": CreatorExtraMetadata(
            wikidataId: "Q18686369",
            wikipediaTitle: "Lois Gottlieb",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Lois_Gottlieb",
            portraitAssetName: "creator_gottlieb_ld"
        ),
        "Lois Gottlieb": CreatorExtraMetadata(
            wikidataId: "Q18686369",
            wikipediaTitle: "Lois Gottlieb",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Lois_Gottlieb",
            portraitAssetName: "creator_gottlieb_ld"
        ),
        "Clifford A. Balch": CreatorExtraMetadata(wikidataId: "Q124968137"),
        "Clifford Balch": CreatorExtraMetadata(wikidataId: "Q124968137"),
        "Clinton Marr": CreatorExtraMetadata(wikidataId: "Q141239795"),
        "John A. Walls": CreatorExtraMetadata(wikidataId: "Q124968149"),
        "Myron Hunt": CreatorExtraMetadata(
            wikidataId: "Q6948452",
            wikipediaTitle: "Myron Hunt",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Myron_Hunt",
            portraitAssetName: "creator_hunt_mh"
        ),
        "Frank A. Miller": CreatorExtraMetadata(
            portraitAssetName: "creator_miller_fa"
        ),
        "Frank Augustus Miller": CreatorExtraMetadata(
            portraitAssetName: "creator_miller_fa"
        ),
        "Don O'Neill": CreatorExtraMetadata(
            portraitAssetName: "creator_oneill_d"
        ),
        "Robert H. Spurgeon Jr.": CreatorExtraMetadata(
            portraitAssetName: "creator_spurgeon_rh"
        ),
        "A. W. Boggs": CreatorExtraMetadata(wikidataId: "Q141193839"),
        "Augustus Washington Boggs": CreatorExtraMetadata(wikidataId: "Q141193839"),
        "Seehorn & Preston": CreatorExtraMetadata(wikidataId: "Q141193069"),
        "A. C. Willard": CreatorExtraMetadata(
            wikidataId: "Q140778690",
            portraitAssetName: "creator_willard_ac"
        ),
        "Adam Clark Willard": CreatorExtraMetadata(
            wikidataId: "Q140778690",
            portraitAssetName: "creator_willard_ac"
        ),
        "Adam C. Willard": CreatorExtraMetadata(
            wikidataId: "Q140778690",
            portraitAssetName: "creator_willard_ac"
        ),
        "James Madison Wood": CreatorExtraMetadata(wikidataId: "Q140779110"),
        "Welmer P. Lamar": CreatorExtraMetadata(wikidataId: "Q141347258"),
        "Welmer Parsons Lamar": CreatorExtraMetadata(wikidataId: "Q141347258"),
        "John Crockett Goldsworthy": CreatorExtraMetadata(
            wikidataId: "Q141379792",
            bio: "John Crockett Goldsworthy was a civil engineer and surveyor who prepared the original 1870 town plat for the Southern California Colony Association, establishing the historic Mile Square grid that forms the core of downtown Riverside."
        ),
        "Matthew Gage": CreatorExtraMetadata(wikidataId: "Q141448955"),
        "Franz Philip Hosp": CreatorExtraMetadata(
            wikidataId: "Q112961231",
            portraitAssetName: "creator_hosp_fp"
        ),
        "Quartermaster Corps": CreatorExtraMetadata(
            wikidataId: "Q7269323",
            wikipediaTitle: "Quartermaster Corps (United States Army)",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Quartermaster_Corps_(United_States_Army)",
            portraitAssetName: "creator_us_army_quartermaster_corps"
        ),
        "U.S. Army Quartermaster Corps": CreatorExtraMetadata(
            wikidataId: "Q7269323",
            wikipediaTitle: "Quartermaster Corps (United States Army)",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Quartermaster_Corps_(United_States_Army)",
            portraitAssetName: "creator_us_army_quartermaster_corps"
        ),
        "Robert V. Leeson": CreatorExtraMetadata(wikidataId: "Q141006869"),
        "John C. Austin": CreatorExtraMetadata(wikidataId: "Q6224265"),
        "Oliver Perry Dennis": CreatorExtraMetadata(wikidataId: "Q99192959"),
        "Philip Esbensen": CreatorExtraMetadata(wikidataId: "Q141401151"),
        "H. L. Evans": CreatorExtraMetadata(wikidataId: "Q141194783"),
        "Knowlton Fernald Jr.": CreatorExtraMetadata(wikidataId: "Q141401257"),
        "Charles O. Matcham": CreatorExtraMetadata(
            wikidataId: "Q124959569",
            portraitAssetName: "creator_matcham_co"
        ),
        "Charles Ormrod Matcham Sr": CreatorExtraMetadata(
            wikidataId: "Q124959569",
            portraitAssetName: "creator_matcham_co"
        ),
        "Charles Ormrod Matcham Sr.": CreatorExtraMetadata(
            wikidataId: "Q124959569",
            portraitAssetName: "creator_matcham_co"
        ),
        "Louis du Puget Millar": CreatorExtraMetadata(wikidataId: "Q141401465"),
        "Moise, Harbach and Hewlett": CreatorExtraMetadata(wikidataId: "Q141260363"),
        "John C. Pelton Jr.": CreatorExtraMetadata(wikidataId: "Q55508624"),
        "Seeley L. Pillar": CreatorExtraMetadata(
            wikidataId: "Q140737813",
            portraitAssetName: "creator_pillar_sl"
        ),
        "Walter C. See": CreatorExtraMetadata(wikidataId: "Q141401478"),
        "James C. Stanley": CreatorExtraMetadata(wikidataId: "Q141401532"),
        "E. Kurt Steinmann": CreatorExtraMetadata(
            wikidataId: "Q141401676",
            portraitAssetName: "creator_steinmann_ek"
        ),
        "Eugen Kurt Steinmann": CreatorExtraMetadata(
            wikidataId: "Q141401676",
            portraitAssetName: "creator_steinmann_ek"
        ),
        "Garrett Beekman Van Pelt Jr.": CreatorExtraMetadata(wikidataId: "Q57272798"),
    ]
}
