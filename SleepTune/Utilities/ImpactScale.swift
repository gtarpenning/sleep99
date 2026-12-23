/// How bad it is for one metric to take points off a score.
enum ImpactScale {
    /// One metric costing this much ruins a score by itself.
    static let most = 12

    /// From 0 for no points to 1 for `most` or more.
    static func share(_ points: Int) -> Double {
        Double(min(max(points, 0), most)) / Double(most)
    }
}
