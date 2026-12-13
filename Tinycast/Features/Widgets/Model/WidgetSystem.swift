import Foundation

struct WidgetSystem: Sendable {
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
        var detail: String? = nil
        var value: String { fraction.map { "\(Int(($0 * 100).rounded()))%" } ?? "—" }
    }

    let cpu: Double?
    let memory: Double?
    let battery: Double?
    let free: Int64?
    let capacity: Int64?

    var readings: [Reading] {
        var storage = Reading(id: "Free", fraction: nil)
        if let free, let capacity, capacity > 0 {
            storage = Reading(id: "Free", fraction: Double(free) / Double(capacity),
                              detail: free.formatted(.byteCount(style: .file)))
        }
        return [
            Reading(id: "CPU", fraction: cpu), Reading(id: "RAM", fraction: memory),
            Reading(id: "Battery", fraction: battery), storage
        ]
    }
}
