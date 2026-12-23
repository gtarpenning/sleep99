import CoreGraphics

/// Where to write next to a level line without covering the curve that crosses it.
enum LabelSpot {
    /// At either end of the line, above or below it: whichever covers the least of `curve`, and never `taken`.
    static func quietest(for label: CGSize, at y: Double, in size: CGSize, avoiding curve: [CGPoint], and taken: CGRect?) -> CGRect {
        let spots = [size.width - label.width - 4, 4].flatMap { x in
            [y - label.height - 4, y + 4].map { CGRect(origin: CGPoint(x: x, y: $0), size: label) }
        }
        func cost(_ spot: CGRect) -> Int {
            let plate = spot.insetBy(dx: -6, dy: -4)
            let isOutside = spot.minY < 0 || spot.maxY > size.height
            let isTaken = taken?.insetBy(dx: -4, dy: -2).intersects(plate) ?? false
            return curve.count(where: plate.contains) + (isOutside ? 1_000 : 0) + (isTaken ? 1_000 : 0)
        }
        return spots.min { cost($0) < cost($1) } ?? spots[0]
    }
}
