import Foundation

public struct WindAlert: Sendable, Equatable {
    public var start: Date
    /// Peak gust in the snapshot's units.
    public var gust: Double
    public var startsNow: Bool
    public var units: Units

    public func body(timeZone: TimeZone) -> String {
        var f = Date.FormatStyle(timeZone: timeZone).hour(.defaultDigits(amPM: .abbreviated))
        f.locale = Locale(identifier: "en_US")
        let when = startsNow ? "now" : "around \(start.formatted(f))"
        return "Gusts up to \(Int(gust.rounded())) \(units.speedUnit) \(startsNow ? "" : "expected ")\(when) — secure loose items and take care driving."
            .replacingOccurrences(of: "  ", with: " ")
    }
}

extension WeatherSnapshot {
    /// Strongest gust within the next `lookaheadHours` if it reaches `thresholdMph`.
    public func windAlert(now: Date = Date(), thresholdMph: Double, lookaheadHours: Int = 3) -> WindAlert? {
        let hourStart = now.addingTimeInterval(-3600)
        let window = hours.filter { $0.time > hourStart }.prefix(lookaheadHours + 1)
        let hits = window.filter { units.toMph($0.windGust) >= thresholdMph }
        guard let peak = hits.max(by: { $0.windGust < $1.windGust }), let first = hits.first else { return nil }
        return WindAlert(start: first.time, gust: peak.windGust, startsNow: first.time <= now, units: units)
    }
}
