import SwiftUI

extension OrcaStudy {
    var ticket: some View {
        HStack(spacing: metrics.spacing.sm) {
            Canvas { context, size in
                var y: CGFloat = 0
                let seed = page.counts.first?.value ?? page.rows.count
                while y < size.height {
                    let weight = CGFloat((Int(y) + seed) % 3 + 1)
                    let bar = CGRect(x: 0, y: y, width: size.width, height: weight)
                    context.fill(Path(bar), with: .color(Palette.ink))
                    y += weight + (Int(y).isMultiple(of: 3) ? 2 : 1)
                }
            }
            .frame(width: metrics.scaled(page.compact ? 9 : 21))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                if !page.counts.isEmpty {
                    if page.rows.isEmpty {
                        ForEach(page.counts, id: \.label) { count in
                            HStack(spacing: metrics.spacing.xxs) {
                                Text(count.label.uppercased()).font(type(11, .medium, .monospaced))
                                Spacer(minLength: 0)
                                Text(count.value.formatted()).font(type(17, .heavy, .monospaced))
                            }.minimumScaleFactor(0.7)
                        }
                    } else {
                        totals(15, face: .monospaced, color: Palette.ink)
                        Rectangle().fill(Palette.ink).frame(height: 1)
                    }
                }
                if !page.rows.isEmpty {
                    pairs { index in
                        Group {
                            if page.compact {
                                smallRun(index)
                            } else {
                                phrase(index, mark: " / ", size: 12, face: .monospaced).minimumScaleFactor(0.85)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, metrics.spacing.md)
        .padding(.vertical, metrics.spacing.xs)
        .foregroundStyle(Palette.ink)
        .background(Palette.paper)
        .clipShape(TicketEdge())
    }

    var collage: some View {
        VStack(spacing: metrics.spacing.xxs) {
            if !page.counts.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(page.counts.enumerated()), id: \.offset) { index, count in
                        let solo = page.rows.isEmpty
                        let number = Text(count.value.formatted()).font(type(solo ? 29 : 16, .black))
                        let label = Text(name(count).uppercased()).font(type(9, .heavy))
                        Group {
                            if solo && page.counts.count > 1 {
                                VStack(spacing: 0) { number; label }
                            } else {
                                Text("\(label)  \(number)")
                            }
                        }
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, solo && page.counts.count == 1 ? metrics.spacing.lg : metrics.spacing.xs)
                        .frame(maxWidth: .infinity, maxHeight: solo ? .infinity : metrics.scaled(24))
                        .background(Palette.cuts[(index + 2) % 4], in: PaperCut(flipped: index.isMultiple(of: 2)))
                    }
                }
            }
            if page.compact && !page.rows.isEmpty {
                pairs { index in
                    smallRun(index)
                        .padding(.horizontal, metrics.spacing.sm)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Palette.cuts[index], in: PaperCut(flipped: index.isMultiple(of: 2)))
                }
            } else if !page.rows.isEmpty {
                HStack(spacing: metrics.spacing.xxs) {
                    ForEach(page.rows.indices, id: \.self) { index in
                        let tilted = index.isMultiple(of: 2)
                        link(index) {
                            phrase(index, mark: "  •  ", size: 13)
                                .lineLimit(page.counts.isEmpty ? 3 : 2)
                                .multilineTextAlignment(.center)
                                .minimumScaleFactor(0.8)
                                .rotationEffect(.degrees(tilted ? -4 : 4))
                                .padding(.horizontal, metrics.spacing.lg)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Palette.cuts[index], in: PaperCut(flipped: tilted))
                        }
                    }
                }
            }
        }
        .foregroundStyle(Palette.ink)
    }
}

private struct TicketEdge: Shape {
    func path(in rect: CGRect) -> Path {
        var edge = Path()
        edge.move(to: .zero)
        for side in [1, -1] {
            let x = side == 1 ? rect.width : 0
            let height = rect.height / 24
            for index in 0...24 {
                let y = CGFloat(side == 1 ? index : 24 - index) * height
                edge.addLine(to: CGPoint(x: x - (index.isMultiple(of: 2) ? 0 : CGFloat(side) * height), y: y))
            }
        }
        edge.closeSubpath()
        return edge
    }
}

private struct PaperCut: Shape {
    let flipped: Bool

    func path(in rect: CGRect) -> Path {
        let slice = min(11, rect.height * 0.19, rect.width * 0.1)
        let a = flipped ? slice : 0
        let b = slice - a
        var path = Path()
        path.addLines([CGPoint(x: a, y: slice * 0.3), CGPoint(x: rect.width - a, y: 0),
                       CGPoint(x: rect.width - b, y: rect.height - slice * 0.3), CGPoint(x: b, y: rect.height)])
        path.closeSubpath()
        return path
    }
}
