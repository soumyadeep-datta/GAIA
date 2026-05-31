import SwiftUI
import SwiftData

@main
struct GAIAApp: App {
    // Closure-based property init avoids the "unreachable catch" compiler warning
    let container: ModelContainer = {
        do {
            return try ModelContainer(for: SessionRecord.self)
        } catch {
            fatalError("Failed to initialise SwiftData ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView(modelContext: container.mainContext)
                .ignoresSafeArea()
        }
        .modelContainer(container)
    }
}
