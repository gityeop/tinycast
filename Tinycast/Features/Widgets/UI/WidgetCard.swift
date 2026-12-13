import SwiftUI

struct WidgetCard<Content: View>: View {
    @Environment(\.metrics) private var metrics
    let title: String
    let selected: Bool
    let hovered: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let position: Int
    let pages: Int
    let direction: Int
    @ViewBuilder var content: () -> Content

    private var border: Color {
        if selected { return .accentColor }
        return hovered ? Theme.Colors.border : Theme.Colors.cardStroke
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.radius.card, style: .continuous)
        ZStack {
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(position)
                .transition(.push(from: direction > 0 ? .trailing : .leading))
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: position)
        .clipped()
        .padding(.bottom, pages > 1 ? metrics.scaled(16) : 0)
        .lineLimit(1)
        .font(.system(size: metrics.scaled(12)))
        .buttonStyle(.plain)
        .padding(.horizontal, metrics.spacing.lg)
        .padding(.vertical, pages > 1 ? metrics.spacing.sm : metrics.spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.cardFill, in: shape)
        .background(selected ? Color.accentColor.opacity(0.12) : hovered ? Theme.Colors.rowHover : Color.clear, in: shape)
        .overlay(shape.strokeBorder(border, lineWidth: selected ? 2 : 1))
        .clipShape(shape)
        .contentShape(shape)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
