import CoreLocation
import Foundation
import Observation

@MainActor
@Observable
final class OpenMeteoService {
    static let shared = OpenMeteoService()

    var snapshot: QuitoWeatherSnapshot?
    var isLoading: Bool = false

    private var lastFetchCoord: CLLocationCoordinate2D?

    private init() {}

    func refreshIfNeeded(for coordinate: CLLocationCoordinate2D, force: Bool = false) async {
        if !force, let snap = snapshot, let lastCoord = lastFetchCoord {
            let age = Date().timeIntervalSince(snap.fetchedAt)
            let dist = CLLocation(latitude: lastCoord.latitude, longitude: lastCoord.longitude)
                .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
            if age < 900 && dist < 1200 {
                return
            }
        }

        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let lat = String(format: "%.4f", coordinate.latitude)
        let lon = String(format: "%.4f", coordinate.longitude)
        let urlStr =
            "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,weather_code,wind_speed_10m,uv_index,is_day"
            + "&hourly=temperature_2m,precipitation_probability,weather_code"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max"
            + "&timezone=America%2FGuayaquil&forecast_days=5"

        guard let url = URL(string: urlStr) else { return }

        do {
            let (data, resp) = try await URLSession.shared.data(from: url)
            if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return
            }
            let raw = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            self.snapshot = buildSnapshot(from: raw)
            self.lastFetchCoord = coordinate
        } catch {
            // Preserve last valid snapshot silently on transient network error
        }
    }

    private func buildSnapshot(from raw: OpenMeteoResponse) -> QuitoWeatherSnapshot {
        let tz = TimeZone(identifier: "America/Guayaquil") ?? TimeZone(secondsFromGMT: -5 * 3600)!
        let nowFormatter = DateFormatter()
        nowFormatter.locale = Locale(identifier: "en_US_POSIX")
        nowFormatter.timeZone = tz
        nowFormatter.dateFormat = "yyyy-MM-dd'T'HH"
        let currentHourPrefix = nowFormatter.string(from: .now)

        var hourlyPoints: [HourlyWeatherPoint] = []
        let times = raw.hourly.time
        let temps = raw.hourly.temperature2m
        let probs = raw.hourly.precipitationProbability
        let codes = raw.hourly.weatherCode

        let startIdx = times.firstIndex(where: { $0 >= currentHourPrefix }) ?? 0
        for i in startIdx..<min(startIdx + 12, times.count) {
            let rawTime = times[i]
            let hourText: String
            if rawTime.count >= 13 {
                let start = rawTime.index(rawTime.startIndex, offsetBy: 11)
                let end = rawTime.index(rawTime.startIndex, offsetBy: 13)
                hourText = "\(rawTime[start..<end])h"
            } else {
                hourText = rawTime
            }
            hourlyPoints.append(
                HourlyWeatherPoint(
                    id: rawTime,
                    hourLabel: i == startIdx ? "Ahora" : hourText,
                    temperatureC: i < temps.count ? temps[i] : raw.current.temperature2m,
                    rainProbability: i < probs.count ? probs[i] : 0,
                    weatherCode: i < codes.count ? codes[i] : raw.current.weatherCode
                )
            )
        }

        let inDateDF = DateFormatter()
        inDateDF.locale = Locale(identifier: "en_US_POSIX")
        inDateDF.timeZone = tz
        inDateDF.dateFormat = "yyyy-MM-dd"

        let outDayDF = DateFormatter()
        outDayDF.locale = Locale(identifier: "es_EC")
        outDayDF.timeZone = tz
        outDayDF.dateFormat = "EEE"

        var dailyPoints: [DailyWeatherPoint] = []
        for i in 0..<raw.daily.time.count {
            let dateStr = raw.daily.time[i]
            let label: String
            if i == 0 {
                label = "Hoy"
            } else if let dt = inDateDF.date(from: dateStr) {
                label = outDayDF.string(from: dt).capitalized
            } else {
                label = dateStr
            }
            dailyPoints.append(
                DailyWeatherPoint(
                    id: dateStr,
                    dayLabel: label,
                    maxTempC: i < raw.daily.temperature2mMax.count ? raw.daily.temperature2mMax[i] : 20,
                    minTempC: i < raw.daily.temperature2mMin.count ? raw.daily.temperature2mMin[i] : 10,
                    rainProbabilityMax: i < raw.daily.precipitationProbabilityMax.count ? raw.daily.precipitationProbabilityMax[i] : 0,
                    uvIndexMax: i < raw.daily.uvIndexMax.count ? raw.daily.uvIndexMax[i] : 0,
                    weatherCode: i < raw.daily.weatherCode.count ? raw.daily.weatherCode[i] : 0
                )
            )
        }

        return QuitoWeatherSnapshot(
            fetchedAt: .now,
            temperatureC: raw.current.temperature2m,
            apparentTemperatureC: raw.current.apparentTemperature,
            humidityPercent: raw.current.relativeHumidity2m,
            precipitationMM: raw.current.precipitation,
            windSpeedKmh: raw.current.windSpeed10m,
            uvIndex: raw.current.uvIndex,
            weatherCode: raw.current.weatherCode,
            isDay: raw.current.isDay == 1,
            hourly: hourlyPoints,
            daily: dailyPoints
        )
    }
}

private struct OpenMeteoResponse: Decodable {
    let current: CurrentBlock
    let hourly: HourlyBlock
    let daily: DailyBlock

    struct CurrentBlock: Decodable {
        let temperature2m: Double
        let apparentTemperature: Double
        let relativeHumidity2m: Int
        let precipitation: Double
        let weatherCode: Int
        let windSpeed10m: Double
        let uvIndex: Double
        let isDay: Int

        enum CodingKeys: String, CodingKey {
            case temperature2m = "temperature_2m"
            case apparentTemperature = "apparent_temperature"
            case relativeHumidity2m = "relative_humidity_2m"
            case precipitation
            case weatherCode = "weather_code"
            case windSpeed10m = "wind_speed_10m"
            case uvIndex = "uv_index"
            case isDay = "is_day"
        }
    }

    struct HourlyBlock: Decodable {
        let time: [String]
        let temperature2m: [Double]
        let precipitationProbability: [Int]
        let weatherCode: [Int]

        enum CodingKeys: String, CodingKey {
            case time
            case temperature2m = "temperature_2m"
            case precipitationProbability = "precipitation_probability"
            case weatherCode = "weather_code"
        }
    }

    struct DailyBlock: Decodable {
        let time: [String]
        let weatherCode: [Int]
        let temperature2mMax: [Double]
        let temperature2mMin: [Double]
        let precipitationProbabilityMax: [Int]
        let uvIndexMax: [Double]

        enum CodingKeys: String, CodingKey {
            case time
            case weatherCode = "weather_code"
            case temperature2mMax = "temperature_2m_max"
            case temperature2mMin = "temperature_2m_min"
            case precipitationProbabilityMax = "precipitation_probability_max"
            case uvIndexMax = "uv_index_max"
        }
    }
}
