import RealityKit
import ARKit
import UIKit

// BiomeObjectSpawner places a small signature 3D object on each detected plane
// that visually represents the current biome. No external USDZ files needed —
// everything is built from RealityKit primitives with custom materials.
//
// Objects are subtle (5-8cm scale) so they don't clutter the scene.
// They animate in with a scale-up spring when placed.

@MainActor
class BiomeObjectSpawner {

    private var spawnedObjects:    [UUID: ModelEntity] = [:]
    private var labelEntities:     [UUID: ModelEntity] = [:]

    // Debounce — only commit a biome transition after it has been
    // stable for 0.8s. Prevents jitter from rapid forest→unknown→forest flicker.
    private var pendingBiome:      Biome?
    private var transitionTimer:   Timer?
    private var isTransitioning    = false

    // MARK: - Spawn

    func spawnObject(on anchorEntity: AnchorEntity,
                     anchor: ARPlaneAnchor,
                     biome: Biome) {
        // Remove previous object on this plane if biome changed
        spawnedObjects[anchor.identifier]?.removeFromParent()
        labelEntities[anchor.identifier]?.removeFromParent()

        let object = makeObject(for: biome)
        object.position = SIMD3(0, 0.02, 0)
        anchorEntity.addChild(object)
        spawnedObjects[anchor.identifier] = object

        // Spring entrance animation
        object.scale = SIMD3(repeating: 0.001)
        object.move(
            to: Transform(scale: SIMD3(repeating: 1.0)),
            relativeTo: object.parent,
            duration: 0.6,
            timingFunction: .easeOut
        )
    }

    // MARK: - Floating Object Labels
    // Shows top detected object name + confidence floating above the plane.
    // Updates every classification cycle so it reflects the live scene.

    func updateLabel(on anchorEntity: AnchorEntity,
                     anchor: ARPlaneAnchor,
                     voices: [ObjectVoice]) {
        guard let top = voices.first else { return }

        // Remove old label
        labelEntities[anchor.identifier]?.removeFromParent()

        let label = makeLabel(text: "\(top.label)  \(Int(top.confidence * 100))%",
                              confidence: top.confidence)
        label.position = SIMD3(0, 0.12, 0)
        anchorEntity.addChild(label)
        labelEntities[anchor.identifier] = label
    }

    // MARK: - Biome Update
    // Debounced: waits 0.8s of stability before committing the transition.
    // If the biome flickers back within that window the timer resets and
    // no animation fires — eliminating the jitter completely.

    func updateBiome(_ biome: Biome, on scene: RealityKit.Scene) {
        // If already showing this biome do nothing
        guard biome != pendingBiome else { return }
        pendingBiome = biome

        // Reset the debounce window
        transitionTimer?.invalidate()
        transitionTimer = Timer.scheduledTimer(withTimeInterval: 0.8, repeats: false) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor [weak self] in
                self?.commitTransition(to: biome)
            }
        }
    }

    private func commitTransition(to biome: Biome) {
        guard !isTransitioning, !spawnedObjects.isEmpty else { return }
        isTransitioning = true

        // Capture snapshot of current objects to avoid mutation during iteration
        let snapshot = spawnedObjects

        Task { @MainActor [weak self] in
            guard let self else { return }

            // Shrink all old objects out
            for (_, entity) in snapshot {
                entity.move(
                    to: Transform(scale: SIMD3(repeating: 0.001)),
                    relativeTo: entity.parent,
                    duration: 0.4,
                    timingFunction: .easeIn
                )
            }

            // Wait for shrink to complete
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }

            // Swap to new objects
            for (id, entity) in snapshot {
                guard let parent = entity.parent else { continue }
                entity.removeFromParent()

                let replacement = self.makeObject(for: biome)
                replacement.position = SIMD3(0, 0.02, 0)
                replacement.scale    = SIMD3(repeating: 0.001)
                parent.addChild(replacement)
                self.spawnedObjects[id] = replacement

                replacement.move(
                    to: Transform(scale: SIMD3(repeating: 1.0)),
                    relativeTo: replacement.parent,
                    duration: 0.55,
                    timingFunction: .easeOut
                )
            }

            // Wait for spring-in then clear flag
            try? await Task.sleep(nanoseconds: 600_000_000)
            self.isTransitioning = false
        }
    }

    // MARK: - Beat Reaction
    // Called from GAIAEngine.soundEngine.onBeat — objects scale up on the
    // beat then spring back. Scale factor is amplitude-driven so louder
    // beats produce more dramatic pulses.

    func pulse(amplitude: Float) {
        let scale = 1.0 + min(0.8, amplitude * 1.2)
        for entity in spawnedObjects.values {
            entity.move(
                to: Transform(scale: SIMD3(repeating: scale)),
                relativeTo: entity.parent,
                duration: 0.08,
                timingFunction: .easeOut
            )
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak entity] in
                entity?.move(
                    to: Transform(scale: SIMD3(repeating: 1.0)),
                    relativeTo: entity?.parent,
                    duration: 0.25,
                    timingFunction: .easeIn
                )
            }
        }
    }

    // MARK: - Chord Colour Reaction
    // Animates object colour across a wide hue range based on the dominant
    // detected object's scale degree. Uses a 0.5s lerp so the shift is
    // visible and smooth rather than an instant snap.

    func applyVoiceColour(_ voices: [ObjectVoice]) {
        guard let top = voices.first else { return }

        // Wide hue arc: scale degree 0 (root/earth) = warm red-orange,
        // degree 7 (fifth/water) = cool cyan, degree 11 (sky) = violet
        let hue        = CGFloat(top.scaleDegree) / 12.0 * 0.85
        let saturation = CGFloat(0.55 + top.confidence * 0.45)  // more confident = more vivid
        let col        = UIColor(hue: hue, saturation: saturation,
                                 brightness: 0.95, alpha: 1.0)

        for entity in spawnedObjects.values {
            // Animate scale briefly to draw attention to the colour change
            entity.move(
                to: Transform(scale: SIMD3(repeating: 1.08)),
                relativeTo: entity.parent,
                duration: 0.25,
                timingFunction: .easeOut
            )
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak entity] in
                entity?.move(
                    to: Transform(scale: SIMD3(repeating: 1.0)),
                    relativeTo: entity?.parent,
                    duration: 0.25,
                    timingFunction: .easeIn
                )
            }
            entity.model?.materials = [
                SimpleMaterial(color: col, isMetallic: true)
            ]
        }
    }

    // MARK: - Private — Object Factory

    private func makeObject(for biome: Biome) -> ModelEntity {
        switch biome {

        case .forest:
            // Simple tree — cylinder trunk + sphere canopy
            return makeTree()

        case .ocean:
            // Wave — flattened torus-like shape
            return makeWave()

        case .desert:
            // Cactus — tall cylinder + two small side arms
            return makeCactus()

        case .mountain:
            // Peak — cone shape
            return makeMountain()

        case .field:
            // Flower — sphere on a thin cylinder stem
            return makeFlower()

        case .urban:
            // Building — tall box
            return makeBuilding()

        case .indoor:
            // Lamp — sphere on a cylinder
            return makeLamp()

        case .unknown:
            return makeDefault()
        }
    }

    // MARK: - Object Builders

    private func makeTree() -> ModelEntity {
        let trunk = ModelEntity(
            mesh: .generateCylinder(height: 0.06, radius: 0.008),
            materials: [SimpleMaterial(color: UIColor(red: 0.4, green: 0.25, blue: 0.1, alpha: 1), isMetallic: false)]
        )
        let canopy = ModelEntity(
            mesh: .generateSphere(radius: 0.032),
            materials: [SimpleMaterial(color: UIColor(red: 0.15, green: 0.75, blue: 0.2, alpha: 1), isMetallic: false)]
        )
        canopy.position = SIMD3(0, 0.055, 0)
        trunk.addChild(canopy)
        return trunk
    }

    private func makeWave() -> ModelEntity {
        // Three stacked flattened spheres offset to suggest a wave
        let base = Entity()
        let colors: [UIColor] = [
            UIColor(red: 0.1, green: 0.5, blue: 0.9, alpha: 0.9),
            UIColor(red: 0.2, green: 0.65, blue: 1.0, alpha: 0.7),
            UIColor(red: 0.5, green: 0.85, blue: 1.0, alpha: 0.5)
        ]
        for (i, color) in colors.enumerated() {
            let part = ModelEntity(
                mesh: .generateSphere(radius: 0.025),
                materials: [SimpleMaterial(color: color, isMetallic: true)]
            )
            part.scale    = SIMD3(1.8, 0.5, 0.8)
            part.position = SIMD3(Float(i) * 0.018, Float(i) * 0.010, 0)
            base.addChild(part)
        }
        let wrapper = ModelEntity()
        wrapper.addChild(base)
        return wrapper
    }

    private func makeCactus() -> ModelEntity {
        let body = ModelEntity(
            mesh: .generateCylinder(height: 0.08, radius: 0.012),
            materials: [SimpleMaterial(color: UIColor(red: 0.2, green: 0.6, blue: 0.15, alpha: 1), isMetallic: false)]
        )
        // Left arm
        let armL = ModelEntity(
            mesh: .generateCylinder(height: 0.035, radius: 0.007),
            materials: [SimpleMaterial(color: UIColor(red: 0.2, green: 0.6, blue: 0.15, alpha: 1), isMetallic: false)]
        )
        armL.transform.rotation = simd_quatf(angle: .pi / 2.5, axis: [0, 0, 1])
        armL.position = SIMD3(-0.022, 0.010, 0)
        body.addChild(armL)
        // Right arm
        let armR = ModelEntity(
            mesh: .generateCylinder(height: 0.035, radius: 0.007),
            materials: [SimpleMaterial(color: UIColor(red: 0.2, green: 0.6, blue: 0.15, alpha: 1), isMetallic: false)]
        )
        armR.transform.rotation = simd_quatf(angle: -.pi / 2.5, axis: [0, 0, 1])
        armR.position = SIMD3(0.022, 0.010, 0)
        body.addChild(armR)
        return body
    }

    private func makeMountain() -> ModelEntity {
        // Two cones — large base + smaller snow cap
        let base = ModelEntity(
            mesh: .generateCone(height: 0.08, radius: 0.045),
            materials: [SimpleMaterial(color: UIColor(red: 0.45, green: 0.45, blue: 0.55, alpha: 1), isMetallic: false)]
        )
        let snow = ModelEntity(
            mesh: .generateCone(height: 0.025, radius: 0.018),
            materials: [SimpleMaterial(color: .white, isMetallic: false)]
        )
        snow.position = SIMD3(0, 0.052, 0)
        base.addChild(snow)
        return base
    }

    private func makeFlower() -> ModelEntity {
        let stem = ModelEntity(
            mesh: .generateCylinder(height: 0.055, radius: 0.005),
            materials: [SimpleMaterial(color: UIColor(red: 0.2, green: 0.6, blue: 0.2, alpha: 1), isMetallic: false)]
        )
        let head = ModelEntity(
            mesh: .generateSphere(radius: 0.018),
            materials: [SimpleMaterial(color: UIColor(red: 1.0, green: 0.85, blue: 0.1, alpha: 1), isMetallic: false)]
        )
        head.position = SIMD3(0, 0.042, 0)
        stem.addChild(head)
        return stem
    }

    private func makeBuilding() -> ModelEntity {
        let base = ModelEntity(
            mesh: .generateBox(size: SIMD3(0.030, 0.075, 0.030), cornerRadius: 0.003),
            materials: [SimpleMaterial(color: UIColor(red: 0.55, green: 0.3, blue: 0.75, alpha: 1), isMetallic: true)]
        )
        // Window grid suggestion — small lighter box overlay
        let windows = ModelEntity(
            mesh: .generateBox(size: SIMD3(0.022, 0.060, 0.002)),
            materials: [SimpleMaterial(color: UIColor(red: 0.8, green: 0.9, blue: 1.0, alpha: 0.6), isMetallic: true)]
        )
        windows.position = SIMD3(0, 0, 0.016)
        base.addChild(windows)
        return base
    }

    private func makeLamp() -> ModelEntity {
        let stand = ModelEntity(
            mesh: .generateCylinder(height: 0.065, radius: 0.005),
            materials: [SimpleMaterial(color: UIColor(red: 0.7, green: 0.6, blue: 0.4, alpha: 1), isMetallic: true)]
        )
        let globe = ModelEntity(
            mesh: .generateSphere(radius: 0.020),
            materials: [SimpleMaterial(color: UIColor(red: 1.0, green: 0.95, blue: 0.7, alpha: 1), isMetallic: false)]
        )
        globe.position = SIMD3(0, 0.050, 0)
        stand.addChild(globe)
        return stand
    }

    private func makeDefault() -> ModelEntity {
        ModelEntity(
            mesh: .generateSphere(radius: 0.025),
            materials: [SimpleMaterial(color: UIColor(white: 0.85, alpha: 0.8), isMetallic: true)]
        )
    }

    // MARK: - Private — Label Factory

    private func makeLabel(text: String, confidence: Float) -> ModelEntity {
        // RealityKit doesn't have native text in iOS 17 without Reality Composer.
        // We use a thin coloured plane as a confidence bar instead —
        // width scales with confidence, colour matches intensity.
        let width  = Float(0.06 * confidence)
        let mesh   = MeshResource.generatePlane(width: width, depth: 0.008)
        let hue    = CGFloat(0.33 * Double(confidence))
        let color  = UIColor(hue: hue, saturation: 0.9, brightness: 0.95, alpha: 0.85)
        let entity = ModelEntity(
            mesh: mesh,
            materials: [SimpleMaterial(color: color, isMetallic: true)]
        )
        entity.transform.rotation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        return entity
    }
}
