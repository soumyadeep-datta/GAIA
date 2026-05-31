import Foundation

// ObjectVoice represents a single detected object translated into a musical voice.
// confidence (0–1) from VNClassify drives this voice's volume directly —
// the more dominant an object is in the scene, the louder its note.
struct ObjectVoice: Sendable {
    let label:       String
    let scaleDegree: Float   // semitone offset from biome root
    let confidence:  Float   // 0.0–1.0 → maps to oscillator amplitude
}

// ObjectSonificationMap translates VNClassify observation labels into
// musical scale degrees. The mapping is designed so that:
//   • Consonant, stable objects (earth, rock) → root / fifth (grounded)
//   • Flowing / open objects (water, sky)     → fifth / major 7th (airy)
//   • Organic / warm objects (grass, leaves)  → minor 3rd / major 6th
//   • Tense / urban objects (buildings, road) → tritone / flat 7th
//
// When multiple objects are detected simultaneously their voices combine
// into a chord whose voicing changes in real time as the scene shifts.

struct ObjectSonificationMap {

    // MARK: - Public

    /// Returns up to maxVoices ObjectVoices from the top observations,
    /// filtered by a minimum confidence threshold.
    static func voices(
        from observations: [any ClassificationResult],
        maxVoices: Int = 5,
        minConfidence: Float = 0.08
    ) -> [ObjectVoice] {

        var seen = Set<Float>()   // deduplicate scale degrees so no unison clashes
        var result: [ObjectVoice] = []

        for obs in observations.prefix(15) {
            guard obs.confidence >= minConfidence else { break }
            guard let degree = scaleDegree(for: obs.identifier.lowercased()) else { continue }
            guard !seen.contains(degree) else { continue }

            seen.insert(degree)
            result.append(ObjectVoice(
                label:       obs.identifier,
                scaleDegree: degree,
                confidence:  obs.confidence
            ))

            if result.count >= maxVoices { break }
        }

        return result
    }

    // MARK: - Private — Label → Scale Degree

    // Keywords are matched as substrings so "tree", "trees", "treetop" all match.
    // Scale degrees follow Western equal temperament semitone offsets from root.
    private static func scaleDegree(for label: String) -> Float? {

        // ── Root (0) — solid ground, foundation ──────────────────────────────
        let root: [String] = ["earth", "soil", "rock", "stone", "ground",
                               "floor", "dirt", "mud", "land", "terrain"]
        if root.contains(where: { label.contains($0) }) { return 0 }

        // ── Major 2nd (2) — movement, activity ───────────────────────────────
        let maj2: [String] = ["road", "path", "trail", "vehicle", "car",
                               "person", "people", "pedestrian", "animal", "bird"]
        if maj2.contains(where: { label.contains($0) }) { return 2 }

        // ── Minor 3rd (3) — organic softness ─────────────────────────────────
        let min3: [String] = ["grass", "lawn", "moss", "fern", "shrub",
                               "bush", "hedge", "pasture", "meadow"]
        if min3.contains(where: { label.contains($0) }) { return 3 }

        // ── Major 3rd (4) — warm, natural ────────────────────────────────────
        let maj3: [String] = ["flower", "petal", "blossom", "leaf", "leaves",
                               "foliage", "plant", "vegetation", "garden"]
        if maj3.contains(where: { label.contains($0) }) { return 4 }

        // ── Perfect 4th (5) — stable outdoors ────────────────────────────────
        let p4: [String] = ["mountain", "cliff", "hill", "ridge", "peak",
                             "canyon", "glacier", "summit", "geological"]
        if p4.contains(where: { label.contains($0) }) { return 5 }

        // ── Tritone (6) — tension, urban edge ────────────────────────────────
        let tri: [String] = ["building", "structure", "architecture",
                              "wall", "concrete", "urban", "city", "bridge"]
        if tri.contains(where: { label.contains($0) }) { return 6 }

        // ── Perfect 5th (7) — open, expansive ────────────────────────────────
        let p5: [String] = ["water", "ocean", "sea", "lake", "river",
                             "stream", "waterfall", "coast", "wave", "beach"]
        if p5.contains(where: { label.contains($0) }) { return 7 }

        // ── Major 6th (9) — warm distance ────────────────────────────────────
        let maj6: [String] = ["sun", "light", "sunlight", "fire", "flame",
                               "warmth", "desert", "sand", "dune", "savanna"]
        if maj6.contains(where: { label.contains($0) }) { return 9 }

        // ── Minor 7th (10) — bluesy, urban depth ─────────────────────────────
        let min7: [String] = ["indoor", "room", "interior", "furniture",
                               "office", "ceiling", "window", "door", "wall",
                               "machine", "computer", "electronic"]
        if min7.contains(where: { label.contains($0) }) { return 10 }

        // ── Major 7th (11) — ethereal, sky ───────────────────────────────────
        let maj7: [String] = ["sky", "cloud", "mist", "fog", "haze",
                               "atmosphere", "night", "star", "moon", "space",
                               "celestial", "aurora", "horizon"]
        if maj7.contains(where: { label.contains($0) }) { return 11 }

        // ── Octave (12) — tree canopy, elevation ─────────────────────────────
        let oct: [String] = ["tree", "forest", "woodland", "jungle",
                              "canopy", "wood", "bark", "trunk", "branch"]
        if oct.contains(where: { label.contains($0) }) { return 12 }

        return nil  // unmapped label — skip
    }
}
