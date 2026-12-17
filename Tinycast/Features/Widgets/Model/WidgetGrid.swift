import Foundation

struct WidgetGrid: Equatable, Sendable {
    var rows: [WidgetLayout]

    var slots: [WidgetLayout.Slot] { rows.flatMap(\.slots) }
    var ids: [String] { rows.flatMap(\.ids) }
    var records: [[String]] { rows.map(\.records) }
    var full: Bool { rows.allSatisfy { $0.slots.count == 4 } }

    static func doubleRecords(_ records: [[String]]) -> [[String]]? {
        if records.isEmpty { return [[], []] }
        guard records.count == 2, let top = WidgetLayout(records[0]), let bottom = WidgetLayout(records[1]),
              Set(top.ids).isDisjoint(with: bottom.ids) else { return nil }
        return [top.records, bottom.records]
    }

    static func savedRecords(single: [String]?, pair: [[String]]?, twoRows: Bool?) -> [[String]]? {
        // A former one-row user may also have an inactive pair saved.
        if twoRows == false || (twoRows == nil && single != nil) {
            return doubleRecords([single ?? [], []])
        }
        return pair.flatMap(doubleRecords)
    }

    func available(in enabled: Set<String>) -> Self {
        Self(rows: rows.map { $0.available(in: enabled) }.filter { !$0.slots.isEmpty })
    }

    // Keep hidden slots in the drag source, but put the visible row under the pointer.
    func dragSource(visible: Set<String>) -> Self {
        guard rows.count == 2, visible.isDisjoint(with: rows[0].ids),
              !visible.isDisjoint(with: rows[1].ids) else { return self }
        return Self(rows: rows.reversed())
    }

    func projected(visible: Set<String>, dragging: Bool) -> Self {
        if dragging { return Self(rows: rows.map { $0.available(in: visible) }) }
        return available(in: visible)
    }

    func row(of id: String) -> Int? {
        rows.firstIndex { $0.ids.contains(id) }
    }

    func horizontal(from id: String, step: Int) -> String? {
        guard let row = row(of: id) else { return nil }
        let ids = rows[row].ids
        let index = ids.firstIndex(of: id)!
        return ids[(index + ids.count + step) % ids.count]
    }

    func vertical(from id: String, step: Int) -> String? {
        guard let row = row(of: id), rows.indices.contains(row + step) else { return nil }
        let source = rows[row].slots
        let index = source.firstIndex { $0.id == id }!
        let center = source[..<index].reduce(0) { $0 + $1.units } * 2 + source[index].units
        let target = rows[row + step].slots
        var right = 0
        for slot in target {
            right += 2 * slot.units
            if center < right { return slot.id }
        }
        return target.last?.id
    }

    mutating func toggle(_ id: String) {
        if let row = row(of: id) {
            rows[row].toggle(id)
        } else if let row = rows.indices.min(by: { rows[$0].slots.count < rows[$1].slots.count }) {
            rows[row].toggle(id)
        }
    }

    mutating func move(_ id: String, by delta: Int) {
        guard let row = row(of: id) else { return }
        rows[row].move(id, by: delta)
    }

    mutating func drop(_ id: String, in destination: Int, onto target: String?) {
        guard rows.indices.contains(destination), target != id else { return }
        let index = target.flatMap { rows[destination].ids.firstIndex(of: $0) } ?? rows[destination].slots.count
        let source = row(of: id)
        if source == destination {
            rows[destination].move(id, by: index - rows[destination].ids.firstIndex(of: id)!)
        } else if rows[destination].slots.count < 4 {
            if let source { rows[source].toggle(id) }
            rows[destination].toggle(id)
            rows[destination].move(id, by: index - rows[destination].slots.count + 1)
        } else if let source, let target {
            rows[source].replace(id, with: target)
            rows[destination].replace(target, with: id)
        }
    }

    // Hit-test against the saved grid so the moving neighbors cannot change the target.
    func moving(_ id: String, to point: CGPoint, width: CGFloat, height: CGFloat, gap: CGFloat,
                visible: Set<String>? = nil) -> Self {
        let destination = Int(floor((point.y + gap / 2) / (height + gap)))
        guard rows.indices.contains(destination), (0...width).contains(point.x) else { return self }
        let saved = rows[destination]
        let row = visible.map { saved.available(in: $0) } ?? saved
        let insert = saved.slots.count < 4 && destination != self.row(of: id)
        let widths = row.cardWidths(in: width, gap: gap)
        var x: CGFloat = 0
        var target: String?
        for (slot, size) in zip(row.slots, widths) {
            let boundary = insert ? x + size / 2 : x + size + gap / 2
            if point.x < boundary {
                target = slot.id
                break
            }
            x += size + gap
        }
        var preview = self
        preview.drop(id, in: destination, onto: target)
        return preview
    }

    func canResize(_ id: String, by delta: Int) -> Bool {
        guard let row = row(of: id) else { return false }
        return rows[row].canResize(id, by: delta)
    }

    mutating func resize(_ id: String, by delta: Int) {
        guard let row = row(of: id) else { return }
        rows[row].resize(id, by: delta)
    }
}

enum WidgetSearch {
    private static let names = [
        "recent": "최근 파일", "system": "시스템 성능", OrcaWidget.id: "오르카 봇",
        "clock": "현지 시간 시계", "world": "세계 시계", "countdown": "카운트다운 디데이",
        "weather": "도시 날씨 예보", "player": "음악 재생", "focus": "집중 타이머",
        "agenda": "오늘 일정 캘린더", "next": "다음 일정", "notes": "최근 메모 노트",
        "links": "빠른 링크 퀵링크", "chats": "AI 채팅 대화", "usage": "AI 사용량 한도"
    ]

    static func matches(_ query: String, id: String, title: String) -> Bool {
        let needle = query.filter { !$0.isWhitespace }
        if needle.isEmpty { return true }
        return [title, names[id] ?? ""].contains {
            $0.filter { !$0.isWhitespace }.localizedCaseInsensitiveContains(needle)
        }
    }
}
