import SwiftUI

struct WidgetClock: View {
    @Environment(\.metrics) private var metrics
    let date: Date
    let units: Int

    var body: some View {
        let time = Text(date, style: .time)
            .font(.system(size: metrics.scaled(units >= 6 ? 27 : 22), weight: .medium).monospacedDigit())
            .minimumScaleFactor(0.75)
        let shortDate = Text(date, format: .dateTime.weekday().month().day())
            .foregroundStyle(Theme.Colors.textSecondary)
        if units == 3 {
            VStack(spacing: metrics.spacing.xxs) {
                time
                shortDate
            }
        } else {
            HStack(spacing: metrics.spacing.sm) {
                if units >= 6 {
                    ClockFace(date: date).frame(width: metrics.scaled(44), height: metrics.scaled(44))
                }
                time
                Spacer(minLength: 0)
                if units >= 6 {
                    VStack(alignment: .trailing, spacing: metrics.spacing.xxs) {
                        Text(date, format: .dateTime.weekday(.wide)).fontWeight(.medium)
                        Text(date, format: .dateTime.month(.wide).day().year())
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                } else {
                    shortDate
                }
            }
        }
    }
}

private struct ClockFace: View {
    let date: Date
    var body: some View {
        Canvas { context, size in
            let radius = size.width / 2
            context.translateBy(x: radius, y: radius)
            for tick in 0..<12 {
                var mark = Path()
                mark.move(to: CGPoint(x: 0, y: 2 - radius))
                mark.addLine(to: CGPoint(x: 0, y: 5 - radius))
                context.stroke(mark, with: .color(tick % 3 == 0 ? .primary : .secondary), lineWidth: 1.5)
                context.rotate(by: .degrees(30))
            }
            let hour = Calendar.current.component(.hour, from: date)
            let minute = Calendar.current.component(.minute, from: date)
            for (angle, length) in [(Double(hour * 30) + Double(minute) / 2, 0.42), (Double(minute * 6), 0.67)] {
                var hand = Path()
                hand.move(to: .zero)
                hand.addLine(to: CGPoint(x: 0, y: -length * radius))
                context.rotate(by: .degrees(angle))
                context.stroke(hand, with: .color(.primary), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                context.rotate(by: .degrees(-angle))
            }
            context.fill(Path(ellipseIn: CGRect(x: -2, y: -2, width: 4, height: 4)), with: .color(.accentColor))
        }.accessibilityHidden(true)
    }
}

struct WidgetForecast: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.metrics) private var metrics
    let forecast: WidgetWeather.Forecast
    let city: String
    let units: Int

    var body: some View {
        HStack(spacing: metrics.spacing.sm) {
            Image(systemName: forecast.current.symbol)
                .symbolRenderingMode(scheme == .dark ? .multicolor : .hierarchical)
                .font(.system(size: metrics.scaled(units >= 6 ? 30 : 23)))
            VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                Text("\(Int(forecast.current.temperature_2m.rounded()))°")
                    .font(.system(size: metrics.scaled(22), weight: .medium).monospacedDigit())
                Text(city).foregroundStyle(Theme.Colors.textSecondary).help(city)
            }
            ForEach(forecast.hourly.time.indices.dropFirst().prefix(units / 2 - 1), id: \.self) { i in
                Spacer(minLength: 0)
                VStack(spacing: metrics.spacing.xs) {
                    Text(Date(timeIntervalSince1970: forecast.hourly.time[i]), format: .dateTime.hour())
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Text("\(Int(forecast.hourly.temperature_2m[i].rounded()))°").fontWeight(.medium)
                }
                .monospacedDigit()
                .fixedSize()
            }
        }
    }
}

struct WidgetCountdown: View {
    @Environment(\.metrics) private var metrics
    let seconds: Int
    let started: Bool
    let units: Int

    var body: some View {
        HStack(spacing: metrics.spacing.md) {
            ZStack {
                Circle().stroke(Theme.Colors.controlSurface, lineWidth: 4)
                Circle().trim(from: 0, to: CGFloat(seconds) / 1500)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: started && seconds > 0 ? "stop.fill" : "play.fill")
            }
            .frame(width: metrics.scaled(32), height: metrics.scaled(32))
            .accessibilityHidden(true)
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                .font(.system(size: metrics.scaled(22), weight: .medium).monospacedDigit())
            if units >= 6 {
                Spacer()
                Text(started && seconds > 0 ? "Stop timer" : "Start 25 minutes")
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
    }
}

struct WidgetAllowance: View {
    @Environment(\.metrics) private var metrics
    let windows: [(label: String, remaining: Int)]
    let units: Int

    var body: some View {
        if windows.isEmpty {
            WidgetStatus(text: "No limit data")
        } else {
            let layout = units >= 6 ? AnyLayout(HStackLayout(spacing: metrics.spacing.xl))
                : AnyLayout(VStackLayout(spacing: metrics.spacing.xs))
            layout {
                ForEach(windows.indices, id: \.self) { index in
                    let window = windows[index]
                    VStack(spacing: metrics.spacing.xxs) {
                        HStack(spacing: metrics.spacing.xs) {
                            Text(window.label).foregroundStyle(Theme.Colors.textSecondary)
                            Spacer(minLength: 0)
                            Text("\(window.remaining)% left").monospacedDigit().fontWeight(.medium)
                        }
                        GeometryReader { proxy in
                            Capsule().fill(Theme.Colors.controlSurface)
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Color.accentColor)
                                        .frame(width: proxy.size.width * CGFloat(window.remaining) / 100)
                                }
                        }.frame(height: metrics.spacing.xs).accessibilityHidden(true)
                    }
                }
            }
        }
    }
}
