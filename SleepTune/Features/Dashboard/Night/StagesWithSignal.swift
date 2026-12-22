import SwiftUI

/// Sleep stages, dimmed, with one signal drawn across them on the same clock.
struct StagesWithSignal: View {
    let timeline: NightTimeline
    let curve: SignalCurve
    let highlight: SignalCurve.Point?
    let laneHeight: Double
    let spacing: Double

    var body: some View {
        StageLanes(timeline: timeline, laneHeight: laneHeight, spacing: spacing, showsConnectors: false)
            .opacity(0.5)
            .overlay {
                SignalLine(curve: curve, highlight: highlight, interval: timeline.interval)
            }
    }
}
