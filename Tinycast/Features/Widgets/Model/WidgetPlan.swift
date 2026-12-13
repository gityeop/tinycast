import Foundation

struct WidgetPlan: Equatable, Sendable {
    struct Window: Equatable, Sendable {
        let label: String
        let remaining: Double?
        let reset: Date?
        var notStarted = false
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
            let idleSession: Bool

            enum CodingKeys: CodingKey { case five_hour, seven_day }

            init(from decoder: Decoder) throws {
                let values = try decoder.container(keyedBy: CodingKeys.self)
                five_hour = try values.decodeIfPresent(Period.self, forKey: .five_hour)
                seven_day = try values.decodeIfPresent(Period.self, forKey: .seven_day)
                idleSession = try values.contains(.five_hour) && values.decodeNil(forKey: .five_hour)
            }
        }
        struct Period: Decodable {
            let utilization: Double?
            let utilization_precise: Double?
            let resets_at: String?
        }
    }

    enum Read: Equatable, Sendable {
        case notConnected, unavailable, connected(WidgetPlan)
    }

    static func claude(_ stream: String?) -> Read {
        guard let stream else { return .notConnected }
        let decoder = JSONDecoder()
        for line in stream.split(separator: "\n") {
            guard let reply = try? decoder.decode(Envelope.self, from: Data(line.utf8)).response,
                reply.request_id == "oncast-usage"
            else { continue }
            guard reply.subtype == "success", let usage = reply.response else { return .unavailable }
            guard usage.rate_limits_available, let limits = usage.rate_limits else { return .unavailable }
            func window(_ label: String, _ period: Envelope.Period?) -> Window {
                let date = period?.resets_at.flatMap { try? Date($0, strategy: .iso8601) }
                let used = period?.utilization == 100 ? 100 : period?.utilization_precise ?? period?.utilization
                let remaining = used.map { 100 - min(100, max(0, $0)) }
                return Window(label: label, remaining: remaining, reset: date)
            }
            // A five-hour session starts with the first message. Until then it has no reset time.
            let metered = ["pro", "max", "team", "enterprise"].contains(usage.subscription_type ?? "")
            let idle = limits.idleSession && metered && limits.seven_day != nil
            let session = idle
                ? Window(label: "5h", remaining: 100, reset: nil, notStarted: true)
                : window("5h", limits.five_hour)
            return .connected(WidgetPlan(name: "Claude", windows: [session, window("7d", limits.seven_day)]))
        }
        return .unavailable
    }

    static func periods(in plans: [WidgetPlan]) -> [String] {
        var labels: [String] = []
        for window in plans.flatMap(\.windows) where !labels.contains(window.label) {
            labels.append(window.label)
        }
        return labels
    }

    static func visible(codex: WidgetPlan?, claude: Read) -> [WidgetPlan] {
        var plans: [WidgetPlan] = []
        switch claude {
        case .connected(let plan): plans.append(plan)
        case .unavailable: plans.append(WidgetPlan(name: "Claude", windows: []))
        case .notConnected: break
        }
        if let codex { plans.append(codex) }
        return plans
    }
}
