import Foundation

actor WikipediaService {
    static let shared = WikipediaService()

    private var cache: [String: String] = [:]
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = [
            "User-Agent": "RiversideLandmarks-iOS/1.0 (https://riversideca.gov; historic landmarks explorer)",
            "Accept": "application/json",
        ]
        self.session = URLSession(configuration: config)
    }

    private struct SummaryResponse: Decodable {
        let extract: String?
    }

    func fetchSummary(for wikipediaTitle: String) async -> String? {
        let trimmed = wikipediaTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let cached = cache[trimmed] {
            return cached
        }

        let slug = trimmed.replacingOccurrences(of: " ", with: "_")
        guard let encoded = slug.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(encoded)") else {
            return nil
        }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(SummaryResponse.self, from: data)
            if let extract = decoded.extract?.trimmingCharacters(in: .whitespacesAndNewlines), !extract.isEmpty {
                cache[trimmed] = extract
                return extract
            }
        } catch {
            // Silently fall back to Wikidata description
        }
        return nil
    }
}
