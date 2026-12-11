import Foundation

public struct FreezeAlert: Sendable, Equatable {
    /// Coldest forecast air temperature overnight, in the snapshot's units.
    public var low: Double
    public var lowTime: Date
    public var units: Units
    public var isFreeze: Bool   // low at or below 32°F (0°C); otherwise frost

    public var title: String { isFreeze ? "Freeze tonight" : "Frost tonight" }

    public func body(timeZone: TimeZone) -> String {
        var f = Date.FormatStyle(timeZone: timeZone).hour(.defaultDigits(amPM: .abbreviated))
        f.locale = Locale(identifier: "en_US")
        let t = "\(Int(low.rounded()))\(units.tempUnit)"
        let at = lowTime.formatted(f)
        return isFreeze
            ? "Overnight low of \(t) around \(at) — protect plants, cover exposed pipes and bring pets inside."
            : "Frost possible: low of \(t) around \(at) — cover tender plants."
    }
}

extension WeatherSnapshot {
    /// Evening heads-up (3 PM onward) when the overnight low, through 9 AM tomorrow, is at or below `thresholdF`.
    public func freezeAlert(now: Date = Date(), thresholdF: Double = 32) -> FreezeAlert? {
        let cal = calendar
        guard cal.component(.hour, from: now) >= 15,
              let end = cal.date(byAdding: .hour, value: 24 + 9, to: cal.startOfDay(for: now)) else { return nil }
        let window = hours.filter { $0.time > now.addingTimeInterval(-3600) && $0.time <= end }
        guard let coldest = window.min(by: { $0.temperature < $1.temperature }),
              units.toFahrenheit(coldest.temperature) <= thresholdF else { return nil }
        return FreezeAlert(low: coldest.temperature, lowTime: coldest.time, units: units,
                           isFreeze: units.toFahrenheit(coldest.temperature) <= 32.0001)
    }
}
