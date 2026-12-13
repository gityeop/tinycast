import SwiftUI

struct WidgetLimits: View {
    @Environment(\.metrics) private var metrics
    let plans: [WidgetPlan]
    let loading: Bool
    let units: Int

    var body: some View {
        if plans.isEmpty {
            WidgetStatus(text: loading ? "Checking…" : "Not connected", loading: loading)
        } else {
            HStack(spacing: metrics.spacing.sm) {
                ForEach(plans.indices, id: \.self) { index in
                    if index > 0 { Divider() }
                    let plan = plans[index]
                    VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                        HStack {
                            Text(plan.name).fontWeight(.semibold)
                            Spacer(minLength: 0)
                            Text("Left · Reset").foregroundStyle(Theme.Colors.textSecondary)
                                .font(metrics.typography.keyCap)
                        }
                        if plan.windows.isEmpty {
                            WidgetStatus(text: loading ? "Checking…" : "Limits unavailable", loading: loading)
                        }
                        ForEach(plan.windows.indices, id: \.self) { i in
                            limit(plan.windows[i])
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func limit(_ window: WidgetPlan.Window) -> some View {
        let width = units / plans.count
        let date = window.reset.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "No reset reported"
        return HStack(spacing: metrics.spacing.xs) {
            Text(window.label).foregroundStyle(Theme.Colors.menuSymbol)
            if width >= 6, let remaining = window.remaining {
                GeometryReader { proxy in
                    Capsule().fill(Theme.Colors.controlSurface)
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.accentColor)
                                .frame(width: proxy.size.width * CGFloat(remaining) / 100)
                        }
                }.frame(height: metrics.spacing.xs)
            } else {
                Spacer(minLength: 0)
            }
            Text(window.remaining.map { "\($0)%" } ?? "—").fontWeight(.medium)
            if let reset = window.reset {
                Text(reset, format: .dateTime.weekday(.abbreviated).hour().minute())
                    .foregroundStyle(Theme.Colors.menuSymbol)
                    .frame(width: metrics.scaled(width >= 4 ? 86 : 71), alignment: .trailing)
                    .minimumScaleFactor(0.8)
            } else {
                Text("—").frame(width: metrics.scaled(63), alignment: .trailing)
            }
        }
        .font(.system(size: metrics.scaled(11)).monospacedDigit())
        .help(date)
    }
}
