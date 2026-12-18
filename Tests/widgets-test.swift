import CoreGraphics
import Foundation

@main
enum WidgetTests {
    static func main() throws {
        let start = WidgetSystem.Ticks(busy: 5, idle: 10)
        precondition(start.usage(since: start) == nil)
        precondition(WidgetSystem.Ticks(busy: 10, idle: 25).usage(since: start) == 0.25)
        let system = WidgetSystem(cpu: 0.2, memory: 0.8, battery: nil, free: 25, capacity: 100)
        precondition(system.readings.map(\.id) == ["CPU", "RAM", "Battery", "Disk used"])
        precondition(system.readings.map(\.value) == ["20%", "80%", "—", "75%"])
        checkSystemLayout(system)
        checkDiskUsage()
        checkRetiredSlots()
        try checkBotActivity()
        try checkOrcaInbox()
        checkPlans()
        checkFiles()
        checkDates()
        checkWidths()
        checkGrid()
        checkMoving()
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

    private static func checkRetiredSlots() {
        let saved = ["4:clock", "8:orca-needs-you"]
        precondition(WidgetLayout(saved)?.records == saved)
        precondition(WidgetLayout(["12:orca-agents"])?.records == [])
        precondition(WidgetLayout(["6:orca-agents", "6:orca-automations"])?.records == [])
        precondition(WidgetLayout(["8:orca-automations", "4:orca-needs-you"])?.records == ["12:\(OrcaWidget.id)"])
        let mixed = ["2:clock", "3:orca-automations", "4:orca-needs-you", "3:orca-agents"]
        precondition(WidgetLayout(mixed)?.records == saved)
        let row = WidgetLayout(["2:orca-agents", "2:ext:demo:stats", "4:notes", "4:clock"])!
        precondition(row.ids == ["ext:demo:stats", "notes", "clock"])
        precondition(WidgetLayout(row.records) == row)
    }

    private static func checkBotActivity() throws {
        let response = #"""
        {"result":{"worktrees":[
          {"bot":"Busy","agents":[{"state":"idle"},{"state":"working"}]},
          {"bot":"Waiting","agents":[{"state":"working","agentWait":{}}]},
          {"bot":"Rest","agents":[{"state":"idle"}]},
          {"agents":[{"state":"working"}]}
        ]}}
        """#
        let work = try OrcaWidget.decode(OrcaWidget.Workspaces.self, from: Data(response.utf8))
        precondition(work.workingBots == ["Busy"])
    }

    private static func checkOrcaInbox() throws {
        let roster = #"{"result":{"bots":[{"id":"local","name":"일정"},{"id":"remote","server":{"on":"other"}}]}}"#
        let bots = try OrcaWidget.decode(OrcaWidget.Bots.self, from: Data(roster.utf8))
        precondition(bots.owned.map(\.id) == ["local"])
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
        for index in remote.indices { remote[index].working = false }
        let local = ["Shared", "Other"].map {
            OrcaWidget.Bots.Bot(id: $0, name: $0, server: nil, working: $0 == "Shared")
        }
        let requests = #"""
        {"result":{"botId":"two","botName":"Remote","items":[
          {"title":"Later","updatedAt":2000,"snoozedUntil":5000},{"title":"Now","updatedAt":1000,"chat":{"id":"c"}}]}}
        """#
        let inbox = try OrcaWidget.decode(OrcaWidget.Inbox.self, from: Data(requests.utf8))
        let items = inbox.requests(at: Date(timeIntervalSince1970: 3))
        let peer = OrcaWidget.BotFeed(roster: remote, items: items)
        let content = OrcaWidget.BotFeed.combine([.init(roster: local, items: []), peer, peer])
        let strip = OrcaWidgetPage(content, units: 4)
        precondition(strip.rows.map(\.botID) == ["two", "Shared", "one", "Other"])
        precondition(strip.rows.map(\.activity) == [.decision, .working, .idle, .idle])
        precondition(strip.rows.map(\.destination) == ["two", "Shared", "one", "Other"].map {
            URL(string: "orca://bot/\($0)")!
        })
    }

    private static func checkSnoozedBot() throws {
        let response = #"""
        {"result":{"botId":"bot","botName":"Sample","items":[
          {"title":"Review","updatedAt":1000,"snoozedUntil":5000,"question":{"text":"Ready?"}}
        ]}}
        """#
        let inbox = try OrcaWidget.decode(OrcaWidget.Inbox.self, from: Data(response.utf8))
        func page(_ time: Double, active: Bool = false) -> OrcaWidgetPage {
            let items = inbox.requests(at: Date(timeIntervalSince1970: time))
            let bot = OrcaWidget.Bots.Bot(id: "bot", name: "Sample", server: nil, working: active)
            return OrcaWidgetPage(.bots(items, roster: [bot]), units: 4)
        }
        precondition(page(4).rows.first?.activity == .idle)
        precondition(page(4, active: true).rows.first?.activity == .working)
        precondition(page(5, active: true).rows.first?.activity == .decision)
    }

    private static func checkBotIcons() {
        let empty = OrcaWidgetPage(.bots([]), units: 4)
        precondition(empty.rows.isEmpty && empty.status.isEmpty)
        func item(_ id: String) -> OrcaWidget.Item {
            .init(botID: id, bot: id == "second" ? "first" : id, updatedAt: .distantPast)
        }
        let items = ["first", "second", "third", "first", "first"].map(item)
        let bots = ["idle", "first", "active", "resting"].map { (name: String) in
            OrcaWidget.Bots.Bot(id: "id-\(name)", name: name, server: nil, working: name == "active" || name == "first")
        }
        let inbox = OrcaWidget.Content.bots([item("id-first")], roster: bots)
        let single = OrcaWidgetPage(inbox, units: 1)
        precondition(single.rows.map(\.activity) == [.decision])
        let narrow = OrcaWidgetPage(inbox, units: 2)
        precondition(narrow.rows.map(\.activity) == [.decision, .working])
        let wide = OrcaWidgetPage(inbox, units: 8)
        precondition(wide.rows.map(\.botID) == ["id-first", "id-active", "id-idle", "id-resting"])
        precondition(wide.rows.map(\.activity) == [.decision, .working, .idle, .idle])
        precondition(wide.rows.allSatisfy { $0.destination.path == "/" + $0.botID })
        let more = (4...15).map { item(String($0)) }
        for units in [2, 3, 4, 5, 6, 8, 9, 12] {
            let icons = OrcaWidgetPage(.bots(items + more), units: units)
            precondition(icons.rows.count == units)
            precondition(icons.rows.prefix(2).map(\.title) == ["first", "first"])
            precondition(icons.rows[0].destination != icons.rows[1].destination)
        }
    }

    private static func checkDiskUsage() {
        func disk(_ free: Int64?, _ capacity: Int64?) -> WidgetSystem.Reading {
            WidgetSystem(cpu: nil, memory: nil, battery: nil, free: free, capacity: capacity).readings[3]
        }
        let sample = disk(241_010_085_592, 994_631_127_040)
        precondition(sample.fraction == 753_621_041_448.0 / 994_631_127_040.0)
        precondition(sample.value == "76%")
        let used = 753.62.formatted()
        let total = 994.63.formatted()
        let free = 241.01.formatted()
        precondition(sample.detail == "\(used) GB of \(total) GB · Disk free: \(free) GB")
        precondition(disk(0, 100).value == "100%")
        precondition(disk(100, 100).value == "0%")
        for missing in [disk(nil, 100), disk(50, nil), disk(0, 0), disk(-1, 100), disk(101, 100)] {
            precondition(missing.value == "—" && missing.detail == nil && missing.fraction == nil)
        }
    }

    private static func checkSystemLayout(_ system: WidgetSystem) {
        for units in 2...4 {
            let first = WidgetSystem.Layout(units: units, page: 0)
            let second = WidgetSystem.Layout(units: units, page: 1)
            precondition(first.pages == 2 && second.pages == 2)
            precondition(system.readings[first.visible].map(\.id) == ["CPU", "RAM"])
            precondition(system.readings[second.visible].map(\.id) == ["Battery", "Disk used"])
        }
        for units in [5, 6, 8, 9, 12] {
            for page in 0...1 {
                let layout = WidgetSystem.Layout(units: units, page: page)
                precondition(layout.pages == 1 && layout.visible == system.readings.indices)
            }
        }
    }

    private static func checkGrid() {
        let single = WidgetLayout(["2:a", "4:b", "3:c", "3:d"])!
        var grid = WidgetGrid(rows: [WidgetLayout(["6:a", "6:b"])!, WidgetLayout(["6:c", "6:d"])!])
        let pair = [["4:b", "8:a"], ["3:d", "9:c"]]
        for mode: Bool? in [nil, false, true] {
            let saved = WidgetGrid.savedRecords(single: single.records, pair: pair, twoRows: mode)
            precondition(saved == (mode == true ? pair : [single.records, []]))
        }
        precondition(WidgetGrid.savedRecords(single: nil, pair: pair, twoRows: nil) == pair)
        precondition(WidgetGrid.savedRecords(single: nil, pair: pair, twoRows: false) == [[], []])
        precondition(WidgetGrid.savedRecords(single: [], pair: pair, twoRows: false) == [[], []])
        precondition(WidgetGrid.savedRecords(single: single.records, pair: nil, twoRows: nil) == [single.records, []])
        precondition(WidgetGrid.doubleRecords([]) == [[], []])
        precondition(WidgetGrid.doubleRecords(grid.records) == grid.records)
        precondition(WidgetGrid.doubleRecords([[], []]) == [[], []])
        precondition(WidgetGrid.doubleRecords([["12:a"], ["12:a"]]) == nil)
        precondition(WidgetGrid.doubleRecords([["6:a"], []]) == nil)
        precondition(WidgetGrid.doubleRecords([single.records]) == nil)
        grid.resize("a", by: -1)
        precondition(grid.records == [["4:a", "8:b"], ["6:c", "6:d"]])
        precondition(grid.horizontal(from: "b", step: 1) == "a")
        precondition(grid.horizontal(from: "c", step: -1) == "d")
        precondition(grid.vertical(from: "b", step: 1) == "d")
        precondition(grid.vertical(from: "c", step: -1) == "a")
        precondition(grid.vertical(from: "c", step: 1) == nil)
        precondition(grid.available(in: ["b"]).records == [["12:b"]])
        grid.drop("a", in: 1, onto: "d")
        precondition(grid.records == [["12:b"], ["4:c", "4:a", "4:d"]])
        grid.drop("b", in: 1, onto: "c")
        precondition(grid.records == [[], ["3:b", "3:c", "3:a", "3:d"]])
        grid.drop("c", in: 0, onto: nil)
        grid.drop("e", in: 1, onto: "d")
        grid.drop("c", in: 1, onto: "a")
        precondition(grid.records == [["12:a"], ["3:b", "3:c", "3:e", "3:d"]])
        grid.drop("e", in: 1, onto: "b")
        for id in ["f", "g", "h"] { grid.toggle(id) }
        precondition(grid.full && grid.ids == ["a", "f", "g", "h", "e", "b", "c", "d"])
        grid.resize("a", by: 1)
        grid.resize("g", by: -1)
        precondition(grid.rows[0].records == ["4:a", "2:f", "2:g", "4:h"])
        precondition(grid.rows[1].records == ["3:e", "3:b", "3:c", "3:d"])
        precondition(single.records == ["2:a", "4:b", "3:c", "3:d"])
        precondition(WidgetSearch.matches("최근파일", id: "recent", title: "Recent Files"))
        precondition(WidgetSearch.matches(" OrCa bots ", id: OrcaWidget.id, title: "Orca Bots"))
        precondition(WidgetSearch.matches("시계", id: "world", title: "World Clock"))
        precondition(WidgetSearch.matches("일정", id: "ext:calendar", title: "오늘의 일정"))
        precondition(!WidgetSearch.matches("시계", id: "system", title: "System"))
    }

    private static func checkMoving() {
        let first = WidgetLayout(["6:a", "3:b", "3:c"])!
        let second = WidgetLayout(["4:d", "8:e"])!
        let pair = WidgetGrid(rows: [first, second])
        func preview(_ id: String, _ x: CGFloat, _ y: CGFloat, in grid: WidgetGrid = pair) -> WidgetGrid {
            grid.moving(id, to: CGPoint(x: x, y: y), width: 616, height: 106, gap: 8)
        }
        let single = WidgetGrid(rows: [first])
        precondition(preview("a", 610, 43, in: single).records == [["3:b", "3:c", "6:a"]])
        precondition(preview("b", 0, 43, in: single).records == [["3:b", "6:a", "3:c"]])
        precondition(preview("a", 48, 124, in: single) == single)
        precondition(preview("a", -1, 15) == pair && preview("c", 616, 300) == pair)
        precondition(preview("a", 305, 109).ids == ["b", "a", "c", "d", "e"])
        precondition(preview("a", 305, 110).records == [["6:b", "6:c"], ["4:d", "4:a", "4:e"]])
        precondition(preview("c", 20, 120).rows[1].ids == ["c", "d", "e"])
        precondition(preview("a", 610, 130).rows[1].ids == ["d", "e", "a"])
        precondition(preview("d", 610, 30).rows[0].ids == ["a", "b", "c", "d"])
        let empty = WidgetGrid(rows: [first, WidgetLayout()])
        let moved = preview("a", 610, 166, in: empty)
        precondition(moved.records == [["6:b", "6:c"], ["12:a"]])
        let returned = preview("a", 0, 43, in: moved)
        precondition(returned.records == [["4:a", "4:b", "4:c"], []])
        precondition(returned.projected(visible: Set(first.ids), dragging: false).rows.count == 1)
        for saved in [empty, WidgetGrid(rows: [WidgetLayout(), first])] {
            let visible = Set(saved.ids)
            let source = saved.dragSource(visible: visible)
            precondition(source.projected(visible: visible, dragging: false) == single)
            precondition(source.projected(visible: visible, dragging: true) == empty)
            precondition(preview("c", 40, 160, in: source).records == [["6:a", "6:b"], ["12:c"]])
            precondition(preview("c", 40, 40, in: source).rows[0].ids == ["c", "a", "b"])
        }
        let visible: Set<String> = ["a", "c", "d"]
        let partial = pair.moving("d", to: CGPoint(x: 210, y: 45), width: 616, height: 106, gap: 8, visible: visible)
        precondition(partial.rows[0].ids == ["a", "b", "d", "c"])
        precondition(partial.rows[1].ids == ["e"])
        precondition(partial.projected(visible: visible, dragging: false).records == [["4:a", "4:d", "4:c"]])
        precondition(pair.dragSource(visible: ["e"]).rows == [second, first])
        precondition(single.dragSource(visible: []).rows.count == 1)
        let full = WidgetGrid(rows: [WidgetLayout(["2:a", "3:b", "3:c", "4:f"])!, second])
        let swapped = preview("d", 600, 50, in: full)
        precondition(swapped.records == [["2:a", "3:b", "3:c", "4:d"], ["4:f", "8:e"]])
        precondition(pair.rows == [first, second])
    }

    private static func checkDragging() {
        let two = WidgetLayout(["6:a", "6:b"])!
        let middle = two.edge(after: 0, width: 608, gap: 8)!
        for (delta, width) in [(-500.0, 3), (-100, 4), (-49.5, 6), (50.5, 8), (124, 8), (500, 9)] {
            let released = middle.snapped(at: delta)
            precondition(released.slots.map(\.units) == [width, 12 - width])
            precondition(WidgetLayout(released.records) == released)
        }
        for dx in stride(from: CGFloat(-180), through: 180, by: 0.5) {
            for index in two.slots.indices {
                let sizes = Set(middle.stops.map { $0.slots[index].units })
                for reduced in [true, false] {
                    let weights = sizes.map { middle.opacity(of: $0, at: index, translation: dx, reduceMotion: reduced) }
                    precondition(abs(weights.reduce(0, +) - 1) < 0.0001)
                    precondition(weights.filter { $0 > 0 }.count <= (reduced ? 1 : 2))
                    let chosen = middle.snapped(at: dx).slots[index].units
                    let opacity = middle.opacity(of: chosen, at: index, translation: dx, reduceMotion: reduced)
                    precondition(opacity >= (reduced ? 1 : 0.49999))
                }
            }
        }
        precondition(middle.opacity(of: 6, at: 0, translation: 0, reduceMotion: false) == 1)
        precondition(middle.opacity(of: 8, at: 0, translation: 100, reduceMotion: false) == 1)
        precondition(middle.widths(at: 38) == [338, 262])
        precondition(middle.snapped(at: 38) == two)
        precondition(middle.widths(at: 60) == [360, 240])
        precondition(middle.snapped(at: 60).records == ["8:a", "4:b"])
        let three = WidgetLayout(["4:a", "4:b", "4:c"])!
        let second = three.edge(after: 1, width: 616, gap: 8)!
        let wide = second.snapped(at: 43)
        precondition(wide.records == ["4:a", "5:b", "3:c"] && WidgetLayout(wide.records) == wide)
        precondition(WidgetPageStyle.gauges.capacity(units: 5) == 2)
        precondition(wide.edge(after: 1, width: 616, gap: 8)!.snapped(at: -50) == three)
        let fixed = WidgetLayout(["12:a"])!
        precondition(!fixed.hasAdjustableWidths && fixed.edge(after: 0, width: 734, gap: 8) == nil)
        let four = WidgetLayout(["3:a", "3:b", "3:c", "3:d"])!
        let widths = four.cardWidths(in: 624, gap: 8)
        for index in 0..<3 {
            let edge = four.edge(after: index, width: 624, gap: 8)!
            for dx in [-54.0, -26, -24, -1.25, 0, 1.25, 24, 26, 54] {
                let live = edge.widths(at: dx)
                let movement = min(50, max(-50, dx))
                precondition(abs(live[index] - 150 - movement) < 0.0001)
                precondition(abs(live[index + 1] - 150 + movement) < 0.0001)
                precondition(live.prefix(index) == widths.prefix(index))
                precondition(live.dropFirst(index + 2) == widths.dropFirst(index + 2))
                let released = edge.snapped(at: dx)
                precondition(released.ids == four.ids && WidgetLayout(released.records) == released)
                precondition(released.slots[index].units == (abs(dx) < 25 ? 3 : dx < 0 ? 2 : 4))
                precondition(edge.layout == four)
            }
        }
        let original = WidgetLayout(["3:a", "2:b", "4:c", "3:d"])!
        let edge = original.edge(after: 2, width: 624, gap: 8)!
        precondition(edge.snapped(at: -104).cardWidths(in: 624, gap: 8) == [150, 100, 150, 200])
        precondition(edge.snapped(at: -104).records == ["3:a", "2:b", "3:c", "4:d"])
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
        func check(_ units: [Int], edge index: Int, drag: CGFloat, snap: [Int]) {
            let layout = WidgetLayout(units.enumerated().map { "\($0.element):\($0.offset)" })!
            let width = CGFloat(600 + (units.count - 1) * 8)
            let edge = layout.edge(after: index, width: width, gap: 8)!
            let original = layout.cardWidths(in: width, gap: 8)
            let live = edge.widths(at: drag)
            precondition(abs(live.reduce(0, +) - 600) < 0.001)
            precondition(live.prefix(index) == original.prefix(index))
            let distance = CGFloat(snap[index] - units[index]) * 50
            precondition(edge.widths(at: distance) == snap.map { CGFloat($0) * 50 })
            let preview = edge.snapped(at: drag).cardWidths(in: width, gap: 8)
            precondition(preview == snap.map { CGFloat($0) * 50 })
            precondition(preview.prefix(index) == original.prefix(index))
            precondition(edge.snapped(at: 0) == layout)
            let released = edge.snapped(at: drag)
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

        check([2, 3, 4, 3], edge: 1, drag: -42, snap: [2, 2, 4, 4])
        check([4, 3, 2, 3], edge: 1, drag: 42, snap: [4, 4, 2, 2])
        check([2, 2, 4, 4], edge: 0, drag: 90, snap: [4, 2, 2, 4])
        check([4, 4, 2, 2], edge: 0, drag: -90, snap: [2, 4, 4, 2])
        check([4, 3, 3, 2], edge: 0, drag: -38, snap: [3, 4, 3, 2])
        check([4, 3, 3, 2], edge: 0, drag: -88, snap: [2, 4, 4, 2])
        check([2, 3, 3, 4], edge: 0, drag: 88, snap: [4, 2, 2, 4])
        check([4, 4, 4], edge: 0, drag: 83, snap: [6, 3, 3])
        check([3, 2, 4, 3], edge: 2, drag: -125, snap: [3, 2, 3, 4])
        check([3, 4, 2, 3], edge: 2, drag: 125, snap: [3, 4, 3, 2])
        let cascade = WidgetLayout(["4:a", "3:b", "3:c", "2:d"])!.edge(after: 0, width: 624, gap: 8)!
        precondition(cascade.widths(at: -25) == [175, 175, 150, 100])
        precondition(cascade.widths(at: -75) == [125, 200, 175, 100])
        precondition(cascade.widths(at: -300) == [100, 200, 200, 100])
        precondition(cascade.widths(at: 0) == [200, 150, 150, 100])
        let blocked = WidgetLayout(["2:a", "3:b", "3:c", "4:d"])!
        precondition(!blocked.canResize("c", by: -1) && !blocked.canResize("d", by: -1))
        precondition(blocked.edge(after: 2, width: 624, gap: 8)!.snapped(at: -50) == blocked)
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
