import SwiftUI

struct WidgetRemovalTarget: NSViewRepresentable {
    private let region = Region()

    func makeNSView(context: Context) -> Region { region }
    func updateNSView(_ view: Region, context: Context) {}

    func contains(_ point: CGPoint) -> Bool {
        region.window != nil && region.bounds.intersection(region.visibleRect).contains(region.convert(point, from: nil))
    }

    final class Region: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

struct WidgetMoveHandle: NSViewRepresentable {
    struct Drag {
        let grab: CGPoint
        let translation: CGSize
        let windowPoint: CGPoint
    }

    let select: () -> Void
    let change: (Drag, Bool) -> Void

    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ view: Region, context: Context) { view.handle = self }

    final class Region: NSView {
        var handle: WidgetMoveHandle?
        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard let window, let handle else { return }
            let grab = convert(event.locationInWindow, from: nil)
            WidgetDrag.move.track(event, in: window, click: handle.select) { point, delta, released in
                handle.change(Drag(grab: grab, translation: delta, windowPoint: point), released)
            }
        }
    }
}

@MainActor
enum WidgetDrag {
    case move, resize

    // Reordering cards or swapping page controls can detach the hit view before mouse-up.
    func track(_ event: NSEvent, in window: NSWindow, click: @escaping () -> Void = {},
               change: @escaping (CGPoint, CGSize, Bool) -> Void) {
        let start = event.locationInWindow
        var dragging = false
        window.trackEvents(
            matching: [.leftMouseDragged, .leftMouseUp], timeout: NSEvent.foreverDuration,
            mode: .eventTracking
        ) { tracked, stop in
            guard let tracked else {
                stop.pointee = true
                if dragging { change(start, .zero, true) }
                return
            }
            let point = tracked.locationInWindow
            let delta = CGSize(width: point.x - start.x, height: start.y - point.y)
            if tracked.type == .leftMouseUp {
                stop.pointee = true
                if dragging { change(point, delta, true) } else { click() }
                return
            }
            if !dragging {
                switch self {
                case .move: dragging = hypot(delta.width, delta.height) >= 4
                case .resize: dragging = abs(delta.width) >= 1
                }
            }
            if dragging { change(point, delta, false) }
        }
    }
}
