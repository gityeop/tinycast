import SwiftUI

enum OrcaWidgetStyle: String, CaseIterable {
    case current = "Current", press = "A", signal = "B", ticket = "C", arcade = "D", collage = "E"
    case header = "1", rail = "2", subtitles = "3", tiles = "4", lights = "5"
    case badges = "6", ring = "7", bar = "8", arrows = "9", pagination = "10"
}

struct OrcaStudy: View {
    typealias Palette = Theme.Colors.OrcaStudies
    @Environment(\.metrics) var metrics
    let page: OrcaWidgetPage
    let hints: Int?
    let style: OrcaWidgetStyle
    let open: (Int) -> Void
    @State private var hovered: Int?

    var body: some View {
        switch style {
        case .current: EmptyView()
        case .press: poster
        case .signal: oscillogram
        case .ticket: ticket
        case .arcade: arcade
        case .collage: collage
        case .header, .rail, .subtitles, .tiles, .lights, .badges, .ring, .bar, .arrows, .pagination:
            if let share = page.share { conventions(share) }
        }
    }

    func type(_ size: CGFloat, _ weight: Font.Weight, _ design: Font.Design = .default) -> Font {
        .system(size: metrics.scaled(size), weight: weight, design: design)
    }

    func name(_ count: OrcaWidgetPage.Count) -> String {
        guard page.compact else { return count.label }
        switch count.label {
        case "Waiting": return "Wait"
        case "Running": return "Run"
        default: return count.label
        }
    }

    func link(_ index: Int, @ViewBuilder label: () -> some View) -> some View {
        let row = page.rows[index]
        return Button { open(index) } label: {
            HStack(spacing: 0) {
                label()
                if let hints, hints + index < 10 {
                    Text(" ⌘\((hints + index + 1) % 10)").font(metrics.typography.keyCap).fixedSize()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .opacity(hovered == index ? 0.66 : 1)
        }
        .accessibilityLabel(row.label)
        .help(row.label)
        .onHover { hovered = $0 ? index : nil }
    }

    func pairs(@ViewBuilder entry: @escaping (Int) -> some View) -> some View {
        HStack(spacing: metrics.spacing.sm) {
            ForEach(0..<((page.rows.count + 1) / 2), id: \.self) { column in
                VStack(spacing: 0) {
                    ForEach(column * 2..<min(column * 2 + 2, page.rows.count), id: \.self) { index in
                        link(index) { entry(index) }
                    }
                }
            }
        }
    }

    func phrase(_ index: Int, mark: String = "  ", size: CGFloat = 12, face: Font.Design = .default) -> Text {
        let row = page.rows[index]
        let state = row.hint.isEmpty ? Text("") : Text("\(Image(systemName: row.symbol)) ").font(type(10, .medium))
        let title = Text(row.title).font(type(page.compact ? 11 : size, .bold, face))
        let detail = row.detail.isEmpty ? "" : mark + row.detail
        return Text("\(state)\(title)\(Text(detail).font(type(page.compact ? 10 : 11, .regular, face)))")
    }

    func smallRun(_ index: Int) -> some View {
        let row = page.rows[index]
        return ViewThatFits(in: .horizontal) {
            phrase(index, mark: "  ").fixedSize()
            Text(row.title).font(type(11, .bold)).minimumScaleFactor(0.75)
        }
    }

    func totals(_ size: CGFloat, face: Font.Design, color: Color) -> some View {
        HStack(spacing: metrics.spacing.sm) {
            ForEach(page.counts, id: \.label) { count in
                let number = Text(count.value.formatted()).font(type(size, .heavy, face)).foregroundColor(color)
                let label = Text(name(count)).font(type(10, .medium, face))
                Text("\(number) \(label)").minimumScaleFactor(0.66)
                    .accessibilityLabel("\(count.label) \(count.value)")
            }
        }
    }

    private var poster: some View {
        VStack(spacing: 0) {
            if !page.counts.isEmpty {
                if page.rows.isEmpty && page.counts.count > 1 {
                    HStack(spacing: metrics.spacing.xxs) {
                        ForEach(page.counts, id: \.label) { count in
                            VStack(spacing: 0) {
                                Text(count.value.formatted()).font(type(39, .black, .serif)).italic()
                                    .foregroundStyle(Palette.press)
                                Text(name(count)).font(type(10, .medium, .serif))
                            }.frame(maxWidth: .infinity).minimumScaleFactor(0.6)
                        }
                    }
                } else {
                    totals(page.rows.isEmpty ? 54 : 26, face: .serif, color: Palette.press)
                        .italic().frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !page.rows.isEmpty {
                pairs { index in
                    let lead = index.isMultiple(of: 2)
                    let large = page.counts.isEmpty && !page.compact
                    Group {
                        if page.compact {
                            smallRun(index)
                        } else {
                            phrase(index, mark: "  /  ", size: lead && large ? 21 : 13, face: .serif)
                        }
                    }
                    .italic(!lead)
                    .foregroundStyle(lead && page.counts.isEmpty ? Palette.press : Theme.Colors.textPrimary)
                    .frame(maxWidth: .infinity, alignment: lead ? .leading : .trailing)
                }
            }
        }
    }

    private var oscillogram: some View {
        let strength = page.counts.first?.value ?? page.rows.count
        return ZStack {
            Canvas { context, size in
                for line in -8...8 {
                    var curve = Path()
                    for step in 0...160 {
                        let x = CGFloat(step) / 160
                        let theta = x * .pi * 2
                        let cycles = CGFloat(2 + strength % 4)
                        let spread = CGFloat(line) / 8
                        let amplitude = sin(theta / 2) * sin(theta * cycles + spread * 2)
                        let y = 0.5 + spread * 0.1 + amplitude * 0.22
                        let point = CGPoint(x: x * size.width, y: y * size.height)
                        if step == 0 { curve.move(to: point) } else { curve.addLine(to: point) }
                    }
                    context.stroke(curve, with: .color(Palette.signal.opacity(0.37)), lineWidth: 0.8)
                }
            }.accessibilityHidden(true)
            if !page.rows.isEmpty {
                pairs { index in
                    let upper = index.isMultiple(of: 2)
                    Group {
                        if page.compact {
                            smallRun(index)
                        } else {
                            phrase(index, mark: "  ∿  ", size: 12, face: .rounded)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: upper ? .topLeading : .bottomTrailing)
                }
            }
            if !page.counts.isEmpty {
                signalCounts
                    .padding(.horizontal, metrics.spacing.xxs)
                    .background(.background.opacity(0.88))
                    .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder private var signalCounts: some View {
        if page.compact && page.counts.count > 1 {
            HStack(spacing: 0) {
                ForEach(page.counts, id: \.label) { count in
                    VStack(spacing: 0) {
                        Text(count.value.formatted()).font(type(21, .heavy, .rounded)).foregroundStyle(Palette.signal)
                        Text(name(count)).font(type(10, .medium, .rounded))
                    }.frame(maxWidth: .infinity).minimumScaleFactor(0.7)
                }
            }
        } else {
            totals(page.rows.isEmpty ? 25 : 17, face: .rounded, color: Palette.signal)
        }
    }
}
