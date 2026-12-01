import SwiftUI
import Photos

struct AssetThumbnail: View {
    @EnvironmentObject private var photos: PhotoLibraryService
    let asset: PHAsset
    var selected: Bool = false
    var badge: String? = nil
    @State private var image: UIImage?

    var body: some View {
        Color(.secondarySystemBackground)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    ProgressView()
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.red : Color.white)
                    .shadow(radius: 2)
                    .padding(6)
            }
            .overlay(alignment: .bottomLeading) {
                if let badge {
                    Text(badge)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.green, in: Capsule())
                        .foregroundStyle(.white)
                        .padding(6)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(selected ? Color.red : .clear, lineWidth: 3)
            }
            .task(id: asset.localIdentifier) {
                image = await photos.thumbnail(for: asset, size: CGSize(width: 240, height: 240))
            }
    }
}

struct PermissionView: View {
    @EnvironmentObject private var photos: PhotoLibraryService

    var body: some View {
        ContentUnavailableView {
            Label("Accès aux photos", systemImage: "photo.on.rectangle.angled")
        } description: {
            Text("L'analyse se fait entièrement sur votre iPhone. Aucune photo n'est envoyée sur Internet.")
        } actions: {
            if photos.authorization == .notDetermined {
                Button("Autoriser l'accès") { Task { await photos.requestAccess() } }
                    .buttonStyle(.borderedProminent)
            } else {
                Button("Ouvrir les Réglages") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

/// Barre du bas avec le bouton de suppression.
struct DeleteBar: View {
    let count: Int
    let size: Int64
    let action: () -> Void

    var body: some View {
        Button(role: .destructive, action: action) {
            Text(count == 0 ? "Aucune photo sélectionnée"
                 : "Supprimer \(count) photo\(count > 1 ? "s" : "") (\(size.formattedBytes))")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(.red)
        .controlSize(.large)
        .disabled(count == 0)
        .padding()
        .background(.bar)
    }
}
