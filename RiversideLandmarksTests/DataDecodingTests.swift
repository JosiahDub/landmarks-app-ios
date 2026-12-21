import XCTest
import CoreLocation
@testable import RiversideLandmarks

@MainActor
final class DataDecodingTests: XCTestCase {
    func testDecodeAllBundledLandmarks() throws {
        let landmarks = DataLoader.loadLandmarks(from: Bundle(for: DataDecodingTests.self))
        let resolved = landmarks.isEmpty ? DataLoader.loadLandmarks(from: .main) : landmarks
        XCTAssertGreaterThanOrEqual(resolved.count, 156, "Expected all City of Riverside landmarks (through #156+) to decode cleanly")

        let missionInn = try XCTUnwrap(resolved.first { $0.refNumber == 1 })
        XCTAssertEqual(missionInn.name, "Mission Inn")
        XCTAssertTrue(missionInn.isNationalHistoricLandmark)
        XCTAssertFalse(missionInn.plaques.isEmpty)
        XCTAssertFalse(missionInn.historicalImages.isEmpty)
        XCTAssertTrue(missionInn.architects.contains("Peter J. Weber"))

        let lordHouse = try XCTUnwrap(resolved.first { $0.refNumber == 156 })
        XCTAssertEqual(lordHouse.name, "Lord House")
        XCTAssertEqual(lordHouse.year, 1948)
    }

    func testCreatorsDirectoryAndAliases() {
        let records = DataLoader.loadCreators(from: .main)
        let directory = CreatorsDirectory(records: records)

        let benton = directory.info(for: "Arthur Burnett Benton")
        XCTAssertEqual(benton.displayName, "Arthur B. Benton")
        XCTAssertEqual(benton.wikidataId, "Q4797962")

        let willard = directory.info(for: "Adam Clark Willard")
        XCTAssertEqual(willard.displayName, "A. C. Willard")

        let gottlieb = directory.info(for: "Lois Gottlieb")
        XCTAssertEqual(gottlieb.displayName, "Lois Davidson Gottlieb")
    }

    func testFilteringByCreatorAndYearRange() {
        let store = LandmarksStore()
        XCTAssertGreaterThanOrEqual(store.allLandmarks.count, 156)

        // Selecting a landmark and then filtering should deselect it
        store.selectedLandmark = store.allLandmarks.first
        XCTAssertNotNil(store.selectedLandmark)

        store.filterByCreator("Peter J. Weber", jumpToMap: false)
        XCTAssertNil(store.selectedLandmark)
        XCTAssertFalse(store.filteredLandmarks.isEmpty)
        XCTAssertTrue(store.filteredLandmarks.allSatisfy { lm in
            lm.allCreators.contains { $0.localizedCaseInsensitiveContains("Weber") }
        })

        store.selectedLandmark = store.filteredLandmarks.first
        store.filters.reset()
        XCTAssertNil(store.selectedLandmark)

        store.filters.yearMin = 1890
        store.filters.yearMax = 1920
        XCTAssertFalse(store.filteredLandmarks.isEmpty)
        XCTAssertTrue(store.filteredLandmarks.allSatisfy { lm in
            guard let y = lm.year else { return false }
            return y >= 1890 && y <= 1920
        })
    }

    func testDistanceAndCompassFormatting() {
        let d = LocationManager.distanceMiles(
            from: CLLocationCoordinate2D(latitude: 33.983218, longitude: -117.3728468),
            to: CLLocationCoordinate2D(latitude: 33.9815, longitude: -117.3735)
        )
        XCTAssertGreaterThan(d, 0.05)
        XCTAssertLessThan(d, 0.25)

        XCTAssertEqual(YesterdaysPhoto.compassDirection(for: 0), "0° N")
        XCTAssertEqual(YesterdaysPhoto.compassDirection(for: 68), "68° ENE")
        XCTAssertEqual(YesterdaysPhoto.extractWikidataId(from: "Q1920529-mission-inn"), "Q1920529")
    }

    func testDecodeAllBundledLandmarkObjects() throws {
        let objects = DataLoader.loadLandmarkObjects(from: Bundle(for: DataDecodingTests.self))
        let resolved = objects.isEmpty ? DataLoader.loadLandmarkObjects(from: .main) : objects
        XCTAssertEqual(resolved.count, 30, "Expected all 30 City of Riverside Landmark Objects to decode cleanly")

        let missionInnObjects = resolved.filter(\.isMissionInnCollection)
        XCTAssertEqual(missionInnObjects.count, 21)

        let missing = resolved.filter { $0.status == .missing }
        XCTAssertEqual(Set(missing.compactMap(\.objectNumber)), Set([8, 14, 15]))

        let carousel = try XCTUnwrap(resolved.first { $0.objectNumber == 27 })
        XCTAssertEqual(carousel.status, .delisted)
        XCTAssertTrue(carousel.isFormerCoordinate)
        XCTAssertEqual(carousel.coordinates.count, 1)
        // Must ONLY contain former Fairmount Park Riverside coordinates (never Flint, Michigan)
        XCTAssertEqual(carousel.coordinates[0].lat, 33.997, accuracy: 0.01)
        XCTAssertEqual(carousel.coordinates[0].lon, -117.375, accuracy: 0.01)
    }
}
