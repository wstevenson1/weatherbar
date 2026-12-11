import Foundation

public struct MorningSummary: Sendable, Equatable {
    public var title: String
    public var body: String
}

extension WeatherSnapshot {
    /// Summary for the day containing `date` (the moment the notification will fire).
    /// Returns nil when the forecast doesn't cover that day.
    public func morningSummary(for date: Date, locationName: String, advisor: DressAdvisor = DressAdvisor()) -> MorningSummary? {
        guard let day = days.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) else { return nil }
        let a = advice(now: date, advisor: advisor)
        let t = units.tempUnit
        var lines = ["\(day.condition.text). High \(Int(day.high.rounded()))\(t), low \(Int(day.low.rounded()))\(t)."]
        var wear = "Wear: \(a.level.title)"
        if !a.accessories.isEmpty { wear += " (\(a.accessories.joined(separator: ", ")))" }
        lines.append(wear + ".")
        lines.append(a.umbrellaText + ".")
        return MorningSummary(title: "Good morning — \(locationName)", body: lines.joined(separator: " "))
    }
}
