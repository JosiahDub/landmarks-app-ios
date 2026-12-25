import Foundation
import CoreLocation
import Observation

@MainActor
@Observable
final class LocationManager: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    var userCoordinate: CLLocationCoordinate2D?
    var authorizationStatus: CLAuthorizationStatus
    var isLocating: Bool = false
    var isSimulatedLocation: Bool = false
    var lastErrorMessage: String?
    /// Tracks whether the user explicitly tapped "Near Me" (so passive map authorization
    /// shows the Apple Maps blue dot without unexpectedly hijacking the map camera).
    var explicitLocateRequested: Bool = false

    /// Default Downtown Riverside coordinate near Mission Inn Ave (matches web app fallback)
    static let downtownRiverside = CLLocationCoordinate2D(latitude: 33.9815, longitude: -117.3735)
    static let defaultMapCenter = CLLocationCoordinate2D(latitude: 33.9806, longitude: -117.3755)

    override init() {
        self.authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 15
    }

    /// Prompts for When-In-Use location permission on first map visit so the native
    /// Apple Maps blue dot appears automatically without moving the camera.
    func requestAuthorizationIfNeeded() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways:
            manager.startUpdatingLocation()
        #if os(iOS)
        case .authorizedWhenInUse:
            manager.startUpdatingLocation()
        #endif
        case .denied, .restricted:
            break
        @unknown default:
            break
        }
    }

    func requestLocation() {
        lastErrorMessage = nil
        isSimulatedLocation = false
        explicitLocateRequested = true

        switch manager.authorizationStatus {
        case .notDetermined:
            isLocating = true
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways:
            isLocating = true
            manager.startUpdatingLocation()
            manager.requestLocation()
        #if os(iOS)
        case .authorizedWhenInUse:
            isLocating = true
            manager.startUpdatingLocation()
            manager.requestLocation()
        #endif
        case .denied, .restricted:
            isLocating = false
            explicitLocateRequested = false
            lastErrorMessage = "Location access is disabled in Settings. Enable Location Services in Settings or simulate Downtown Riverside."
        @unknown default:
            isLocating = false
            explicitLocateRequested = false
        }
    }

    func simulateDowntownRiverside() {
        isLocating = false
        lastErrorMessage = nil
        isSimulatedLocation = true
        userCoordinate = Self.downtownRiverside
    }

    func clearLocation() {
        userCoordinate = nil
        isSimulatedLocation = false
        lastErrorMessage = nil
    }

    /// Distance in miles using the Haversine formula
    static func distanceMiles(
        from a: CLLocationCoordinate2D,
        to b: CLLocationCoordinate2D
    ) -> Double {
        let earthRadiusMiles = 3958.8
        let dLat = (b.latitude - a.latitude) * .pi / 180.0
        let dLon = (b.longitude - a.longitude) * .pi / 180.0
        let lat1 = a.latitude * .pi / 180.0
        let lat2 = b.latitude * .pi / 180.0

        let h = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        let c = 2 * atan2(sqrt(h), sqrt(max(0, 1 - h)))
        return earthRadiusMiles * c
    }

    func distanceMiles(to landmark: Landmark) -> Double? {
        guard let userCoordinate else { return nil }
        return Self.distanceMiles(from: userCoordinate, to: landmark.coordinate)
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            #if os(iOS)
            let isAuthorized = (status == .authorizedWhenInUse || status == .authorizedAlways)
            #else
            let isAuthorized = (status == .authorizedAlways)
            #endif
            if isAuthorized {
                self.manager.startUpdatingLocation()
                if self.isLocating {
                    self.manager.requestLocation()
                }
            } else if status == .denied || status == .restricted {
                let wasExplicit = self.explicitLocateRequested
                self.isLocating = false
                self.explicitLocateRequested = false
                if wasExplicit {
                    self.lastErrorMessage = "Location access was denied. Enable Location Services in Settings or simulate Downtown Riverside instead."
                }
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        let coord = latest.coordinate
        Task { @MainActor in
            self.userCoordinate = coord
            self.isSimulatedLocation = false
            self.isLocating = false
            self.lastErrorMessage = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor in
            self.isLocating = false
            self.lastErrorMessage = "Could not determine your location (\(message)). You can simulate Downtown Riverside to test Near Me."
        }
    }
}
