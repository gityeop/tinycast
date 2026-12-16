import Foundation

struct OrcaWidgetPage {
    enum BotActivity: Sendable {
        case decision, working, idle
    }

    struct Row {
        let botID: String
        let title: String
        let activity: BotActivity

        // The desktop resolves paired bots too. CLI --focus targets the hosting Mac.
        var destination: URL { URL(string: "orca://bot")!.appending(component: botID) }
    }

    var rows: [Row] = []
    var status = ""
    var loading = false

    init(_ content: OrcaWidget.Content?, units: Int) {
        switch content {
        case .bots(let items, let roster):
            var seen: Set<String> = []
            for item in items where seen.insert(item.botID).inserted {
                rows.append(Row(botID: item.botID, title: item.bot, activity: .decision))
                if rows.count == units { return }
            }
            let remaining = roster.filter { !seen.contains($0.id) }
            for activity in [BotActivity.working, .idle] {
                for bot in remaining {
                    guard let name = bot.name, (bot.working == true) == (activity == .working) else { continue }
                    rows.append(Row(botID: bot.id, title: name, activity: activity))
                    if rows.count == units { return }
                }
            }
        case .unavailable: status = "Orca unavailable"
        case nil:
            status = "Checking Orca…"
            loading = true
        }
    }
}
