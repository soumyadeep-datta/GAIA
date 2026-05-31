import SwiftUI
import RealityKit
import ARKit

struct ARViewContainer: UIViewRepresentable {
    @ObservedObject var engine: GAIAEngine

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)

        let lastID = GAIAPreferences.shared.lastBiome.rawValue
        let config = engine.worldMemory.configWithSavedMap(id: lastID)

        arView.session.delegate = context.coordinator
        arView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        arView.renderOptions = [.disableMotionBlur]

        engine.arView = arView
        engine.start()

        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(engine: engine) }

    class Coordinator: NSObject, ARSessionDelegate {
        let engine: GAIAEngine
        private var frameCount = 0

        init(engine: GAIAEngine) { self.engine = engine }

        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            // Process every 6th frame (~10fps)
            frameCount += 1
            guard frameCount % 6 == 0 else { return }

            let pixelBuffer = frame.capturedImage
            let transform   = frame.camera.transform

            Task { @MainActor [weak engine] in
                guard let engine else { return }
                engine.biomeClassifier.classify(pixelBuffer: pixelBuffer)
                engine.handDetector.detect(in: pixelBuffer)
                engine.updateListenerPosition(transform)
            }
        }

        func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            Task { @MainActor in
                for anchor in anchors.compactMap({ $0 as? ARPlaneAnchor }) {
                    engine.handleNewPlane(anchor)
                }
            }
        }

        func session(_ session: ARSession, didFailWithError error: Error) {
            print("ARSession error: \(error)")
        }
    }
}
