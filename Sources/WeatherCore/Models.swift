import Foundation

public enum Units: String, CaseIterable, Codable, Sendable {
    case imperial, metric
    public var tempUnit: String { self == .imperial ? "°F" : "°C" }
    public var speedUnit: String { self == .imperial ? "mph" : "km/h" }
    var apiTemp: String { self == .imperial ? "fahrenheit" : "celsius" }
    var apiWind: String { self == .imperial ? "mph" : "kmh" }
    /// Convert a temperature expressed in `self` units to `other` units.
    public func convert(_ t: Double, to other: Units) -> Double {
        if self == other { return t }
        return self == .imperial ? (t - 32) * 5 / 9 : t * 9 / 5 + 32
    }
    public func toFahrenheit(_ t: Double) -> Double { self == .imperial ? t : t * 9 / 5 + 32 }
    public func toMph(_ s: Double) -> Double { self == .imperial ? s : s / 1.609344 }
}

public struct Location: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var region: String?
    public var latitude: Double
    public var longitude: Double
    public var id: String { String(format: "%.3f,%.3f", latitude, longitude) }
    public var displayName: String { [name, region].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ") }
    public init(name: String, region: String? = nil, latitude: Double, longitude: Double) {
        self.name = name; self.region = region; self.latitude = latitude; self.longitude = longitude
    }
}

public struct CurrentConditions: Sendable {
    public var temperature: Double
    public var feelsLike: Double
    public var humidity: Double
    public var windSpeed: Double
    public var windGust: Double
    public var windDirection: Double
    public var weatherCode: Int
    public var isDay: Bool
    public var precipitation: Double
    public var condition: WeatherCondition { WeatherCondition(code: weatherCode) }
    public var windCompass: String { Compass.name(for: windDirection) }
}

public struct HourPoint: Sendable, Identifiable {
    public var time: Date
    public var temperature: Double
    public var feelsLike: Double
    public var precipProbability: Double
    public var weatherCode: Int
    public var isDay: Bool
    /// Gust speed in the snapshot's units (mph or km/h).
    public var windGust: Double = 0
    public var uvIndex: Double = 0
    public var id: Date { time }
    public var condition: WeatherCondition { WeatherCondition(code: weatherCode) }
}

public struct DayPoint: Sendable, Identifiable {
    public var date: Date
    public var high: Double
    public var low: Double
    public var precipProbability: Double
    public var weatherCode: Int
    public var windMax: Double
    public var sunrise: Date?
    public var sunset: Date?
    public var uvIndexMax: Double = 0
    public var id: Date { date }
    public var condition: WeatherCondition { WeatherCondition(code: weatherCode) }
}

public struct WeatherSnapshot: Sendable {
    public var current: CurrentConditions
    public var hours: [HourPoint]
    public var days: [DayPoint]
    public var units: Units
    public var timeZone: TimeZone
    public var fetchedAt: Date

    public var calendar: Calendar {
        var c = Calendar(identifier: .gregorian); c.timeZone = timeZone; return c
    }

    /// Hours from the start of the current hour, next 24.
    public func upcomingHours(from now: Date = Date(), count: Int = 24) -> [HourPoint] {
        let start = now.addingTimeInterval(-3600)
        return Array(hours.filter { $0.time > start }.prefix(count))
    }

    /// Hours between 7am and 10pm local on the day containing `now`.
    public func todaysWakingHours(now: Date = Date()) -> [HourPoint] {
        let cal = calendar
        return hours.filter {
            cal.isDate($0.time, inSameDayAs: now) && (7...22).contains(cal.component(.hour, from: $0.time))
        }
    }

    public func advice(now: Date = Date(), advisor: DressAdvisor = DressAdvisor()) -> DressAdvice {
        var window = todaysWakingHours(now: now)
        // Later in the day, only the remainder matters; fall back if too little is left.
        let remaining = window.filter { $0.time >= now.addingTimeInterval(-3600) }
        if remaining.count >= 3 { window = remaining }
        if window.isEmpty { window = Array(upcomingHours(from: now, count: 12)) }
        let temps = window.map { units.toFahrenheit($0.feelsLike) }
        let lo = temps.min() ?? units.toFahrenheit(current.feelsLike)
        let hi = temps.max() ?? lo
        let rain = window.map(\.precipProbability).max() ?? 0
        let snow = window.contains { WeatherCondition(code: $0.weatherCode).isSnow }
        return advisor.advise(lowF: lo, highF: hi, rainChance: rain, windMph: units.toMph(current.windGust), snow: snow)
    }
}

public enum Compass {
    public static func name(for degrees: Double) -> String {
        let names = ["N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"]
        let i = Int((degrees / 22.5).rounded()) % 16
        return names[(i + 16) % 16]
    }
}
