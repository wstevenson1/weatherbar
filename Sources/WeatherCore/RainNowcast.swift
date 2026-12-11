import Foundation

public struct NowcastSlot: Sendable, Equatable {
    /// End of the 15-minute interval the precipitation total covers.
    public var time: Date
    public var precipMm: Double
    public var weatherCode: Int
}

public enum RainIntensity: Sendable, Equatable {
    case light, moderate, heavy

    /// Classified from millimetres per 15 minutes.
    public init(mmPer15: Double) {
        switch mmPer15 {
        case ..<0.5: self = .light
        case ..<2: self = .moderate
        default: self = .heavy
        }
    }
    public var label: String {
        switch self { case .light: return "light"; case .moderate: return "moderate"; case .heavy: return "heavy" }
    }
}

public struct RainSoonAlert: Sendable, Equatable {
    public var start: Date
    public var minutes: Int          // 0 = already starting
    public var intensity: RainIntensity
    public var isSnow: Bool

    public var title: String { isSnow ? "Snow starting soon" : "Rain starting soon" }

    public var body: String {
        let what = isSnow ? "Snow" : "Rain"
        let when = minutes <= 1 ? "now" : "in about \(minutes) minutes"
        return "\(what) starting \(when) (\(intensity.label)) — \(isSnow ? "bring a hood" : "grab an umbrella")."
    }
}

public struct ThunderAlert: Sendable, Equatable {
    public var minutes: Int   // 0 = already overhead
    public var body: String {
        let when = minutes <= 1 ? "Thunderstorms are in the forecast right now" : "Thunderstorms are forecast within about \(minutes) minutes"
        return "\(when) — lightning is possible. Head indoors; if you hear thunder, you're close enough to be struck."
    }
}

public struct Nowcast: Sendable {
    public var currentMm: Double
    public var slots: [NowcastSlot]
    public var currentCode: Int = 0

    /// Forecast-based (not strike detection): thunderstorm weather codes now or within `windowMinutes`.
    public func thunderAlert(now: Date = Date(), windowMinutes: Int = 60) -> ThunderAlert? {
        func isThunder(_ c: Int) -> Bool { c >= 95 }
        if isThunder(currentCode) { return ThunderAlert(minutes: 0) }
        let limit = now.addingTimeInterval(Double(windowMinutes) * 60)
        guard let slot = slots.first(where: { $0.time > now && $0.time <= limit && isThunder($0.weatherCode) }) else { return nil }
        return ThunderAlert(minutes: max(0, Int((slot.time.addingTimeInterval(-15 * 60).timeIntervalSince(now) / 60).rounded())))
    }

    /// Rain that is about to start: it must be dry right now, and a 15-minute slot ending within
    /// `windowMinutes` must reach `thresholdMm`.
    public func alert(now: Date = Date(), thresholdMm: Double = 0.1, windowMinutes: Int = 30) -> RainSoonAlert? {
        guard currentMm < thresholdMm else { return nil }
        let limit = now.addingTimeInterval(Double(windowMinutes) * 60)
        guard let slot = slots.first(where: { $0.time > now && $0.time <= limit && $0.precipMm >= thresholdMm }) else { return nil }
        let start = slot.time.addingTimeInterval(-15 * 60)
        let minutes = max(0, Int((start.timeIntervalSince(now) / 60).rounded()))
        return RainSoonAlert(start: start, minutes: minutes, intensity: RainIntensity(mmPer15: slot.precipMm),
                             isSnow: WeatherCondition(code: slot.weatherCode).isSnow)
    }
}

struct NowcastResponse: Decodable {
    struct Current: Decodable {
        let precipitation: Double?
        let code: Int?
        enum CodingKeys: String, CodingKey { case precipitation, code = "weather_code" }
    }
    struct Minutely: Decodable {
        let time: [String]
        let precipitation: [Double?]
        let code: [Int?]?
        enum CodingKeys: String, CodingKey { case time, precipitation, code = "weather_code" }
    }
    let utcOffsetSeconds: Int
    let current: Current
    let minutely15: Minutely
    enum CodingKeys: String, CodingKey { case utcOffsetSeconds = "utc_offset_seconds", current, minutely15 = "minutely_15" }
}

/// Open-Meteo 15-minute precipitation. Best in the US, central Europe and Japan; elsewhere it is
/// interpolated from hourly data, so alerts there are less precise.
public struct NowcastClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func fetch(for loc: Location) async throws -> Nowcast {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(loc.latitude)),
            .init(name: "longitude", value: String(loc.longitude)),
            .init(name: "current", value: "precipitation,weather_code"),
            .init(name: "minutely_15", value: "precipitation,weather_code"),
            .init(name: "forecast_minutely_15", value: "8"),
            .init(name: "timezone", value: "auto"),
        ]
        let (data, resp) = try await session.data(from: c.url!)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw WeatherError.badResponse(h.statusCode) }
        return try Self.parse(data)
    }

    public static func parse(_ data: Data) throws -> Nowcast {
        guard let r = try? JSONDecoder().decode(NowcastResponse.self, from: data) else { throw WeatherError.decoding }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: r.utcOffsetSeconds) ?? .current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let m = r.minutely15
        var slots: [NowcastSlot] = []
        for i in m.time.indices {
            guard let t = f.date(from: m.time[i]) else { continue }
            slots.append(NowcastSlot(time: t, precipMm: (m.precipitation[i] ?? nil) ?? 0, weatherCode: (m.code?[i] ?? nil) ?? 0))
        }
        return Nowcast(currentMm: r.current.precipitation ?? 0, slots: slots, currentCode: r.current.code ?? 0)
    }
}
