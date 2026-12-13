import Foundation

struct WidgetSystem: Sendable {
    struct Layout: Sendable {
        let pages: Int
        let visible: Range<Int>

        init(units: Int, page: Int) {
            pages = units >= 5 ? 1 : 2
            let size = 4 / pages
            let start = min(page, pages - 1) * size
            visible = start..<(start + size)
        }
    }

    struct Ticks: Sendable {
        let busy: UInt32
        let idle: UInt32

        func usage(since prior: Ticks) -> Double? {
            let active = Double(busy &- prior.busy)
            let total = active + Double(idle &- prior.idle)
            return total > 0 ? active / total : nil
        }
    }

    struct Reading: Sendable, Identifiable {
        let id: String
        let fraction: Double?
        var detail: String?
        var value: String { fraction.map { "\(Int(($0 * 100).rounded()))%" } ?? "—" }
    }

    let cpu: Double?
    let memory: Double?
    let battery: Double?
    let free: Int64?
    let capacity: Int64?

    var readings: [Reading] {
        var storage = Reading(id: "Disk free", fraction: nil)
        if let free, let capacity, capacity > 0 {
            storage = Reading(id: "Disk free", fraction: Double(free) / Double(capacity),
                              detail: free.formatted(.byteCount(style: .file)))
        }
        return [
            Reading(id: "CPU", fraction: cpu), Reading(id: "RAM", fraction: memory),
            Reading(id: "Battery", fraction: battery), storage
        ]
    }
}
