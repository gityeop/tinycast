import SwiftUI

extension OrcaStudy {
    var arcade: some View {
        VStack(spacing: 0) {
            if !page.counts.isEmpty {
                HStack(spacing: metrics.spacing.xs) {
                    ForEach(Array(page.counts.enumerated()), id: \.offset) { index, count in
                        VStack(spacing: 0) {
                            PixelVisitor(kind: index, awake: count.value > 0)
                                .frame(height: metrics.scaled(page.rows.isEmpty ? 36 : 19))
                            let label = Text(name(count)).font(type(10, .bold, .rounded))
                            let score = Text("×\(count.value)").font(type(12, .black, .monospaced))
                            if page.compact && page.counts.count > 1 {
                                score.minimumScaleFactor(0.65)
                                label
                            } else {
                                Text("\(label) \(score)").minimumScaleFactor(0.6)
                            }
                        }
                    }
                }
            }
            if page.compact && !page.rows.isEmpty {
                pairs { index in
                    PixelVisitor(kind: page.rows[index].symbol == "clock" ? 3 : 2, awake: true)
                        .frame(width: metrics.scaled(19), height: metrics.scaled(16))
                    smallRun(index).frame(maxWidth: .infinity)
                }
            } else if !page.rows.isEmpty {
                HStack(spacing: metrics.spacing.sm) {
                    ForEach(page.rows.indices, id: \.self) { index in
                        let row = page.rows[index]
                        link(index) {
                            VStack(spacing: metrics.spacing.xxs) {
                                if page.counts.isEmpty {
                                    PixelVisitor(kind: row.symbol == "clock" ? 3 : 2, awake: true)
                                        .frame(height: metrics.scaled(24))
                                }
                                phrase(index, mark: " — ", size: 12, face: .rounded)
                                    .lineLimit(page.counts.isEmpty ? 3 : 2)
                                    .minimumScaleFactor(0.83)
                                    .multilineTextAlignment(.center)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct PixelVisitor: View {
    let kind: Int
    let awake: Bool

    private static let pixels = [
        [0b001111100, 0b011000110, 0b011000110, 0b000011100, 0b000110000, 0b000000000, 0b000110000],
        [0b010000010, 0b001000100, 0b011111110, 0b110111011, 0b111111111, 0b010000010, 0b101000101],
        [0b000111000, 0b001111100, 0b011111110, 0b100111001, 0b111111111, 0b011111110, 0b110000011],
        [0b000010000, 0b000111000, 0b001101100, 0b001111100, 0b011111110, 0b110101011, 0b100010001]
    ]

    var body: some View {
        Canvas { context, size in
            let unit = min(size.width / 10, size.height / 8)
            let origin = (size.width - unit * 10) / 2
            let rows = Self.pixels[kind]
            var path = Path()
            for (y, bits) in rows.enumerated() {
                for x in 0..<9 where bits & (1 << x) != 0 {
                    path.addRect(CGRect(x: origin + CGFloat(x) * unit, y: CGFloat(y) * unit, width: unit, height: unit))
                }
            }
            let color = Theme.Colors.OrcaStudies.cuts[(kind + 2) % 4]
            context.translateBy(x: unit, y: unit)
            context.fill(path, with: .color(color))
            context.translateBy(x: -unit, y: -unit)
            context.fill(path, with: .color(Theme.Colors.textPrimary))
        }
        .opacity(awake ? 1 : 0.35)
        .accessibilityHidden(true)
    }
}
