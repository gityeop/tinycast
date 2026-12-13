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

    static func height(_ metrics: InterfaceMetrics) -> CGFloat { metrics.scaled(102) }

    private var row: WidgetLayout { editing ? widgets.layout : widgets.available }

    var body: some View {
        let layout = row
        let slots = layout.slots
        GeometryReader { proxy in
            let gap = metrics.spacing.sm
            let widths = layout.cardWidths(in: proxy.size.width, gap: gap)
            HStack(spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    if index > 0 {
                        let unit = widths[index] / CGFloat(slot.units)
                        separator(before: slot, left: slots[index - 1], gap: gap, unit: unit)
                    }
                    card(slot, index: index)
                        .frame(width: widths[index], height: proxy.size.height)
                }
            }
            .frame(width: proxy.size.width)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height(metrics) - 2 * metrics.spacing.xs)
        .padding(.vertical, metrics.spacing.xs)
        .font(.system(size: metrics.scaled(12)))
        .lineLimit(1)
        .buttonStyle(.plain)
        .onChange(of: active, initial: true) { _, value in update(value) }
        .onChange(of: widgets.extensions) { update(active) }
        .onChange(of: widgets.layout.ids) { update(active) }
        .onDisappear { update(false) }
        .task(id: active && row.ids.contains("notes") && settings.notesEnabled) {
            if active && row.ids.contains("notes") { await widgets.loadNotes() }
        }
        .task(id: weatherKey) {
            guard !weatherKey.isEmpty else { return }
            repeat {
                await widgets.weather.load(city: settings.weatherCity, fahrenheit: settings.weatherFahrenheit)
                do { try await Task.sleep(for: .seconds(900)) } catch { return }
            } while !Task.isCancelled
        }
    }

    private var weatherKey: String {
        guard active, row.ids.contains("weather") else { return "" }
        return "\(settings.weatherCity):\(settings.weatherFahrenheit)"
    }

    private func update(_ visible: Bool) {
        widgets.updateSessions(surface: editing ? "settings" : "launcher", visible: visible)
    }

    @ViewBuilder
    private func separator(before slot: WidgetLayout.Slot, left: WidgetLayout.Slot, gap: CGFloat, unit: CGFloat) -> some View {
        if row.slots.count < 4 && row.slots.count == widgets.layout.slots.count {
            Capsule().fill(.secondary.opacity(editing ? 0.5 : 0.15)).frame(width: 2, height: 24)
                .frame(width: gap, height: 64).contentShape(Rectangle())
                .help("Drag to resize")
                .gesture(DragGesture(minimumDistance: 3).onEnded { drag in
                    let delta = drag.translation.width
                    let id = delta > 0 ? left.id : slot.id
                    widgets.resize(id, by: 1)
                    if abs(delta) > unit * 2 { widgets.resize(id, by: 1) }
                    select(id)
                })
        } else { Color.clear.frame(width: gap) }
    }

    @ViewBuilder
    private func card(_ slot: WidgetLayout.Slot, index: Int) -> some View {
        let page = widgets.page(slot)
        let option = widgets.options.first { $0.id == slot.id }
        let selected = slot.id == highlight
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
        let content = VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: option?.symbol ?? "puzzlepiece.extension")
                Text(option?.title ?? "Unavailable").fontWeight(.medium)
                Spacer(minLength: 0)
                if page.pages > 1 {
                    let position = min(widgets.pages[slot.id, default: 0] + 1, page.pages)
                    Button("\(position)/\(page.pages)") {
                        widgets.changePage(slot.id, delta: 1, total: page.pages)
                    }.help("Next page (⇧⌘↓)")
                }
            }
            .font(.caption).foregroundStyle(selected ? Color.accentColor : Theme.Colors.textSecondary)
            if option?.enabled == true {
                page.render(hints(slot, index: index))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Unavailable").foregroundStyle(.secondary).frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, metrics.spacing.sm)
        .padding(.vertical, metrics.spacing.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.cardFill, in: shape)
        .background(selected ? Color.accentColor.opacity(0.13) : hovered == slot.id ? Theme.Colors.rowHover : Color.clear,
                    in: shape)
        .overlay(shape.strokeBorder(selected ? Color.accentColor : Theme.Colors.cardStroke, lineWidth: selected ? 1.5 : 1))
        .clipShape(shape)
        .contentShape(shape)
        .onHover { over in hovered = over ? slot.id : nil }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(option?.title ?? "Unavailable")
        .accessibilityAddTraits(selected ? .isSelected : [])

        if editing {
            content.allowsHitTesting(false).overlay {
                Color.clear.contentShape(shape)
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
                    .draggable(slot.id) { Text(option?.title ?? "Card").padding() }
                    .dropDestination(for: String.self) { ids, _ in drop(ids, onto: slot.id) }
            }
        } else {
            content
                .onTapGesture { page.menu.first?.action() }
                .onRightClick { actions(slot.id) }
                .draggable(slot.id) { Text(option?.title ?? "Card").padding() }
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
