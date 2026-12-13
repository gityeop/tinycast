import Foundation

@main
enum WidgetTests {
    static func main() {
        var row = WidgetLayout()
        for id in ["clock", "notes", "agenda", "links", "extra"] { row.toggle(id) }
        precondition(row.records == ["3:clock", "3:notes", "3:agenda", "3:links"])
        precondition(!row.canResize("notes", by: 1))
        row.resize("notes", by: 1)
        precondition(row.slots[1].units == 3)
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
}
