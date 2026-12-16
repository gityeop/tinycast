import SwiftUI

extension EnvironmentValues {
    @Entry var orcaMotionEnabled = true
    @Entry var widgetItemIndex: Int?
}

struct OrcaBotStrip: View {
    @Environment(\.metrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.orcaMotionEnabled) private var active
    @Environment(\.widgetItemIndex) private var selection
    let rows: [OrcaWidgetPage.Row]
    let pictures: [String: OrcaBotPicture]
    let open: (Int) -> Void
    @State private var hovered: Int?
    @State private var windowVisible = false
    @State private var onScreen = true

    var body: some View {
        Group {
            if active && !reduceMotion && windowVisible && onScreen && !rows.isEmpty {
                let rate = rows.allSatisfy { $0.activity == .idle } ? 8.0 : 24.0
                TimelineView(.animation(minimumInterval: 1 / rate)) { tick in
                    icons(at: tick.date.timeIntervalSinceReferenceDate)
                }
            } else {
                icons(at: nil)
            }
        }
        .background(BotWindowVisibility(visible: $windowVisible))
        .onScrollVisibilityChange(threshold: 0.01) { onScreen = $0 }
    }

    func icons(at time: TimeInterval?) -> some View {
        HStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                let row = rows[index]
                let pose = BotPose(row.activity, time: time, index: index)
                let selected = selection == index
                let subdued = selection != nil && !selected
                let magnification = selected ? 1.09 : subdued ? 0.90 : 1
                Button { open(index) } label: {
                    VStack(spacing: metrics.spacing.xs) {
                        avatar(row)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(maxWidth: metrics.scaled(42))
                            .compositingGroup()
                            .saturation(row.activity == .idle ? 0.28 : 1)
                            .opacity(row.activity == .idle ? 0.64 : 1)
                            .overlay { rim(row.activity, pose: pose) }
                            .scaleEffect(pose.scale * magnification)
                            .frame(height: metrics.scaled(46))
                            .rotationEffect(.degrees(pose.angle))
                            .offset(y: (pose.y - (selected ? 2 : 0)) * metrics.scale)
                            .padding(.horizontal, metrics.spacing.xxs)
                        Text(row.title)
                            .font(.system(size: metrics.scaled(11), weight: selected ? .bold : .medium))
                            .truncationMode(.tail)
                            .lineLimit(1)
                            .overlay(alignment: .bottom) {
                                if selected {
                                    Capsule().fill(Color.accentColor)
                                        .frame(width: metrics.scaled(18), height: metrics.scaled(3))
                                        .offset(y: metrics.scaled(7))
                                }
                            }
                    }
                    .opacity(subdued && hovered != index ? 0.8 : 1)
                    .scaleEffect(hovered == index && !selected ? 1.04 : 1)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.15), value: selection)
                    .padding(.horizontal, metrics.spacing.xs)
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .frame(minWidth: 0, maxWidth: metrics.scaled(74))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityLabel(row.title)
                .accessibilityValue(row.activity == .decision ? "Needs you" : row.activity == .working ? "Working" : "Idle")
                .help(row.title)
                .onHover { over in
                    if over { hovered = index } else if hovered == index { hovered = nil }
                }
            }
        }
    }

    @ViewBuilder private func rim(_ activity: OrcaWidgetPage.BotActivity, pose: BotPose) -> some View {
        let outline = RoundedRectangle(cornerRadius: metrics.scaled(13), style: .continuous)
            .inset(by: -metrics.scaled(2))
        switch activity {
        case .decision:
            outline.stroke(Theme.Colors.warning.opacity(0.8 + 0.2 * pose.pulse),
                           lineWidth: (2 + pose.pulse) * metrics.scale)
                .shadow(color: Theme.Colors.warning.opacity(0.5 * pose.pulse), radius: metrics.scaled(3))
        case .working:
            let tint = Theme.Colors.OrcaStudies.signal
            outline.stroke(AngularGradient(colors: [tint, tint.opacity(0.25), tint.opacity(0.3), tint],
                                           center: .center, angle: .radians(pose.sweep)), lineWidth: metrics.scaled(2))
        case .idle: EmptyView()
        }
    }

    @ViewBuilder private func avatar(_ row: OrcaWidgetPage.Row) -> some View {
        if let picture = pictures[row.botID] {
            Image(decorative: picture.image, scale: 1)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if let rgb = picture.background {
                        Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
                              blue: Double(rgb & 255) / 255)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: metrics.scaled(11), style: .continuous))
        } else {
            BotAvatar(name: row.title)
        }
    }
}

private struct BotPose {
    var y = 0.0
    var angle = 0.0
    var scale = 1.0
    var pulse = 0.0
    var sweep = 0.0

    init(_ activity: OrcaWidgetPage.BotActivity, time: TimeInterval?, index: Int) {
        guard let time else { return }
        let phase = time + Double(index) * 0.23
        switch activity {
        case .decision:
            let beat = phase.truncatingRemainder(dividingBy: 3.6)
            pulse = (1 - cos(beat * .pi / 0.9)) / 2
            if beat < 0.72 {
                let hop = sin(beat * .pi / 0.36)
                y = -abs(hop) * (beat < 0.36 ? 4.5 : 2.5)
                angle = hop * 4
            }
        case .working:
            let wave = phase * .pi / 1.6
            y = 2.5 * sin(wave)
            angle = 3 * cos(wave)
            sweep = phase.truncatingRemainder(dividingBy: 3.2) * .pi / 1.6
        case .idle:
            scale = 0.96 + 0.025 * sin(phase * .pi / 3)
        }
    }
}

private struct BotWindowVisibility: NSViewRepresentable {
    @Binding var visible: Bool

    func makeNSView(context: Context) -> Probe { Probe(visible: $visible) }
    func updateNSView(_ view: Probe, context: Context) {}

    final class Probe: NSView {
        let visible: Binding<Bool>
        private var observation: NotificationToken?

        init(visible: Binding<Bool>) {
            self.visible = visible
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observation = nil
            if let window {
                let center = NotificationCenter.default
                let token = center.addObserver(forName: NSWindow.didChangeOcclusionStateNotification,
                                               object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.updateVisibility() }
                }
                observation = NotificationToken(token, center: center)
            }
            Task { @MainActor [weak self] in self?.updateVisibility() }
        }

        private func updateVisibility() {
            visible.wrappedValue = window?.occlusionState.contains(.visible) == true
        }
    }
}

private struct BotAvatar: View {
    typealias Palette = Theme.Colors.BotAvatar
    let name: String

    var body: some View {
        // Swift's hashValue varies by process, so the same name gets a stable FNV-1a seed.
        let seed = name.precomposedStringWithCanonicalMapping.utf8.reduce(UInt64(0xcbf29ce484222325)) {
            ($0 ^ UInt64($1)) &* 0x100000001b3
        }
        let hue = Palette.hues[Int(seed % UInt64(Palette.hues.count))]
        let shell = Palette.shell(hue)
        return Canvas { context, size in
            let unit = min(size.width, size.height) / 48
            context.translateBy(x: (size.width - 48 * unit) / 2, y: (size.height - 48 * unit) / 2)
            context.scaleBy(x: unit, y: unit)
            let paint = GraphicsContext.Shading.linearGradient(shell, startPoint: .init(x: 16, y: 8),
                                                               endPoint: .init(x: 27, y: 46))
            let ink = GraphicsContext.Shading.color(Palette.visor)
            let gloss = GraphicsContext.Shading.color(.white.opacity(0.55))
            let white = GraphicsContext.Shading.color(.white)
            func box(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius, style: .continuous)
            }

            switch (seed >> 26) & 3 {
            case 0:
                context.fill(box(22.5, 6, 3, 9, 1.5), with: paint)
                context.fill(box(20, 1, 8, 8, 4), with: paint)
                context.fill(box(22, 2, 4, 2, 1), with: gloss)
            case 1:
                context.fill(box(0, 20, 48, 15, 6), with: paint)
                context.stroke(box(6, 5, 36, 36, 17), with: paint, lineWidth: 3)
            case 2:
                var ears = Path()
                ears.addLines([.init(x: 5, y: 23), .init(x: 7, y: 5), .init(x: 20, y: 14),
                               .init(x: 28, y: 14), .init(x: 41, y: 5), .init(x: 43, y: 23)])
                ears.closeSubpath()
                context.fill(ears, with: paint)
                context.stroke(ears, with: paint, style: StrokeStyle(lineWidth: 3, lineJoin: .round))
            default:
                for x: CGFloat in [4, 30] {
                    context.fill(box(x, 5, 14, 15, 7), with: paint)
                    context.fill(box(x + 3, 8, 8, 9, 4), with: .color(Palette.visor.opacity(0.28)))
                }
            }

            let radius: CGFloat = (seed >> 12) & 1 == 0 ? 13 : 19
            let body = box(3, 10, 42, 34, radius)
            context.fill(body, with: paint)
            context.stroke(body, with: .color(Palette.visor.opacity(0.14)), lineWidth: 0.75)
            context.fill(box(17, 11, 14, 1.5, 1), with: gloss)
            context.fill(box(7, 17, 34, 21, 10), with: ink)
            context.fill(box(12, 18, 24, 2, 1), with: .color(.white.opacity(0.13)))

            for x: CGFloat in [17, 31] {
                switch (seed >> 33) & 3 {
                case 0: context.fill(box(x - 2, 23, 4, 9, 2), with: white)
                case 1:
                    var smile = Path()
                    smile.move(to: .init(x: x - 3, y: 29))
                    smile.addQuadCurve(to: .init(x: x + 3, y: 29), control: .init(x: x, y: 22))
                    context.stroke(smile, with: white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                case 3 where x > 24: context.fill(box(x - 3.5, 26, 7, 3, 1.5), with: white)
                default: context.fill(box(x - 2.5, 24, 5, 7, 2.5), with: white)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
