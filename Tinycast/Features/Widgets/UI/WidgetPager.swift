import SwiftUI

struct WidgetPager: View {
    @Environment(\.metrics) private var metrics
    let position: Int
    let pages: Int
    let hovered: Bool
    let resizable: Bool
    let turn: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            direction(-1)
            direction(1)
        }
        .overlay {
            HStack(spacing: metrics.spacing.xs) {
                ForEach(1...pages, id: \.self) { page in
                    Capsule()
                        .fill(page == position ? Theme.Colors.menuSymbol : Theme.Colors.textSecondary.opacity(0.4))
                        .frame(width: page == position ? metrics.spacing.lg : metrics.spacing.xs,
                               height: metrics.spacing.xs)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
        .background(WidgetScrollReader(turn: turn))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Page \(position) of \(pages)")
    }

    private func direction(_ step: Int) -> some View {
        let previous = step < 0
        let label = previous ? "Previous page" : "Next page"
        return Button { turn(step) } label: {
            Image(systemName: previous ? "chevron.left" : "chevron.right")
                .font(.system(size: metrics.scaled(11), weight: .bold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(width: metrics.scaled(26), height: metrics.scaled(18))
                .background(Theme.Colors.controlSurface, in: Capsule())
                .opacity(hovered ? 1 : 0)
                .padding(.horizontal, resizable ? metrics.scaled(25) : metrics.spacing.md)
                .frame(maxWidth: .infinity, minHeight: metrics.scaled(26), alignment: previous ? .leading : .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(label)
        .help(label)
    }
}

private struct WidgetScrollReader: NSViewRepresentable {
    let turn: (Int) -> Void

    func makeNSView(context: Context) -> Reader { Reader() }
    func updateNSView(_ view: Reader, context: Context) { view.turn = turn }

    final class Reader: NSView {
        var turn: ((Int) -> Void)?
        private var monitor: Any?
        private var paging = WidgetPaging()

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            // A local monitor leaves item buttons and card reordering in the hit-test path.
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .swipe]) { [weak self] event in
                self?.consume(event) == true ? nil : event
            }
        }

        private func consume(_ event: NSEvent) -> Bool {
            guard let window, event.window === window, !isHiddenOrHasHiddenAncestor,
                visibleRect.contains(convert(event.locationInWindow, from: nil)) else { return false }
            if event.type == .swipe {
                guard abs(event.deltaX) > abs(event.deltaY) else { return false }
                turn?(event.deltaX < 0 ? 1 : -1)
                return true
            }
            let x = event.scrollingDeltaX
            let horizontal = abs(x) > abs(event.scrollingDeltaY)
            guard event.momentumPhase.isEmpty else { return horizontal }
            let step: Int?
            if event.phase.isEmpty {
                guard horizontal else { return false }
                step = paging.wheel(delta: x, at: event.timestamp)
            } else {
                step = paging.swipe(delta: horizontal ? x : 0, began: event.phase.contains(.began))
            }
            if let step { turn?(step) }
            return horizontal
        }
    }
}
