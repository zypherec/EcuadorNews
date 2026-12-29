import CoreLocation
import Foundation
import MapKit
import Observation
import UserNotifications

@MainActor
@Observable
final class QuitoMobilityManager: NSObject, MKLocalSearchCompleterDelegate {
    static let shared = QuitoMobilityManager()

    private static let placesStorageKey = "EcuadorNews.quito.savedKeyPlaces"
    private static let alertsEnabledKey = "EcuadorNews.quito.routeAlertsEnabled"
    private static let lastNotifiedKey = "EcuadorNews.quito.lastNotifiedAlerts"

    /// Distance threshold (meters): if user is already within 350m of a saved place (e.g. Casa or Oficina),
    /// skip routing to that place and only monitor routes to the OTHER saved key places.
    private static let hereRadiusMeters: CLLocationDistance = 350

    var savedPlaces: [SavedKeyPlace] = []
    var activeRoutes: [ComputedPlaceRoute] = []
    var selectedPlaceID: UUID?
    var isCalculatingRoutes: Bool = false

    var routeAlertsEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(routeAlertsEnabled, forKey: Self.alertsEnabledKey)
            if routeAlertsEnabled {
                Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) }
            }
        }
    }

    // Live Apple Maps autocomplete for adding Casa / Oficina / any Quito destination
    var searchQuery: String = "" {
        didSet {
            let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                searchCompletions = []
            } else {
                completer.queryFragment = trimmed
            }
        }
    }
    var searchCompletions: [MKLocalSearchCompletion] = []

    private let completer = MKLocalSearchCompleter()

    override private init() {
        super.init()
        if UserDefaults.standard.object(forKey: Self.alertsEnabledKey) == nil {
            self.routeAlertsEnabled = true
        } else {
            self.routeAlertsEnabled = UserDefaults.standard.bool(forKey: Self.alertsEnabledKey)
        }
        loadPlaces()

        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
        completer.region = MKCoordinateRegion(
            center: QuitoLocationService.defaultQuitoCoordinate,
            latitudinalMeters: 42_000,
            longitudinalMeters: 42_000
        )
    }

    var selectedRoute: ComputedPlaceRoute? {
        if let id = selectedPlaceID, let matched = activeRoutes.first(where: { $0.place.id == id }) {
            return matched
        }
        return activeRoutes.first
    }

    /// Saved place where the user is currently located (within 350m), if any.
    func currentPlaceAtUser(userLocation: CLLocation) -> SavedKeyPlace? {
        savedPlaces.first(where: { $0.location.distance(from: userLocation) <= Self.hereRadiusMeters })
    }

    // MARK: - Manage Saved Key Places

    func addPlace(_ place: SavedKeyPlace) {
        savedPlaces.append(place)
        persistPlaces()
    }

    func removePlace(_ id: UUID) {
        savedPlaces.removeAll(where: { $0.id == id })
        activeRoutes.removeAll(where: { $0.place.id == id })
        if selectedPlaceID == id {
            selectedPlaceID = activeRoutes.first?.place.id
        }
        persistPlaces()
    }

    func resolveCompletion(_ completion: MKLocalSearchCompletion, customName: String, icon: String) async -> SavedKeyPlace? {
        let request = MKLocalSearch.Request(completion: completion)
        request.region = MKCoordinateRegion(
            center: QuitoLocationService.defaultQuitoCoordinate,
            latitudinalMeters: 48_000,
            longitudinalMeters: 48_000
        )
        let search = MKLocalSearch(request: request)
        guard let response = try? await search.start(),
              let item = response.mapItems.first else {
            return nil
        }
        let coord = item.location.coordinate
        let finalName = customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? completion.title
            : customName.trimmingCharacters(in: .whitespacesAndNewlines)
        let addr = completion.subtitle.isEmpty ? completion.title : completion.subtitle
        return SavedKeyPlace(
            name: finalName,
            address: addr,
            icon: icon,
            latitude: coord.latitude,
            longitude: coord.longitude
        )
    }

    // MARK: - Context-Aware Live Route Calculation + Incident Matching + Push Notification

    func refreshActiveRoutes(
        from userLocation: CLLocation,
        trafficAlerts: [QuitoTrafficAlert],
        notifyIfAlert: Bool = true
    ) async {
        guard !savedPlaces.isEmpty else {
            activeRoutes = []
            return
        }

        isCalculatingRoutes = true
        defer { isCalculatingRoutes = false }

        // Smart filter: omit whichever saved place the user is ALREADY at (e.g. at Casa -> monitor Oficina only!)
        let destinations = savedPlaces.filter { place in
            place.location.distance(from: userLocation) > Self.hereRadiusMeters
        }

        guard !destinations.isEmpty else {
            activeRoutes = []
            return
        }

        let originItem = MKMapItem(location: userLocation, address: nil)
        var computed: [ComputedPlaceRoute] = []

        for place in destinations {
            let destItem = MKMapItem(location: place.location, address: nil)
            let req = MKDirections.Request()
            req.source = originItem
            req.destination = destItem
            req.transportType = .automobile
            req.departureDate = .now

            do {
                let response = try await MKDirections(request: req).calculate()
                guard let route = response.routes.first else { continue }
                let minutes = max(1, Int(round(route.expectedTravelTime / 60.0)))
                let km = route.distance / 1000.0
                let avgSpeedKmh = km > 0 ? (km / (route.expectedTravelTime / 3600.0)) : 35.0
                let severity: RouteTrafficSeverity
                if avgSpeedKmh < 16 {
                    severity = .heavy
                } else if avgSpeedKmh < 26 {
                    severity = .moderate
                } else {
                    severity = .fluid
                }

                let matched = matchAlerts(trafficAlerts, along: route)
                computed.append(
                    ComputedPlaceRoute(
                        place: place,
                        route: route,
                        expectedMinutes: minutes,
                        distanceKm: km,
                        severity: severity,
                        matchedAlerts: matched
                    )
                )
            } catch {
                continue
            }
        }

        self.activeRoutes = computed
        if selectedPlaceID == nil || !computed.contains(where: { $0.place.id == selectedPlaceID }) {
            self.selectedPlaceID = computed.first?.place.id
        }

        if notifyIfAlert && routeAlertsEnabled {
            await sendRouteNotificationsIfNeeded(for: computed)
        }
    }

    /// Checks whether any Quito traffic alert lies within 1.2 km of the route polyline OR matches a road name on the route.
    private func matchAlerts(_ alerts: [QuitoTrafficAlert], along route: MKRoute) -> [QuitoTrafficAlert] {
        guard !alerts.isEmpty else { return [] }

        let routeRoadNames = (
            [route.name] + route.steps.map(\.instructions)
        ).joined(separator: " ").lowercased()

        // Sample coordinates along the MKPolyline
        let ptCount = route.polyline.pointCount
        let pts = route.polyline.points()
        let step = max(1, ptCount / 40)
        var sampledLocations: [CLLocation] = []
        var i = 0
        while i < ptCount {
            let coord = pts[i].coordinate
            sampledLocations.append(CLLocation(latitude: coord.latitude, longitude: coord.longitude))
            i += step
        }

        return alerts.filter { alert in
            let corridorClean = alert.corridor.lowercased()
                .replacingOccurrences(of: "av. ", with: "")
                .replacingOccurrences(of: "túnel ", with: "")
            if !corridorClean.isEmpty && routeRoadNames.contains(corridorClean) {
                return true
            }
            let alertLoc = alert.location
            return sampledLocations.contains(where: { $0.distance(from: alertLoc) <= 1_200 })
        }
    }

    private func sendRouteNotificationsIfNeeded(for routes: [ComputedPlaceRoute]) async {
        let now = Date().timeIntervalSince1970
        var history = (UserDefaults.standard.dictionary(forKey: Self.lastNotifiedKey) as? [String: Double]) ?? [:]
        // Prune entries older than 6 hours
        history = history.filter { now - $0.value < 6 * 3600 }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        var changed = false
        for item in routes {
            guard let topAlert = item.matchedAlerts.first else { continue }
            let dedupeKey = "\(item.place.id.uuidString)_\(topAlert.id)"
            if let lastSent = history[dedupeKey], now - lastSent < 2 * 3600 {
                continue
            }

            let content = UNMutableNotificationContent()
            content.title = "⚠️ Alerta en tu ruta a \(item.place.name)"
            content.body = "\(topAlert.corridor): \(topAlert.title). Tiempo estimado actual: \(item.expectedMinutes) min. Toma precaución."
            content.sound = .default

            let req = UNNotificationRequest(
                identifier: "ecuadornews.route.\(dedupeKey)",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            )
            try? await center.add(req)
            history[dedupeKey] = now
            changed = true
        }

        if changed {
            UserDefaults.standard.set(history, forKey: Self.lastNotifiedKey)
        }
    }

    // MARK: - MKLocalSearchCompleterDelegate

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        Task { @MainActor in
            self.searchCompletions = Array(self.completer.results.prefix(6))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {}

    // MARK: - Persistence

    private func loadPlaces() {
        if let data = UserDefaults.standard.data(forKey: Self.placesStorageKey),
           let decoded = try? JSONDecoder().decode([SavedKeyPlace].self, from: data) {
            self.savedPlaces = decoded
        } else {
            self.savedPlaces = []
        }
    }

    private func persistPlaces() {
        if let data = try? JSONEncoder().encode(savedPlaces) {
            UserDefaults.standard.set(data, forKey: Self.placesStorageKey)
        }
    }
}
