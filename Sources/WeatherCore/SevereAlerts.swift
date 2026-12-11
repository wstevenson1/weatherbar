import Foundation

public enum AlertSeverity: Int, Sendable, Comparable, Codable {
    case unknown, minor, moderate, severe, extreme
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    init(_ s: String?) {
        switch s?.lowercased() {
        case "extreme": self = .extreme
        case "severe": self = .severe
        case "moderate": self = .moderate
        case "minor": self = .minor
        default: self = .unknown
        }
    }
}

public struct SevereAlert: Sendable, Equatable, Identifiable {
    public var id: String
    public var event: String
    public var headline: String
    public var severity: AlertSeverity
    public var expires: Date?

    public var isTornado: Bool { event.localizedCaseInsensitiveContains("tornado") }
    public var isTornadoWarning: Bool { isTornado && event.localizedCaseInsensitiveContains("warning") }
    public var isTornadoWatch: Bool { isTornado && event.localizedCaseInsensitiveContains("watch") }

    /// Alerts that may break through quiet hours: tornado warnings/emergencies and flash flood warnings/emergencies.
    public var isLifeThreatening: Bool {
        func has(_ t: String) -> Bool { event.localizedCaseInsensitiveContains(t) }
        return (isTornado && (has("warning") || has("emergency"))) || (isFlashFlood && (has("warning") || has("emergency")))
    }

    public var isFlood: Bool { event.localizedCaseInsensitiveContains("flood") }
    public var isFlashFlood: Bool { event.localizedCaseInsensitiveContains("flash flood") }
    /// Flood watches, warnings and emergencies are worth a notification; advisories/statements are banner-only.
    public var isFloodNotifiable: Bool {
        isFlood && ["warning", "watch", "emergency"].contains { event.localizedCaseInsensitiveContains($0) }
    }

    public var floodAdvice: String {
        let isWatch = event.localizedCaseInsensitiveContains("watch")
        if isFlashFlood && !isWatch { return "Move to higher ground now. Never drive through flooded roads — turn around, don't drown." }
        if isWatch { return "Flooding is possible. Avoid low-lying areas and be ready to move to higher ground." }
        return "Flooding is occurring or imminent. Avoid flooded roads and low-lying areas."
    }

    public var isHeat: Bool { event.localizedCaseInsensitiveContains("heat") }
    /// Heat advisories are the common, actionable level, so advisories notify too (unlike flood/winter).
    public var isHeatNotifiable: Bool {
        isHeat && ["advisory", "warning", "watch"].contains { event.localizedCaseInsensitiveContains($0) }
    }

    public var heatAdvice: String {
        func has(_ t: String) -> Bool { event.localizedCaseInsensitiveContains(t) }
        if has("watch") { return "Dangerous heat is possible. Plan to limit outdoor activity and know where you can cool off." }
        if has("warning") {
            return "Dangerous heat. Stay in air conditioning, drink plenty of water, and never leave people or pets in a parked car."
        }
        return "Hot conditions. Limit outdoor activity to mornings and evenings, drink water, take breaks in shade or AC, and check on elderly neighbors."
    }

    public var isWinter: Bool {
        ["winter storm", "blizzard", "ice storm", "snow", "wind chill", "extreme cold",
         "freezing rain", "winter weather", "sleet"].contains { event.localizedCaseInsensitiveContains($0) }
    }
    /// Watches and warnings notify; advisories/statements are banner-only.
    public var isWinterNotifiable: Bool {
        isWinter && ["warning", "watch"].contains { event.localizedCaseInsensitiveContains($0) }
    }

    public var winterAdvice: String {
        func has(_ t: String) -> Bool { event.localizedCaseInsensitiveContains(t) }
        if has("watch") { return "Winter storm conditions are possible. Prepare now: fuel up, stock supplies, charge devices." }
        if has("blizzard") { return "Avoid travel. If you must go, carry blankets, food, water and a full tank." }
        if has("ice storm") || has("freezing rain") {
            return "Roads and walkways will be dangerously icy and power outages are possible. Stay off the roads and charge devices."
        }
        if has("wind chill") || has("extreme cold") {
            return "Limit time outdoors, cover exposed skin, and check on neighbors and pets."
        }
        return "Heavy snow or ice expected. Avoid unnecessary travel and keep emergency supplies handy."
    }

    /// Notification wording for tornado alerts.
    public var tornadoAdvice: String {
        if isTornadoWarning { return "Take shelter now — go to the lowest floor, an interior room away from windows." }
        if isTornadoWatch { return "Conditions are favorable for tornadoes. Stay alert and know where you'd shelter." }
        return "Follow local guidance."
    }
}

struct NWSResponse: Decodable {
    struct Feature: Decodable {
        struct Props: Decodable {
            let event: String?
            let headline: String?
            let severity: String?
            let expires: String?
            let ends: String?
        }
        let id: String?
        let properties: Props
    }
    let features: [Feature]
}

/// US National Weather Service active alerts (free, no key; US locations only).
public struct SevereAlertClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func fetch(for loc: Location) async throws -> [SevereAlert] {
        var c = URLComponents(string: "https://api.weather.gov/alerts/active")!
        c.queryItems = [.init(name: "point", value: String(format: "%.4f,%.4f", loc.latitude, loc.longitude))]
        var req = URLRequest(url: c.url!)
        // NWS asks for an identifying User-Agent.
        req.setValue("WeatherBar (github.com/wstevenson1/weatherbar)", forHTTPHeaderField: "User-Agent")
        req.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        let (data, resp) = try await session.data(for: req)
        if let h = resp as? HTTPURLResponse {
            // 400/404: location outside NWS coverage (non-US) → no alerts.
            if h.statusCode == 400 || h.statusCode == 404 { return [] }
            if h.statusCode != 200 { throw WeatherError.badResponse(h.statusCode) }
        }
        return try Self.parse(data)
    }

    public static func parse(_ data: Data, now: Date = Date()) throws -> [SevereAlert] {
        guard let r = try? JSONDecoder().decode(NWSResponse.self, from: data) else { throw WeatherError.decoding }
        let iso = ISO8601DateFormatter()
        let alerts: [SevereAlert] = r.features.compactMap { f in
            guard let event = f.properties.event else { return nil }
            let exp = (f.properties.ends ?? f.properties.expires).flatMap { iso.date(from: $0) }
            if let exp, exp < now { return nil }
            return SevereAlert(id: f.id ?? event, event: event,
                               headline: f.properties.headline ?? event,
                               severity: AlertSeverity(f.properties.severity), expires: exp)
        }
        return alerts.sorted { $0.severity > $1.severity }
    }
}
