import SwiftUI

struct WidgetCard<Content: View>: View {
    @Environment(\.metrics) private var metrics
    let title: String
    let symbol: String
    let selected: Bool
    let hovered: Bool
    let position: Int
    let pages: Int
    let nextPage: () -> Void
    @ViewBuilder var content: () -> Content

    private var border: Color {
        if selected { return .accentColor }
        return hovered ? Theme.Colors.border : Theme.Colors.cardStroke
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.radius.card, style: .continuous)
        VStack(spacing: metrics.spacing.xs) {
            HStack(spacing: metrics.spacing.sm) {
                Image(systemName: symbol)
                    .foregroundStyle(selected ? Color.accentColor : Theme.Colors.menuSymbol)
                    .accessibilityHidden(true)
                Text(title).minimumScaleFactor(0.88).help(title)
                Spacer(minLength: 0)
                if pages > 1 {
                    Button(action: nextPage) {
                        Text("\(position)/\(pages)")
                            .font(.system(size: metrics.scaled(10), weight: .medium).monospacedDigit())
                            .padding(.horizontal, metrics.spacing.sm)
                            .frame(height: metrics.scaled(17))
                            .background(Theme.Colors.controlSurface, in: Capsule())
                    }
                    .fixedSize()
                    .help("Next page (⇧⌘↓)")
                    .accessibilityLabel("Page \(position) of \(pages), next page")
                }
            }
            .frame(height: metrics.scaled(17))
            .font(.system(size: metrics.scaled(11), weight: .semibold))
            .foregroundStyle(Theme.Colors.menuSymbol)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .lineLimit(1)
        .font(.system(size: metrics.scaled(12)))
        .buttonStyle(.plain)
        .padding(.horizontal, metrics.spacing.lg)
        .padding(.vertical, metrics.spacing.md)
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
