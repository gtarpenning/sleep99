import SwiftUI

/// One signal over the night with its average as a dotted line, on its own scale.
struct SignalLine: View {
    /// Room kept free above and below the line, half the height of a `SignalScale` label.
    private nonisolated static let inset = 10.0

    let line: NightLine
    let interval: DateInterval
    let namesHighlight: Bool
    let namesAverage: Bool
    let scrub: Double?

    var body: some View {
        let color = line.signal.color
        Canvas { context, size in
            let range = line.range
            let span = max(range.upperBound - range.lowerBound, 1)
            func place(_ fraction: Double, _ value: Double) -> CGPoint {
                CGPoint(x: fraction * size.width,
                        y: Self.inset + (range.upperBound - value) / span * (size.height - 2 * Self.inset))
            }
            func dot(at center: CGPoint) {
                let circle = CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)
                context.fill(Path(ellipseIn: circle.insetBy(dx: -2, dy: -2)), with: .color(DS.bg))
                context.fill(Path(ellipseIn: circle), with: .color(color))
            }
            /// On a dark plate, so any lane behind it is quiet.
            func label(_ text: GraphicsContext.ResolvedText, in plate: CGRect) {
                context.fill(Path(roundedRect: plate.insetBy(dx: -4, dy: -2), cornerRadius: 5), with: .color(DS.bg.opacity(0.75)))
                context.draw(text, in: plate)
            }

            var average = Path()
            average.move(to: place(0, line.average))
            average.addLine(to: place(1, line.average))
            context.stroke(average, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))

            let points = line.curve.points(through: line.highlight)
            var path = Path()
            var last: SignalCurve.Point?
            for point in points {
                let position = place(point.fraction, point.value)
                if let last, point.fraction - last.fraction < SignalCurve.gap { path.addLine(to: position) } else { path.move(to: position) }
                last = point
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

            var taken: CGRect?
            if namesHighlight, let highlight = line.highlight {
                let center = place(highlight.fraction, highlight.value)
                dot(at: center)
                let time = HomeMetric.clockText(interval.start.addingTimeInterval(highlight.fraction * interval.duration))
                let text = context.resolve(Text("\(Int(highlight.value.rounded())) at \(time)")
                    .font(.footnote.weight(.semibold)).foregroundStyle(DS.textPrimary))
                let textSize = text.measure(in: size)
                // On whichever side has room.
                let x = center.x + 12 + textSize.width < size.width ? center.x + 12 : center.x - 12 - textSize.width
                let y = min(max(center.y - textSize.height / 2, 0), size.height - textSize.height)
                let plate = CGRect(origin: CGPoint(x: x, y: y), size: textSize)
                label(text, in: plate)
                taken = plate
            }
            if namesAverage {
                let text = context.resolve(Text("avg \(Int(line.average.rounded()))")
                    .font(.caption.weight(.semibold)).foregroundStyle(color))
                let spot = LabelSpot.quietest(for: text.measure(in: size), at: place(0, line.average).y, in: size,
                                              avoiding: points.map { place($0.fraction, $0.value) }, and: taken)
                label(text, in: spot)
            }
            if let scrub, let value = line.value(at: scrub) { dot(at: place(scrub, value)) }
        }
    }
}
