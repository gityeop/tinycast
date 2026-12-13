import Foundation

struct WidgetPaging {
    private var distance: CGFloat = 0
    private var turned = false
    private var lastTick: TimeInterval?

    static func page(after current: Int, step: Int, count: Int) -> Int {
        (min(current, count - 1) + count + step) % count
    }

    mutating func swipe(delta: CGFloat, began: Bool) -> Int? {
        if began {
            distance = 0
            turned = false
        }
        guard !turned else { return nil }
        distance += delta
        guard abs(distance) >= 24 else { return nil }
        turned = true
        return distance < 0 ? 1 : -1
    }

    mutating func wheel(delta: CGFloat, at time: TimeInterval) -> Int? {
        // A wheel can send many unphased ticks per notch.
        defer { lastTick = time }
        if let lastTick, time - lastTick < 0.16 { return nil }
        return delta < 0 ? 1 : -1
    }
}
