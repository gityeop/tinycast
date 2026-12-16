import CoreGraphics
import Foundation

@main
enum WidgetTests {
    static func main() throws {
        let start = WidgetSystem.Ticks(busy: 5, idle: 10)
        precondition(start.usage(since: start) == nil)
        precondition(WidgetSystem.Ticks(busy: 10, idle: 25).usage(since: start) == 0.25)
        let system = WidgetSystem(cpu: 0.2, memory: 0.8, battery: nil, free: 25, capacity: 100)
        precondition(system.readings.map(\.id) == ["CPU", "RAM", "Battery", "Disk free"])
        precondition(system.readings.map(\.value) == ["20%", "80%", "—", "25%"])
        checkSystemLayout(system)
        try checkOrcaAgents()
        try checkOrcaInbox()
        try checkOrcaAutomations()
        checkPlans()
        checkFiles()
        checkDates()
        checkWidths()
        checkDragging()
        checkCascade()
        checkCursorRect()
        checkPaging()
        var row = WidgetLayout()
        for id in ["clock", "notes", "agenda", "links", "extra"] { row.toggle(id) }
        precondition(row.records == ["3:clock", "3:notes", "3:agenda", "3:links"])
        precondition(row.canResize("notes", by: 1))
        row.resize("notes", by: 1)
        precondition(row.records == ["3:clock", "4:notes", "2:agenda", "3:links"])
        row.toggle("agenda")
        precondition(row.canResize("clock", by: 1))
        row.resize("clock", by: 1)
        row.resize("clock", by: 1)
        row.move("clock", by: 2)
        precondition(row.records == ["3:notes", "3:links", "6:clock"])
        let projected = row.available(in: ["clock", "links"])
        precondition(projected.records == ["6:links", "6:clock"])
        precondition(row.slots[2].units == 6)
        row.toggle("notes")
        for expected in [8, 9, 9] {
            row.resize("links", by: 1)
            precondition(row.slots[0].units == expected)
            precondition(WidgetLayout(row.records) == row)
        }
        precondition(WidgetLayout(["6:a", "6:a"]) == nil)
        precondition(WidgetLayout(["3:a", "3:b"]) == nil)
        precondition(WidgetLayout(["5:a", "7:b"]) == nil)
        precondition(WidgetLayout([]) == WidgetLayout())
        precondition(WidgetLayout(["12:ext:demo:stats"])?.ids == ["ext:demo:stats"])
        precondition(WidgetPageStyle.rows.pages(units: 4, count: 12) == 4)
        precondition(WidgetPageStyle.rows.pages(units: 6, count: 6) == 1)
        precondition(WidgetPageStyle.tiles.pages(units: 3, count: 10) == 4)
        precondition(WidgetPageStyle.stats.capacity(units: 8) == 3)
        precondition(WidgetPageStyle.gauges.capacity(units: 4) == 2)
    }

    private static func checkOrcaAgents() throws {
        let response = #"""
        {"result":{"worktrees":[
          {"displayName":"A","address":{"environment":"local","worktree":"identity:one"},"agents":[
            {"state":"done","updatedAt":4000,"prompt":"last\n  request"},
            {"state":"working","updatedAt":3000},
            {"state":"blocked","updatedAt":2000}]},
          {"displayName":"B","address":{"environment":"local","worktree":"folder:two"},"agents":[
            {"state":"waiting","updatedAt":5000},
            {"state":"working","agentWait":{"source":"terminal"},"updatedAt":1000}]}
        ]}}
        """#
        let agents = try OrcaWidget.decode(OrcaWidget.Workspaces.self, from: Data(response.utf8)).agents
        precondition(agents.map(\.state) == [.waiting, .waiting, .waiting, .working, .idle])
        precondition(agents.last?.prompt == "last request")
        let local = ["--environment", "local"]
        let focus = ["window", "focus", "main"]
        let activate = ["worktree", "activate", "--worktree", "identity:one"] + local
        precondition(agents[0].destination.commands == [["open", "--new-window", "--worktree", "folder:two"] + local])
        precondition(agents[1].destination.commands == [focus, activate])
        for width in [2, 3, 4, 6, 8, 12] {
            let page = OrcaWidgetPage(.agents(agents), units: width, page: 0) { _ in "" }
            precondition(page.counts.map(\.value) == [3, 1, 1])
            precondition(page.share?.fraction == 3.0 / 5)
            precondition(page.rows.count == (width < 4 ? 0 : width < 8 ? 2 : 4))
            precondition(page.pages == (width < 4 ? 1 : width < 8 ? 3 : 2))
        }
        let last = OrcaWidgetPage(.agents(agents), units: 4, page: 12) { _ in "" }
        precondition(last.rows.map(\.detail) == ["last request"])
    }

    private static func checkOrcaInbox() throws {
        let roster = #"{"result":{"bots":[{"id":"local","name":"일정"},{"id":"remote","server":{"on":"other"}}]}}"#
        let bots = try OrcaWidget.decode(OrcaWidget.Bots.self, from: Data(roster.utf8))
        precondition(bots.owned.map(\.id) == ["local"])
        let response = #"""
        {"result":{"botId":"local","botName":"일정","items":[
          {"title":"Review","updatedAt":3000,"snoozedUntil":5000,"chat":{"id":"chat:one"},
           "question":{"text":"Context","decisions":[{"question":"When?"},{"question":"Where?"}]}},
          {"title":"Lunch","updatedAt":2000,"snoozedUntil":null,"question":{"text":"Today?"}},
          {"title":"Call","updatedAt":1000,"question":null}
        ]}}
        """#
        let inbox = try OrcaWidget.decode(OrcaWidget.Inbox.self, from: Data(response.utf8))
        let pending = inbox.requests(at: Date(timeIntervalSince1970: 4))
        let list = OrcaWidgetPage(.needsYou(pending), units: 8, page: 0, botIcons: false) { _ in "" }
        precondition(list.counts.first?.value == 2 && list.rows.map(\.title) == ["Today?", "Call"])
        precondition(list.share?.fraction == 0.5)
        let remaining = OrcaWidgetPage(.needsYou(pending), units: 2, page: 0) { _ in "" }
        precondition(remaining.rows.first?.activity == .decision)
        precondition(remaining.rows.first?.destination == .chat(bot: "local", id: nil))
        let items = inbox.requests(at: Date(timeIntervalSince1970: 5))
        let compact = OrcaWidgetPage(.needsYou(items), units: 3, page: 0, botIcons: false) { _ in "" }
        precondition(compact.counts.first?.value == 3 && compact.rows.isEmpty)
        precondition(compact.share?.fraction == 2.0 / 3)
        let empty = OrcaWidgetPage(.needsYou([]), units: 2, page: 0, botIcons: false) { _ in "" }
        precondition(empty.share?.fraction == 0)
        let wide = OrcaWidgetPage(.needsYou(items), units: 8, page: 0, botIcons: false) { _ in "" }
        precondition(wide.rows.map(\.title) == ["When?", "Where?", "Today?", "Call"])
        let chat = ["bot", "chats", "open", "chat:one", "--bot", "local", "--focus", "--environment", "local"]
        let focus = ["window", "focus", "main"]
        precondition(wide.rows[1].destination.commands == [focus, chat])
        precondition(wide.rows.last?.destination.commands == [focus])
        let icons = OrcaWidgetPage(.needsYou(items), units: 2, page: 0) { _ in "" }
        precondition(icons.showsBots && icons.rows.map(\.title) == ["일정"])
        precondition(icons.rows[0].destination.commands == [focus, chat])
        let responseChats = #"{"result":{"chats":[{"id":"other","home":false},{"id":"chat:one","home":true}]}}"#
        let chats = try OrcaWidget.decode(OrcaWidget.Chats.self, from: Data(responseChats.utf8))
        let home = try chats.home(of: "local")
        precondition(home.commands == [focus, chat])
        try checkSnoozedBot()
        try checkPairedBots()
        checkBotIcons()
    }

    private static func checkPairedBots() throws {
        let response = #"""
        {"result":{"environments":[{"id":"local"},{"id":"self","runtimeId":"here"},
         {"id":"peer","runtimeId":"there"},{"id":"alias","runtimeId":"there"},{"id":"peer"},{"id":"other"}]}}
        """#
        let hosts = try OrcaWidget.decode(OrcaWidget.Environments.self, from: Data(response.utf8))
        precondition(hosts.paired(excluding: "here") == ["peer", "other"])
        let peerBots = #"""
        {"result":{"bots":[{"id":"one","name":"Shared"},{"id":"two","name":"Remote"},{"id":"two"},
          {"id":"proxy","server":{"on":"another"}},{"id":"client","client":{}}]}}
        """#
        var remote = try OrcaWidget.decode(OrcaWidget.Bots.self, from: Data(peerBots.utf8)).owned
        precondition(remote.map(\.id) == ["one", "two"])
        for index in remote.indices {
            remote[index].environment = "peer"
            remote[index].working = false
        }
        let local = ["Shared", "Other"].map { OrcaWidget.Bots.Bot(id: $0, name: $0, server: nil) }
        let agent = OrcaWidget.Agent(state: .working, name: "Work", prompt: "", updatedAt: .distantPast,
                                     destination: .main, bot: "Shared")
        let requests = #"""
        {"result":{"botId":"two","botName":"Remote","items":[
          {"title":"Later","updatedAt":2000,"snoozedUntil":5000},{"title":"Now","updatedAt":1000,"chat":{"id":"c"}}]}}
        """#
        let inbox = try OrcaWidget.decode(OrcaWidget.Inbox.self, from: Data(requests.utf8))
        let items = inbox.requests(at: Date(timeIntervalSince1970: 3), environment: "peer")
        let peer = OrcaWidget.BotFeed(roster: remote, items: items)
        let content = OrcaWidget.BotFeed.combine([.init(roster: local, items: []), peer, peer])
        let strip = OrcaWidgetPage(content, units: 4, page: 0, agents: [agent]) { _ in "" }
        precondition(strip.rows.map(\.botID) == ["two", "Shared", "one", "Other"])
        precondition(strip.rows.map(\.activity) == [.decision, .working, .idle, .idle])
        precondition(strip.rows[2].destination == .chat(bot: "one", id: nil, environment: "peer"))
        let open = ["bot", "chats", "open", "c", "--bot", "two", "--focus", "--environment", "peer"]
        precondition(strip.rows[0].destination.commands == [["window", "focus", "main"], open])
        let questions = OrcaWidgetPage(content, units: 4, page: 0, botIcons: false) { _ in "" }
        precondition(questions.counts.first?.value == 1 && questions.rows.map(\.title) == ["Now"])
        precondition(questions.rows.first?.destination == strip.rows[0].destination)
    }

    private static func checkSnoozedBot() throws {
        let response = #"""
        {"result":{"botId":"bot","botName":"Sample","items":[
          {"title":"Review","updatedAt":1000,"snoozedUntil":5000,"question":{"text":"Ready?"}}
        ]}}
        """#
        let inbox = try OrcaWidget.decode(OrcaWidget.Inbox.self, from: Data(response.utf8))
        let roster = [OrcaWidget.Bots.Bot(id: "bot", name: "Sample", server: nil)]
        let working = OrcaWidget.Agent(state: .working, name: "Work", prompt: "", updatedAt: .distantPast,
                                       destination: .main, bot: "Sample")
        func page(_ time: Double, active: Bool = false, icons: Bool = true) -> OrcaWidgetPage {
            let items = inbox.requests(at: Date(timeIntervalSince1970: time))
            return OrcaWidgetPage(.needsYou(items, roster: roster), units: 4, page: 0, botIcons: icons,
                                  agents: active ? [working] : []) { _ in "" }
        }
        precondition(page(4).rows.first?.activity == .idle)
        precondition(page(4, active: true).rows.first?.activity == .working)
        precondition(page(4, icons: false).counts.first?.value == 0 && page(4, icons: false).rows.isEmpty)
        precondition(page(5, active: true).rows.first?.activity == .decision)
        precondition(page(6, icons: false).rows.first?.title == "Ready?")
    }

    private static func checkBotIcons() {
        let empty = OrcaWidgetPage(.needsYou([]), units: 4, page: 0) { _ in "" }
        precondition(empty.showsBots && empty.rows.isEmpty && empty.status.isEmpty && empty.pages == 1)
        func item(_ id: String, _ destination: OrcaWidget.Destination) -> OrcaWidget.Item {
            .init(botID: id, bot: id == "second" ? "first" : id, title: "Test", questions: [],
                  updatedAt: .distantPast, destination: destination)
        }
        let target = OrcaWidget.Destination.chat(bot: "first", id: "chat:newest")
        let items = [item("first", .main), item("second", .main), item("third", .main),
                     item("first", target), item("first", .chat(bot: "first", id: "chat:older"))]
        let bots = ["idle", "first", "active", "resting"].map { (name: String) in
            OrcaWidget.Bots.Bot(id: "id-\(name)", name: name, server: nil)
        }
        let destination = OrcaWidget.Destination.workspace(.init(environment: "local", worktree: "work"))
        let agents = ["first", "active", "active", "idle", "unknown"].map {
            OrcaWidget.Agent(state: $0 == "idle" ? .idle : .working, name: "Folder", prompt: "",
                             updatedAt: .distantPast, destination: destination, bot: $0)
        }
        let inbox = OrcaWidget.Content.needsYou([item("id-first", target)], roster: bots)
        let single = OrcaWidgetPage(inbox, units: 1, page: 0, agents: agents) { _ in "" }
        precondition(single.rows.map(\.activity) == [.decision])
        let narrow = OrcaWidgetPage(inbox, units: 2, page: 0, agents: agents) { _ in "" }
        precondition(narrow.rows.map(\.activity) == [.decision, .working])
        let wide = OrcaWidgetPage(inbox, units: 8, page: 0, agents: agents) { _ in "" }
        precondition(wide.rows.map(\.botID) == ["id-first", "id-active", "id-idle", "id-resting"])
        precondition(wide.rows.map(\.activity) == [.decision, .working, .idle, .idle])
        precondition(wide.rows.map(\.destination) == [target, .chat(bot: "id-active", id: nil),
                                                      .chat(bot: "id-idle", id: nil), .chat(bot: "id-resting", id: nil)])
        let resting = OrcaWidgetPage(.needsYou([], roster: bots), units: 2, page: 0) { _ in "" }
        precondition(resting.rows.map(\.activity) == [.idle, .idle])
        let study = OrcaWidgetPage(inbox, units: 8, page: 0, botIcons: false, agents: agents) { _ in "" }
        precondition(!study.showsBots && study.rows.count == 1)
        let more = (4...15).map { item(String($0), .main) }
        for units in [2, 3, 4, 5, 6, 8, 9, 12] {
            let icons = OrcaWidgetPage(.needsYou(items + more), units: units, page: 3) { _ in "" }
            precondition(icons.rows.count == units && icons.pages == 1)
            precondition(icons.rows.prefix(2).map(\.title) == ["first", "first"])
            precondition(icons.rows[0].destination == target && icons.rows[1].destination == .main)
            precondition(icons.rows.allSatisfy { $0.detail.isEmpty && $0.hint.isEmpty })
        }
    }

    private static func checkOrcaAutomations() throws {
        let response = #"""
        {"result":{"automations":[
          {"id":"a","name":"Paused","enabled":false,"nextRunAt":1500},
          {"id":"b","name":"Daily","enabled":true,"nextRunAt":3000},
          {"id":"c","name":"Reminder","enabled":true,"nextRunAt":null,"once":{"by":2000}},
          {"id":"d","name":"Event","enabled":true,"nextRunAt":null},
          {"id":"e","name":"Past","enabled":true,"nextRunAt":500}
        ]}}
        """#
        let runs = #"""
        {"result":{"runs":[
          {"automationId":"b","status":"completed","scheduledFor":700},
          {"automationId":"gone","status":"dispatch_failed","scheduledFor":100}
        ]}}
        """#
        let list = try OrcaWidget.decode(OrcaWidget.Automations.self, from: Data(response.utf8))
        let history = try OrcaWidget.decode(OrcaWidget.History.self, from: Data(runs.utf8))
        let content = list.content(history: history, now: Date(timeIntervalSince1970: 1))
        let page = OrcaWidgetPage(content, units: 8, page: 0) { String(Int(($0.timeIntervalSince1970 * 1000).rounded())) }
        precondition(page.rows.map(\.title) == ["2000", "Completed", "Dispatch Failed"])
        precondition(page.share?.fraction == 0.5)
        precondition(page.rows.map(\.detail) == ["Reminder", "Daily · 700", "100"])
    }

    private static func checkSystemLayout(_ system: WidgetSystem) {
        for units in 2...4 {
            let first = WidgetSystem.Layout(units: units, page: 0)
            let second = WidgetSystem.Layout(units: units, page: 1)
            precondition(first.pages == 2 && second.pages == 2)
            precondition(system.readings[first.visible].map(\.id) == ["CPU", "RAM"])
            precondition(system.readings[second.visible].map(\.id) == ["Battery", "Disk free"])
        }
        for units in [5, 6, 8, 9, 12] {
            for page in 0...1 {
                let layout = WidgetSystem.Layout(units: units, page: page)
                precondition(layout.pages == 1 && layout.visible == system.readings.indices)
            }
        }
    }

    private static func checkDragging() {
        let two = WidgetLayout(["6:a", "6:b"])!
        let middle = two.edge(after: 0, width: 608, gap: 8)!
        for (delta, width) in [(-500.0, 3), (-100, 4), (-49.5, 6), (50.5, 8), (124, 8), (500, 9)] {
            let released = middle.released(at: delta)
            precondition(released.slots.map(\.units) == [width, 12 - width])
            precondition(WidgetLayout(released.records) == released)
        }
        let three = WidgetLayout(["4:a", "4:b", "4:c"])!
        let second = three.edge(after: 1, width: 616, gap: 8)!
        let wide = second.released(at: 43)
        precondition(wide.records == ["4:a", "5:b", "3:c"] && WidgetLayout(wide.records) == wide)
        precondition(WidgetPageStyle.gauges.capacity(units: 5) == 2)
        precondition(wide.edge(after: 1, width: 616, gap: 8)!.released(at: -50) == three)
        let fixed = WidgetLayout(["12:a"])!
        precondition(!fixed.hasAdjustableWidths && fixed.edge(after: 0, width: 734, gap: 8) == nil)
        let four = WidgetLayout(["3:a", "3:b", "3:c", "3:d"])!
        let widths = four.cardWidths(in: 624, gap: 8)
        for index in 0..<3 {
            let edge = four.edge(after: index, width: 624, gap: 8)!
            for dx in [-54.0, -26, -24, -1.25, 0, 1.25, 24, 26, 54] {
                let live = edge.widths(from: widths, translation: dx)
                let movement = max(-50, min(50, dx))
                precondition(live[index] == 150 + movement && live[index + 1] == 150 - movement)
                precondition(live.prefix(index) == widths.prefix(index))
                precondition(live.dropFirst(index + 2) == widths.dropFirst(index + 2))
                let released = edge.released(at: dx)
                precondition(released.ids == four.ids && WidgetLayout(released.records) == released)
                precondition(released.slots[index].units == (abs(dx) < 25 ? 3 : dx < 0 ? 2 : 4))
                precondition(edge.layout == four)
            }
        }
        let original = WidgetLayout(["3:a", "2:b", "4:c", "3:d"])!
        let edge = original.edge(after: 2, width: 624, gap: 8)!
        let start = original.cardWidths(in: 624, gap: 8)
        precondition(edge.widths(from: start, translation: -104) == [150, 100, 150, 200])
        precondition(edge.released(at: -104).records == ["3:a", "2:b", "3:c", "4:d"])
        precondition(original.edge(after: 3, width: 624, gap: 8) == nil)
        let locked = WidgetLayout(["2:a", "2:b", "4:c", "4:d"])!
        precondition(locked.edge(after: 0, width: 624, gap: 8) != nil)
        precondition(locked.edge(after: 2, width: 624, gap: 8) == nil)
        var pairs = four
        pairs.resize("a", by: 1)
        pairs.resize("c", by: 1)
        precondition(pairs.slots.map(\.units) == [4, 2, 4, 2])
        precondition(WidgetLayout(pairs.records) == pairs)
        precondition(!pairs.canResize("c", by: 1) && !pairs.canResize("b", by: -1))
        precondition(WidgetLayout(["1:a", "4:b", "4:c", "3:d"]) == nil)
        precondition(WidgetPageStyle.gauges.capacity(units: 2) == 1)
    }

    private static func checkCascade() {
        func check(_ units: [Int], edge index: Int, drag: CGFloat, live: [CGFloat], snap: [Int]) {
            let layout = WidgetLayout(units.enumerated().map { "\($0.element):\($0.offset)" })!
            let width = CGFloat(600 + (units.count - 1) * 8)
            let edge = layout.edge(after: index, width: width, gap: 8)!
            let original = layout.cardWidths(in: width, gap: 8)
            let preview = edge.widths(from: original, translation: drag)
            precondition(preview == live && preview.reduce(0, +) == 600)
            precondition(preview.prefix(index) == original.prefix(index))
            precondition(edge.widths(from: original, translation: 0) == original)
            let released = edge.released(at: drag)
            precondition(released.ids == layout.ids && released.slots.map(\.units) == snap)
            precondition(WidgetLayout(released.records) == released)
            var keyboard = layout
            let id = layout.ids[index]
            let step = (snap[index] - units[index]).signum()
            for _ in 0..<abs(snap[index] - units[index]) {
                precondition(keyboard.canResize(id, by: step))
                keyboard.resize(id, by: step)
            }
            precondition(keyboard == released)
        }

        check([2, 3, 4, 3], edge: 1, drag: -42, live: [100, 108, 200, 192], snap: [2, 2, 4, 4])
        check([4, 3, 2, 3], edge: 1, drag: 42, live: [200, 192, 100, 108], snap: [4, 4, 2, 2])
        check([2, 2, 4, 4], edge: 0, drag: 90, live: [190, 100, 110, 200], snap: [4, 2, 2, 4])
        check([4, 4, 2, 2], edge: 0, drag: -90, live: [110, 200, 190, 100], snap: [2, 4, 4, 2])
        check([4, 3, 3, 2], edge: 0, drag: -38, live: [162, 188, 150, 100], snap: [3, 4, 3, 2])
        check([4, 3, 3, 2], edge: 0, drag: -88, live: [112, 200, 188, 100], snap: [2, 4, 4, 2])
        check([2, 3, 3, 4], edge: 0, drag: 88, live: [188, 100, 112, 200], snap: [4, 2, 2, 4])
        check([4, 4, 4], edge: 0, drag: 83, live: [283, 150, 167], snap: [6, 3, 3])
        check([3, 2, 4, 3], edge: 2, drag: -125, live: [150, 100, 150, 200], snap: [3, 2, 3, 4])
        check([3, 4, 2, 3], edge: 2, drag: 125, live: [150, 200, 150, 100], snap: [3, 4, 3, 2])
        let blocked = WidgetLayout(["2:a", "3:b", "3:c", "4:d"])!
        precondition(!blocked.canResize("c", by: -1) && !blocked.canResize("d", by: -1))
        precondition(blocked.edge(after: 2, width: 624, gap: 8)!.released(at: -50) == blocked)
    }

    private static func checkCursorRect() {
        let handle = CGRect(x: 0, y: 0, width: 28, height: 28)
        let clipped = CGRect(x: 0, y: 20, width: 36, height: 40)
        let outside = CGRect(x: 0, y: 40, width: 28, height: 28)
        precondition(!handle.intersection(outside).origin.x.isFinite)
        precondition(WidgetResizeGeometry.cursorRect(bounds: handle, visible: handle) == handle)
        precondition(WidgetResizeGeometry.cursorRect(bounds: handle, visible: clipped)
            == CGRect(x: 0, y: 20, width: 28, height: 8))
        let invalid: [CGRect] = [
            .null, .infinite, .zero, outside, handle.offsetBy(dx: 28, dy: 0),
            CGRect(x: CGFloat.nan, y: 0, width: 28, height: 28),
            CGRect(x: 0, y: CGFloat.infinity, width: 28, height: 28),
            CGRect(x: 0, y: 0, width: -1, height: 28),
            CGRect(x: 0, y: 0, width: 28, height: CGFloat.infinity)
        ]
        for rect in invalid {
            precondition(WidgetResizeGeometry.cursorRect(bounds: handle, visible: rect) == nil)
            precondition(WidgetResizeGeometry.cursorRect(bounds: rect, visible: handle) == nil)
        }
    }

    private static func checkPaging() {
        for count in 2...4 {
            for current in 0..<count {
                let next = WidgetPaging.Turn(after: current, step: 1, count: count)
                let back = WidgetPaging.Turn(after: current, step: -1, count: count)
                precondition(next.to == (current + 1) % count && back.to == (current + count - 1) % count)
                precondition(next.offsets(progress: 0) == (0, 1) && next.offsets(progress: 1) == (-1, 0))
                precondition(back.offsets(progress: 0) == (0, -1) && back.offsets(progress: 1) == (1, 0))
                precondition(next.offsets(progress: 0.25) == (-0.25, 0.75))
                precondition(back.offsets(progress: 0.25) == (0.25, -0.75))
            }
        }
        precondition(WidgetPaging.Turn(after: 3, step: 1, count: 2).to == 0)
        var paging = WidgetPaging()
        precondition(paging.swipe(delta: -10, began: true) == nil)
        precondition(paging.swipe(delta: -14, began: false) == 1)
        precondition(paging.swipe(delta: -50, began: false) == nil)
        precondition(paging.swipe(delta: 60, began: true) == -1)
        precondition(paging.wheel(delta: -1, at: 1) == 1)
        precondition(paging.wheel(delta: -1, at: 1.05) == nil)
        precondition(paging.wheel(delta: 1, at: 1.3) == -1)
    }

    private static func checkPlans() {
        func response(_ body: String) -> WidgetPlan.Read {
            let reply = #"{"request_id":"oncast-usage","subtype":"success","response":\#(body)}"#
            return WidgetPlan.claude("other event\n{\"response\":\(reply)}\n")
        }
        let missing = WidgetPlan.claude(nil)
        precondition(missing == .notConnected)
        precondition(response(#"{"rate_limits_available":false,"subscription_type":null}"#) == .unavailable)
        precondition(WidgetPlan.visible(codex: nil, claude: missing).isEmpty)
        precondition(WidgetPlan.claude("") == .unavailable)
        let codex = WidgetPlan(name: "Codex", windows: [])
        precondition(WidgetPlan.visible(codex: codex, claude: missing) == [codex])
        let weekly = #"{"utilization":23.5,"resets_at":"2026-12-13T10:00:00.000000+00:00"}"#
        let session = #"{"utilization":100,"resets_at":"2026-12-13T10:00:00Z"}"#
        func plans(_ short: String) -> WidgetPlan.Read {
            let limits = #"{"five_hour":\#(short),"seven_day":\#(weekly)}"#
            return response(#"{"subscription_type":"max","rate_limits_available":true,"rate_limits":\#(limits)}"#)
        }
        let both = WidgetPlan.visible(codex: codex, claude: plans(session))
        precondition(both.map(\.name) == ["Claude", "Codex"])
        let weeklyOnly = WidgetPlan(name: "Codex", windows: [both[0].windows[1]])
        precondition(WidgetPlan.periods(in: [both[0], weeklyOnly]) == ["5h", "7d"])
        precondition(WidgetPlan.periods(in: [weeklyOnly]) == ["7d"])
        precondition(WidgetPlan.periods(in: [codex]).isEmpty)
        let windows = both[0].windows
        precondition(windows.map(\.remaining) == [0, 76.5])
        precondition(windows[0].reset != nil && windows[0].reset == windows[1].reset)
        let partial = WidgetPlan.visible(codex: nil, claude: plans("null"))
        precondition(partial[0].windows.map(\.remaining) == [100, 76.5])
        precondition(partial[0].windows[0].notStarted && partial[0].windows[0].reset == nil)
        let precise = plans(#"{"utilization":14,"utilization_precise":14.5,"resets_at":"2026-12-13T09:00:00Z"}"#)
        guard case .connected(let active) = precise else { preconditionFailure() }
        precondition(active.windows[0].remaining == 85.5 && !active.windows[0].notStarted)
        precondition(active.windows[0].reset != nil)
        let noSession = #"{"seven_day":\#(weekly)}"#
        let omitted = response(#"{"subscription_type":"max","rate_limits_available":true,"rate_limits":\#(noSession)}"#)
        guard case .connected(let unknown) = omitted else { preconditionFailure() }
        precondition(unknown.windows[0].remaining == nil && !unknown.windows[0].notStarted)
    }

    private static func checkFiles() {
        func file(_ name: String, _ time: Double) -> WidgetRecentFile {
            .init(url: URL(filePath: "/sample/" + name, directoryHint: .notDirectory),
                  date: Date(timeIntervalSince1970: time))
        }
        let files = [file("older", 1), file("a", 0), file("a", 3), file(".secret", 8), file("a.part", 9)]
        precondition(WidgetRecentFile.newest(files) == [file("a", 3), file("older", 1)])
        precondition(WidgetRecentFile.newest((0..<20).map { file(String($0), Double($0)) }).count == 12)
    }

    private static func checkDates() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let from = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 23))!
        let record = "2026-03-09:Project: launch"
        let day = WidgetMilestone(record: record, calendar: calendar)!
        precondition(day.days(from: from, calendar: calendar) == 1)
        precondition(day.badge(from: day.date, calendar: calendar) == "D-Day")
        precondition(day.badge(from: day.date.addingTimeInterval(86400), calendar: calendar) == "D+1")
        precondition(!WidgetMilestone.valid([record, record], calendar: calendar))
        precondition(!WidgetMilestone.valid(["2026-02-29:Bad"], calendar: calendar))
        precondition(WidgetCities.valid(WidgetCities.initial))
        precondition(!WidgetCities.valid(["Asia/Seoul", "Asia/Seoul"]))
        precondition(!WidgetCities.valid(["Asia/Seoul", "Unknown/Zone"]))
        let seoul = TimeZone(identifier: "Asia/Seoul")!
        precondition(WidgetCities.dayOffset(at: from, zone: seoul, local: calendar) == 1)
        precondition(WidgetCities.name("America/New_York") == "New York")
    }

    private static func checkWidths() {
        var row = WidgetLayout()
        func check(_ units: [Int]) {
            precondition(row.slots.map(\.units) == units)
            for width: CGFloat in [734, 617, 803.5] {
                let gap: CGFloat = 8
                let widths = row.cardWidths(in: width, gap: gap)
                let gaps = gap * CGFloat(units.count - 1)
                precondition(widths.count == units.count)
                precondition(abs(widths.reduce(0, +) + gaps - width) < 0.0001)
                for (actual, weight) in zip(widths, units) {
                    precondition(abs(actual - (width - gaps) * CGFloat(weight) / 12) < 0.0001)
                }
            }
        }

        row.toggle("clock")
        check([12])
        row.resize("clock", by: -1)
        check([12])
        row.toggle("notes")
        check([6, 6])
        for pair in [[4, 8], [3, 9], [4, 8], [6, 6], [8, 4], [9, 3]] {
            row.resize("clock", by: pair[0] - row.slots[0].units)
            check(pair)
        }
        row.toggle("agenda")
        check([4, 4, 4])
        row.resize("notes", by: 1)
        check([4, 5, 3])
        precondition(row.available(in: ["clock"]).cardWidths(in: 734, gap: 8) == [734])
        row.resize("notes", by: -1)
        check([4, 4, 4])
        row.resize("agenda", by: 1)
        check([4, 4, 4])
        row.toggle("links")
        check([3, 3, 3, 3])
        row.toggle("links")
        check([4, 4, 4])
        row.resize("clock", by: 1)
        check([5, 3, 4])
        row.resize("clock", by: 1)
        check([6, 3, 3])
        row.toggle("notes")
        check([6, 6])
        row.resize("clock", by: 1)
        row.toggle("agenda")
        check([12])
    }
}
