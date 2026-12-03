import Foundation

struct ArchitectureStyleInfo: Identifiable, Hashable, Sendable {
    var id: String { key }
    let key: String
    let name: String
    let wikipediaTitle: String
    let wikipediaUrl: String
    let wikidataId: String?
    let description: String
    let era: String
    let characteristics: [String]

    var wikipediaURL: URL? { URL(string: wikipediaUrl) }
    var wikidataURL: URL? {
        guard let wikidataId, !wikidataId.isEmpty else { return nil }
        return URL(string: "https://www.wikidata.org/wiki/\(wikidataId)")
    }
}

enum ArchitecturalStylesCatalog {
    static let styles: [String: ArchitectureStyleInfo] = [
        "queen_anne": ArchitectureStyleInfo(
            key: "queen_anne",
            name: "Queen Anne",
            wikipediaTitle: "Queen Anne style architecture in the United States",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Queen_Anne_style_architecture_in_the_United_States",
            wikidataId: "Q7270243",
            description: "Late Victorian residential style celebrated for picturesque asymmetrical forms and richly textured surfaces.",
            era: "1880–1910",
            characteristics: ["Wrap-around porches", "Corner towers & turrets", "Asymmetrical massing", "Textured shingles & spindlework"]
        ),
        "mission_revival": ArchitectureStyleInfo(
            key: "mission_revival",
            name: "Mission Revival",
            wikipediaTitle: "Mission Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Mission_Revival_architecture",
            wikidataId: "Q1276077",
            description: "California regional movement inspired by historic Spanish missions, popularized across Riverside.",
            era: "1890–1920",
            characteristics: ["Curvilinear mission parapets", "Red clay barrel tile roofs", "Arched cloister-like walkways", "Smooth stucco walls"]
        ),
        "spanish_revival": ArchitectureStyleInfo(
            key: "spanish_revival",
            name: "Spanish Colonial Revival",
            wikipediaTitle: "Spanish Colonial Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Spanish_Colonial_Revival_architecture",
            wikidataId: "Q1753898",
            description: "Romantic Mediterranean-influenced California style drawing on Spanish Baroque and Moorish motifs.",
            era: "1915–1940",
            characteristics: ["Courtyards & fountain plazas", "Wrought-iron grilles & balconies", "Carved wooden doors & vigas", "Ceramic decorative tiles"]
        ),
        "craftsman": ArchitectureStyleInfo(
            key: "craftsman",
            name: "American Craftsman",
            wikipediaTitle: "American Craftsman",
            wikipediaUrl: "https://en.wikipedia.org/wiki/American_Craftsman",
            wikidataId: "Q463806",
            description: "Arts and Crafts residential movement emphasizing honest natural materials and handcraftsmanship.",
            era: "1905–1930",
            characteristics: ["Wide overhanging eaves", "Exposed rafter tails & brackets", "River-rock stone foundations", "Handcrafted woodwork"]
        ),
        "beaux_arts": ArchitectureStyleInfo(
            key: "beaux_arts",
            name: "Beaux-Arts",
            wikipediaTitle: "Beaux-Arts architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Beaux-Arts_architecture",
            wikidataId: "Q200789",
            description: "Grand classical civic style rooted in the École des Beaux-Arts tradition of Paris.",
            era: "1885–1925",
            characteristics: ["Monumental classical columns", "Grand symmetrical facades", "Richly decorated friezes & pediments", "Rusticated masonry bases"]
        ),
        "italian_renaissance": ArchitectureStyleInfo(
            key: "italian_renaissance",
            name: "Italian Renaissance Revival",
            wikipediaTitle: "Renaissance Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Renaissance_Revival_architecture",
            wikidataId: "Q1058444",
            description: "Formal palazzo-inspired architecture characterized by balanced proportions and classical masonry details.",
            era: "1890–1935",
            characteristics: ["Bracketed overhanging eaves", "Round-arched first-floor windows", "Classical pilasters & balustrades", "Formal rectangular massing"]
        ),
        "colonial_revival": ArchitectureStyleInfo(
            key: "colonial_revival",
            name: "Colonial Revival",
            wikipediaTitle: "Colonial Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Colonial_Revival_architecture",
            wikidataId: "Q1110996",
            description: "Enduring American style recalling early Georgian and Federal architectural traditions.",
            era: "1880–1955",
            characteristics: ["Symmetrical window placement", "Portico or pedimented doorway", "Shutters & fanlights", "Gable or gambrel roof"]
        ),
        "tudor_revival": ArchitectureStyleInfo(
            key: "tudor_revival",
            name: "Tudor Revival",
            wikipediaTitle: "Tudor Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Tudor_Revival_architecture",
            wikidataId: "Q953258",
            description: "Picturesque revival inspired by medieval English cottages and manor houses.",
            era: "1890–1940",
            characteristics: ["Decorative half-timbering", "Steeply pitched gables", "Prominent brick/stone chimneys", "Tall narrow casement windows"]
        ),
        "victorian": ArchitectureStyleInfo(
            key: "victorian",
            name: "Victorian",
            wikipediaTitle: "Victorian architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Victorian_architecture",
            wikidataId: "Q565970",
            description: "19th-century eclectic architectural era known for vertical emphasis and ornamental detailing.",
            era: "1837–1901",
            characteristics: ["Intricate scrollwork & fretwork", "Steep gables & bay windows", "Tall proportions", "Patterned shingle siding"]
        ),
        "midcentury_modern": ArchitectureStyleInfo(
            key: "midcentury_modern",
            name: "Mid-Century Modern",
            wikipediaTitle: "Mid-century modern",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Mid-century_modern",
            wikidataId: "Q3312702",
            description: "Postwar California modernism prioritizing clean geometric lines, open plans, and indoor-outdoor flow.",
            era: "1945–1969",
            characteristics: ["Expansive glass walls", "Flat or butterfly roof planes", "Integrated indoor-outdoor living", "Geometric minimalist forms"]
        ),
        "ranch": ArchitectureStyleInfo(
            key: "ranch",
            name: "Ranch",
            wikipediaTitle: "Ranch-style house",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Ranch-style_house",
            wikidataId: "Q1642273",
            description: "Informal single-story California residential form designed for relaxed suburban living.",
            era: "1935–1975",
            characteristics: ["Single-story horizontal footprint", "Low-pitched roof with wide eaves", "Large picture windows", "Open interior layout"]
        ),
        "romanesque": ArchitectureStyleInfo(
            key: "romanesque",
            name: "Romanesque Revival",
            wikipediaTitle: "Romanesque Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Romanesque_Revival_architecture",
            wikidataId: "Q744373",
            description: "Monumental late-19th-century masonry style defined by rugged stone surfaces and deep round arches.",
            era: "1880–1905",
            characteristics: ["Heavy masonry & stonework", "Round semi-circular arches", "Sturdy masonry piers", "Squat columns with carved capitals"]
        ),
        "renaissance": ArchitectureStyleInfo(
            key: "renaissance",
            name: "Renaissance Revival",
            wikipediaTitle: "Renaissance Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Renaissance_Revival_architecture",
            wikidataId: "Q1058444",
            description: "Classical revival rooted in European Renaissance palaces and civic monuments.",
            era: "1890–1930",
            characteristics: ["Symmetrical facade articulation", "Rusticated masonry ground levels", "Prominent decorative cornices", "Round arched windows & pediments"]
        ),
        "gothic_revival": ArchitectureStyleInfo(
            key: "gothic_revival",
            name: "Gothic Revival",
            wikipediaTitle: "Gothic Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Gothic_Revival_architecture",
            wikidataId: "Q186363",
            description: "Romantic architectural style drawing on medieval pointed arches and vertical church forms.",
            era: "1840–1890",
            characteristics: ["Pointed lancet arches", "Steeply pitched gable roofs", "Ornate vergeboards & gingerbread trim", "Board-and-batten vertical siding"]
        ),
        "neoclassical": ArchitectureStyleInfo(
            key: "neoclassical",
            name: "Neoclassical",
            wikipediaTitle: "Neoclassical architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Neoclassical_architecture",
            wikidataId: "Q54111",
            description: "Dignified classical architecture modeled on Greek and Roman temple fronts.",
            era: "1895–1950",
            characteristics: ["Full-height columned portico", "Triangular pediment", "Strict formal symmetry", "Classical entablatures & balustrades"]
        ),
        "art_deco": ArchitectureStyleInfo(
            key: "art_deco",
            name: "Art Deco",
            wikipediaTitle: "Art Deco",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Art_Deco",
            wikidataId: "Q34636",
            description: "Bold interwar modernist aesthetic celebrating geometry, vertical setbacks, and stylized ornament.",
            era: "1925–1940",
            characteristics: ["Geometric & chevron motifs", "Stepped setbacks & towers", "Stylized relief carvings", "Smooth wall finishes with metallic accents"]
        ),
        "streamline_moderne": ArchitectureStyleInfo(
            key: "streamline_moderne",
            name: "Streamline Moderne",
            wikipediaTitle: "Streamline Moderne",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Streamline_Moderne",
            wikidataId: "Q1479471",
            description: "Aerodynamic 1930s Art Deco evolution emphasizing sleek horizontal curves and nautical forms.",
            era: "1930–1945",
            characteristics: ["Curved aerodynamic corners", "Horizontal speed lines & banding", "Glass block windows", "Flat roofs with coping"]
        ),
        "churrigueresque": ArchitectureStyleInfo(
            key: "churrigueresque",
            name: "Churrigueresque",
            wikipediaTitle: "Churrigueresque",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Churrigueresque",
            wikidataId: "Q1089947",
            description: "Exuberant Spanish Baroque style marked by lavish sculptural facades and ornate portals.",
            era: "1915–1935",
            characteristics: ["Intricate sculptural ornamentation", "Elaborate entrance portals", "Spiraling columns & estipites", "Dense decorative cresting"]
        ),
        "italianate": ArchitectureStyleInfo(
            key: "italianate",
            name: "Italianate",
            wikipediaTitle: "Italianate architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Italianate_architecture",
            wikidataId: "Q2470987",
            description: "19th-century villa-inspired style featuring bracketed eaves and tall arched windows.",
            era: "1850–1890",
            characteristics: ["Prominent decorative eave brackets", "Tall narrow round-arched windows", "Low-pitched hip roofs with cupolas", "Quoins & bay windows"]
        ),
        "french_normandy": ArchitectureStyleInfo(
            key: "french_normandy",
            name: "French Normandy",
            wikipediaTitle: "Norman Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Norman_Revival_architecture",
            wikidataId: "Q3333333",
            description: "Storybook revival style modeled on rural French farmhouses and châteaux.",
            era: "1920–1940",
            characteristics: ["Round circular entry tower with conical roof", "Steeply pitched hip roof", "Brick, stone, and stucco cladding", "Dormer windows breaking the roofline"]
        ),
        "american_foursquare": ArchitectureStyleInfo(
            key: "american_foursquare",
            name: "American Foursquare",
            wikipediaTitle: "American Foursquare",
            wikipediaUrl: "https://en.wikipedia.org/wiki/American_Foursquare",
            wikidataId: "Q529819",
            description: "Practical, roomy early-20th-century house plan with balanced proportions and wide front porch.",
            era: "1895–1930",
            characteristics: ["Square boxy two-story massing", "Pyramidal hip roof with center dormer", "Full-width front porch with wide stairs", "Simple Craftsman or Prairie detailing"]
        ),
        "mediterranean_revival": ArchitectureStyleInfo(
            key: "mediterranean_revival",
            name: "Mediterranean Revival",
            wikipediaTitle: "Mediterranean Revival architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Mediterranean_Revival_architecture",
            wikidataId: "Q3399545",
            description: "Sun-washed resort and residential architecture blending Italian, Spanish, and Moorish influences.",
            era: "1915–1940",
            characteristics: ["Low-pitched tile roofs", "Arched door and window openings", "Wrought-iron grilles and balconies", "Stucco exterior walls"]
        ),
        "california_bungalow": ArchitectureStyleInfo(
            key: "california_bungalow",
            name: "California Bungalow",
            wikipediaTitle: "California bungalow",
            wikipediaUrl: "https://en.wikipedia.org/wiki/California_bungalow",
            wikidataId: "Q5021201",
            description: "Quintessential Southern California Arts & Crafts cottage with broad porches and earthy materials.",
            era: "1905–1930",
            characteristics: ["1 to 1.5-story low profile", "Deep front veranda with battered piers", "Exposed rafter tails and purlins", "River-rock stone and shingle siding"]
        ),
        "monterey_colonial": ArchitectureStyleInfo(
            key: "monterey_colonial",
            name: "Monterey Colonial",
            wikipediaTitle: "Monterey Colonial architecture",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Monterey_Colonial_architecture",
            wikidataId: "Q2130555",
            description: "Two-story California revival combining Spanish adobe walls with New England timber balconies.",
            era: "1925–1955",
            characteristics: ["Cantilevered second-story wooden balcony", "Two-story massing with low-pitched hip or gable roof", "Plastered or stucco exterior walls", "Symmetrical window placement with shutters"]
        ),
        "prairie_school": ArchitectureStyleInfo(
            key: "prairie_school",
            name: "Prairie School",
            wikipediaTitle: "Prairie School",
            wikipediaUrl: "https://en.wikipedia.org/wiki/Prairie_School",
            wikidataId: "Q2256729",
            description: "Early modern American architecture celebrating horizontal planes and harmony with the landscape.",
            era: "1900–1920",
            characteristics: ["Strong horizontal emphasis", "Low-pitched roof with broad eaves", "Ribbons of casement windows", "Open flowing interior spaces"]
        ),
    ]

    static func info(for styleKey: String) -> ArchitectureStyleInfo {
        let normalized = styleKey
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"[\s-]"#, with: "_", options: .regularExpression)

        if let found = styles[normalized] {
            return found
        }

        let formattedName = styleKey
            .split { $0 == "_" || $0 == " " || $0 == "-" }
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")

        let wikiSlug = formattedName.replacingOccurrences(of: " ", with: "_")
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? formattedName

        return ArchitectureStyleInfo(
            key: normalized,
            name: formattedName.isEmpty ? styleKey : formattedName,
            wikipediaTitle: formattedName,
            wikipediaUrl: "https://en.wikipedia.org/wiki/\(wikiSlug)",
            wikidataId: nil,
            description: "Historic architectural style: \(formattedName).",
            era: "Historic",
            characteristics: []
        )
    }
}
