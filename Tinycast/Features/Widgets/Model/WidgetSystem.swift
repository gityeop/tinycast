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

    private var storage: Reading {
        guard let free, let capacity, capacity > 0, (0...capacity).contains(free) else {
            return Reading(id: "Disk used", fraction: nil)
        }
        func gigabytes(_ bytes: Int64) -> String {
            (Double(bytes) / 1_000_000_000).formatted(.number.precision(.fractionLength(0...2))) + " GB"
        }
        let used = capacity - free
        return Reading(
            id: "Disk used", fraction: Double(used) / Double(capacity),
            detail: "\(gigabytes(used)) of \(gigabytes(capacity)) · Disk free: \(gigabytes(free))"
        )
    }

    var readings: [Reading] {
        [
            Reading(id: "CPU", fraction: cpu), Reading(id: "RAM", fraction: memory),
            Reading(id: "Battery", fraction: battery), storage
        ]
    }
}
