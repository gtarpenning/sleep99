import SwiftUI

/// The last 30 scores as bars, tonight's at the end in its own colour. They fade
/// out towards the dial in front of them.
struct ScoreBars: View {
    /// Oldest first, one place for each day. Nil where there is no score.
    let scores: [Double?]
    let color: Color
    let scale: Double

    var body: some View {
        ZStack {
            Canvas { context, size in
                for (index, score) in scores.enumerated().dropLast() {
                    guard let score else { continue }
                    let bar = rect(index, score, in: size)
                    context.fill(Path(roundedRect: bar, cornerRadius: 3), with: .linearGradient(
                        Gradient(colors: [DS.scoreBar, DS.scoreBar.opacity(0.08)]),
                        startPoint: CGPoint(x: bar.minX, y: bar.minY), endPoint: CGPoint(x: bar.minX, y: bar.maxY)))
                }
            }
            .mask {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                        Gradient(stops: [.init(color: .black.opacity(0), location: 0.52), .init(color: .black.opacity(0.45), location: 0.68),
                                         .init(color: .black, location: 1)]),
                        center: CGPoint(x: size.width / 2, y: ScoreArc.centerY * scale), startRadius: 0, endRadius: 150 * scale))
                }
            }
            Canvas { context, size in
                // Alone it would say nothing.
                guard let last = scores.last, let score = last, scores.compactMap(\.self).count > 1 else { return }
                context.fill(Path(roundedRect: rect(scores.count - 1, score, in: size), cornerRadius: 3), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }

    /// Scores under 35 are rare; starting there leaves room to tell the others apart.
    private func rect(_ index: Int, _ score: Double, in size: CGSize) -> CGRect {
        let gap = 4.0, pitch = (size.width + gap) / Double(scores.count)
        let height = max((score - 35) / 65 * (size.height - 20 * scale), 8)
        return CGRect(x: Double(index) * pitch, y: size.height - height, width: pitch - gap, height: height)
    }
}
