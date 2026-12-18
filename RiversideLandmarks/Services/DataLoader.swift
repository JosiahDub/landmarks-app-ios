import Foundation

enum DataLoader {
    static func loadLandmarks(from bundle: Bundle = .main) -> [Landmark] {
        guard let url = bundle.url(forResource: "landmarks", withExtension: "json") else {
            assertionFailure("Missing bundled landmarks.json")
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([Landmark].self, from: data)
        } catch {
            print("[DataLoader] Failed to decode landmarks.json: \(error)")
            return []
        }
    }

    static func loadCreators(from bundle: Bundle = .main) -> [CreatorRecord] {
        guard let url = bundle.url(forResource: "creators", withExtension: "json") else {
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([CreatorRecord].self, from: data)
        } catch {
            print("[DataLoader] Failed to decode creators.json: \(error)")
            return []
        }
    }

    static func loadHistoricDistricts(from bundle: Bundle = .main) -> [HistoricDistrictInfo] {
        guard let url = bundle.url(forResource: "historic_districts", withExtension: "json") else {
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([HistoricDistrictInfo].self, from: data)
        } catch {
            print("[DataLoader] Failed to decode historic_districts.json: \(error)")
            return []
        }
    }

    static func loadLandmarkObjects(from bundle: Bundle = .main) -> [LandmarkObject] {
        guard let url = bundle.url(forResource: "landmark_objects", withExtension: "json") else {
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([LandmarkObject].self, from: data)
        } catch {
            print("[DataLoader] Failed to decode landmark_objects.json: \(error)")
            return []
        }
    }
}
