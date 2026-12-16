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
        let translation: CGFloat
    }

    static func height(_ metrics: InterfaceMetrics) -> CGFloat {
        WidgetCardGeometry(metrics: metrics).height + 2 * metrics.spacing.md
    }

    private var row: WidgetLayout { editing ? widgets.layout : widgets.available }
    private var resizable: Bool { row.hasAdjustableWidths && row.ids == widgets.layout.ids }

    var body: some View {
        let layout = row
        let slots = layout.slots
        GeometryReader { proxy in
            let gap = metrics.spacing.md
            let width = proxy.size.width
            let original = layout.cardWidths(in: width, gap: gap)
            let drag = resize?.edge.layout == layout ? resize : nil
            let widths = drag.map { $0.edge.widths(from: original, translation: $0.translation) } ?? original
            HStack(spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    let edge = resizable ? layout.edge(after: index, width: width, gap: gap) : nil
                    card(slot, index: index, edge: edge, original: original[index], width: widths[index])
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
        }
        .frame(maxWidth: .infinity)
        .frame(height: WidgetCardGeometry(metrics: metrics).height)
        .environment(\.orcaMotionEnabled, active)
        .padding(.vertical, metrics.spacing.md)
        .onChange(of: active, initial: true) { _, value in update(value) }
        .onChange(of: widgets.extensions) { update(active) }
        .onChange(of: widgets.layout.records) { update(active) }
        .onChange(of: widgets.orcaStyle) { update(active) }
        .onDisappear {
            if resize != nil { endResize() }
            update(false)
        }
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

    private func handle(_ edge: WidgetLayout.Edge) -> some View {
        WidgetResizeHandle { translation, released in
            if released {
                endResize()
                if edge.layout == row { widgets.applyWidths(edge.released(at: translation)) }
            } else {
                widgets.resizing = true
                resize = Resize(edge: edge, translation: translation)
            }
        }
        .help("Drag to resize")
    }

    private func endResize() {
        resize = nil
        widgets.resizing = false
    }

    private func card(_ slot: WidgetLayout.Slot, index: Int, edge: WidgetLayout.Edge?,
                      original: CGFloat, width: CGFloat) -> some View {
        let over = resize == nil && hovered == slot.id
        let grip: Color? = edge == nil ? nil : resize?.edge.index == index ? .accentColor : over ? Theme.Colors.textPrimary : nil
        let page = widgets.page(slot)
        let option = widgets.options.first { $0.id == slot.id }
        let turn = widgets.turns[slot.id]
        let position = min((turn?.to ?? 0) + 1, page.pages)
        let content = WidgetCard(
            title: option?.title ?? "Unavailable",
            selected: slot.id == highlight, hovered: over,
            pages: page.pages, turn: turn, narrow: slot.units == 2, grip: grip,
            contentWidth: resize == nil ? nil : original, liveWidth: width
        ) { previous in
            if option?.enabled == true {
                let visible = previous.map { widgets.page(slot, at: $0) } ?? page
                visible.render(hints(slot, index: index))
                    .environment(\.widgetItemIndex, !editing && slot.id == highlight
                                 ? visible.focusIndex(widgets.focusedItemID) : nil)
                    .id(slot.units)
                    .transition(.opacity)
            } else {
                WidgetStatus(text: "Unavailable")
            }
        }

        return interactive(content, slot: slot, index: index, title: option?.title, page: page)
            .overlay {
                if page.pages > 1 {
                    let style = OrcaWidget(rawValue: slot.id) == nil ? nil : widgets.orcaStyle
                    WidgetPager(position: position, pages: page.pages, orcaStyle: style) { step in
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
                .onTapGesture { page.menu.first?.action() }
                .onRightClick { actions(slot.id) }
                .draggable(slot.id) { Text(title ?? "Card").padding() }
                .dropDestination(for: String.self) { ids, _ in drop(ids, onto: slot.id) }
        }
    }

    private func drop(_ ids: [String], onto target: String) {
        guard resize == nil, let id = ids.first, let index = widgets.layout.ids.firstIndex(of: target) else { return }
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
