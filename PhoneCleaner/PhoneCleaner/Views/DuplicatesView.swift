import SwiftUI
import Photos

struct DuplicatesView: View {
    @EnvironmentObject private var photos: PhotoLibraryService
    @State private var selected = Set<String>()

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 8)]

    var body: some View {
        NavigationStack {
            Group {
                if !photos.hasAccess {
                    PermissionView()
                } else if photos.isScanning {
                    VStack(spacing: 12) {
                        ProgressView(value: photos.progress)
                        Text("Analyse des photos… \(Int(photos.progress * 100)) %").monospacedDigit()
                    }
                    .padding(40)
                } else if photos.duplicateGroups.isEmpty {
                    ContentUnavailableView {
                        Label("Aucun doublon trouvé", systemImage: "checkmark.seal")
                    } description: {
                        Text("Lancez une analyse pour rechercher les photos identiques ou quasi identiques.")
                    } actions: {
                        Button("Analyser") { Task { await photos.scanDuplicates(); selectExtras() } }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 20) {
                            ForEach(photos.duplicateGroups) { group in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("\(group.assets.count) photos similaires · "
                                         + (group.assets.first?.creationDate?.formatted(date: .abbreviated, time: .shortened) ?? ""))
                                        .font(.subheadline).foregroundStyle(.secondary)
                                    LazyVGrid(columns: columns, spacing: 8) {
                                        ForEach(Array(group.assets.enumerated()), id: \.element.localIdentifier) { index, asset in
                                            AssetThumbnail(asset: asset,
                                                           selected: selected.contains(asset.localIdentifier),
                                                           badge: index == 0 ? "Meilleure" : nil)
                                                .onTapGesture { toggle(asset) }
                                        }
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                    .safeAreaInset(edge: .bottom) {
                        DeleteBar(count: selected.count, size: selectedSize) {
                            Task {
                                let assets = photos.duplicateGroups.flatMap(\.assets)
                                    .filter { selected.contains($0.localIdentifier) }
                                if await photos.delete(assets) { selected.removeAll() }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Doublons")
            .toolbar {
                if !photos.duplicateGroups.isEmpty {
                    Menu {
                        Button("Garder la meilleure de chaque groupe") { selectExtras() }
                        Button("Tout désélectionner") { selected.removeAll() }
                        Button("Relancer l'analyse") { Task { await photos.scanDuplicates(); selectExtras() } }
                    } label: { Image(systemName: "ellipsis.circle") }
                }
            }
        }
    }

    /// Pré-sélectionne toutes les copies sauf la meilleure de chaque groupe.
    private func selectExtras() {
        selected = Set(photos.duplicateGroups.flatMap { $0.assets.dropFirst().map(\.localIdentifier) })
    }

    private func toggle(_ asset: PHAsset) {
        if selected.contains(asset.localIdentifier) { selected.remove(asset.localIdentifier) }
        else { selected.insert(asset.localIdentifier) }
    }

    private var selectedSize: Int64 {
        photos.duplicateGroups.flatMap(\.assets)
            .filter { selected.contains($0.localIdentifier) }
            .reduce(0) { $0 + PhotoLibraryService.fileSize(of: $1) }
    }
}
