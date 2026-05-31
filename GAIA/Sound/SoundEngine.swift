import AudioKit
import SoundpipeAudioKit
import AVFoundation
import Foundation
internal import AudioKitEX

enum WeatherMood {
    case clear, cloudy, rainy, stormy, cold, hot

    var reverbMix: AUValue {
        switch self {
        case .clear:  return 0.00   // no extra reverb on top of biome setting
        case .cloudy: return 0.10
        case .rainy:  return 0.20
        case .stormy: return 0.05
        case .cold:   return 0.15
        case .hot:    return 0.00
        }
    }

    var tempoMultiplier: Double {
        switch self {
        case .stormy: return 1.25
        case .cold:   return 0.75
        case .hot:    return 1.10
        default:      return 1.00
        }
    }
}

class SoundEngine {

    // Called on every melody tick — GAIAEngine forwards this to ParticleSystem
    var onBeat: ((Float) -> Void)?

    private let engine = AudioEngine()

    // Three drone layers
    private var drone1: Oscillator?   // root — sine, warm foundation
    private var drone2: Oscillator?   // harmony interval — triangle, biome colour
    private var drone3: Oscillator?   // upper voice — sine, very soft air
    
    // Melody with proper ADSR envelope so notes have shape, not just on/off clicks
    private var melodyOsc: Oscillator?
    private var melodyEnv: AmplitudeEnvelope?

    // Object voice pool — 5 sustained oscillators driven by VNClassify confidence scores.
    // Each maps to a detected object; confidence → amplitude so dominant objects
    // are loudest. Together they form a chord that morphs as the scene changes.
    private var voiceOscillators: [Oscillator] = []
    private let maxVoices         = 5
    private let maxVoiceAmplitude: AUValue = 0.040

    private var reverb: Reverb?
    private var delay:  Delay?

    private var currentBiome: Biome       = .unknown
    private var currentMood:  WeatherMood = .clear
    private(set) var mixLevel: AUValue    = 0.8
    private var rhythmTimer:  Timer?
    private var noteIndex = 0

    // Scale lock: set of active indices into currentBiome.musicalScale.
    // Empty = all notes active (default). Panel toggles individual notes.
    private var activeScaleIndices: Set<Int> = []

    // Tempo override: nil = use biome default BPM
    private(set) var tempoOverride: Double? = nil

    // MARK: - Setup

    func setup() {
        let d1  = Oscillator(waveform: Table(.sine))
        let d2  = Oscillator(waveform: Table(.triangle))
        let d3  = Oscillator(waveform: Table(.sine))
        let mel = Oscillator(waveform: Table(.triangle))

        // AmplitudeEnvelope gives each melody note an attack, sustain, and release
        // instead of the old amplitude snap which caused the harsh clicking feeling.
        let env = AmplitudeEnvelope(mel)
        env.attackDuration   = 0.06   // fast but not instant
        env.decayDuration    = 0.10
        env.sustainLevel     = 0.65
        env.releaseDuration  = 0.40   // tail fades out smoothly

        drone1 = d1; drone2 = d2; drone3 = d3
        melodyOsc = mel; melodyEnv = env

        // Build voice oscillator pool — all start silent
        var voices: [Oscillator] = []
        for _ in 0..<maxVoices {
            let v = Oscillator(waveform: Table(.sine))
            v.frequency = 174.61
            v.amplitude = 0
            v.start()
            voices.append(v)
        }
        voiceOscillators = voices

        let droneMix = Mixer([d1, d2, d3])
        let voiceMix = Mixer(voices)
        let fullMix  = Mixer([droneMix, voiceMix, env])

        let del = Delay(fullMix)
        del.time       = 0.40
        del.feedback   = 0.30
        del.dryWetMix  = 0.25

        let rev = Reverb(del)
        rev.dryWetMix = 0.50

        delay = del; reverb = rev
        engine.output = rev

        // .playAndRecord required — .playback blocks the microphone
        // which ARKit needs for environment audio analysis.
        // mixWithOthers allows Apple Music to layer underneath.
        do {
            try AVAudioSession.sharedInstance().setCategory(
                .playAndRecord,
                mode: .default,
                options: [.mixWithOthers, .allowBluetoothHFP,
                          .allowAirPlay, .defaultToSpeaker]
            )
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("⚠️ Audio session setup failed: \(error)")
        }

        do {
            try engine.start()
        } catch {
            print("⚠️ AudioKit engine failed to start: \(error)")
            return
        }

        [d1, d2, d3].forEach {
            $0.frequency = 174.61
            $0.amplitude = 0
            $0.start()
        }
        mel.frequency = 174.61
        mel.amplitude = 0.18
        mel.start()

        let prefs = GAIAPreferences.shared
        mixLevel = AUValue(prefs.masterVolume)
        transition(to: prefs.lastBiome)
    }

    // MARK: - Biome Transition

    func transition(to biome: Biome) {
        currentBiome       = biome
        noteIndex          = 0
        activeScaleIndices = []  // reset lock when biome changes

        let root              = biome.rootFrequency
        let (ratio2, ratio3)  = harmonyRatios(for: biome)

        drone1?.frequency = AUValue(root)
        drone2?.frequency = AUValue(root * ratio2)
        drone3?.frequency = AUValue(root * ratio3)

        // Each biome has a distinct drone volume balance
        let base: AUValue = droneBase(for: biome)
        drone1?.amplitude = base          * mixLevel
        drone2?.amplitude = base * 0.60   * mixLevel
        drone3?.amplitude = base * 0.30   * mixLevel

        // Reverb is the single biggest driver of spatial character —
        // ocean feels vast, urban feels dry and close.
        reverb?.dryWetMix = biomeReverb(for: biome)
        delay?.dryWetMix  = biome == .urban ? 0.10 : 0.28
        delay?.time        = AUValue(beatDuration * 0.45)

        restartRhythm()
    }

    // MARK: - Hand Controls

    func setMixLevel(_ h: Float) {
        // Clamp to safe AudioKit amplitude range — 0 causes kAudioUnitErr_InvalidParameter
        let safe          = max(0.01, min(1.0, h))
        mixLevel          = AUValue(safe)
        let base          = droneBase(for: currentBiome)
        drone1?.amplitude = base          * mixLevel
        drone2?.amplitude = base * 0.60   * mixLevel
        drone3?.amplitude = base * 0.30   * mixLevel
        GAIAPreferences.shared.masterVolume = safe
    }

    func setMelodyFromHeight(_ h: Float) {
        let scale = currentBiome.musicalScale
        guard !scale.isEmpty else { return }
        // Clamp h to [0, 1) so the index never equals scale.count
        let clamped = max(0, min(0.9999, h))
        let idx     = Int(clamped * Float(scale.count)) % scale.count
        let f       = freq(for: scale[idx])
        // Guard against sub-20Hz values which cause AudioKit parameter errors
        guard f > 20 else { return }
        melodyOsc?.frequency = AUValue(f)
    }

    func setReverbAmount(_ amount: Float) {
        reverb?.dryWetMix = AUValue(max(0, min(1, amount)))
    }

    // MARK: - Weather

    func applyWeatherMood(_ mood: WeatherMood) {
        currentMood = mood
        // Layer weather reverb on top of the biome's base reverb
        let base    = biomeReverb(for: currentBiome)
        reverb?.dryWetMix = min(1.0, base + mood.reverbMix)
        delay?.time       = AUValue(beatDuration * 0.45)
        restartRhythm()
    }

    // MARK: - Private — Rhythm

    private var beatDuration: Double {
        let bpm = tempoOverride ?? currentBiome.tempo
        return 60.0 / (bpm * currentMood.tempoMultiplier)
    }

    private func restartRhythm() {
        rhythmTimer?.invalidate()
        rhythmTimer = Timer.scheduledTimer(
            withTimeInterval: beatDuration,
            repeats: true
        ) { [weak self] _ in
            self?.tickMelody()
        }
    }

    private func tickMelody() {
        let scale = currentBiome.musicalScale
        guard !scale.isEmpty else { return }

        // Build the playable set — all indices if nothing is locked out
        let playable: [Int] = activeScaleIndices.isEmpty
            ? Array(0..<scale.count)
            : scale.indices.filter { activeScaleIndices.contains($0) }

        guard !playable.isEmpty else { return }

        noteIndex = (noteIndex + 1) % playable.count
        let degree = scale[playable[noteIndex]]
        let f = freq(for: degree)
        guard f > 20 else { return }
        melodyOsc?.frequency = AUValue(f)

        melodyEnv?.openGate()
        onBeat?(mixLevel)

        DispatchQueue.main.asyncAfter(deadline: .now() + beatDuration * 0.6) { [weak self] in
            self?.melodyEnv?.closeGate()
        }
    }

    // internal so unit tests can verify the math
    func freq(for semitone: Float) -> Float {
        currentBiome.rootFrequency * pow(2.0, semitone / 12.0)
    }

    // MARK: - Object Voice Weights
    //
    // Called every VNClassify frame (~every 1.5s) with up to 5 ObjectVoices.
    // Each voice's scale degree is converted to a frequency relative to the
    // current biome root; confidence drives amplitude. When fewer than 5
    // objects are detected, the remaining oscillators fade to silence.

    func applyObjectWeights(_ voices: [ObjectVoice]) {
        let root = currentBiome.rootFrequency

        for (index, osc) in voiceOscillators.enumerated() {
            if index < voices.count {
                let voice = voices[index]
                let f = root * pow(2.0, voice.scaleDegree / 12.0)
                guard f > 20 else {
                    osc.amplitude = 0
                    continue
                }
                osc.frequency = AUValue(f)
                osc.amplitude = AUValue(voice.confidence) * maxVoiceAmplitude * mixLevel
            } else {
                // Fade unused voices to silence
                osc.amplitude = 0
            }
        }
    }

    // MARK: - Scale Lock + Tempo Override

    /// Pass the set of active indices into the current scale.
    /// Empty set means all notes are playable.
    func setScaleLock(_ indices: Set<Int>) {
        activeScaleIndices = indices
        noteIndex = 0  // reset position so we don't land on a locked-out note
    }

    func setTempoOverride(_ bpm: Double?) {
        tempoOverride = bpm
        restartRhythm()
    }

    func stop() {
        rhythmTimer?.invalidate()
        engine.stop()
    }

    // MARK: - Private — Biome Sound Character

    /// Harmony intervals that give each biome a distinct emotional quality.
    /// These ratios are applied to the root frequency for drone2 and drone3.
    private func harmonyRatios(for biome: Biome) -> (Float, Float) {
        switch biome {
        case .forest:
            // Minor 7th + octave — dark, earthy, mysterious
            return (1.782, 2.0)
        case .ocean:
            // Perfect 5th + major 9th — open, expansive, floating
            return (1.5, 2.25)
        case .desert:
            // Perfect 4th + flat 7th — ancient, dry, sparse
            return (1.333, 1.778)
        case .urban:
            // Tritone + flat 7th — tense, dissonant, energetic
            return (1.414, 1.782)
        case .mountain:
            // Perfect 5th + major 7th — vast, clear, elevated
            return (1.5, 1.875)
        case .field:
            // Major 3rd + major 6th — warm, pastoral, open
            return (1.260, 1.587)
        case .indoor:
            // Minor 3rd + perfect 5th — intimate, sheltered, close
            return (1.189, 1.5)
        case .unknown:
            return (1.5, 2.0)
        }
    }

    /// Base drone amplitude per biome — louder for immersive environments,
    /// quieter for tense/intimate ones.
    private func droneBase(for biome: Biome) -> AUValue {
        switch biome {
        case .ocean:    return 0.095  // deep, immersive
        case .mountain: return 0.090  // vast
        case .forest:   return 0.080  // lush
        case .field:    return 0.075  // open
        case .desert:   return 0.065  // sparse
        case .indoor:   return 0.060  // intimate
        case .urban:    return 0.055  // tight, dry
        case .unknown:  return 0.070
        }
    }

    /// Reverb is the most immediately perceivable difference between biomes.
    /// Ocean and mountain feel vast; urban and desert feel dry and immediate.
    private func biomeReverb(for biome: Biome) -> AUValue {
        switch biome {
        case .ocean:    return 0.92   // enormous — like standing by the sea
        case .mountain: return 0.88   // huge hall — open sky
        case .forest:   return 0.70   // medium — trees absorb some sound
        case .field:    return 0.50   // open air, moderate
        case .indoor:   return 0.28   // small room — contained
        case .desert:   return 0.18   // very dry — hot air, no surfaces
        case .urban:    return 0.08   // almost dry — concrete, close walls
        case .unknown:  return 0.50
        }
    }
}
