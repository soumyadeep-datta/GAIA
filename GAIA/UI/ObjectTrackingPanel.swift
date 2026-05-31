import SwiftUI

// ObjectTrackingPanel — real-time view of what VNClassify sees.
// Shows top 5 detected objects with confidence bars and their
// mapped musical note so the user can hear exactly why the chord
// sounds the way it does.
// Toggled by a small eye button in the HUD.

struct ObjectTrackingPanel: View {

    @ObservedObject var engine: GAIAEngine

    private var voices: [ObjectVoice] { engine.biomeClassifier.objectVoices }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            // Header
            HStack(spacing: 6) {
                Image(systemName: "eye")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Text("scene analysis")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Text("live")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.green.opacity(0.8))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.green.opacity(0.15), in: Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Divider()
                .background(Color.white.opacity(0.12))

            if voices.isEmpty {
                Text("scanning environment...")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.35))
                    .padding(14)
            } else {
                VStack(spacing: 6) {
                    ForEach(Array(voices.prefix(5).enumerated()), id: \.offset) { idx, voice in
                        ObjectVoiceRow(voice: voice, index: idx)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            // Current chord label
            if !voices.isEmpty {
                Divider()
                    .background(Color.white.opacity(0.12))

                HStack {
                    Text("chord")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.4))
                    Text(chordDescription)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .frame(width: 220)
    }

    private var chordDescription: String {
        let noteNames: [Float: String] = [
            0: "R", 1: "b2", 2: "2", 3: "b3", 4: "3",
            5: "4", 6: "b5", 7: "5", 8: "b6", 9: "6",
            10: "b7", 11: "7", 12: "8"
        ]
        let notes = voices.prefix(4)
            .map { noteNames[$0.scaleDegree] ?? "?" }
            .joined(separator: " · ")
        return notes.isEmpty ? "—" : notes
    }
}

// MARK: - Individual object row

struct ObjectVoiceRow: View {
    let voice: ObjectVoice
    let index: Int

    // Hue matches ObjectSonificationMap colour logic
    private var noteHue: Color {
        Color(hue: Double(voice.scaleDegree) / 12.0 * 0.85,
              saturation: 0.7, brightness: 0.95)
    }

    private var noteName: String {
        let names: [Float: String] = [
            0: "root", 1: "b2", 2: "2nd", 3: "m3", 4: "M3",
            5: "4th", 6: "tri", 7: "5th", 8: "b6", 9: "6th",
            10: "b7", 11: "M7", 12: "oct"
        ]
        return names[voice.scaleDegree] ?? "—"
    }

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 6) {
                // Object label
                Text(voice.label
                        .replacingOccurrences(of: "_", with: " ")
                        .lowercased())
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer()

                // Note badge
                Text(noteName)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(noteHue)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(noteHue.opacity(0.15),
                                in: RoundedRectangle(cornerRadius: 4))

                // Confidence percentage
                Text("\(Int(voice.confidence * 100))%")
                    .font(.system(size: 10, weight: .regular, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 30, alignment: .trailing)
            }

            // Confidence bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(noteHue.opacity(0.75))
                        .frame(
                            width: geo.size.width * CGFloat(voice.confidence),
                            height: 3
                        )
                        .animation(.easeOut(duration: 0.4), value: voice.confidence)
                }
            }
            .frame(height: 3)
        }
    }
}
