import Foundation

enum OrcaWidget {
    static let id = "orca-needs-you"

    enum Content: Sendable {
        case bots([Item], roster: [Bots.Bot] = [])
        case unavailable
    }

    struct Workspaces: Decodable, Sendable {
        struct Workspace: Decodable, Sendable {
            struct Session: Decodable, Sendable {
                struct Wait: Decodable, Sendable {}
                let state: String
                let agentWait: Wait?
            }
            let bot: String?
            let agents: [Session]
        }
        let worktrees: [Workspace]

        var workingBots: Set<String> {
            Set(worktrees.compactMap { tree in
                tree.agents.contains { $0.state == "working" && $0.agentWait == nil } ? tree.bot : nil
            })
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

    struct Response<Value: Decodable>: Decodable {
        let result: Value
    }

    static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try decoder.decode(Response<Value>.self, from: data).result
    }
}
