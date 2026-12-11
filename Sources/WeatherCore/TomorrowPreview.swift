import Foundation

extension WeatherSnapshot {
    /// Evening preview of the day after the one containing `date`, compared with that day.
    /// Returns nil when the forecast doesn't include both days.
    public func tomorrowPreview(firedAt date: Date, locationName: String,
                                advisor: DressAdvisor = DressAdvisor()) -> MorningSummary? {
        let cal = calendar
        guard let tomorrowStart = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: date)),
              let today = days.first(where: { cal.isDate($0.date, inSameDayAs: date) }),
              let tomorrow = days.first(where: { cal.isDate($0.date, inSameDayAs: tomorrowStart) }),
              let morning = cal.date(byAdding: .hour, value: 7, to: tomorrowStart)
        else { return nil }

        let a = advice(now: morning, advisor: advisor)   // 7 AM onward covers tomorrow's waking hours
        let t = units.tempUnit
        var high = "High \(Int(tomorrow.high.rounded()))\(t)"
        let delta = Int((tomorrow.high - today.high).rounded())
        if abs(delta) >= 5 { high += " (\(abs(delta))° \(delta < 0 ? "colder" : "warmer") than today)" }

        var wear = "Wear: \(a.level.title)"
        if !a.accessories.isEmpty { wear += " (\(a.accessories.joined(separator: ", ")))" }

        let body = ["\(tomorrow.condition.text). \(high), low \(Int(tomorrow.low.rounded()))\(t).",
                    wear + ".", a.umbrellaText + "."].joined(separator: " ")
        return MorningSummary(title: "Tomorrow in \(locationName)", body: body)
    }
}
