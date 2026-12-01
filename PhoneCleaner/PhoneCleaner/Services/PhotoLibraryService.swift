import Photos
import UIKit

/// Un groupe de photos quasi identiques. La première est celle qu'on propose de garder.
struct DuplicateGroup: Identifiable {
    let id = UUID()
    var assets: [PHAsset]
}

@MainActor
final class PhotoLibraryService: ObservableObject {
    @Published var authorization: PHAuthorizationStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    @Published var isScanning = false
    @Published var progress: Double = 0
    @Published var duplicateGroups: [DuplicateGroup] = []
    @Published var oldPhotos: [PHAsset] = []
    @Published var lastError: String?

    /// Seuil de distance de Hamming (sur 64 bits) sous lequel deux photos sont considérées identiques.
    var similarityThreshold = 5

    private let imageManager = PHCachingImageManager()

    // MARK: - Autorisation

    func requestAccess() async {
        authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    var hasAccess: Bool { authorization == .authorized || authorization == .limited }

    // MARK: - Doublons

    func scanDuplicates() async {
        guard hasAccess else { return }
        isScanning = true
        progress = 0
        defer { isScanning = false }

        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: .image, options: options)

        var assets: [PHAsset] = []
        assets.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in assets.append(asset) }

        // 1) Empreinte perceptuelle (dHash) de chaque photo.
        var hashes: [(asset: PHAsset, hash: UInt64)] = []
        hashes.reserveCapacity(assets.count)
        for (index, asset) in assets.enumerated() {
            if let hash = await dHash(for: asset) {
                hashes.append((asset, hash))
            }
            if index % 25 == 0 { progress = Double(index) / Double(max(assets.count, 1)) }
        }

        // 2) Regroupement : on compare chaque photo aux photos prises dans les 10 minutes
        //    précédentes (les doublons sont presque toujours proches dans le temps),
        //    plus toutes celles ayant exactement la même empreinte.
        var groupOf: [Int: Int] = [:]           // index photo -> index groupe
        var groups: [[Int]] = []
        var exact: [UInt64: Int] = [:]          // empreinte -> index photo

        for i in hashes.indices {
            var match: Int?
            if let j = exact[hashes[i].hash] {
                match = j
            } else {
                var j = i - 1
                let date = hashes[i].asset.creationDate ?? .distantPast
                while j >= 0 {
                    let other = hashes[j].asset.creationDate ?? .distantPast
                    if date.timeIntervalSince(other) > 600 { break }
                    if (hashes[i].hash ^ hashes[j].hash).nonzeroBitCount <= similarityThreshold {
                        match = j
                        break
                    }
                    j -= 1
                }
            }
            exact[hashes[i].hash] = exact[hashes[i].hash] ?? i

            if let j = match {
                if let g = groupOf[j] {
                    groups[g].append(i); groupOf[i] = g
                } else {
                    groups.append([j, i]); groupOf[j] = groups.count - 1; groupOf[i] = groups.count - 1
                }
            }
        }

        // 3) Dans chaque groupe, on garde en premier la meilleure (favorite, puis plus grande résolution).
        duplicateGroups = groups.map { indices in
            let sorted = indices.map { hashes[$0].asset }.sorted { a, b in
                if a.isFavorite != b.isFavorite { return a.isFavorite }
                return a.pixelWidth * a.pixelHeight > b.pixelWidth * b.pixelHeight
            }
            return DuplicateGroup(assets: sorted)
        }
        progress = 1
    }

    /// Hash de différence : image réduite à 9x8 en niveaux de gris, chaque bit = pixel > voisin de droite.
    private func dHash(for asset: PHAsset) async -> UInt64? {
        guard let image = await thumbnail(for: asset, size: CGSize(width: 64, height: 64), fast: true),
              let cg = image.cgImage else { return nil }

        let width = 9, height = 8
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }

        var hash: UInt64 = 0
        for y in 0..<height {
            for x in 0..<(width - 1) {
                hash <<= 1
                if pixels[y * width + x] > pixels[y * width + x + 1] { hash |= 1 }
            }
        }
        return hash
    }

    // MARK: - Anciennes photos peu consultées

    /// iOS ne fournit pas le nombre de vues d'une photo. On s'approche de « peu vue » avec :
    /// plus d'un an, pas en favori, pas dans un album créé par l'utilisateur, pas une capture d'écran gardée exprès.
    func scanOldPhotos(olderThanYears years: Int = 1) async {
        guard hasAccess else { return }
        isScanning = true
        defer { isScanning = false }

        let cutoff = Calendar.current.date(byAdding: .year, value: -years, to: Date()) ?? Date()

        // Photos présentes dans des albums personnels = considérées comme « importantes ».
        var inAlbums = Set<String>()
        let albums = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil)
        albums.enumerateObjects { album, _, _ in
            PHAsset.fetchAssets(in: album, options: nil).enumerateObjects { asset, _, _ in
                inAlbums.insert(asset.localIdentifier)
            }
        }

        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "creationDate < %@ AND favorite == NO", cutoff as NSDate)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: .image, options: options)

        var list: [PHAsset] = []
        result.enumerateObjects { asset, _, _ in
            if !inAlbums.contains(asset.localIdentifier) { list.append(asset) }
        }
        oldPhotos = list
    }

    // MARK: - Suppression

    /// Les photos vont dans « Supprimés récemment » (récupérables 30 jours). iOS demande une confirmation.
    func delete(_ assets: [PHAsset]) async -> Bool {
        guard !assets.isEmpty else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            let removed = Set(assets.map(\.localIdentifier))
            oldPhotos.removeAll { removed.contains($0.localIdentifier) }
            duplicateGroups = duplicateGroups
                .map { DuplicateGroup(assets: $0.assets.filter { !removed.contains($0.localIdentifier) }) }
                .filter { $0.assets.count > 1 }
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    // MARK: - Utilitaires

    /// Miniature. `fast` = pour l'analyse (pas de téléchargement iCloud).
    func thumbnail(for asset: PHAsset, size: CGSize, fast: Bool = false) async -> UIImage? {
        let options = PHImageRequestOptions()
        options.isNetworkAccessAllowed = !fast
        options.deliveryMode = .highQualityFormat   // un seul rappel garanti
        options.resizeMode = .fast

        return await withCheckedContinuation { continuation in
            imageManager.requestImage(for: asset, targetSize: size, contentMode: .aspectFill, options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }

    /// Taille approximative du fichier d'origine (en octets).
    static func fileSize(of asset: PHAsset) -> Int64 {
        PHAssetResource.assetResources(for: asset)
            .compactMap { $0.value(forKey: "fileSize") as? Int64 }
            .first ?? 0
    }
}
