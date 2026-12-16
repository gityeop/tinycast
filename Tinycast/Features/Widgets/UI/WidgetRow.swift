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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered: String?
    @State private var resize: Resize?

    private struct Resize {
        let edge: WidgetLayout.Edge
        let preview: WidgetLayout
    }

    static func extraHeight(_ metrics: InterfaceMetrics, rows: Int) -> CGFloat {
        CGFloat(max(0, rows - 1)) * (WidgetCardGeometry(metrics: metrics).height + metrics.spacing.md)
    }

    static func height(_ metrics: InterfaceMetrics, rows: Int) -> CGFloat {
        WidgetCardGeometry(metrics: metrics).height + 2 * metrics.spacing.md + extraHeight(metrics, rows: rows)
    }

    private var grid: WidgetGrid { editing ? widgets.layout : widgets.available }

    var body: some View {
        let layout = grid
        let rows = layout.rows
        let ids = layout.ids
        VStack(spacing: metrics.spacing.md) {
            ForEach(rows.indices, id: \.self) { index in
                if rows[index].slots.isEmpty {
                    WidgetCardGeometry(metrics: metrics).shape
                        .strokeBorder(.secondary, style: StrokeStyle(dash: [4]))
                        .overlay { Image(systemName: "plus").foregroundStyle(.secondary) }
                        .frame(height: WidgetCardGeometry(metrics: metrics).height)
                        .contentShape(Rectangle())
                        .dropDestination(for: String.self) { ids, _ in drop(ids, in: index) }
                } else {
                    line(rows[index])
                }
            }
        }
        .environment(\.orcaMotionEnabled, active)
        .padding(.vertical, metrics.spacing.md)
        .onChange(of: active, initial: true) { _, value in update(value) }
        .onChange(of: widgets.extensions) { update(active) }
        .onChange(of: widgets.layout.records) {
            if resize != nil { endResize() }
            update(active)
        }
        .onDisappear {
            if resize != nil { endResize() }
            update(false)
        }
        .task(id: active && ids.contains("notes") && settings.notesEnabled) {
            if active && ids.contains("notes") { await widgets.loadNotes() }
        }
        .task(id: active && ids.contains("system")) {
            if active && ids.contains("system") { await widgets.systemMonitor.observe() }
        }
        .task(id: active && ids.contains("usage") ? widgets.planReader.refreshID : nil) {
            if active && ids.contains("usage") { await widgets.observePlans() }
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

    private func line(_ row: WidgetLayout) -> some View {
        GeometryReader { proxy in
            let gap = metrics.spacing.md
            let width = proxy.size.width
            let drag = resize?.edge.layout == row ? resize : nil
            let layout = drag?.preview ?? row
            let slots = layout.slots
            let widths = layout.cardWidths(in: width, gap: gap)
            let resizable = row.hasAdjustableWidths && widgets.layout.rows.contains(row)
            HStack(spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    let edge = resizable ? row.edge(after: index, width: width, gap: gap) : nil
                    card(slot, row: row, index: index, edge: edge, width: widths[index])
                        .frame(width: widths[index], height: proxy.size.height)
                        .allowsHitTesting(drag == nil)
                        .overlay(alignment: .bottomTrailing) {
                            if let edge {
                                handle(edge)
                                    .frame(width: metrics.scaled(28), height: metrics.scaled(28))
                                    .accessibilityLabel("Resize card")
                                    .accessibilityAdjustableAction { direction in
                                        widgets.resize(slot.id, by: direction == .increment ? 1 : -1)
                                    }
                            }
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        .onHover { over in
                            if over { hovered = slot.id } else if hovered == slot.id { hovered = nil }
                        }
                    if let edge {
                        Capsule().fill(.secondary.opacity(editing ? 0.5 : 0.15)).frame(width: 2, height: 24)
                            .frame(width: gap, height: 64)
                            .overlay { handle(edge) }
                    } else if index + 1 < slots.count {
                        Color.clear.frame(width: gap)
                    }
                }
            }
            .frame(width: proxy.size.width)
            .animation(reduceMotion || drag != nil ? nil : .spring(duration: 0.27, bounce: 0.04), value: widths)
            .transaction {
                if drag != nil {
                    $0.animation = nil
                    $0.disablesAnimations = true
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: WidgetCardGeometry(metrics: metrics).height)
    }

    private var recentFilesKey: String {
        guard active, grid.ids.contains("recent") else { return "" }
        return "\(widgets.fileRefresh):\(settings.widgetDownloadsEnabled)"
    }

    private var weatherKey: String {
        guard active, grid.ids.contains("weather") else { return "" }
        return "\(settings.weatherCity):\(settings.weatherFahrenheit)"
    }

    private func update(_ visible: Bool) {
        widgets.updateSessions(surface: editing ? "settings" : "launcher", visible: visible)
    }

    private func handle(_ edge: WidgetLayout.Edge) -> some View {
        WidgetResizeHandle { translation, released in
            let preview = edge.snapped(at: translation)
            if released {
                endResize()
                guard let index = widgets.layout.rows.firstIndex(of: edge.layout) else { return }
                var next = widgets.layout
                next.rows[index] = preview
                widgets.applyWidths(next)
            } else if preview != resize?.preview {
                widgets.resizing = true
                resize = Resize(edge: edge, preview: preview)
            }
        }
        .help("Drag to resize")
    }

    private func endResize() {
        resize = nil
        widgets.resizing = false
    }

    private func card(_ slot: WidgetLayout.Slot, row: WidgetLayout, index: Int,
                      edge: WidgetLayout.Edge?, width: CGFloat) -> some View {
        let over = resize == nil && hovered == slot.id
        let dragging = resize?.edge.layout == row && resize?.edge.index == index
        let grip: Color? = edge == nil ? nil : dragging ? .accentColor : over ? Theme.Colors.textPrimary : nil
        let current = widgets.page(slot)
        let option = widgets.options.first { $0.id == slot.id }
        let saved = widgets.turns[slot.id]
        let reset = (saved?.to ?? 0) >= current.pages
        let turn = reset ? nil : saved
        let page = reset ? widgets.page(slot, at: 0) : current
        let position = (turn?.to ?? 0) + 1
        let content = WidgetCard(
            title: option?.title ?? "Unavailable",
            selected: slot.id == highlight, hovered: over,
            pages: page.pages, turn: turn, narrow: slot.units == 2, grip: grip,
            liveWidth: width
        ) { previous in
            if option?.enabled == true {
                let visible = previous.map { widgets.page(slot, at: $0) } ?? page
                visible.render(hints(slot))
                    .environment(\.widgetItemIndex, !editing && slot.id == highlight ? visible.focusIndex : nil)
                    .id(slot.units)
                    .transition(.opacity)
            } else {
                WidgetStatus(text: "Unavailable")
            }
        }

        return interactive(content, slot: slot, row: row, index: index, title: option?.title, page: page)
            .overlay {
                if page.pages > 1 {
                    WidgetPager(position: position, pages: page.pages) { step in
                        widgets.changePage(slot.id, delta: step, total: page.pages)
                    }
                }
            }
    }

    @ViewBuilder
    private func interactive(_ content: some View, slot: WidgetLayout.Slot, row: WidgetLayout,
                             index: Int, title: String?, page: WidgetPage) -> some View {
        if editing {
            content.allowsHitTesting(false).overlay {
                Color.clear.contentShape(WidgetCardGeometry(metrics: metrics).shape)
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
                .onTapGesture {
                    if page.focusIDs.isEmpty { page.menu.first?.action() }
                }
                .onRightClick { actions(slot.id) }
                .draggable(slot.id) { Text(title ?? "Card").padding() }
                .dropDestination(for: String.self) { ids, _ in drop(ids, onto: slot.id) }
        }
    }

    private func drop(_ ids: [String], onto target: String? = nil, in emptyRow: Int? = nil) {
        guard resize == nil, let id = ids.first,
              let row = target.flatMap({ widgets.layout.row(of: $0) }) ?? emptyRow else { return }
        if !widgets.layout.ids.contains(id) {
            guard editing, widgets.options.contains(where: { $0.id == id && $0.enabled }),
                  widgets.layout.rows[row].slots.count < 4 else { return }
        }
        widgets.drop(id, in: row, onto: target)
        select(id)
    }

    private func hints(_ slot: WidgetLayout.Slot) -> Int? {
        guard commandHeld else { return nil }
        if optionHeld {
            return grid.slots.prefix { $0.id != slot.id }.reduce(0) { $0 + widgets.page($1).items.count }
        }
        return slot.id == highlight ? 0 : nil
    }
}

private struct WidgetResizeHandle: NSViewRepresentable {
    let change: (CGFloat, Bool) -> Void

    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ view: Region, context: Context) { view.change = change }

    final class Region: NSView {
        var change: ((CGFloat, Bool) -> Void)?
        private var start: CGFloat?
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            start = event.locationInWindow.x
            change?(0, false)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let start else { return }
            change?(event.locationInWindow.x - start, false)
        }

        override func mouseUp(with event: NSEvent) {
            guard let start else { return }
            self.start = nil
            change?(event.locationInWindow.x - start, true)
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            (window as? PalettePanel)?.horizontalResizeRegions.remove(self)
            super.viewWillMove(toWindow: newWindow)
            (newWindow as? PalettePanel)?.horizontalResizeRegions.add(self)
        }

        override func resetCursorRects() {
            guard let window, !(window is PalettePanel),
                let rect = WidgetResizeGeometry.cursorRect(bounds: bounds, visible: visibleRect) else { return }
            addCursorRect(rect, cursor: .columnResize)
        }
    }
}
