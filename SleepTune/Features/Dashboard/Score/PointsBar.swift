import SwiftUI

/// A score out of 100, with what took the rest: the two costliest metrics, then
/// all others together.
struct PointsBar: View {
    let breakdown: ScoreBreakdown

    private var parts: [(points: Int, color: Color)] {
        let losses = breakdown.losses.map(\.pointsLost)
        let other = 100 - breakdown.score - losses.prefix(2).reduce(0, +)
        return [(breakdown.score, breakdown.category.color)]
            + losses.prefix(2).map { ($0, DS.impact($0)) }
            + [(other, DS.quietLine)]
    }

    var body: some View {
        Canvas { context, size in
            var x = 0.0
            for part in parts where part.points > 0 {
                let width = size.width * Double(part.points) / 100
                context.fill(Path(CGRect(x: x, y: 0, width: max(width - 2, 1), height: size.height)), with: .color(part.color))
                x += width
            }
        }
        .frame(height: 10)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}
