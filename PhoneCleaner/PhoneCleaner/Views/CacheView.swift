import SwiftUI

struct CacheView: View {
    @EnvironmentObject private var cache: CacheService
    @State private var cleaning = false
    @State private var freed: Int64?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Cache de l'application", value: cache.cacheSize.formattedBytes)
                    Button {
                        Task {
                            cleaning = true
                            let before = cache.cacheSize
                            await cache.clear()
                            freed = max(before - cache.cacheSize, 0)
                            cleaning = false
                        }
                    } label: {
                        if cleaning { ProgressView() } else { Label("Vider le cache", systemImage: "trash") }
                    }
                    if let freed {
                        Text("\(freed.formattedBytes) libérés ✅").foregroundStyle(.green)
                    }
                }

                Section("Vider le cache des autres apps") {
                    Text("Pour des raisons de sécurité, iOS interdit à une app de toucher aux données des autres apps. Voici comment faire à la main :")
                        .font(.footnote).foregroundStyle(.secondary)
                    tip("Safari", "Réglages › Apps › Safari › Effacer historique et données de site")
                    tip("Apps volumineuses", "Réglages › Général › Stockage iPhone › choisir l'app › « Décharger l'app » (garde vos données)")
                    tip("Messages", "Réglages › Apps › Messages › Garder les messages › 1 an")
                    tip("Supprimés récemment", "Photos › Albums › Supprimés récemment › Tout supprimer, pour libérer l'espace tout de suite")
                    Button("Ouvrir les Réglages") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            }
            .navigationTitle("Cache")
            .onAppear { cache.refresh() }
            .refreshable { cache.refresh() }
        }
    }

    private func tip(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.bold())
            Text(detail).font(.footnote).foregroundStyle(.secondary)
        }
    }
}
