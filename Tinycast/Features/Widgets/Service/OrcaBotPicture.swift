import AppKit
import ImageIO

struct OrcaBotPicture: Sendable {
    let image: CGImage
    let background: UInt32?

    struct Profile: Decodable, Sendable {
        let id: String
        let avatar: String?
        let avatarColor: String?
    }

    @MainActor static var app: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.stablyai.orca")
    }

    @MainActor static var assets: URL? {
        app?.appending(path: "Contents/Resources/app.asar.unpacked/out/renderer/assets")
    }

    @concurrent static func load(ids: Set<String>, assets: URL?,
                                 folder: URL = URL.homeDirectory.appending(path: ".orca/bots")) async -> [String: Self] {
        let catalog = mascots(in: assets)
        let homes = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil,
                                                                 options: .skipsHiddenFiles)
        var results: [String: Self] = [:]
        for home in homes ?? [] {
            guard !Task.isCancelled,
                  let data = try? Data(contentsOf: home.appending(path: "bot.json")),
                  let profile = try? JSONDecoder().decode(Profile.self, from: data),
                  ids.contains(profile.id), let avatar = profile.avatar else { continue }
            if avatar.hasPrefix("mascot:"), let url = catalog[String(avatar.dropFirst(7))] {
                results[profile.id] = picture(url, color: profile.avatarColor ?? "#b3dbf4")
            } else if avatar.hasPrefix("upload:") {
                results[profile.id] = picture(home.appending(path: "avatar.png"), color: nil)
            }
        }
        return results
    }

    @concurrent static func remote(_ bots: [OrcaWidget.Bots.Bot], profiles: [Profile],
                                   assets: URL?) async -> [String: Self] {
        let catalog = mascots(in: assets)
        var results: [String: Self] = [:]
        for bot in bots {
            let profile = profiles.first { $0.id == bot.id }
            guard let avatar = profile?.avatar ?? bot.avatar, avatar.hasPrefix("mascot:"),
                  let url = catalog[String(avatar.dropFirst(7))] else { continue }
            results[bot.id] = picture(url, color: profile?.avatarColor ?? bot.avatarColor ?? "#b3dbf4")
        }
        return results
    }

    private static func mascots(in assets: URL?) -> [String: URL] {
        guard let assets, let files = try? FileManager.default.contentsOfDirectory(at: assets,
                                                                                   includingPropertiesForKeys: nil)
        else { return [:] }
        var catalog: [String: URL] = [:]
        for file in files where file.pathExtension == "webp" {
            let filename = file.lastPathComponent
            // The primary picture is CODE-hash.webp. Cutouts and rims are separate layers.
            guard let code = filename.split(separator: "-").first, code.wholeMatch(of: /[A-Z][0-9]+/) != nil,
                  !filename.contains("-cut-"), !filename.contains("-rim-") else { continue }
            catalog[String(code)] = file
        }
        return catalog
    }

    private static func picture(_ url: URL, color: String?) -> Self? {
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 128]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return Self(image: image, background: color.flatMap { UInt32($0.dropFirst(), radix: 16) })
    }
}
