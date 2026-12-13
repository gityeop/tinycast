import SwiftUI

struct WidgetItems: View {
    @Environment(\.metrics) private var metrics
    let items: [PopoverMenuItem]
    let empty: String
    let hints: Int?
    @State private var hovered: Int?

    var body: some View {
        if items.isEmpty {
            WidgetStatus(text: empty)
        } else {
            HStack(spacing: metrics.spacing.md) {
                ForEach(0..<((items.count + 2) / 3), id: \.self) { column in
                    if column > 0 { Divider().padding(.vertical, metrics.spacing.xs) }
                    VStack(alignment: .leading, spacing: metrics.spacing.xxs) {
                        ForEach((3 * column)..<min(3 * column + 3, items.count), id: \.self) { i in
                            item(i)
                        }
                    }.frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func item(_ index: Int) -> some View {
        let item = items[index]
        let label = [item.detail, item.title].compactMap { $0 }.joined(separator: "  ")
        return Button(action: item.action) {
            HStack(spacing: metrics.spacing.xs) {
                if items.count == 1, let time = item.detail {
                    VStack(spacing: metrics.spacing.xs) {
                        Text(time).foregroundStyle(Theme.Colors.textSecondary).monospacedDigit()
                        Text(item.title).fontWeight(.semibold).lineLimit(2).multilineTextAlignment(.center)
                    }
                } else {
                    if let detail = item.detail {
                        Text(detail).foregroundStyle(Theme.Colors.textSecondary)
                            .monospacedDigit().layoutPriority(1)
                    }
                    if item.detail == nil, case .symbol(let icon) = item.icon {
                        Image(systemName: icon)
                            .font(.system(size: metrics.scaled(11)))
                            .frame(width: metrics.scaled(14))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .accessibilityHidden(true)
                    }
                    Text(item.title).fontWeight(.medium).truncationMode(.tail)
                    if items.count > 1 { Spacer(minLength: 0) }
                }
                if let hints, hints + index < 10 {
                    Text("⌘\((hints + index + 1) % 10)")
                        .font(metrics.typography.keyCap).foregroundStyle(Theme.Colors.textSecondary)
                        .fixedSize()
                }
            }
            .padding(.horizontal, metrics.spacing.xxs)
            .frame(maxWidth: .infinity, minHeight: metrics.scaled(19))
            .background(hovered == index ? Theme.Colors.controlHover : Color.clear,
                        in: RoundedRectangle(cornerRadius: metrics.radius.menu))
            .contentShape(Rectangle())
        }
        .help(label)
        .onHover { over in hovered = over ? index : nil }
    }
}

struct WidgetTransport: View {
    @Environment(\.metrics) private var metrics
    let title: String
    let artist: String
    let controls: [PopoverMenuItem]
    let units: Int

    var body: some View {
        let metadata = !title.isEmpty || !artist.isEmpty
        let wide = units >= 6
        let layout = wide ? AnyLayout(HStackLayout(spacing: metrics.spacing.lg))
            : AnyLayout(VStackLayout(spacing: metrics.spacing.xxs))
        layout {
            if metadata {
                if wide {
                    Image(systemName: "waveform")
                        .font(.system(size: metrics.scaled(24)))
                        .foregroundStyle(Theme.Colors.menuSymbol)
                }
                VStack(alignment: wide ? .leading : .center, spacing: 0) {
                    if !title.isEmpty { Text(title).fontWeight(.medium) }
                    if !artist.isEmpty { Text(artist).foregroundStyle(Theme.Colors.textSecondary) }
                }
                .help([title, artist].filter { !$0.isEmpty }.joined(separator: " · "))
                if wide { Spacer(minLength: 0) }
            }
            HStack(spacing: metrics.spacing.md) {
                ForEach(controls.indices, id: \.self) { i in
                    let action = controls[i]
                    if case .symbol(let symbol) = action.icon {
                        Button(action: action.action) {
                            Image(systemName: symbol)
                                .frame(width: metrics.scaled(24), height: metrics.scaled(24))
                                .background(i == 1 ? Theme.Colors.controlSurface : Color.clear, in: Circle())
                                .contentShape(Circle())
                        }.help(action.title).accessibilityLabel(action.title)
                    }
                }
            }.fixedSize()
        }
    }
}
