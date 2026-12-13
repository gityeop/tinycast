import Foundation

struct WidgetPlan: Equatable, Sendable {
    struct Window: Equatable, Sendable {
        let label: String
        let remaining: Int?
        let reset: Date?
    }

    let name: String
    let windows: [Window]

    private struct Envelope: Decodable {
        let response: Reply?
        struct Reply: Decodable {
            let request_id: String?
            let subtype: String?
            let response: Usage?
        }
        struct Usage: Decodable {
            let subscription_type: String?
            let rate_limits_available: Bool
            let rate_limits: Limits?
        }
        struct Limits: Decodable {
            let five_hour: Period?
            let seven_day: Period?
        }
        struct Period: Decodable {
            let utilization: Double?
            let resets_at: String?
        }
    }

    enum Read: Equatable, Sendable {
        case notConnected, unavailable, connected(WidgetPlan)
    }

    static func claude(_ stream: String) -> Read {
        let decoder = JSONDecoder()
        for line in stream.split(separator: "\n") {
            guard let reply = try? decoder.decode(Envelope.self, from: Data(line.utf8)).response,
                reply.request_id == "oncast-usage"
            else { continue }
            guard reply.subtype == "success", let usage = reply.response else { return .unavailable }
            guard usage.rate_limits_available || usage.subscription_type != nil else { return .notConnected }
            guard let limits = usage.rate_limits else { return .unavailable }
            func window(_ label: String, _ period: Envelope.Period?) -> Window {
                let date = period?.resets_at.flatMap { try? Date($0, strategy: .iso8601) }
                let remaining = period?.utilization.map { 100 - Int(min(100, max(0, $0)).rounded()) }
                return Window(label: label, remaining: remaining, reset: date)
            }
            return .connected(WidgetPlan(name: "Claude", windows: [
                window("5h", limits.five_hour), window("7d", limits.seven_day)
            ]))
        }
        return .unavailable
    }

    static func visible(codex: WidgetPlan?, claude: Read) -> [WidgetPlan] {
        var plans = [codex].compactMap { $0 }
        switch claude {
        case .connected(let plan): plans.append(plan)
        case .unavailable: plans.append(WidgetPlan(name: "Claude", windows: []))
        case .notConnected: break
        }
        return plans
    }
}
