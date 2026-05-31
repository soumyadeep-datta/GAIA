import Vision

// Protocol lets us mock VNClassificationObservation in unit tests
// without needing to instantiate it directly
protocol ClassificationResult {
    var identifier: String { get }
    var confidence: Float  { get }
}

// Plain extension — no @preconcurrency needed now that Biome has no
// SwiftUI dependency and carries no @MainActor inference of its own.
extension VNClassificationObservation: ClassificationResult {}

enum Biome: String, CaseIterable, Equatable {
    case forest   = "Forest"
    case ocean    = "Ocean"
    case desert   = "Desert"
    case urban    = "Urban"
    case mountain = "Mountain"
    case field    = "Field"
    case indoor   = "Indoor"
    case unknown  = "Unknown"

    // MARK: - Sound

    var rootFrequency: Float {
        switch self {
        case .forest:   return 174.61
        case .ocean:    return 130.81
        case .desert:   return 146.83
        case .urban:    return 220.00
        case .mountain: return 196.00
        case .field:    return 164.81
        case .indoor:   return 185.00
        case .unknown:  return 174.61
        }
    }

    var musicalScale: [Float] {
        switch self {
        case .forest:   return [0, 2, 3, 5, 7, 10]
        case .ocean:    return [0, 2, 4, 7, 9]
        case .desert:   return [0, 1, 4, 5, 7, 8]
        case .urban:    return [0, 2, 3, 5, 6, 8, 10]
        case .mountain: return [0, 2, 4, 5, 7, 9, 11]
        case .field:    return [0, 2, 4, 6, 7, 9, 11]
        case .indoor:   return [0, 2, 4, 7, 9]
        case .unknown:  return [0, 2, 4, 7, 9]
        }
    }

    var tempo: Double {
        switch self {
        case .forest:   return 52
        case .ocean:    return 38
        case .desert:   return 35
        case .urban:    return 88
        case .mountain: return 48
        case .field:    return 68
        case .indoor:   return 62
        case .unknown:  return 50
        }
    }

    // MARK: - Visual (non-color)
    // color lives in BiomeUI.swift — keeping SwiftUI out of this file
    // prevents @MainActor from being inferred on the whole enum.

    var icon: String {
        switch self {
        case .forest:   return "🌲"
        case .ocean:    return "🌊"
        case .desert:   return "🏜️"
        case .urban:    return "🏙️"
        case .mountain: return "🏔️"
        case .field:    return "🌾"
        case .indoor:   return "🏠"
        case .unknown:  return "✨"
        }
    }

    // MARK: - Classification
    // No nonisolated needed — Biome has no @MainActor inference anymore.

    static func from(observations: [any ClassificationResult]) -> Biome {
        let labels = observations
            .filter { $0.confidence > 0.3 }
            .prefix(10)
            .map { $0.identifier.lowercased() }

        let checks: [(Biome, [String])] = [
            (.ocean,    ["water", "ocean", "sea", "beach", "lake",
                         "river", "waterfall", "coast", "liquid"]),
            (.forest,   ["tree", "forest", "woodland", "jungle",
                         "vegetation", "rainforest", "grove", "plant"]),
            (.mountain, ["mountain", "cliff", "rock", "hill",
                         "glacier", "summit", "canyon", "geological"]),
            (.desert,   ["desert", "sand", "arid", "dune",
                         "savanna", "soil"]),
            (.field,    ["grass", "field", "meadow", "plain",
                         "prairie", "lawn", "pasture", "ground"]),
            (.urban,    ["building", "architecture", "city", "street",
                         "urban", "road", "vehicle", "structure"]),
            (.indoor,   ["indoor", "room", "furniture", "office",
                         "interior", "ceiling", "floor", "wall"]),
        ]

        for (biome, keywords) in checks {
            if labels.contains(where: { label in
                keywords.contains(where: { label.contains($0) })
            }) {
                return biome
            }
        }

        if labels.contains(where: { $0.contains("outdoor") }) { return .field }
        if labels.contains(where: { $0.contains("indoor") })  { return .indoor }

        return .unknown
    }
}
