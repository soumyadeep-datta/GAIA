import SwiftUI

// Color lives here, not in Biome.swift.
// Keeping SwiftUI import out of Biome.swift prevents Swift 6 from inferring
// @MainActor on the whole enum, which was blocking from(observations:) from
// running on a background thread.
//
// Every call site that uses biome.color is already @MainActor:
//   - BiomeHUD (SwiftUI View)
//   - GAIAEngine (explicit @MainActor class)
// So the @MainActor requirement here costs nothing in practice.

@MainActor
extension Biome {
    var color: Color {
        switch self {
        case .forest:   return Color(red: 0.20, green: 0.65, blue: 0.35)
        case .ocean:    return Color(red: 0.10, green: 0.45, blue: 0.85)
        case .desert:   return Color(red: 0.90, green: 0.60, blue: 0.20)
        case .urban:    return Color(red: 0.55, green: 0.30, blue: 0.75)
        case .mountain: return Color(red: 0.40, green: 0.50, blue: 0.75)
        case .field:    return Color(red: 0.60, green: 0.82, blue: 0.30)
        case .indoor:   return Color(red: 0.85, green: 0.72, blue: 0.52)
        case .unknown:  return Color.gray
        }
    }
}
