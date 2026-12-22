import SwiftUI

/// Where a reading sits against the person's usual range. The range is always
/// drawn in the same place, so a column of these can be read at a glance.
struct RangeTrack: View {
    private static let usual = 0.32...0.68

    /// From `UsualRange.position`; nil while there is no range yet, and nothing is drawn.
    let position: Double?
    let tone: MetricReading.Tone

    var body: some View {
        Canvas { context, size in
            func bar(_ range: ClosedRange<Double>, height: Double, color: Color) {
                let rect = CGRect(x: range.lowerBound * size.width, y: (size.height - height) / 2,
                                  width: (range.upperBound - range.lowerBound) * size.width, height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: height / 2), with: .color(color))
            }
            guard let position else { return }
            bar(0...1, height: 2, color: DS.track)
            bar(Self.usual, height: 6, color: DS.usualRange)
            let width = Self.usual.upperBound - Self.usual.lowerBound
            let x = min(max(Self.usual.lowerBound + width * position, 0.04), 0.96) * size.width
            let dot = CGRect(x: x - 5, y: size.height / 2 - 5, width: 10, height: 10)
            context.fill(Path(ellipseIn: dot.insetBy(dx: -1, dy: -1)), with: .color(DS.surface))
            context.fill(Path(ellipseIn: dot.insetBy(dx: 0.5, dy: 0.5)), with: .color(tone.color))
        }
        .frame(height: 12)
        .accessibilityHidden(true)
    }
}

extension RangeTrack {
    init(_ reading: MetricReading) {
        self.init(position: reading.usual?.position(of: reading.value), tone: reading.tone)
    }
}

extension MetricReading.Tone {
    var color: Color {
        switch self {
        case .usual: DS.textPrimary
        case .good: DS.green
        case .bad: DS.orange
        }
    }
}
