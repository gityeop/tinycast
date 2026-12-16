import SwiftUI

extension OrcaStudy {
    typealias Count = OrcaWidgetPage.Count
    typealias Share = OrcaWidgetPage.Share

    @ViewBuilder
    func conventions(_ share: Share) -> some View {
        let stats = page.counts.count == 3 ? page.counts : [share.total, share.part]
        if style == .ring && page.compact && !page.rows.isEmpty {
            VStack(spacing: metrics.spacing.xxs) {
                gauge(share)
                entries
            }
        } else if style == .rail || style == .ring {
            HStack(spacing: page.compact ? metrics.spacing.xxs : metrics.spacing.sm) {
                if style == .rail {
                    rail(stats)
                } else {
                    gauge(share)
                }
                if !page.rows.isEmpty {
                    Divider()
                    entries
                }
            }
        } else {
            VStack(spacing: metrics.spacing.xxs) {
                switch style {
                case .header:
                    heading(share)
                case .tiles:
                    counters(stats)
                case .lights, .badges:
                    counters(page.counts.isEmpty || style == .badges ? stats : page.counts)
                case .bar:
                    progress(share)
                default:
                    if !page.counts.isEmpty {
                        totals(page.rows.isEmpty ? 18 : 13, face: .default, color: .accentColor)
                    }
                }
                if !page.rows.isEmpty { entries }
            }
        }
    }

    private var entries: some View {
        pairs { index in
            let row = page.rows[index]
            if style == .subtitles {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: metrics.spacing.xs) {
                        if !row.hint.isEmpty { Image(systemName: row.symbol).font(type(10, .medium)) }
                        Text(row.title).font(type(12, .semibold)).minimumScaleFactor(0.75)
                    }
                    if !row.detail.isEmpty {
                        Text(row.detail).font(type(10, .regular)).foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: metrics.spacing.xs) {
                    if style == .lights { light(rowColor(row)) }
                    if page.compact {
                        smallRun(index)
                    } else {
                        phrase(index, mark: " · ").minimumScaleFactor(0.83)
                    }
                    Spacer(minLength: 0)
                    if style == .arrows {
                        Image(systemName: "chevron.right").font(type(11, .semibold)).foregroundStyle(Color.accentColor)
                    }
                }
            }
        }
    }

    private func heading(_ share: Share) -> some View {
        let runs = page.counts.isEmpty
        return VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
            HStack(spacing: metrics.spacing.xs) {
                Image(systemName: share.total.symbol).foregroundStyle(Color.accentColor)
                Text(runs ? "Automations" : share.total.label).font(type(13, .bold)).minimumScaleFactor(0.65)
                Spacer(minLength: 0)
                if page.counts.count == 1 && !page.rows.isEmpty { Text(share.total.value.formatted()).bold() }
            }
            if page.counts.count == 3 && !page.compact {
                totals(12, face: .default, color: Theme.Colors.textPrimary)
            }
            Divider()
            if page.counts.count == 3 && page.compact { rail(page.counts) }
            if page.counts.count == 1 && page.rows.isEmpty {
                Text(share.total.value.formatted())
                    .font(type(32, .bold).monospacedDigit())
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxHeight: page.rows.isEmpty ? .infinity : nil, alignment: .top)
    }

    private func rail(_ stats: [Count]) -> some View {
        let tight = page.compact && !page.rows.isEmpty
        return VStack(alignment: .leading, spacing: metrics.spacing.xs) {
            ForEach(stats, id: \.label) { stat in
                HStack(spacing: tight ? metrics.spacing.xxs : metrics.spacing.xs) {
                    Image(systemName: stat.symbol)
                        .font(type(tight ? 10 : 12, .medium))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: metrics.scaled(tight ? 11 : 14))
                    if page.rows.isEmpty {
                        Text(name(stat)).font(type(10, .medium)).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    Text(stat.value.formatted()).font(type(13, .semibold).monospacedDigit())
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(stat.label) \(stat.value)")
                .help(stat.label)
            }
        }
        .fixedSize(horizontal: !page.rows.isEmpty, vertical: false)
    }

    private func counters(_ stats: [Count]) -> some View {
        let vertical = page.compact && page.rows.isEmpty && style != .tiles
        let layout = vertical ? AnyLayout(VStackLayout(spacing: metrics.spacing.sm))
                              : AnyLayout(HStackLayout(spacing: metrics.spacing.xs))
        return layout {
            ForEach(stats, id: \.label) { stat in
                counter(stat)
                    .frame(maxWidth: .infinity, maxHeight: style == .tiles && page.rows.isEmpty ? .infinity : nil)
                    .background(style == .tiles ? Theme.Colors.controlSurface : Color.clear,
                                in: RoundedRectangle(cornerRadius: metrics.radius.menu))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(stat.label) \(stat.value)")
                    .help(stat.label)
            }
        }
    }

    private func counter(_ stat: Count) -> some View {
        let stacked = style == .tiles && page.rows.isEmpty
        let layout = stacked ? AnyLayout(VStackLayout(spacing: metrics.spacing.xxs))
                             : AnyLayout(HStackLayout(spacing: metrics.spacing.xxs))
        let short = stat.label == "With questions" ? "Asked" : name(stat)
        return layout {
            if style == .lights { light(statColor(stat)) }
            Text(short).font(type(10, .medium)).minimumScaleFactor(0.65)
            Text(stat.value.formatted())
                .font(type(stacked ? 18 : 12, .semibold).monospacedDigit())
                .minimumScaleFactor(0.65)
                .padding(.horizontal, style == .badges ? metrics.spacing.sm : 0)
                .padding(.vertical, style == .badges ? metrics.spacing.xxs : 0)
                .foregroundStyle(style == .badges ? Color.accentColor : Theme.Colors.textPrimary)
                .background(style == .badges ? Color.accentColor.opacity(0.18) : Color.clear, in: Capsule())
                .layoutPriority(1)
        }
        .padding(.vertical, style == .tiles ? metrics.spacing.xs : 0)
    }

    private func light(_ color: Color) -> some View {
        Circle().fill(color).frame(width: metrics.scaled(7), height: metrics.scaled(7))
    }

    private func statColor(_ stat: Count) -> Color {
        switch stat.symbol {
        case "hand.raised": .red
        case "play.fill", "checkmark": .green
        default: .yellow
        }
    }

    private func rowColor(_ row: OrcaWidgetPage.Row) -> Color {
        if let stat = page.counts.first(where: { $0.symbol == row.symbol }) { return statColor(stat) }
        if row.symbol != "clock.arrow.circlepath" { return .yellow }
        if row.title == "Completed" { return .green }
        return row.title.contains("Failed") ? .red : .yellow
    }
}
