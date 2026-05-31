import SwiftUI
import SwiftData
import MediaPlayer

struct ContentView: View {
    @StateObject private var engine: GAIAEngine
    @State private var showMusicPicker    = false
    @State private var showMusicControls  = false
    @State private var showObjectPanel    = false

    init(modelContext: ModelContext) {
        _engine = StateObject(wrappedValue: GAIAEngine(modelContext: modelContext))
    }

    var body: some View {
        ZStack {
            // AR camera — full screen
            ARViewContainer(engine: engine)
                .ignoresSafeArea()

            // Top HUD
            BiomeHUD(
                biome:     engine.currentBiome,
                condition: engine.conditionLabel,
                temp:      engine.temperature,
                onSave:    { engine.saveSession() }
            )
            .ignoresSafeArea(edges: .top)

            // Object tracking panel — top right, below HUD
            if showObjectPanel {
                VStack {
                    HStack {
                        Spacer()
                        ObjectTrackingPanel(engine: engine)
                            .padding(.top, 130)
                            .padding(.trailing, 16)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                    Spacer()
                }
            }

            // Eye toggle — right side, clear of HUD badges
            VStack {
                HStack {
                    Spacer()
                    Button(action: {
                        withAnimation(.spring(response: 0.35)) {
                            showObjectPanel.toggle()
                        }
                    }) {
                        Image(systemName: showObjectPanel ? "eye.fill" : "eye")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .padding(.top, 130)
                    .padding(.trailing, 20)
                }
                Spacer()
            }

            // Bottom controls
            VStack(spacing: 0) {
                Spacer()

                MusicPlayerBar(
                    musicPlayer: engine.musicPlayer,
                    onOpenPicker: {
                        Task {
                            await engine.musicPlayer.requestAuthorizationIfNeeded()
                            if engine.musicPlayer.isAuthorized {
                                showMusicPicker = true
                            }
                        }
                    }
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 8)

                MusicControlPanel(
                    engine: engine,
                    isExpanded: $showMusicControls
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
        }
        .sheet(isPresented: $showMusicPicker) {
            MusicPickerView(isPresented: $showMusicPicker) { collection in
                engine.musicPlayer.setQueue(collection)
            }
        }
    }
}
