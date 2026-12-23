import SwiftUI

/// Sleep stages, dimmed, with signals drawn across them on the same clock.
/// Several signals get a strip each, top to bottom, so they never cross.
struct StagesWithSignals: View {
    let timeline: NightTimeline
    let lines: [NightLine]
    let laneHeight: Double
    let spacing: Double
    var namesAverage = false
    /// How far into the night a finger is, from 0 to 1.
    var scrub: Double?

    var body: some View {
        StageLanes(timeline: timeline, laneHeight: laneHeight, spacing: spacing, showsConnectors: false)
            .opacity(lines.count > 1 ? 0.45 : 0.6)
            .overlay {
                if let scrub { ScrubRule(fraction: scrub) }
            }
            .overlay {
                VStack(spacing: 0) {
                    ForEach(lines) { line in
                        SignalLine(line: line, interval: timeline.interval, namesHighlight: lines.count == 1 && scrub == nil,
                                   namesAverage: namesAverage, scrub: scrub)
                    }
                }
            }
    }
}
