import SwiftUI

struct WidgetWorldTime: View {
    @Environment(\.metrics) private var metrics
    let zones: [TimeZone]
    let actions: [PopoverMenuItem]
    let units: Int
    let now: Date
    let hints: Int?

    var body: some View {
        let wide = units >= 6
        let layout = wide ? AnyLayout(HStackLayout(spacing: metrics.spacing.sm))
            : AnyLayout(VStackLayout(spacing: metrics.spacing.xs))
        layout {
            ForEach(zones.indices, id: \.self) { index in
                let zone = zones[index]
                let offset = WidgetCities.dayOffset(at: now, zone: zone, local: .current)
                let city = WidgetCities.name(zone.identifier)
                let time = now.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone))
                Button(action: actions[index].action) {
                    let detail = HStack(spacing: metrics.spacing.xxs) {
                        Text(city)
                        if offset != 0 { Text(String(format: "%+d", offset)).font(metrics.typography.keyCap) }
                        if let hints, hints + index < 10 {
                            Text("⌘\((hints + index + 1) % 10)").font(metrics.typography.keyCap)
                        }
                    }.foregroundStyle(Theme.Colors.menuSymbol)
                    let reading = Text(time)
                        .font(.system(size: metrics.scaled(wide ? 17 : 13), weight: .medium).monospacedDigit())
                        .minimumScaleFactor(0.75)
                        .layoutPriority(1)
                    Group {
                        if wide || units == 2 {
                            VStack(spacing: metrics.spacing.xxs) { reading; detail }
                        } else {
                            HStack(spacing: metrics.spacing.xxs) { detail; Spacer(minLength: 0); reading }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .help("\(city) · \(time)")
            }
        }
    }
}
