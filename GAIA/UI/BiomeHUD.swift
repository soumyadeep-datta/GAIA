import SwiftUI

struct BiomeHUD: View {
    let biome:     Biome
    let condition: String
    let temp:      String
    var onSave:    (() -> Void)? = nil

    var body: some View {
        VStack {
            HStack(alignment: .center) {

                // Biome badge
                HStack(spacing: 8) {
                    Text(biome.icon).font(.title2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("GAIA")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Text(biome.rawValue.uppercased())
                            .font(.system(size: 15, weight: .black))
                            .foregroundStyle(biome.color)
                            .accessibilityIdentifier("biomeLabel")
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))

                Spacer()

                // Weather badge
                if condition != "—" {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(temp).font(.system(size: 15, weight: .black))
                        Text(condition)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
                }

                // Save session button
                Button {
                    onSave?()
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 16, weight: .semibold))
                        .padding(12)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityIdentifier("saveButton")
            }

            Spacer()

            Text("Left hand · mix    Right hand · melody    Pinch · reverb")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
        .padding(.top, 60)
        .animation(.easeInOut(duration: 0.6), value: biome)
    }
}
