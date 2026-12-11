import Foundation

/// A number that the NHC feed sometimes sends as a JSON string and sometimes as a number.
struct FlexDouble: Decodable {
    let value: Double?
    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let d = try? c.decode(Double.self) { value = d }
        else if let s = try? c.decode(String.self) { value = Double(s) }
        else { value = nil }
    }
}

struct NHCResponse: Decodable {
    struct Storm: Decodable {
        let id: String?
        let name: String?
        let classification: String?
        let intensity: FlexDouble?
        let latitudeNumeric: FlexDouble?
        let longitudeNumeric: FlexDouble?
        let movementDir: FlexDouble?
        let movementSpeed: FlexDouble?
    }
    let activeStorms: [Storm]
}

public struct TropicalStorm: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
    public var classification: String
    public var windKt: Double
    public var latitude: Double
    public var longitude: Double
    public var movementDir: Double?
    public var movementMph: Double?

    public var windMph: Double { windKt * 1.15078 }

    /// Saffir–Simpson category (1–5) for hurricanes, nil otherwise.
    public var category: Int? {
        guard classification == "HU" else { return nil }
        switch windKt {
        case ..<83: return 1
        case ..<96: return 2
        case ..<113: return 3
        case ..<137: return 4
        default: return 5
        }
    }

    public var kind: String {
        switch classification {
        case "HU": return "Hurricane"
        case "TS": return "Tropical Storm"
        case "TD": return "Tropical Depression"
        case "STS": return "Subtropical Storm"
        case "STD": return "Subtropical Depression"
        case "PTC": return "Potential Tropical Cyclone"
        default: return "Tropical Cyclone"
        }
    }

    /// e.g. "Hurricane Milton" / "Tropical Storm Alberto".
    public var title: String { name.isEmpty ? kind : "\(kind) \(name)" }

    /// Changes when the storm strengthens across a category, used to re-notify on upgrades.
    public var stageKey: String { "\(id)-\(classification)\(category.map(String.init) ?? "")" }
}

public struct NearbyStorm: Sendable, Equatable, Identifiable {
    public var storm: TropicalStorm
    public var distanceMiles: Double
    /// Compass bearing from the user's location toward the storm.
    public var bearing: Double
    public var id: String { storm.id }

    public func summary(locationName: String, units: Units) -> String {
        let dist = units == .imperial ? "\(Int(distanceMiles.rounded())) mi" : "\(Int((distanceMiles * 1.609344).rounded())) km"
        var detail = [String]()
        if let c = storm.category { detail.append("Cat \(c)") }
        let wind = units == .imperial ? Int(storm.windMph.rounded()) : Int((storm.windMph * 1.609344).rounded())
        detail.append("\(wind) \(units.speedUnit)")
        var s = "\(storm.title) (\(detail.joined(separator: ", "))) is \(dist) \(Compass.name(for: bearing)) of \(locationName)"
        if let dir = storm.movementDir, let spd = storm.movementMph, spd > 0 {
            let v = units == .imperial ? Int(spd.rounded()) : Int((spd * 1.609344).rounded())
            s += ", moving \(Compass.name(for: dir)) at \(v) \(units.speedUnit)"
        }
        return s + "."
    }
}

public enum Geo {
    public static func distanceMiles(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 3958.8
        let p1 = lat1 * .pi / 180, p2 = lat2 * .pi / 180
        let dp = (lat2 - lat1) * .pi / 180, dl = (lon2 - lon1) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }

    public static func bearing(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let p1 = lat1 * .pi / 180, p2 = lat2 * .pi / 180, dl = (lon2 - lon1) * .pi / 180
        let y = sin(dl) * cos(p2)
        let x = cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }
}

/// National Hurricane Center active storms (free, no key; Atlantic + East/Central Pacific).
public struct HurricaneClient: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func fetch() async throws -> [TropicalStorm] {
        var req = URLRequest(url: URL(string: "https://www.nhc.noaa.gov/CurrentStorms.json")!)
        req.setValue("WeatherBar (github.com/wstevenson1/weatherbar)", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await session.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw WeatherError.badResponse(h.statusCode) }
        return try Self.parse(data)
    }

    public static func parse(_ data: Data) throws -> [TropicalStorm] {
        guard let r = try? JSONDecoder().decode(NHCResponse.self, from: data) else { throw WeatherError.decoding }
        return r.activeStorms.compactMap { s in
            guard let lat = s.latitudeNumeric?.value, let lon = s.longitudeNumeric?.value else { return nil }
            let name = s.name ?? ""
            return TropicalStorm(id: s.id ?? name, name: name, classification: s.classification ?? "",
                                 windKt: s.intensity?.value ?? 0, latitude: lat, longitude: lon,
                                 movementDir: s.movementDir?.value, movementMph: s.movementSpeed?.value)
        }
    }

    public static func nearby(_ storms: [TropicalStorm], to loc: Location, radiusMiles: Double) -> [NearbyStorm] {
        storms.map {
            NearbyStorm(storm: $0,
                        distanceMiles: Geo.distanceMiles(loc.latitude, loc.longitude, $0.latitude, $0.longitude),
                        bearing: Geo.bearing(loc.latitude, loc.longitude, $0.latitude, $0.longitude))
        }
        .filter { $0.distanceMiles <= radiusMiles }
        .sorted { $0.distanceMiles < $1.distanceMiles }
    }
}
