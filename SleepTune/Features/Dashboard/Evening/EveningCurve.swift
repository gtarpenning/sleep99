import SwiftUI

/// An evening's heart rate over what was expected, filled where it ran higher.
struct EveningCurve: View {
    /// A longer break, as after a workout, isn't bridged.
    private static let longestGap: TimeInterval = 25 * 60

    let evening: EveningHeart
    let isHot: Bool
    var lineWidth = 2.5

    var body: some View {
        Canvas { context, size in
            let points = Self.smoothed(evening.points)
            guard let first = points.first?.start, let last = points.last?.start, last > first else { return }
            let values = points.flatMap { [$0.heartRate, $0.expected] }
            let low = (values.min() ?? 0) - 3, high = (values.max() ?? 1) + 3
            func spot(_ date: Date, _ value: Double) -> CGPoint {
                CGPoint(x: date.timeIntervalSince(first) / last.timeIntervalSince(first) * (size.width - 4) + 2,
                        y: (high - value) / (high - low) * size.height)
            }
            for run in Self.runs(points) where run.count > 1 {
                let actual = run.map { spot($0.start, $0.heartRate) }, expected = run.map { spot($0.start, $0.expected) }
                let line = Path { $0.addLines(actual) }, base = Path { $0.addLines(expected) }
                // Between the two lines, but only the part above what was expected.
                var above = Path()
                above.addLines(expected)
                above.addLine(to: CGPoint(x: expected[expected.count - 1].x, y: 0))
                above.addLine(to: CGPoint(x: expected[0].x, y: 0))
                above.closeSubpath()
                var area = Path()
                area.addLines(actual + expected.reversed())
                area.closeSubpath()
                context.drawLayer { layer in
                    layer.clip(to: above)
                    layer.fill(area, with: .color((isHot ? DS.orange : DS.quietBar).opacity(0.28)))
                }
                context.stroke(base, with: .color(DS.quietBar), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 4]))
                context.stroke(line, with: .color(isHot ? DS.orange : DS.textPrimary), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }

    /// The middle of each reading and the two on either side.
    private static func smoothed(_ points: [EveningHeart.Point]) -> [EveningHeart.Point] {
        points.indices.map { index in
            let near = points[max(0, index - 2)...min(points.count - 1, index + 2)]
            return EveningHeart.Point(start: points[index].start, heartRate: TrendMath.median(near.map(\.heartRate)) ?? points[index].heartRate,
                                      expected: near.map(\.expected).reduce(0, +) / Double(near.count))
        }
    }

    private static func runs(_ points: [EveningHeart.Point]) -> [[EveningHeart.Point]] {
        points.reduce(into: []) { runs, point in
            if let last = runs.last?.last, point.start.timeIntervalSince(last.start) <= longestGap {
                runs[runs.count - 1].append(point)
            } else {
                runs.append([point])
            }
        }
    }
}
