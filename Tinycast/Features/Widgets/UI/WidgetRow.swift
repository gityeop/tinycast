import SwiftUI

struct WidgetRow: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(AppSettings.self) private var settings
    @Environment(\.metrics) private var metrics
    var editing = false
    var removal: WidgetRemovalTarget?
    var active = true
    var commandHeld = false
    var optionHeld = false
    var highlight: String?
    var select: (String) -> Void = { _ in }
    var actions: (String) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered: String?
    @State private var resize: WidgetLayout.Edge?
    @State private var move: Move?
    @State private var motion = Motion()
    @Namespace private var gridSpace

    // Only the frame modifier needs every pointer update between layout changes.
    @Observable @MainActor fileprivate final class Motion {
        var point = CGPoint.zero
        var distance: CGFloat = 0
    }

    private struct Move {
        let id: String
        let preview: WidgetGrid
        let anchor: CGPoint
    }

    private struct Placement: Identifiable {
        let row: WidgetLayout
        let index: Int
        let frame: CGRect
        let edge: WidgetLayout.Edge?
        let resizing: WidgetLayout.Edge?
        var slot: WidgetLayout.Slot { row.slots[index] }
        var id: String { slot.id }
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
        let ids = layout.ids
        let saved = widgets.layout
        let visible = Set(ids)
        let source = saved.dragSource(visible: visible)
        let preview = (move?.preview ?? source).projected(visible: visible, dragging: move != nil)
        let options = widgets.options
        GeometryReader { proxy in
            let width = proxy.size.width
            let cards = placements(preview, saved: saved, width: width)
            ZStack(alignment: .topLeading) {
                if editing && preview.rows.isEmpty { emptyRow(0, width: width) }
                ForEach(preview.rows.indices, id: \.self) { index in
                    if preview.rows[index].slots.isEmpty {
                        emptyRow(index, width: width)
                    }
                }
                ForEach(cards) { card in
                    placed(card, in: source, width: width, option: options.first { $0.id == card.id })
                }
            }
            .frame(width: width, height: proxy.size.height, alignment: .topLeading)
        }
        .coordinateSpace(name: gridSpace)
        .frame(height: Self.height(metrics, rows: preview.rows.count) - 2 * metrics.spacing.md)
        .environment(\.orcaMotionEnabled, active)
        .padding(.vertical, metrics.spacing.md)
        .onChange(of: active, initial: true) { _, value in
            if !value && (resize != nil || move != nil) { endDrag() }
            update(value)
        }
        .onChange(of: widgets.extensions) { update(active) }
        .onChange(of: widgets.layout.records) {
            if resize != nil || move != nil { endDrag() }
            update(active)
        }
        .onDisappear {
            if resize != nil || move != nil { endDrag() }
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

    private var cardHeight: CGFloat { WidgetCardGeometry(metrics: metrics).height }

    private var settle: Animation? { reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.08) }

    private func emptyRow(_ index: Int, width: CGFloat) -> some View {
        WidgetCardGeometry(metrics: metrics).shape
            .strokeBorder(.secondary, style: StrokeStyle(dash: [4]))
            .overlay { Image(systemName: "plus").foregroundStyle(.secondary) }
            .frame(width: width, height: cardHeight)
            .contentShape(Rectangle())
            .dropDestination(for: String.self) { ids, _ in drop(ids, in: index) }
            .offset(y: CGFloat(index) * (cardHeight + metrics.spacing.md))
    }

    private func placements(_ grid: WidgetGrid, saved: WidgetGrid, width: CGFloat) -> [Placement] {
        let gap = metrics.spacing.md
        var cards: [Placement] = []
        for (line, row) in grid.rows.enumerated() {
            let drag = resize?.layout == row ? resize : nil
            let widths = row.cardWidths(in: width, gap: gap)
            let resizable = move == nil && row.hasAdjustableWidths && saved.rows.contains(row)
            var x: CGFloat = 0
            for index in row.slots.indices {
                let frame = CGRect(x: x, y: CGFloat(line) * (cardHeight + gap), width: widths[index], height: cardHeight)
                let edge = resizable ? row.edge(after: index, width: width, gap: gap) : nil
                let resizing = drag.flatMap { index >= $0.index ? $0 : nil }
                cards.append(Placement(row: row, index: index, frame: frame, edge: edge, resizing: resizing))
                x += widths[index] + gap
            }
        }
        return cards
    }

    private func placed(_ item: Placement, in layout: WidgetGrid, width: CGFloat, option: WidgetOption?) -> some View {
        let moving = move?.id == item.id ? move : nil
        return card(item, in: layout, width: width, option: option)
            .allowsHitTesting(resize == nil)
            .overlay(alignment: .bottomTrailing) {
                if let edge = item.edge {
                    handle(edge)
                        .frame(width: metrics.scaled(28), height: metrics.scaled(28))
                        .accessibilityLabel("Resize card")
                        .accessibilityAdjustableAction { direction in
                            widgets.resize(item.id, by: direction == .increment ? 1 : -1)
                        }
                }
            }
            .overlay(alignment: .trailing) {
                if let edge = item.edge {
                    Capsule().fill(.secondary.opacity(editing ? 0.5 : 0.15)).frame(width: 2, height: 24)
                        .frame(width: metrics.spacing.md, height: 64)
                        .overlay { handle(edge) }
                        .offset(x: metrics.spacing.md)
                }
            }
            .onHover { over in
                if over { hovered = item.id } else if hovered == item.id { hovered = nil }
            }
            .background {
                if moving != nil {
                    WidgetCardGeometry(metrics: metrics).shape.fill(Color(nsColor: .windowBackgroundColor))
                }
            }
            .shadow(color: .black.opacity(moving == nil ? 0 : 0.2), radius: 6, y: 3)
            .modifier(CardFrame(item: item, motion: motion, anchor: moving?.anchor, gap: metrics.spacing.md,
                                settle: settle))
            .background(alignment: .topLeading) {
                if moving != nil {
                    WidgetCardGeometry(metrics: metrics).shape
                        .fill(Color.accentColor.opacity(0.1))
                        .overlay(WidgetCardGeometry(metrics: metrics).shape.strokeBorder(.tint, style: StrokeStyle(dash: [4])))
                        .offset(x: item.frame.minX, y: item.frame.minY)
                        .allowsHitTesting(false)
                }
            }
            .animation(moving == nil ? settle : nil, value: move?.preview)
            .zIndex(moving == nil ? 0 : 1)
    }

    private struct CardFrame: ViewModifier {
        let item: Placement
        let motion: Motion
        let anchor: CGPoint?
        let gap: CGFloat
        let settle: Animation?

        func body(content: Content) -> some View {
            let rect = frame
            let point = anchor == nil ? CGPoint.zero : motion.point
            content.frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .animation(settle, value: item.frame.width)
                .offset(x: point.x, y: point.y)
        }

        private var frame: CGRect {
            var rect = item.frame
            if let anchor {
                rect.origin.x = -anchor.x * rect.width
                rect.origin.y = -anchor.y * rect.height
            } else if let edge = item.resizing {
                let widths = edge.widths(at: motion.distance)
                rect.origin.x = widths.prefix(item.index).reduce(0, +) + CGFloat(item.index) * gap
                rect.size.width = widths[item.index]
            }
            return rect
        }
    }

    private func reorder(_ item: Placement, in layout: WidgetGrid, width: CGFloat,
                         start: CGPoint, point: CGPoint, removalPoint: CGPoint? = nil, released: Bool) {
        guard resize == nil else { return }
        let frame = item.frame
        let preview = layout.moving(item.id, to: point, width: width, height: cardHeight, gap: metrics.spacing.md,
                                    visible: Set(grid.ids))
        if released {
            withAnimation(settle) {
                endDrag()
                if let removalPoint, removal?.contains(removalPoint) == true {
                    widgets.toggle(item.id)
                    if let first = widgets.layout.ids.first { select(first) }
                } else {
                    if preview != layout { widgets.applyMove(preview) }
                    select(item.id)
                }
            }
        } else {
            if move == nil {
                widgets.draggingCard = true
                if !editing { widgets.launcherMoving = true }
            }
            motion.point = point
            if move?.preview != preview {
                let anchor = move?.anchor ?? CGPoint(x: (start.x - frame.minX) / frame.width,
                                                     y: (start.y - frame.minY) / frame.height)
                move = Move(id: item.id, preview: preview, anchor: anchor)
            }
        }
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
            if released {
                withAnimation(settle) {
                    endDrag()
                    var next = widgets.layout
                    guard let index = next.rows.firstIndex(of: edge.layout) else { return }
                    next.rows[index] = edge.snapped(at: translation)
                    widgets.applyWidths(next)
                }
            } else {
                if resize == nil {
                    widgets.draggingCard = true
                    resize = edge
                }
                motion.distance = translation
            }
        }
        .help("Drag to resize")
    }

    private func endDrag() {
        move = nil
        resize = nil
        if !editing { widgets.launcherMoving = false }
        widgets.draggingCard = false
    }

    private func card(_ item: Placement, in layout: WidgetGrid, width: CGFloat, option: WidgetOption?) -> some View {
        let slot = item.slot
        let over = resize == nil && move == nil && hovered == slot.id
        let dragging = resize.map { $0.layout.slots[$0.index].id == slot.id } == true
        let grip: Color? = item.edge == nil ? nil : dragging ? .accentColor : editing && over ? Theme.Colors.textPrimary : nil
        let current = widgets.page(slot)
        let content = WidgetCard(title: option?.title ?? "Unavailable",
                                 selected: slot.id == (move?.id ?? highlight), hovered: over, grip: grip) {
            if let edge = item.resizing {
                let sizes = Set(edge.stops.map { $0.slots[item.index].units }).sorted()
                WidgetResizeLayers(sizes: sizes) { units in
                    let variant = WidgetLayout.Slot(id: slot.id, units: units)
                    let page = units == slot.units ? current : widgets.page(variant)
                    face(variant, enabled: option?.enabled == true, current: page)
                        .overlay {
                            if page.pages > 1 {
                                WidgetPageDots(position: position(slot, page: page), pages: page.pages)
                                    .frame(height: 2 * WidgetCardGeometry(metrics: metrics).pageInset)
                                    .padding(.bottom, metrics.spacing.xs / 2)
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                            }
                        }
                        .modifier(Blend(edge: edge, index: item.index, units: units, motion: motion))
                }
                .environment(\.orcaMotionEnabled, false)
                .transition(.identity)
            } else {
                face(slot, enabled: option?.enabled == true, current: current)
                    .transition(.identity)
            }
        }
        return interactive(content, item: item, in: layout, width: width, page: current)
            .overlay {
                if current.pages > 1, item.resizing == nil {
                    pager(slot, page: current)
                }
            }
    }

    private struct Blend: ViewModifier {
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        let edge: WidgetLayout.Edge
        let index: Int
        let units: Int
        let motion: Motion

        func body(content: Content) -> some View {
            content.opacity(edge.opacity(of: units, at: index, translation: motion.distance, reduceMotion: reduceMotion))
        }
    }

    private func face(_ slot: WidgetLayout.Slot, enabled: Bool, current: WidgetPage) -> some View {
        let saved = widgets.turns[slot.id]
        let reset = (saved?.to ?? 0) >= current.pages
        let turn = reset ? nil : saved
        let page = reset ? widgets.page(slot, at: 0) : current
        return WidgetCardFace(pages: page.pages, turn: turn, units: slot.units) { previous in
            if enabled {
                let visible = previous.map { widgets.page(slot, at: $0) } ?? page
                visible.render(hints(slot))
                    .environment(\.widgetItemIndex, !editing && slot.id == highlight ? visible.focusIndex : nil)
            } else {
                WidgetStatus(text: "Unavailable")
            }
        }
    }

    private func position(_ slot: WidgetLayout.Slot, page: WidgetPage) -> Int {
        let index = widgets.turns[slot.id]?.to ?? 0
        return index < page.pages ? index + 1 : 1
    }

    private func pager(_ slot: WidgetLayout.Slot, page: WidgetPage) -> some View {
        WidgetPager(position: position(slot, page: page), pages: page.pages) { step in
            widgets.changePage(slot.id, delta: step, total: page.pages)
        }
    }

    @ViewBuilder
    private func interactive(_ content: some View, item: Placement, in layout: WidgetGrid,
                             width: CGFloat, page: WidgetPage) -> some View {
        let slot = item.slot
        if editing {
            content.allowsHitTesting(false).overlay {
                WidgetMoveHandle(select: { select(slot.id) }) { drag, released in
                    let start = CGPoint(x: item.frame.minX + drag.grab.x, y: item.frame.minY + drag.grab.y)
                    let point = CGPoint(x: start.x + drag.translation.width, y: start.y + drag.translation.height)
                    reorder(item, in: layout, width: width, start: start, point: point,
                            removalPoint: drag.windowPoint, released: released)
                }
                .contentShape(WidgetCardGeometry(metrics: metrics).shape)
                .contextMenu {
                    ForEach([-1, 1], id: \.self) { step in
                        Button(step < 0 ? "Shift Left" : "Shift Right") {
                            widgets.move(slot.id, by: step)
                            select(slot.id)
                        }.disabled(!item.row.slots.indices.contains(item.index + step))
                        Button(step < 0 ? "Narrow Card" : "Widen Card") {
                            widgets.resize(slot.id, by: step)
                            select(slot.id)
                        }.disabled(!item.row.canResize(slot.id, by: step))
                    }
                    Divider()
                    Button("Card Settings…") { widgets.configure(slot.id) }
                    Button("Remove Card") {
                        widgets.toggle(slot.id)
                        if let first = widgets.layout.ids.first { select(first) }
                    }
                }
                .dropDestination(for: String.self) { ids, _ in drop(ids, onto: slot.id) }
            }
        } else {
            content
                .onTapGesture {
                    if page.focusIDs.isEmpty { page.menu.first?.action() }
                }
                .onRightClick { actions(slot.id) }
                .highPriorityGesture(
                    DragGesture(minimumDistance: 4, coordinateSpace: .named(gridSpace))
                        .onChanged { value in
                            reorder(item, in: layout, width: width, start: value.startLocation,
                                    point: value.location, released: false)
                        }
                        .onEnded { value in
                            reorder(item, in: layout, width: width, start: value.startLocation,
                                    point: value.location, released: true)
                        }
                )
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
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard let window, let change else { return }
            let start = event.locationInWindow.x
            var dragging = false
            // Swapping page controls can detach the original hit view before mouse-up.
            window.trackEvents(
                matching: [.leftMouseDragged, .leftMouseUp], timeout: NSEvent.foreverDuration,
                mode: .eventTracking
            ) { tracked, stop in
                guard let tracked else {
                    stop.pointee = true
                    if dragging { change(0, true) }
                    return
                }
                let distance = tracked.locationInWindow.x - start
                if tracked.type == .leftMouseUp {
                    stop.pointee = true
                    if dragging { change(distance, true) }
                } else if dragging || abs(distance) >= 1 {
                    dragging = true
                    change(distance, false)
                }
            }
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
