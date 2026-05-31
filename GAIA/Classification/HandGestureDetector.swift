import Vision
import Combine

enum HandGesture: Equatable, Sendable {
    case raised(Float)
    case pinch(Float)
    case absent
}

@MainActor
class HandGestureDetector: ObservableObject {
    @Published var leftGesture:  HandGesture = .absent
    @Published var rightGesture: HandGesture = .absent

    private let request: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 2
        return r
    }()

    private var lastDetectTime = Date.distantPast
    private let detectInterval = 0.20

    func detect(in pixelBuffer: CVPixelBuffer) {
        let now = Date()
        guard now.timeIntervalSince(lastDetectTime) >= detectInterval else { return }
        lastDetectTime = now

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])

        Task.detached(priority: .userInitiated) { [request] in
            try? handler.perform([request])

            var leftResult:  HandGesture = .absent
            var rightResult: HandGesture = .absent

            for observation in request.results ?? [] {
                let gesture = Self.extractGesture(from: observation)
                switch observation.chirality {
                case .left:  leftResult  = gesture
                case .right: rightResult = gesture
                default:     break
                }
            }

            let finalLeft  = leftResult
            let finalRight = rightResult

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.leftGesture  = finalLeft
                self.rightGesture = finalRight
            }
        }
    }

    private nonisolated static func extractGesture(
        from obs: VNHumanHandPoseObservation
    ) -> HandGesture {
        guard
            let wrist    = try? obs.recognizedPoint(.wrist),
            let thumbTip = try? obs.recognizedPoint(.thumbTip),
            let indexTip = try? obs.recognizedPoint(.indexTip),
            wrist.confidence > 0.5
        else { return .absent }

        let dx       = thumbTip.location.x - indexTip.location.x
        let dy       = thumbTip.location.y - indexTip.location.y
        let distance = Float(sqrt(dx * dx + dy * dy))

        if distance < 0.05 { return .pinch(distance / 0.05) }
        return .raised(Float(wrist.location.y))
    }
}
