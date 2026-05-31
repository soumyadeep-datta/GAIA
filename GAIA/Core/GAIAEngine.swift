import SwiftUI
import RealityKit
import ARKit
import SwiftData
import CoreLocation
import Combine

@MainActor
class GAIAEngine: ObservableObject {

    // MARK: - Published State
    @Published var currentBiome:    Biome  = .unknown
    @Published var conditionLabel:  String = "—"
    @Published var temperature:     String = "—"

    // MARK: - Subsystems
    let biomeClassifier = BiomeClassifier()
    let handDetector    = HandGestureDetector()
    let soundEngine     = SoundEngine()
    let weatherManager  = WeatherManager()
    let worldMemory     = WorldMemoryManager()
    let musicPlayer     = MusicPlayerManager()
    let particleSystem  = ParticleSystem()
    let objectSpawner   = BiomeObjectSpawner()

    // MARK: - Storage
    var modelContext: ModelContext?
    private var sessionStart = Date()

    // MARK: - Location
    private let locationManager  = CLLocationManager()
    private var locationDelegate: LocationDelegate?
    private var lastCoordinate:   CLLocationCoordinate2D?

    // MARK: - AR State
    weak var arView:    ARView?
    private var cancellables:    Set<AnyCancellable>  = []

    init(modelContext: ModelContext? = nil) {
        self.modelContext = modelContext
        bindSubsystems()
        bindMusicPlayer()
        setupLocation()
        setupLifecycle()
    }

    // MARK: - Lifecycle

    func start() {
        sessionStart = Date()
        soundEngine.setup()
        weatherManager.startUpdating()
        GAIAPreferences.shared.totalSessionCount += 1

        // Wire beat pulse → particles + objects
        soundEngine.onBeat = { [weak self] amplitude in
            guard let self else { return }
            self.particleSystem.pulse(amplitude: amplitude)
            self.objectSpawner.pulse(amplitude: amplitude)
        }

        print("✅ GAIA engine started")
    }

    // Kept as a harmless stub so ARViewContainer compiles unchanged
    func updateListenerPosition(_ cameraTransform: simd_float4x4) { }

    // MARK: - Plane Detection

    func handleNewPlane(_ anchor: ARPlaneAnchor) {
        guard let arView else { return }

        let anchorEntity = AnchorEntity(anchor: anchor)
        arView.scene.addAnchor(anchorEntity)

        particleSystem.attachEmitter(to: anchorEntity, anchor: anchor, biome: currentBiome)
        objectSpawner.spawnObject(on: anchorEntity, anchor: anchor, biome: currentBiome)
    }

    // MARK: - Save Session

    func saveSession() {
        guard let modelContext else { return }

        let id = lastCoordinate.map { worldMemory.locationID(from: $0) }
                 ?? "session_\(Int(Date().timeIntervalSince1970))"

        let duration = Date().timeIntervalSince(sessionStart)

        let record = SessionRecord(
            biome:      currentBiome,
            locationID: id,
            duration:   duration,
            mood:       weatherManager.currentMood
        )
        modelContext.insert(record)
        try? modelContext.save()

        arView?.session.getCurrentWorldMap { [weak self] worldMap, _ in
            guard let map = worldMap else { return }
            self?.worldMemory.saveWorldMap(map, id: id)
        }

        print("✅ Session saved — biome: \(currentBiome.rawValue), duration: \(Int(duration))s")
    }

    // MARK: - Private — App Lifecycle

    private func setupLifecycle() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.soundEngine.stop()
                if self.musicPlayer.isPlaying {
                    self.musicPlayer.togglePlayPause()
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.soundEngine.setup()
                self.soundEngine.transition(to: self.currentBiome)
            }
        }
    }

    // MARK: - Private — Location

    private func setupLocation() {
        let delegate = LocationDelegate(engine: self)
        locationDelegate = delegate
        locationManager.delegate        = delegate
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
        locationManager.requestWhenInUseAuthorization()
        locationManager.requestLocation()
    }

    fileprivate func updateCoordinate(_ coordinate: CLLocationCoordinate2D) {
        lastCoordinate = coordinate
    }

    // MARK: - Private — Music Player Bindings

    private func bindMusicPlayer() {
        musicPlayer.onPlaybackStateChange = { [weak self] isPlaying in
            guard let self else { return }
            let targetMix: Float = isPlaying ? self.soundEngine.mixLevel * 0.35
                                             : self.soundEngine.mixLevel
            self.soundEngine.setMixLevel(targetMix)
        }
    }

    // MARK: - Private — Subsystem Bindings

    private func bindSubsystems() {

        biomeClassifier.$currentBiome
            .removeDuplicates()
            .debounce(for: .seconds(0.8), scheduler: RunLoop.main)
            .receive(on: RunLoop.main)
            .sink { [weak self] biome in
                guard let self else { return }
                self.currentBiome = biome
                GAIAPreferences.shared.lastBiome = biome
                self.soundEngine.transition(to: biome)
                self.particleSystem.updateBiome(biome)
                if let scene = self.arView?.scene {
                    self.objectSpawner.updateBiome(biome, on: scene)
                }
            }
            .store(in: &cancellables)

        biomeClassifier.$objectVoices
            .receive(on: RunLoop.main)
            .sink { [weak self] voices in
                guard let self else { return }
                self.soundEngine.applyObjectWeights(voices)
                self.objectSpawner.applyVoiceColour(voices)
            }
            .store(in: &cancellables)

        handDetector.$leftGesture
            .receive(on: RunLoop.main)
            .sink { [weak self] gesture in
                if case .raised(let h) = gesture {
                    self?.soundEngine.setMixLevel(h)
                }
            }
            .store(in: &cancellables)

        handDetector.$rightGesture
            .receive(on: RunLoop.main)
            .sink { [weak self] gesture in
                switch gesture {
                case .raised(let h): self?.soundEngine.setMelodyFromHeight(h)
                case .pinch(let d):  self?.soundEngine.setReverbAmount(1.0 - d)
                case .absent:        break
                }
            }
            .store(in: &cancellables)

        weatherManager.$currentMood
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.soundEngine.applyWeatherMood($0) }
            .store(in: &cancellables)

        weatherManager.$conditionLabel
            .receive(on: RunLoop.main)
            .assign(to: &$conditionLabel)

        weatherManager.$temperature
            .receive(on: RunLoop.main)
            .assign(to: &$temperature)
    }
}

// MARK: - CLLocationManagerDelegate

private class LocationDelegate: NSObject, CLLocationManagerDelegate {
    weak var engine: GAIAEngine?
    init(engine: GAIAEngine) { self.engine = engine }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coord = locations.last?.coordinate else { return }
        Task { @MainActor in engine?.updateCoordinate(coord) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error (non-fatal, will use fallback ID): \(error)")
    }
}
