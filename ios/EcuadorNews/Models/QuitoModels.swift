import CoreLocation
import Foundation
import MapKit

// MARK: - Cloud Feed Models (quito.json)

struct QuitoFeedResponse: Codable, Sendable {
    let schemaVersion: String
    let generatedAt: String
    let city: String
    let picoYPlacaNotice: PicoYPlacaNotice?
    let trafficAlerts: [QuitoTrafficAlert]
    let serviceNotices: [QuitoServiceNotice]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case generatedAt = "generated_at"
        case city
        case picoYPlacaNotice = "pico_y_placa_notice"
        case trafficAlerts = "traffic_alerts"
        case serviceNotices = "service_notices"
    }
}

struct PicoYPlacaNotice: Codable, Sendable, Hashable {
    let status: String
    let title: String
    let summary: String?
    let sourceName: String
    let publishedAt: String?
    let storyId: String?
    let url: String?

    var resolvedURL: URL? {
        guard let url, !url.isEmpty else { return nil }
        return URL(string: url)
    }

    enum CodingKeys: String, CodingKey {
        case status
        case title
        case summary
        case sourceName = "source_name"
        case publishedAt = "published_at"
        case storyId = "story_id"
        case url
    }
}

struct QuitoTrafficAlert: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let summary: String?
    let corridor: String
    let latitude: Double
    let longitude: Double
    let severity: String
    let sourceName: String
    let publishedAt: String
    let storyId: String?
    let url: String?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }

    var isHighSeverity: Bool {
        severity.lowercased() == "high"
    }

    var resolvedURL: URL? {
        guard let url, !url.isEmpty else { return nil }
        return URL(string: url)
    }

    var relativeTimeText: String {
        guard let dt = EditorialDateFormatter.parseISO(publishedAt) else { return "Reciente" }
        return EditorialDateFormatter.relativeString(from: dt)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case summary
        case corridor
        case latitude
        case longitude
        case severity
        case sourceName = "source_name"
        case publishedAt = "published_at"
        case storyId = "story_id"
        case url
    }
}

struct QuitoServiceNotice: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let service: String // "water" | "power"
    let provider: String // "EPMAPS" | "EEQ"
    let title: String
    let summary: String
    let sourceName: String
    let publishedAt: String
    let url: String?

    var isWater: Bool { service.lowercased() == "water" }

    var resolvedURL: URL? {
        guard let url, !url.isEmpty else { return nil }
        return URL(string: url)
    }

    var relativeTimeText: String {
        guard let dt = EditorialDateFormatter.parseISO(publishedAt) else { return "Reciente" }
        return EditorialDateFormatter.relativeString(from: dt)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case service
        case provider
        case title
        case summary
        case sourceName = "source_name"
        case publishedAt = "published_at"
        case url
    }
}

// MARK: - Open-Meteo Weather Models

struct QuitoWeatherSnapshot: Sendable {
    let fetchedAt: Date
    let temperatureC: Double
    let apparentTemperatureC: Double
    let humidityPercent: Int
    let precipitationMM: Double
    let windSpeedKmh: Double
    let uvIndex: Double
    let weatherCode: Int
    let isDay: Bool
    let hourly: [HourlyWeatherPoint]
    let daily: [DailyWeatherPoint]

    var conditionLabel: String {
        Self.describeWMO(code: weatherCode)
    }

    var symbolName: String {
        Self.symbolForWMO(code: weatherCode, isDay: isDay)
    }

    var uvCategory: (label: String, isHigh: Bool) {
        switch uvIndex {
        case ..<3: return ("Bajo", false)
        case 3..<6: return ("Moderado", false)
        case 6..<8: return ("Alto", true)
        case 8..<11: return ("Muy alto", true)
        default: return ("Extremo", true)
        }
    }

    var currentRainProbability: Int {
        hourly.first?.rainProbability ?? 0
    }

    var nextRainHint: String? {
        if let rainy = hourly.prefix(6).first(where: { $0.rainProbability >= 50 }) {
            return "Lluvia \(rainy.hourLabel) (\(rainy.rainProbability)%)"
        }
        return nil
    }

    static func describeWMO(code: Int) -> String {
        switch code {
        case 0: return "Despejado"
        case 1: return "Mayormente despejado"
        case 2: return "Parcialmente nublado"
        case 3: return "Nublado"
        case 45, 48: return "Neblina"
        case 51, 53, 55: return "Llovizna"
        case 61, 63: return "Lluvia"
        case 65: return "Lluvia fuerte"
        case 80, 81: return "Chubascos"
        case 82: return "Chubascos fuertes"
        case 95, 96, 99: return "Tormenta eléctrica"
        default: return "Variable"
        }
    }

    static func symbolForWMO(code: Int, isDay: Bool) -> String {
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55: return "cloud.drizzle.fill"
        case 61, 63, 65: return "cloud.rain.fill"
        case 80, 81, 82: return "cloud.heavyrain.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }
}

struct HourlyWeatherPoint: Identifiable, Sendable {
    let id: String
    let hourLabel: String
    let temperatureC: Double
    let rainProbability: Int
    let weatherCode: Int
}

struct DailyWeatherPoint: Identifiable, Sendable {
    let id: String
    let dayLabel: String
    let maxTempC: Double
    let minTempC: Double
    let rainProbabilityMax: Int
    let uvIndexMax: Double
    let weatherCode: Int
}

// MARK: - Saved Key Places (e.g. Casa, Oficina) & Smart Context Routes

struct SavedKeyPlace: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var address: String
    var icon: String
    var latitude: Double
    var longitude: Double

    init(id: UUID = UUID(), name: String, address: String, icon: String = "mappin.circle.fill", latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.address = address
        self.icon = icon
        self.latitude = latitude
        self.longitude = longitude
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}

enum RouteTrafficSeverity: String, Sendable {
    case fluid = "Fluido"
    case moderate = "Moderado"
    case heavy = "Congestionado"
}

struct ComputedPlaceRoute: Identifiable {
    let place: SavedKeyPlace
    let route: MKRoute
    let expectedMinutes: Int
    let distanceKm: Double
    let severity: RouteTrafficSeverity
    let matchedAlerts: [QuitoTrafficAlert]

    var id: UUID { place.id }

    var hasAlert: Bool {
        !matchedAlerts.isEmpty || severity == .heavy
    }

    var primaryRoadSummary: String {
        let named = route.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !named.isEmpty { return "Vía \(named)" }
        return String(format: "%.1f km", distanceKm)
    }
}
