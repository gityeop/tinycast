import SwiftUI

struct OrcaStudyPicker: View {
    @Environment(WidgetCoordinator.self) private var widgets
    @Environment(\.metrics) private var metrics

    var body: some View {
        @Bindable var widgets = widgets
        Section {
            Picker("Orca Preview", selection: $widgets.orcaStyle) {
                ForEach(OrcaWidgetStyle.allCases, id: \.self) { style in
                    Text(style.rawValue).tag(style)
                }
            }
            .pickerStyle(.segmented)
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

struct OrcaStudySample: View {
    let widget: OrcaWidget
    let style: OrcaWidgetStyle
    let width: CGFloat
    let units: Int

    var body: some View {
        let sample = OrcaWidgetPage(content, units: units, page: 0) { $0 == .distantFuture ? "09:30" : "08:15" }
        WidgetCard(title: "Orca", selected: false, hovered: false, pages: sample.pages, turn: nil,
                   narrow: units == 2, grip: nil, contentWidth: nil, liveWidth: width) { _ in
            OrcaWidgetView(page: sample, hints: nil, style: style) { _ in }
        }
        .overlay {
            if sample.pages > 1 {
                WidgetPager(position: 1, pages: sample.pages, orcaStyle: style) { _ in }
            }
        }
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
                .init(bot: $0.0, title: $0.1, questions: [$0.2], updatedAt: .distantPast, destination: .main)
            })
        case .automations:
            return .automations(next: .init(name: "브리핑", time: .distantFuture),
                                recent: [.init(name: "요약", status: "completed", time: .distantPast),
                                         .init(name: "일정", status: "skipped", time: .distantPast),
                                         .init(name: "번역", status: "failed", time: .distantPast)])
        }
    }
}
