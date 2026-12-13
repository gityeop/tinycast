import SwiftUI

struct WidgetSystemGauges: View {
    @Environment(\.metrics) private var metrics
    let readings: [WidgetSystem.Reading]
    let units: Int

    var body: some View {
        HStack(spacing: metrics.spacing.xs) {
            ForEach(readings) { reading in
                HStack(spacing: metrics.spacing.sm) {
                    VStack(spacing: metrics.spacing.xs) {
                        ring(reading)
                        Text(reading.id).font(metrics.typography.keyCap).foregroundStyle(Theme.Colors.menuSymbol)
                            .minimumScaleFactor(0.8)
                    }
                    if units >= 8, let detail = reading.detail {
                        Text(detail).monospacedDigit().minimumScaleFactor(0.8)
                    }
                }
                .frame(maxWidth: .infinity)
                .help(reading.id + " · " + (reading.detail ?? reading.value))
            }
        }
    }

    private func ring(_ reading: WidgetSystem.Reading) -> some View {
        ZStack {
            Circle().stroke(Theme.Colors.controlSurface, lineWidth: metrics.scaled(3))
            if let fraction = reading.fraction {
                Circle().trim(from: 0, to: fraction)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: metrics.scaled(3), lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            Text(reading.value)
                .font(.system(size: metrics.scaled(11), weight: .semibold).monospacedDigit())
                .minimumScaleFactor(0.75)
        }
        .frame(width: metrics.scaled(units == 2 ? 36 : 43), height: metrics.scaled(units == 2 ? 36 : 43))
    }
}
