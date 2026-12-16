import Foundation

enum OrcaWidget: String, CaseIterable, Sendable {
    case agents = "orca-agents"
    case bots = "orca-needs-you"
    case automations = "orca-automations"

    enum Content: Sendable {
        case agents([Agent])
        case bots([Item], roster: [Bots.Bot] = [])
        case automations(next: Schedule?, recent: [Run])
        case unavailable
    }

    enum Destination: Equatable, Sendable {
        case cli([[String]])
        case bot(URL)

        private static let focus = ["window", "focus", "main"]
        static let main = Self.cli([focus])

        static func workspace(_ address: Address) -> Self {
            let target = ["--worktree", address.worktree, "--environment", address.environment]
            if address.worktree.hasPrefix("folder:") { return .cli([["open", "--new-window"] + target]) }
            return .cli([focus, ["worktree", "activate"] + target])
        }

        static func bot(id: String) -> Self {
            // The desktop resolves paired bots too. CLI --focus targets the hosting Mac.
            .bot(URL(string: "orca://bot")!.appending(component: id))
        }
    }

    struct Address: Decodable, Equatable, Sendable {
        let environment: String
        let worktree: String
    }

    struct Agent: Sendable {
        enum State: Int, CaseIterable, Sendable {
            case waiting, working, idle
        }

        let state: State
        let name: String
        let prompt: String
        let updatedAt: Date
        let destination: Destination
        var bot: String?
    }

    struct Workspaces: Decodable, Sendable {
        struct Workspace: Decodable, Sendable {
            struct Session: Decodable, Sendable {
                struct Wait: Decodable, Sendable {}
                let state: String
                let agentWait: Wait?
                let prompt: String?
                let updatedAt: Date

                var activity: Agent.State {
                    if agentWait != nil || state == "waiting" || state == "blocked" { return .waiting }
                    return state == "working" ? .working : .idle
                }
            }
            let displayName: String
            let bot: String?
            let address: Address?
            let agents: [Session]
        }
        let worktrees: [Workspace]

        var agents: [Agent] {
            let rows: [Agent] = worktrees.flatMap { tree in
                tree.agents.map { session in
                    Agent(state: session.activity, name: tree.displayName, prompt: oneLine(session.prompt ?? ""),
                          updatedAt: session.updatedAt, destination: tree.address.map(Destination.workspace) ?? .main,
                          bot: tree.bot)
                }
            }
            return rows.sorted {
                $0.state == $1.state ? $0.updatedAt > $1.updatedAt : $0.state.rawValue < $1.state.rawValue
            }
        }
    }

    struct Environments: Decodable, Sendable {
        struct Host: Decodable, Sendable {
            let id: String
            let runtimeId: String?
        }
        let environments: [Host]

        func paired(excluding local: String) -> [String] {
            var runtimes: Set<String> = [local, "local"]
            var ids: Set<String> = ["local"]
            return environments.compactMap { host in
                guard ids.insert(host.id).inserted, runtimes.insert(host.runtimeId ?? host.id).inserted else { return nil }
                return host.id
            }
        }
    }

    struct Bots: Decodable, Sendable {
        struct Bot: Decodable, Sendable {
            struct Server: Decodable, Sendable {}
            let id: String
            let name: String?
            let server: Server?
            var client: Server?
            var avatar: String?
            var avatarColor: String?
            var working: Bool?
        }
        let bots: [Bot]
        var owned: [Bot] {
            var ids: Set<String> = []
            return bots.filter { $0.server == nil && $0.client == nil && ids.insert($0.id).inserted }
        }
    }

    struct BotFeed: Sendable {
        let roster: [Bots.Bot]
        let items: [Item]

        static func combine(_ feeds: [Self]) -> Content {
            var seen: Set<String> = []
            var items: [Item] = []
            let rosters = feeds.map { feed in
                let bots = feed.roster.filter { seen.insert($0.id).inserted }
                let ids = Set(bots.map(\.id))
                items += feed.items.filter { ids.contains($0.botID) }
                return bots
            }
            // Give each Mac a turn before a long idle roster fills the strip.
            var roster: [Bots.Bot] = []
            for index in 0..<(rosters.map(\.count).max() ?? 0) {
                for bots in rosters where bots.indices.contains(index) { roster.append(bots[index]) }
            }
            return .bots(items.sorted { $0.updatedAt > $1.updatedAt }, roster: roster)
        }
    }

    struct Item: Sendable {
        let botID: String
        let bot: String
        let updatedAt: Date
    }

    struct Inbox: Decodable, Sendable {
        struct Entry: Decodable, Sendable {
            let updatedAt: Date
            let snoozedUntil: Date?
        }

        let botId: String
        let botName: String
        let items: [Entry]
        let nextCursor: String?

        func requests(at now: Date) -> [Item] {
            items.compactMap { entry in
                if let until = entry.snoozedUntil, until > now { return nil }
                return Item(botID: botId, bot: botName, updatedAt: entry.updatedAt)
            }
        }
    }

    struct Schedule: Sendable {
        let name: String
        let time: Date
    }

    struct Run: Sendable {
        let name: String?
        let status: String
        let time: Date
    }

    struct History: Decodable, Sendable {
        struct Entry: Decodable, Sendable {
            let automationId: String
            let status: String
            let scheduledFor: Date
        }
        let runs: [Entry]
    }

    struct Automations: Decodable, Sendable {
        struct Entry: Decodable, Sendable {
            struct Once: Decodable, Sendable { let by: Date? }
            let id: String
            let name: String
            let enabled: Bool
            let nextRunAt: Date?
            let once: Once?
        }
        let automations: [Entry]

        func content(history: History, now: Date) -> Content {
            let upcoming = automations.compactMap { entry -> Schedule? in
                guard entry.enabled, let time = entry.nextRunAt ?? entry.once?.by, time >= now else { return nil }
                return Schedule(name: entry.name, time: time)
            }
            let recent = history.runs.map { entry in
                let name = automations.first { $0.id == entry.automationId }?.name
                return Run(name: name, status: entry.status, time: entry.scheduledFor)
            }
            return .automations(next: upcoming.min { $0.time < $1.time }, recent: recent)
        }
    }

    struct Response<Value: Decodable>: Decodable {
        let result: Value
    }

    static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try decoder.decode(Response<Value>.self, from: data).result
    }

    private static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
