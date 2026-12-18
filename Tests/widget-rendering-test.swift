import SwiftUI
@testable import Oncast

@main @MainActor
enum WidgetRenderingTest {
    static let date = Date(timeIntervalSinceReferenceDate: 0)
    static let samples = ["usage", "system", "focus", "world", "weather", "clock", "player", OrcaWidget.id,
                          "recent", "notes", "links", "chats", "agenda", "next", "countdown",
                          "Widget.List", "Widget.Gauges", "Widget.Charts", "Widget.Stats",
                          "Widget.Media", "Widget.Timer", "Widget.Status"]
    static let sizes = [2, 3, 4, 5, 6, 8, 9, 12]

    static func main() {
        checkCatalogSymbols()
        checkRowHeights()
        var failures = 0
        for id in samples {
            for units in sizes {
                for width in [624, 734] {
                    for rows in 1...2 {
                        let match = autoreleasepool {
                            compare(id, units: units, width: width, rows: rows)
                        }
                        if !match {
                            print("FAIL \(id) at \(units)/12, \(width)pt, row \(rows)")
                            failures += 1
                        }
                    }
                }
            }
        }
        print("\(samples.count * sizes.count * 4) widget rendering comparisons, \(failures) failures")
        if failures > 0 { exit(1) }
    }

    static func checkCatalogSymbols() {
        let keys = CommandID.allCases.map(\.sfSymbol) + SystemActionCatalog.all.map(\.sfSymbol)
            + WindowCommandCatalog.all.map(\.sfSymbol) + SettingsTab.allCases.map(\.systemImage)
        for key in Set(keys) {
            let asset = key == "bluetooth" ? key : Lucide.asset(key)
            precondition(NSImage(named: asset) != nil, "Missing catalog icon: \(key) → \(asset)")
        }
    }

    static func checkRowHeights() {
        let metrics = InterfaceMetrics.standard
        let card = WidgetCardGeometry(metrics: metrics).height
        let gap = metrics.spacing.md
        let grid = WidgetGrid(rows: [WidgetLayout(["8:clock", "4:focus"])!, WidgetLayout()])
        let moved = grid.moving("focus", to: CGPoint(x: 20, y: card + gap), width: 624, height: card, gap: gap)
        func height(_ layout: WidgetGrid, dragging: Bool) -> CGFloat {
            let preview = layout.projected(visible: Set(grid.ids), dragging: dragging)
            return WidgetRow.height(metrics, rows: preview.rows.count)
        }
        precondition(height(grid, dragging: false) == card + 2 * gap)
        precondition(height(grid, dragging: true) == 2 * card + 3 * gap)
        precondition(height(moved, dragging: false) == 2 * card + 3 * gap)
    }

    static func compare(_ id: String, units: Int, width: Int, rows: Int) -> Bool {
        let gapCount = units == 2 ? 3 : units == 5 ? 2 : units == 12 ? 0 : 1
        let points = CGFloat((width - gapCount * 8) * units / 12)
        func render(_ content: some View) -> Data {
            let view = VStack(spacing: 8) {
                if rows == 2 { Color.clear.frame(height: 106) }
                content.frame(width: points, height: 106)
            }
            let image = ImageRenderer(content: view).cgImage!
            let width = image.width
            let height = image.height
            // Compare only pixels, excluding any alignment padding at the end of a row.
            var pixels = Data(count: width * height * 4)
            pixels.withUnsafeMutableBytes { storage in
                let context = CGContext(data: storage.baseAddress, width: width, height: height,
                                        bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            return pixels
        }
        let base = render(face(id, units))
        let preview = render(WidgetResizeLayers(sizes: sizes) { variant in
            face(id, variant).opacity(variant == units ? 1 : 0)
        })
        guard base.count == preview.count, base.contains(where: { $0 != 0 }) else { return false }
        // Desaturating the idle bot can round a color channel up or down by one.
        if base == preview { return true }
        return zip(base, preview).allSatisfy { abs(Int($0) - Int($1)) <= 1 }
    }

    static func face(_ id: String, _ units: Int) -> some View {
        let pages = id == "usage" && units < 4 ? 2 : id == "system" ? WidgetSystem.Layout(units: units, page: 0).pages : 1
        return WidgetCardFace(pages: pages, turn: nil, units: units) { _ in
            sample(id, units)
        }
    }

    @ViewBuilder
    static func sample(_ id: String, _ units: Int) -> some View {
        let action = PopoverMenuItem(title: id, systemImage: "star") {}
        switch id {
        case "usage":
            let names = units < 4 ? ["Claude"] : ["Claude", "Codex"]
            let plans = names.map { WidgetPlan(name: $0, windows: [
                .init(label: "5h", remaining: 100, reset: date), .init(label: "7d", remaining: 47, reset: date)
            ]) }
            WidgetLimits(plans: plans, loading: false, units: units)
        case "system":
            let system = WidgetSystem(cpu: 0.2, memory: 0.5, battery: 0.8, free: 100, capacity: 200)
            let range = WidgetSystem.Layout(units: units, page: 0).visible
            WidgetSystemGauges(readings: Array(system.readings[range]), units: units)
        case "clock": WidgetClock(date: date, units: units)
        case "world":
            WidgetWorldTime(zones: [.gmt], actions: [action], units: units, now: date, hints: nil)
        case "focus": WidgetCountdown(seconds: 1500, started: false)
        case "player": WidgetTransport(title: "Song", artist: "Artist", controls: [action], units: units)
        case "weather":
            let forecast = WidgetWeather.Forecast(current: .init(temperature_2m: 20, weather_code: 0),
                                                  hourly: .init(time: [0, 3600], temperature_2m: [20, 21]))
            WidgetForecast(forecast: forecast, city: "Seoul", units: units)
        case OrcaWidget.id:
            let bot = OrcaWidgetPage.Row(botID: "1", title: "Bot", activity: .idle)
            OrcaBotStrip(rows: [bot], pictures: [:]) { _ in }.icons(at: nil)
        case "recent", "notes", "links", "chats", "agenda", "next", "countdown":
            WidgetItems(items: [action], empty: "", hints: nil)
        default:
            extensionSample(id)
        }
    }

    static func extensionSample(_ id: String) -> some View {
        var props: [String: RenderValue] = ["title": .string("Sample")]
        switch id {
        case "Widget.Media": props["media"] = .object(props)
        case "Widget.Timer":
            props["pausedAt"] = .date(date)
            props["endsAt"] = .date(date.addingTimeInterval(300))
        case "Widget.Stats": props["value"] = .number(42)
        case "Widget.Gauges": props["fraction"] = .number(0.5)
        case "Widget.Charts": props["points"] = .array([.number(1), .number(2)])
        default: break
        }
        let item = RenderNode(id: 1, type: id + ".Item", props: props, children: [], text: nil)
        let entries = ["Widget.Media", "Widget.Timer", "Widget.Status"].contains(id) ? [] : [item]
        let root = RenderNode(id: 0, type: id, props: props, children: entries, text: nil)
        return ExtensionWidgetView(root: root, entries: entries, items: [[]], transport: [],
                                   hints: nil, rows: id == "Widget.List")
    }
}
