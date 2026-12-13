import SwiftUI

extension WidgetCoordinator {
    func openFilesPrivacy() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")!)
    }

    func recentPage(_ slot: WidgetLayout.Slot, page: Int) -> WidgetPage {
        let files = recentFiles.files
        let count = WidgetPageStyle.rows.pages(units: slot.units, count: files.count)
        let size = WidgetPageStyle.rows.capacity(units: slot.units)
        let visible = files.dropFirst(min(page, count - 1) * size).prefix(size)
        var actions: [PopoverMenuItem] = []
        let items = visible.map { file in
            let url = file.url
            let name = url.lastPathComponent
            actions.append(.init(title: "Reveal in Finder · " + name, systemImage: "folder") {
                self.core.paletteCoordinator.hidePalette()
                NSWorkspace.shared.activateFileViewerSelecting([url])
            })
            actions.append(.init(title: "Copy Path · " + name, systemImage: "doc.on.doc") {
                self.copyWidgetText(url.path)
            })
            return PopoverMenuItem(title: name, systemImage: "doc") {
                self.core.paletteCoordinator.hidePalette()
                if !NSWorkspace.shared.open(url) { self.core.showMessage("Couldn’t open file", tone: .danger) }
            }
        }
        var empty = recentFiles.searchFailed ? "File search unavailable" : "No recent files"
        if recentFiles.downloadsDenied && settings.widgetDownloadsEnabled {
            empty = "Allow Downloads access"
            actions.append(.init(title: "Allow Downloads Access", systemImage: "lock") { self.openFilesPrivacy() })
        } else if !settings.widgetDownloadsEnabled {
            actions.append(.init(title: "Include Downloads…", systemImage: "arrow.down.circle") {
                self.configure(slot.id)
            })
        }
        actions.append(.init(title: "Refresh Files", systemImage: "arrow.clockwise") { self.fileRefresh += 1 })
        return WidgetPage(actions: actions, items: items.map { [$0] }, openFirstItem: true, pages: count) { hints in
            if self.recentFiles.loading && items.isEmpty {
                return AnyView(WidgetStatus(text: "Finding files…", loading: true))
            }
            return AnyView(WidgetItems(items: items, empty: empty, hints: hints))
        }
    }
}
