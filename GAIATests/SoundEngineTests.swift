import Testing
import Foundation
@testable import GAIA

@Suite("Sound Engine")
struct SoundEngineTests {

    let engine = SoundEngine()

    @Test("Root semitone (0) returns exact root frequency")
    func rootSemitone() {
        #expect(engine.freq(for: 0) == Biome.unknown.rootFrequency)
    }

    @Test("Perfect fifth (7 semitones) is approximately root × 1.498")
    func perfectFifth() {
        let result   = engine.freq(for: 7)
        let expected = Biome.unknown.rootFrequency * pow(2.0, 7.0 / 12.0)
        #expect(abs(result - expected) < 0.01)
    }
}
