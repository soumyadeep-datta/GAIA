import SwiftUI

// MusicControlPanel — collapsible bottom sheet with precise music controls.
// Hand tracking stays active at all times; this panel is additive.
// Pull up the handle to expand, tap again to collapse.

struct MusicControlPanel: View {

    @ObservedObject var engine: GAIAEngine
    @Binding var isExpanded: Bool

    // Mirror engine state locally for slider responsiveness
    @State private var volume: Double       = 0.8
    @State private var reverb: Double       = 0.5
    @State private var tempo:  Double       = 52
    @State private var activeIndices: Set<Int> = []

    private var scale: [Float] { engine.currentBiome.musicalScale }
    private var biome: Biome   { engine.currentBiome }

    var body: some View {
        VStack(spacing: 0) {

            // MARK: Handle bar
            HStack {
                if isExpanded {
                    Button(action: {
                        withAnimation(.spring(response: 0.4)) { isExpanded = false }
                    }) {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.leading, 20)
                }

                Spacer()

                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(0.4))
                    .frame(width: 36, height: 4)

                Spacer()

                if isExpanded {
                    // Balancing spacer
                    Color.clear.frame(width: 33, height: 1)
                        .padding(.trailing, 20)
                } else {
                    Text("music controls")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.trailing, 12)
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.spring(response: 0.4)) { isExpanded.toggle() }
            }

            if isExpanded {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {

                        // MARK: Biome header
                        HStack {
                            Text(biome.icon + " " + biome.rawValue)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(engine.conditionLabel)
                                .font(.system(size: 12, weight: .regular, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        .padding(.horizontal, 20)

                        Divider().background(Color.white.opacity(0.15))

                        // MARK: Volume
                        controlRow(label: "drone volume", value: "\(Int(volume * 100))%") {
                            Slider(value: Binding(
                                get: { volume },
                                set: { v in
                                    volume = v
                                    engine.soundEngine.setMixLevel(Float(v))
                                }
                            ), in: 0.01...1.0)
                                .tint(.white)
                        }

                        // MARK: Reverb
                        controlRow(label: "reverb", value: "\(Int(reverb * 100))%") {
                            Slider(value: Binding(
                                get: { reverb },
                                set: { v in
                                    reverb = v
                                    engine.soundEngine.setReverbAmount(Float(v))
                                }
                            ), in: 0.0...1.0)
                                .tint(.white)
                        }

                        // MARK: Tempo
                        controlRow(label: "melody speed", value: "\(Int(tempo)) bpm") {
                            Slider(value: Binding(
                                get: { tempo },
                                set: { v in
                                    tempo = v
                                    engine.soundEngine.setTempoOverride(v)
                                }
                            ), in: 20...140, step: 1)
                                .tint(.white)
                        }

                        Divider().background(Color.white.opacity(0.15))

                        // MARK: Scale lock
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("scale lock")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.55))
                                Spacer()
                                Text(activeIndices.isEmpty ? "all notes" : "\(activeIndices.count) locked")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.55))
                                Button("reset") {
                                    activeIndices = []
                                    engine.soundEngine.setScaleLock([])
                                }
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.4))
                            }
                            .padding(.horizontal, 20)

                            // Note buttons
                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6),
                                spacing: 6
                            ) {
                                ForEach(Array(scale.enumerated()), id: \.offset) { idx, degree in
                                    let isActive = activeIndices.isEmpty || activeIndices.contains(idx)
                                    Button(noteName(for: degree)) {
                                        toggleNote(idx)
                                    }
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(isActive
                                        ? Color.white.opacity(0.18)
                                        : Color.white.opacity(0.05))
                                    .foregroundStyle(isActive ? .white : .white.opacity(0.3))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7)
                                            .stroke(isActive
                                                ? Color.white.opacity(0.35)
                                                : Color.white.opacity(0.1),
                                                lineWidth: 0.5)
                                    )
                                }
                            }
                            .padding(.horizontal, 20)
                        }

                        Spacer(minLength: 20)
                    }
                    .padding(.top, 8)
                }
                .frame(maxHeight: 340)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .onAppear { syncFromEngine() }
        .onChange(of: engine.currentBiome) { _, _ in
            syncFromEngine()
            activeIndices = []  // reset scale lock on biome change
        }
    }

    // MARK: - Helpers

    private func syncFromEngine() {
        volume = Double(engine.soundEngine.mixLevel)
        tempo  = engine.soundEngine.tempoOverride ?? engine.currentBiome.tempo
    }

    private func toggleNote(_ index: Int) {
        // First tap: lock out everything except tapped note
        // Subsequent taps: toggle that note
        if activeIndices.isEmpty {
            activeIndices = Set(0..<scale.count)
        }
        if activeIndices.contains(index) {
            activeIndices.remove(index)
        } else {
            activeIndices.insert(index)
        }
        // Must have at least 1 active note
        if activeIndices.isEmpty { activeIndices = Set(0..<scale.count) }
        engine.soundEngine.setScaleLock(activeIndices)
    }

    private func noteName(for degree: Float) -> String {
        let names: [Float: String] = [
            0: "R", 1: "b2", 2: "2", 3: "b3", 4: "3",
            5: "4", 6: "b5", 7: "5", 8: "b6", 9: "6",
            10: "b7", 11: "7", 12: "8"
        ]
        return names[degree] ?? "\(Int(degree))"
    }

    @ViewBuilder
    private func controlRow<Content: View>(
        label: String,
        value: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text(value)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            content()
        }
        .padding(.horizontal, 20)
    }
}
