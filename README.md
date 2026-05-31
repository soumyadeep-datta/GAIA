# GAIA — The Living World Synthesizer

GAIA is an iOS augmented-reality instrument that turns the world around you into generative spatial music. Point your camera at your surroundings and an on-device machine-learning pipeline classifies the scene in real time — the objects it detects are translated directly into a continuously evolving musical chord, while audio-reactive particles and biome-specific 3D objects are anchored into the AR scene.

The core idea: **the music is a direct function of what the camera sees.** Pan across a desk and the chord is built from the keyboard, the monitor, the cables. Turn toward a window and the harmony shifts as sky and structure enter the frame. No two scenes sound the same.

Built natively for iOS 17+ with SwiftUI, ARKit, RealityKit, Vision/CoreML, and AudioKit.

---

## What it does

**Real-time scene sonification.** A `VNClassifyImageRequest` runs continuously on the camera feed. Rather than picking a single winner, GAIA takes the top detected objects *and their confidence scores* and maps each to a scale degree. Confidence drives the amplitude of that note, so the dominant objects in the frame are the loudest voices in the chord. As the scene composition changes, the chord voicing morphs in real time.

**Biome detection drives the sound palette.** The overall scene resolves to one of several biomes (forest, ocean, desert, urban, mountain, field, indoor), each with its own harmonic intervals, reverb character, tempo, and drone balance. Ocean feels vast and cavernous; urban feels dry and close.

**Audio-reactive AR.** Every detected surface emits a RealityKit particle system that pulses on the beat and shifts colour with the biome. A small signature 3D object spawns per biome — a tree for forest, a wave for ocean, a tower for urban — and reacts to the music in real time.

**Live ML inspector.** A toggleable panel shows exactly what the classifier sees: the top detected objects, their confidence bars, and the musical note each maps to. You can watch the chord change as you move the camera — the labels and the sound always match.

**Bring your own music.** Apple Music integration lets you layer a real track underneath the generative synthesis, which auto-ducks to become an ambient texture.

**Hands-free and precise control.** Vision hand-pose tracking allows gesture control, with an on-screen control panel for precise adjustment of volume, reverb, tempo, and a per-note scale lock that turns the generative melody into something you can actually compose with.

**Session memory.** `ARWorldMap` persistence saves and re-localises sessions by location.

---

## Architecture

GAIA follows an **MVVM** structure with a reactive data flow, which maps closely onto the patterns used in modern Android development (Jetpack Compose + Coroutines/Flow + ViewModel).

```
┌─────────────────────────────────────────────────────────┐
│  SwiftUI Views (ContentView, panels, HUD)                │
│  — declarative UI, equivalent role to Jetpack Compose     │
└───────────────────────────┬─────────────────────────────┘
                            │  @Published / Combine bindings
                            │  (equivalent role to StateFlow)
┌───────────────────────────▼─────────────────────────────┐
│  GAIAEngine  (ObservableObject, @MainActor)               │
│  — the ViewModel / coordinator. Owns subsystems, wires    │
│    reactive bindings, manages app lifecycle.              │
└──┬─────────┬──────────┬──────────┬──────────┬────────────┘
   │         │          │          │          │
┌──▼──┐  ┌───▼───┐  ┌───▼────┐  ┌──▼─────┐  ┌─▼──────────┐
│Biome│  │ Sound │  │Particle│  │ Object │  │  World     │
│Class│  │Engine │  │ System │  │Spawner │  │  Memory    │
│ifier│  │       │  │        │  │        │  │            │
└─────┘  └───────┘  └────────┘  └────────┘  └────────────┘
 Vision   AudioKit   RealityKit   RealityKit   ARKit
```

Key architectural decisions:

- **Reactive bindings throughout.** Subsystems publish state via Combine; `GAIAEngine` subscribes and routes. The classifier publishes detected voices; the sound engine and visual systems react independently. This is the same unidirectional, observable data-flow pattern as `StateFlow`/`collectAsState` in Compose.
- **Strict Swift 6 concurrency.** The project is built under Swift 6 strict concurrency. Vision runs off the main actor via `Task.detached`; results are marshalled back with `await MainActor.run`. UI and audio state are `@MainActor`-isolated. (Conceptually parallel to dispatching work to `Dispatchers.Default` and returning to the main dispatcher in Kotlin Coroutines.)
- **Throttled perception pipeline.** Frame processing is rate-limited and classification debounced so the ML and audio layers stay responsive without starving the AR renderer.

---

## Tech stack

| Layer | Framework |
|---|---|
| UI | SwiftUI |
| AR | ARKit + RealityKit |
| Machine learning | Vision / CoreML (`VNClassifyImageRequest`, `VNDetectHumanHandPoseRequest`) |
| Audio synthesis | AudioKit + SoundpipeAudioKit |
| Music playback | MediaPlayer (MPMusicPlayerController) |
| Reactive state | Combine |
| Persistence | SwiftData + ARWorldMap |
| Concurrency | Swift 6 strict concurrency (async/await, actors) |

---

## Project structure

```
GAIA/
├── Core/
│   ├── GAIAEngine.swift          # MVVM coordinator — owns subsystems, wires bindings
│   ├── Biome.swift               # Biome model: scales, tempo, root frequencies
│   ├── GAIAPreferences.swift     # UserDefaults-backed settings
│   └── WorldMemoryManager.swift  # ARWorldMap save / load by location
├── Classification/
│   ├── BiomeClassifier.swift     # VNClassify pipeline → biome + object voices
│   ├── HandGestureDetector.swift # VNDetectHumanHandPose → gesture control
│   └── ObjectSonificationMap.swift  # object label → musical scale degree
├── Sound/
│   └── SoundEngine.swift         # AudioKit synthesis: drones, melody, voices, FX
├── AR/
│   ├── ARViewContainer.swift     # ARView + session delegate
│   ├── ParticleSystem.swift      # beat-reactive RealityKit particles
│   └── BiomeObjectSpawner.swift  # biome 3D objects + reactions
├── UI/
│   ├── ContentView.swift         # root layout
│   ├── BiomeHUD.swift / BiomeUI.swift
│   ├── MusicControlPanel.swift   # sliders + scale lock
│   ├── ObjectTrackingPanel.swift # live ML inspector
│   └── Music{PickerView,PlayerBar,PlayerManager}.swift
├── Weather/
│   └── WeatherManager.swift      # weather → mood modulation
└── GAIATests/                    # unit tests (sound math, preferences, weather)
```

---

## Requirements

- iOS 17.0+
- A physical device with a camera (AR features require real hardware; the simulator has no camera)
- Xcode 16+ (developed on Xcode 26)
- Swift Package dependencies: [AudioKit](https://github.com/AudioKit/AudioKit), [SoundpipeAudioKit](https://github.com/AudioKit/SoundpipeAudioKit)

## Build

1. Clone the repo and open `GAIA.xcodeproj` in Xcode.
2. Resolve Swift Package dependencies (File → Packages → Resolve Package Versions).
3. Select your physical device as the run destination.
4. Build and run. Grant camera, microphone, and (optionally) media-library and location permissions when prompted.

---

## Notes

GAIA was built as a self-directed project to explore the intersection of on-device machine learning, generative audio, and augmented reality. The emphasis throughout was on a clean reactive architecture and a perception pipeline responsive enough to feel like a live instrument rather than a static visualiser.
