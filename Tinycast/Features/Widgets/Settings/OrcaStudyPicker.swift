import SwiftUI

struct OrcaStudyPicker: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(\.metrics) private var metrics

    var body: some View {
        @Bindable var widgets = widgets
        Section("Orca Preview") {
            OrcaStyleSwitch(selection: $widgets.orcaStyle)
            GeometryReader { proxy in
                let gap = metrics.spacing.md
                let width = max(metrics.scaled(194), (proxy.size.width - 2 * gap) / 3)
                HStack(spacing: gap) {
                    ForEach(OrcaWidget.allCases, id: \.self) { widget in
                        OrcaStudySample(widget: widget, style: widgets.orcaStyle, width: width, units: 4)
                    }
                }
                .scaleEffect(proxy.size.width / (3 * width + 2 * gap))
                .frame(width: proxy.size.width)
            }
            .frame(height: WidgetCardGeometry(metrics: metrics).height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

struct OrcaStyleSwitch: View {
    @Binding var selection: OrcaWidgetStyle
    @State private var hovered: OrcaWidgetStyle?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(OrcaWidgetStyle.allCases, id: \.self) { style in
                let selected = selection == style
                let tint = hovered == style ? Theme.Colors.rowHover : Color.clear
                Button { selection = style } label: {
                    Text(style.rawValue)
                        .font(.callout.monospacedDigit().weight(selected ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(minWidth: style == .current ? 60 : 0,
                               maxWidth: style == .current ? 60 : .infinity, minHeight: 24)
                        .background(selected ? Color.accentColor.opacity(0.22) : tint,
                                    in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .onHover { over in
                    if over { hovered = style } else if hovered == style { hovered = nil }
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .buttonStyle(.plain)
        .padding(2)
        .background(Theme.Colors.controlSurface, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Orca Preview")
    }
}

struct OrcaStudySample: View {
    let widget: OrcaWidget
    let style: OrcaWidgetStyle
    let width: CGFloat
    let units: Int
    @State private var pictures: [String: OrcaBotPicture] = [:]

    var body: some View {
        let sample = page
        WidgetCard(title: "Orca", selected: false, hovered: false, pages: sample.pages, turn: nil,
                   narrow: units == 2, grip: nil, contentWidth: nil, liveWidth: width) { _ in
            OrcaWidgetView(page: sample, hints: nil, style: style, pictures: pictures) { _ in }
        }
        .task(id: sample.showsBots) {
            if sample.showsBots && pictures.isEmpty { pictures = await OrcaBotPicture.samples(assets: OrcaBotPicture.assets) }
        }
        .overlay {
            if sample.pages > 1 {
                WidgetPager(position: 1, pages: sample.pages, orcaStyle: style) { _ in }
            }
        }
    }

    private var page: OrcaWidgetPage {
        var page = OrcaWidgetPage(content, units: units, page: 0, botIcons: style == .current) {
            $0 == .distantFuture ? "09:30" : "08:15"
        }
        if page.showsBots {
            let codes = ["D1", "F1", "P3", "E1"]
            let states: [OrcaWidgetPage.BotActivity] = [.decision, .decision, .working, .idle]
            for index in page.rows.indices {
                page.rows[index].botID = codes[index]
                page.rows[index].activity = states[index]
            }
        }
        return page
    }

    private var content: OrcaWidget.Content {
        switch widget {
        case .agents:
            let names = ["Atlas", "Nova", "Vega", "Luna", "Echo", "Sol", "Mars"]
            let requests = ["표지 교체", "경로 확인", "초안 검토", "명단 정리", "색상 수정", "번역", "빌드"]
            return .agents(names.indices.map { index in
                .init(state: index == 0 ? .waiting : index < 3 ? .working : .idle, name: names[index],
                      prompt: requests[index], updatedAt: .distantPast, destination: .main)
            })
        case .needsYou:
            let items = [("일정", "미팅", "내일 괜찮나요?"), ("디자인", "표지", "어떤 색이죠?"),
                         ("소식", "주간", "발행할까요?"), ("번역", "원고", "영어도 넣을까요?")]
            return .needsYou(items.map {
                .init(botID: $0.0, bot: $0.0, title: $0.1, questions: [$0.2], updatedAt: .distantPast, destination: .main)
            })
        case .automations:
            return .automations(next: .init(name: "브리핑", time: .distantFuture),
                                recent: [.init(name: "요약", status: "completed", time: .distantPast),
                                         .init(name: "일정", status: "skipped", time: .distantPast),
                                         .init(name: "번역", status: "failed", time: .distantPast)])
        }
    }
}
