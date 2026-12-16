import SwiftUI

struct WidgetCardGeometry {
    let metrics: InterfaceMetrics

    var radius: CGFloat { metrics.radius.panel - metrics.spacing.md }
    var shape: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }
    var height: CGFloat { metrics.scaled(106) }
    var pageInset: CGFloat { metrics.spacing.lg + metrics.spacing.xs }
}

struct WidgetCard<Content: View>: View {
    @Environment(\.metrics) private var metrics
    let title: String
    let selected: Bool
    let hovered: Bool
    let grip: Color?
    @ViewBuilder var content: () -> Content

    private var border: Color {
        if selected { return .accentColor }
        return hovered ? Theme.Colors.border : Theme.Colors.cardStroke
    }

    var body: some View {
        let geometry = WidgetCardGeometry(metrics: metrics)
        let shape = geometry.shape
        content()
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .background(Theme.Colors.cardFill, in: shape)
            .background(selected ? Color.accentColor.opacity(0.12) : hovered ? Theme.Colors.rowHover : Color.clear, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: selected ? 2 : 1))
            .overlay {
                if let grip {
                    shape.inset(by: metrics.spacing.sm)
                        .stroke(grip, lineWidth: 1.5 * metrics.scale)
                        .mask(alignment: .bottomTrailing) {
                            Rectangle().frame(width: geometry.radius, height: geometry.radius)
                        }
                        .allowsHitTesting(false)
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// A transparent wide face must never enlarge the narrow face next to it.
struct WidgetResizeLayers<Face: View>: View {
    let sizes: [Int]
    @ViewBuilder let face: (Int) -> Face

    var body: some View {
        GeometryReader { bounds in
            ForEach(sizes, id: \.self) { units in
                face(units)
                    .frame(width: bounds.size.width, height: bounds.size.height)
                    .clipped()
            }
        }
    }
}

struct WidgetCardFace<Content: View>: View {
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let pages: Int
    let turn: WidgetPaging.Turn?
    let units: Int
    @ViewBuilder var content: (Int?) -> Content
    @State private var sliding: WidgetPaging.Turn?

    var body: some View {
        let geometry = WidgetCardGeometry(metrics: metrics)
        ZStack {
            if let sliding, sliding == turn, pages > 1 {
                WidgetSlide(turn: sliding, content: content) {
                    if self.sliding == sliding { self.sliding = nil }
                }
                .id(sliding)
            } else {
                content(nil).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onChange(of: turn) { _, next in sliding = reduceMotion ? nil : next }
        .clipped()
        .padding(.bottom, pages > 1 ? geometry.pageInset : 0)
        .lineLimit(1)
        .font(.system(size: metrics.scaled(12)))
        .buttonStyle(.plain)
        .padding(.horizontal, units == 2 ? metrics.spacing.sm : metrics.spacing.lg)
        .padding(.vertical, metrics.spacing.lg)
    }
}

private struct WidgetSlide<Content: View>: View {
    let turn: WidgetPaging.Turn
    let content: (Int?) -> Content
    let finish: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let offsets = turn.offsets(progress: progress)
            ZStack {
                content(turn.from)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .offset(x: offsets.outgoing * proxy.size.width)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                content(nil)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .offset(x: offsets.incoming * proxy.size.width)
            }
        }
        .onAppear {
            withAnimation(.smooth(duration: 0.24)) {
                progress = 1
            } completion: {
                finish()
            }
        }
    }
}

struct WidgetStatus: View {
    let text: String
    var loading = false

    var body: some View {
        if loading {
            Image(systemName: "arrow.triangle.2.circlepath")
                .symbolEffect(.rotate, options: .repeating)
                .foregroundStyle(Theme.Colors.menuSymbol)
                .accessibilityLabel(text)
        } else {
            Text(text)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }
}
