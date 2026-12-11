import Foundation

public enum UVCategory: Int, Sendable, Comparable {
    case low, moderate, high, veryHigh, extreme
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public init(index: Double) {
        switch index {
        case ..<3: self = .low
        case ..<6: self = .moderate
        case ..<8: self = .high
        case ..<11: self = .veryHigh
        default: self = .extreme
        }
    }

    public var title: String {
        switch self {
        case .low: return "Low"
        case .moderate: return "Moderate"
        case .high: return "High"
        case .veryHigh: return "Very High"
        case .extreme: return "Extreme"
        }
    }

    public var advice: String {
        switch self {
        case .low: return "No protection needed for most people."
        case .moderate: return "Wear sunscreen (SPF 30+) if you'll be outside for a while."
        case .high: return "Wear SPF 30+ sunscreen, sunglasses and a hat, and seek shade around midday."
        case .veryHigh: return "Wear SPF 30+ sunscreen, sunglasses and a hat. Skin can burn in minutes — seek shade from 10 AM to 4 PM."
        case .extreme: return "Take every precaution: SPF 50+, hat, sunglasses, covering clothing, and avoid the midday sun."
        }
    }
}

public struct UVAlert: Sendable, Equatable {
    public var peak: Double
    public var peakTime: Date

    public var category: UVCategory { UVCategory(index: peak) }

    public func body(timeZone: TimeZone) -> String {
        var f = Date.FormatStyle(timeZone: timeZone).hour(.defaultDigits(amPM: .abbreviated))
        f.locale = Locale(identifier: "en_US")
        return "UV index peaks at \(Int(peak.rounded())) (\(category.title)) around \(peakTime.formatted(f)). \(category.advice)"
    }
}

extension WeatherSnapshot {
    /// Today's remaining peak UV if it reaches `threshold`. Nil once the peak has passed.
    public func uvAlert(now: Date = Date(), threshold: Double) -> UVAlert? {
        let cal = calendar
        let rest = hours.filter { cal.isDate($0.time, inSameDayAs: now) && $0.time > now.addingTimeInterval(-3600) }
        guard let peak = rest.max(by: { $0.uvIndex < $1.uvIndex }), peak.uvIndex >= threshold else { return nil }
        return UVAlert(peak: peak.uvIndex, peakTime: peak.time)
    }

    /// Calendar-day key in the location's time zone, used to send at most one UV alert per day.
    public func dayKey(for date: Date = Date()) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
