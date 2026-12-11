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
            || has("fire warning") || has("extreme wind warning")
            || (has("tsunami") && has("warning")) || (has("storm surge") && has("warning"))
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

    // MARK: Fire weather

    /// Red Flag Warning, Fire Weather Watch, and Fire Warning (wildfire evacuation guidance).
    public var isFireWeather: Bool {
        event.localizedCaseInsensitiveContains("red flag") || event.localizedCaseInsensitiveContains("fire weather")
            || event.localizedCaseInsensitiveContains("fire warning")
    }
    public var fireAdvice: String {
        func has(_ t: String) -> Bool { event.localizedCaseInsensitiveContains(t) }
        if has("fire warning") { return "A wildfire threatens your area. Be ready to leave and follow official evacuation orders." }
        if has("watch") { return "Critical fire weather may develop. Avoid outdoor burning and anything that could spark a fire." }
        return "Critical fire weather: strong winds, low humidity and dry fuels. No outdoor burning, don't toss cigarettes, and park away from dry grass."
    }

    // MARK: High wind

    /// NWS wind products (High Wind, Wind Advisory, Extreme Wind...). Wind chill and marine/hurricane-force products are excluded.
    public var isWind: Bool {
        event.localizedCaseInsensitiveContains("wind") && !event.localizedCaseInsensitiveContains("chill") && !isCoastalHazard
    }
    public var isWindNotifiable: Bool {
        isWind && ["warning", "watch", "advisory"].contains { event.localizedCaseInsensitiveContains($0) }
    }
    public var windAdvice: String {
        func has(_ t: String) -> Bool { event.localizedCaseInsensitiveContains(t) }
        if has("extreme wind") { return "Extreme winds are imminent. Take shelter now in an interior room away from windows." }
        if has("watch") { return "Damaging winds are possible. Secure outdoor items and charge devices." }
        if has("warning") { return "Damaging winds. Secure outdoor items, stay away from trees and power lines, and expect outages." }
        return "Gusty winds can blow around unsecured objects and make driving difficult, especially for tall vehicles."
    }

    // MARK: Coastal hazards

    /// Rip currents, high surf, marine wind/storm products, storm surge and tsunamis. Coastal flooding is handled by flood alerts.
    public var isCoastalHazard: Bool {
        if isFlood { return false }
        let e = event.lowercased()
        if e == "storm warning" || e == "storm watch" { return true }
        return ["rip current", "high surf", "beach hazard", "small craft", "gale", "hazardous seas",
                "storm surge", "tsunami", "hurricane force wind"].contains { e.contains($0) }
    }
    public var coastalAdvice: String {
        func has(_ t: String) -> Bool { event.localizedCaseInsensitiveContains(t) }
        if has("tsunami") { return "Move to high ground or inland immediately and follow official guidance." }
        if has("storm surge") { return "Life-threatening storm surge. Follow evacuation orders from local officials." }
        if has("rip current") { return "Dangerous currents. Swim near a lifeguard; if caught, swim parallel to shore, then back in." }
        if has("surf") || has("beach") || has("hazardous seas") {
            return "Large waves and strong currents. Stay off rocks and jetties and keep out of the water."
        }
        return "Hazardous conditions for boats. Small vessels should stay in port."
    }

    // MARK: Fog

    public var isFog: Bool { event.localizedCaseInsensitiveContains("fog") }
    public var fogAdvice: String {
        "Visibility may drop below a quarter mile. Slow down, use low-beam headlights and leave extra distance."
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


/// One notification category per alert, in priority order (the first enabled match wins).
public enum AlertCategory: CaseIterable, Sendable {
    case tornado, flood, winter, heat, fire, wind, coastal, fog

    public var emoji: String {
        switch self {
        case .tornado: return "🌪️"; case .flood: return "🌊"; case .winter: return "❄️"; case .heat: return "🥵"
        case .fire: return "🔥"; case .wind: return "💨"; case .coastal: return "🏖️"; case .fog: return "🌫️"
        }
    }
}

extension SevereAlert {
    public func matches(_ c: AlertCategory) -> Bool {
        switch c {
        case .tornado: return isTornado
        case .flood: return isFloodNotifiable
        case .winter: return isWinterNotifiable
        case .heat: return isHeatNotifiable
        case .fire: return isFireWeather
        case .wind: return isWindNotifiable
        case .coastal: return isCoastalHazard
        case .fog: return isFog
        }
    }

    public func advice(for c: AlertCategory) -> String {
        switch c {
        case .tornado: return tornadoAdvice
        case .flood: return floodAdvice
        case .winter: return winterAdvice
        case .heat: return heatAdvice
        case .fire: return fireAdvice
        case .wind: return windAdvice
        case .coastal: return coastalAdvice
        case .fog: return fogAdvice
        }
    }

    /// Picks how this alert should be announced: the first category (in priority order) that is both
    /// enabled and matches, else a generic severe notification when `severeEnabled` and severity is Severe+.
    public func route(enabled: Set<AlertCategory>, severeEnabled: Bool) -> (emoji: String, body: String)? {
        for c in AlertCategory.allCases where enabled.contains(c) && matches(c) {
            return (c.emoji, "\(headline)\n\(advice(for: c))")
        }
        if severeEnabled && severity >= .severe { return ("⚠️", headline) }
        return nil
    }
}
