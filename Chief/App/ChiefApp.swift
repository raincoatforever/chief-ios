import SwiftUI

@main
struct ChiefApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .preferredColorScheme(.light)
                .tint(ChiefColors.accent)
        }
    }
}
