import CoreLocation
import Foundation
import MapKit
import Observation

@MainActor
@Observable
final class QuitoLocationService: NSObject, CLLocationManagerDelegate {
    static let shared = QuitoLocationService()

    /// Default fallback (Quito Norte / Iñaquito) while GPS fixes or if location permission is denied.
    static let defaultQuitoCoordinate = CLLocationCoordinate2D(latitude: -0.1807, longitude: -78.4678)

    var currentCoordinate: CLLocationCoordinate2D = QuitoLocationService.defaultQuitoCoordinate
    var hasLiveGPS: Bool = false
    var locationLabel: String = "Quito"
    var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()
    private var lastGeocodedLocation: CLLocation?

    var currentLocation: CLLocation {
        CLLocation(latitude: currentCoordinate.latitude, longitude: currentCoordinate.longitude)
    }

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 150
        authorizationStatus = manager.authorizationStatus
    }

    func startAndRequestIfNeeded() {
        let status = manager.authorizationStatus
        authorizationStatus = status
        switch status {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
            manager.startUpdatingLocation()
        default:
            break
        }
    }

    func refreshOneShot() {
        let status = manager.authorizationStatus
        authorizationStatus = status
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        } else if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
                self.manager.startUpdatingLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        let coord = latest.coordinate
        Task { @MainActor in
            self.currentCoordinate = coord
            self.hasLiveGPS = true
            await self.reverseGeocodeIfNeeded(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep last known or default Quito coordinate silently
    }

    private func reverseGeocodeIfNeeded(_ location: CLLocation) async {
        if let prev = lastGeocodedLocation, prev.distance(from: location) < 400 {
            return
        }
        lastGeocodedLocation = location

        guard let request = MKReverseGeocodingRequest(location: location),
              let items = try? await request.mapItems,
              let first = items.first else {
            return
        }
        if let cityContext = first.addressRepresentations?.cityWithContext, !cityContext.isEmpty {
            self.locationLabel = cityContext
        } else if let shortAddr = first.address?.shortAddress, !shortAddr.isEmpty {
            self.locationLabel = shortAddr
        } else if let name = first.name, !name.isEmpty {
            self.locationLabel = name
        }
    }
}
