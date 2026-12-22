import SwiftUI

/// The night's heart rate as colour: blue below the person's usual, orange
/// well above it.
struct HeartRateStripe: View {
    /// Beats below and above usual where the colour stops changing. Real nights
    /// dip about 5 under their middle and climb about 10 over it.
    private static let below = 5.0, above = 10.0

    let curve: SignalCurve
    let usual: Double

    private var stops: [Gradient.Stop] {
        curve.points.map { point in
            let heat = (point.value - usual + Self.below) / (Self.below + Self.above)
            return .init(color: DS.calm.mix(with: DS.racing, by: min(max(heat, 0), 1)), location: point.fraction)
        }
    }

    var body: some View {
        Capsule()
            .fill(LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing))
            .frame(height: 22)
    }
}
