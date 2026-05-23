import SwiftUI
@preconcurrency import GoogleSignIn

@main
struct ChiefApp: App {
    @State private var appState = AppState()

    init() {
        // Configure GoogleSignIn at launch when a client ID is present.
        if Config.isGoogleConfigured {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: Config.googleClientID)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .preferredColorScheme(.light)
                .tint(ChiefColors.accent)
                .task {
                    // Restore previous Google session, ingest if signed in.
                    await appState.bootstrap()
                }
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
    }
}
