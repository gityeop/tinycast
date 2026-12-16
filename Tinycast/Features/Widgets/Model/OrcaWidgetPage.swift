import Foundation

struct OrcaWidgetPage {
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

        var label: String { [title, detail, hint].filter { !$0.isEmpty }.joined(separator: "\n") }
    }

    let compact: Bool
    var counts: [Count] = []
    var rows: [Row] = []
    var pages = 1
    var status = ""
    var loading = false

    init(_ content: OrcaWidget.Content?, units: Int, page: Int, formatTime: (Date) -> String) {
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
        case .needsYou(let items):
            counts = [Count(symbol: "questionmark.bubble", label: "Needs you", value: items.count)]
            guard !compact else { return }
            rows = items.flatMap { item in
                let questions = item.questions.isEmpty ? [item.title] : item.questions
                let detail = item.questions.isEmpty ? item.bot : item.bot + " · " + item.title
                return questions.map { question in
                    Row(symbol: "", title: question, detail: detail, destination: item.destination)
                }
            }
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
