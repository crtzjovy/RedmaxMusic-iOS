import SwiftUI

@main
struct RedmaxApp: App {
    @StateObject private var lib = Library()
    @StateObject private var player = Player()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(lib)
                .environmentObject(player)
                .preferredColorScheme(.dark)
                .onAppear {
                    player.onPlay = { [weak lib] song in lib?.markPlayed(song) }
                    lib.rescan()
                }
                .onChange(of: phase) { p in
                    if p == .active { lib.rescan() }
                }
        }
    }
}
