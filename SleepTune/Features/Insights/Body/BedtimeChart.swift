import Charts
import SwiftUI

/// A bar for each half hour, the best hour picked out.
struct BedtimeChart: View {
    let bedtime: BestBedtime

    private func isBest(_ slot: BestBedtime.Slot) -> Bool {
        bedtime.window.map { slot.start < $0.upperBound && (bedtime.isOpenStart || slot.start >= $0.lowerBound) } ?? false
    }

    /// Whole hours around all bars.
    private var hours: ClosedRange<Double> {
        let first = bedtime.slots.first?.start ?? 11, last = bedtime.slots.last?.start ?? 12
        return first.rounded(.down)...(last + 0.5).rounded(.up)
    }

    var body: some View {
        Chart(bedtime.slots) { slot in
            RectangleMark(xStart: .value("From", slot.start + 0.04), xEnd: .value("To", slot.start + 0.46),
                          yStart: .value("Zero", 0), yEnd: .value("HRV", slot.hrv))
                .foregroundStyle(isBest(slot) ? DS.green : DS.quietBar.opacity(0.55))
                .cornerRadius(4)
                .annotation(position: .top, spacing: 3) {
                    Text(slot.hrv, format: .number.precision(.fractionLength(0)))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isBest(slot) ? DS.green : DS.textSecondary)
                }
        }
        .chartXScale(domain: hours)
        .chartXAxis {
            AxisMarks(values: Array(stride(from: hours.lowerBound, through: hours.upperBound, by: hours.upperBound - hours.lowerBound > 5 ? 2 : 1))) { mark in
                AxisValueLabel(anchor: mark.index == 0 ? .topLeading : mark.index == mark.count - 1 ? .topTrailing : .top) {
                    if let hour = mark.as(Double.self) { Text(BestBedtime.clock(hour)) }
                }
                .foregroundStyle(DS.textSecondary)
            }
        }
        .chartYAxis(.hidden)
        .accessibilityLabel("HRV for each half hour of falling asleep")
    }
}
