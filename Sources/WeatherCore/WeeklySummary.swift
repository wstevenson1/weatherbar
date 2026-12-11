import Foundation

extension WeatherSnapshot {
    /// "Week ahead" text for a notification that fires at `date`.
    /// Covers up to 7 days: starting that day if it fires before noon, otherwise the next day.
    /// Returns nil when fewer than 3 forecast days are available.
    public func weeklySummary(firedAt date: Date, locationName: String,
                              advisor: DressAdvisor = DressAdvisor()) -> MorningSummary? {
        let cal = calendar
        let includeToday = cal.component(.hour, from: date) < 12
        let startDay = cal.startOfDay(for: includeToday ? date : (cal.date(byAdding: .day, value: 1, to: date) ?? date))
        let week = Array(days.filter { $0.date >= startDay }.prefix(7))
        guard week.count >= 3 else { return nil }

        var f = Date.FormatStyle(timeZone: timeZone).weekday(.abbreviated)
        f.locale = Locale(identifier: "en_US")
        func name(_ d: DayPoint) -> String { d.date.formatted(f) }
        func deg(_ v: Double) -> String { "\(Int(v.rounded()))°" }

        let highs = week.map(\.high), lows = week.map(\.low)
        var parts = ["Highs \(deg(highs.min()!))–\(deg(highs.max()!)), lows \(deg(lows.min()!))–\(deg(lows.max()!))."]

        let snow = week.filter { $0.condition.isSnow }
        let wet = week.filter { !$0.condition.isSnow && $0.precipProbability >= advisor.umbrellaYes }
        if !wet.isEmpty { parts.append("Umbrella days: \(wet.map(name).joined(separator: ", ")).") }
        if !snow.isEmpty { parts.append("Snow: \(snow.map(name).joined(separator: ", ")).") }
        if wet.isEmpty && snow.isEmpty { parts.append("No rain or snow expected.") }

        if let warm = week.max(by: { $0.high < $1.high }), let cold = week.min(by: { $0.low < $1.low }) {
            parts.append("Warmest \(name(warm)) (\(deg(warm.high))), coldest \(name(cold)) (\(deg(cold.low))).")
        }
        return MorningSummary(title: "Week ahead — \(locationName)", body: parts.joined(separator: " "))
    }
}
