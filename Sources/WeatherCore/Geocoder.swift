import Foundation

public enum LocationQuery: Equatable {
    case zip(String)
    case city(String)

    public static func classify(_ raw: String) -> LocationQuery {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = s.prefix(5)
        if digits.count == 5, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber),
           s.count == 5 || (s.count == 10 && s.dropFirst(5).first == "-") {
            return .zip(String(digits))
        }
        return .city(s)
    }
}

struct GeocodeResponse: Decodable {
    struct Item: Decodable {
        let name: String
        let latitude: Double
        let longitude: Double
        let admin1: String?
        let countryCode: String?
        enum CodingKeys: String, CodingKey { case name, latitude, longitude, admin1, countryCode = "country_code" }
    }
    let results: [Item]?
}

struct ZipResponse: Decodable {
    struct Place: Decodable {
        let name: String
        let latitude: String
        let longitude: String
        let stateAbbreviation: String
        enum CodingKeys: String, CodingKey {
            case name = "place name", latitude, longitude, stateAbbreviation = "state abbreviation"
        }
    }
    let places: [Place]
}

public struct Geocoder: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func search(_ raw: String) async throws -> [Location] {
        switch LocationQuery.classify(raw) {
        case .zip(let z): return try await lookupZip(z)
        case .city(let c):
            guard c.count >= 2 else { return [] }
            return try await searchCity(c)
        }
    }

    func searchCity(_ name: String) async throws -> [Location] {
        var comps = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        comps.queryItems = [.init(name: "name", value: name), .init(name: "count", value: "8"),
                            .init(name: "language", value: "en"), .init(name: "format", value: "json")]
        let (data, resp) = try await session.data(from: comps.url!)
        if let h = resp as? HTTPURLResponse, h.statusCode != 200 { throw WeatherError.badResponse(h.statusCode) }
        return try Self.parseCities(data)
    }

    public static func parseCities(_ data: Data) throws -> [Location] {
        guard let r = try? JSONDecoder().decode(GeocodeResponse.self, from: data) else { throw WeatherError.decoding }
        return (r.results ?? []).map {
            let region = [$0.admin1, $0.countryCode == "US" ? nil : $0.countryCode].compactMap { $0 }.joined(separator: ", ")
            return Location(name: $0.name, region: region.isEmpty ? nil : region, latitude: $0.latitude, longitude: $0.longitude)
        }
    }

    func lookupZip(_ zip: String) async throws -> [Location] {
        let (data, resp) = try await session.data(from: URL(string: "https://api.zippopotam.us/us/\(zip)")!)
        if let h = resp as? HTTPURLResponse {
            if h.statusCode == 404 { throw WeatherError.notFound(zip) }
            if h.statusCode != 200 { throw WeatherError.badResponse(h.statusCode) }
        }
        return try Self.parseZip(data)
    }

    public static func parseZip(_ data: Data) throws -> [Location] {
        guard let r = try? JSONDecoder().decode(ZipResponse.self, from: data) else { throw WeatherError.decoding }
        return r.places.compactMap {
            guard let la = Double($0.latitude), let lo = Double($0.longitude) else { return nil }
            return Location(name: $0.name, region: $0.stateAbbreviation, latitude: la, longitude: lo)
        }
    }
}
