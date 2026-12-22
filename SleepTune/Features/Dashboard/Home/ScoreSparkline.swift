import SwiftUI

/// The last few scores, tonight's marked. Its scale never gets finer than
/// `minimumSpan`, so an even week looks even.
struct ScoreSparkline: View {
    private static let minimumSpan = 20.0

    let scores: [Double]

    var body: some View {
        Canvas { context, size in
            guard let low = scores.min(), let high = scores.max(), scores.count > 1 else { return }
            let span = max(high - low, Self.minimumSpan)
            let bottom = (low + high - span) / 2
            let points = scores.enumerated().map { index, score in
                CGPoint(x: 4 + (size.width - 8) * Double(index) / Double(scores.count - 1),
                        y: 4 + (size.height - 8) * (1 - (score - bottom) / span))
            }
            context.stroke(Path { $0.addLines(points) }, with: .color(DS.lavender),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            if let last = points.last {
                context.fill(Path(ellipseIn: CGRect(x: last.x - 3.5, y: last.y - 3.5, width: 7, height: 7)),
                             with: .color(DS.textPrimary))
            }
        }
        .frame(width: 80, height: 26)
        .accessibilityHidden(true)
    }
}
