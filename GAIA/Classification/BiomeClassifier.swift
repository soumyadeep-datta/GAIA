import Vision
import Combine

@MainActor
class BiomeClassifier: ObservableObject {
    @Published var currentBiome:  Biome        = .unknown
    @Published var confidence:    Float         = 0.0
    @Published var objectVoices:  [ObjectVoice] = []

    private let request          = VNClassifyImageRequest()
    private var lastClassifyTime = Date.distantPast
    private let classifyInterval = 0.8

    func classify(pixelBuffer: CVPixelBuffer) {
        let now = Date()
        guard now.timeIntervalSince(lastClassifyTime) >= classifyInterval else { return }
        lastClassifyTime = now

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])

        // Vision runs on background thread via Task.detached.
        // Results are accessed inside await MainActor.run — on main thread —
        // so VNClassificationObservation @MainActor properties are safe.
        Task.detached(priority: .userInitiated) { [request] in
            try? handler.perform([request])

            await MainActor.run { [weak self] in
                guard let self, let results = request.results else { return }
                Self.debugLabels(results)
                let biome      = Biome.from(observations: results)
                let conf       = results.first?.confidence ?? 0
                let voices     = ObjectSonificationMap.voices(from: results)
                if biome != self.currentBiome {
                    self.currentBiome = biome
                    self.confidence   = conf
                }
                self.objectVoices = voices
            }
        }
    }

    private static func debugLabels(_ results: [VNClassificationObservation]) {
        let top = results
            .prefix(10)
            .map { "\($0.identifier) (\(String(format: "%.0f", $0.confidence * 100))%)" }
        print("🔍 VNClassify: \(top.joined(separator: ", "))")
    }
}
