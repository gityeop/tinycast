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
        private var start: CGPoint?
        private var grab = CGPoint.zero
        private var moving = false
        private var initial: WidgetMoveHandle?
        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            // Retain the original coordinate system even as this card changes rows.
            initial = handle
            start = event.locationInWindow
            grab = convert(event.locationInWindow, from: nil)
            moving = false
        }

        override func mouseDragged(with event: NSEvent) {
            guard let start else { return }
            let point = event.locationInWindow
            if !moving && hypot(point.x - start.x, point.y - start.y) < 4 { return }
            moving = true
            send(point, from: start, released: false)
        }

        override func mouseUp(with event: NSEvent) {
            guard let start else { return }
            if moving {
                send(event.locationInWindow, from: start, released: true)
            } else {
                initial?.select()
            }
            self.start = nil
            initial = nil
        }

        private func send(_ point: CGPoint, from start: CGPoint, released: Bool) {
            let delta = CGSize(width: point.x - start.x, height: start.y - point.y)
            initial?.change(Drag(grab: grab, translation: delta, windowPoint: point), released)
        }
    }
}
