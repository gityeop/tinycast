import CoreGraphics
import Foundation

struct WidgetLayout: Equatable, Sendable {
    struct Slot: Equatable, Identifiable, Sendable {
        let id: String
        var units: Int
    }

    private(set) var slots: [Slot] = []
    var records: [String] { slots.map { "\($0.units):\($0.id)" } }
    var ids: [String] { slots.map(\.id) }

    init() {}

    init?(_ records: [String]) {
        for record in records {
            let fields = record.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard fields.count == 2, !fields[1].isEmpty, let units = Int(fields[0]) else { return nil }
            slots.append(Slot(id: String(fields[1]), units: units))
        }
        guard let sizes = Self.sizes[slots.count], Set(ids).count == slots.count,
            slots.allSatisfy({ sizes.contains($0.units) }),
            slots.isEmpty || slots.reduce(0, { $0 + $1.units }) == 12 else { return nil }
        slots.removeAll { $0.id == "orca-agents" || $0.id == "orca-automations" }
        if slots.count != records.count { redistributeWidths() }
    }

    private static let sizes = [
        0: [], 1: [12], 2: [3, 4, 6, 8, 9], 3: [3, 4, 5, 6], 4: [2, 3, 4]
    ]

    // Keep each surviving card near its previous share, reserving legal widths for the rest.
    private mutating func redistributeWidths() {
        let sizes = Self.sizes[slots.count]!
        var remaining = 12
        var total = slots.reduce(0) { $0 + $1.units }
        for index in slots.indices {
            let after = slots.count - index - 1
            let units = slots[index].units
            let target = Double(remaining * units) / Double(total)
            let rest = (after * sizes.first!)...(after * sizes.last!)
            let choices = sizes.filter { rest.contains(remaining - $0) }
            let width = choices.min { abs(Double($0) - target) < abs(Double($1) - target) }!
            slots[index].units = width
            remaining -= width
            total -= units
        }
    }

    func available(in enabled: Set<String>) -> Self {
        var row = self
        row.slots.removeAll { !enabled.contains($0.id) }
        if row != self { row.balance() }
        return row
    }

    func cardWidths(in width: CGFloat, gap: CGFloat) -> [CGFloat] {
        guard !slots.isEmpty else { return [] }
        let usable = max(0, width - CGFloat(slots.count - 1) * gap)
        let total = slots.reduce(0) { $0 + $1.units }
        var units = 0
        var edge: CGFloat = 0
        return slots.map { slot in
            let start = edge
            units += slot.units
            edge = usable * (CGFloat(units) / CGFloat(total))
            return edge - start
        }
    }

    mutating func toggle(_ id: String) {
        if let index = ids.firstIndex(of: id) {
            slots.remove(at: index)
        } else {
            guard slots.count < 4 else { return }
            slots.append(Slot(id: id, units: 0))
        }
        balance()
    }

    private mutating func balance() {
        let count = slots.count
        for i in slots.indices { slots[i].units = 12 / count }
    }

    mutating func move(_ id: String, by delta: Int) {
        guard let i = ids.firstIndex(of: id), slots.indices.contains(i + delta) else { return }
        let slot = slots.remove(at: i)
        slots.insert(slot, at: i + delta)
    }

    mutating func replace(_ id: String, with other: String) {
        guard let index = ids.firstIndex(of: id) else { return }
        slots[index] = Slot(id: other, units: slots[index].units)
    }

    var hasAdjustableWidths: Bool { slots.count >= 2 }

    struct Edge {
        let index: Int
        let layout: WidgetLayout
        let stops: [WidgetLayout]
        let unit: CGFloat

        private func offset(_ stop: WidgetLayout) -> CGFloat {
            CGFloat(stop.slots[index].units - layout.slots[index].units) * unit
        }

        func widths(at translation: CGFloat) -> [CGFloat] {
            let movement = min(offset(stops.last!), max(offset(stops.first!), translation))
            let lower = stops.last { offset($0) <= movement }!
            let upper = stops.first { offset($0) >= movement }!
            let span = offset(upper) - offset(lower)
            let fraction = span == 0 ? 0 : (movement - offset(lower)) / span
            return zip(lower.slots, upper.slots).map { left, right in
                (CGFloat(left.units) + CGFloat(right.units - left.units) * fraction) * unit
            }
        }

        // Blend only the two neighboring layouts, with no animation tail behind the grip.
        func opacity(of units: Int, at slot: Int, translation: CGFloat, reduceMotion: Bool) -> Double {
            if reduceMotion { return snapped(at: translation).slots[slot].units == units ? 1 : 0 }
            let lower = stops.last { offset($0) <= translation } ?? stops.first!
            let upper = stops.first { offset($0) >= translation } ?? stops.last!
            let from = lower.slots[slot].units
            let to = upper.slots[slot].units
            if from == to { return units == from ? 1 : 0 }
            let fraction = (translation - offset(lower)) / (offset(upper) - offset(lower))
            let t = min(1, max(0, (fraction - 0.35) / 0.3))
            let mix = t * t * (3 - 2 * t)
            return units == to ? mix : units == from ? 1 - mix : 0
        }

        func snapped(at translation: CGFloat) -> WidgetLayout {
            stops.min { abs(offset($0) - translation) < abs(offset($1) - translation) }!
        }
    }

    // Each stop starts from the saved row so reversing a drag retraces the same path.
    private func stops(after index: Int) -> [Self] {
        guard slots.indices.contains(index), slots.indices.contains(index + 1) else { return [] }
        let sizes = Self.sizes[slots.count]!
        return sizes.compactMap { target in
            var result = self
            var remaining = slots[index].units - target
            result.slots[index].units = target
            for i in (index + 1)..<slots.count {
                if remaining == 0 { break }
                let current = slots[i].units
                let next = min(sizes.last!, max(sizes.first!, current + remaining))
                result.slots[i].units = next
                remaining -= next - current
            }
            return remaining == 0 ? result : nil
        }
    }

    func edge(after index: Int, width: CGFloat, gap: CGFloat) -> Edge? {
        let stops = stops(after: index)
        guard stops.count > 1 else { return nil }
        let unit = (width - CGFloat(slots.count - 1) * gap) / 12
        return Edge(index: index, layout: self, stops: stops, unit: unit)
    }

    func canResize(_ id: String, by delta: Int) -> Bool {
        var resized = self
        resized.resize(id, by: delta)
        return resized != self
    }

    mutating func resize(_ id: String, by delta: Int) {
        guard let index = ids.firstIndex(of: id) else { return }
        let stops = stops(after: index)
        guard let current = stops.firstIndex(of: self) else { return }
        let next = current + delta.signum()
        if stops.indices.contains(next) { self = stops[next] }
    }
}

enum WidgetResizeGeometry {
    static func cursorRect(bounds: CGRect, visible: CGRect) -> CGRect? {
        func valid(_ rect: CGRect) -> Bool {
            !rect.isInfinite && rect.origin.x.isFinite && rect.origin.y.isFinite
                && rect.size.width.isFinite && rect.size.height.isFinite
                && rect.size.width > 0 && rect.size.height > 0
        }
        guard valid(bounds), valid(visible) else { return nil }
        // A clipped-out handle has a null intersection whose origin is infinite.
        let rect = bounds.intersection(visible)
        return valid(rect) ? rect : nil
    }
}

enum WidgetPageStyle: Sendable {
    case rows, tiles, gauges, stats

    func capacity(units: Int) -> Int {
        switch self {
        case .rows: units < 6 ? 3 : units < 9 ? 6 : 9
        case .tiles: max(1, units / 3)
        case .gauges: units <= 3 ? 1 : units <= 5 ? 2 : units == 6 ? 3 : 4
        case .stats: units < 6 ? 1 : units == 6 ? 2 : units < 12 ? 3 : 4
        }
    }

    func pages(units: Int, count: Int) -> Int {
        let size = capacity(units: units)
        return min(4, max(1, (min(12, count) + size - 1) / size))
    }
}
