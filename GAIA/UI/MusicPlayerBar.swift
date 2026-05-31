import SwiftUI

// Slim music player strip that sits at the bottom of the AR view.
// Shows the current track, artist, and transport controls.
// The "+" button opens the music picker sheet.

struct MusicPlayerBar: View {

    @ObservedObject var musicPlayer: MusicPlayerManager
    var onOpenPicker: () -> Void

    var body: some View {
        HStack(spacing: 12) {

            // Music note icon / library button
            Button(action: onOpenPicker) {
                Image(systemName: musicPlayer.hasQueue ? "music.note" : "music.note.list")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(musicPlayer.hasQueue ? .white : .white.opacity(0.5))
                    .frame(width: 32, height: 32)
                    .background(.ultraThinMaterial, in: Circle())
            }

            // Track info
            VStack(alignment: .leading, spacing: 2) {
                if musicPlayer.hasQueue && !musicPlayer.nowPlayingTitle.isEmpty {
                    Text(musicPlayer.nowPlayingTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(musicPlayer.nowPlayingArtist)
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                } else {
                    Text("Tap ♪ to add music")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Transport controls — only visible once a queue is loaded
            if musicPlayer.hasQueue {
                HStack(spacing: 8) {
                    Button(action: musicPlayer.skipBack) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.8))
                    }

                    Button(action: musicPlayer.togglePlayPause) {
                        Image(systemName: musicPlayer.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(.white.opacity(0.15), in: Circle())
                    }

                    Button(action: musicPlayer.skipForward) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal, 20)
    }
}
