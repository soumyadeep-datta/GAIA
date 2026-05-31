import MediaPlayer
import Combine
import Foundation

// MusicPlayerManager wraps MPMusicPlayerController.applicationMusicPlayer.
// It requests library access, manages playback, and publishes now-playing state
// so the UI can react without polling.
//
// When music starts playing, it notifies GAIAEngine to auto-duck the synthesis
// layer so the ambient sound becomes a texture underneath the track rather than
// competing with it.

@MainActor
class MusicPlayerManager: ObservableObject {

    // MARK: - Published State

    @Published var nowPlayingTitle:  String = ""
    @Published var nowPlayingArtist: String = ""
    @Published var isPlaying:        Bool   = false
    @Published var isAuthorized:     Bool   = false
    @Published var hasQueue:         Bool   = false

    // MARK: - Callbacks

    /// Called with true when music starts, false when it stops.
    /// GAIAEngine uses this to duck the synthesis volume.
    var onPlaybackStateChange: ((Bool) -> Void)?

    // MARK: - Private

    private let player = MPMusicPlayerController.applicationMusicPlayer

    // MARK: - Init

    init() {
        setupNotifications()
        checkCurrentAuth()
    }

    deinit {
        // Can't use player here after deinit of @MainActor class — notifications cleaned up below
    }

    // MARK: - Authorization

    func requestAuthorizationIfNeeded() async {
        guard MPMediaLibrary.authorizationStatus() != .authorized else {
            isAuthorized = true
            return
        }
        let status = await MPMediaLibrary.requestAuthorization()
        isAuthorized = (status == .authorized)
    }

    // MARK: - Queue

    /// Hand a collection picked from MPMediaPickerController to the player.
    func setQueue(_ collection: MPMediaItemCollection) {
        player.setQueue(with: collection)
        player.prepareToPlay()
        player.play()
        hasQueue = true
    }

    // MARK: - Transport

    func togglePlayPause() {
        if player.playbackState == .playing {
            player.pause()
        } else {
            player.play()
        }
    }

    func skipForward() {
        player.skipToNextItem()
    }

    func skipBack() {
        // If more than 3 seconds in, restart the track; otherwise go to previous
        if player.currentPlaybackTime > 3 {
            player.skipToBeginning()
        } else {
            player.skipToPreviousItem()
        }
    }

    // MARK: - Private — Setup

    private func checkCurrentAuth() {
        isAuthorized = MPMediaLibrary.authorizationStatus() == .authorized
    }

    private func setupNotifications() {
        player.beginGeneratingPlaybackNotifications()

        NotificationCenter.default.addObserver(
            forName: .MPMusicPlayerControllerNowPlayingItemDidChange,
            object: player,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateNowPlaying()
            }
        }

        NotificationCenter.default.addObserver(
            forName: .MPMusicPlayerControllerPlaybackStateDidChange,
            object: player,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let playing = self.player.playbackState == .playing
                self.isPlaying = playing
                self.onPlaybackStateChange?(playing)
            }
        }
    }

    private func updateNowPlaying() {
        let item            = player.nowPlayingItem
        nowPlayingTitle     = item?.title  ?? ""
        nowPlayingArtist    = item?.artist ?? ""
    }
}
