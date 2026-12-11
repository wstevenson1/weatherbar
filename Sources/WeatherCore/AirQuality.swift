import Foundation

public enum AQICategory: Int, Sendable, Comparable {
    case good, moderate, unhealthyForSensitive, unhealthy, veryUnhealthy, hazardous
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public init(aqi: Double) {
        switch aqi {
        case ..<51: self = .good
        case ..<101: self = .moderate
        case ..<151: self = .unhealthyForSensitive
        case ..<201: self = .unhealthy
        case ..<301: self = .veryUnhealthy
        default: self = .hazardous
        }
    }

    public var title: String {
        switch self {
        case .good: return "Good"
        case .moderate: return "Moderate"
        case .unhealthyForSensitive: return "Unhealthy for Sensitive Groups"
        case .unhealthy: return "Unhealthy"
        case .veryUnhealthy: return "Very Unhealthy"
        case .hazardous: return "Hazardous"
        }
    }

    public var advice: String {
        switch self {
        case .good, .moderate: return "Air quality is acceptable."
        case .unhealthyForSensitive:
            return "People with asthma, heart or lung disease, children and older adults should limit prolonged outdoor exertion."
        case .unhealthy:
            return "Everyone should reduce prolonged outdoor exertion. Keep windows closed and run an air purifier if you have one."
        case .veryUnhealthy, .hazardous:
            return "Stay indoors with windows closed and an air purifier running. If you must go out, wear a well-fitted N95 mask."
        }
    }
}

public enum PollutantSource: Sendable, Equatable {
    case fineParticles   // PM2.5 — typical of wildfire smoke
    case ozone
    case coarseParticles // PM10 — dust
    case unknown

    public var label: String {
        switch self {
        case .fineParticles: return "fine particles — often wildfire smoke"
        case .ozone: return "ozone"
        case .coarseParticles: return "dust and coarse particles"
        case .unknown: return "mixed pollutants"
        }
    }
}

public struct AirQualityReading: Sendable, Equatable {
    public var time: Date
    public var aqi: Double
    public var pm25Index: Double
    public var pm10Index: Double
    public var ozoneIndex: Double

    public var category: AQICategory { AQICategory(aqi: aqi) }

    /// The pollutant driving the overall AQI (the one with the highest sub-index).
    public var dominant: PollutantSource {
        let top = max(pm25Index, pm10Index, ozoneIndex)
        guard top > 0 else { return .unknown }
        if pm25Index == top { return .fineParticles }
        if ozoneIndex == top { return .ozone }
        return .coarseParticles
    }
}

public struct AirQualitySnapshot: Sendable {
    public var current: AirQualityReading
    public var hours: [AirQualityReading]

    /// Worst reading in the current hour plus the next `lookaheadHours`.
    public func peak(now: Date = Date(), lookaheadHours: Int = 6) -> AirQualityReading {
        let upcoming = hours.filter { $0.time > now.addingTimeInterval(-3600) }.prefix(lookaheadHours + 1)
        return ([current] + upcoming).max(by: { $0.aqi < $1.aqi }) ?? current
    }

    /// Alert when the current/near-term AQI reaches `threshold` (US AQI).
    public func alert(now: Date = Date(), threshold: Double, lookaheadHours: Int = 6) -> AirQualityAlert? {
        let p = peak(now: now, lookaheadHours: lookaheadHours)
        guard p.aqi >= threshold else { return nil }
        return AirQualityAlert(reading: p, startsNow: current.aqi >= threshold)
    }
}

public struct AirQualityAlert: Sendable, Equatable {
    public var reading: AirQualityReading
    public var startsNow: Bool

    public var title: String {
        reading.dominant == .fineParticles ? "Smoky air" : "Poor air quality"
    }

    public func body(timeZone: TimeZone) -> String {
        var f = Date.FormatStyle(timeZone: timeZone).hour(.defaultDigits(amPM: .abbreviated))
        f.locale = Locale(identifier: "en_US")
        let when = startsNow ? "now" : "expected around \(reading.time.formatted(f))"
        return "AQI \(Int(reading.aqi.rounded())) (\(reading.category.title)) \(when) — \(reading.dominant.label). \(reading.category.advice)"
    }
}

struct AirQualityResponse: Decodable {
    struct Current: Decodable {
        let time: String
        let aqi: Double?, pm25: Double?, pm10: Double?, ozone: Double?
        enum CodingKeys: String, CodingKey {
            case time, aqi = "us_aqi", pm25 = "us_aqi_pm2_5", pm10 = "us_aqi_pm10", ozone = "us_aqi_ozone"
        }
    }
    struct Hourly: Decodable {
        let time: [String]
        let aqi: [Double?], pm25: [Double?], pm10: [Double?], ozone: [Double?]
        enum CodingKeys: String, CodingKey {
            case time, aqi = "us_aqi", pm25 = "us_aqi_pm2_5", pm10 = "us_aqi_pm10", ozone = "us_aqi_ozone"
        }
    }
    let utcOffsetSeconds: Int
    let current: Current
    let hourly: Hourly
    enum CodingKeys: String, CodingKey { case utcOffsetSeconds = "utc_offset_seconds", current, hourly }
}

/// Open-Meteo air quality (free, no key, worldwide model data).
public struct AirQualityClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func fetch(for loc: Location) async throws -> AirQualitySnapshot {
        var c = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
        c.queryItems = [
            .init(name: "latitude", value: String(loc.latitude)),
            .init(name: "longitude", value: String(loc.longitude)),
            .init(name: "current", value: "us_aqi,us_aqi_pm2_5,us_aqi_pm10,us_aqi_ozone"),
            .init(name: "hourly", value: "us_aqi,us_aqi_pm2_5,us_aqi_pm10,us_aqi_ozone"),
            .init(name: "forecast_hours", value: "12"),
            .init(name: "timezone", value: "auto"),
        ]
        let (data, resp) = try await session.data(from: c.url!)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw WeatherError.badResponse(h.statusCode) }
        return try Self.parse(data)
    }

    public static func parse(_ data: Data) throws -> AirQualitySnapshot {
        guard let r = try? JSONDecoder().decode(AirQualityResponse.self, from: data) else { throw WeatherError.decoding }
        let tz = TimeZone(secondsFromGMT: r.utcOffsetSeconds) ?? .current
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = tz; f.dateFormat = "yyyy-MM-dd'T'HH:mm"

        guard let ct = f.date(from: r.current.time), let caqi = r.current.aqi else { throw WeatherError.decoding }
        let current = AirQualityReading(time: ct, aqi: caqi, pm25Index: r.current.pm25 ?? 0,
                                        pm10Index: r.current.pm10 ?? 0, ozoneIndex: r.current.ozone ?? 0)
        let h = r.hourly
        var hours: [AirQualityReading] = []
        for i in h.time.indices {
            guard let t = f.date(from: h.time[i]), let a = h.aqi[i] else { continue }
            hours.append(AirQualityReading(time: t, aqi: a, pm25Index: h.pm25[i] ?? 0,
                                           pm10Index: h.pm10[i] ?? 0, ozoneIndex: h.ozone[i] ?? 0))
        }
        return AirQualitySnapshot(current: current, hours: hours)
    }
}
