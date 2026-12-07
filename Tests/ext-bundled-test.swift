import Foundation

/// The extensions shipped inside the app: when a copy goes onto disk, and when it is left alone.
@main
struct BundledExtensionTests {
    nonisolated(unsafe) static var failures = 0

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        if condition() {
            print("PASS  \(message)")
        } else {
            failures += 1
            print("FAIL: \(message)")
        }
    }

    static func main() {
        policy()
        installsAndUpdates()
        respectsRemoval()
        keepsNewerInstall()
        print(failures == 0 ? "\nALL PASSED" : "\n\(failures) FAILED")
        exit(failures == 0 ? 0 : 1)
    }

    static func policy() {
        print("\n# policy")
        let p = BundledExtensionPolicy.self
        expect(p.shouldInstall(bundled: "1.2.1", installed: nil, lastInstalled: nil), "first launch installs")
        expect(
            p.shouldInstall(bundled: "1.2.1", installed: "1.2.0", lastInstalled: nil), "older install updates"
        )
        expect(
            !p.shouldInstall(bundled: "1.2.1", installed: "1.2.1", lastInstalled: "1.2.1"), "current stays")
        expect(!p.shouldInstall(bundled: "1.2.1", installed: "1.3.0", lastInstalled: nil), "newer stays")
        expect(
            !p.shouldInstall(bundled: "1.2.1", installed: nil, lastInstalled: "1.2.1"),
            "removed stays removed")
        expect(
            p.shouldInstall(bundled: "1.3.0", installed: nil, lastInstalled: "1.2.1"), "newer ship restores")
        expect(p.isNewer("1.2.10", than: "1.2.9"), "numeric comparison")
    }

    static func makeRoots() -> (BundledExtensionInstaller.Roots, URL) {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("ext-bundled-test-\(UUID().uuidString)", isDirectory: true)
        let roots = BundledExtensionInstaller.Roots(
            bundled: base.appendingPathComponent("bundled", isDirectory: true),
            extensions: base.appendingPathComponent("extensions", isDirectory: true),
            record: base.appendingPathComponent("bundled-extensions.json"))
        return (roots, base)
    }

    static func writeExtension(in parent: URL, version: String) {
        let directory = parent.appendingPathComponent("demo", isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(
            at: directory.appendingPathComponent("assets"), withIntermediateDirectories: true)
        let manifest = """
            {"name":"demo","title":"Demo","version":"\(version)","platforms":["macOS"],
             "commands":[{"name":"run","title":"Run","mode":"view"}]}
            """
        try? manifest.write(
            to: directory.appendingPathComponent("package.json"), atomically: true, encoding: .utf8)
        try? "module.exports = {}".write(
            to: directory.appendingPathComponent("run.js"), atomically: true, encoding: .utf8)
        try? "helper".write(
            to: directory.appendingPathComponent("assets/helper.txt"), atomically: true, encoding: .utf8)
    }

    static func installedVersion(_ roots: BundledExtensionInstaller.Roots) -> String? {
        let url = roots.extensions.appendingPathComponent("demo/package.json")
        guard let data = try? Data(contentsOf: url),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json["version"] as? String
    }

    static func installsAndUpdates() {
        print("\n# installs and updates")
        let (roots, base) = makeRoots()
        defer { try? FileManager.default.removeItem(at: base) }
        writeExtension(in: roots.bundled, version: "1.0.0")
        expect(BundledExtensionInstaller.installPending(in: roots) == ["demo"], "installs on first scan")
        expect(installedVersion(roots) == "1.0.0", "copied the manifest")
        expect(
            FileManager.default.fileExists(
                atPath: roots.extensions.appendingPathComponent("demo/assets/helper.txt").path),
            "copied the assets")
        expect(BundledExtensionInstaller.installPending(in: roots).isEmpty, "second scan does nothing")
        writeExtension(in: roots.bundled, version: "1.1.0")
        expect(BundledExtensionInstaller.installPending(in: roots) == ["demo"], "app update replaces it")
        expect(installedVersion(roots) == "1.1.0", "replaced with the new version")
    }

    static func respectsRemoval() {
        print("\n# respects removal")
        let (roots, base) = makeRoots()
        defer { try? FileManager.default.removeItem(at: base) }
        writeExtension(in: roots.bundled, version: "1.0.0")
        BundledExtensionInstaller.installPending(in: roots)
        try? FileManager.default.removeItem(at: roots.extensions.appendingPathComponent("demo"))
        expect(BundledExtensionInstaller.installPending(in: roots).isEmpty, "a removed copy is not put back")
        writeExtension(in: roots.bundled, version: "1.0.1")
        expect(BundledExtensionInstaller.installPending(in: roots) == ["demo"], "a newer ship restores it")
    }

    static func keepsNewerInstall() {
        print("\n# keeps a newer install")
        let (roots, base) = makeRoots()
        defer { try? FileManager.default.removeItem(at: base) }
        writeExtension(in: roots.extensions, version: "2.0.0")
        writeExtension(in: roots.bundled, version: "1.0.0")
        expect(BundledExtensionInstaller.installPending(in: roots).isEmpty, "leaves a newer copy alone")
        expect(installedVersion(roots) == "2.0.0", "the newer copy survives")
    }
}
