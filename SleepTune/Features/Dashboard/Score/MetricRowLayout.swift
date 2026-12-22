import SwiftUI

/// The columns of a `MetricTable`: name, track, value and points.
struct MetricRowLayout<Name: View, Track: View, Value: View, Points: View>: View {
    let showsPoints: Bool
    private let name: Name, track: Track, value: Value, points: Points
    @ScaledMetric(relativeTo: .subheadline) private var nameWidth = 98
    @ScaledMetric(relativeTo: .subheadline) private var pointsWidth = 30

    init(showsPoints: Bool, @ViewBuilder content: () -> TupleView<(Name, Track, Value, Points)>) {
        self.showsPoints = showsPoints
        (name, track, value, points) = content().value
    }

    var body: some View {
        HStack(spacing: 10) {
            name.frame(width: nameWidth, alignment: .leading)
            track.frame(minWidth: 40, maxWidth: 110)
            value.frame(maxWidth: .infinity, alignment: .trailing)
            if showsPoints { points.frame(width: pointsWidth, alignment: .trailing) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}
