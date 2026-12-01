import SwiftUI
import Photos

struct OldPhotosView: View {
    @EnvironmentObject private var photos: PhotoLibraryService
    @State private var selected = Set<String>()
    @State private var years = 1
    @State private var scanned = false

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 4)]

    var body: some View {
        NavigationStack {
            Group {
                if !photos.hasAccess {
                    PermissionView()
                } else if photos.oldPhotos.isEmpty {
                    ContentUnavailableView {
                        Label(scanned ? "Rien à nettoyer" : "Anciennes photos", systemImage: "clock.arrow.circlepath")
                    } description: {
                        Text("Trouve les photos de plus de \(years) an\(years > 1 ? "s" : "") qui ne sont ni en favori ni rangées dans un de vos albums.")
                    } actions: {
                        Button("Analyser") { Task { await scan() } }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        Text("\(photos.oldPhotos.count) photos de plus de \(years) an\(years > 1 ? "s" : ""), hors favoris et albums. Touchez pour sélectionner.")
                            .font(.footnote).foregroundStyle(.secondary)
                            .padding(.horizontal)
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(photos.oldPhotos, id: \.localIdentifier) { asset in
                                AssetThumbnail(asset: asset, selected: selected.contains(asset.localIdentifier))
                                    .onTapGesture { toggle(asset) }
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    .safeAreaInset(edge: .bottom) {
                        DeleteBar(count: selected.count, size: selectedSize) {
                            Task {
                                let assets = photos.oldPhotos.filter { selected.contains($0.localIdentifier) }
                                if await photos.delete(assets) { selected.removeAll() }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Anciennes photos")
            .toolbar {
                Menu {
                    Picker("Âge minimum", selection: $years) {
                        Text("Plus d'1 an").tag(1)
                        Text("Plus de 2 ans").tag(2)
                        Text("Plus de 3 ans").tag(3)
                        Text("Plus de 5 ans").tag(5)
                    }
                    Divider()
                    Button("Tout sélectionner") { selected = Set(photos.oldPhotos.map(\.localIdentifier)) }
                    Button("Tout désélectionner") { selected.removeAll() }
                } label: { Image(systemName: "line.3.horizontal.decrease.circle") }
            }
            .onChange(of: years) { Task { await scan() } }
        }
    }

    private func scan() async {
        selected.removeAll()
        await photos.scanOldPhotos(olderThanYears: years)
        scanned = true
    }

    private func toggle(_ asset: PHAsset) {
        if selected.contains(asset.localIdentifier) { selected.remove(asset.localIdentifier) }
        else { selected.insert(asset.localIdentifier) }
    }

    private var selectedSize: Int64 {
        photos.oldPhotos.filter { selected.contains($0.localIdentifier) }
            .reduce(0) { $0 + PhotoLibraryService.fileSize(of: $1) }
    }
}
