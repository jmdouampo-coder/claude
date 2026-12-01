import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem { Label("Accueil", systemImage: "gauge.with.dots.needle.67percent") }
            DuplicatesView()
                .tabItem { Label("Doublons", systemImage: "square.on.square") }
            OldPhotosView()
                .tabItem { Label("Anciennes", systemImage: "clock.arrow.circlepath") }
            CacheView()
                .tabItem { Label("Cache", systemImage: "trash") }
        }
    }
}
