import Foundation
import os

@MainActor @Observable
final class WidgetWeather {
    struct Place: Decodable, Sendable {
        let name: String
        let latitude: Double
        let longitude: Double
    }

    struct Reading: Decodable, Sendable {
        let temperature_2m: Double
        let weather_code: Int

        var symbol: String {
            switch weather_code {
            case 0: "sun.max.fill"
            case 1, 2: "cloud.sun.fill"
            case 3: "cloud.fill"
            case 45, 48: "cloud.fog.fill"
            case 71...77, 85, 86: "cloud.snow.fill"
            case 95...99: "cloud.bolt.rain.fill"
            default: "cloud.rain.fill"
            }
        }
    }

    struct Forecast: Decodable, Sendable {
        struct Hours: Decodable, Sendable {
            let time: [TimeInterval]
            let temperature_2m: [Double]
        }
        let current: Reading
        let hourly: Hours
    }

    private struct Search: Decodable, Sendable { let results: [Place]? }
    private(set) var forecast: Forecast?
    private(set) var place: Place?
    private(set) var status = ""
    private(set) var isUpdating = false
    private var refreshed: Date?
    private var request = ""
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        return URLSession(configuration: config)
    }()

    func load(city: String, fahrenheit: Bool) async {
        let key = "\(city):\(fahrenheit)"
        if request == key, let refreshed, Date().timeIntervalSince(refreshed) < 900 { return }
        request = key
        refreshed = nil
        forecast = nil
        place = nil
        isUpdating = !city.isEmpty
        defer { if request == key { isUpdating = false } }
        guard !city.isEmpty else { status = "Choose a city"; return }
        status = "Updating…"
        do {
            let search = URL(string: "https://geocoding-api.open-meteo.com/v1/search")!.appending(queryItems: [
                .init(name: "name", value: city), .init(name: "count", value: "1")
            ])
            let (data, _) = try await session.data(from: search)
            try Task.checkCancellation()
            guard let city = try JSONDecoder().decode(Search.self, from: data).results?.first else {
                status = "City not found"
                return
            }
            let url = URL(string: "https://api.open-meteo.com/v1/forecast")!.appending(queryItems: [
                .init(name: "latitude", value: String(city.latitude)),
                .init(name: "longitude", value: String(city.longitude)),
                .init(name: "current", value: "temperature_2m,weather_code"),
                .init(name: "hourly", value: "temperature_2m"),
                .init(name: "timeformat", value: "unixtime"),
                .init(name: "forecast_hours", value: "6"),
                .init(name: "temperature_unit", value: fahrenheit ? "fahrenheit" : "celsius")
            ])
            let (report, _) = try await session.data(from: url)
            try Task.checkCancellation()
            forecast = try JSONDecoder().decode(Forecast.self, from: report)
            place = city
            refreshed = Date()
        } catch {
            guard !Task.isCancelled else { return }
            Logger().error("Weather: \(error.localizedDescription, privacy: .private)")
            status = "Forecast unavailable"
        }
    }
}
