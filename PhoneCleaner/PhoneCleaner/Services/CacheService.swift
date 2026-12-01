import Foundation
import WebKit

/// iOS isole chaque application : aucune app de l'App Store ne peut vider le cache des autres apps.
/// Ce service vide donc le cache de cette application et donne l'état du stockage de l'iPhone.
@MainActor
final class CacheService: ObservableObject {
    @Published var cacheSize: Int64 = 0
    @Published var freeSpace: Int64 = 0
    @Published var totalSpace: Int64 = 0

    private var cacheDirectories: [URL] {
        let fm = FileManager.default
        return [fm.urls(for: .cachesDirectory, in: .userDomainMask).first,
                fm.temporaryDirectory].compactMap { $0 }
    }

    func refresh() {
        cacheSize = cacheDirectories.reduce(0) { $0 + Self.size(of: $1) } + Int64(URLCache.shared.currentDiskUsage)

        let home = URL(fileURLWithPath: NSHomeDirectory())
        if let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]) {
            freeSpace = values.volumeAvailableCapacityForImportantUsage ?? 0
            totalSpace = Int64(values.volumeTotalCapacity ?? 0)
        }
    }

    func clear() async {
        let fm = FileManager.default
        for dir in cacheDirectories {
            let items = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            for item in items { try? fm.removeItem(at: item) }
        }
        URLCache.shared.removeAllCachedResponses()
        await WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        refresh()
    }

    private static func size(of url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in enumerator {
            total += Int64((try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}

extension Int64 {
    var formattedBytes: String { ByteCountFormatter.string(fromByteCount: self, countStyle: .file) }
}
