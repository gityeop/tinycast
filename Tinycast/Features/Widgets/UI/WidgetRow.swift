import SwiftUI

struct WidgetRow: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppSettings.self) private var settings
    @Environment(\.metrics) private var metrics
    var editing = false
    var active = true
    var commandHeld = false
    var optionHeld = false
    var highlight: String?
    var select: (String) -> Void = { _ in }
    var actions: (String) -> Void = { _ in }
    @State private var hovered: String?
    @GestureState private var resize: Resize?
    @Namespace private var rowSpace

    private struct Resize {
        let id: String
        let preview: WidgetLayout
    }

    static func height(_ metrics: InterfaceMetrics) -> CGFloat { metrics.scaled(112) }

    private var saved: WidgetLayout { editing ? widgets.layout : widgets.available }
    private var row: WidgetLayout { resize?.preview ?? saved }
    private var resizable: Bool { row.hasAdjustableWidths && row.ids == widgets.layout.ids }

    var body: some View {
        let layout = row
        let slots = layout.slots
        GeometryReader { proxy in
            let gap = metrics.spacing.md
            let widths = layout.cardWidths(in: proxy.size.width, gap: gap)
            HStack(spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    let unit = widths[index] / CGFloat(slot.units)
                    if index > 0 {
                        separator(index: index, gap: gap, unit: unit)
                    }
                    card(slot, index: index)
                        .frame(width: widths[index], height: proxy.size.height)
                        .overlay(alignment: .bottomTrailing) {
                            if resizable { grip(slot.id, unit: unit) }
                        }
                        .onHover { over in
                            if over { hovered = slot.id } else if hovered == slot.id { hovered = nil }
                        }
                }
            }
            .frame(width: proxy.size.width)
            .coordinateSpace(name: rowSpace)
            .transaction { transaction in
                // A wider page can absorb the next one without a page turn.
                if resize != nil { transaction.disablesAnimations = true }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height(metrics) - 2 * metrics.spacing.md)
        .padding(.vertical, metrics.spacing.md)
        .onChange(of: active, initial: true) { _, value in update(value) }
        .onChange(of: widgets.extensions) { update(active) }
        .onChange(of: widgets.layout.ids) { update(active) }
        .onDisappear { update(false) }
        .task(id: active && row.ids.contains("notes") && settings.notesEnabled) {
            if active && row.ids.contains("notes") { await widgets.loadNotes() }
        }
        .task(id: active && row.ids.contains("system")) {
            if active && row.ids.contains("system") { await widgets.systemMonitor.observe() }
        }
        .task(id: active && row.ids.contains("usage") ? widgets.planReader.refreshID : nil) {
            if active && row.ids.contains("usage") { await widgets.observePlans() }
        }
        .task(id: recentFilesKey) {
            guard !recentFilesKey.isEmpty else { return }
            await widgets.recentFiles.load(includeDownloads: settings.widgetDownloadsEnabled)
        }
        .task(id: weatherKey) {
            guard !weatherKey.isEmpty else { return }
            repeat {
                await widgets.weather.load(city: settings.weatherCity, fahrenheit: settings.weatherFahrenheit)
                do { try await Task.sleep(for: .seconds(900)) } catch { return }
            } while !Task.isCancelled
        }
    }

    private var recentFilesKey: String {
        guard active, row.ids.contains("recent") else { return "" }
        return "\(widgets.fileRefresh):\(settings.widgetDownloadsEnabled)"
    }

    private var weatherKey: String {
        guard active, row.ids.contains("weather") else { return "" }
        return "\(settings.weatherCity):\(settings.weatherFahrenheit)"
    }

    private func update(_ visible: Bool) {
        widgets.updateSessions(surface: editing ? "settings" : "launcher", visible: visible)
    }

    private func drag(_ id: String, unit: CGFloat, sign: CGFloat = 1) -> some Gesture {
        let original = saved
        return DragGesture(minimumDistance: 3, coordinateSpace: .named(rowSpace))
            .updating($resize) { value, state, _ in
                let preview = original.dragging(id, by: sign * value.translation.width / unit)
                state = Resize(id: id, preview: preview)
            }
            .onEnded { value in
                let final = original.dragging(id, by: sign * value.translation.width / unit)
                if final != original {
                    widgets.layout = final
                    widgets.pages = [:]
                }
                select(id)
            }
    }

    private func isHovered(_ id: String) -> Bool {
        resize == nil && hovered == id
    }

    private func grip(_ id: String, unit: CGFloat) -> some View {
        let dragging = resize?.id == id
        return Image(systemName: "chevron.right")
            .font(.system(size: metrics.scaled(13), weight: .heavy))
            .rotationEffect(.degrees(45))
            .foregroundStyle(dragging ? Color.accentColor : Theme.Colors.menuSymbol)
            .frame(width: metrics.scaled(26), height: metrics.scaled(26))
            .contentShape(Rectangle())
            .opacity(dragging || isHovered(id) ? 1 : 0)
            .highPriorityGesture(drag(id, unit: unit))
            .help("Drag left to narrow or right to widen")
            .accessibilityLabel("Resize card")
            .accessibilityAdjustableAction { widgets.resize(id, by: $0 == .increment ? 1 : -1) }
    }

    @ViewBuilder
    private func separator(index: Int, gap: CGFloat, unit: CGFloat) -> some View {
        if resizable {
            let first = index == 1
            let id = first ? row.ids[0] : row.ids[index]
            Capsule().fill(.secondary.opacity(editing ? 0.5 : 0.15)).frame(width: 2, height: 24)
                .frame(width: gap, height: 64).contentShape(Rectangle())
                .help("Drag to resize")
                .gesture(drag(id, unit: unit, sign: first ? 1 : -1))
        } else { Color.clear.frame(width: gap) }
    }

    private func card(_ slot: WidgetLayout.Slot, index: Int) -> some View {
        let page = widgets.page(slot)
        let option = widgets.options.first { $0.id == slot.id }
        let position = min(widgets.pages[slot.id, default: 0] + 1, page.pages)
        let content = WidgetCard(
            title: option?.title ?? "Unavailable",
            selected: slot.id == highlight || resize?.id == slot.id, hovered: isHovered(slot.id),
            position: position, pages: page.pages, direction: widgets.pageDirection[slot.id, default: 1]
        ) {
            if option?.enabled == true {
                page.render(hints(slot, index: index))
            } else {
                WidgetStatus(text: "Unavailable")
            }
        }

        return interactive(content, slot: slot, index: index, title: option?.title, page: page)
            .overlay {
                if page.pages > 1 {
                    WidgetPager(position: position, pages: page.pages, hovered: isHovered(slot.id),
                                resizable: resizable) { step in
                        widgets.changePage(slot.id, delta: step, total: page.pages)
                    }
                }
            }
    }

    @ViewBuilder
    private func interactive(_ content: some View, slot: WidgetLayout.Slot, index: Int,
                             title: String?, page: WidgetPage) -> some View {
        if editing {
            content.allowsHitTesting(false).overlay {
                Color.clear.contentShape(RoundedRectangle(cornerRadius: metrics.radius.card))
                    .onTapGesture { select(slot.id) }
                    .contextMenu {
                        ForEach([-1, 1], id: \.self) { step in
                            Button(step < 0 ? "Shift Left" : "Shift Right") {
                                widgets.move(slot.id, by: step)
                                select(slot.id)
                            }.disabled(!row.slots.indices.contains(index + step))
                            Button(step < 0 ? "Narrow Card" : "Widen Card") {
                                widgets.resize(slot.id, by: step)
                                select(slot.id)
                            }.disabled(!row.canResize(slot.id, by: step))
                        }
                        Divider()
                        Button("Card Settings…") { widgets.configure(slot.id) }
                        Button("Remove Card") {
                            widgets.toggle(slot.id)
                            if let first = widgets.layout.ids.first { select(first) }
                        }
                    }
                    .draggable(slot.id) { Text(title ?? "Card").padding() }
                    .dropDestination(for: String.self) { ids, _ in drop(ids, onto: slot.id) }
            }
        } else {
            content
                .onTapGesture { page.menu.first?.action() }
                .onRightClick { actions(slot.id) }
                .draggable(slot.id) { Text(title ?? "Card").padding() }
                .dropDestination(for: String.self) { ids, _ in drop(ids, onto: slot.id) }
        }
    }

    private func drop(_ ids: [String], onto target: String) {
        guard let id = ids.first, let index = widgets.layout.ids.firstIndex(of: target) else { return }
        if !row.ids.contains(id) {
            guard editing, widgets.options.contains(where: { $0.id == id && $0.enabled }),
                row.slots.count < 4 else { return }
            widgets.toggle(id)
        }
        guard let from = widgets.layout.ids.firstIndex(of: id) else { return }
        widgets.move(id, by: index - from)
        select(id)
    }

    private func hints(_ slot: WidgetLayout.Slot, index: Int) -> Int? {
        guard commandHeld else { return nil }
        if optionHeld { return row.slots.prefix(index).reduce(0) { $0 + widgets.page($1).items.count } }
        return slot.id == highlight ? 0 : nil
    }
}
