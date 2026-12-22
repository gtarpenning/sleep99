import SwiftUI

/// When in the night the heart ran above its usual rate, orange where it counts
/// as stress. Slower than usual only shows as a stub under the line.
struct StressStrip: View {
    private static let up = 20.0, down = 4.0

    let slices: [SleepStress.Slice]

    var body: some View {
        Canvas { context, size in
            guard let first = slices.first?.start, let last = slices.last?.start else { return }
            let span = max(last.timeIntervalSince(first), 1), width = 1.5
            for slice in slices {
                let length = min(max(abs(slice.difference) * 1.6, 1.2), slice.difference > 0 ? Self.up : Self.down)
                let bar = CGRect(x: slice.start.timeIntervalSince(first) / span * (size.width - width),
                                 y: slice.difference > 0 ? Self.up - length : Self.up, width: width, height: length)
                context.fill(Path(roundedRect: bar, cornerRadius: width / 2),
                             with: .color(slice.isRaised ? DS.orange : DS.usualRange))
            }
        }
        .frame(height: Self.up + Self.down)
        .accessibilityHidden(true)
    }
}
