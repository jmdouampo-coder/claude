import SwiftUI

@main
struct PhoneCleanerApp: App {
    @StateObject private var photos = PhotoLibraryService()
    @StateObject private var cache = CacheService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(photos)
                .environmentObject(cache)
        }
    }
}
