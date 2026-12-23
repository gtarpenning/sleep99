import SwiftUI

/// The size of a change. Solid when it is clear, a dashed outline when it could
/// still be luck, grey when there is nothing to say yet.
struct InsightPill: View {
    private let text: String
    private let confidence: InsightConfidence
    private let color: Color

    init(insight: Insight<InsightBehaviour>) {
        confidence = insight.confidence
        text = insight.confidence == .learning ? "No change" : insight.metric.changeText(insight.effect.delta)
        color = insight.isGood == true ? DS.green : DS.orange
    }

    init(text: String, confidence: InsightConfidence, isGood: Bool?) {
        self.text = text
        self.confidence = confidence
        color = isGood == true ? DS.green : DS.orange
    }

    init(text: String) {
        self.text = text
        confidence = .learning
        color = DS.textSecondary
    }

    var body: some View {
        Text(text)
            .font(.subheadline.weight(confidence == .learning ? .medium : .bold))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(confidence == .clear ? DS.bg : confidence == .early ? color : DS.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(confidence == .clear ? color : confidence == .early ? .clear : DS.surfaceHigh, in: .capsule)
            .overlay {
                if confidence == .early {
                    Capsule().strokeBorder(color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
    }
}
