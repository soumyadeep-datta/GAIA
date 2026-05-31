import Testing
import Foundation
@testable import GAIA

// .serialized: Swift Testing runs tests in parallel by default.
// PreferencesTests mutates shared UserDefaults state, so parallel execution
// causes tests to stomp on each other — e.g. volumeCanBeZero() sets 0.0
// while defaultVolume() reads it, getting 0.0 instead of 0.8.
// .serialized forces this suite to run one test at a time.
@Suite("GAIA Preferences", .serialized)
struct PreferencesTests {

    init() {
        UserDefaults.standard.removeObject(forKey: "lastBiome")
        UserDefaults.standard.removeObject(forKey: "masterVolume")
    }

    @Test("Default biome is .unknown")
    func defaultBiome() {
        #expect(GAIAPreferences.shared.lastBiome == .unknown)
    }

    @Test("Biome persists through UserDefaults")
    func biomePersistence() {
        GAIAPreferences.shared.lastBiome = .ocean
        #expect(GAIAPreferences.shared.lastBiome == .ocean)
    }

    @Test("Default master volume is 0.8")
    func defaultVolume() {
        #expect(GAIAPreferences.shared.masterVolume == 0.8)
    }

    @Test("Volume persists through UserDefaults")
    func volumePersistence() {
        GAIAPreferences.shared.masterVolume = 0.5
        #expect(GAIAPreferences.shared.masterVolume == 0.5)
    }

    @Test("Volume can be stored as 0")
    func volumeCanBeZero() {
        GAIAPreferences.shared.masterVolume = 0.0
        #expect(GAIAPreferences.shared.masterVolume == 0.0)
    }
}
