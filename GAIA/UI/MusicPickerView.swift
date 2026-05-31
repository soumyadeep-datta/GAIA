import SwiftUI
import MediaPlayer

// UIViewControllerRepresentable wrapping Apple's MPMediaPickerController.
// Presented as a sheet from ContentView when the user taps the music button.

struct MusicPickerView: UIViewControllerRepresentable {

    @Binding var isPresented: Bool
    let onPick: (MPMediaItemCollection) -> Void

    func makeUIViewController(context: Context) -> MPMediaPickerController {
        let picker = MPMediaPickerController(mediaTypes: .music)
        picker.delegate             = context.coordinator
        picker.allowsPickingMultipleItems = true
        picker.showsCloudItems      = false   // only locally available tracks
        picker.prompt               = "Choose music to play with GAIA"
        return picker
    }

    func updateUIViewController(_ uiViewController: MPMediaPickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    class Coordinator: NSObject, MPMediaPickerControllerDelegate {
        let parent: MusicPickerView
        init(parent: MusicPickerView) { self.parent = parent }

        func mediaPicker(
            _ mediaPicker: MPMediaPickerController,
            didPickMediaItems mediaItemCollection: MPMediaItemCollection
        ) {
            parent.onPick(mediaItemCollection)
            parent.isPresented = false
        }

        func mediaPickerDidCancel(_ mediaPicker: MPMediaPickerController) {
            parent.isPresented = false
        }
    }
}
