import SwiftUI

extension WidgetCoordinator {
    func orcaPage(units: Int) -> WidgetPage {
        let page = OrcaWidgetPage(orca.content, units: units)
        let pictures = orca.pictures
        let open = PopoverMenuItem(title: "Open Orca", systemImage: "arrow.up.right") { [weak self] in
            self?.openOrca()
        }
        let items = page.rows.map { row in
            PopoverMenuItem(title: row.title, systemImage: "arrow.up.right") { [weak self] in
                self?.openOrca(row.destination)
            }
        }
        return WidgetPage(actions: [open], items: items.map { [$0] }, focusIDs: page.rows.map(\.botID),
                          focusedItemID: focusedItemID, loadingLabel: page.loading ? page.status : nil) { _ in
            if !page.status.isEmpty {
                return AnyView(WidgetStatus(text: page.status))
            }
            return AnyView(OrcaBotStrip(rows: page.rows, pictures: pictures) { items[$0].action() })
        }
    }

    private func openOrca(_ bot: URL? = nil) {
        core.paletteCoordinator.hidePalette(restoreFocus: false)
        Task { [weak self] in
            do {
                if let bot {
                    _ = try await NSWorkspace.shared.open(bot, configuration: .init())
                } else {
                    try await OrcaWidgetCLI().focus()
                }
            } catch {
                self?.core.showMessage("Couldn’t open Orca", tone: .danger)
            }
        }
    }
}
