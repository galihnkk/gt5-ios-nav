import SwiftUI

@main
struct GT5NavApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .preferredColorScheme(appState.store.darkMode ? .dark : .light)
                .onOpenURL { url in
                    if url.pathExtension.lowercased() == "gpx" {
                        appState.importGPX(url: url)
                    }
                }
        }
    }
}
