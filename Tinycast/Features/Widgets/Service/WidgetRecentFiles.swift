import Foundation
import CoreServices
import os

@MainActor @Observable
final class WidgetRecentFiles {
    private(set) var files: [WidgetRecentFile] = []
    private(set) var downloadsDenied = false
    private(set) var searchFailed = false
    private(set) var loading = false

    func load(includeDownloads: Bool) async {
        loading = true
        if !includeDownloads { files = [] }
        let result = await Task.detached(priority: .utility) {
            let directory = URL.downloadsDirectory
            var files: [WidgetRecentFile] = []
            var denied = false
            if includeDownloads {
                do {
                    let keys: Set<URLResourceKey> = [.addedToDirectoryDateKey, .isRegularFileKey]
                    let downloads = try FileManager.default.contentsOfDirectory(
                        at: directory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)
                    for url in downloads {
                        guard !url.hasDirectoryPath else { continue }
                        let values = try url.resourceValues(forKeys: keys)
                        if values.isRegularFile == true, let date = values.addedToDirectoryDate {
                            files.append(.init(url: url, date: date))
                        }
                    }
                } catch {
                    Logger().error("Downloads listing: \(error.localizedDescription, privacy: .private)")
                    denied = true
                }
            }
            let opened = Self.openedFiles(excludingDownloads: !includeDownloads || denied)
            if let opened { files.append(contentsOf: opened) }
            return (WidgetRecentFile.newest(files), denied, opened == nil)
        }.value
        guard !Task.isCancelled else { return }
        (files, downloadsDenied, searchFailed) = result
        loading = false
    }

    nonisolated private static func openedFiles(excludingDownloads: Bool) -> [WidgetRecentFile]? {
        let predicate = "kMDItemLastUsedDate >= $time.today(-30) && kMDItemContentTypeTree == 'public.content'"
        guard let query = MDQueryCreate(nil, predicate as CFString, nil, [kMDItemLastUsedDate] as CFArray)
        else { return nil }
        MDQuerySetSearchScope(query, [kMDQueryScopeHome] as CFArray, 0)
        guard MDQueryExecute(query, CFOptionFlags(kMDQuerySynchronous.rawValue)) else { return nil }
        let library = URL.libraryDirectory.path + "/"
        let downloads = URL.downloadsDirectory.path + "/"
        var recent: [WidgetRecentFile] = []
        for index in (0..<MDQueryGetResultCount(query)).reversed() {
            guard let pointer = MDQueryGetResultAtIndex(query, index) else { continue }
            let item = Unmanaged<MDItem>.fromOpaque(pointer).takeUnretainedValue()
            guard let path = MDItemCopyAttribute(item, kMDItemPath) as? String, !path.hasPrefix(library),
                !(excludingDownloads && path.hasPrefix(downloads)),
                let date = MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
            else { continue }
            recent.append(.init(url: URL(filePath: path, directoryHint: .notDirectory), date: date))
            if recent.count == 24 { break }
        }
        return recent
    }
}
