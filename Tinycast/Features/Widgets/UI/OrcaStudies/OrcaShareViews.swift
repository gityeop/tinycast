import SwiftUI

extension OrcaStudy {
    func gauge(_ share: Share) -> some View {
        let small = page.compact && !page.rows.isEmpty
        let edge = metrics.scaled(small ? 28 : page.rows.isEmpty ? 46 : 36)
        let stack = small ? AnyLayout(HStackLayout(spacing: metrics.spacing.xs))
                          : AnyLayout(VStackLayout(spacing: metrics.spacing.xs))
        return stack {
            ZStack {
                Circle().stroke(Theme.Colors.controlSurface, lineWidth: metrics.scaled(3))
                Circle().trim(from: 0, to: share.fraction)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: metrics.scaled(3), lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(share.part.value)/\(share.total.value)")
                    .font(type(small ? 9 : 11, .bold).monospacedDigit())
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, metrics.spacing.xxs)
            }
            .frame(width: edge, height: edge)
            if page.counts.count == 3 {
                HStack(spacing: metrics.spacing.xs) {
                    ForEach(page.counts, id: \.label) { stat in
                        VStack(spacing: 0) {
                            Image(systemName: stat.symbol)
                            Text(stat.value.formatted()).monospacedDigit()
                        }.font(type(10, .medium)).help(stat.label)
                    }
                }
            } else {
                Text(share.part.label == "With questions" ? "Asked" : share.part.label).font(type(10, .medium))
            }
        }
        .fixedSize(horizontal: !small, vertical: false)
        .accessibilityElement(children: .combine)
        .help(shareDescription(share))
    }

    func progress(_ share: Share) -> some View {
        VStack(alignment: .leading, spacing: metrics.spacing.xs) {
            if page.counts.count == 3 {
                totals(12, face: .default, color: Theme.Colors.textPrimary)
            } else {
                HStack(spacing: metrics.spacing.xxs) {
                    Text(share.part.label).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text("\(share.part.value) / \(share.total.value)").monospacedDigit().layoutPriority(1)
                }.font(type(11, .semibold))
            }
            GeometryReader { proxy in
                Capsule().fill(Theme.Colors.controlSurface)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color.accentColor).frame(width: proxy.size.width * share.fraction)
                    }
            }.frame(height: metrics.scaled(6))
        }
        .help(shareDescription(share))
    }

    private func shareDescription(_ share: Share) -> String {
        "\(share.part.label) \(share.part.value) / \(share.total.label) \(share.total.value)"
    }
}
