import SwiftUI

@main
struct GenMagicApp: App {
    @State private var studio = Studio()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(studio)
                .tint(.brand)
                .preferredColorScheme(.light)
                .task { if !Walk.within { await studio.start() } }
                .onChange(of: phase) { _, now in
                    if now == .active && !Walk.within { Task { await studio.shop.claimWaiting(); await studio.refresh() } }
                }
        }
    }
}

struct RootView: View {
    @Environment(Studio.self) private var studio
    @State private var tab = Walk.tab

    var body: some View {
        @Bindable var studio = studio
        TabView(selection: $tab) {
            CreateView().tabItem { Label("Create", systemImage: "sparkles") }.tag(0)
            LibraryView(tab: $tab).tabItem { Label("My clips", systemImage: "play.square.stack") }.tag(1)
            HelpView().tabItem { Label("Help", systemImage: "questionmark.circle") }.tag(2)
        }
        .fullScreenCover(item: $studio.open) { make in ResultView(id: make.id) }
    }
}
