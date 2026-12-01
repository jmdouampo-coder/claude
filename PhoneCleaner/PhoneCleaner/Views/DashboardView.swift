import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var photos: PhotoLibraryService
    @EnvironmentObject private var cache: CacheService

    var body: some View {
        NavigationStack {
            List {
                Section("Stockage de l'iPhone") {
                    let used = max(cache.totalSpace - cache.freeSpace, 0)
                    let ratio = cache.totalSpace > 0 ? Double(used) / Double(cache.totalSpace) : 0
                    VStack(alignment: .leading, spacing: 8) {
                        Gauge(value: ratio) { EmptyView() }
                            .gaugeStyle(.linearCapacity)
                            .tint(ratio > 0.9 ? .red : ratio > 0.75 ? .orange : .blue)
                        HStack {
                            Text("\(used.formattedBytes) utilisés")
                            Spacer()
                            Text("\(cache.freeSpace.formattedBytes) libres").foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                    .padding(.vertical, 4)
                }

                Section("À nettoyer") {
                    row("Photos en double", icon: "square.on.square", color: .purple,
                        value: photos.duplicateGroups.isEmpty ? "Analyser" :
                            "\(photos.duplicateGroups.reduce(0) { $0 + $1.assets.count - 1 }) en trop")
                    row("Photos de plus d'un an", icon: "clock.arrow.circlepath", color: .orange,
                        value: photos.oldPhotos.isEmpty ? "Analyser" : "\(photos.oldPhotos.count)")
                    row("Cache de l'app", icon: "trash", color: .blue, value: cache.cacheSize.formattedBytes)
                }

                Section {
                    Button {
                        Task {
                            if !photos.hasAccess { await photos.requestAccess() }
                            await photos.scanDuplicates()
                            await photos.scanOldPhotos()
                            cache.refresh()
                        }
                    } label: {
                        if photos.isScanning {
                            HStack {
                                ProgressView(value: photos.progress)
                                Text("\(Int(photos.progress * 100)) %").monospacedDigit()
                            }
                        } else {
                            Label("Lancer l'analyse complète", systemImage: "sparkles")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(photos.isScanning)
                } footer: {
                    Text("Astuce : pour libérer encore plus de place, allez dans Réglages › Général › Stockage iPhone, où iOS propose de décharger les apps inutilisées et de vider le cache de Safari (Réglages › Safari).")
                }
            }
            .navigationTitle("Nettoyeur")
            .onAppear { cache.refresh() }
        }
    }

    private func row(_ title: String, icon: String, color: Color, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(color, in: RoundedRectangle(cornerRadius: 7))
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary)
        }
    }
}
