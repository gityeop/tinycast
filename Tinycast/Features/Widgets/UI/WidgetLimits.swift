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
            HStack(spacing: condensed ? metrics.spacing.xs : metrics.spacing.sm) {
                ForEach(plans.indices, id: \.self) { index in
                    if index > 0 { Divider() }
                    let plan = plans[index]
                    VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                        HStack(spacing: metrics.spacing.xxs) {
                            Text(plan.name).fontWeight(.semibold)
                            Spacer(minLength: 0)
                            Text(condensed ? "Left" : "Left · Reset").foregroundStyle(Theme.Colors.textSecondary)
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

    private var condensed: Bool { units == 4 && plans.count == 2 }

    private func limit(_ window: WidgetPlan.Window) -> some View {
        let width = units / plans.count
        let percentage = window.remaining.map {
            $0.formatted(.number.precision(.fractionLength(0...1))) + "%"
        } ?? "—"
        let detail = window.notStarted ? "Starts with your first message" :
            window.reset.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "No reset reported"
        return HStack(spacing: condensed ? metrics.spacing.xxs : metrics.spacing.xs) {
            Text(window.label).foregroundStyle(Theme.Colors.menuSymbol).fixedSize()
            if width >= 6, let remaining = window.remaining {
                GeometryReader { proxy in
                    Capsule().fill(Theme.Colors.controlSurface)
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.accentColor)
                                .frame(width: proxy.size.width * CGFloat(remaining) / 100)
                        }
                }.frame(height: metrics.spacing.xs)
            } else if !condensed {
                Spacer(minLength: 0)
            }
            Text(percentage).fontWeight(.medium).layoutPriority(1)
            if condensed { Spacer(minLength: 0) }
            Group {
                if window.notStarted {
                    ViewThatFits(in: .horizontal) {
                        Text("Not started").fixedSize()
                        Text("Idle")
                    }
                } else {
                    Text(resetLabel(window))
                }
            }
            .foregroundStyle(Theme.Colors.menuSymbol)
            .frame(width: condensed ? nil : metrics.scaled(width >= 4 ? 86 : 64), alignment: .trailing)
        }
        .font(.system(size: metrics.scaled(condensed ? 10 : 11)).monospacedDigit())
        .minimumScaleFactor(0.8)
        .help(detail)
    }

    private func resetLabel(_ window: WidgetPlan.Window) -> String {
        guard let reset = window.reset else { return "—" }
        guard condensed else { return reset.formatted(.dateTime.weekday(.abbreviated).hour().minute()) }
        let calendar = Calendar.current
        let day = reset.formatted(.dateTime.weekday(.abbreviated))
        let time = String(format: "%02d:%02d", calendar.component(.hour, from: reset), calendar.component(.minute, from: reset))
        return day + " " + time
    }
}
