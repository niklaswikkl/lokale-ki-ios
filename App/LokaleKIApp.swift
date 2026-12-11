// App "Lokale KI" fürs iPhone (Etappe 8 aus AI-Village\Etappen\lokale-ki.md). Läuft in LiveContainer.
import SwiftUI

@main
struct LokaleKIApp: App {
    @State private var lage = Lage()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Hauptansicht()
                .environment(lage)
                .preferredColorScheme(.dark)
                .tint(F.silber)
                .onChange(of: phase, initial: true) { _, p in
                    if p == .active { lage.start(); Task { await lage.ladeStand(); await lage.ladeChats() } } else { lage.halt() }
                }
        }
    }
}
