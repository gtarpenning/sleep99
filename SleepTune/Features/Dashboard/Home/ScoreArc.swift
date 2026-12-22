import SwiftUI

/// Three quarters of a ring with the usual range as a thick band at the top and
/// a dot for tonight. The band is always in the same place, as on `RangeTrack`.
struct ScoreArc: View {
    static let radius = 82.0
    static let centerY = 96.0
    /// Degrees the usual range takes up.
    private static let band = 88.0
    /// How far the ring goes on either side, in usual ranges.
    private static let ends = -0.8...1.8

    /// From `UsualRange.position`; nil while there is no range or no score.
    let position: Double?
    let color: Color
    let scale: Double

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: Self.centerY * scale)
            func angle(_ position: Double) -> Angle { .degrees(-90 + (position - 0.5) * Self.band) }
            func arc(_ range: ClosedRange<Double>, width: Double, color: Color) {
                let path = Path {
                    $0.addArc(center: center, radius: Self.radius * scale, startAngle: angle(range.lowerBound),
                              endAngle: angle(range.upperBound), clockwise: false)
                }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width * scale, lineCap: .round))
            }
            arc(Self.ends, width: 3, color: DS.track)
            guard let position else { return }
            arc(0...1, width: 11, color: DS.usualRange)
            let end = angle(min(max(position, Self.ends.lowerBound), Self.ends.upperBound)).radians
            let dot = CGPoint(x: center.x + cos(end) * Self.radius * scale, y: center.y + sin(end) * Self.radius * scale)
            for (radius, color) in [(10.5, DS.bg), (7.5, color)] {
                let r = radius * scale
                context.fill(Path(ellipseIn: CGRect(x: dot.x - r, y: dot.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
