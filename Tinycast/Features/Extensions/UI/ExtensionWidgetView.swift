import SwiftUI

extension ExtensionWidgetSession {
    func page(units: Int, page: Int, manager: ExtensionManager) -> WidgetPage {
        let refresh = PopoverMenuItem(title: "Reload Card", systemImage: "arrow.clockwise") {
            self.start(manager)
        }
        guard let root else {
            if let issue { return WidgetPage(actions: [refresh]) { _ in AnyView(Text(issue)) } }
            return WidgetPage(actions: [refresh], loadingLabel: "Loading…") { _ in AnyView(EmptyView()) }
        }
        let style: WidgetPageStyle = switch root.type {
        case "Widget.List" where root.string("layout") != "tiles": .rows
        case "Widget.Gauges": .gauges
        case "Widget.Stats": .stats
        default: .tiles
        }
        let elements = root.children.filter { $0.type == root.type + ".Item" }.prefix(12)
        let pages = style.pages(units: units, count: elements.count)
        let size = style.capacity(units: units)
        let entries = Array(elements.dropFirst(min(page, pages - 1) * size).prefix(size))
        let actions = commands(root.node("actions"))
        let items = entries.map { commands($0.node("actions")) }
        let playing = root.object("media")?["isPlaying"]?.boolValue == true
        let transport = [
            ("onPrevious", "Previous", "backward.fill"),
            ("onTogglePlayback", "Play or Pause", playing ? "pause.fill" : "play.fill"),
            ("onNext", "Next", "forward.fill")
        ].compactMap { key, title, symbol -> PopoverMenuItem? in
            guard let handler = root.handler(key) else { return nil }
            return .init(title: title, systemImage: symbol) { self.dispatch(handler) }
        }
        let playback = transport.first { $0.title == "Play or Pause" }
        let menu = actions + (playback.map { [$0] } ?? []) + transport.filter { $0.title != playback?.title } + [refresh]
        return WidgetPage(actions: menu, items: items, pages: pages, playback: playback?.action) { hints in
            AnyView(ExtensionWidgetView(
                root: root, entries: entries, items: items, transport: transport,
                hints: hints, rows: style == .rows))
        }
    }

    private func commands(_ node: RenderNode?) -> [PopoverMenuItem] {
        guard let node else { return [] }
        if let handler = node.handler("onAction"), let title = node.string("title") {
            return [.init(title: title, systemImage: "arrow.up.right") { self.dispatch(handler) }]
        }
        return node.children.flatMap { commands($0) }
    }
}

struct ExtensionWidgetView: View {
    let root: RenderNode
    let entries: [RenderNode]
    let items: [[PopoverMenuItem]]
    let transport: [PopoverMenuItem]
    let hints: Int?
    let rows: Bool

    var body: some View {
        Group {
            if !entries.isEmpty {
                HStack(spacing: 8) {
                    let stride = rows ? 3 : 1
                    ForEach(0..<((entries.count + stride - 1) / stride), id: \.self) { column in
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach((column * stride)..<min(entries.count, (column + 1) * stride), id: \.self) { i in
                                if let action = items[i].first {
                                    Button(action: action.action) { item(i) }
                                        .help(action.title)
                                } else {
                                    item(i)
                                }
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else if root.type == "Widget.Media", let media = root.object("media") {
                VStack(alignment: .leading, spacing: 2) {
                    Text(media["title"]?.stringValue ?? "").bold()
                    if let artist = media["artist"]?.stringValue { Text(artist).foregroundStyle(.secondary) }
                    HStack(spacing: 12) {
                        ForEach(transport, id: \.title) { action in
                            if case .symbol(let symbol) = action.icon {
                                Button(action: action.action) { Image(oncast: symbol) }.help(action.title)
                            }
                        }
                        if let duration = media["duration"]?.doubleValue, duration > 0 {
                            TimelineView(.periodic(from: .now, by: 1)) { tick in
                                let time = tick.date.timeIntervalSince1970
                                let elapsed = time - (media["observedAt"]?.doubleValue ?? time * 1000) / 1000
                                let delta = media["isPlaying"]?.boolValue == true ? elapsed : 0
                                let position = (media["position"]?.doubleValue ?? 0) + delta
                                ProgressView(value: min(1, max(0, position / duration)))
                            }
                        }
                    }
                }
            } else if root.type == "Widget.Timer", instant("endsAt") != nil || instant("startedAt") != nil {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let now = instant("pausedAt") ?? tick.date
                    let duration = instant("endsAt")?.timeIntervalSince(now)
                        ?? now.timeIntervalSince(instant("startedAt") ?? now)
                    let seconds = Int(min(1e10, max(0, duration)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(format: "%02ld:%02ld", seconds / 60, seconds % 60)).font(.title3.monospacedDigit())
                        Text(root.string("title") ?? "")
                        if let full = root.double("duration"), full > 0 {
                            ProgressView(value: min(1, max(0, duration * 1000 / full)))
                        }
                    }
                }
            } else {
                let label = root.type == "Widget.Status" ? root : root.children.first { $0.type == "Widget.EmptyState" }
                VStack(alignment: .leading) {
                    Text(label?.string("title") ?? "No items").fontWeight(.medium)
                    if let detail = label?.string("subtitle") { Text(detail).foregroundStyle(.secondary) }
                }
            }
        }.buttonStyle(.plain)
    }

    private func instant(_ key: String) -> Date? {
        root.date(key) ?? root.double(key).map { Date(timeIntervalSince1970: $0 / 1000) }
    }

    private func item(_ index: Int) -> some View {
        let entry = entries[index]
        let fraction = entry.double("fraction").map { min(1, max(0, $0)) }
        let accessories = entry.array("accessories").compactMap { value in
            value.objectValue?["text"]?.stringValue ?? value.objectValue?["text"]?.objectValue?["value"]?.stringValue
        }
        return HStack(spacing: 3) {
            if let fraction {
                Gauge(value: fraction) { EmptyView() }
                    .gaugeStyle(.accessoryCircularCapacity)
                    .scaleEffect(0.55).frame(width: 37, height: 33)
            }
            VStack(alignment: .leading, spacing: 1) {
                if let value = entry.string("value") { Text(value).font(.headline) }
                HStack(spacing: 4) {
                    Text(entry.string("title") ?? "")
                    if let subtitle = entry.string("subtitle") { Text(subtitle).foregroundStyle(.secondary) }
                    if !accessories.isEmpty { Text(accessories.joined(separator: " ")) }
                }
                if entry.type == "Widget.Charts.Item" { chart(entry) }
            }
            Spacer(minLength: 0)
            if let hints, !items[index].isEmpty, hints + index < 10 {
                Text("⌘\((hints + index + 1) % 10)").font(.caption2)
            }
        }.contentShape(Rectangle()).opacity(entry.bool("isStale") == true ? 0.55 : 1)
    }

    private func chart(_ entry: RenderNode) -> some View {
        let points = entry.array("points").suffix(120).map { $0.doubleValue ?? $0.objectValue?["value"]?.doubleValue }
        let values = points.compactMap { $0 }
        let low = entry.double("min") ?? values.min() ?? 0
        let high = entry.double("max") ?? values.max() ?? 1
        return Canvas { context, size in
            var path = Path()
            var gap = true
            for (i, value) in points.enumerated() {
                guard let value else { gap = true; continue }
                let level = high > low ? min(1, max(0, (value - low) / (high - low))) : 0.5
                let point = CGPoint(x: size.width * Double(i) / Double(max(1, points.count - 1)), y: size.height * (1 - level))
                if gap { path.move(to: point) } else { path.addLine(to: point) }
                gap = false
            }
            context.stroke(path, with: .color(.accentColor), lineWidth: 1.5)
        }.frame(height: 26)
    }
}
