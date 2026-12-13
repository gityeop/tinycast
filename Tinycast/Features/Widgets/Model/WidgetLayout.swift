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
        guard Set(ids).count == slots.count, Self.widths[slots.count]?.contains(slots.map(\.units).sorted()) == true
        else { return nil }
    }

    private static let widths = [
        0: [[]], 1: [[12]], 2: [[3, 9], [4, 8], [6, 6]], 3: [[3, 3, 6], [4, 4, 4]], 4: [[3, 3, 3, 3]]
    ]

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

    var hasAdjustableWidths: Bool { slots.count == 2 || slots.count == 3 }

    func dragging(_ id: String, by units: CGFloat) -> Self {
        guard let index = ids.firstIndex(of: id), hasAdjustableWidths else { return self }
        let target = CGFloat(slots[index].units) + units
        var nearest = self
        while true {
            var candidate = nearest
            candidate.resize(id, by: units > 0 ? 1 : -1)
            let distance = abs(target - CGFloat(nearest.slots[index].units))
            guard abs(target - CGFloat(candidate.slots[index].units)) < distance else { return nearest }
            nearest = candidate
        }
    }

    func canResize(_ id: String, by delta: Int) -> Bool {
        var resized = self
        resized.resize(id, by: delta)
        return resized != self
    }

    mutating func resize(_ id: String, by delta: Int) {
        guard let i = ids.firstIndex(of: id) else { return }
        let direction = delta.signum()
        switch slots.count {
        case 2:
            let sizes = [3, 4, 6, 8, 9]
            guard let from = sizes.firstIndex(of: slots[i].units), sizes.indices.contains(from + direction) else { return }
            slots[i].units = sizes[from + direction]
            slots[1 - i].units = 12 - sizes[from + direction]
        case 3:
            let width = slots[i].units
            if width == 4 {
                let wide = direction > 0 ? i : (i == 2 ? 1 : i + 1)
                for index in slots.indices { slots[index].units = index == wide ? 6 : 3 }
            } else if (width == 6 && direction < 0) || (width == 3 && direction > 0) {
                balance()
            }
        default: break
        }
    }
}

enum WidgetPageStyle: Sendable {
    case rows, tiles, gauges, stats

    func capacity(units: Int) -> Int {
        switch self {
        case .rows: units < 6 ? 3 : units < 9 ? 6 : 9
        case .tiles: max(1, units / 3)
        case .gauges: units == 3 ? 1 : units == 4 ? 2 : units == 6 ? 3 : 4
        case .stats: units < 6 ? 1 : units == 6 ? 2 : units < 12 ? 3 : 4
        }
    }

    func pages(units: Int, count: Int) -> Int {
        let size = capacity(units: units)
        return min(4, max(1, (min(12, count) + size - 1) / size))
    }
}
