import SwiftUI

struct SignalLine: View {
    /// Room kept free above and below the line, half the height of a `SignalScale` label.
    private nonisolated static let inset = 10.0
    /// Readings further apart than this share of a night aren't joined.
    private nonisolated static let gap = 0.07

    let curve: SignalCurve
    let highlight: SignalCurve.Point?
    let interval: DateInterval

    var body: some View {
        Canvas { context, size in
            guard let range = curve.range(including: highlight) else { return }
            let span = max(range.upperBound - range.lowerBound, 1)
            func place(_ point: SignalCurve.Point) -> CGPoint {
                CGPoint(x: point.fraction * size.width,
                        y: Self.inset + (range.upperBound - point.value) / span * (size.height - 2 * Self.inset))
            }
            var line = Path()
            var last: SignalCurve.Point?
            for point in curve.points(through: highlight) {
                if let last, point.fraction - last.fraction < Self.gap { line.addLine(to: place(point)) } else { line.move(to: place(point)) }
                last = point
            }
            context.stroke(line, with: .color(DS.pulse), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

            guard let highlight else { return }
            let center = place(highlight)
            let dot = CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)
            context.fill(Path(ellipseIn: dot.insetBy(dx: -2, dy: -2)), with: .color(DS.bg))
            context.fill(Path(ellipseIn: dot), with: .color(DS.pulse))
            let time = HomeMetric.clockText(interval.start.addingTimeInterval(highlight.fraction * interval.duration))
            let label = context.resolve(Text("\(Int(highlight.value.rounded())) at \(time)")
                .font(.footnote.weight(.semibold)).foregroundStyle(DS.textPrimary))
            let labelSize = label.measure(in: size)
            // On whichever side has room, on a dark plate so any lane behind it is quiet.
            let x = center.x + 12 + labelSize.width < size.width ? center.x + 12 : center.x - 12 - labelSize.width
            let y = min(max(center.y - labelSize.height / 2, 0), size.height - labelSize.height)
            let plate = CGRect(origin: CGPoint(x: x, y: y), size: labelSize)
            context.fill(Path(roundedRect: plate.insetBy(dx: -4, dy: -2), cornerRadius: 5), with: .color(DS.bg.opacity(0.75)))
            context.draw(label, in: plate)
        }
    }
}
