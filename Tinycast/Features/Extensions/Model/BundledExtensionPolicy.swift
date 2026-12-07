import Foundation

/// Decides when a copy shipped inside the app replaces, or restores, the one on disk.
enum BundledExtensionPolicy {
    /// A removed install stays removed until the app ships a newer copy than the one it removed.
    static func shouldInstall(bundled: String, installed: String?, lastInstalled: String?) -> Bool {
        if let installed { return isNewer(bundled, than: installed) }
        guard let lastInstalled else { return true }
        return isNewer(bundled, than: lastInstalled)
    }

    static func isNewer(_ candidate: String, than current: String) -> Bool {
        candidate.compare(current, options: .numeric) == .orderedDescending
    }
}
