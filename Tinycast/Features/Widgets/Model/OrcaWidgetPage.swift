import Foundation

struct OrcaWidgetPage {
    enum BotActivity: Sendable {
        case decision, working, idle
    }

    struct Count {
        let symbol: String
        let label: String
        let value: Int
    }

    struct Row {
        let symbol: String
        let title: String
        let detail: String
        var hint = ""
        var destination = OrcaWidget.Destination.main
        var botID = ""
        var activity = BotActivity.idle

        var label: String { [title, detail, hint].filter { !$0.isEmpty }.joined(separator: "\n") }
    }

    let compact: Bool
    var showsBots = false
    var counts: [Count] = []
    var rows: [Row] = []
    var pages = 1
    var status = ""
    var loading = false

    init(_ content: OrcaWidget.Content?, units: Int, page: Int,
         agents: [OrcaWidget.Agent] = [], formatTime: (Date) -> String) {
        compact = units < 4
        switch content {
        case .agents(let agents):
            counts = OrcaWidget.Agent.State.allCases.map { state in
                Count(symbol: state.symbol, label: state.label, value: agents.filter { $0.state == state }.count)
            }
            guard !compact else { return }
            rows = agents.map {
                Row(symbol: $0.state.symbol, title: $0.name, detail: $0.prompt, hint: $0.state.label,
                    destination: $0.destination)
            }
        case .bots(let items, let roster):
            showsBots = true
            rows = Self.botRows(items, roster: roster, agents: agents, limit: units)
            return
        case .automations(let next, let recent):
            if let next {
                rows.append(Row(symbol: "clock", title: formatTime(next.time), detail: next.name))
            }
            for run in recent {
                let status = run.status.replacingOccurrences(of: "_", with: " ").capitalized
                let detail = [run.name, formatTime(run.time)].compactMap { $0 }.joined(separator: " · ")
                rows.append(Row(symbol: "clock.arrow.circlepath", title: status, detail: detail))
            }
            if rows.isEmpty { status = "No runs" }
        case .unavailable: status = "Orca unavailable"
        case nil:
            status = "Checking Orca…"
            loading = true
        }
        let capacity = units >= 8 ? 4 : 2
        pages = max(1, (rows.count + capacity - 1) / capacity)
        rows = Array(rows.dropFirst(min(page, pages - 1) * capacity).prefix(capacity))
    }

    private static func botRows(_ items: [OrcaWidget.Item], roster: [OrcaWidget.Bots.Bot],
                                agents: [OrcaWidget.Agent], limit: Int) -> [Row] {
        var seen: Set<String> = []
        var rows: [Row] = []
        for item in items where seen.insert(item.botID).inserted {
            rows.append(Row(symbol: "", title: item.bot, detail: "", destination: .bot(id: item.botID),
                            botID: item.botID, activity: .decision))
            if rows.count == limit { return rows }
        }
        // Worktree ps reports names, which are unique only within a host.
        let working = Set(agents.lazy.filter { $0.state == .working }.compactMap(\.bot))
        let remaining = roster.filter { !seen.contains($0.id) }
        for activity in [BotActivity.working, .idle] {
            for bot in remaining {
                guard let name = bot.name, (bot.working ?? working.contains(name)) == (activity == .working) else { continue }
                let home = OrcaWidget.Destination.bot(id: bot.id)
                rows.append(Row(symbol: "", title: name, detail: "", destination: home, botID: bot.id, activity: activity))
                if rows.count == limit { return rows }
            }
        }
        return rows
    }
}

private extension OrcaWidget.Agent.State {
    var symbol: String {
        switch self {
        case .waiting: "hand.raised"
        case .working: "play.fill"
        case .idle: "pause.fill"
        }
    }

    var label: String {
        switch self {
        case .waiting: "Waiting"
        case .working: "Running"
        case .idle: "Idle"
        }
    }
}
