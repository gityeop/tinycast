import Foundation

@main
enum WidgetTests {
    static func main() {
        let start = WidgetSystem.Ticks(busy: 5, idle: 10)
        precondition(start.usage(since: start) == nil)
        precondition(WidgetSystem.Ticks(busy: 10, idle: 25).usage(since: start) == 0.25)
        let system = WidgetSystem(cpu: 0.2, memory: 0.8, battery: nil, free: 25, capacity: 100)
        precondition(system.readings.map(\.id) == ["CPU", "RAM", "Battery", "Disk free"])
        precondition(system.readings.map(\.value) == ["20%", "80%", "—", "25%"])
        checkPlans()
        checkFiles()
        checkDates()
        checkWidths()
        checkDragging()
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
        precondition(WidgetLayout(["12:ext:demo:stats"])?.ids == ["ext:demo:stats"])
        precondition(WidgetPageStyle.rows.pages(units: 4, count: 12) == 4)
        precondition(WidgetPageStyle.rows.pages(units: 6, count: 6) == 1)
        precondition(WidgetPageStyle.tiles.pages(units: 3, count: 10) == 4)
        precondition(WidgetPageStyle.stats.capacity(units: 8) == 3)
        precondition(WidgetPageStyle.gauges.capacity(units: 4) == 2)
    }

    private static func checkDragging() {
        let two = WidgetLayout(["6:a", "6:b"])!
        for (delta, width) in [(-10.0, 3), (-2, 4), (-0.99, 6), (1.01, 8), (2.5, 8), (10, 9)] {
            let preview = two.drag("b", by: delta, width: 734, gap: 8).snap
            precondition(preview.slots.map(\.units) == [12 - width, width])
            precondition(WidgetLayout(preview.records) == preview)
        }
        let three = WidgetLayout(["4:a", "4:b", "4:c"])!
        for id in three.ids {
            let wide = three.drag(id, by: 2, width: 734, gap: 8).snap
            precondition(wide.slots.map(\.units) == three.ids.map { $0 == id ? 6 : 3 })
            precondition(wide.drag(id, by: -2, width: 734, gap: 8).snap == three)
            let narrow = wide.drag(id, by: -3, width: 734, gap: 8).snap
            precondition(narrow.slots.first { $0.id == id }?.units == 3)
            precondition(narrow.drag(id, by: 3, width: 734, gap: 8).snap == wide)
            precondition(WidgetLayout(narrow.records) == narrow)
        }
        let fixed = WidgetLayout(["12:a"])!
        precondition(!fixed.hasAdjustableWidths && fixed.drag("a", by: 4, width: 734, gap: 8).snap == fixed)
        let four = WidgetLayout(["3:a", "3:b", "3:c", "3:d"])!
        for (index, id) in four.ids.enumerated() {
            for step in [-1, 1] {
                let live = four.drag(id, by: 0.4 * CGFloat(step), width: 624, gap: 8)
                precondition(live.snap == four && live.widths[index] == CGFloat(150 + step * 20))
                precondition(live.widths.reduce(0, +) == 600)
                let moved = four.drag(id, by: 0.7 * CGFloat(step), width: 624, gap: 8)
                precondition(moved.snap.slots[index].units == 3 + step)
                precondition(moved.snap.slots[index == 3 ? 2 : index + 1].units == 3 - step)
                precondition(WidgetLayout(moved.snap.records) == moved.snap)
            }
        }
        var pairs = four
        pairs.resize("a", by: 1)
        pairs.resize("c", by: 1)
        precondition(pairs.slots.map(\.units) == [4, 2, 4, 2])
        precondition(WidgetLayout(pairs.records) == pairs)
        precondition(!pairs.canResize("c", by: 1) && !pairs.canResize("b", by: -1))
        precondition(WidgetLayout(["1:a", "4:b", "4:c", "3:d"]) == nil)
        precondition(WidgetPageStyle.gauges.capacity(units: 2) == 1)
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
        check([3, 6, 3])
        precondition(row.available(in: ["clock"]).cardWidths(in: 734, gap: 8) == [734])
        row.resize("notes", by: -1)
        check([4, 4, 4])
        row.resize("agenda", by: 1)
        check([3, 3, 6])
        row.toggle("links")
        check([3, 3, 3, 3])
        row.toggle("links")
        check([4, 4, 4])
        row.resize("clock", by: 1)
        check([6, 3, 3])
        row.toggle("notes")
        check([6, 6])
        row.resize("clock", by: 1)
        row.toggle("agenda")
        check([12])
    }
}
