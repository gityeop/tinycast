import Foundation

struct WidgetRecentFile: Sendable, Equatable {
    let url: URL
    let date: Date

    static func newest(_ files: [Self]) -> [Self] {
        var seen = Set<URL>()
        var visible: [Self] = []
        for item in files.sorted(by: { $0.date > $1.date }) {
            let url = item.url.standardizedFileURL
            guard !url.hasDirectoryPath, !["download", "crdownload", "part"].contains(url.pathExtension),
                !url.pathComponents.contains(where: { $0.hasPrefix(".") }), seen.insert(url).inserted
            else { continue }
            visible.append(item)
            if visible.count == 12 { break }
        }
        return visible
    }
}
