import SwiftUI

struct WidgetLimits: View {
    @Environment(\.metrics) private var metrics
    let plans: [WidgetPlan]
    let loading: Bool
    let units: Int

    private var rowHeight: CGFloat { metrics.scaled(18) }
    private var columnUnits: Int { units / max(plans.count, 1) }

    var body: some View {
        if plans.isEmpty {
            WidgetStatus(text: "No AI accounts connected")
        } else {
            let periods = WidgetPlan.periods(in: plans)
            HStack(alignment: .top, spacing: metrics.spacing.md) {
                if !periods.isEmpty {
                    VStack(alignment: .leading, spacing: metrics.spacing.xs) {
                        ForEach(periods, id: \.self) { label in
                            Text(label)
                                .font(.system(size: metrics.scaled(10), weight: .medium))
                                .foregroundStyle(Theme.Colors.menuSymbol)
                                .frame(height: rowHeight)
                        }
                    }
                    .padding(.top, rowHeight + metrics.spacing.xs)
                    .accessibilityHidden(true)
                }
                HStack(alignment: .top, spacing: columnUnits < 3 ? metrics.spacing.xl : metrics.spacing.xxl) {
                    ForEach(plans, id: \.name) { plan in
                        column(plan, periods: periods)
                    }
                }
            }
        }
    }

    private func column(_ plan: WidgetPlan, periods: [String]) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing.xs) {
            Text(plan.name)
                .font(.system(size: metrics.scaled(11), weight: .medium))
                .frame(height: rowHeight)
            let checking = plan.windows.isEmpty && loading
            WidgetLoadingSurface(label: checking ? "Checking…" : nil, pattern: .periods(columnUnits, periods.count)) {
                VStack(alignment: .leading, spacing: metrics.spacing.xs) {
                    if plan.windows.isEmpty {
                        WidgetStatus(text: "Unavailable")
                    } else {
                        ForEach(periods, id: \.self) { label in
                            let window = plan.windows.first { $0.label == label }
                            reading(window, label: plan.name + " " + label)
                                .frame(height: rowHeight)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func reading(_ window: WidgetPlan.Window?, label: String) -> some View {
        let remaining = window?.remaining
        let percentage = remaining.map { $0.formatted(.number.precision(.fractionLength(0...1))) + "%" } ?? "—"
        let reset = window?.reset
        let detail = reset.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? ""
        let value = remaining == nil ? "Unavailable" : percentage + " remaining"
        let timing = window?.notStarted == true ? "Session not started" : detail
        return HStack(spacing: metrics.spacing.xs) {
            if let remaining {
                GeometryReader { proxy in
                    Capsule().fill(Theme.Colors.controlSurface)
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.accentColor)
                                .frame(width: proxy.size.width * remaining / 100)
                        }
                }
                .frame(height: metrics.scaled(5))
            } else {
                Spacer(minLength: 0)
            }
            Text(percentage)
                .font(.system(size: metrics.scaled(columnUnits < 3 ? 12 : 13), weight: .semibold).monospacedDigit())
                .frame(width: metrics.scaled(columnUnits < 3 ? 40 : 44), alignment: .trailing)
                .minimumScaleFactor(0.9)
                .foregroundStyle(remaining == nil ? Theme.Colors.textSecondary : .primary)
            if columnUnits >= 4 {
                Text(reset?.formatted(.dateTime.weekday(.abbreviated).hour().minute()) ?? "")
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .font(.system(size: metrics.scaled(10)).monospacedDigit())
                    .minimumScaleFactor(0.85)
                    .frame(width: metrics.scaled(76), alignment: .leading)
                    .padding(.leading, metrics.spacing.xs)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue([value, timing].filter { !$0.isEmpty }.joined(separator: ", "))
        .help(detail)
    }
}
