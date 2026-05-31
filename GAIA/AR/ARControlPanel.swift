import RealityKit
import ARKit
import UIKit

// MARK: - ARControlPanel
// Floating AR control panel placed 0.6m in front of the user on first plane detection.
// Three controls:
//   • Volume bar  — drag the knob up/down to adjust mix level
//   • Reverb orb  — tap to cycle low / medium / high reverb
//   • Save button — tap to save the current session

@MainActor
class ARControlPanel {

    // MARK: - Callbacks (wired to GAIAEngine)
    var onVolumeChange: ((Float) -> Void)?
    var onReverbChange: ((Float) -> Void)?
    var onSave:         (() -> Void)?

    // MARK: - State
    private(set) var isPlaced   = false
    private var reverbStep      = 1          // 0 = dry, 1 = medium, 2 = wet
    private var currentVolume: Float = 0.8

    // MARK: - Entities
    private weak var scene: RealityKit.Scene?
    private var panelAnchor:  AnchorEntity?
    private var volumeKnob:   ModelEntity?
    private var reverbOrb:    ModelEntity?
    private var saveBtn:      ModelEntity?

    // Stable name strings used for hit-test identification
    static let volumeKnobName  = "gaia_volumeKnob"
    static let volumeTrackName = "gaia_volumeTrack"
    static let reverbOrbName   = "gaia_reverbOrb"
    static let saveBtnName     = "gaia_saveBtn"

    // Y-range of the volume track in local panel space (metres)
    private let trackHalfHeight: Float = 0.08

    // MARK: - Placement

    /// Call once when the first ARPlaneAnchor is detected.
    /// Positions the panel 0.6 m in front of the camera at chest height.
    func place(in scene: RealityKit.Scene, facingCamera camera: Transform) {
        guard !isPlaced else { return }
        isPlaced   = true
        self.scene = scene

        // Forward vector ignoring camera pitch so panel stays vertical
        let col2      = camera.matrix.columns.2
        let forward   = normalize(SIMD3<Float>(-col2.x, 0, -col2.z))
        let camPos    = camera.translation
        let panelPos  = camPos + forward * 0.6 - SIMD3(0, 0.25, 0)

        let anchor = AnchorEntity(world: panelPos)
        // Face the camera
        anchor.look(at: camPos, from: panelPos, relativeTo: nil)
        panelAnchor = anchor

        // Backdrop
        anchor.addChild(makeBackdrop())

        // Labels (simple flat planes tinted per control)
        anchor.addChild(makeLabel(color: .systemGreen,  x: -0.07))  // volume
        anchor.addChild(makeLabel(color: .systemPurple, x:  0.00))  // reverb
        anchor.addChild(makeLabel(color: .systemTeal,   x:  0.07))  // save

        // Volume track
        let track = makeVolumeTrack()
        track.position = SIMD3(-0.07, 0, 0.001)
        anchor.addChild(track)

        // Volume knob — starts at default volume position
        let knob = makeVolumeKnob(volume: currentVolume)
        knob.position = SIMD3(-0.07, knobY(for: currentVolume), 0.012)
        volumeKnob = knob
        anchor.addChild(knob)

        // Reverb orb
        let orb = makeReverbOrb(step: reverbStep)
        orb.position = SIMD3(0.00, 0, 0.001)
        reverbOrb = orb
        anchor.addChild(orb)

        // Save button
        let save = makeSaveButton()
        save.position = SIMD3(0.07, 0, 0.001)
        saveBtn = save
        anchor.addChild(save)

        scene.addAnchor(anchor)
        print("✅ AR control panel placed")
    }

    // MARK: - Gesture Handlers

    /// Call from tap gesture recognizer after hit-testing the ARView.
    func handleTap(on entity: Entity) {
        switch entity.name {
        case ARControlPanel.reverbOrbName:
            cycleReverb()
        case ARControlPanel.saveBtnName:
            flashSave()
            onSave?()
        default:
            break
        }
    }

    /// Call from pan gesture with the vertical screen-space delta (pts).
    /// Positive delta = finger moved up = volume increases.
    func applyVolumeDelta(_ screenDelta: Float) {
        let sensitivity: Float = 1.5 / 300.0  // full range over 300 pts of drag
        currentVolume = max(0.01, min(1.0, currentVolume + screenDelta * sensitivity))
        volumeKnob?.position.y = knobY(for: currentVolume)
        updateKnobColor(currentVolume)
        onVolumeChange?(currentVolume)
    }

    /// Update the knob position to reflect an externally set volume (e.g. from preferences).
    func setVolume(_ v: Float) {
        currentVolume = max(0.01, min(1.0, v))
        volumeKnob?.position.y = knobY(for: currentVolume)
        updateKnobColor(currentVolume)
    }

    /// Update orb colour when biome changes so the panel stays visually in sync.
    func updateAccent(color: UIColor) {
        // Tint the backdrop edge slightly
    }

    // MARK: - Private — Interactions

    private func cycleReverb() {
        reverbStep = (reverbStep + 1) % 3
        let amounts: [Float]     = [0.15, 0.50, 0.90]
        let colors: [UIColor]    = [.systemBlue, .systemPurple, .systemCyan]
        let scales: [Float]      = [0.030, 0.035, 0.042]

        let mat = SimpleMaterial(
            color: colors[reverbStep].withAlphaComponent(0.88),
            isMetallic: true
        )
        let newMesh = MeshResource.generateSphere(radius: scales[reverbStep])
        reverbOrb?.model = ModelComponent(mesh: newMesh, materials: [mat])

        // Pulse animation
        reverbOrb?.move(
            to: Transform(scale: SIMD3(repeating: 1.35)),
            relativeTo: reverbOrb?.parent,
            duration: 0.12,
            timingFunction: .easeOut
        )
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.reverbOrb?.move(
                to: Transform(scale: SIMD3(repeating: 1.0)),
                relativeTo: self?.reverbOrb?.parent,
                duration: 0.15,
                timingFunction: .easeIn
            )
        }
        onReverbChange?(amounts[reverbStep])
    }

    private func flashSave() {
        saveBtn?.move(
            to: Transform(scale: SIMD3(repeating: 1.4)),
            relativeTo: saveBtn?.parent,
            duration: 0.08,
            timingFunction: .easeOut
        )
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.saveBtn?.move(
                to: Transform(scale: SIMD3(repeating: 1.0)),
                relativeTo: self?.saveBtn?.parent,
                duration: 0.15,
                timingFunction: .easeIn
            )
        }
    }

    private func knobY(for volume: Float) -> Float {
        (volume * 2 - 1) * trackHalfHeight   // maps [0,1] → [-0.08, +0.08]
    }

    private func updateKnobColor(_ volume: Float) {
        // Hue shifts green→yellow→orange as volume rises
        let hue = CGFloat(0.33 - volume * 0.20)
        let col = UIColor(hue: max(0, hue), saturation: 0.85, brightness: 0.95, alpha: 1.0)
        volumeKnob?.model?.materials = [SimpleMaterial(color: col, isMetallic: true)]
    }

    // MARK: - Private — Entity Factories

    private func makeBackdrop() -> ModelEntity {
        let mesh = MeshResource.generatePlane(width: 0.20, depth: 0.24)
        let mat  = SimpleMaterial(
            color: UIColor.black.withAlphaComponent(0.40),
            isMetallic: false
        )
        let e = ModelEntity(mesh: mesh, materials: [mat])
        // Rotate flat plane to face forward (+Z in panel space)
        e.transform.rotation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        e.position.z = -0.002
        return e
    }

    private func makeLabel(color: UIColor, x: Float) -> ModelEntity {
        let mesh = MeshResource.generatePlane(width: 0.018, depth: 0.004)
        let mat  = SimpleMaterial(color: color.withAlphaComponent(0.7), isMetallic: false)
        let e    = ModelEntity(mesh: mesh, materials: [mat])
        e.transform.rotation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        e.position = SIMD3(x, -0.11, 0.001)
        return e
    }

    private func makeVolumeTrack() -> ModelEntity {
        let size = SIMD3<Float>(0.007, trackHalfHeight * 2, 0.007)
        let mesh = MeshResource.generateBox(size: size, cornerRadius: 0.003)
        let mat  = SimpleMaterial(color: UIColor.white.withAlphaComponent(0.25), isMetallic: false)
        let e    = ModelEntity(mesh: mesh, materials: [mat])
        e.name   = ARControlPanel.volumeTrackName
        e.components.set(CollisionComponent(shapes: [
            .generateBox(size: SIMD3(0.04, trackHalfHeight * 2, 0.04))
        ]))
        e.components.set(InputTargetComponent())
        return e
    }

    private func makeVolumeKnob(volume: Float) -> ModelEntity {
        let hue = CGFloat(0.33 - volume * 0.20)
        let col = UIColor(hue: max(0, hue), saturation: 0.85, brightness: 0.95, alpha: 1.0)
        let mesh = MeshResource.generateSphere(radius: 0.018)
        let mat  = SimpleMaterial(color: col, isMetallic: true)
        let e    = ModelEntity(mesh: mesh, materials: [mat])
        e.name   = ARControlPanel.volumeKnobName
        e.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.025)]))
        e.components.set(InputTargetComponent())
        return e
    }

    private func makeReverbOrb(step: Int) -> ModelEntity {
        let colors: [UIColor] = [.systemBlue, .systemPurple, .systemCyan]
        let radii:  [Float]   = [0.030, 0.035, 0.042]
        let mesh = MeshResource.generateSphere(radius: radii[step])
        let mat  = SimpleMaterial(color: colors[step].withAlphaComponent(0.88), isMetallic: true)
        let e    = ModelEntity(mesh: mesh, materials: [mat])
        e.name   = ARControlPanel.reverbOrbName
        e.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.045)]))
        e.components.set(InputTargetComponent())
        return e
    }

    private func makeSaveButton() -> ModelEntity {
        let mesh = MeshResource.generateBox(
            size: SIMD3(0.045, 0.045, 0.014),
            cornerRadius: 0.007
        )
        let mat = SimpleMaterial(color: UIColor.systemTeal.withAlphaComponent(0.88), isMetallic: true)
        let e   = ModelEntity(mesh: mesh, materials: [mat])
        e.name  = ARControlPanel.saveBtnName
        e.components.set(CollisionComponent(shapes: [
            .generateBox(size: SIMD3(0.055, 0.055, 0.030))
        ]))
        e.components.set(InputTargetComponent())
        return e
    }
}
