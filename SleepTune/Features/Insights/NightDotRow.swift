import SwiftUI

/// Nights stacked where they fall on the axis.
struct NightDotRow: View {
    let values: [Double]
    let median: Double?
    let range: ClosedRange<Double>
    let ring: Double?
    let dotColor: Color
    let lineColor: Color

    /// More dots than this turn into a blob; an even sample keeps the shape.
    private static let maxDots = 90
    private static let ringSize: CGFloat = 15

    var body: some View {
        Canvas { context, size in
            let inset = Self.ringSize / 2 + 1
            func x(_ value: Double) -> CGFloat {
                let share = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
                return inset + (size.width - 2 * inset) * min(max(share, 0), 1)
            }
            let spacing: CGFloat = 6
            var columns: [Int: Int] = [:]
            for value in Self.sample(values) { columns[Int((x(value) / spacing).rounded()), default: 0] += 1 }
            let tallest = CGFloat(columns.values.max() ?? 1)
            let step = min(spacing, (size.height - 8) / tallest)
            let dot = min(5, max(step - 0.5, 2.5))
            for (column, count) in columns {
                for i in 0..<count {
                    let y = size.height / 2 + (CGFloat(i) - CGFloat(count - 1) / 2) * step
                    let box = CGRect(x: CGFloat(column) * spacing - dot / 2, y: y - dot / 2, width: dot, height: dot)
                    context.fill(Path(ellipseIn: box), with: .color(dotColor))
                }
            }
            if let median {
                let line = CGRect(x: x(median) - 1.5, y: 3, width: 3, height: size.height - 6)
                context.fill(Path(roundedRect: line, cornerRadius: 1.5), with: .color(lineColor))
            }
            if let ring {
                let box = CGRect(x: x(ring) - Self.ringSize / 2, y: (size.height - Self.ringSize) / 2,
                                 width: Self.ringSize, height: Self.ringSize)
                context.fill(Path(ellipseIn: box), with: .color(DS.surface))
                context.stroke(Path(ellipseIn: box.insetBy(dx: 1.25, dy: 1.25)), with: .color(.white), lineWidth: 2.5)
            }
        }
    }

    private static func sample(_ values: [Double]) -> [Double] {
        guard values.count > maxDots else { return values }
        let sorted = values.sorted()
        return (0..<maxDots).map { sorted[$0 * (sorted.count - 1) / (maxDots - 1)] }
    }
}
