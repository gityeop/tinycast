import Foundation

enum OrcaWidget: String, CaseIterable, Sendable {
    case agents = "orca-agents"
    case needsYou = "orca-needs-you"
    case automations = "orca-automations"

    enum Content: Sendable {
        case agents([Agent])
        case needsYou([Item], roster: [Bots.Bot] = [])
        case automations(next: Schedule?, recent: [Run])
        case unavailable
    }

    enum Destination: Equatable, Sendable {
        case main
        case workspace(Address)
        case chat(bot: String, id: String)

        var commands: [[String]] {
            // Selecting content in Orca does not bring the desktop window forward.
            let focus = ["window", "focus", "main"]
            switch self {
            case .main: return [focus]
            case .workspace(let address):
                let target = ["--worktree", address.worktree, "--environment", address.environment]
                if address.worktree.hasPrefix("folder:") { return [["open", "--new-window"] + target] }
                return [focus, ["worktree", "activate"] + target]
            case .chat(let bot, let id):
                return [focus, ["bot", "chats", "open", id, "--bot", bot, "--focus", "--environment", "local"]]
            }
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

    struct Bots: Decodable, Sendable {
        struct Bot: Decodable, Sendable {
            struct Server: Decodable, Sendable {}
            let id: String
            let name: String?
            let server: Server?
        }
        let bots: [Bot]
        var local: [String] { bots.filter { $0.server == nil }.map(\.id) }
    }

    struct Chats: Decodable, Sendable {
        struct MissingHome: Error {}

        struct Chat: Decodable, Sendable {
            let id: String
            let home: Bool
        }
        let chats: [Chat]

        func home(of bot: String) throws -> Destination {
            guard let home = chats.first(where: \.home) else { throw MissingHome() }
            return .chat(bot: bot, id: home.id)
        }
    }

    struct Item: Sendable {
        let botID: String
        let bot: String
        let title: String
        let questions: [String]
        let updatedAt: Date
        let destination: Destination
    }

    struct Inbox: Decodable, Sendable {
        struct Entry: Decodable, Sendable {
            struct Chat: Decodable, Sendable { let id: String }
            struct Question: Decodable, Sendable {
                struct Decision: Decodable, Sendable { let question: String }
                let text: String
                let decisions: [Decision]?

                var lines: [String] {
                    guard let decisions, !decisions.isEmpty else { return [oneLine(text)] }
                    return decisions.map { oneLine($0.question) }
                }
            }
            let title: String
            let question: Question?
            let chat: Chat?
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
                return Item(botID: botId, bot: botName, title: entry.title, questions: entry.question?.lines ?? [],
                            updatedAt: entry.updatedAt, destination: entry.chat.map { .chat(bot: botId, id: $0.id) } ?? .main)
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
