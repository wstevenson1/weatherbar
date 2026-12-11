import Foundation

public enum WeatherError: LocalizedError {
    case badResponse(Int)
    case notFound(String)
    case decoding

    public var errorDescription: String? {
        switch self {
        case .badResponse(let c): return "Weather service returned HTTP \(c)"
        case .notFound(let q): return "No match for “\(q)”"
        case .decoding: return "Couldn't read weather data"
        }
    }
}

struct ForecastResponse: Decodable {
    struct Current: Decodable {
        let temperature: Double, apparent: Double, humidity: Double
        let wind: Double, gust: Double, dir: Double
        let code: Int, isDay: Int, precip: Double
        enum CodingKeys: String, CodingKey {
            case temperature = "temperature_2m", apparent = "apparent_temperature", humidity = "relative_humidity_2m"
            case wind = "wind_speed_10m", gust = "wind_gusts_10m", dir = "wind_direction_10m"
            case code = "weather_code", isDay = "is_day", precip = "precipitation"
        }
    }
    struct Hourly: Decodable {
        let time: [String]
        let temp: [Double?], apparent: [Double?], prob: [Double?], code: [Int?], isDay: [Int?], gust: [Double?]?, uv: [Double?]?
        enum CodingKeys: String, CodingKey {
            case time, temp = "temperature_2m", apparent = "apparent_temperature", gust = "wind_gusts_10m", uv = "uv_index"
            case prob = "precipitation_probability", code = "weather_code", isDay = "is_day"
        }
    }
    struct Daily: Decodable {
        let time: [String]
        let code: [Int?], max: [Double?], min: [Double?], prob: [Double?], wind: [Double?]
        let sunrise: [String?], sunset: [String?], uvMax: [Double?]?
        enum CodingKeys: String, CodingKey {
            case time, code = "weather_code", max = "temperature_2m_max", min = "temperature_2m_min"
            case prob = "precipitation_probability_max", wind = "wind_speed_10m_max", sunrise, sunset, uvMax = "uv_index_max"
        }
    }
    let utcOffsetSeconds: Int
    let current: Current
    let hourly: Hourly
    let daily: Daily
    enum CodingKeys: String, CodingKey { case utcOffsetSeconds = "utc_offset_seconds", current, hourly, daily }
}

public struct OpenMeteoClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public static func forecastURL(for loc: Location, units: Units) -> URL {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(loc.latitude)),
            .init(name: "longitude", value: String(loc.longitude)),
            .init(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,precipitation,weather_code,wind_speed_10m,wind_gusts_10m,wind_direction_10m,is_day"),
            .init(name: "hourly", value: "temperature_2m,apparent_temperature,precipitation_probability,weather_code,is_day,wind_gusts_10m,uv_index"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max,sunrise,sunset,uv_index_max"),
            .init(name: "temperature_unit", value: units.apiTemp),
            .init(name: "wind_speed_unit", value: units.apiWind),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "14"),
        ]
        return c.url!
    }

    public func fetch(_ loc: Location, units: Units) async throws -> WeatherSnapshot {
        let (data, resp) = try await session.data(from: Self.forecastURL(for: loc, units: units))
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 { throw WeatherError.badResponse(http.statusCode) }
        return try Self.parse(data, units: units)
    }

    public static func parse(_ data: Data, units: Units, now: Date = Date()) throws -> WeatherSnapshot {
        let r: ForecastResponse
        do { r = try JSONDecoder().decode(ForecastResponse.self, from: data) } catch { throw WeatherError.decoding }
        let tz = TimeZone(secondsFromGMT: r.utcOffsetSeconds) ?? .current

        let dt = DateFormatter()
        dt.locale = Locale(identifier: "en_US_POSIX"); dt.timeZone = tz; dt.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let d = DateFormatter()
        d.locale = Locale(identifier: "en_US_POSIX"); d.timeZone = tz; d.dateFormat = "yyyy-MM-dd"

        let h = r.hourly
        var hours: [HourPoint] = []
        for i in h.time.indices {
            guard let t = dt.date(from: h.time[i]), let temp = h.temp[i] else { continue }
            hours.append(HourPoint(time: t, temperature: temp, feelsLike: h.apparent[i] ?? temp,
                                   precipProbability: h.prob[i] ?? 0, weatherCode: h.code[i] ?? 0,
                                   isDay: (h.isDay[i] ?? 1) == 1,
                                   windGust: (h.gust?[i] ?? nil) ?? 0, uvIndex: (h.uv?[i] ?? nil) ?? 0))
        }
        let dd = r.daily
        var days: [DayPoint] = []
        for i in dd.time.indices {
            guard let date = d.date(from: dd.time[i]), let hi = dd.max[i], let lo = dd.min[i] else { continue }
            days.append(DayPoint(date: date, high: hi, low: lo, precipProbability: dd.prob[i] ?? 0,
                                 weatherCode: dd.code[i] ?? 0, windMax: dd.wind[i] ?? 0,
                                 sunrise: dd.sunrise[i].flatMap { dt.date(from: $0) },
                                 sunset: dd.sunset[i].flatMap { dt.date(from: $0) },
                                 uvIndexMax: (dd.uvMax?[i] ?? nil) ?? 0))
        }
        let c = r.current
        let cur = CurrentConditions(temperature: c.temperature, feelsLike: c.apparent, humidity: c.humidity,
                                    windSpeed: c.wind, windGust: c.gust, windDirection: c.dir,
                                    weatherCode: c.code, isDay: c.isDay == 1, precipitation: c.precip)
        return WeatherSnapshot(current: cur, hours: hours, days: days, units: units, timeZone: tz, fetchedAt: now)
    }
}
