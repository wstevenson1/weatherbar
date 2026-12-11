import Foundation

public struct RainAlert: Sendable, Equatable {
    public var start: Date
    public var probability: Double
    public var isSnow: Bool
    public var startsNow: Bool

    public var title: String { isSnow ? "Snow expected" : "Rain expected" }

    public func body(timeZone: TimeZone) -> String {
        let what = isSnow ? "Snow" : "Rain"
        var f = Date.FormatStyle(timeZone: timeZone).hour(.defaultDigits(amPM: .abbreviated))
        f.locale = Locale(identifier: "en_US")
        let when = startsNow ? "now" : "around \(start.formatted(f))"
        return "\(what) likely \(when) (\(Int(probability))% chance) — \(isSnow ? "dress warm and take a hood" : "take an umbrella")."
    }
}

extension WeatherSnapshot {
    /// First upcoming hour within `lookaheadHours` whose precipitation chance is at least `threshold`.
    public func rainAlert(now: Date = Date(), threshold: Double, lookaheadHours: Int = 3) -> RainAlert? {
        let hourStart = now.addingTimeInterval(-3600)
        let window = hours.filter { $0.time > hourStart }.prefix(lookaheadHours + 1)
        guard let h = window.first(where: { $0.precipProbability >= threshold }) else { return nil }
        let isSnow = WeatherCondition(code: h.weatherCode).isSnow
        return RainAlert(start: h.time, probability: h.precipProbability, isSnow: isSnow,
                         startsNow: h.time <= now)
    }
}
