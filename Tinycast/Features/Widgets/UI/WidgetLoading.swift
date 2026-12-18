import SwiftUI

enum WidgetSkeleton {
    case card(String, Int)
    case periods(Int, Int)
}

private struct WidgetContentResolve: ViewModifier {
    let amount: Double

    func body(content: Content) -> some View {
        content.blur(radius: 3 * amount).opacity(1 - amount)
    }
}

struct WidgetLoadingSurface<Face: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let label: String?
    let pattern: WidgetSkeleton
    @ViewBuilder let face: () -> Face
    @State private var revealed = false

    var body: some View {
        let loading = label != nil
        let arrival = Animation.easeInOut(duration: reduceMotion ? 0.12 : 0.24)
        // Keep the previous face in place until a refresh actually needs a skeleton.
        let departure = Animation.easeOut(duration: 0.12).delay(0.15)
        let resolve = AnyTransition.modifier(active: WidgetContentResolve(amount: 1),
                                             identity: WidgetContentResolve(amount: 0))
        ZStack {
            if let label {
                if revealed {
                    WidgetPlaceholder(pattern: pattern)
                        .allowsHitTesting(false)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(label)
                        .transition(.opacity)
                }
            } else {
                face().transition(reduceMotion ? .opacity : resolve)
            }
        }
        .animation(loading ? departure : revealed ? arrival : nil, value: loading)
        .task(id: loading) {
            guard loading else {
                revealed = false
                return
            }
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            withAnimation(.easeOut(duration: 0.12)) { revealed = true }
        }
    }
}

private struct WidgetPlaceholder: View {
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.orcaMotionEnabled) private var active
    @State private var windowVisible = false
    @State private var onScreen = true
    let pattern: WidgetSkeleton

    private var moving: Bool { active && windowVisible && onScreen && !reduceMotion }

    var body: some View {
        shapes
            .foregroundStyle(Theme.Colors.widgetPlaceholder)
            .background(WidgetWindowVisibility(visible: $windowVisible))
            .onScrollVisibilityChange(threshold: 0.01) { onScreen = $0 }
    }

    private func mark(_ shape: some View, _ index: Int) -> some View {
        shape.modifier(WidgetPulse(moving: moving, delay: Double(index) * 0.095))
    }

    @ViewBuilder private var shapes: some View {
        switch pattern {
        case .card("system", let units):
            let count = WidgetSystem.Layout(units: units, page: 0).visible.count
            HStack(spacing: metrics.spacing.xs) {
                ForEach(0..<count, id: \.self) { index in
                    let diameter = metrics.scaled(count == 4 ? 48 : units == 2 ? 36 : 43)
                    VStack(spacing: metrics.spacing.xs) {
                        mark(Circle().stroke(lineWidth: metrics.scaled(3)), index)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(maxWidth: diameter, maxHeight: diameter)
                            .overlay { line(count == 4 ? 24 : 18, 9, index) }
                        line(index == 0 ? 20 : 29, 7, count + index).frame(height: metrics.scaled(12))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        case .card(OrcaWidget.id, let units):
            HStack(spacing: 0) {
                ForEach(0..<units, id: \.self) { index in
                    VStack(spacing: metrics.spacing.xs) {
                        mark(Circle(), index)
                            .frame(maxWidth: metrics.scaled(42)).frame(height: metrics.scaled(46))
                        line(34, 8, units + index).frame(height: metrics.scaled(13))
                    }.frame(maxWidth: .infinity)
                }
            }
        case .card("weather", let units):
            forecast(units)
        case .card("usage", let units):
            limits(units)
        case .periods(let units, let count):
            readings(units, count: max(1, count))
        case .card(_, let units):
            rows(units)
        }
    }

    private func line(_ width: CGFloat, _ height: CGFloat, _ index: Int) -> some View {
        mark(Capsule(), index).frame(maxWidth: metrics.scaled(width)).frame(height: metrics.scaled(height))
    }

    private func rows(_ units: Int) -> some View {
        let columns = WidgetPageStyle.rows.capacity(units: units) / 3
        return HStack(spacing: metrics.spacing.md) {
            ForEach(0..<columns, id: \.self) { column in
                if column > 0 { Color.clear.frame(width: 1) }
                VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: metrics.spacing.xs) {
                            mark(RoundedRectangle(cornerRadius: metrics.spacing.xs), (row * columns + column) * 2)
                                .frame(width: metrics.scaled(12), height: metrics.scaled(12))
                            GeometryReader { proxy in
                                mark(Capsule(), (row * columns + column) * 2 + 1)
                                    .frame(width: proxy.size.width * [0.77, 0.54, 0.66][(column + row) % 3])
                            }.frame(height: metrics.scaled(8))
                        }
                        .padding(.horizontal, metrics.spacing.xxs)
                        .frame(height: metrics.scaled(19))
                    }
                }
            }
        }
    }

    private func forecast(_ units: Int) -> some View {
        HStack(spacing: metrics.spacing.sm) {
            mark(Circle(), 0).frame(width: metrics.scaled(units >= 6 ? 36 : units == 2 ? 20 : 28))
            VStack(alignment: .leading, spacing: metrics.spacing.sm) {
                line(34, units == 2 ? 16 : 21, 1)
                line(42, 9, units / 2 + 1)
            }
            ForEach(0..<(units / 2 - 1), id: \.self) { index in
                Spacer(minLength: 0)
                VStack(spacing: metrics.spacing.md) {
                    line(35, 8, index + 2)
                    line(22, 10, units / 2 + index + 2)
                }
            }
        }
    }

    private func limits(_ units: Int) -> some View {
        let columns = units >= 4 ? 2 : 1
        let width = units / columns
        return HStack(spacing: metrics.spacing.md) {
            VStack(spacing: metrics.spacing.xs) {
                ForEach(0..<2, id: \.self) { row in
                    line(12, 8, 2 + row * 4).frame(height: metrics.scaled(18))
                }
            }.padding(.top, metrics.scaled(18) + metrics.spacing.xs)
            HStack(spacing: width < 3 ? metrics.spacing.xl : metrics.spacing.xxl) {
                ForEach(0..<columns, id: \.self) { column in
                    VStack(alignment: .leading, spacing: metrics.spacing.xs) {
                        line(42, 9, column).frame(height: metrics.scaled(18))
                        readings(width, count: 2, offset: 3 + column * 2)
                    }
                }
            }
        }
    }

    private func readings(_ units: Int, count: Int, offset: Int = 0) -> some View {
        VStack(spacing: metrics.spacing.xs) {
            ForEach(0..<count, id: \.self) { row in
                let index = offset + row * 5
                HStack(spacing: metrics.spacing.xs) {
                    mark(Capsule(), index).frame(height: metrics.scaled(5))
                    line(28, 10, index + 1).frame(width: metrics.scaled(units < 3 ? 40 : 44), alignment: .trailing)
                    if units >= 4 {
                        line(58, 8, index + 2).frame(width: metrics.scaled(76), alignment: .leading)
                            .padding(.leading, metrics.spacing.xs)
                    }
                }.frame(height: metrics.scaled(18))
            }
        }
    }
}

private struct WidgetPulse: ViewModifier {
    let moving: Bool
    let delay: Double
    @State private var bright = false

    func body(content: Content) -> some View {
        if moving {
            content.opacity(bright ? 1 : 0.33)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.65).repeatForever().delay(delay)) { bright = true }
                }
                .onDisappear { bright = false }
        } else {
            content
        }
    }
}
