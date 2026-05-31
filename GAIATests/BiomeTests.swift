import Testing
import Vision
@testable import GAIA

struct FakeObservation: ClassificationResult {
    let identifier: String
    let confidence: Float
}

@Suite("Biome Classification")
struct BiomeTests {

    @Test("Water keyword → .ocean")
    func oceanFromWater() {
        let obs = fakeObs(["water", "outdoor", "land"])
        #expect(Biome.from(observations: obs) == .ocean)
    }

    @Test("Tree keyword → .forest")
    func forestFromTree() {
        let obs = fakeObs(["tree", "vegetation", "outdoor"])
        #expect(Biome.from(observations: obs) == .forest)
    }

    @Test("Building keyword → .urban")
    func urbanFromBuilding() {
        let obs = fakeObs(["building", "architecture", "outdoor"])
        #expect(Biome.from(observations: obs) == .urban)
    }

    @Test("Unknown keywords → .unknown")
    func unknownFallback() {
        let obs = fakeObs(["nothing", "random", "nope"])
        #expect(Biome.from(observations: obs) == .unknown)
    }

    @Test("Low confidence observations are ignored")
    func lowConfidenceIgnored() {
        // confidence 0.1 is below the 0.3 threshold in Biome.from()
        let obs = [FakeObservation(identifier: "water", confidence: 0.1)]
        #expect(Biome.from(observations: obs) == .unknown)
    }

    @Test("All biomes have a positive root frequency",
          arguments: Biome.allCases)
    func rootFrequencyPositive(biome: Biome) {
        #expect(biome.rootFrequency > 0)
    }

    @Test("All scales start at root interval (0)",
          arguments: Biome.allCases)
    func scaleStartsAtRoot(biome: Biome) {
        #expect(biome.musicalScale.first == 0)
    }

    @Test("All scales are non-empty", arguments: Biome.allCases)
    func scaleNonEmpty(biome: Biome) {
        #expect(!biome.musicalScale.isEmpty)
    }

    @Test("All biomes have a positive tempo", arguments: Biome.allCases)
    func tempoPositive(biome: Biome) {
        #expect(biome.tempo > 0)
    }

    private func fakeObs(_ identifiers: [String]) -> [any ClassificationResult] {
        identifiers.enumerated().map { i, id in
            FakeObservation(identifier: id, confidence: Float(1.0 - Double(i) * 0.1))
        }
    }
}
