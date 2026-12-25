import SwiftUI

/// Five stable primary destinations (ADR-002).
struct MainTabView: View {
    @State private var selection = Self.initialTab

    private static var initialTab: Int {
        #if DEBUG
        Int(ProcessInfo.processInfo.environment["COUPLION_TAB"] ?? "") ?? 0
        #else
        0
        #endif
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab(value: 0) { HomeView() } label: { Label("Home", systemImage: icon("house", 0)).symbolVariant(.none) }
            Tab(value: 1) { ChatView() } label: { Label("Chat", systemImage: icon("bubble.left.and.bubble.right", 1)).symbolVariant(.none) }
            Tab(value: 2) { TogetherView() } label: { Label("Together", systemImage: icon("gamecontroller", 2)).symbolVariant(.none) }
            Tab(value: 3) { MemoriesView() } label: { Label("Memories", systemImage: icon("photo.on.rectangle", 3)).symbolVariant(.none) }
            Tab(value: 4) { ProfileView() } label: { Label("Profile", systemImage: icon("person", 4)).symbolVariant(.none) }
        }
        .environment(\.symbolVariants, .none)
    }

    /// Outline when inactive, filled when selected (Stitch bottom nav).
    private func icon(_ name: String, _ tag: Int) -> String {
        selection == tag ? name + ".fill" : name
    }
}
