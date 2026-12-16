import SwiftUI

struct OrcaWidgetView: View {
    @Environment(\.metrics) private var metrics
    let page: OrcaWidgetPage
    let hints: Int?
    var style = OrcaWidgetStyle.current
    var pictures: [String: OrcaBotPicture] = [:]
    let open: (Int) -> Void
    @State private var hovered: Int?

    var body: some View {
        if !page.status.isEmpty {
            WidgetStatus(text: page.status, loading: page.loading)
        } else if page.showsBots {
            OrcaBotStrip(rows: page.rows, pictures: pictures, open: open)
        } else if style != .current {
            OrcaStudy(page: page, hints: hints, style: style, open: open)
        } else {
            HStack(spacing: metrics.spacing.sm) {
                if !page.counts.isEmpty {
                    summary
                    if !page.rows.isEmpty { Divider().padding(.vertical, metrics.spacing.xs) }
                }
                ForEach(0..<((page.rows.count + 1) / 2), id: \.self) { column in
                    if column > 0 { Divider().padding(.vertical, metrics.spacing.xs) }
                    VStack(spacing: metrics.spacing.xxs) {
                        ForEach(column * 2..<min(column * 2 + 2, page.rows.count), id: \.self) { index in
                            row(index)
                        }
                    }.frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .trailing, spacing: metrics.spacing.sm) {
            ForEach(page.counts, id: \.symbol) { count in
                HStack(spacing: metrics.spacing.xs) {
                    Image(systemName: count.symbol)
                        .frame(width: metrics.scaled(15))
                        .foregroundStyle(count.value > 0 ? Color.accentColor : Theme.Colors.textSecondary)
                    if page.rows.isEmpty {
                        Text(count.label).minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                    }
                    Text(count.value.formatted())
                        .font(metrics.typography.rowTitle.weight(.semibold).monospacedDigit())
                        .frame(minWidth: metrics.scaled(16), alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(count.label) \(count.value)")
                .help(count.label)
            }
        }
        .fixedSize(horizontal: !page.rows.isEmpty, vertical: false)
    }

    private func row(_ index: Int) -> some View {
        let row = page.rows[index]
        return Button { open(index) } label: {
            HStack(spacing: metrics.spacing.xs) {
                if !row.symbol.isEmpty {
                    Image(systemName: row.symbol)
                        .frame(width: metrics.scaled(14))
                        .foregroundStyle(Theme.Colors.menuSymbol)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.title).fontWeight(.semibold).monospacedDigit().minimumScaleFactor(page.compact ? 0.75 : 1)
                    if !row.detail.isEmpty {
                        Text(row.detail).font(metrics.typography.keyCap).foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                if let hints, hints + index < 10 {
                    Text("⌘\((hints + index + 1) % 10)").font(metrics.typography.keyCap).fixedSize()
                }
            }
            .padding(.horizontal, metrics.spacing.xxs)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(hovered == index ? Theme.Colors.controlHover : Color.clear,
                        in: RoundedRectangle(cornerRadius: metrics.radius.menu))
            .contentShape(Rectangle())
        }
        .accessibilityLabel(row.label)
        .help(row.label)
        .onHover { hovered = $0 ? index : nil }
    }
}

extension WidgetCoordinator {
    func orcaPage(_ widget: OrcaWidget, units: Int, page: Int) -> WidgetPage {
        let style = orcaStyle
        var agents: [OrcaWidget.Agent] = []
        if widget == .needsYou, style == .current,
           case .agents(let sessions) = orca.content[.agents] { agents = sessions }
        let view = OrcaWidgetPage(orca.content[widget], units: units, page: page, botIcons: style == .current,
                                  agents: agents, formatTime: Self.orcaTime)
        let pictures = view.showsBots ? orca.pictures : [:]
        let open = PopoverMenuItem(title: "Open Orca", systemImage: "arrow.up.right") { [weak self] in
            self?.openOrca(.main)
        }
        let items = view.rows.map { row in
            PopoverMenuItem(title: row.title, systemImage: "arrow.up.right") { [weak self] in
                self?.openOrca(row.destination, botID: row.botID)
            }
        }
        let focusIDs = view.showsBots ? view.rows.map(\.botID) : []
        return WidgetPage(actions: [open], items: items.map { [$0] }, focusIDs: focusIDs,
                          focusedItemID: focusedItemID, openFirstItem: !items.isEmpty, pages: view.pages) { hints in
            AnyView(OrcaWidgetView(page: view, hints: hints, style: style, pictures: pictures) { items[$0].action() })
        }
    }

    private func openOrca(_ destination: OrcaWidget.Destination, botID: String = "") {
        core.paletteCoordinator.hidePalette(restoreFocus: false)
        Task { [weak self] in
            do {
                try await OrcaWidgetCLI().open(destination, botID: botID)
            } catch {
                self?.core.showMessage("Couldn’t open Orca", tone: .danger)
            }
        }
    }

    private static func orcaTime(_ date: Date) -> String {
        let format = Date.FormatStyle().hour().minute()
        return date.formatted(Calendar.current.isDateInToday(date) ? format : format.month(.abbreviated).day())
    }
}
