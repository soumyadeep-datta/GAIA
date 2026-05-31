import RealityKit
import ARKit
import UIKit

@MainActor
class ParticleSystem {

    private var emitters: [UUID: ModelEntity] = [:]
    private var currentBiome: Biome = .unknown

    // MARK: - Attach

    func attachEmitter(to anchorEntity: AnchorEntity, anchor: ARPlaneAnchor, biome: Biome) {
        // Use Entity (not ModelEntity) — particle components render more
        // reliably on base Entity in RealityKit iOS 17+
        let entity = ModelEntity()
        var particleEmitter = makeEmitter(for: biome)
        particleEmitter.isEmitting = true
        entity.components.set(particleEmitter)
        // Position above the plane surface so particles are clearly visible
        entity.position = SIMD3(0, 0.08, 0)
        anchorEntity.addChild(entity)
        emitters[anchor.identifier] = entity
        print("✅ Particle emitter attached for plane: \(anchor.identifier)")
    }

    // MARK: - Beat Pulse

    func pulse(amplitude: Float) {
        for entity in emitters.values {
            guard var emitter = entity.components[ParticleEmitterComponent.self] else { continue }
            emitter.isEmitting = true
            emitter.mainEmitter.birthRate = Float(max(150, min(400, amplitude * 500)))
            entity.components.set(emitter)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) { [weak entity] in
                guard let entity,
                      var restored = entity.components[ParticleEmitterComponent.self]
                else { return }
                restored.mainEmitter.birthRate = 80
                entity.components.set(restored)
            }
        }
    }

    // MARK: - Biome Colour

    func updateBiome(_ biome: Biome) {
        currentBiome = biome
        for entity in emitters.values {
            guard var emitter = entity.components[ParticleEmitterComponent.self] else { continue }
            emitter.mainEmitter.color = particleColor(for: biome)
            entity.components.set(emitter)
        }
    }

    // MARK: - Remove

    func removeEmitter(for id: UUID) {
        emitters[id]?.removeFromParent()
        emitters.removeValue(forKey: id)
    }

    // MARK: - Private

    private func makeEmitter(for biome: Biome) -> ParticleEmitterComponent {
        var emitter = ParticleEmitterComponent()

        // Must be set to true — defaults to false in some RealityKit versions
        emitter.isEmitting                            = true

        // Sphere shape is more reliable than plane for initial visibility
        emitter.emitterShape                          = .sphere

        // Generous values so particles are clearly visible
        emitter.mainEmitter.birthRate                 = 80
        emitter.mainEmitter.birthRateVariation        = 20
        emitter.mainEmitter.lifeSpan                  = 2.5
        emitter.mainEmitter.lifeSpanVariation         = 0.8

        // Large enough to see clearly from ~1m away
        emitter.mainEmitter.size                      = 0.025
        emitter.mainEmitter.sizeVariation             = 0.010
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 0

        emitter.mainEmitter.color                     = particleColor(for: biome)
        emitter.mainEmitter.acceleration              = SIMD3<Float>(0, 0.12, 0)
        emitter.mainEmitter.spreadingAngle            = 1.2
        emitter.mainEmitter.dampingFactor             = 0.05
        return emitter
    }

    private func particleColor(
        for biome: Biome
    ) -> ParticleEmitterComponent.ParticleEmitter.ParticleColor {
        switch biome {
        case .forest:
            return .evolving(
                start: .single(UIColor(red: 0.20, green: 0.90, blue: 0.30, alpha: 0.9)),
                end:   .single(UIColor(red: 0.60, green: 1.00, blue: 0.40, alpha: 0.0))
            )
        case .ocean:
            return .evolving(
                start: .single(UIColor(red: 0.10, green: 0.60, blue: 1.00, alpha: 0.9)),
                end:   .single(UIColor(red: 0.40, green: 0.90, blue: 1.00, alpha: 0.0))
            )
        case .desert:
            return .evolving(
                start: .single(UIColor(red: 1.00, green: 0.70, blue: 0.20, alpha: 0.9)),
                end:   .single(UIColor(red: 1.00, green: 0.40, blue: 0.10, alpha: 0.0))
            )
        case .urban:
            return .evolving(
                start: .single(UIColor(red: 0.70, green: 0.30, blue: 1.00, alpha: 0.9)),
                end:   .single(UIColor(red: 1.00, green: 0.20, blue: 0.50, alpha: 0.0))
            )
        case .mountain:
            return .evolving(
                start: .single(UIColor(red: 0.70, green: 0.85, blue: 1.00, alpha: 0.9)),
                end:   .single(UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 0.0))
            )
        case .field:
            return .evolving(
                start: .single(UIColor(red: 0.90, green: 1.00, blue: 0.30, alpha: 0.9)),
                end:   .single(UIColor(red: 0.60, green: 0.90, blue: 0.20, alpha: 0.0))
            )
        case .indoor:
            return .evolving(
                start: .single(UIColor(red: 1.00, green: 0.85, blue: 0.50, alpha: 0.9)),
                end:   .single(UIColor(red: 1.00, green: 0.60, blue: 0.30, alpha: 0.0))
            )
        case .unknown:
            return .evolving(
                start: .single(UIColor(white: 0.9, alpha: 0.7)),
                end:   .single(UIColor(white: 1.0, alpha: 0.0))
            )
        }
    }
}
