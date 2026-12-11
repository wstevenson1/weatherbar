import Foundation

public enum ClothingLevel: Int, Sendable, Comparable {
    case tshirt, lightLayer, lightJacket, heavyJacket, winterCoat
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    public var title: String {
        switch self {
        case .tshirt: return "T-shirt weather"
        case .lightLayer: return "Light layer"
        case .lightJacket: return "Light jacket"
        case .heavyJacket: return "Heavy jacket"
        case .winterCoat: return "Winter coat"
        }
    }
    public var symbol: String {
        switch self {
        case .tshirt: return "tshirt.fill"
        case .lightLayer: return "tshirt"
        case .lightJacket, .heavyJacket: return "figure.stand"
        case .winterCoat: return "snowflake"
        }
    }
}

public enum UmbrellaAdvice: Sendable, Equatable {
    case yes, maybe, no
    public var title: String {
        switch self {
        case .yes: return "Take an umbrella"
        case .maybe: return "Maybe pack a compact umbrella"
        case .no: return "No umbrella needed"
        }
    }
    public var symbol: String { self == .no ? "umbrella" : "umbrella.fill" }
}

public struct DressAdvice: Sendable, Equatable {
    public var level: ClothingLevel
    public var accessories: [String]
    public var umbrella: UmbrellaAdvice
    public var umbrellaText: String
    public var reason: String
}

/// All thresholds are in °F / mph / percent so they can later be made user-configurable.
public struct DressAdvisor: Sendable, Codable, Equatable {
    public var tshirtMin = 75.0
    public var lightLayerMin = 62.0
    public var lightJacketMin = 48.0
    public var heavyJacketMin = 33.0
    public var hatGlovesBelow = 25.0
    public var layersSpread = 20.0
    public var windyMph = 20.0
    public var hotF = 85.0
    public var umbrellaYes = 40.0
    public var umbrellaMaybe = 20.0

    public init() {}

    public func advise(lowF lo: Double, highF hi: Double, rainChance: Double, windMph: Double, snow: Bool = false) -> DressAdvice {
        let mid = (lo + hi) / 2
        let level: ClothingLevel
        switch mid {
        case tshirtMin...: level = .tshirt
        case lightLayerMin...: level = .lightLayer
        case lightJacketMin...: level = .lightJacket
        case heavyJacketMin...: level = .heavyJacket
        default: level = .winterCoat
        }

        var extras: [String] = []
        if hi - lo >= layersSpread { extras.append("Dress in layers") }
        if windMph >= windyMph && mid < 60 { extras.append("Windbreaker or scarf") }
        if lo < hatGlovesBelow { extras.append("Hat & gloves") }
        if hi >= hotF { extras.append("Sunscreen & water") }
        if snow { extras.append("Waterproof boots") }

        let umbrella: UmbrellaAdvice = rainChance >= umbrellaYes ? .yes : (rainChance >= umbrellaMaybe ? .maybe : .no)
        let kind = snow ? "snow" : "rain"
        let umbrellaText: String
        switch (umbrella, snow) {
        case (.yes, true): umbrellaText = "Snow likely (\(Int(rainChance))%) — wear a hood or take an umbrella"
        case (.maybe, true): umbrellaText = "Chance of snow (\(Int(rainChance))%) — a hood will do"
        case (.yes, false): umbrellaText = "Take an umbrella — \(Int(rainChance))% chance of \(kind)"
        case (.maybe, false): umbrellaText = "Maybe pack a compact umbrella — \(Int(rainChance))% chance of \(kind)"
        case (.no, _): umbrellaText = "No umbrella needed — \(Int(rainChance))% chance of precipitation"
        }

        let reason = lo.rounded() == hi.rounded()
            ? "Feels like \(Int(lo.rounded()))°F today"
            : "Feels like \(Int(lo.rounded()))–\(Int(hi.rounded()))°F today"
        return DressAdvice(level: level, accessories: extras, umbrella: umbrella, umbrellaText: umbrellaText, reason: reason)
    }
}
