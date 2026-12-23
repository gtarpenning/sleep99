import SwiftUI

/// The upright line under a finger that moves along a chart.
struct ScrubRule: View {
    let fraction: Double

    var body: some View {
        Canvas { context, size in
            let x = min(max(fraction * size.width, 0.75), size.width - 0.75)
            context.fill(Path(CGRect(x: x - 0.75, y: 0, width: 1.5, height: size.height)), with: .color(DS.textPrimary.opacity(0.7)))
        }
    }
}
