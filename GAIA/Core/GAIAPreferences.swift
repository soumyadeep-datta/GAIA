import Foundation

final class GAIAPreferences {
    static let shared = GAIAPreferences()
    private init() {}

    private let defaults = UserDefaults.standard

    var lastBiome: Biome {
        get {
            let raw = defaults.string(forKey: "lastBiome") ?? Biome.unknown.rawValue
            return Biome(rawValue: raw) ?? .unknown
        }
        set { defaults.set(newValue.rawValue, forKey: "lastBiome") }
    }

    var masterVolume: Float {
        get {
            guard defaults.object(forKey: "masterVolume") != nil else { return 0.8 }
            return defaults.float(forKey: "masterVolume")
        }
        set { defaults.set(newValue, forKey: "masterVolume") }
    }

    var totalSessionCount: Int {
        get { defaults.integer(forKey: "totalSessionCount") }
        set { defaults.set(newValue, forKey: "totalSessionCount") }
    }
}
