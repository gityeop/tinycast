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
    @GestureState private var resize: Resize?
    @Namespace private var rowSpace

    private struct Resize {
        let id: String
        let drag: WidgetLayout.Drag
    }

    static func height(_ metrics: InterfaceMetrics) -> CGFloat { metrics.scaled(112) }

    private var saved: WidgetLayout { editing ? widgets.layout : widgets.available }
    private var row: WidgetLayout { resize?.drag.snap ?? saved }
    private var resizable: Bool { row.hasAdjustableWidths && row.ids == widgets.layout.ids }

    var body: some View {
        let layout = row
        let slots = layout.slots
        GeometryReader { proxy in
            let gap = metrics.spacing.md
            let width = proxy.size.width
            let widths = resize?.drag.widths ?? layout.cardWidths(in: width, gap: gap)
            HStack(spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    if index > 0 {
                        separator(index: index, gap: gap, width: width)
                    }
                    card(slot, index: index)
                        .frame(width: widths[index], height: proxy.size.height)
                        .overlay(alignment: .bottomTrailing) {
                            if resizable { grip(slot.id, width: width) }
                        }
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                        .onHover { over in
                            if over { hovered = slot.id } else if hovered == slot.id { hovered = nil }
                        }
                }
            }
            .frame(width: proxy.size.width)
            .coordinateSpace(name: rowSpace)
            .animation(reduceMotion ? nil : .spring(duration: resize == nil ? 0.27 : 0.13, bounce: 0.04),
                       value: widths)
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

    private func drag(_ id: String, width: CGFloat, sign: CGFloat = 1) -> some Gesture {
        let original = saved
        let gap = metrics.spacing.md
        let unit = (width - CGFloat(original.slots.count - 1) * gap) / 12
        return DragGesture(minimumDistance: 3, coordinateSpace: .named(rowSpace))
            .updating($resize) { value, state, _ in
                let delta = sign * value.translation.width / unit
                state = Resize(id: id, drag: original.drag(id, by: delta, width: width, gap: gap))
            }
            .onEnded { value in
                let delta = sign * value.translation.width / unit
                widgets.applyWidths(original.drag(id, by: delta, width: width, gap: gap).snap)
                select(id)
            }
    }

    private func isHovered(_ id: String) -> Bool {
        resize == nil && hovered == id
    }

    private func grip(_ id: String, width: CGFloat) -> some View {
        let dragging = resize?.id == id
        let side = metrics.scaled(13)
        return Color.clear
            .frame(width: metrics.scaled(28), height: metrics.scaled(28))
            .overlay(alignment: .center) {
                if dragging || isHovered(id) { corner(side: side, dragging: dragging).allowsHitTesting(false) }
            }
            .contentShape(Rectangle())
            .background(WidgetResizeCursor())
            .highPriorityGesture(drag(id, width: width))
            .help("Drag left to narrow or right to widen")
            .accessibilityLabel("Resize card")
            .accessibilityAdjustableAction { widgets.resize(id, by: $0 == .increment ? 1 : -1) }
    }

    private func corner(side: CGFloat, dragging: Bool) -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: side))
            path.addQuadCurve(to: CGPoint(x: side, y: 0), control: CGPoint(x: side, y: side))
        }
        .stroke(style: StrokeStyle(lineWidth: metrics.scaled(3), lineCap: .round))
        .frame(width: side, height: side)
        .foregroundStyle(dragging ? Color.accentColor : Theme.Colors.textPrimary)
        .padding(metrics.spacing.xs)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: metrics.radius.card))
    }

    @ViewBuilder
    private func separator(index: Int, gap: CGFloat, width: CGFloat) -> some View {
        if resizable {
            let fromRight = row.slots.count == 3 && index == 2
            let id = row.ids[fromRight ? index : index - 1]
            Capsule().fill(.secondary.opacity(editing ? 0.5 : 0.15)).frame(width: 2, height: 24)
                .frame(width: gap, height: 64).contentShape(Rectangle())
                .help("Drag to resize")
                .background(WidgetResizeCursor())
                .gesture(drag(id, width: width, sign: fromRight ? -1 : 1))
        } else { Color.clear.frame(width: gap) }
    }

    private func card(_ slot: WidgetLayout.Slot, index: Int) -> some View {
        let page = widgets.page(slot)
        let option = widgets.options.first { $0.id == slot.id }
        let turn = widgets.turns[slot.id]
        let position = min((turn?.to ?? 0) + 1, page.pages)
        let content = WidgetCard(
            title: option?.title ?? "Unavailable",
            selected: slot.id == highlight || resize?.id == slot.id, hovered: isHovered(slot.id),
            pages: page.pages, turn: turn, narrow: slot.units == 2
        ) { previous in
            if option?.enabled == true {
                let visible = previous.map { widgets.page(slot, at: $0) } ?? page
                visible.render(hints(slot, index: index))
                    .id(slot.units)
                    .transition(.opacity)
            } else {
                WidgetStatus(text: "Unavailable")
            }
        }

        return interactive(content, slot: slot, index: index, title: option?.title, page: page)
            .overlay {
                if page.pages > 1 {
                    WidgetPager(position: position, pages: page.pages) { step in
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

private struct WidgetResizeCursor: NSViewRepresentable {
    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ view: Region, context: Context) {}

    final class Region: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            (window as? PalettePanel)?.horizontalResizeRegions.remove(self)
            super.viewWillMove(toWindow: newWindow)
            (newWindow as? PalettePanel)?.horizontalResizeRegions.add(self)
        }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .columnResize)
        }
    }
}
