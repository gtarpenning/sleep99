import Foundation

/// How far back a metric's page looks.
enum MetricRange: Int, CaseIterable, Identifiable, Sendable {
    case month = 30, quarter = 90, year = 365

    var id: Self { self }

    var title: String {
        switch self {
        case .month: "30 nights"
        case .quarter: "90"
        case .year: "1 year"
        }
    }
}
