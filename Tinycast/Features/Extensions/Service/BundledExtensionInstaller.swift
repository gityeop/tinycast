import Foundation

/// Installs the extensions shipped in `Resources/BundledExtensions`, so an app update carries them.
enum BundledExtensionInstaller {
    struct Roots: Sendable {
        let bundled: URL
        let extensions: URL
        let record: URL

        static var app: Roots? {
            guard let resources = Bundle.main.resourceURL else { return nil }
            return Roots(
                bundled: resources.appendingPathComponent("BundledExtensions", isDirectory: true),
                extensions: ExtensionCatalog.extensionsDirectory(),
                record: ExtensionCatalog.bundledVersionsFile())
        }
    }

    /// The names it installed. A failed copy is retried on the next scan rather than reported.
    @discardableResult
    nonisolated static func installPending(in roots: Roots) -> [String] {
        let fm = FileManager.default
        let sources =
            (try? fm.contentsOfDirectory(
                at: roots.bundled, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]))
            ?? []
        guard !sources.isEmpty else { return [] }
        var record = readRecord(roots.record)
        var installed: [String] = []
        for source in sources {
            guard let manifest = try? ExtensionManifest.load(directory: source),
                let bundled = version(in: source)
            else { continue }
            let destination = roots.extensions.appendingPathComponent(
                ExtensionCatalog.safeName(manifest.name), isDirectory: true)
            let present = fm.fileExists(atPath: destination.appendingPathComponent("package.json").path)
            guard
                BundledExtensionPolicy.shouldInstall(
                    bundled: bundled, installed: present ? version(in: destination) ?? "0" : nil,
                    lastInstalled: record[manifest.name])
            else { continue }
            guard (try? ExtensionCatalog.install(from: source, in: roots.extensions)) != nil else {
                continue
            }
            record[manifest.name] = bundled
            installed.append(manifest.name)
        }
        if !installed.isEmpty { writeRecord(record, to: roots.record) }
        return installed
    }

    private nonisolated static func version(in directory: URL) -> String? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent("package.json")),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json["version"] as? String
    }

    private nonisolated static func readRecord(_ url: URL) -> [String: String] {
        (try? Data(contentsOf: url))
            .flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
    }

    private nonisolated static func writeRecord(_ record: [String: String], to url: URL) {
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(record) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
